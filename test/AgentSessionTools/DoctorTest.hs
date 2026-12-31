{- | @doctor@ on the fakes: every check's three outcomes, in the checks'
order; the one request counted against the fake's program runs; the
token read through the fake gh; the exits the reports produce tied to
the one exit list; the goldens of the @--json@ form; the timing helper
on the fake clock, and the cost of every line doctor times on a clock
that steps.

Coverage gap: two lines of the wiring
("Console.AgentSessionTools.Command.Doctor", @runDoctor@) are outside
the suite's reach, as every wiring module is: @stateDir <- liftIO $
stateDirectory entry.name checkout.root@, the state dir from the
profile's name and the checkout root, and @root = checkout.root@, the
checkout root handed in 'ProfileFound', from which @doctor@ resolves
the gate log dir. A wiring that handed the working directory instead
would pass the suite; a doctor run from a subdirectory @sub@ of the
checkout would then print @\<checkout-key\>-sub@ where @gate launch@
writes under @\<checkout-key\>@. A live doctor run, made by hand at the
close of the change that added these two lines, checked the two wiring
lines: from a subdirectory of a checkout, doctor's @state dir writable@
note is the dir that holds the @gates/@ dir where @gate launch@ keeps
its record, and its @gate log dir writable@ note is the dir of the log
path @gate launch@ prints.
-}
module AgentSessionTools.DoctorTest
    ( tests
    ) where

import Control.Applicative ((<|>))
import Data.List (nub, sortOn)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (NominalDiffTime, UTCTime (..), fromGregorian)
import Effectful (runPureEff)
import System.FilePath (takeDirectory)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, assertFailure, testCase, (@?=))

import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertPlainAscii, assertRight)
import AgentSessionTools.Build (root)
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
    , runClockFakeStepping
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
        [ testCase
            ( "everything answers: seven OK lines in the checks' order, versions, profile and dirs noted,"
                <> " exit 0"
            )
            $ do
                input <- healthyInput
                (report, calls) <- runDoctor healthy input
                map (.check) report.lines @?= [minBound .. maxBound]
                map (.result) report.lines @?= replicate 7 Ok
                map (.ran) report.lines @?= [Local, AtGitHub, Local, Local, Local, Local, Local]
                map (.note) report.lines
                    @?= [ Just "profile example"
                        , Nothing
                        , Nothing
                        , Just stateDir
                        , Just gitVersion
                        , Just ghVersion
                        , Just exampleGateLogDir
                        ]
                map (.spent) report.lines @?= Milliseconds 6 : replicate 6 (Milliseconds 0)
                exitCode (doctorExit report) @?= exitCode Done
                length [() | RanProgram argv <- calls, argv == ghStatusArgv] @?= doctorRequests
                length [() | RanProgram argv <- calls, argv == ghTokenArgv ghProgram] @?= 1
        , testCase
            ( "every line doctor times costs its clock reading, the origin's 6 ms coming from the input in each run:"
                <> " on a clock stepping 5 ms per read each timed line costs 5 ms, again with both dir probes"
                <> " refused and again with the login, token and git lines broken; without a [gate] table the"
                <> " skipped gate log dir line costs 0"
            )
            $ do
                -- The origin's 6 ms comes from the input, timed by the wiring. The fake clock never moves on
                -- its own, so a line that reports 0 in place of its reading would pass; this clock steps on
                -- every read.
                withTable <- healthyInput >>= runDoctorStepping 0.005 healthy
                map (.spent) withTable.lines @?= Milliseconds 6 : replicate 6 (Milliseconds 5)
                -- Both dirs refuse, so both broken lines are on the stepping clock; each dir's seeded file
                -- makes its agent-session-tools dir the nearest existing ancestor.
                let bothRefused path =
                        refusedIn (T.unpack stateDir) NoPermission path <|> gateRefusedWith NoPermission path
                    bothRefusedWorld =
                        healthy
                            { disk = Map.insert "/state/agent-session-tools/other/x" "" gateAncestorSeeded.disk
                            , writeRefused = bothRefused
                            }
                refused <- healthyInput >>= runDoctorStepping 0.005 bothRefusedWorld
                resultOf StateDirWritable refused
                    @?= Broken
                        (DoctorFailure stateDirUnwritable $ NextCommand "chmod u+wx '/state/agent-session-tools'")
                resultOf GateLogDirWritable refused
                    @?= Broken (DoctorFailure gateLogDirUnwritable $ NextCommand $ "chmod u+wx " <> quotedAncestor)
                map (.spent) refused.lines @?= Milliseconds 6 : replicate 6 (Milliseconds 5)
                -- gh not logged in, no token and git's --version exiting nonzero: the three broken lines are
                -- on the stepping clock too.
                let brokenPrograms =
                        Map.insert gitVersionArgv (exitedWith 1 "" "git: a fault\n") $
                            Map.insert (ghTokenArgv ghProgram) (exitedWith 1 "" "no oauth token\n") $
                                Map.insert ghStatusArgv (exitedWith 1 "" "not logged in\n") healthy.programs
                broken <- healthyInput >>= runDoctorStepping 0.005 healthy {programs = brokenPrograms}
                [line.check | line <- broken.lines, Broken _ <- [line.result]]
                    @?= [GhLoggedIn, TokenReadable, GitPresent]
                map (.spent) broken.lines @?= Milliseconds 6 : replicate 6 (Milliseconds 5)
                withoutTable <- inputWithoutGateTable >>= runDoctorStepping 0.005 healthy
                map (.spent) withoutTable.lines @?= Milliseconds 6 : replicate 5 (Milliseconds 5) <> [Milliseconds 0]
        , testCase
            ( "gh missing: the login and token checks skipped at 0 cost, gh never asked for its login or token,"
                <> " gh present broken"
            )
            $ do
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
            ( "gh on the PATH but --version fails: exiting 3, gh present is broken with the exit and gh's first"
                <> " stderr line; not started, it is broken with why gh could not start; either way next"
                <> " gh --version, and its dependents say gh could not start"
            )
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
        , testCase
            ( "a token read whose gh cannot start: the token line is broken with the system's reason, not with gh"
                <> " auth login"
            )
            $ do
                input <- healthyInput
                let notStarted = ProgramNotStartedData {program = "gh", why = "why"}
                    crashing = Map.insert (ghTokenArgv ghProgram) (Left $ ProgramNotStarted notStarted) healthy.programs
                (report, _) <- runDoctor healthy {programs = crashing} input
                resultOf TokenReadable report
                    @?= Broken (DoctorFailure (ProgramNotStartable notStarted) (NextCommand "gh --version"))
        , testCase
            ( "no profile matches the origin: the first line is broken, with a command that writes the smallest"
                <> " profile; the state and gate log dir checks skip with the reason `no profile for this origin`"
            )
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
                resultOf GateLogDirWritable report @?= Skip NoProfileForOrigin
                exitCode (doctorExit report) @?= exitCode SubjectFailed
        , testCase
            ( "a named profile for another repository: the first line is broken; its dirs still checked, the gate"
                <> " log dir under that profile's own name"
            )
            $ do
                input <- healthyInput
                let otherOrigin = "git@github.com:example-org/other-repo.git"
                    -- The profile is named `Other`, not `example`, so a gate log dir built from a fixed name,
                    -- or from the name lowercased, fails the note's pin.
                    named found =
                        ProfileFound
                            { entry = ProfileEntry (ProfileName "Other") found.entry.profile
                            , stateDir = found.stateDir
                            , root = found.root
                            }
                    otherInput =
                        input {origin = Timed (Right otherOrigin) (Milliseconds 3), profile = named <$> input.profile}
                (report, _) <- runDoctor healthy otherInput
                case resultOf ProfileMatchesOrigin report of
                    Broken failure -> failure.reason @?= OriginMatchesNoProfile otherOrigin
                    other -> assertFailure $ "expected a broken line, got " <> show other
                resultOf StateDirWritable report @?= Ok
                resultOf GateLogDirWritable report @?= Ok
                noteOf GateLogDirWritable report @?= Just "/tmp/agent-session-tools/Other/-srv-example-repo"
        , testCase
            ( "outside a checkout, or in one with no origin: the profile line is broken, git's own read as the"
                <> " next command; the state and gate log dir checks skip with the reason `the profile line is broken`"
            )
            $ do
                input <- healthyInput
                let notRepo = gitExited ReadRoot 128 "fatal: not a git repository"
                    noOrigin = gitExited ReadOrigin 2 "error: No such remote 'origin'"
                    noRepo = withoutProfile input
                (outside, _) <- runDoctor healthy noRepo {origin = Timed (Left notRepo) (Milliseconds 0)}
                resultOf ProfileMatchesOrigin outside @?= brokenOrigin notRepo "git rev-parse --show-toplevel"
                resultOf StateDirWritable outside @?= Skip ProfileLineBroken
                resultOf GateLogDirWritable outside @?= Skip ProfileLineBroken
                exitCode (doctorExit outside) @?= exitCode SubjectFailed
                (remoteless, _) <- runDoctor healthy noRepo {origin = Timed (Left noOrigin) (Milliseconds 0)}
                resultOf ProfileMatchesOrigin remoteless @?= brokenOrigin noOrigin "git remote get-url origin"
                resultOf StateDirWritable remoteless @?= Skip ProfileLineBroken
                resultOf GateLogDirWritable remoteless @?= Skip ProfileLineBroken
        , testCase
            ( "git missing: the profile, state and gate log dir checks are skipped, git present broken with the"
                <> " install command"
            )
            $ do
                input <- healthyInput
                let noGitAtAll = GitUnavailable $ ProgramNotFound "git"
                (noGit, _) <-
                    runDoctor
                        healthy {programs = Map.delete gitVersionArgv healthy.programs}
                        (withoutProfile input) {origin = Timed (Left noGitAtAll) (Milliseconds 0)}
                resultOf ProfileMatchesOrigin noGit @?= Skip GitMissing
                resultOf StateDirWritable noGit @?= Skip GitMissing
                resultOf GateLogDirWritable noGit @?= Skip GitMissing
                resultOf GitPresent noGit
                    @?= Broken (DoctorFailure (ProgramMissing "git") (NextCommand "nix profile install 'nixpkgs#git'"))
        , testCase
            ( "a git that cannot start, or prints what the tool cannot read, is a broken profile line naming why;"
                <> " the state and gate log dir checks skip with the reason `the profile line is broken`"
            )
            $ do
                input <- healthyInput
                let notStarted =
                        GitUnavailable $ ProgramNotStarted ProgramNotStartedData {program = "git", why = "a fault"}
                    garbled = GitOutputUnexpected GitOutputUnexpectedData {read = ReadOrigin, why = "nope"}
                    noRepo = withoutProfile input
                (crashed, _) <- runDoctor healthy noRepo {origin = Timed (Left notStarted) (Milliseconds 0)}
                resultOf ProfileMatchesOrigin crashed @?= brokenOrigin notStarted "git --version"
                resultOf StateDirWritable crashed @?= Skip ProfileLineBroken
                resultOf GateLogDirWritable crashed @?= Skip ProfileLineBroken
                (unread, _) <- runDoctor healthy noRepo {origin = Timed (Left garbled) (Milliseconds 0)}
                resultOf ProfileMatchesOrigin unread @?= brokenOrigin garbled "git remote get-url origin"
                resultOf StateDirWritable unread @?= Skip ProfileLineBroken
                resultOf GateLogDirWritable unread @?= Skip ProfileLineBroken
        , testCase
            ( "the state dir refuses the probe: broken; on the nearest existing ancestor, chmod u+wx for a"
                <> " permission problem, df for a full disk, ls -ld for a wrong kind or another IO failure"
            )
            $ do
                -- No [gate] table, so only the state probe writes; the disk assertion below sees its writes alone.
                input <- inputWithoutGateTable
                -- The seeded file makes /state/agent-session-tools the nearest existing ancestor of the state
                -- dir, which the next commands name.
                let existing = healthy {disk = Map.fromList [("/state/agent-session-tools/other/x", "")]}
                    refusedWith = refusedIn $ T.unpack stateDir
                (denied, _) <- runDoctor existing {writeRefused = refusedWith NoPermission} input
                resultOf StateDirWritable denied
                    @?= Broken
                        (DoctorFailure stateDirUnwritable (NextCommand "chmod u+wx '/state/agent-session-tools'"))
                (full, world) <- runDoctorWorld existing {writeRefused = refusedWith DiskFull} input
                resultOf StateDirWritable full
                    @?= Broken (DoctorFailure stateDirUnwritable (NextCommand "df -h '/state/agent-session-tools'"))
                -- A refused probe leaves no file behind: the disk holds the seeded file alone.
                Map.keys world.disk @?= ["/state/agent-session-tools/other/x"]
                (wrongKind, _) <- runDoctor existing {writeRefused = refusedWith WrongKind} input
                resultOf StateDirWritable wrongKind
                    @?= Broken (DoctorFailure stateDirUnwritable (NextCommand "ls -ld '/state/agent-session-tools'"))
                (otherIO, _) <- runDoctor existing {writeRefused = refusedWith $ OtherIO "nope"} input
                resultOf StateDirWritable otherIO
                    @?= Broken (DoctorFailure stateDirUnwritable (NextCommand "ls -ld '/state/agent-session-tools'"))
        , testCase
            ( "a state dir with a quote in its path: every next command quotes it so the shell reads it whole"
                <> " (the quote closed, escaped, opened), by enumeration of the file problems; the gate log dir"
                <> " line, not refused, still runs and is OK"
            )
            $ do
                input <- inputWithGateTable quotedDir
                -- The seeded file makes the quoted root's agent-session-tools dir the nearest existing
                -- ancestor of the state dir, which the ancestor commands name.
                let other = T.unpack quotedDir <> "/agent-session-tools/other/x"
                    own = T.unpack quotedDir <> "/agent-session-tools/example/-srv-example-repo"
                    existing = healthy {disk = Map.fromList [(other, "")]}
                    refusedWith = refusedIn own
                    onAncestor command = command <> " '/state/it'\\''s/agent-session-tools'"
                    onDir command = command <> " '/state/it'\\''s/agent-session-tools/example/-srv-example-repo'"
                    table =
                        [ (NoPermission, onAncestor "chmod u+wx")
                        , (DiskFull, onAncestor "df -h")
                        , (WrongKind, onAncestor "ls -ld")
                        , (OtherIO "nope", onAncestor "ls -ld")
                        , (Missing, onDir "mkdir -p")
                        , (AlreadyThere, onDir "mkdir -p")
                        ]
                mapM_
                    ( \(problem, next) -> do
                        (report, _) <- runDoctor existing {writeRefused = refusedWith problem} input
                        assertEqual (show problem) (Broken $ DoctorFailure (DirNotWritable own) $ NextCommand next) $
                            resultOf StateDirWritable report
                        assertEqual (show problem <> ", the gate log dir line") Ok $ resultOf GateLogDirWritable report
                    )
                    table
        , testCase
            ( "the probe file is removed after a passing state dir check, with or without a [gate] table, so"
                <> " the state dir holds only state"
            )
            $ do
                -- Without a [gate] table the state probe alone writes, so the whole disk is read.
                input <- inputWithoutGateTable
                (_, world) <- runDoctorWorld healthy input
                Map.keys world.disk @?= []
                -- With one, both probes write; the state dir's files are read alone.
                (_, gated) <- healthyInput >>= runDoctorWorld healthy
                filter ((== T.unpack stateDir) . takeDirectory) (Map.keys gated.disk) @?= []
        , testCase
            ( "no [gate] table: the gate log dir line is present and skipped at 0 cost, the other six OK, the"
                <> " verdict counts the skip, exit 0"
            )
            $ do
                input <- inputWithoutGateTable
                (report, _) <- runDoctor healthy input
                map (.check) report.lines @?= [minBound .. maxBound]
                resultOf GateLogDirWritable report @?= Skip NoGateTable
                map (.spent) (filter ((== GateLogDirWritable) . (.check)) report.lines) @?= [Milliseconds 0]
                map (.result) (filter ((/= GateLogDirWritable) . (.check)) report.lines) @?= replicate 6 Ok
                T.takeWhile (/= '\n') (renderDoctor report) @?= "OK: 6 checks passed, 1 check skipped"
                exitCode (doctorExit report) @?= exitCode Done
                assertGolden "doctor-no-gate-table.json" report
        , testCase
            ( "only the gate log dir refuses the probe: broken with the next command for the cause (chmod u+wx"
                <> " on the nearest existing ancestor, df on it, mkdir -p on the dir), the state dir still OK"
            )
            $ do
                input <- healthyInput
                (denied, _) <- runDoctor gateAncestorSeeded {writeRefused = gateRefusedWith NoPermission} input
                resultOf GateLogDirWritable denied
                    @?= Broken (DoctorFailure gateLogDirUnwritable $ NextCommand $ "chmod u+wx " <> quotedAncestor)
                resultOf StateDirWritable denied @?= Ok
                exitCode (doctorExit denied) @?= exitCode SubjectFailed
                assertGolden "doctor-gate-refused.json" denied
                (full, _) <- runDoctor gateAncestorSeeded {writeRefused = gateRefusedWith DiskFull} input
                resultOf GateLogDirWritable full
                    @?= Broken (DoctorFailure gateLogDirUnwritable $ NextCommand $ "df -h " <> quotedAncestor)
                resultOf StateDirWritable full @?= Ok
                (missing, _) <- runDoctor gateAncestorSeeded {writeRefused = gateRefusedWith Missing} input
                resultOf GateLogDirWritable missing
                    @?= Broken (DoctorFailure gateLogDirUnwritable $ NextCommand $ "mkdir -p " <> quotedGateLogDir)
                resultOf StateDirWritable missing @?= Ok
        , testCase
            ( "every file problem through the gate log dir's next command, by enumeration: chmod u+wx, df -h"
                <> " and ls -ld on the nearest existing ancestor, mkdir -p on the dir for missing and already there"
            )
            $ do
                input <- healthyInput
                let onAncestor command = command <> " " <> quotedAncestor
                    onDir command = command <> " " <> quotedGateLogDir
                    table =
                        [ (NoPermission, onAncestor "chmod u+wx")
                        , (DiskFull, onAncestor "df -h")
                        , (WrongKind, onAncestor "ls -ld")
                        , (OtherIO "nope", onAncestor "ls -ld")
                        , (Missing, onDir "mkdir -p")
                        , -- The disk's already-exists error on the write: mkdir -p passes on a dir, fails on a file.
                          (AlreadyThere, onDir "mkdir -p")
                        ]
                mapM_
                    ( \(problem, next) -> do
                        (report, _) <- runDoctor gateAncestorSeeded {writeRefused = gateRefusedWith problem} input
                        assertEqual (show problem) (Broken $ DoctorFailure gateLogDirUnwritable $ NextCommand next) $
                            resultOf GateLogDirWritable report
                    )
                    table
        , testCase "a gate log dir that exists and refuses the probe is its own nearest existing ancestor" $ do
            input <- healthyInput
            let build = T.unpack exampleGateLogDir <> "/build.log"
                existing = healthy {disk = Map.fromList [(build, "EXIT=0\n")]}
            (denied, _) <- runDoctor existing {writeRefused = gateRefusedWith NoPermission} input
            resultOf GateLogDirWritable denied
                @?= Broken (DoctorFailure gateLogDirUnwritable $ NextCommand $ "chmod u+wx " <> quotedGateLogDir)
        , testCase
            ( "a gate log dir with a carriage return in its path: the report keeps it exact in the note, in the"
                <> " reason's dir and in the next command of every file problem, so the --json form carries the dir"
                <> " as it is"
            )
            $ do
                -- The TOML escape `\r` puts a carriage return in the profile's log-dir.
                input <- inputWith "/state" $ profileWithGateAt "/tmp/a\\rb"
                let controlDir = "/tmp/a\rb/agent-session-tools/example/-srv-example-repo"
                    -- The seeded file makes /tmp/a<CR>b/agent-session-tools the nearest existing ancestor.
                    seeded = healthy {disk = Map.fromList [("/tmp/a\rb/agent-session-tools/other/x", "")]}
                    onAncestor command = command <> " '/tmp/a\rb/agent-session-tools'"
                    onDir command = command <> " '" <> T.pack controlDir <> "'"
                    -- Every file problem, as the gate log dir's enumeration case above runs them.
                    table =
                        [ (NoPermission, onAncestor "chmod u+wx")
                        , (DiskFull, onAncestor "df -h")
                        , (WrongKind, onAncestor "ls -ld")
                        , (OtherIO "nope", onAncestor "ls -ld")
                        , (Missing, onDir "mkdir -p")
                        , (AlreadyThere, onDir "mkdir -p")
                        ]
                -- runDoctorWorld, since runDoctor asserts the text form ASCII and the next command keeps the
                -- carriage return (the text form's fold is RenderTest's claim).
                (passing, _) <- runDoctorWorld seeded input
                noteOf GateLogDirWritable passing @?= Just (T.pack controlDir)
                mapM_
                    ( \(problem, next) -> do
                        (report, _) <- runDoctorWorld seeded {writeRefused = refusedIn controlDir problem} input
                        assertEqual
                            (show problem)
                            (Broken $ DoctorFailure (DirNotWritable controlDir) $ NextCommand next)
                            (resultOf GateLogDirWritable report)
                    )
                    table
        , testCase
            ( "the gate log dir's probe file is removed after a passing check, so the dir holds only logs (the"
                <> " assertion reads the gate log dir's files alone; the state probe's removal is the state case's"
                <> " claim)"
            )
            $ do
                input <- healthyInput
                let build = T.unpack exampleGateLogDir <> "/build.log"
                (_, world) <- runDoctorWorld healthy {disk = Map.fromList [(build, "EXIT=0\n")]} input
                filter ((== T.unpack exampleGateLogDir) . takeDirectory) (Map.keys world.disk) @?= [build]
        , testCase "a passing and a broken report produce exactly the help's exit list" $ do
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
    stateDirUnwritable = DirNotWritable $ T.unpack stateDir
    gateLogDirUnwritable = DirNotWritable $ T.unpack exampleGateLogDir
    -- The seeded file makes /tmp/agent-session-tools the nearest existing ancestor of the gate log dir,
    -- which the next commands name; the state dir's probe is not refused, so its line stays OK.
    gateAncestorSeeded = healthy {disk = Map.fromList [("/tmp/agent-session-tools/other/x", "")]}
    -- A disk that refuses, with the problem, every write directly under the dir: the probe file's.
    refusedIn dir problem path = if takeDirectory path == dir then Just problem else Nothing
    gateRefusedWith = refusedIn $ T.unpack exampleGateLogDir
    -- The next commands' paths, single-quoted for the shell.
    quotedAncestor = "'/tmp/agent-session-tools'"
    quotedGateLogDir = "'" <> exampleGateLogDir <> "'"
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


-- | The gate log dir of the example profile for the fake checkout: its
-- @[gate] log-dir@ with the profile's name and the checkout key, the
-- worked example of 'AgentSessionTools.Gate.logDirectory'.
exampleGateLogDir :: Text
exampleGateLogDir = "/tmp/agent-session-tools/example/-srv-example-repo"


-- | An input whose every fact is in order: the example profile, with its
-- @[gate]@ table, matched the origin; its state dir under @/state@.
healthyInput :: IO DoctorInput
healthyInput = inputWithGateTable "/state"


-- | 'healthyInput' with a profile that has no @[gate]@ table.
inputWithoutGateTable :: IO DoctorInput
inputWithoutGateTable = inputWith "/state" repositoryTable


-- | The example profile's @[repository]@ table, which matches the origin.
repositoryTable :: Text
repositoryTable = "[repository]\norigin = \"example-org/example-repo\"\n"


-- | 'repositoryTable' with a @[gate]@ table whose log dir is @/tmp@.
profileWithGate :: Text
profileWithGate = profileWithGateAt "/tmp"


-- | 'repositoryTable' with a @[gate]@ table whose log dir is the TOML
-- string given, its escapes read as TOML reads them (@\\r@ is a
-- carriage return).
profileWithGateAt :: Text -> Text
profileWithGateAt logDir =
    repositoryTable <> "[gate]\nlog-dir = \"" <> logDir <> "\"\npoll-seconds = 15\nbound-seconds = 540\n"


-- | A state root whose path holds a single quote.
quotedDir :: Text
quotedDir = "/state/it's"


-- | An input whose example profile has a @[gate]@ table and was found
-- for the fake checkout; the input's state dir is under the state root
-- given.
inputWithGateTable :: Text -> IO DoctorInput
inputWithGateTable stateRoot = inputWith stateRoot profileWithGate


-- | An input with the example profile parsed from the text given, found
-- for the fake checkout, its state dir under the state root given.
inputWith :: Text -> Text -> IO DoctorInput
inputWith stateRoot profileText = do
    profile <- assertRight $ parseProfile profileText
    pure
        DoctorInput
            { origin = Timed (Right origin) (Milliseconds 6)
            , profile =
                Just
                    ProfileFound
                        { entry = ProfileEntry (ProfileName "example") profile
                        , stateDir = StateDir $ T.unpack $ stateRoot <> "/agent-session-tools/example/-srv-example-repo"
                        , root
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


-- | Run @doctor@ on the fakes with a clock that moves on by the step
-- on every read, so the cost of every line doctor times is the step.
runDoctorStepping :: NominalDiffTime -> World -> DoctorInput -> IO DoctorReport
runDoctorStepping step world input = do
    let ((report, _), _, _) = runPureEff $ runFake world $ onFakes $ doctor input
        onFakes = runProcessFake . runFilesFake . runClockFakeStepping step start
    pure report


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
resultOf check report = found.result
  where
    found = lineOf check report


-- | The named check's note.
noteOf :: DoctorCheck -> DoctorReport -> Maybe Text
noteOf check report = found.note
  where
    found = lineOf check report


-- | The named check's line.
lineOf :: DoctorCheck -> DoctorReport -> DoctorLine
lineOf check report = case filter ((== check) . (.check)) report.lines of
    found : _ -> found
    [] -> error $ "no line for " <> show check
