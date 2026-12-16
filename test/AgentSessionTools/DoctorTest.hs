{- | @doctor@ on the fakes: every check's three outcomes, in the block's
order; the one request counted against the fake's program runs; the
golden of the @--json@ form; the timing helper on the fake clock.
-}
module AgentSessionTools.DoctorTest
    ( tests
    ) where

import Data.Text (Text)
import Data.Time (UTCTime (..), fromGregorian)
import Effectful (runPureEff)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertPlainAscii, assertRight)
import AgentSessionTools.Cli.Doctor (doctorRequests)
import AgentSessionTools.Clock (wait)
import AgentSessionTools.Doctor
    ( DoctorCheck (..)
    , DoctorFailure (..)
    , DoctorFailureReason (..)
    , DoctorInput (..)
    , DoctorLine (..)
    , DoctorReport (..)
    , ProfileFound (..)
    , Ran (..)
    , Result (..)
    , SkipReason (..)
    , Spent (..)
    , Timed (..)
    , TokenStatus (..)
    , doctor
    , doctorExit
    , doctorExits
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
import AgentSessionTools.Git (GitFailure (..), GitRead (..))
import AgentSessionTools.GitHub.Types (NextCommand (..), mkNonZeroExit)
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Process qualified as Process
import AgentSessionTools.Profile (ProfileEntry (..), ProfileName (..), parseProfile)
import AgentSessionTools.Render (renderDoctor)
import AgentSessionTools.State (StateDir (..))
import AgentSessionTools.Token (TokenError (..))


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
            map (.spent) report.lines
                @?= [Milliseconds 6, Milliseconds 0, Milliseconds 55, Milliseconds 0, Milliseconds 0, Milliseconds 0]
            exitCode (doctorExit report) @?= exitCode Done
            map exitCode doctorExits @?= map exitCode [Done, SubjectFailed]
            length [() | RanProgram argv <- calls, argv == ghStatusArgv] @?= doctorRequests
        , testCase "gh missing: the login and token checks skipped, gh auth status never run, gh present broken" $ do
            input <- healthyInput
            (report, calls) <-
                runDoctor
                    healthy {programs = Map.delete ghVersionArgv healthy.programs}
                    input {token = Timed (TokenNotRead GhNotInstalled) (Milliseconds 1)}
            resultOf GhLoggedIn report @?= Skip GhMissing
            resultOf TokenReadable report @?= Skip GhMissing
            resultOf GhPresent report
                @?= Broken (DoctorFailure (ProgramMissing "gh") (NextCommand "nix profile install nixpkgs#gh"))
            map (.result) (take 1 report.lines) @?= [Ok]
            exitCode (doctorExit report) @?= exitCode SubjectFailed
            [() | RanProgram argv <- calls, argv == ghStatusArgv] @?= []
            assertGolden "doctor.json" report
        , testCase "not logged in and no token: both lines are broken and name gh auth login as the next command" $ do
            input <- healthyInput
            (report, _) <-
                runDoctor
                    healthy
                        { programs = Map.insert ghStatusArgv (exitedWith 1 "" "not logged in\n") healthy.programs
                        }
                    input {token = Timed (TokenNotRead $ GhNoToken 1) (Milliseconds 2)}
            resultOf GhLoggedIn report @?= Broken (DoctorFailure NotLoggedIn login)
            resultOf TokenReadable report @?= Broken (DoctorFailure TokenUnreadable login)
            exitCode (doctorExit report) @?= exitCode SubjectFailed
        , testCase
            "no profile matches the origin: the first line is broken, with a command that writes the smallest profile"
            $ do
                input <- healthyInput
                (report, _) <- runDoctor healthy $ withoutProfile input
                resultOf ProfileMatchesOrigin report
                    @?= Broken
                        ( DoctorFailure (OriginMatchesNoProfile origin) $
                            NextCommand $
                                "mkdir -p "
                                    <> T.pack profilesDir
                                    <> " && printf '[repo]\\norigin = \"example-org/example-repo\"\\n' > "
                                    <> T.pack profilesDir
                                    <> "/example-repo.toml"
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
            "not in a checkout: the profile and state checks are skipped; git missing: skipped so, git present broken"
            $ do
                input <- healthyInput
                let notRepo = GitExited ReadRoot code128 "fatal: not a git repository"
                    code128 = either (error . T.unpack) id $ mkNonZeroExit 128
                    noGitAtAll = GitUnavailable $ Process.ProgramMissing "git"
                    noRepo = withoutProfile input
                (outside, _) <- runDoctor healthy noRepo {origin = Timed (Left notRepo) (Milliseconds 0)}
                resultOf ProfileMatchesOrigin outside @?= Skip NotInCheckout
                resultOf StateDirWritable outside @?= Skip NotInCheckout
                exitCode (doctorExit outside) @?= exitCode Done
                (noGit, _) <-
                    runDoctor
                        healthy {programs = Map.delete gitVersionArgv healthy.programs}
                        (withoutProfile input) {origin = Timed (Left noGitAtAll) (Milliseconds 0)}
                resultOf ProfileMatchesOrigin noGit @?= Skip GitMissing
                resultOf StateDirWritable noGit @?= Skip GitMissing
                resultOf GitPresent noGit
                    @?= Broken (DoctorFailure (ProgramMissing "git") (NextCommand "nix profile install nixpkgs#git"))
        , testCase "the state dir refuses the probe: broken, with chmod for a permission problem, else mkdir" $ do
            input <- healthyInput
            (denied, _) <- runDoctor healthy {writeRefused = const $ Just NoPermission} input
            resultOf StateDirWritable denied
                @?= Broken (DoctorFailure unwritable (NextCommand $ "chmod u+w " <> stateDir))
            (other, world) <- runDoctorWorld healthy {writeRefused = const $ Just DiskFull} input
            resultOf StateDirWritable other
                @?= Broken (DoctorFailure unwritable (NextCommand $ "mkdir -p " <> stateDir))
            Map.keys world.disk @?= []
        , testCase "the probe file is removed after a passing check, so the state dir holds only state" $ do
            input <- healthyInput
            (_, world) <- runDoctorWorld healthy input
            Map.keys world.disk @?= []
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


-- | The fake machine: git and gh present, gh logged in.
healthy :: World
healthy =
    emptyWorld
        { programs =
            Map.fromList
                [ (ghVersionArgv, exitedWith 0 "gh version 2.74.2\nhttps://example.com/releases\n" "")
                , (gitVersionArgv, exitedWith 0 "git version 2.49.0\n" "")
                , (ghStatusArgv, exitedWith 0 "" "")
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
-- the origin, the token read.
healthyInput :: IO DoctorInput
healthyInput = do
    profile <- assertRight $ parseProfile "[repo]\norigin = \"example-org/example-repo\"\n"
    pure
        DoctorInput
            { origin = Timed (Right origin) (Milliseconds 6)
            , profile =
                Just
                    ProfileFound
                        { entry = ProfileEntry (ProfileName "example") profile
                        , stateDir = StateDir $ T.unpack stateDir
                        }
            , profilesDir
            , token = Timed TokenRead (Milliseconds 55)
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
withoutProfile i = DoctorInput {origin = i.origin, profile = Nothing, profilesDir = i.profilesDir, token = i.token}


-- | The named check's result.
resultOf :: DoctorCheck -> DoctorReport -> Result
resultOf check report = case filter ((== check) . (.check)) report.lines of
    l : _ -> l.result
    [] -> error $ "no line for " <> show check
