{- | @doctor@ on the fakes: every check's three outcomes, in the block's
order; the one request counted against the fake's program runs; the
token read through the fake gh; the exits the reports produce tied to
the one exit list; the golden of the @--json@ form; the timing helper on
the fake clock.
-}
module AgentSessionTools.DoctorTest
    ( tests
    ) where

import Data.List (nub, sortOn)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (UTCTime (..), fromGregorian)
import Effectful (runPureEff)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertPlainAscii, assertRight)
import AgentSessionTools.Cli.Doctor (doctorExitHelp, doctorRequests)
import AgentSessionTools.Clock (wait)
import AgentSessionTools.Doctor
    ( DoctorCheck (..)
    , DoctorFailure (..)
    , DoctorFailureReason (..)
    , DoctorInput (..)
    , DoctorLine (..)
    , DoctorReport (..)
    , ProfileFound (..)
    , ProgramExitedData (..)
    , Ran (..)
    , Result (..)
    , SkipReason (..)
    , Spent (..)
    , Timed (..)
    , doctor
    , doctorExit
    , ghStatusArgv
    , ghVersionArgv
    , gitVersionArgv
    , timed
    )
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake
    ( FakeCall (..)
    , World (..)
    , emptyWorld
    , exitedWith
    , runClockFake
    , runFake
    , runFilesFake
    , runProcessFake
    )
import AgentSessionTools.Files (FileProblem (..))
import AgentSessionTools.Git (GitExitedData (..), GitFailure (..), GitOutputUnexpectedData (..), GitRead (..))
import AgentSessionTools.GitHub.Types (NextCommand (..), parseNonZeroExit)
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Process (ProcessFailure (..), ProgramNotStartedData (..))
import AgentSessionTools.Profile (ProfileEntry (..), ProfileName (..), parseProfile)
import AgentSessionTools.Render (renderDoctor)
import AgentSessionTools.State (StateDir (..))
import AgentSessionTools.Token (ghProgram, ghTokenArgv)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Doctor"
        [ testCase "everything answers: six OK lines in the block's order, versions and profile noted, exit 0" $ do
            input <- healthyInput
            (report, calls) <- runDoctor healthy input
            map (.check) report.lines @?= [minBound .. maxBound]
            map (.result) report.lines @?= replicate 6 Ok
            map (.ran) report.lines @?= [Local, AtGitHub, Local, Local, Local, Local]
            map (.note) report.lines
                @?= [Just "profile example", Nothing, Nothing, Just stateDir, Just gitVersion, Just ghVersion]
            map (.spent) report.lines @?= Milliseconds 6 : replicate 5 (Milliseconds 0)
            exitCode (doctorExit report) @?= exitCode Done
            length [() | RanProgram argv <- calls, argv == ghStatusArgv] @?= doctorRequests
            length [() | RanProgram argv <- calls, argv == ghTokenArgv ghProgram] @?= 1
        , testCase "gh missing: the login and token checks skipped at 0 cost, gh never asked, gh present broken" $ do
            input <- healthyInput
            (report, calls) <- runDoctor healthy {programs = Map.delete ghVersionArgv healthy.programs} input
            resultOf GhLoggedIn report @?= Skip GhMissing
            resultOf TokenReadable report @?= Skip GhMissing
            map (.spent) (filter ((`elem` [GhLoggedIn, TokenReadable]) . (.check)) report.lines)
                @?= [Milliseconds 0, Milliseconds 0]
            resultOf GhPresent report
                @?= Broken (DoctorFailure (ProgramMissing "gh") (NextCommand "nix profile install 'nixpkgs#gh'"))
            map (.result) (take 1 report.lines) @?= [Ok]
            exitCode (doctorExit report) @?= exitCode SubjectFailed
            [() | RanProgram argv <- calls, argv `elem` [ghStatusArgv, ghTokenArgv ghProgram]] @?= []
            assertGolden "doctor.json" report
        , testCase
            "gh on the PATH but --version fails: gh present is broken with how, next gh --version; its dependents say gh could not start"
            $ do
                input <- healthyInput
                let exited3 = exitedWith 3 "" "gh: a plugin failed to load\nmore\n"
                (exited, calls) <- runDoctor healthy {programs = Map.insert ghVersionArgv exited3 healthy.programs} input
                resultOf GhPresent exited
                    @?= Broken
                        ( DoctorFailure
                            (ProgramExited ProgramExitedData {program = "gh", code = nonZero 3, line = "gh: a plugin failed to load"})
                            (NextCommand "gh --version")
                        )
                resultOf GhLoggedIn exited @?= Skip GhCouldNotStart
                resultOf TokenReadable exited @?= Skip GhCouldNotStart
                [() | RanProgram argv <- calls, argv `elem` [ghStatusArgv, ghTokenArgv ghProgram]] @?= []
                exitCode (doctorExit exited) @?= exitCode SubjectFailed
                let notStarted = ProgramNotStartedData {program = "gh", why = "why"}
                    crashing = Map.insert ghVersionArgv (Left $ ProgramNotStarted notStarted) healthy.programs
                (crashed, _) <- runDoctor healthy {programs = crashing} input
                resultOf GhPresent crashed
                    @?= Broken (DoctorFailure (ProgramNotStartable notStarted) (NextCommand "gh --version"))
                resultOf GhLoggedIn crashed @?= Skip GhCouldNotStart
                resultOf TokenReadable crashed @?= Skip GhCouldNotStart
        , testCase "not logged in and no token: both lines are broken and name gh auth login as the next command" $ do
            input <- healthyInput
            (report, _) <-
                runDoctor
                    healthy
                        { programs =
                            Map.insert (ghTokenArgv ghProgram) (exitedWith 1 "" "no oauth token\n") $
                                Map.insert ghStatusArgv (exitedWith 1 "" "not logged in\n") healthy.programs
                        }
                    input
            resultOf GhLoggedIn report @?= Broken (DoctorFailure NotLoggedIn login)
            resultOf TokenReadable report @?= Broken (DoctorFailure TokenUnreadable login)
            exitCode (doctorExit report) @?= exitCode SubjectFailed
        , testCase "a gh that cannot start: the token line is broken with the system's reason, not with gh auth login" $ do
            input <- healthyInput
            let notStarted = ProgramNotStartedData {program = "gh", why = "why"}
                crashing = Map.insert (ghTokenArgv ghProgram) (Left $ ProgramNotStarted notStarted) healthy.programs
            (report, _) <- runDoctor healthy {programs = crashing} input
            resultOf TokenReadable report
                @?= Broken (DoctorFailure (ProgramNotStartable notStarted) (NextCommand "gh --version"))
        , testCase
            "no profile matches the origin: the first line is broken, with a command that writes the smallest profile"
            $ do
                input <- healthyInput
                (report, _) <- runDoctor healthy $ withoutProfile input
                resultOf ProfileMatchesOrigin report
                    @?= Broken
                        ( DoctorFailure (OriginMatchesNoProfile origin) $
                            NextCommand $
                                "mkdir -p '"
                                    <> T.pack profilesDir
                                    <> "' && printf '[repository]\\norigin = \"example-org/example-repo\"\\n' > '"
                                    <> T.pack profilesDir
                                    <> "/example-repo.toml'"
                        )
                resultOf StateDirWritable report @?= Skip NoProfileForOrigin
                exitCode (doctorExit report) @?= exitCode SubjectFailed
        , testCase "a named profile for another repository: the first line is broken; its state dir still checked" $ do
            input <- healthyInput
            let otherOrigin = "git@github.com:example-org/other-repo.git"
            (report, _) <- runDoctor healthy input {origin = Timed (Right otherOrigin) (Milliseconds 3)}
            case resultOf ProfileMatchesOrigin report of
                Broken failure -> failure.reason @?= OriginMatchesNoProfile otherOrigin
                other -> assertFailure $ "expected a broken line, got " <> show other
            resultOf StateDirWritable report @?= Ok
        , testCase
            "outside a checkout, or in one with no origin: the profile line is broken, git's own read as the next command; the state check skips as the profile line broken"
            $ do
                input <- healthyInput
                let notRepo = gitExited ReadRoot 128 "fatal: not a git repository"
                    noOrigin = gitExited ReadOrigin 2 "error: No such remote 'origin'"
                    noRepo = withoutProfile input
                (outside, _) <- runDoctor healthy noRepo {origin = Timed (Left notRepo) (Milliseconds 0)}
                resultOf ProfileMatchesOrigin outside @?= brokenOrigin notRepo "git rev-parse --show-toplevel"
                resultOf StateDirWritable outside @?= Skip ProfileLineBroken
                exitCode (doctorExit outside) @?= exitCode SubjectFailed
                (remoteless, _) <- runDoctor healthy noRepo {origin = Timed (Left noOrigin) (Milliseconds 0)}
                resultOf ProfileMatchesOrigin remoteless @?= brokenOrigin noOrigin "git remote get-url origin"
                resultOf StateDirWritable remoteless @?= Skip ProfileLineBroken
        , testCase "git missing: the profile and state checks are skipped, git present broken with the install command" $ do
            input <- healthyInput
            let noGitAtAll = GitUnavailable $ ProgramNotFound "git"
            (noGit, _) <-
                runDoctor
                    healthy {programs = Map.delete gitVersionArgv healthy.programs}
                    (withoutProfile input) {origin = Timed (Left noGitAtAll) (Milliseconds 0)}
            resultOf ProfileMatchesOrigin noGit @?= Skip GitMissing
            resultOf StateDirWritable noGit @?= Skip GitMissing
            resultOf GitPresent noGit
                @?= Broken (DoctorFailure (ProgramMissing "git") (NextCommand "nix profile install 'nixpkgs#git'"))
        , testCase "a git that cannot start, or prints what the tool cannot read, is a broken profile line naming why" $ do
            input <- healthyInput
            let notStarted = GitUnavailable $ ProgramNotStarted ProgramNotStartedData {program = "git", why = "a fault"}
                garbled = GitOutputUnexpected GitOutputUnexpectedData {read = ReadOrigin, why = "nope"}
            (crashed, _) <- runDoctor healthy (withoutProfile input) {origin = Timed (Left notStarted) (Milliseconds 0)}
            resultOf ProfileMatchesOrigin crashed @?= brokenOrigin notStarted "git --version"
            resultOf StateDirWritable crashed @?= Skip ProfileLineBroken
            (unread, _) <- runDoctor healthy (withoutProfile input) {origin = Timed (Left garbled) (Milliseconds 0)}
            resultOf ProfileMatchesOrigin unread @?= brokenOrigin garbled "git remote get-url origin"
            resultOf StateDirWritable unread @?= Skip ProfileLineBroken
        , testCase
            "the state dir refuses the probe: broken; on the nearest existing ancestor, chmod for a permission problem, df for a full disk, ls -ld for a wrong kind or another IO failure"
            $ do
                input <- healthyInput
                let existing = healthy {disk = Map.fromList [("/state/agent-session-tools/other/x", "")]}
                (denied, _) <- runDoctor existing {writeRefused = const $ Just NoPermission} input
                resultOf StateDirWritable denied
                    @?= Broken (DoctorFailure unwritable (NextCommand "chmod u+w '/state/agent-session-tools'"))
                (full, world) <- runDoctorWorld existing {writeRefused = const $ Just DiskFull} input
                resultOf StateDirWritable full
                    @?= Broken (DoctorFailure unwritable (NextCommand "df -h '/state/agent-session-tools'"))
                Map.keys world.disk @?= ["/state/agent-session-tools/other/x"]
                (wrongKind, _) <- runDoctor existing {writeRefused = const $ Just WrongKind} input
                resultOf StateDirWritable wrongKind
                    @?= Broken (DoctorFailure unwritable (NextCommand "ls -ld '/state/agent-session-tools'"))
                (otherIO, _) <- runDoctor existing {writeRefused = const $ Just $ OtherIO "nope"} input
                resultOf StateDirWritable otherIO
                    @?= Broken (DoctorFailure unwritable (NextCommand "ls -ld '/state/agent-session-tools'"))
        , testCase
            ( "a state dir with a quote in its path: the next command's quoting survives the shell (the quote"
                <> " closed, escaped, opened)"
            )
            $ do
                input <- inputWithStateDir quotedDir
                let other = T.unpack quotedDir <> "/agent-session-tools/other/x"
                    own = T.unpack quotedDir <> "/agent-session-tools/example/-srv-example-repo"
                    existing = healthy {disk = Map.fromList [(other, "")]}
                (denied, _) <- runDoctor existing {writeRefused = const $ Just NoPermission} input
                resultOf StateDirWritable denied
                    @?= Broken
                        ( DoctorFailure
                            (StateDirNotWritable own)
                            (NextCommand "chmod u+w '/state/it'\\''s/agent-session-tools'")
                        )
        , testCase "the probe file is removed after a passing check, so the state dir holds only state" $ do
            input <- healthyInput
            (_, world) <- runDoctorWorld healthy input
            Map.keys world.disk @?= []
        , testCase "the exits the reports of this file produce are exactly the help's list, both ways" $ do
            input <- healthyInput
            (passing, _) <- runDoctor healthy input
            (broken, _) <- runDoctor healthy {programs = Map.delete ghVersionArgv healthy.programs} input
            let produced = nub $ map doctorExit [passing, broken]
            sortOn fromEnum produced @?= sortOn fromEnum (map fst doctorExitHelp)
        , testCase "timed: the cost is the clock's reading around the action, in whole milliseconds" $ do
            let (got, _) = runPureEff $ runClockFake start $ timed $ wait 1.5
            got.spent @?= Milliseconds 1500
            got.value @?= ()
        ]
  where
    login = NextCommand "gh auth login --hostname github.com"
    unwritable = StateDirNotWritable $ T.unpack stateDir
    gitVersion = "git version 2.49.0"
    ghVersion = "gh version 2.74.2"
    gitExited which code line = GitExited GitExitedData {read = which, code = nonZero code, line}
    nonZero code = fromMaybe (error "nonzero") $ parseNonZeroExit code
    brokenOrigin failure next = Broken $ DoctorFailure (OriginUnreadable failure) $ NextCommand next


-- | The fake machine: git and gh present, gh logged in with a token.
healthy :: World
healthy =
    emptyWorld
        { programs =
            Map.fromList
                [ (ghVersionArgv, exitedWith 0 "gh version 2.74.2\nhttps://example.com/releases\n" "")
                , (gitVersionArgv, exitedWith 0 "git version 2.49.0\n" "")
                , (ghStatusArgv, exitedWith 0 "" "")
                , (ghTokenArgv ghProgram, exitedWith 0 "gho_fake\n" "")
                ]
        }


-- | The origin of the fake checkout.
origin :: Text
origin = "git@github.com:example-org/example-repo.git"


-- | Where profiles live on the fake machine.
profilesDir :: FilePath
profilesDir = "/config/agent-session-tools/profiles"


-- | The state dir of the example profile for the fake checkout.
stateDir :: Text
stateDir = "/state/agent-session-tools/example/-srv-example-repo"


-- | An input whose every fact is in order: the example profile matched
-- the origin.
healthyInput :: IO DoctorInput
healthyInput = inputWithStateDir "/state"


-- | A state root whose path holds a single quote.
quotedDir :: Text
quotedDir = "/state/it's"


-- | 'healthyInput' with the state dir of the example profile for the
-- fake checkout under the state root given.
inputWithStateDir :: Text -> IO DoctorInput
inputWithStateDir stateRoot = do
    profile <- assertRight $ parseProfile "[repository]\norigin = \"example-org/example-repo\"\n"
    pure
        DoctorInput
            { origin = Timed (Right origin) (Milliseconds 6)
            , profile =
                Just
                    ProfileFound
                        { entry = ProfileEntry (ProfileName "example") profile
                        , stateDir = StateDir $ T.unpack $ stateRoot <> "/agent-session-tools/example/-srv-example-repo"
                        }
            , profilesDir
            }


-- | When the fake clock starts.
start :: UTCTime
start = UTCTime (fromGregorian 2026 12 8) 0


-- | Run @doctor@ on the fakes; what it prints is printable ASCII.
runDoctor :: World -> DoctorInput -> IO (DoctorReport, [FakeCall])
runDoctor world input = do
    let (report, _, calls) = run world input
    assertPlainAscii $ renderDoctor report
    pure (report, calls)


-- | Run @doctor@ on the fakes and keep the world it left.
runDoctorWorld :: World -> DoctorInput -> IO (DoctorReport, World)
runDoctorWorld world input = do
    let (report, world', _) = run world input
    pure (report, world')


-- | The report, the world after, and the calls.
run :: World -> DoctorInput -> (DoctorReport, World, [FakeCall])
run world input =
    let ((report, _), world', calls) = runPureEff $ runFake world $ onFakes $ doctor input
     in (report, world', calls)
  where
    onFakes = runProcessFake . runFilesFake . runClockFake start


-- | The input with no profile for the origin.
withoutProfile :: DoctorInput -> DoctorInput
withoutProfile input = DoctorInput {origin = input.origin, profile = Nothing, profilesDir = input.profilesDir}


-- | The named check's result.
resultOf :: DoctorCheck -> DoctorReport -> Result
resultOf check report = case filter ((== check) . (.check)) report.lines of
    found : _ -> found.result
    [] -> error $ "no line for " <> show check
