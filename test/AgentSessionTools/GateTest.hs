{- | The gate commands on the fakes, through the public surface alone
(the pure decisions are "AgentSessionTools.Gate.DecisionsTest", inside
the fence): the record's codec, with a property where it round-trips
and the golden of its file; the supervisor's argv and the paths, with
the help's state file tied to the path rule; each command on the
fakes, one case per liveness, per refusal and per error
constructor, the exits tied to each command's help list, a golden per
report; and one real supervisor run of a command killed by a signal.
The one choice here: the header lines are built through 'headerLine',
which 'AgentSessionTools.Gate' re-exports, and the rendered text is
pinned in "AgentSessionTools.RenderTest", so no test spells either
twice.

Coverage gap: 'recordCodec', which builds 'launchedCodec' and the checks
state's codec, traps a record whose generic encoding is not an object
with a pure @error@; a record's generic encoding is always an object, so
no test reaches the trap, and none can without a record type whose
instance is hand-written otherwise.
-}
module AgentSessionTools.GateTest
    ( tests
    ) where

import Data.Aeson (Value)
import Data.ByteString (ByteString)
import Data.List (nub, sortOn)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (NominalDiffTime, UTCTime)
import Effectful (Eff, runEff, runPureEff)
import Effectful.State.Static.Local (State)
import Hedgehog (Gen, forAll, property, (===))
import System.FilePath ((</>))
import System.IO.Temp (withSystemTempDirectory)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, assertFailure, testCase, (@?=))
import Test.Tasty.Hedgehog (testProperty)

import Data.Aeson qualified as Aeson
import Data.ByteString.Lazy qualified as LBS
import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Data.Text.IO qualified as T
import Hedgehog.Gen qualified as Gen
import Hedgehog.Range qualified as Range

import AgentSessionTools.Assert (assertPlainAscii, assertRight, assertVerdictAscii)
import AgentSessionTools.Build
    ( childIdentity
    , code3
    , command
    , demo
    , fullSha
    , gateName
    , gateNames
    , launched
    , logFile
    , modifiedRow
    , renamedRow
    , root
    , stale
    , statLine
    , supervisorIdentity
    , times
    , utc
    , word
    )
import AgentSessionTools.Cli.Gate
    ( forgetExitHelp
    , gateRequests
    , gateStateFileHelp
    , launchExitHelp
    , logExitHelp
    , runExitHelp
    , statusExitHelp
    , waitExitHelp
    )
import AgentSessionTools.Clock (Clock, runClockIO)
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake
    ( DetachedReply (..)
    , FakeCall (..)
    , FakeCheckout (..)
    , Landing (..)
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
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files, runFilesIO, temporarySuffix)
import AgentSessionTools.Gate
    ( Exited (..)
    , ForgetInput (..)
    , Forgotten (..)
    , GateError (..)
    , GateErrorKind (..)
    , GateLogReport (..)
    , GateName
    , GateStatusLine (..)
    , GateStatusReport (..)
    , GateStillRunningData (..)
    , GateStillStartingData (..)
    , HeaderLine (..)
    , LaunchInput (..)
    , LaunchRefusal (..)
    , Launched (..)
    , Liveness (..)
    , LogUnreadableData (..)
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
    , headerLine
    , launch
    , launchRefusalExit
    , launchedCodec
    , launchedExit
    , logDirectory
    , logPath
    , namedGateRefusalExit
    , recordPath
    , status
    , supervise
    , supervisorArgv
    , supervisorErrorExit
    , waitOn
    , waitedExit
    )
import AgentSessionTools.Gate.Types (recordExtension)
import AgentSessionTools.Git (Git, GitFailure (..), StatusRow (..), runGitProcess)
import AgentSessionTools.GitHub.Types (NonZeroExit, Seconds (..), parseNonZeroExit)
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Log (Log, LogEvent (..), runLogNowhere)
import AgentSessionTools.Process
    ( Argv (..)
    , Pid (..)
    , Process
    , ProcessFailure (..)
    , ProcessIdentity (..)
    , ProgramExit (..)
    , StartTicks (..)
    , runProcessIO
    )
import AgentSessionTools.Process.Identity (ownProcStatPath, procStatPath)
import AgentSessionTools.Profile (LogDir (..), ProfileName (..))
import AgentSessionTools.Render (renderGateStatus, renderLaunched, renderWaited)
import AgentSessionTools.Scratch (withScratchRepo)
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
        , testGroup "the real supervisor" realTests
        ]


-- | The record through its codec; the supervisor's argv; the paths.
recordTests :: [TestTree]
recordTests =
    [ testProperty "a record encoded and decoded through the codec is itself" $ property $ do
        generated <- forAll records
        decodeStateFile launchedCodec (encodeStateFile launchedCodec generated) === Right generated
    , testCase "the record's file is version 1 first, and its shape, a dirty tree's rows included, is the golden's" $ do
        LBS.take 13 (encodeStateFile launchedCodec launched) @?= "{\"version\":1,"
        let decoded = Aeson.decode $ encodeStateFile launchedCodec finished
        file <- maybe (assertFailure "the record's file is not JSON") pure decoded
        assertGolden "gate-record.json" (file :: Value)
    , testCase "a record of a version this tool does not write is refused by name, through the record's codec" $
        decodeStateFile launchedCodec "{\"version\":2}" @?= Left (StateUnknownVersion 2)
    , testCase "the supervisor's argv is the executable, the profile when named, then gate run NAME -- CMD ARGS..." $ do
        assertEqual "with a profile" (Argv executable $ ["--profile", "example"] <> runWords) $
            supervisorArgv executable (Just $ ProfileName "example") demo command
        assertEqual "without one" (Argv executable runWords) $ supervisorArgv executable Nothing demo command
    , testCase "the paths: gates/ under the state dir, <name>.json in it, the log by profile and checkout key" $ do
        assertEqual "the gates directory" "/state/agent-session-tools/example/-srv-example-repo/gates" $
            gatesDirectory stateDir
        assertEqual "the record" "/state/agent-session-tools/example/-srv-example-repo/gates/demo.json" recordFile
        assertEqual "the log" "/tmp/agent-session-tools/example/-srv-example-repo/demo.log" logFile
    , testCase
        ( "the gate log dir: log-dir, agent-session-tools, the profile's name as written, the checkout key;"
            <> " the log is <name>.log in it"
        )
        $ do
            let dir = logDirectory (LogDir "/tmp") (ProfileName "example") root
                otherDir = "/tmp/agent-session-tools/Other/-srv-example-repo"
            assertEqual "the gate log dir" "/tmp/agent-session-tools/example/-srv-example-repo" dir
            assertEqual "the log in it" (dir </> "demo.log") logFile
            assertEqual "another profile's gate log dir, its capital kept" otherDir $
                logDirectory (LogDir "/tmp") (ProfileName "Other") root
    , testCase
        "the help's state file is the path rule's: gates/<name>.json under the state dir"
        $ do
            recordPath (StateDir "/s") demo @?= "/s/gates/demo.json"
            let relative = T.unpack $ T.replace "<name>" "demo" $ T.pack gateStateFileHelp
            "/s" </> relative @?= recordPath (StateDir "/s") demo
    ]
  where
    runWords = ["gate", "run", "demo", "--", "sh", "-c", "echo hello; exit 3"]


-- | @launch@ on the fakes.
launchTests :: [TestTree]
launchTests =
    [ testCase "refuses while the record's supervisor is live: exit 3 naming it; nothing started, the old log kept" $ do
        let ran = run (worldWith [record launched, logEntry (logOf "hello\n"), stat 7 100]) $ launch input
        ran.got @?= Right (Left (GateStillRunning stillRunning))
        [() | StartedDetached _ _ <- ran.calls] @?= []
        Map.member logFile ran.world.disk @?= True
        ran.waits @?= []
        exitCode (launchRefusalExit $ GateStillRunning stillRunning) @?= exitCode Refused
    , testCase "a log with a live supervisor's header and no record refuses as still starting: nothing started" $ do
        let ran = run (worldWith [logEntry (logOf ""), stat 7 100]) $ launch input
        ran.got @?= Right (Left (GateStillStarting starting))
        ran.calls @?= []
        exitCode (launchRefusalExit $ GateStillStarting starting) @?= exitCode Refused
    , testCase "a log with a gone supervisor's header and no record refuses nothing: the supervisor is started" $ do
        let ran = run (worldWith [logEntry (logOf "")]) $ launch input
        ran.calls @?= [StartedDetached input.supervisorArgv logFile]
    , testCase "a stale record beside a live supervisor's header refuses as still starting: nothing started" $ do
        let ran = run (worldWith [record stale, logEntry (logOf ""), stat 7 100]) $ launch input
        ran.got @?= Right (Left (GateStillStarting starting))
        [() | StartedDetached _ _ <- ran.calls] @?= []
        Map.member logFile ran.world.disk @?= True
    , testCase "starts the supervisor once the old log is removed, then polls until it lands the record" $ do
        let landing = Landing {afterReads = 3, path = recordFile, bytes = recordBytes launched}
            world =
                (worldWith [logEntry "old\nEXIT=1\n", stat 7 100])
                    { detached = Right DetachedReply {identity = supervisorIdentity, output = "", lands = Just landing}
                    }
            ran = run world $ launch input
        ran.got @?= Right (Right launched)
        ran.calls @?= [StartedDetached input.supervisorArgv logFile]
        length (filter isGitHubCall ran.calls) @?= gateRequests
        assertEqual "the log remade empty by the start" (Just "") $ Map.lookup logFile ran.world.disk
        assertEqual "the record landed" (Just $ recordBytes launched) $ Map.lookup recordFile ran.world.disk
        assertEqual "two polls before the record" (replicate 2 0.2) ran.waits
        exitCode (launchedExit launched) @?= exitCode Done
        assertPlainAscii $ renderLaunched launched
        assertGolden "gate-launched.json" launched
    , testCase "the launched line is folded like an echoed line: a carriage return in the log's path becomes ?" $
        T.takeWhile (/= '\n') (renderLaunched $ launchedFor demo supervisorIdentity "/tmp/a\rb.log")
            @?= "launched demo pid=8 log=/tmp/a?b.log"
    , testCase "a stale record of the same name is passed over: supervisor live, no own record, the bound elapses" $ do
        let ran = run (worldWith [record stale, stat 7 100]) $ launch $ launchInput $ Seconds 2
        ran.got @?= Left GateError {file = recordFile, why = RecordNotWritten $ notWritten Live (Seconds 2) []}
        ran.waits @?= replicate 10 0.2
    , testCase "the supervisor gone before its record: exit 6 at once, the log's last lines in the error" $ do
        let stopLine =
                "agent-session-tools: gate run: the command could not be started (the command); "
                    <> "x is not installed.\n"
            world =
                (worldWith [])
                    { detached = Right DetachedReply {identity = supervisorIdentity, output = stopLine, lands = Nothing}
                    }
            ran = run world $ launch input
        ran.got
            @?= Left
                GateError
                    { file = recordFile
                    , why = RecordNotWritten $ notWritten Gone (Seconds 0) [T.stripEnd $ TE.decodeUtf8 stopLine]
                    }
        ran.waits @?= []
    , testCase "the old log still there after its removal: exit 5 before any start, naming the log" $ do
        let ran = run (worldWith [logEntry "old\n"]) {removeRefused = (== logFile)} $ launch input
        ran.got @?= Left GateError {file = logFile, why = NotRemoved}
        ran.calls @?= []
        exitCode (gateErrorExit $ GateError logFile NotRemoved) @?= exitCode ReadBackDiffers
    , testCase "a supervisor that could not be started is its own error, naming the executable" $ do
        let failure = ProgramNotFound executable
            ran = run (worldWith []) {detached = Left failure} $ launch input
        ran.got @?= Left GateError {file = executable, why = SupervisorNotStarted failure}
    , testCase "a record that does not decode stops the launch by name" $ do
        let ran = run (worldWith [(recordFile, "{not json")]) $ launch input
        case ran.got of
            Left failure -> do
                failure.file @?= recordFile
                case failure.why of
                    RecordUnreadable (StateUndecodable _) -> pure ()
                    other -> assertFailure $ "expected an undecodable record, got " <> show other
            Right other -> assertFailure $ "expected an error, got " <> show other
        ran.calls @?= []
    , testCase "the exits launch's reports, refusals and errors produce are exactly its help's list, both ways" $ do
        let produced =
                [ launchedExit launched
                , launchRefusalExit $ GateStillRunning stillRunning
                , launchRefusalExit $ GateStillStarting starting
                , gateErrorExit $ GateError logFile NotRemoved
                ]
        sortOn fromEnum (nub produced) @?= sortOn fromEnum (map fst launchExitHelp)
    ]
  where
    input = launchInput $ Seconds 540
    launchInput bound =
        LaunchInput
            { name = demo
            , supervisorArgv = supervisorArgv executable Nothing demo command
            , recordFile
            , logFile
            , bound
            }
    notWritten standing waited logTail' =
        RecordNotWrittenData {supervisor = supervisorIdentity, standing, waited, logTail = logTail'}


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
        let reply = LoggedReply {identity = childIdentity, output = "partial", exit = ExitedZero}
            (got, _, world', _) = runSupervise supervisorWorld {loggedRuns = Map.singleton command reply}
        got @?= Right exited0
        Map.lookup logFile world'.disk @?= Just (supervisedLog "partial" <> "\nEXIT=0\n")
        exitCode (exitedExit exited0) @?= exitCode Done
    , testCase "a command killed by a signal (137 from the logged run): EXIT=137 last, waited on as failed 137" $ do
        let reply = LoggedReply {identity = childIdentity, output = "", exit = ExitedNonZero code137}
            (got, _, world', _) = runSupervise supervisorWorld {loggedRuns = Map.singleton command reply}
        fmap (.code) got @?= Right 137
        Map.lookup logFile world'.disk @?= Just (supervisedLog "" <> "EXIT=137\n")
        let ran = run world' $ waitOn WaitInput {gate = namedGate, pollSeconds = Seconds 15, bound = Seconds 60}
        fmap (fmap (.liveness)) ran.got @?= Right (Right (Failed code137))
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
    , testCase "the own process-table line unreadable, or not parsing, is its own error before anything is written" $ do
        let noOwnLine = supervisorWorld {disk = Map.delete ownProcStatPath supervisorWorld.disk}
            (noLine, _, world', _) = runSupervise noOwnLine
        noLine @?= Left (OwnLineUnread $ FileFailure ownProcStatPath Missing)
        Map.member logFile world'.disk @?= False
        let garbage = supervisorWorld {disk = Map.insert ownProcStatPath "garbage\n" supervisorWorld.disk}
            (noParse, _, world'', _) = runSupervise garbage
        noParse @?= Left (OwnLineUnparsed "no pid in field 1 of: garbage")
        Map.member logFile world''.disk @?= False
    , testCase "git failing on the tree state is its own error after the header: the log holds the header alone" $ do
        let (noGit, _, world', _) = runSupervise supervisorWorld {checkout = Nothing}
        case noGit of
            Left (TreeStateUnread _) -> pure ()
            other -> assertFailure $ "expected the tree state unread, got " <> show other
        Map.lookup logFile world'.disk @?= Just (supervisedLog "")
        Map.member recordFile world'.disk @?= False
    , testCase "the record refused: EXIT still appended, the error names the record" $ do
        let (noRecord, _, world', _) = runSupervise supervisorWorld {writeRefused = refuse recordFile NoPermission}
        case noRecord of
            Left (RecordUnwritable failure) -> failure.path @?= recordFile
            other -> assertFailure $ "expected the record unwritable, got " <> show other
        Map.lookup logFile world'.disk @?= Just (supervisedLog "hello\n" <> "EXIT=3\n")
    , testCase "the log refused is its own error, naming the log" $ do
        let (noLog, _, _, _) = runSupervise supervisorWorld {writeRefused = refuse logFile DiskFull}
        noLog @?= Left (LogUnappendable $ FileFailure logFile DiskFull)
    , testCase "every supervisor error exits 6, by enumeration" $
        mapM_
            (\failure -> assertEqual (show failure) Unreachable $ supervisorErrorExit failure)
            [ OwnLineUnread $ FileFailure ownProcStatPath Missing
            , OwnLineUnparsed "no pid"
            , TreeStateUnread $ GitUnavailable $ ProgramNotFound "git"
            , LogUnappendable $ FileFailure logFile DiskFull
            , CommandNotStarted $ ProgramNotFound "sh"
            , RecordUnwritable $ StateFailure recordFile $ StateUnwritable NoPermission
            ]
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
    supervisedLog output = TE.encodeUtf8 (headerFor demo 7 clockStart <> "\n") <> output
    supervised tree exited =
        Launched
            { name = demo
            , supervisor = supervisorIdentity
            , process = childIdentity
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
    reply = LoggedReply {identity = childIdentity, output = "hello\n", exit = ExitedNonZero code3}


-- | @gate wait@ on the fakes.
waitTests :: [TestTree]
waitTests =
    [ testCase "no record: refused, exit 3" $ do
        let ran = run (worldWith []) $ waitOn waitInput
        ran.got @?= Right (Left (NoSuchGate namedGate))
        exitCode (namedGateRefusalExit $ NoSuchGate namedGate) @?= exitCode Refused
    , testCase "EXIT=0 last: passed at once, the elapsed seconds, the tail with its bullet kept; exit 0" $ do
        let bulleted = logOf "hello \x2022\nEXIT=0\n"
            ran = run (worldWith [record launched, logEntry bulleted, stat 7 100]) $ waitOn waitInput
        ran.got @?= Right (Right $ waited Passed (Seconds 60) [headerText, "hello \x2022", "EXIT=0"])
        ran.waits @?= []
        report <- assertRight =<< assertRight ran.got
        exitCode (waitedExit report) @?= exitCode Done
        assertVerdictAscii $ renderWaited Nothing report
        assertGolden "gate-waited.json" report
    , testCase "a byte that is not UTF-8 in the log reads as U+FFFD in the tail; the wait reaches its verdict" $ do
        let raw = TE.encodeUtf8 (headerText <> "\n") <> "a\xff\&b\nEXIT=0\n"
            ran = run (worldWith [record launched, (logFile, raw), stat 7 100]) $ waitOn waitInput
        ran.got @?= Right (Right $ waited Passed (Seconds 60) [headerText, "a\xfffd\&b", "EXIT=0"])
    , testCase "EXIT=3 last: failed with 3, exit 1, whatever the supervisor's standing once the line is there" $ do
        let ran = run (worldWith [record launched, logEntry $ logOf "hello\nEXIT=3\n"]) $ waitOn waitInput
        fmap (fmap (.liveness)) ran.got @?= Right (Right (Failed code3))
        exitCode (waitedExit $ waited (Failed code3) (Seconds 0) []) @?= exitCode SubjectFailed
    , testCase "no EXIT line, the supervisor gone and the record's exit unset: vanished, exit 1" $ do
        let ran = run (worldWith [record launched, logEntry $ logOf "hello\n"]) $ waitOn waitInput
        fmap (fmap (.liveness)) ran.got @?= Right (Right Vanished)
        ran.waits @?= []
        exitCode (waitedExit $ waited Vanished (Seconds 0) []) @?= exitCode SubjectFailed
    , testCase "no EXIT line, supervisor gone, the record's exit 0: passed by the record, the tail kept; exit 0" $ do
        let ran = run (worldWith [record $ exitedWith 0, logEntry $ logOf "hello\n"]) $ waitOn waitInput
        ran.got @?= Right (Right $ waited Passed (Seconds 60) [headerText, "hello"])
        exitCode (waitedExit $ waited Passed (Seconds 0) []) @?= exitCode Done
    , testCase "no EXIT line, the supervisor gone and the record's exit 3: failed with 3 by the record; exit 1" $ do
        let ran = run (worldWith [record $ exitedWith 3, logEntry $ logOf "hello\n"]) $ waitOn waitInput
        fmap (fmap (.liveness)) ran.got @?= Right (Right (Failed code3))
    , testCase "no EXIT line, supervisor live: polls every poll-seconds through the clock to the bound; exit 4" $ do
        let ran = run (worldWith [record launched, logEntry $ logOf "hello\n", stat 7 100]) $ waitOn waitInput
        ran.got @?= Right (Right $ waited Running (Seconds 120) [headerText, "hello"])
        ran.waits @?= replicate 4 15
        report <- assertRight =<< assertRight ran.got
        exitCode (waitedExit report) @?= exitCode NotFinished
    , testCase "a bound shorter than the poll ends the wait at the bound: one wait of the bound's length, exit 4" $ do
        let shortBound = WaitInput {gate = namedGate, pollSeconds = Seconds 15, bound = Seconds 10}
            ran = run (worldWith [record launched, logEntry $ logOf "hello\n", stat 7 100]) $ waitOn shortBound
        fmap (fmap (.liveness)) ran.got @?= Right (Right Running)
        fmap (fmap (.elapsed)) ran.got @?= Right (Right (Seconds 70))
        ran.waits @?= [10]
    , testCase "a header naming another supervisor stops the wait as another launch's log: exit 6" $ do
        let other = headerFor demo 9 (utc 8 0) <> "\nEXIT=0\n"
            ran = run (worldWith [record launched, logEntry other, stat 7 100]) $ waitOn waitInput
        ran.got @?= Left GateError {file = logFile, why = LogNotThisLaunch demo}
        failure <- either pure (assertFailure . ("expected an error, got " <>) . show) ran.got
        exitCode (gateErrorExit failure) @?= exitCode Unreachable
    , testCase "no header stops the wait as another launch's log: exit 6" $ do
        let ran = run (worldWith [record launched, logEntry "hello\nEXIT=0\n"]) $ waitOn waitInput
        ran.got @?= Left GateError {file = logFile, why = LogNotThisLaunch demo}
    , testCase "a log that cannot be read stops the wait by name: exit 6" $ do
        let ran = run (worldWith [record launched, stat 7 100]) $ waitOn waitInput
        ran.got @?= Left GateError {file = logFile, why = logMissing}
    , testCase "the tail is the last 20 lines of a longer log" $ do
        let long = logOf $ T.unlines (map (T.pack . show) [1 .. 30 :: Int]) <> "EXIT=0\n"
            ran = run (worldWith [record launched, logEntry long]) $ waitOn waitInput
        fmap (fmap (.logTail)) ran.got @?= Right (Right (map (T.pack . show) [12 .. 30 :: Int] <> ["EXIT=0"]))
    , testCase "the exits the reports and refusals of wait produce are exactly its help's list, both ways" $ do
        let produced =
                [waitedExit $ waited liveness (Seconds 0) [] | liveness <- [Running, Passed, Failed code3, Vanished]]
                    <> [namedGateRefusalExit $ NoSuchGate namedGate]
        sortOn fromEnum (nub produced) @?= sortOn fromEnum (map fst waitExitHelp)
    ]
  where
    waitInput = WaitInput {gate = namedGate, pollSeconds = Seconds 15, bound = Seconds 60}
    waited liveness elapsed logTail' = Waited {name = demo, liveness, elapsed, logTail = logTail'}
    exitedWith code = launched {exited = Just Exited {at = clockStart, code}}


-- | @gate status@ on the fakes.
statusTests :: [TestTree]
statusTests =
    [ testCase "no gates directory is a report with no lines, exit 0" $ do
        let ran = run (worldWith []) $ status statusInput
        ran.got @?= Right (GateStatusReport [])
        exitCode (gateStatusExit $ GateStatusReport []) @?= exitCode Done
    , testCase "every .json at the top of gates/, in name order, with its liveness and last line; others ignored" $ do
        let world =
                worldWith
                    [ record launched
                    , logEntry $ logOf "hello\nEXIT=0\n"
                    , (recordPath stateDir fourthName, recordBytes $ launchedFor fourthName fourthId fourthLog)
                    , (fourthLog, TE.encodeUtf8 $ fourthHeader <> "\nEXIT=3\n")
                    , (recordPath stateDir otherName, recordBytes $ launchedFor otherName otherId otherLog)
                    , (otherLog, TE.encodeUtf8 $ otherHeader <> "\nbuilding...\n")
                    , stat 8 100
                    , (recordPath stateDir thirdName, recordBytes $ launchedFor thirdName thirdId thirdLog)
                    , (thirdLog, TE.encodeUtf8 $ thirdHeader <> "\n")
                    , (gatesDirectory stateDir <> "/notes.txt", "not a record")
                    , (gatesDirectory stateDir <> "/nested/x.json", "{not json")
                    ]
            ran = run world $ status statusInput
        ran.got
            @?= Right
                ( GateStatusReport
                    [ GateStatusLine {name = demo, liveness = Passed, lastLine = "EXIT=0"}
                    , GateStatusLine {name = fourthName, liveness = Failed code3, lastLine = "EXIT=3"}
                    , GateStatusLine {name = otherName, liveness = Running, lastLine = "building..."}
                    , GateStatusLine {name = thirdName, liveness = Vanished, lastLine = thirdHeader}
                    ]
                )
        report <- assertRight ran.got
        assertVerdictAscii $ renderGateStatus report
        assertGolden "gate-status.json" report
    , testCase "status lists the records named with recordExtension, the one source, and no other file in gates/" $ do
        let world =
                worldWith
                    [ record launched
                    , logEntry $ logOf "hello\nEXIT=0\n"
                    , (gatesDirectory stateDir </> "demo" <> recordExtension <> temporarySuffix, "{")
                    , (gatesDirectory stateDir </> "notes.txt", "not a record")
                    ]
            ran = run world $ status statusInput
        fmap (map (.name) . (.gates)) ran.got @?= Right [demo]
    , testCase "a record with its supervisor gone and its log missing or another launch's is listed by its record" $ do
        let thirdExited = (launchedFor thirdName thirdId thirdLog) {exited = Just exited3}
            world =
                worldWith
                    [ record launched
                    , logEntry $ logOf "hello\nEXIT=0\n"
                    , (recordPath stateDir otherName, recordBytes $ launchedFor otherName otherId otherLog)
                    , (recordPath stateDir thirdName, recordBytes thirdExited)
                    , (thirdLog, TE.encodeUtf8 $ headerFor thirdName 99 (utc 8 0) <> "\nhello\n")
                    ]
            ran = run world $ status statusInput
        ran.got
            @?= Right
                ( GateStatusReport
                    [ GateStatusLine {name = demo, liveness = Passed, lastLine = "EXIT=0"}
                    , GateStatusLine {name = otherName, liveness = Vanished, lastLine = ""}
                    , GateStatusLine {name = thirdName, liveness = Failed code3, lastLine = ""}
                    ]
                )
    , testCase "a record that does not decode stops the listing by name" $ do
        let bad = gatesDirectory stateDir <> "/bad.json"
            world = worldWith [record launched, logEntry $ logOf "EXIT=0\n", (bad, "{not json")]
            ran = run world $ status statusInput
        case ran.got of
            Left failure -> failure.file @?= bad
            Right other -> assertFailure $ "expected an error, got " <> show other
    , testCase "a gates directory that cannot be listed stops the listing by name" $ do
        let refusing = (worldWith []) {readRefused = \path -> if path == gatesDir then Just NoPermission else Nothing}
            ran = run refusing $ status statusInput
        ran.got @?= Left GateError {file = gatesDir, why = GatesUnlisted NoPermission}
    , testCase "status exits 4 while any gate runs and 0 otherwise, by enumeration over the livenesses" $ do
        mapM_
            (\liveness -> assertEqual (show liveness) (expectedExit liveness) $ exitOf [liveness])
            [Running, Passed, Failed code3, Vanished]
        assertEqual "a running gate beside a failed one" NotFinished $ exitOf [Failed code3, Running]
    , testCase "the exits the reports of status produce are exactly its help's list, both ways" $
        sortOn fromEnum (nub [exitOf [], exitOf [Running], exitOf [Passed], exitOf [Failed code3], exitOf [Vanished]])
            @?= sortOn fromEnum (map fst statusExitHelp)
    ]
  where
    gatesDir = gatesDirectory stateDir
    statusInput = StatusInput {gatesDir}
    exitOf livenesses = gateStatusExit $ GateStatusReport [GateStatusLine demo liveness "" | liveness <- livenesses]
    expectedExit liveness = if liveness == Running then NotFinished else Done
    exited3 = Exited {at = clockStart, code = 3}
    fourthName = gateName "fourth"
    otherName = gateName "other"
    thirdName = gateName "third"
    fourthId = ProcessIdentity {pid = Pid 10, startTicks = StartTicks 100}
    otherId = ProcessIdentity {pid = Pid 8, startTicks = StartTicks 100}
    thirdId = ProcessIdentity {pid = Pid 9, startTicks = StartTicks 100}
    fourthLog = logPath (LogDir "/tmp") (ProfileName "example") root fourthName
    otherLog = logPath (LogDir "/tmp") (ProfileName "example") root otherName
    thirdLog = logPath (LogDir "/tmp") (ProfileName "example") root thirdName
    fourthHeader = headerFor fourthName 10 (utc 8 0)
    otherHeader = headerFor otherName 8 (utc 8 0)
    thirdHeader = headerFor thirdName 9 (utc 8 0)


-- | @gate log@ on the fakes.
logTests :: [TestTree]
logTests =
    [ testCase "the log whole, with its path; exit 0" $ do
        let ran = run (worldWith [record launched, logEntry $ logOf "hello\nEXIT=0\n"]) $ gateLog namedGate
        ran.got @?= Right (Right GateLogReport {name = demo, logPath = logFile, text = logOf "hello\nEXIT=0\n"})
        report <- assertRight =<< assertRight ran.got
        exitCode (gateLogExit report) @?= exitCode Done
        assertGolden "gate-log.json" report
    , testCase "no record: refused" $ do
        let ran = run (worldWith []) $ gateLog namedGate
        ran.got @?= Right (Left (NoSuchGate namedGate))
    , testCase "a log that cannot be read: an error naming it" $ do
        let ran = run (worldWith [record launched]) $ gateLog namedGate
        ran.got @?= Left GateError {file = logFile, why = logMissing}
    , testCase "the exits the reports and refusals of log produce are exactly its help's list, both ways" $ do
        let produced =
                [ gateLogExit GateLogReport {name = demo, logPath = logFile, text = ""}
                , namedGateRefusalExit $ NoSuchGate namedGate
                ]
        sortOn fromEnum (nub produced) @?= sortOn fromEnum (map fst logExitHelp)
    ]


-- | @gate forget@ on the fakes.
forgetTests :: [TestTree]
forgetTests =
    [ testCase "a running gate is refused naming its supervisor, with the wait as the next step; nothing removed" $ do
        let ran = run (worldWith [record launched, logEntry "x", stat 7 100]) $ forget forgetInput
        ran.got @?= Right (Left (StillRunning stillRunning))
        Map.keys ran.world.disk @?= [procStatPath $ Pid 7, recordFile, logFile]
        exitCode (namedGateRefusalExit $ StillRunning stillRunning) @?= exitCode Refused
    , testCase "a gate that is not running: the record and the log removed, both named; exit 0" $ do
        let ran = run (worldWith [record launched, logEntry "x"]) $ forget forgetInput
        ran.got @?= Right (Right Forgotten {name = demo, removed = [recordFile, logFile]})
        Map.keys ran.world.disk @?= []
        report <- assertRight =<< assertRight ran.got
        exitCode (forgottenExit report) @?= exitCode Done
        assertGolden "gate-forgotten.json" report
    , testCase "a log already gone: the record alone is removed and named" $ do
        let ran = run (worldWith [record launched]) $ forget forgetInput
        ran.got @?= Right (Right Forgotten {name = demo, removed = [recordFile]})
    , testCase "a log with no record: the log alone is removed and named" $ do
        let ran = run (worldWith [logEntry "x"]) $ forget forgetInput
        ran.got @?= Right (Right Forgotten {name = demo, removed = [logFile]})
        Map.keys ran.world.disk @?= []
    , testCase "a log with no record and a live header: refused as still starting, naming the pid; nothing removed" $ do
        let ran = run (worldWith [logEntry (logOf ""), stat 7 100]) $ forget forgetInput
        ran.got @?= Right (Left (StillStarting starting))
        Map.keys ran.world.disk @?= [procStatPath $ Pid 7, logFile]
        exitCode (namedGateRefusalExit $ StillStarting starting) @?= exitCode Refused
    , testCase "a log with no record whose header names a gone supervisor: the log alone is removed and named" $ do
        let ran = run (worldWith [logEntry (logOf "")]) $ forget forgetInput
        ran.got @?= Right (Right Forgotten {name = demo, removed = [logFile]})
        Map.keys ran.world.disk @?= []
    , testCase "a stale record beside a live supervisor's header: refused as still starting, nothing removed" $ do
        let ran = run (worldWith [record stale, logEntry (logOf ""), stat 7 100]) $ forget forgetInput
        ran.got @?= Right (Left (StillStarting starting))
        Map.keys ran.world.disk @?= [procStatPath $ Pid 7, recordFile, logFile]
    , testCase "neither a record nor a log: refused as no such gate" $ do
        let ran = run (worldWith []) $ forget forgetInput
        ran.got @?= Right (Left (NoSuchGate namedGate))
    , testCase "a record still there after its removal is an error naming it, exit 5" $ do
        let ran = run (worldWith [record launched]) {removeRefused = (== recordFile)} $ forget forgetInput
        ran.got @?= Left GateError {file = recordFile, why = NotRemoved}
    , testCase "every gate error kind's exit, by enumeration: a file still there after its removal is 5, the rest 6" $
        mapM_
            (\kind -> assertEqual (show kind) (expectedExit kind) $ exitOf kind)
            [ RecordUnreadable $ StateUndecodable "name"
            , LogUnreadable LogUnreadableData {name = demo, problem = NoPermission}
            , LogNotThisLaunch demo
            , GatesUnlisted NoPermission
            , NotRemoved
            , SupervisorNotStarted $ ProgramNotFound executable
            , RecordNotWritten notWritten
            ]
    , testCase "the exits forget's reports, refusals and errors produce are exactly its help's list, both ways" $ do
        let produced =
                [ forgottenExit Forgotten {name = demo, removed = []}
                , namedGateRefusalExit $ NoSuchGate namedGate
                , namedGateRefusalExit $ StillRunning stillRunning
                , namedGateRefusalExit $ StillStarting starting
                , exitOf NotRemoved
                ]
        sortOn fromEnum (nub produced) @?= sortOn fromEnum (map fst forgetExitHelp)
    ]
  where
    forgetInput = ForgetInput {gate = namedGate, logFile}
    exitOf kind = gateErrorExit $ GateError recordFile kind
    expectedExit kind = if kind == NotRemoved then ReadBackDiffers else Unreachable
    notWritten =
        RecordNotWrittenData {supervisor = supervisorIdentity, standing = Gone, waited = Seconds 0, logTail = []}


-- | The supervisor on the real machine, serialized by the suite's one
-- thread: a real child in a scratch checkout, the record and the log in
-- a temporary directory.
realTests :: [TestTree]
realTests =
    [ testCase "a signal-killed command is supervised to EXIT=137, the shell's number, and waited on as failed 137" $
        withScratchRepo $ \repo -> withSystemTempDirectory "gate" $ \temporary -> do
            let recordFile' = temporary </> "gates" </> "demo.json"
                logFile' = temporary </> "demo.log"
                input =
                    SuperviseInput
                        { name = demo
                        , command = Argv "sh" ["-c", "kill -9 $$"]
                        , root = repo
                        , recordFile = recordFile'
                        , logFile = logFile'
                        }
                gate = NamedGate {name = demo, recordFile = recordFile'}
                waitInput = WaitInput {gate, pollSeconds = Seconds 1, bound = Seconds 1}
            exited <- assertRight =<< onReal (supervise input)
            assertEqual "the record's code" 137 exited.code
            logText <- T.readFile logFile'
            assertEqual "the log's last line" ["EXIT=137"] $ take 1 $ reverse $ T.lines logText
            waited <- assertRight =<< assertRight =<< runEff (runClockIO $ runFilesIO $ waitOn waitInput)
            assertEqual "the liveness wait reads" (Failed code137) waited.liveness
    ]
  where
    onReal = runEff . runLogNowhere . runClockIO . runFilesIO . runProcessIO . runGitProcess


-- | The gate the commands given NAME (wait, log, forget) act on.
namedGate :: NamedGate
namedGate = NamedGate {name = demo, recordFile}


-- | The demo gate's log missing, as the error kind says it.
logMissing :: GateErrorKind
logMissing = LogUnreadable LogUnreadableData {name = demo, problem = Missing}


-- | What a gate command on the fakes left: its answer, the clock's
-- waits, the world after, and the calls.
data Ran a = Ran
    { got :: a
    -- ^ What the command answered.
    , waits :: [NominalDiffTime]
    -- ^ The clock's waits, in order.
    , world :: World
    -- ^ The world as the command left it.
    , calls :: [FakeCall]
    -- ^ The calls made, in order.
    }


-- | Run a gate command on the fakes.
run :: World -> Eff '[Git, Files, Process, Clock, Log, State World, State [FakeCall]] a -> Ran a
run world program =
    let (((got, waits), _), world', calls) = runPureEff $ runFake world $ runLogCollect $ onFakes program
     in Ran {got, waits, world = world', calls}


-- | The local fakes over the world, the clock at 'clockStart'.
onFakes
    :: Eff '[Git, Files, Process, Clock, Log, State World, State [FakeCall]] a
    -> Eff '[Log, State World, State [FakeCall]] (a, [NominalDiffTime])
onFakes = runClockFake clockStart . runProcessFake . runFilesFake . runGitFake


-- | A world whose disk holds the files given, and whose detached start
-- answers the supervisor's identity and writes nothing.
worldWith :: [(FilePath, ByteString)] -> World
worldWith files =
    emptyWorld
        { disk = Map.fromList files
        , detached = Right DetachedReply {identity = supervisorIdentity, output = "", lands = Nothing}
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


-- | The demo gate's log: the header for supervisor 7, then the text.
logOf :: Text -> Text
logOf text = headerText <> "\n" <> text


-- | The demo gate's header line: supervisor 7, started at 08:00.
headerText :: Text
headerText = headerFor demo 7 (utc 8 0)


-- | The header line of a gate started at the time under the supervisor
-- pid, as the supervisor writes it.
headerFor :: GateName -> Int -> UTCTime -> Text
headerFor name supervisor startedAt = headerLine HeaderLine {name, startedAt, supervisorPid = Pid supervisor}


-- | When the fake clock starts: a minute after the launch.
clockStart :: UTCTime
clockStart = utc 8 1


-- | The example profile's state dir for the checkout.
stateDir :: StateDir
stateDir = StateDir "/state/agent-session-tools/example/-srv-example-repo"


-- | The demo gate's record path.
recordFile :: FilePath
recordFile = recordPath stateDir demo


-- | The tool's own executable on the fake machine, which the supervisor
-- is started as.
executable :: FilePath
executable = "/opt/bin/agent-session-tools"


-- | The demo gate still running under its supervisor.
stillRunning :: GateStillRunningData
stillRunning = GateStillRunningData {name = demo, supervisor = supervisorIdentity}


-- | The demo gate still starting: its log's header names supervisor pid
-- 7, and no record is written yet.
starting :: GateStillStartingData
starting = GateStillStartingData {name = demo, supervisor = Pid 7}


-- | A fresh record of a gate launched at 08:00 over a clean tree, under
-- the supervisor, with its log at the path.
launchedFor :: GateName -> ProcessIdentity -> FilePath -> Launched
launchedFor name supervisor logPath' =
    Launched
        { name
        , supervisor
        , process = childIdentity
        , cwd = root
        , command
        , logPath = logPath'
        , startedAt = utc 8 0
        , tree = Clean
        , exited = Nothing
        }


-- | The demo gate's record once the command exited 3 at 08:01, over a
-- tree with a modified file and a renamed one.
finished :: Launched
finished = launched {exited = Just Exited {at = clockStart, code = 3}, tree = Dirty [modifiedRow, renamedRow]}


-- | Exit code 137: a command killed by signal 9, as the shell shows it.
code137 :: NonZeroExit
code137 = fromMaybe (error "nonzero") $ parseNonZeroExit 137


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


-- | Generated identities.
identities :: Gen ProcessIdentity
identities = ProcessIdentity <$> pids <*> ticks
  where
    pids = Pid <$> Gen.int (Range.linear 1 99999)
    ticks = StartTicks <$> Gen.int (Range.linear 0 1000000000)


-- | Generated status rows.
rows :: Gen StatusRow
rows = StatusRow <$> Gen.enumBounded <*> Gen.enumBounded <*> word <*> Gen.maybe word
