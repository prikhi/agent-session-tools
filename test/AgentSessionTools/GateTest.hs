{- | The gate commands on the fakes, through the public surface alone
(the pure decisions are "AgentSessionTools.Gate.DecisionsTest", inside
the fence): the record through its codec, with a property where it
round-trips and the golden of its file; the supervisor's argv and the
paths; and each command on the fakes, whose disk holds the records, the
logs and the process-table lines, whose process answers the detached
start and the logged run from scripts, and whose clock advances by each
wait: one case per liveness, per refusal and per error constructor,
through the command; the exits the reports and refusals produce tied to
each command's help list; a golden per report's JSON form. The header
lines are spelled here as literals, a second spelling of the form the
decisions test pins.
-}
module AgentSessionTools.GateTest
    ( tests
    ) where

import Data.Aeson (Value)
import Data.ByteString (ByteString)
import Data.List (nub, sortOn)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (NominalDiffTime, UTCTime (..), fromGregorian)
import Effectful (Eff, runPureEff)
import Effectful.State.Static.Local (State)
import Hedgehog (Gen, forAll, property, (===))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))
import Test.Tasty.Hedgehog (testProperty)

import Data.Aeson qualified as Aeson
import Data.ByteString.Lazy qualified as LBS
import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Hedgehog.Gen qualified as Gen
import Hedgehog.Range qualified as Range

import AgentSessionTools.Assert (assertPlainAscii, assertRight)
import AgentSessionTools.Build (fullSha, utc)
import AgentSessionTools.Cli.Gate
    ( forgetExitHelp
    , gateRequests
    , launchExitHelp
    , logExitHelp
    , runExitHelp
    , statusExitHelp
    , waitExitHelp
    )
import AgentSessionTools.Clock (Clock)
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake
    ( DetachedReply (..)
    , FakeCall (..)
    , FakeCheckout (..)
    , LoggedReply (..)
    , World (..)
    , emptyWorld
    , fakeCheckout
    , isGitHubCall
    , runClockFake
    , runFake
    , runFilesFake
    , runGitFake
    , runLogCollect
    , runProcessFake
    )
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files)
import AgentSessionTools.Gate
    ( Exited (..)
    , Forgotten (..)
    , GateError (..)
    , GateErrorKind (..)
    , GateLog (..)
    , GateName
    , GateStatus (..)
    , GateStatusReport (..)
    , GateStillRunningData (..)
    , LaunchInput (..)
    , LaunchRefusal (..)
    , Launched (..)
    , Liveness (..)
    , NamedGate (..)
    , NamedGateRefusal (..)
    , ProcessStanding (..)
    , RecordNotWrittenData (..)
    , StatusInput (..)
    , SuperviseInput (..)
    , SupervisorError (..)
    , TreeState (..)
    , WaitInput (..)
    , Waited (..)
    , exitedExit
    , forget
    , forgottenExit
    , gateErrorExit
    , gateLog
    , gateLogExit
    , gateStatusExit
    , gatesDirectory
    , launch
    , launchRefusalExit
    , launchedCodec
    , launchedExit
    , logPath
    , namedGateRefusalExit
    , parseGateName
    , recordPath
    , status
    , supervise
    , supervisorArgv
    , supervisorErrorExit
    , waitOn
    , waitedExit
    )
import AgentSessionTools.Git (Git, StatusLetter (..), StatusRow (..))
import AgentSessionTools.GitHub.Types (NonZeroExit, Seconds (..), parseNonZeroExit)
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Log (Log, LogEvent (..))
import AgentSessionTools.Process
    ( Argv (..)
    , Pid (..)
    , Process
    , ProcessFailure (..)
    , ProcessIdentity (..)
    , ProgramExit (..)
    , StartTicks (..)
    , ownProcStatPath
    , procStatPath
    )
import AgentSessionTools.Profile (LogDir (..), ProfileName (..))
import AgentSessionTools.Render (renderGateStatus, renderLaunched, renderWaited)
import AgentSessionTools.State (StateDir (..), StateFailure (..), StateProblem (..), decodeStateFile, encodeStateFile)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Gate"
        [ testGroup "the record and the paths" recordTests
        , testGroup "launch" launchTests
        , testGroup "run (the supervisor)" superviseTests
        , testGroup "wait" waitTests
        , testGroup "status" statusTests
        , testGroup "log" logTests
        , testGroup "forget" forgetTests
        ]


-- | The record through its codec; the supervisor's argv; the paths.
recordTests :: [TestTree]
recordTests =
    [ testProperty "a record encoded and decoded through the codec is itself" $ property $ do
        generated <- forAll records
        decodeStateFile launchedCodec (encodeStateFile launchedCodec generated) === Right generated
    , testCase "the record's file is version 1 first, and its shape is the golden's" $ do
        LBS.take 13 (encodeStateFile launchedCodec launched) @?= "{\"version\":1,"
        let decoded = Aeson.decode $ encodeStateFile launchedCodec finished
        file <- maybe (assertFailure "the record's file is not JSON") pure decoded
        assertGolden "gate-record.json" (file :: Value)
    , testCase "the supervisor's argv is the executable, the profile when named, then gate run NAME -- CMD ARGS..." $ do
        supervisorArgv "/opt/bin/ast" (Just $ ProfileName "example") demo command
            @?= Argv "/opt/bin/ast" (["--profile", "example"] <> runWords)
        supervisorArgv "/opt/bin/ast" Nothing demo command @?= Argv "/opt/bin/ast" runWords
    , testCase "the paths: gates/ under the state dir, <name>.json in it, the log by profile and checkout key" $ do
        gatesDirectory stateDir @?= "/state/agent-session-tools/example/-srv-example-repo/gates"
        recordFile @?= "/state/agent-session-tools/example/-srv-example-repo/gates/demo.json"
        logFile @?= "/tmp/agent-session-tools/example/-srv-example-repo/demo.log"
    ]
  where
    runWords = ["gate", "run", "demo", "--", "sh", "-c", "echo hello; exit 3"]


-- | @launch@ on the fakes.
launchTests :: [TestTree]
launchTests =
    [ testCase "refuses while the record's supervisor is live: exit 3 naming it; nothing started, the old log kept" $ do
        let world = worldWith [record launched, logEntry (logOf "hello\n"), stat 7 100]
            (got, waits, world', calls) = run world $ launch input
        got @?= Right (Left (GateStillRunning stillRunning))
        [() | StartedDetached _ _ <- calls] @?= []
        Map.member logFile world'.disk @?= True
        waits @?= []
        exitCode (launchRefusalExit $ GateStillRunning stillRunning) @?= exitCode Refused
    , testCase "starts the supervisor by its argv once the old log is removed (the start remakes it empty)" $ do
        let (got, waits, world', calls) = run (worldWith [record launched, logEntry "old\nEXIT=1\n"]) $ launch input
        got @?= Right (Right launched)
        calls @?= [StartedDetached input.supervisor logFile]
        length (filter isGitHubCall calls) @?= gateRequests
        Map.lookup logFile world'.disk @?= Just ""
        waits @?= []
        exitCode (launchedExit launched) @?= exitCode Done
        assertPlainAscii $ renderLaunched launched
        assertGolden "gate-launched.json" launched
    , testCase "a stale record of the same name is passed over: supervisor live, no own record, the bound elapses" $ do
        let (got, waits, _, _) = run (worldWith [record stale, stat 7 100]) $ launch $ launchInput $ Seconds 2
        got @?= Left GateError {file = recordFile, why = RecordNotWritten $ notWritten Live (Seconds 2) []}
        waits @?= replicate 10 0.2
        exitCode (gateErrorExit $ GateError recordFile LogNotThisLaunch) @?= exitCode Unreachable
    , testCase "the supervisor gone before its record: exit 6 at once, the log's last lines in the error" $ do
        let stopLine =
                "agent-session-tools: gate run: the command could not be started (the command); "
                    <> "x is not installed.\n"
            world = (worldWith []) {detached = Right DetachedReply {identity = supervisorId, output = stopLine}}
            (got, waits, _, _) = run world $ launch input
        got
            @?= Left
                GateError
                    { file = recordFile
                    , why = RecordNotWritten $ notWritten Gone (Seconds 0) [T.stripEnd $ TE.decodeUtf8 stopLine]
                    }
        waits @?= []
    , testCase "the old log still there after its removal: exit 6 before any start, naming the log" $ do
        let world = (worldWith [logEntry "old\n"]) {removeRefused = (== logFile)}
            (got, _, _, calls) = run world $ launch input
        got @?= Left GateError {file = logFile, why = NotRemoved}
        calls @?= []
    , testCase "a supervisor that could not be started is its own error, naming the executable" $ do
        let failure = ProgramNotFound "/opt/bin/ast"
            (got, _, _, _) = run (worldWith []) {detached = Left failure} $ launch input
        got @?= Left GateError {file = "/opt/bin/ast", why = SupervisorNotStarted failure}
    , testCase "a record that does not decode stops the launch by name" $ do
        let (got, _, _, calls) = run (worldWith [(recordFile, "{not json")]) $ launch input
        case got of
            Left failure -> do
                failure.file @?= recordFile
                case failure.why of
                    RecordUnreadable (StateUndecodable _) -> pure ()
                    other -> assertFailure $ "expected an undecodable record, got " <> show other
            Right other -> assertFailure $ "expected an error, got " <> show other
        calls @?= []
    , testCase "the exits the reports and refusals of launch produce are exactly its help's list, both ways" $
        sortOn fromEnum (nub [launchedExit launched, launchRefusalExit $ GateStillRunning stillRunning])
            @?= sortOn fromEnum (map fst launchExitHelp)
    ]
  where
    input = launchInput $ Seconds 540
    launchInput bound =
        LaunchInput
            { name = demo
            , supervisor = supervisorArgv "/opt/bin/ast" Nothing demo command
            , recordFile
            , logFile
            , bound
            }
    notWritten standing waited logTail' =
        RecordNotWrittenData {supervisor = supervisorId, standing, waited, logTail = logTail'}


-- | @gate run@ on the fakes.
superviseTests :: [TestTree]
superviseTests =
    [ testCase "the log is the header, the output, then EXIT=3 last; the record has both identities and the rows" $ do
        let (got, events, world', calls) = runSupervise supervisorWorld
        got @?= Right exited3
        Map.lookup logFile world'.disk @?= Just (supervisedLog "hello\n" <> "EXIT=3\n")
        fmap (decodeStateFile launchedCodec . LBS.fromStrict) (Map.lookup recordFile world'.disk)
            @?= Just (Right $ supervised (Dirty [modifiedRow]) exited3)
        calls @?= [RanLogged command logFile]
        length (filter isGitHubCall calls) @?= gateRequests
        events @?= [StateWritten recordFile, StateWritten recordFile]
        exitCode (exitedExit exited3) @?= exitCode SubjectFailed
    , testCase "a command whose output ends without a newline gets the EXIT line on a fresh line; exit 0 is done" $ do
        let reply = LoggedReply {identity = childId, output = "partial", exit = ExitedZero}
            (got, _, world', _) = runSupervise supervisorWorld {loggedRuns = Map.singleton command reply}
        got @?= Right exited0
        Map.lookup logFile world'.disk @?= Just (supervisedLog "partial" <> "\nEXIT=0\n")
        exitCode (exitedExit exited0) @?= exitCode Done
    , testCase "a clean tree is recorded as clean" $ do
        let world = supervisorWorld {checkout = fmap (\held -> held {status = []}) supervisorWorld.checkout}
            (_, _, world', _) = runSupervise world
        fmap (decodeStateFile launchedCodec . LBS.fromStrict) (Map.lookup recordFile world'.disk)
            @?= Just (Right $ supervised Clean exited3)
    , testCase "a command that could not be started: the header is written, no record, no EXIT line, exit 6" $ do
        let (got, _, world', _) = runSupervise supervisorWorld {loggedRuns = Map.empty}
        got @?= Left (CommandNotStarted $ ProgramNotFound "sh")
        Map.lookup logFile world'.disk @?= Just (supervisedLog "")
        Map.member recordFile world'.disk @?= False
        exitCode (supervisorErrorExit $ CommandNotStarted $ ProgramNotFound "sh") @?= exitCode Unreachable
    , testCase "the own process-table line unreadable, or git failing, is its own error before anything is written" $ do
        let noOwnLine = supervisorWorld {disk = Map.delete ownProcStatPath supervisorWorld.disk}
            (noLine, _, world', _) = runSupervise noOwnLine
        case noLine of
            Left (OwnIdentityUnread _) -> pure ()
            other -> assertFailure $ "expected the own line unread, got " <> show other
        Map.member logFile world'.disk @?= False
        let (noGit, _, _, _) = runSupervise supervisorWorld {checkout = Nothing}
        case noGit of
            Left (TreeStateUnread _) -> pure ()
            other -> assertFailure $ "expected the tree state unread, got " <> show other
    , testCase "the record refused: EXIT still appended, the error names the record; the log refused is its own" $ do
        let (noRecord, _, world', _) = runSupervise supervisorWorld {writeRefused = refuse recordFile NoPermission}
        case noRecord of
            Left (RecordUnwritable failure) -> failure.path @?= recordFile
            other -> assertFailure $ "expected the record unwritable, got " <> show other
        Map.lookup logFile world'.disk @?= Just (supervisedLog "hello\n" <> "EXIT=3\n")
        let (noLog, _, _, _) = runSupervise supervisorWorld {writeRefused = refuse logFile DiskFull}
        noLog @?= Left (LogUnappendable $ FileFailure logFile DiskFull)
    , testCase "the exits the supervisor's reports produce are exactly its help's list, both ways" $
        sortOn fromEnum (nub [exitedExit exited0, exitedExit exited3]) @?= sortOn fromEnum (map fst runExitHelp)
    ]
  where
    runSupervise world =
        let (((got, _), events), world', calls) =
                runPureEff $ runFake world $ runLogCollect $ onFakes $ supervise superviseInput
         in (got, events, world', calls)
    superviseInput = SuperviseInput {name = demo, command, root, recordFile, logFile}
    refuse path problem candidate = if candidate == path then Just problem else Nothing
    exited3 = Exited {at = clockStart, code = 3}
    exited0 = Exited {at = clockStart, code = 0}
    -- The supervisor's clock starts at clockStart, so its header and its
    -- record say so.
    supervisedLog output = TE.encodeUtf8 (headerTextFor "demo" 7 "2026-12-08T08:01:00Z" <> "\n") <> output
    supervised tree exited =
        Launched
            { name = demo
            , supervisor = supervisorId
            , process = childId
            , cwd = root
            , command
            , logPath = logFile
            , startedAt = clockStart
            , tree
            , exited = Just exited
            }


-- | The world the supervisor runs in: its own line, a dirty checkout,
-- the command scripted to print @hello@ and exit 3.
supervisorWorld :: World
supervisorWorld =
    (worldWith [(ownProcStatPath, statLine 7 100)])
        { checkout = Just dirtyCheckout {status = [modifiedRow]}
        , loggedRuns = Map.singleton command reply
        }
  where
    dirtyCheckout = fakeCheckout root "git@github.com:example-org/example-repo.git" (fullSha "2")
    reply = LoggedReply {identity = childId, output = "hello\n", exit = ExitedNonZero code3}


-- | @gate wait@ on the fakes.
waitTests :: [TestTree]
waitTests =
    [ testCase "no record: refused, exit 3" $ do
        let (got, _, _, _) = run (worldWith []) $ waitOn waitInput
        got @?= Right (Left (NoSuchGate demo))
        exitCode (namedGateRefusalExit $ NoSuchGate demo) @?= exitCode Refused
    , testCase "EXIT=0 last: passed at once, the elapsed seconds since the launch, the tail; exit 0" $ do
        let world = worldWith [record launched, logEntry $ logOf "hello\nEXIT=0\n", stat 7 100]
            (got, waits, _, _) = run world $ waitOn waitInput
        got @?= Right (Right $ waited Passed (Seconds 60) [headerText, "hello", "EXIT=0"])
        waits @?= []
        report <- either (assertFailure . show) (either (assertFailure . show) pure) got
        exitCode (waitedExit report) @?= exitCode Done
        assertPlainAscii $ renderWaited report
        assertGolden "gate-waited.json" report
    , testCase "EXIT=3 last: failed with 3, exit 1, whatever the supervisor's standing once the line is there" $ do
        let (got, _, _, _) = run (worldWith [record launched, logEntry $ logOf "hello\nEXIT=3\n"]) $ waitOn waitInput
        fmap (fmap (.liveness)) got @?= Right (Right (Failed code3))
        exitCode (waitedExit $ waited (Failed code3) (Seconds 0) []) @?= exitCode SubjectFailed
    , testCase "no EXIT line and the supervisor gone: vanished, exit 1" $ do
        let (got, waits, _, _) = run (worldWith [record launched, logEntry $ logOf "hello\n"]) $ waitOn waitInput
        fmap (fmap (.liveness)) got @?= Right (Right Vanished)
        waits @?= []
        exitCode (waitedExit $ waited Vanished (Seconds 0) []) @?= exitCode SubjectFailed
    , testCase "no EXIT line, supervisor live: polls every poll-seconds through the clock to the bound; exit 4" $ do
        let world = worldWith [record launched, logEntry $ logOf "hello\n", stat 7 100]
            (got, waits, _, _) = run world $ waitOn waitInput
        got @?= Right (Right $ waited Running (Seconds 120) [headerText, "hello"])
        waits @?= replicate 4 15
        report <- either (assertFailure . show) (either (assertFailure . show) pure) got
        exitCode (waitedExit report) @?= exitCode NotFinished
        T.lines (renderWaited report)
            @?= ["WARN: demo running after 120 s", headerText, "hello", "next: agent-session-tools gate wait demo"]
    , testCase "a bound shorter than the poll ends the wait at the bound: one wait of the bound's length, exit 4" $ do
        let world = worldWith [record launched, logEntry $ logOf "hello\n", stat 7 100]
            shortBound = WaitInput {gate = namedGate, pollSeconds = Seconds 15, bound = Seconds 10}
            (got, waits, _, _) = run world $ waitOn shortBound
        fmap (fmap (.liveness)) got @?= Right (Right Running)
        fmap (fmap (.elapsed)) got @?= Right (Right (Seconds 70))
        waits @?= [10]
    , testCase "a header naming another supervisor, or no header, stops the wait as another launch's log: exit 6" $ do
        let other = headerTextFor "demo" 9 "2026-12-08T08:00:00Z" <> "\nEXIT=0\n"
            (wrongPid, _, _, _) = run (worldWith [record launched, logEntry other, stat 7 100]) $ waitOn waitInput
        wrongPid @?= Left GateError {file = logFile, why = LogNotThisLaunch}
        let (noHeader, _, _, _) = run (worldWith [record launched, logEntry "hello\nEXIT=0\n"]) $ waitOn waitInput
        noHeader @?= Left GateError {file = logFile, why = LogNotThisLaunch}
    , testCase "a log that cannot be read stops the wait by name" $ do
        let (got, _, _, _) = run (worldWith [record launched, stat 7 100]) $ waitOn waitInput
        got @?= Left GateError {file = logFile, why = LogUnreadable Missing}
    , testCase "the tail is the last 20 lines of a longer log" $ do
        let long = logOf $ T.unlines (map (T.pack . show) [1 .. 30 :: Int]) <> "EXIT=0\n"
            (got, _, _, _) = run (worldWith [record launched, logEntry long]) $ waitOn waitInput
        fmap (fmap (.logTail)) got @?= Right (Right (map (T.pack . show) [12 .. 30 :: Int] <> ["EXIT=0"]))
    , testCase "the exits the reports and refusals of wait produce are exactly its help's list, both ways" $ do
        let produced =
                [waitedExit $ waited liveness (Seconds 0) [] | liveness <- [Running, Passed, Failed code3, Vanished]]
                    <> [namedGateRefusalExit $ NoSuchGate demo]
        sortOn fromEnum (nub produced) @?= sortOn fromEnum (map fst waitExitHelp)
    ]
  where
    waitInput = WaitInput {gate = namedGate, pollSeconds = Seconds 15, bound = Seconds 60}
    waited liveness elapsed logTail' = Waited {name = demo, liveness, elapsed, logTail = logTail'}


-- | @gate status@ on the fakes.
statusTests :: [TestTree]
statusTests =
    [ testCase "no gates directory is a report with no lines, exit 0, and no text" $ do
        let (got, _, _, _) = run (worldWith []) $ status statusInput
        got @?= Right (GateStatusReport [])
        fmap renderGateStatus got @?= Right ""
        exitCode (gateStatusExit $ GateStatusReport []) @?= exitCode Done
    , testCase "every .json at the top of gates/, in name order, with its liveness and last line; others ignored" $ do
        let world =
                worldWith
                    [ record launched
                    , logEntry $ logOf "hello\nEXIT=0\n"
                    , (recordPath stateDir otherName, recordBytes $ launchedFor otherName otherId otherLog)
                    , (otherLog, TE.encodeUtf8 $ otherHeader <> "\nbuilding...\n")
                    , stat 8 100
                    , (recordPath stateDir thirdName, recordBytes $ launchedFor thirdName thirdId thirdLog)
                    , (thirdLog, TE.encodeUtf8 $ thirdHeader <> "\n")
                    , (gatesDirectory stateDir <> "/notes.txt", "not a record")
                    , (gatesDirectory stateDir <> "/nested/x.json", "{not json")
                    ]
            (got, _, _, _) = run world $ status statusInput
        got
            @?= Right
                ( GateStatusReport
                    [ GateStatus {name = demo, liveness = Passed, lastLine = "EXIT=0"}
                    , GateStatus {name = otherName, liveness = Running, lastLine = "building..."}
                    , GateStatus {name = thirdName, liveness = Vanished, lastLine = thirdHeader}
                    ]
                )
        report <- assertRight got
        assertPlainAscii $ renderGateStatus report
        assertGolden "gate-status.json" report
    , testCase "a record that does not decode stops the listing by name; so does a directory that cannot be listed" $ do
        let bad = gatesDirectory stateDir <> "/bad.json"
            world = worldWith [record launched, logEntry $ logOf "EXIT=0\n", (bad, "{not json")]
            (undecodable, _, _, _) = run world $ status statusInput
        case undecodable of
            Left failure -> failure.file @?= bad
            Right other -> assertFailure $ "expected an error, got " <> show other
        let refusing = (worldWith []) {readRefused = \path -> if path == gatesDir then Just NoPermission else Nothing}
            (unlisted, _, _, _) = run refusing $ status statusInput
        unlisted @?= Left GateError {file = gatesDir, why = GatesUnlisted NoPermission}
    , testCase "the exits the reports of status produce are exactly its help's list" $
        nub [gateStatusExit $ GateStatusReport []] @?= map fst statusExitHelp
    ]
  where
    gatesDir = gatesDirectory stateDir
    statusInput = StatusInput {gatesDir}
    otherName = gateName "other"
    thirdName = gateName "third"
    otherId = ProcessIdentity {pid = Pid 8, startTicks = StartTicks 100}
    thirdId = ProcessIdentity {pid = Pid 9, startTicks = StartTicks 100}
    otherLog = logPath (LogDir "/tmp") (ProfileName "example") root otherName
    thirdLog = logPath (LogDir "/tmp") (ProfileName "example") root thirdName
    otherHeader = headerTextFor "other" 8 "2026-12-08T08:00:00Z"
    thirdHeader = headerTextFor "third" 9 "2026-12-08T08:00:00Z"


-- | @gate log@ on the fakes.
logTests :: [TestTree]
logTests =
    [ testCase "the log whole, with its path; exit 0" $ do
        let (got, _, _, _) = run (worldWith [record launched, logEntry $ logOf "hello\nEXIT=0\n"]) $ gateLog namedGate
        got @?= Right (Right GateLog {name = demo, logPath = logFile, text = logOf "hello\nEXIT=0\n"})
        report <- either (assertFailure . show) (either (assertFailure . show) pure) got
        exitCode (gateLogExit report) @?= exitCode Done
        assertGolden "gate-log.json" report
    , testCase "no record: refused; a log that cannot be read: an error naming it" $ do
        let (none, _, _, _) = run (worldWith []) $ gateLog namedGate
        none @?= Right (Left (NoSuchGate demo))
        let (unreadable, _, _, _) = run (worldWith [record launched]) $ gateLog namedGate
        unreadable @?= Left GateError {file = logFile, why = LogUnreadable Missing}
    , testCase "the exits the reports and refusals of log produce are exactly its help's list, both ways" $ do
        let produced =
                [ gateLogExit GateLog {name = demo, logPath = logFile, text = ""}
                , namedGateRefusalExit $ NoSuchGate demo
                ]
        sortOn fromEnum (nub produced) @?= sortOn fromEnum (map fst logExitHelp)
    ]


-- | @gate forget@ on the fakes.
forgetTests :: [TestTree]
forgetTests =
    [ testCase "a running gate is refused with the wait as the next step; nothing removed" $ do
        let (got, _, world', _) = run (worldWith [record launched, logEntry "x", stat 7 100]) $ forget namedGate
        got @?= Right (Left (StillRunning demo))
        Map.keys world'.disk @?= [procStatPath $ Pid 7, recordFile, logFile]
        exitCode (namedGateRefusalExit $ StillRunning demo) @?= exitCode Refused
    , testCase "a gate that is not running: the record and the log removed, both named; exit 0" $ do
        let (got, _, world', _) = run (worldWith [record launched, logEntry "x"]) $ forget namedGate
        got @?= Right (Right Forgotten {name = demo, removed = [recordFile, logFile]})
        Map.keys world'.disk @?= []
        report <- either (assertFailure . show) (either (assertFailure . show) pure) got
        exitCode (forgottenExit report) @?= exitCode Done
        assertGolden "gate-forgotten.json" report
    , testCase "a log already gone: the record alone is named; no record: refused" $ do
        let (got, _, _, _) = run (worldWith [record launched]) $ forget namedGate
        got @?= Right (Right Forgotten {name = demo, removed = [recordFile]})
        let (none, _, _, _) = run (worldWith []) $ forget namedGate
        none @?= Right (Left (NoSuchGate demo))
    , testCase "a record still there after its removal is an error naming it" $ do
        let world = (worldWith [record launched]) {removeRefused = (== recordFile)}
            (got, _, _, _) = run world $ forget namedGate
        got @?= Left GateError {file = recordFile, why = NotRemoved}
    , testCase "the exits the reports and refusals of forget produce are exactly its help's list, both ways" $ do
        let produced = [forgottenExit Forgotten {name = demo, removed = []}, namedGateRefusalExit $ NoSuchGate demo]
        sortOn fromEnum (nub produced) @?= sortOn fromEnum (map fst forgetExitHelp)
    ]


-- | The gate the named commands act on.
namedGate :: NamedGate
namedGate = NamedGate {name = demo, recordFile}


-- | Run a gate command on the fakes: the result, the clock's waits, the
-- world after, and the calls.
run
    :: World
    -> Eff '[Git, Files, Process, Clock, Log, State World, State [FakeCall]] a
    -> (a, [NominalDiffTime], World, [FakeCall])
run world program =
    let (((got, waits), _), world', calls) = runPureEff $ runFake world $ runLogCollect $ onFakes program
     in (got, waits, world', calls)


-- | The local fakes over the world, the clock at 'clockStart'.
onFakes
    :: Eff '[Git, Files, Process, Clock, Log, State World, State [FakeCall]] a
    -> Eff '[Log, State World, State [FakeCall]] (a, [NominalDiffTime])
onFakes = runClockFake clockStart . runProcessFake . runFilesFake . runGitFake


-- | A world whose disk holds the files given, and whose detached start
-- answers the supervisor's identity.
worldWith :: [(FilePath, ByteString)] -> World
worldWith files =
    emptyWorld
        { disk = Map.fromList files
        , detached = Right DetachedReply {identity = supervisorId, output = ""}
        }


-- | The record file of the demo gate, as the codec writes it.
record :: Launched -> (FilePath, ByteString)
record launched' = (recordFile, recordBytes launched')


-- | A record's bytes as the codec writes them.
recordBytes :: Launched -> ByteString
recordBytes = LBS.toStrict . encodeStateFile launchedCodec


-- | The demo gate's log holding the text.
logEntry :: Text -> (FilePath, ByteString)
logEntry text = (logFile, TE.encodeUtf8 text)


-- | A process-table line on the disk, for the pid at the ticks.
stat :: Int -> Int -> (FilePath, ByteString)
stat pid ticks = (procStatPath $ Pid pid, statLine pid ticks)


-- | A @/proc/<pid>/stat@ line whose field 22 is the ticks.
statLine :: Int -> Int -> ByteString
statLine pid ticks =
    TE.encodeUtf8 $
        T.pack (show pid) <> " (x) S 1 7 7 0 -1 4194560 0 0 0 0 0 0 0 0 20 0 1 0 " <> T.pack (show ticks) <> " 1000 0\n"


-- | The demo gate's log: the header for supervisor 7, then the text.
logOf :: Text -> Text
logOf text = headerText <> "\n" <> text


-- | The demo gate's header line: supervisor 7, started at 08:00.
headerText :: Text
headerText = headerTextFor "demo" 7 "2026-12-08T08:00:00Z"


-- | A header line as the supervisor writes it, spelled here as a literal:
-- the gate, the supervisor's pid, the start as ISO 8601 UTC.
headerTextFor :: Text -> Int -> Text -> Text
headerTextFor name supervisor startedAt =
    "# agent-session-tools gate " <> name <> " started " <> startedAt <> " supervisor " <> T.pack (show supervisor)


-- | When the fake clock starts: a minute after the launch.
clockStart :: UTCTime
clockStart = utc 8 1


-- | The gate every case names.
demo :: GateName
demo = gateName "demo"


-- | A gate name from a literal.
gateName :: Text -> GateName
gateName = either (error . T.unpack) id . parseGateName


-- | The checkout root on the fake machine.
root :: FilePath
root = "/srv/example-repo"


-- | The example profile's state dir for the checkout.
stateDir :: StateDir
stateDir = StateDir "/state/agent-session-tools/example/-srv-example-repo"


-- | The demo gate's record path.
recordFile :: FilePath
recordFile = recordPath stateDir demo


-- | The demo gate's log path.
logFile :: FilePath
logFile = logPath (LogDir "/tmp") (ProfileName "example") root demo


-- | The command the demo gate runs.
command :: Argv
command = Argv "sh" ["-c", "echo hello; exit 3"]


-- | The supervisor's identity: pid 7 at ticks 100.
supervisorId :: ProcessIdentity
supervisorId = ProcessIdentity {pid = Pid 7, startTicks = StartTicks 100}


-- | The command's identity: pid 8 at ticks 101.
childId :: ProcessIdentity
childId = ProcessIdentity {pid = Pid 8, startTicks = StartTicks 101}


-- | The demo gate still running under its supervisor.
stillRunning :: GateStillRunningData
stillRunning = GateStillRunningData {name = demo, supervisor = supervisorId}


-- | A fresh record of a gate launched at 08:00 over a clean tree, under
-- the supervisor, with its log at the path.
launchedFor :: GateName -> ProcessIdentity -> FilePath -> Launched
launchedFor name supervisor logPath' =
    Launched
        { name
        , supervisor
        , process = childId
        , cwd = root
        , command
        , logPath = logPath'
        , startedAt = utc 8 0
        , tree = Clean
        , exited = Nothing
        }


-- | The demo gate's fresh record.
launched :: Launched
launched = launchedFor demo supervisorId logFile


-- | The demo gate's record once the command exited 3 at 08:01.
finished :: Launched
finished = launched {exited = Just Exited {at = clockStart, code = 3}}


-- | An earlier launch's record of the same name: another supervisor.
stale :: Launched
stale = launchedFor demo ProcessIdentity {pid = Pid 5, startTicks = StartTicks 50} logFile


-- | Exit code 3.
code3 :: NonZeroExit
code3 = fromMaybe (error "nonzero") $ parseNonZeroExit 3


-- | A modified file in the work tree.
modifiedRow :: StatusRow
modifiedRow = StatusRow {index = Unmodified, workTree = Modified, path = "src/a.hs", renamedFrom = Nothing}


-- | Generated records.
records :: Gen Launched
records = do
    name <- gateNames
    supervisor <- identities
    process <- identities
    cwd <- ("/" <>) <$> word
    program <- word
    arguments <- Gen.list (Range.linear 0 3) word
    logPath' <- ("/" <>) <$> word
    startedAt <- times
    tree <- Gen.choice [pure Clean, Dirty <$> Gen.list (Range.linear 1 3) rows]
    exited <- Gen.maybe $ Exited <$> times <*> Gen.int (Range.linear 0 255)
    pure
        Launched
            { name
            , supervisor
            , process
            , cwd
            , command = Argv {program, arguments = map T.pack arguments}
            , logPath = logPath'
            , startedAt
            , tree
            , exited
            }


-- | Generated gate names: a word, which starts with a letter or digit.
gateNames :: Gen GateName
gateNames = gateName . T.pack <$> word


-- | Generated times in December 2026, to the millisecond.
times :: Gen UTCTime
times = do
    day <- fromGregorian 2026 12 <$> Gen.int (Range.linear 1 28)
    milliseconds <- Gen.int (Range.linear 0 86399999)
    pure $ UTCTime day $ fromIntegral milliseconds / 1000


-- | Generated identities.
identities :: Gen ProcessIdentity
identities = ProcessIdentity <$> pids <*> ticks
  where
    pids = Pid <$> Gen.int (Range.linear 1 99999)
    ticks = StartTicks <$> Gen.int (Range.linear 0 1000000000)


-- | Generated status rows.
rows :: Gen StatusRow
rows = StatusRow <$> Gen.enumBounded <*> Gen.enumBounded <*> word <*> Gen.maybe word


-- | A word of letters, digits, dots, dashes and underscores, starting
-- with a letter or digit.
word :: Gen String
word = (:) <$> Gen.alphaNum <*> Gen.string (Range.linear 0 12) (Gen.element $ ['a' .. 'z'] <> ['0' .. '9'] <> "._-")
