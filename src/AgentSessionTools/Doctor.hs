{- | @agent-session-tools doctor@: whether this machine can run the tool
here, one line per check, in order: a profile matches the checkout's
origin, gh is logged in, the token is readable, the state dir is
writable, git and gh are present. Every line says where the check ran
and what it cost; a broken line names what to do next; a check that did
not run costs 0. The checks run through the effects, so the fakes answer
them in tests; the clock is read through 'Clock' only. The checkout's
origin comes in the input, timed by the wiring through 'timed'. The
token is read through 'Token' and never kept: doctor runs without one.
The report and its exit function are "AgentSessionTools.Doctor.Types",
exported from here as well.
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
import Data.Text.Encoding qualified as TE
import Data.Text.Encoding.Error qualified as TE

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
    ( Profile (..)
    , ProfileEntry (..)
    , ProfileName (..)
    , RepositoryProfile (..)
    , originRepository
    )
import AgentSessionTools.State (StateDir (..), stateFilePath)
import AgentSessionTools.Text (firstLine)
import AgentSessionTools.Token (TokenError (..), ghHost, ghProgram, ghTokenVariables, readGhToken)


-- | What the checks read before they run: the facts the wiring gathered.
data DoctorInput = DoctorInput
    { origin :: Timed (Either GitFailure Text)
    -- ^ The checkout's origin URL as the checkout spells it, or why git
    -- could not say, timed by the wiring.
    , profile :: Maybe ProfileFound
    -- ^ The profile the run uses, by @--profile NAME@ or by the origin,
    -- with its state dir; 'Nothing' when there is none, or no checkout.
    , profilesDir :: FilePath
    -- ^ Where profiles live; the next command for a missing one writes
    -- there.
    }


-- | The profile a run uses, and the state dir that goes with it.
data ProfileFound = ProfileFound
    { entry :: ProfileEntry
    -- ^ The profile, by name.
    , stateDir :: StateDir
    -- ^ Its state dir for this checkout.
    }
    deriving stock (Eq, Show)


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
-- when gh answered; the state dir probe when there is a profile; then
-- the lines in order.
doctor :: (Process :> es, Files :> es, Clock :> es) => DoctorInput -> Eff es DoctorReport
doctor input = do
    gh <- timed $ runProgram ghVersionArgv
    git <- timed $ runProgram gitVersionArgv
    let ghSkip = ghSkipReason gh.value
    login <- whenAnswered ghSkip $ timed $ runProgramWithout ghTokenVariables ghStatusArgv
    token <- whenAnswered ghSkip $ timed $ void <$> readGhToken ghProgram
    state <- case (input.origin.value, input.profile) of
        (Right _, Just found) -> Just <$> timed (probe found.stateDir)
        _ -> pure Nothing
    pure
        DoctorReport
            { lines =
                [ profileLine input
                , loginLine login
                , tokenLine token
                , stateLine input state
                , presentLine GitPresent "git" git
                , presentLine GhPresent "gh" gh
                ]
            }
  where
    whenAnswered skip action = maybe (Right <$> action) (pure . Left) skip
    probe directory = do
        let file = stateFilePath directory ".doctor-probe"
        written <- writeBytes file ""
        removeFile file
        case written of
            Right () -> pure $ Right ()
            Left failure -> Left <$> stateFailure directory failure.problem


-- | @gh auth status --hostname github.com@: the one request (gh checks
-- the stored login against the API; @gh auth status@ in gh's manual).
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


-- | A profile matches the origin: the profile in use names the
-- checkout's repository. With git missing the check is skipped; with the
-- origin unreadable for another reason the line is broken, and the next
-- command is git's own read, so running it shows why.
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


-- | The state dir is writable: a probe file landed in it and was removed.
-- Not run with git missing, with the profile line broken, or with no
-- profile for the origin; the skip says which.
stateLine :: DoctorInput -> Maybe (Timed (Either DoctorFailure ())) -> DoctorLine
stateLine input = \case
    Nothing -> case input.origin.value of
        Left (GitUnavailable (ProgramNotFound _)) -> skipped StateDirWritable (Milliseconds 0) GitMissing
        Left _ -> skipped StateDirWritable (Milliseconds 0) ProfileLineBroken
        Right _ -> skipped StateDirWritable (Milliseconds 0) NoProfileForOrigin
    Just probe -> case (input.profile, probe.value) of
        (Just found, Right ()) ->
            line StateDirWritable Local probe.spent Ok $ Just $ T.pack found.stateDir.unStateDir
        (Just _, Left failure) -> line StateDirWritable Local probe.spent (Broken failure) Nothing
        (Nothing, _) -> skipped StateDirWritable probe.spent NoProfileForOrigin


-- | A program is present: @--version@ exited zero, and its first line is
-- the note. A program the system could not find is missing, with the
-- install command next; one that exited nonzero, or could not be started,
-- is broken with how, and its @--version@ next.
presentLine :: DoctorCheck -> Text -> Timed (Either ProcessFailure Finished) -> DoctorLine
presentLine check program version = case version.value of
    Right finished -> case finished.exit of
        ExitedZero -> line check Local version.spent Ok $ Just $ firstLine $ decode finished.stdout
        ExitedNonZero code ->
            brokenLine (ProgramExited ProgramExitedData {program, code, line = firstLine $ decode finished.stderr}) $
                versionNext program
    Left (ProgramNotFound _) -> brokenLine (ProgramMissing program) $ install program
    Left (ProgramNotStarted notStarted) -> brokenLine (ProgramNotStartable notStarted) $ versionNext program
    -- A detached start's failures never come from a run; the type admits
    -- them, so they read as a start failure carrying the failure's own line.
    Left failure -> brokenLine (ProgramNotStartable notStarted) $ versionNext program
      where
        notStarted = ProgramNotStartedData {program = T.unpack program, why = describeProcessFailure failure}
  where
    brokenLine reason next = line check Local version.spent (broken reason next) Nothing
    decode = TE.decodeUtf8With TE.lenientDecode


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


-- | The state dir's failure, with the command that mends or diagnoses
-- it, each on the nearest ancestor that exists (the dir itself may not
-- yet): for a permission problem, @chmod@; for a full disk, @df@; for a
-- path of the wrong kind or any other IO failure, @ls -ld@, which shows
-- the kind and the permissions behind it; for a missing dir, or one
-- reported as already there, @mkdir -p@ on the dir.
stateFailure :: (Files :> es) => StateDir -> FileProblem -> Eff es DoctorFailure
stateFailure directory problem = do
    ancestor <- nearestExisting directory.unStateDir
    let next = NextCommand $ case problem of
            NoPermission -> "chmod u+w " <> quoted ancestor
            DiskFull -> "df -h " <> quoted ancestor
            WrongKind -> "ls -ld " <> quoted ancestor
            OtherIO _ -> "ls -ld " <> quoted ancestor
            Missing -> "mkdir -p " <> quoted directory.unStateDir
            AlreadyThere -> "mkdir -p " <> quoted directory.unStateDir
    pure DoctorFailure {reason = StateDirNotWritable directory.unStateDir, next}


-- | The path itself when it exists, else its nearest ancestor that does;
-- the root at the last.
nearestExisting :: (Files :> es) => FilePath -> Eff es FilePath
nearestExisting path = do
    exists <- pathExists path
    let parent = takeDirectory path
    if exists || parent == path then pure path else nearestExisting parent


-- | A path in single quotes, so a space in it survives a shell.
quoted :: FilePath -> Text
quoted path = "'" <> T.pack path <> "'"


-- | Write the smallest profile for the origin: @[repository]@ with the
-- repository the URL names, in a file named after it, both paths quoted.
-- From @git\@github.com:example-org/example-repo.git@ the file is
-- @example-repo.toml@ with @origin = "example-org/example-repo"@; a URL
-- the tool does not read keeps its last two path segments.
writeProfile :: FilePath -> Text -> NextCommand
writeProfile directory url =
    NextCommand $
        "mkdir -p "
            <> quoted directory
            <> " && printf '[repository]\\norigin = \""
            <> ownerAndName
            <> "\"\\n' > "
            <> quoted (directory </> T.unpack name <> ".toml")
  where
    ownerAndName = maybe guess renderRepository $ originRepository url
    guess = T.intercalate "/" $ reverse $ take 2 $ reverse $ filter (not . T.null) $ T.split (`elem` [':', '/']) trimmed
    trimmed = T.dropWhileEnd (== '/') $ fromMaybe url $ T.stripSuffix ".git" url
    name = T.pack $ takeFileName $ T.unpack ownerAndName
