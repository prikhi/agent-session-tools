{- | @agent-session-tools doctor@: whether this machine can run the tool
here, one line per check, in order: a profile matches the checkout's
origin, gh is logged in, the token is readable, the state dir is
writable, git and gh are present, and the gate log dir is writable
(skipped when the profile has no @[gate]@ table, or, when the state dir
line skips, with that line's reason). Every line says where the check ran
and what it cost; a broken line names what to do next; a check skipped
before it started costs 0. The checks run through the effects, so the
fakes answer them in tests; the clock is read through 'Clock' only. The
checkout's origin comes in the input, timed by the wiring through
'timed'. 'readGhToken' reads the token (gh's own token read, through
'Process') and doctor drops it: doctor runs without one. The gate log
dir comes from the gate commands' own path function, 'logDirectory',
which names the directory every gate log of this checkout lives in. So
the dir doctor prints is the one the gate commands write to. The report
and its exit function are defined in "AgentSessionTools.Doctor.Types"
and re-exported here.
-}
module AgentSessionTools.Doctor
    ( -- * The report
      DoctorReport (..)
    , DoctorLine (..)
    , DoctorCheck (..)
    , Ran (..)
    , Spent (..)
    , Result (..)
    , SkipReason (..)
    , DoctorFailure (..)
    , DoctorFailureReason (..)
    , ProgramExitedData (..)
    , doctorExit

      -- * Running the checks
    , DoctorInput (..)
    , ProfileFound (..)
    , Timed (..)
    , timed
    , doctor
    , ghStatusArgv
    , ghVersionArgv
    , gitVersionArgv
    ) where

import Data.Functor (void)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (diffUTCTime)
import Effectful (Eff, (:>))
import System.FilePath (takeDirectory, takeFileName, (</>))

import Data.Text qualified as T

import AgentSessionTools.Clock (Clock, now)
import AgentSessionTools.Doctor.Types
    ( DoctorCheck (..)
    , DoctorFailure (..)
    , DoctorFailureReason (..)
    , DoctorLine (..)
    , DoctorReport (..)
    , ProgramExitedData (..)
    , Ran (..)
    , Result (..)
    , SkipReason (..)
    , Spent (..)
    , doctorExit
    )
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files, pathExists, removeFile, writeBytes)
import AgentSessionTools.Gate (logDirectory)
import AgentSessionTools.Git (GitExitedData (..), GitFailure (..), GitOutputUnexpectedData (..), GitRead (..))
import AgentSessionTools.GitHub.Types (NextCommand (..), renderRepository)
import AgentSessionTools.Process
    ( Argv (..)
    , Finished (..)
    , Process
    , ProcessFailure (..)
    , ProgramExit (..)
    , ProgramNotStartedData (..)
    , describeProcessFailure
    , runProgram
    , runProgramWithout
    )
import AgentSessionTools.Profile
    ( GateProfile (..)
    , Profile (..)
    , ProfileEntry (..)
    , ProfileName (..)
    , RepositoryProfile (..)
    , originRepository
    )
import AgentSessionTools.State (StateDir (..))
import AgentSessionTools.Text (decodeLenient, firstLine, quoted)
import AgentSessionTools.Token (TokenError (..), ghHost, ghProgram, ghTokenVariables, readGhToken)


-- | What the checks read before they run: the facts the wiring gathered.
data DoctorInput = DoctorInput
    { origin :: Timed (Either GitFailure Text)
    -- ^ The checkout's origin URL as the checkout spells it, or why git
    -- could not say, timed by the wiring.
    , profile :: Maybe ProfileFound
    -- ^ The profile the run uses, by @--profile NAME@ or by the origin,
    -- with its state dir and the checkout's root; 'Nothing' when there
    -- is none, or no checkout.
    , profilesDir :: FilePath
    -- ^ Where profiles live; the next command for a missing one writes
    -- there.
    }


-- | The profile a run uses, the state dir that goes with it, and the
-- checkout it was found for.
data ProfileFound = ProfileFound
    { entry :: ProfileEntry
    -- ^ The profile, by name.
    , stateDir :: StateDir
    -- ^ Its state dir for this checkout.
    , root :: FilePath
    -- ^ The root of the checkout the profile was found for.
    }
    deriving stock (Eq, Show)


-- | The found profile's gate log dir: 'logDirectory' of the profile's
-- @[gate] log-dir@, its name and the checkout's root; 'Nothing'
-- without a @[gate]@ table. For the example profile with
-- @[gate] log-dir = "/tmp"@ and the root @/srv/example-repo@ it is
-- @Just "/tmp/agent-session-tools/example/-srv-example-repo"@.
gateLogDir :: ProfileFound -> Maybe FilePath
gateLogDir found = directoryOf <$> found.entry.profile.gate
  where
    directoryOf table = logDirectory table.logDir found.entry.name found.root


-- | A value and what reading it cost.
data Timed a = Timed
    { value :: a
    -- ^ What was read.
    , spent :: Spent
    -- ^ What reading it cost.
    }
    deriving stock (Eq, Show)


-- | Run an action between two clock reads.
timed :: (Clock :> es) => Eff es a -> Eff es (Timed a)
timed action = do
    before <- now
    value <- action
    after <- now
    pure Timed {value, spent = Milliseconds $ round $ diffUTCTime after before * 1000}


-- | Run the checks: the two versions first; the login and the token read
-- when gh answered; the state dir probe and the gate log dir probe,
-- each on the dir 'stateDirPlan' or 'gateLogDirPlan' names, or skipped
-- for the reason the plan gives; then the lines in order.
doctor :: (Process :> es, Files :> es, Clock :> es) => DoctorInput -> Eff es DoctorReport
doctor input = do
    gh <- timed $ runProgram ghVersionArgv
    git <- timed $ runProgram gitVersionArgv
    let ghSkip = ghSkipReason gh.value
    login <- whenAnswered ghSkip $ timed $ runProgramWithout ghTokenVariables ghStatusArgv
    token <- whenAnswered ghSkip $ timed $ void <$> readGhToken ghProgram
    stateProbe <- traverse (timed . probe) $ stateDirPlan input
    gateProbe <- traverse (timed . probe) $ gateLogDirPlan input
    pure
        DoctorReport
            { lines =
                [ profileLine input
                , loginLine login
                , tokenLine token
                , dirLine StateDirWritable stateProbe
                , presentLine GitPresent "git" git
                , presentLine GhPresent "gh" gh
                , dirLine GateLogDirWritable gateProbe
                ]
            }
  where
    whenAnswered skip action = maybe (Right <$> action) (pure . Left) skip
    -- A probe file written under the dir (the write makes the dir and
    -- its parents) and removed: the dir when the write landed, else the
    -- dir's failure, built from the write's problem.
    probe directory = do
        let file = directory </> ".doctor-probe"
        written <- writeBytes file ""
        removeFile file
        case written of
            Right () -> pure $ Right directory
            Left failure -> Left <$> dirFailure directory failure.problem


-- | @gh auth status --hostname github.com@: doctor's only network request
-- (gh checks the stored login against the API; @gh auth status@ in gh's
-- manual).
ghStatusArgv :: Argv
ghStatusArgv = Argv {program = ghProgram, arguments = ["auth", "status", "--hostname", ghHost]}


-- | @gh --version@.
ghVersionArgv :: Argv
ghVersionArgv = Argv {program = ghProgram, arguments = ["--version"]}


-- | @git --version@.
gitVersionArgv :: Argv
gitVersionArgv = Argv {program = "git", arguments = ["--version"]}


-- | Why the login and token checks skip, from gh's answer to
-- @--version@: nothing when it exited zero, missing when the system could
-- not find it, could not start for any other outcome.
ghSkipReason :: Either ProcessFailure Finished -> Maybe SkipReason
ghSkipReason = \case
    Right finished
        | finished.exit == ExitedZero -> Nothing
        | otherwise -> Just GhCouldNotStart
    Left (ProgramNotFound _) -> Just GhMissing
    Left _ -> Just GhCouldNotStart


-- | Whether the state dir probe runs: the state dir when the origin
-- was read and a profile was found, else why not.
stateDirPlan :: DoctorInput -> Either SkipReason FilePath
stateDirPlan input = (.stateDir.unStateDir) <$> foundProfile input


-- | Whether the gate log dir probe runs: the gate log dir when the
-- state dir probe runs and the profile has a @[gate]@ table, else why
-- not. The state dir plan's skip reason comes first: without a profile
-- the gate log dir line says so, not that a table is missing.
gateLogDirPlan :: DoctorInput -> Either SkipReason FilePath
gateLogDirPlan input = do
    found <- foundProfile input
    maybe (Left NoGateTable) Right $ gateLogDir found


-- | The profile both dir probes use, when the origin was read and a
-- profile was found; else the reason neither probe runs, the first
-- clause that fits winning: git missing; any other failure of the
-- origin read (the profile line broken); no profile for the origin.
foundProfile :: DoctorInput -> Either SkipReason ProfileFound
foundProfile input = case (input.origin.value, input.profile) of
    (Left (GitUnavailable (ProgramNotFound _)), _) -> Left GitMissing
    (Left _, _) -> Left ProfileLineBroken
    (Right _, Nothing) -> Left NoProfileForOrigin
    (Right _, Just found) -> Right found


-- | A profile matches the origin: the profile in use names the
-- checkout's repository. With git missing the check is skipped; with the
-- origin unreadable for another reason the line is broken, and the next
-- command is the read that failed, or @git --version@ when git did not
-- start ('originNext'), so running it shows why.
profileLine :: DoctorInput -> DoctorLine
profileLine input = case input.origin.value of
    Left (GitUnavailable (ProgramNotFound _)) -> skipped ProfileMatchesOrigin input.origin.spent GitMissing
    Left failure ->
        line ProfileMatchesOrigin Local input.origin.spent (broken (OriginUnreadable failure) next) Nothing
      where
        next = originNext failure
    Right url -> case input.profile of
        Just found
            | originRepository url == Just found.entry.profile.repository.origin ->
                line ProfileMatchesOrigin Local input.origin.spent Ok $
                    Just $
                        "profile " <> found.entry.name.unProfileName
        _ ->
            line
                ProfileMatchesOrigin
                Local
                input.origin.spent
                (broken (OriginMatchesNoProfile url) $ writeProfile input.profilesDir url)
                Nothing


-- | The git command to run by hand after the origin read failed: the
-- read that failed, or @git --version@ when git itself did not start.
originNext :: GitFailure -> NextCommand
originNext = \case
    GitUnavailable _ -> versionNext "git"
    GitExited exited -> readCommand exited.read
    GitOutputUnexpected unexpected -> readCommand unexpected.read
  where
    -- Doctor's origin comes from the root read, then the origin read.
    readCommand which
        | which == ReadRoot = NextCommand "git rev-parse --show-toplevel"
        | otherwise = NextCommand "git remote get-url origin"


-- | gh is logged in: @gh auth status@ exited zero. Not run when gh did
-- not answer @--version@; the skip says why.
loginLine :: Either SkipReason (Timed (Either ProcessFailure Finished)) -> DoctorLine
loginLine = \case
    Left reason -> skipped GhLoggedIn (Milliseconds 0) reason
    Right status -> case status.value of
        Right finished
            | finished.exit == ExitedZero -> line GhLoggedIn AtGitHub status.spent Ok Nothing
            | otherwise -> line GhLoggedIn AtGitHub status.spent (broken NotLoggedIn ghLogin) Nothing
        Left (ProgramNotFound _) -> skipped GhLoggedIn status.spent GhMissing
        Left _ -> skipped GhLoggedIn status.spent GhCouldNotStart


-- | The token is readable: gh printed one. Not run when gh did not
-- answer @--version@; the skip says why.
tokenLine :: Either SkipReason (Timed (Either TokenError ())) -> DoctorLine
tokenLine = \case
    Left reason -> skipped TokenReadable (Milliseconds 0) reason
    Right token -> case token.value of
        Right () -> line TokenReadable Local token.spent Ok Nothing
        Left GhNotInstalled -> skipped TokenReadable token.spent GhMissing
        Left (GhNotStarted why) ->
            line
                TokenReadable
                Local
                token.spent
                (broken (ProgramNotStartable ProgramNotStartedData {program = ghProgram, why}) $ versionNext "gh")
                Nothing
        Left (GhNoToken _) -> line TokenReadable Local token.spent (broken TokenUnreadable ghLogin) Nothing


-- | A dir is writable: a probe file landed in it and was removed, and
-- the note is the dir. Skipped at no cost when its plan ('stateDirPlan'
-- or 'gateLogDirPlan') gave a skip reason in place of a dir; the skip
-- says why. Broken with the probe's failure, which names the command
-- that mends or diagnoses the dir.
dirLine :: DoctorCheck -> Either SkipReason (Timed (Either DoctorFailure FilePath)) -> DoctorLine
dirLine check = \case
    Left reason -> skipped check (Milliseconds 0) reason
    Right probe -> case probe.value of
        Right directory -> line check Local probe.spent Ok $ Just $ T.pack directory
        Left failure -> line check Local probe.spent (Broken failure) Nothing


-- | A program is present: @--version@ exited zero, and its first line is
-- the note. A program the system could not find is missing, with the
-- install command next. One that exited nonzero is broken with its exit
-- code and the first line of its stderr; one that could not be started
-- is broken with why it could not; each has its @--version@ next.
presentLine :: DoctorCheck -> Text -> Timed (Either ProcessFailure Finished) -> DoctorLine
presentLine check program version = case version.value of
    Right finished -> case finished.exit of
        ExitedZero -> line check Local version.spent Ok $ Just $ firstLine $ decodeLenient finished.stdout
        ExitedNonZero code ->
            brokenLine
                (ProgramExited ProgramExitedData {program, code, line = firstLine $ decodeLenient finished.stderr})
                (versionNext program)
    Left (ProgramNotFound _) -> brokenLine (ProgramMissing program) $ install program
    Left (ProgramNotStarted notStarted) -> brokenLine (ProgramNotStartable notStarted) $ versionNext program
    -- 'runProgram' never answers 'LogFileUnopened' or 'ChildIdentityUnread':
    -- a detached start, a logged run and a bounded run, the runs that open
    -- a log, give them. 'ProcessFailure' admits them, so they read as a
    -- start failure carrying the failure's own line.
    Left failure -> brokenLine (ProgramNotStartable notStarted) $ versionNext program
      where
        notStarted = ProgramNotStartedData {program = T.unpack program, why = describeProcessFailure failure}
  where
    brokenLine reason next = line check Local version.spent (broken reason next) Nothing


-- | Run the program's @--version@ by hand, so its failure shows.
versionNext :: Text -> NextCommand
versionNext program = NextCommand $ program <> " --version"


-- | A line.
line :: DoctorCheck -> Ran -> Spent -> Result -> Maybe Text -> DoctorLine
line check ran spent result note = DoctorLine {check, ran, spent, result, note}


-- | A line for a check that did not run.
skipped :: DoctorCheck -> Spent -> SkipReason -> DoctorLine
skipped check spent reason = line check Local spent (Skip reason) Nothing


-- | A broken result.
broken :: DoctorFailureReason -> NextCommand -> Result
broken reason next = Broken DoctorFailure {reason, next}


-- | Log in to github.com.
ghLogin :: NextCommand
ghLogin = NextCommand $ "gh auth login --hostname " <> ghHost


-- | Install a program the tool runs. The flake reference is quoted: under
-- zsh's @extendedglob@, @#@ is a glob operator.
install :: Text -> NextCommand
install program = NextCommand $ "nix profile install 'nixpkgs#" <> program <> "'"


-- | A dir's refusal of the probe file: the reason names the dir. The
-- next command mends or diagnoses the cause on the nearest existing
-- ancestor, which is the dir itself when the dir exists. @mkdir -p@
-- alone takes the dir itself. For a permission problem, @chmod u+wx@:
-- a dir is made in a parent only with the parent's write bit and search
-- bit both set, so @u+w@ alone leaves the same failure. For a full
-- disk, @df@. For a path of the wrong kind or any other IO failure,
-- @ls -ld@, which shows the kind and the permissions behind it. For a missing
-- dir, or one reported as already there, @mkdir -p@ on the dir.
dirFailure :: (Files :> es) => FilePath -> FileProblem -> Eff es DoctorFailure
dirFailure directory problem = do
    ancestor <- nearestExisting directory
    let next = NextCommand $ case problem of
            NoPermission -> "chmod u+wx " <> quoted (T.pack ancestor)
            DiskFull -> "df -h " <> quoted (T.pack ancestor)
            WrongKind -> "ls -ld " <> quoted (T.pack ancestor)
            OtherIO _ -> "ls -ld " <> quoted (T.pack ancestor)
            Missing -> "mkdir -p " <> quoted (T.pack directory)
            AlreadyThere -> "mkdir -p " <> quoted (T.pack directory)
    pure DoctorFailure {reason = DirNotWritable directory, next}


-- | The path itself when it exists, else its nearest ancestor that does;
-- the root at the last.
nearestExisting :: (Files :> es) => FilePath -> Eff es FilePath
nearestExisting path = do
    exists <- pathExists path
    let parent = takeDirectory path
    if exists || parent == path then pure path else nearestExisting parent


-- | Write the smallest profile for the origin: @[repository]@ with the
-- repository the URL names, in a file named after it, both paths quoted
-- for the shell through 'quoted'.
-- From @git\@github.com:example-org/example-repo.git@ the file is
-- @example-repo.toml@ with @origin = "example-org/example-repo"@; a URL
-- the tool does not read keeps its last two path segments.
writeProfile :: FilePath -> Text -> NextCommand
writeProfile directory url =
    NextCommand $
        "mkdir -p "
            <> quoted (T.pack directory)
            <> " && printf '[repository]\\norigin = \""
            <> ownerAndName
            <> "\"\\n' > "
            <> quoted (T.pack $ directory </> T.unpack name <> ".toml")
  where
    ownerAndName = maybe guess renderRepository $ originRepository url
    guess = T.intercalate "/" $ reverse $ take 2 $ reverse $ filter (not . T.null) $ T.split (`elem` [':', '/']) trimmed
    trimmed = T.dropWhileEnd (== '/') $ fromMaybe url $ T.stripSuffix ".git" url
    name = T.pack $ takeFileName $ T.unpack ownerAndName
