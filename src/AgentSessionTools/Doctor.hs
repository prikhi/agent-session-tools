{- | @agent-session-tools doctor@: whether this machine can run the tool
here, one line per check, in order: a profile matches the checkout's
origin, gh is logged in, the token is readable, the state dir is
writable, git and gh are present. Every line says where the check ran
and what it cost; a broken line names what to do next; a check that did
not run costs 0. The checks run through the effects, so the fakes answer
them in tests; the clock is read through 'Clock' only. The checkout's
origin comes in the input, timed by the wiring through 'timed'. The
token is read through 'Token' and never kept: doctor runs without one.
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

import Data.Aeson (ToJSON)
import Data.Functor (void)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (diffUTCTime)
import Effectful (Eff, (:>))
import GHC.Generics (Generic)
import System.FilePath (takeDirectory, takeFileName, (</>))

import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Data.Text.Encoding.Error qualified as TE

import AgentSessionTools.Clock (Clock, now)
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files, pathExists, removeFile, writeBytes)
import AgentSessionTools.Git (GitExitedData (..), GitFailure (..), GitOutputUnexpectedData (..), GitRead (..))
import AgentSessionTools.GitHub.Types (NextCommand (..), renderRepository)
import AgentSessionTools.Process
    ( Argv (..)
    , Finished (..)
    , Process
    , ProcessFailure (..)
    , ProgramExit (..)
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


-- | The six lines, in check order.
newtype DoctorReport = DoctorReport
    { lines :: [DoctorLine]
    -- ^ One per check, in the checks' order.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON DoctorReport


-- | One doctor line; every line says where it ran and what it cost.
data DoctorLine = DoctorLine
    { check :: DoctorCheck
    -- ^ Which check.
    , ran :: Ran
    -- ^ Where it ran.
    , spent :: Spent
    -- ^ What it cost; 0 for a check that did not run.
    , result :: Result
    -- ^ What it found.
    , note :: Maybe Text
    -- ^ What the check found when there is something to show: a
    -- program's version, the profile's name, the state dir.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON DoctorLine


-- | The checks, in order.
data DoctorCheck
    = -- | A profile matches the checkout's origin.
      ProfileMatchesOrigin
    | -- | gh is logged in to github.com.
      GhLoggedIn
    | -- | gh prints a token.
      TokenReadable
    | -- | The state dir takes a file.
      StateDirWritable
    | -- | git answers @--version@.
      GitPresent
    | -- | gh answers @--version@.
      GhPresent
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON DoctorCheck


-- | Where a check ran.
data Ran
    = -- | On this machine only.
      Local
    | -- | One request to GitHub.
      AtGitHub
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON Ran


-- | What a check cost.
newtype Spent = Milliseconds {unMilliseconds :: Int}
    deriving stock (Eq, Show)
    deriving newtype (ToJSON)


-- | A check's outcome; Broken exits 1.
data Result
    = -- | The check passed.
      Ok
    | -- | The check did not run: why.
      Skip SkipReason
    | -- | The check failed: what, and what to do.
      Broken DoctorFailure
    deriving stock (Eq, Show, Generic)


instance ToJSON Result


-- | Why a check did not run.
data SkipReason
    = -- | The state check needs a profile.
      NoProfileForOrigin
    | -- | The login and token checks need gh.
      GhMissing
    | -- | The profile and state checks need git.
      GitMissing
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON SkipReason


-- | What failed and what to do.
data DoctorFailure = DoctorFailure
    { reason :: DoctorFailureReason
    -- ^ What failed.
    , next :: NextCommand
    -- ^ The command that mends it, or diagnoses it.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON DoctorFailure


-- | The ways a check fails.
data DoctorFailureReason
    = -- | No profile names the checkout's repository: the origin as the
      -- checkout spells it.
      OriginMatchesNoProfile Text
    | -- | The checkout's origin could not be read: the current directory
      -- is in no checkout, the checkout has no @origin@, or git failed
      -- some other way; why, as git said it.
      OriginUnreadable GitFailure
    | -- | @gh auth status@ exited nonzero.
      NotLoggedIn
    | -- | gh printed no token.
      TokenUnreadable
    | -- | gh is installed but could not be started: the system's reason.
      GhNotStartable Text
    | -- | The state dir refused a probe file: the dir.
      StateDirNotWritable FilePath
    | -- | git or gh is not installed: which.
      ProgramMissing Text
    deriving stock (Eq, Show, Generic)


instance ToJSON DoctorFailureReason


-- | Done when no line is broken; the subject failed when one is.
doctorExit :: DoctorReport -> Exit
doctorExit report
    | any (isBroken . (.result)) report.lines = SubjectFailed
    | otherwise = Done
  where
    isBroken = \case
        Broken _ -> True
        Ok -> False
        Skip _ -> False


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
    let ghAnswered = answered gh.value
    login <- whenPresent ghAnswered $ timed $ runProgramWithout ghTokenVariables ghStatusArgv
    token <- whenPresent ghAnswered $ timed $ void <$> readGhToken ghProgram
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
    whenPresent present action = if present then Just <$> action else pure Nothing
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


-- | Whether a program answered @--version@ with exit zero.
answered :: Either ProcessFailure Finished -> Bool
answered = \case
    Right finished -> finished.exit == ExitedZero
    Left _ -> False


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
    GitUnavailable _ -> NextCommand "git --version"
    GitExited exited -> readCommand exited.read
    GitOutputUnexpected unexpected -> readCommand unexpected.read
  where
    -- Doctor's origin comes from the root read, then the origin read.
    readCommand which
        | which == ReadRoot = NextCommand "git rev-parse --show-toplevel"
        | otherwise = NextCommand "git remote get-url origin"


-- | gh is logged in: @gh auth status@ exited zero. Not run when gh did
-- not answer @--version@.
loginLine :: Maybe (Timed (Either ProcessFailure Finished)) -> DoctorLine
loginLine = \case
    Nothing -> skipped GhLoggedIn (Milliseconds 0) GhMissing
    Just status -> case status.value of
        Right finished
            | finished.exit == ExitedZero -> line GhLoggedIn AtGitHub status.spent Ok Nothing
            | otherwise -> line GhLoggedIn AtGitHub status.spent (broken NotLoggedIn ghLogin) Nothing
        Left _ -> skipped GhLoggedIn status.spent GhMissing


-- | The token is readable: gh printed one. Not run when gh did not
-- answer @--version@.
tokenLine :: Maybe (Timed (Either TokenError ())) -> DoctorLine
tokenLine = \case
    Nothing -> skipped TokenReadable (Milliseconds 0) GhMissing
    Just token -> case token.value of
        Right () -> line TokenReadable Local token.spent Ok Nothing
        Left GhNotInstalled -> skipped TokenReadable token.spent GhMissing
        Left (GhNotStarted why) ->
            line TokenReadable Local token.spent (broken (GhNotStartable why) $ NextCommand "gh --version") Nothing
        Left (GhNoToken _) -> line TokenReadable Local token.spent (broken TokenUnreadable ghLogin) Nothing


-- | The state dir is writable: a probe file landed in it and was removed.
stateLine :: DoctorInput -> Maybe (Timed (Either DoctorFailure ())) -> DoctorLine
stateLine input = \case
    Nothing -> case input.origin.value of
        Left (GitUnavailable (ProgramNotFound _)) -> skipped StateDirWritable (Milliseconds 0) GitMissing
        _ -> skipped StateDirWritable (Milliseconds 0) NoProfileForOrigin
    Just probe -> case (input.profile, probe.value) of
        (Just found, Right ()) ->
            line StateDirWritable Local probe.spent Ok $ Just $ T.pack found.stateDir.unStateDir
        (Just _, Left failure) -> line StateDirWritable Local probe.spent (Broken failure) Nothing
        (Nothing, _) -> skipped StateDirWritable probe.spent NoProfileForOrigin


-- | A program is present: @--version@ exited zero; its first line is the
-- note.
presentLine :: DoctorCheck -> Text -> Timed (Either ProcessFailure Finished) -> DoctorLine
presentLine check program version = case version.value of
    Right finished
        | finished.exit == ExitedZero ->
            line check Local version.spent Ok $ Just $ firstLine $ TE.decodeUtf8With TE.lenientDecode finished.stdout
    _ -> line check Local version.spent (broken (ProgramMissing program) $ install program) Nothing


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
-- it: for a permission problem, @chmod@ on the nearest ancestor that
-- exists (the dir itself may not yet); for a full disk, @df@ on that
-- ancestor; for anything else, @mkdir -p@ on the dir.
stateFailure :: (Files :> es) => StateDir -> FileProblem -> Eff es DoctorFailure
stateFailure directory problem = do
    ancestor <- nearestExisting directory.unStateDir
    let next = NextCommand $ case problem of
            NoPermission -> "chmod u+w " <> quoted ancestor
            DiskFull -> "df -h " <> quoted ancestor
            Missing -> "mkdir -p " <> quoted directory.unStateDir
            WrongKind -> "mkdir -p " <> quoted directory.unStateDir
            AlreadyThere -> "mkdir -p " <> quoted directory.unStateDir
            OtherIO _ -> "mkdir -p " <> quoted directory.unStateDir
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
