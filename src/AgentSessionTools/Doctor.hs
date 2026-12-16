{- | @agent-session-tools doctor@: whether this machine can run the tool
here, one line per check, in order: a profile matches the checkout's
origin, gh is logged in, the token is readable, the state dir is
writable, git and gh are present. Every line says where the check ran
and what it cost; a broken line names what to do next. The checks run
through the effects, so the fakes answer them in tests; the clock is
read through 'Clock' only. The two facts read before the checks (the
checkout's origin, the token's status) come in the input, timed by the
wiring through 'timed'. Nothing here uses the token: doctor runs without
one.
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
    , doctorExits

      -- * Running the checks
    , DoctorInput (..)
    , ProfileFound (..)
    , TokenStatus (..)
    , Timed (..)
    , timed
    , doctor
    , ghStatusArgv
    , ghVersionArgv
    , gitVersionArgv
    ) where

import Data.Aeson (ToJSON (..), object, (.=))
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (diffUTCTime)
import Effectful (Eff, (:>))
import GHC.Generics (Generic)
import System.FilePath (takeFileName, (</>))

import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Data.Text.Encoding.Error qualified as TE

import AgentSessionTools.Clock (Clock, now)
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files, removeFile, writeBytes)
import AgentSessionTools.Git (GitFailure (..))
import AgentSessionTools.GitHub.Types (NextCommand (..), renderRepoRef)
import AgentSessionTools.Process
    ( Argv (..)
    , Finished (..)
    , Process
    , ProcessFailure
    , ProgramExit (..)
    , runProgram
    , runProgramWithout
    )
import AgentSessionTools.Process qualified as Process
import AgentSessionTools.Profile (Profile (..), ProfileEntry (..), ProfileName (..), RepoProfile (..), originRepo)
import AgentSessionTools.State (StateDir (..), stateFilePath)
import AgentSessionTools.Token (TokenError (..), ghHost, ghProgram, ghTokenVariables)


-- | The six lines, in check order.
newtype DoctorReport = DoctorReport
    { lines :: [DoctorLine]
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON DoctorReport


-- | One doctor line; every line says where it ran and what it cost.
data DoctorLine = DoctorLine
    { check :: DoctorCheck
    , ran :: Ran
    , spent :: Spent
    , result :: Result
    , note :: Maybe Text
    -- ^ What the check found when there is something to show: a
    -- program's version, the profile's name, the state dir.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON DoctorLine


-- | The checks, in order.
data DoctorCheck
    = ProfileMatchesOrigin
    | GhLoggedIn
    | TokenReadable
    | StateDirWritable
    | GitPresent
    | GhPresent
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
    = Ok
    | Skip SkipReason
    | Broken DoctorFailure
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
    | -- | The profile and state checks need a checkout with an origin.
      NotInCheckout
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON SkipReason


-- | What failed and what to do.
data DoctorFailure = DoctorFailure
    { reason :: DoctorFailureReason
    , next :: NextCommand
    }
    deriving stock (Eq, Show)


-- | The fields as declared; the next command as its text.
instance ToJSON DoctorFailure where
    toJSON failure = object ["reason" .= failure.reason, "next" .= failure.next.unNextCommand]


-- | The ways a check fails.
data DoctorFailureReason
    = -- | The origin as the checkout spells it.
      OriginMatchesNoProfile Text
    | NotLoggedIn
    | TokenUnreadable
    | StateDirNotWritable FilePath
    | -- | git or gh.
      ProgramMissing Text
    deriving stock (Eq, Show, Generic)


instance ToJSON DoctorFailureReason


-- | Done when no line is broken; the subject failed when one is.
doctorExit :: DoctorReport -> Exit
doctorExit report
    | any broken report.lines = SubjectFailed
    | otherwise = Done
  where
    broken l = case l.result of
        Broken _ -> True
        _ -> False


-- | The exits a doctor run ends with: the image of 'doctorExit'.
doctorExits :: [Exit]
doctorExits = [Done, SubjectFailed]


-- | What the checks read before they run: the facts the wiring gathered,
-- each timed by it.
data DoctorInput = DoctorInput
    { origin :: Timed (Either GitFailure Text)
    -- ^ The checkout's origin URL as the checkout spells it, or why git
    -- could not say.
    , profile :: Maybe ProfileFound
    -- ^ The profile the run uses, by @--profile NAME@ or by the origin,
    -- with its state dir; 'Nothing' when there is none, or no checkout.
    , profilesDir :: FilePath
    -- ^ Where profiles live; the next command for a missing one writes
    -- there.
    , token :: Timed TokenStatus
    -- ^ Whether gh gave a token; never the token.
    }


-- | The profile a run uses, and the state dir that goes with it.
data ProfileFound = ProfileFound
    { entry :: ProfileEntry
    , stateDir :: StateDir
    }
    deriving stock (Eq, Show)


-- | Whether a token was read; the token itself is never here.
data TokenStatus
    = TokenRead
    | TokenNotRead TokenError
    deriving stock (Eq, Show)


-- | A value and what reading it cost.
data Timed a = Timed
    { value :: a
    , spent :: Spent
    }
    deriving stock (Eq, Show)


-- | Run an action between two clock reads.
timed :: (Clock :> es) => Eff es a -> Eff es (Timed a)
timed action = do
    before <- now
    value <- action
    after <- now
    pure Timed {value, spent = Milliseconds $ round $ diffUTCTime after before * 1000}


-- | Run the checks: the two versions first, the login when gh answered,
-- the state dir probe when there is a profile; then the lines in order.
doctor :: (Process :> es, Files :> es, Clock :> es) => DoctorInput -> Eff es DoctorReport
doctor input = do
    gh <- timed $ runProgram ghVersionArgv
    git <- timed $ runProgram gitVersionArgv
    login <- case gh.value of
        Right finished
            | ExitedZero <- finished.exit ->
                Just <$> timed (runProgramWithout (map T.pack ghTokenVariables) ghStatusArgv)
        _ -> pure Nothing
    state <- case (input.origin.value, input.profile) of
        (Right _, Just found) -> Just <$> timed (probe found.stateDir)
        _ -> pure Nothing
    pure
        DoctorReport
            { lines =
                [ profileLine input
                , loginLine login
                , tokenLine input.token
                , stateLine input state
                , presentLine GitPresent "git" git
                , presentLine GhPresent "gh" gh
                ]
            }
  where
    probe dir = do
        let file = stateFilePath dir ".doctor-probe"
        written <- writeBytes file ""
        removeFile file
        pure $ either (Left . (.problem)) Right written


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


-- | A profile matches the origin: the profile in use names the
-- checkout's repository.
profileLine :: DoctorInput -> DoctorLine
profileLine input = case input.origin.value of
    Left failure -> skipped ProfileMatchesOrigin input.origin.spent $ originSkip failure
    Right url -> case input.profile of
        Just found
            | originRepo url == Just found.entry.profile.repo.origin ->
                line ProfileMatchesOrigin Local input.origin.spent Ok $
                    Just $
                        "profile " <> found.entry.name.unProfileName
        _ ->
            line
                ProfileMatchesOrigin
                Local
                input.origin.spent
                (Broken $ DoctorFailure (OriginMatchesNoProfile url) $ writeProfile input.profilesDir url)
                Nothing


-- | Why the origin could not be read: git is missing, or the folder is no
-- checkout with an origin.
originSkip :: GitFailure -> SkipReason
originSkip = \case
    GitUnavailable (Process.ProgramMissing _) -> GitMissing
    _ -> NotInCheckout


-- | gh is logged in: @gh auth status@ exited zero.
loginLine :: Maybe (Timed (Either ProcessFailure Finished)) -> DoctorLine
loginLine = \case
    Nothing -> skipped GhLoggedIn (Milliseconds 0) GhMissing
    Just status -> case status.value of
        Right finished | ExitedZero <- finished.exit -> line GhLoggedIn AtGitHub status.spent Ok Nothing
        Right _ -> line GhLoggedIn AtGitHub status.spent (Broken $ DoctorFailure NotLoggedIn ghLogin) Nothing
        Left _ -> skipped GhLoggedIn status.spent GhMissing


-- | The token is readable: gh printed one.
tokenLine :: Timed TokenStatus -> DoctorLine
tokenLine token = case token.value of
    TokenRead -> line TokenReadable Local token.spent Ok Nothing
    TokenNotRead GhNotInstalled -> skipped TokenReadable token.spent GhMissing
    TokenNotRead _ -> line TokenReadable Local token.spent (Broken $ DoctorFailure TokenUnreadable ghLogin) Nothing


-- | The state dir is writable: a probe file landed in it and was removed.
stateLine :: DoctorInput -> Maybe (Timed (Either FileProblem ())) -> DoctorLine
stateLine input = \case
    Nothing -> case input.origin.value of
        Left failure -> skipped StateDirWritable (Milliseconds 0) $ originSkip failure
        Right _ -> skipped StateDirWritable (Milliseconds 0) NoProfileForOrigin
    Just probe -> case (input.profile, probe.value) of
        (Just found, Right ()) -> line StateDirWritable Local probe.spent Ok $ Just $ T.pack found.stateDir.unStateDir
        (Just found, Left problem) ->
            line
                StateDirWritable
                Local
                probe.spent
                ( Broken $
                    DoctorFailure (StateDirNotWritable found.stateDir.unStateDir) $
                        makeWritable problem found.stateDir
                )
                Nothing
        (Nothing, _) -> skipped StateDirWritable probe.spent NoProfileForOrigin


-- | A program is present: @--version@ exited zero; its first line is the
-- note.
presentLine :: DoctorCheck -> Text -> Timed (Either ProcessFailure Finished) -> DoctorLine
presentLine check program version = case version.value of
    Right finished | ExitedZero <- finished.exit -> line check Local version.spent Ok $ Just $ firstLine finished.stdout
    _ -> line check Local version.spent (Broken $ DoctorFailure (ProgramMissing program) $ install program) Nothing
  where
    firstLine = T.strip . T.takeWhile (/= '\n') . TE.decodeUtf8With TE.lenientDecode


-- | A line.
line :: DoctorCheck -> Ran -> Spent -> Result -> Maybe Text -> DoctorLine
line check ran spent result note = DoctorLine {check, ran, spent, result, note}


-- | A line for a check that did not run.
skipped :: DoctorCheck -> Spent -> SkipReason -> DoctorLine
skipped check spent reason = line check Local spent (Skip reason) Nothing


-- | Log in to github.com.
ghLogin :: NextCommand
ghLogin = NextCommand $ "gh auth login --hostname " <> ghHost


-- | Install a program the tool runs.
install :: Text -> NextCommand
install program = NextCommand $ "nix profile install nixpkgs#" <> program


-- | Make the state dir: made when it is missing, made writable when it
-- refuses.
makeWritable :: FileProblem -> StateDir -> NextCommand
makeWritable problem dir = NextCommand $ case problem of
    NoPermission -> "chmod u+w " <> T.pack dir.unStateDir
    _ -> "mkdir -p " <> T.pack dir.unStateDir


-- | Write the smallest profile for the origin: @[repo]@ with the
-- repository the URL names, in a file named after it. From
-- @git\@github.com:example-org/example-repo.git@ the file is
-- @example-repo.toml@ with @origin = "example-org/example-repo"@; a URL
-- the tool does not read keeps its last two path pieces.
writeProfile :: FilePath -> Text -> NextCommand
writeProfile dir url =
    NextCommand $
        "mkdir -p "
            <> T.pack dir
            <> " && printf '[repo]\\norigin = \""
            <> slug
            <> "\"\\n' > "
            <> T.pack (dir </> T.unpack name <> ".toml")
  where
    slug = maybe guess renderRepoRef $ originRepo url
    guess = T.intercalate "/" $ reverse $ take 2 $ reverse $ filter (not . T.null) $ T.split (`elem` [':', '/']) trimmed
    trimmed = T.dropWhileEnd (== '/') $ fromMaybe url $ T.stripSuffix ".git" url
    name = T.pack $ takeFileName $ T.unpack slug
