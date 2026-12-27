{- | The gate's pure decisions, under the gate's own module name so the
suite may import the Internal modules (the fence admits a test named
under @AgentSessionTools.Gate@): a gate name's rule; the header and
EXIT lines rendered and parsed, with a property where the header
round-trips; a process's standing from its process-table line; the
liveness from the standing and the log; the tail, the last line and the
elapsed seconds; the wait's and the record wait's next steps; the
supervisor's argv.
-}
module AgentSessionTools.Gate.DecisionsTest
    ( tests
    ) where

import Data.Text (Text)
import Data.Time (addUTCTime)
import Hedgehog (Gen, forAll, property, (===))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))
import Test.Tasty.Hedgehog (testProperty)

import Data.Text qualified as T
import Hedgehog.Gen qualified as Gen
import Hedgehog.Range qualified as Range

import AgentSessionTools.Assert (assertContains, assertLeft)
import AgentSessionTools.Build
    ( code3
    , demo
    , gateNames
    , launched
    , modifiedRow
    , stale
    , statLine
    , supervisorIdentity
    , times
    , utc
    )
import AgentSessionTools.Files (FileFailure (..), FileProblem (..))
import AgentSessionTools.Gate.Failure
    ( GateErrorKind (..)
    , GateStillRunningData (..)
    , GateStillStartingData (..)
    , LaunchRefusal (..)
    )
import AgentSessionTools.Gate.Internal.Launch
    ( RecordWaitNext (..)
    , launchRefusal
    , recordPollInterval
    , recordWaitStep
    , stillStarting
    )
import AgentSessionTools.Gate.Internal.Run
    ( HeaderLine (..)
    , endsInNewline
    , exitLine
    , headerLine
    , parseExitLine
    , parseHeaderLine
    , treeState
    )
import AgentSessionTools.Gate.Internal.Wait
    ( WaitNext (..)
    , elapsedSince
    , lastLine
    , livenessFromExited
    , livenessOf
    , livenessWithoutLog
    , logTail
    , nextWaitStep
    , pidStanding
    , standing
    )
import AgentSessionTools.Gate.Types
    ( Exited (..)
    , GateName (unGateName)
    , Liveness (..)
    , ProcessStanding (..)
    , TreeState (..)
    , gateNameLengthLimit
    , parseGateName
    , tailLength
    )
import AgentSessionTools.GitHub.Types (Seconds (..))
import AgentSessionTools.Process.Identity (Pid (..), procStatPath)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Gate decisions"
        [ testCase "a gate name of letters, digits, dot, underscore and dash, not starting with a dash, is itself" $
            mapM_
                (\raw -> assertEqual (show raw) (Right raw) $ (.unGateName) <$> parseGateName raw)
                ["build", "a.b-c_1", "x", "A9", "9a", "a.b", "under_score"]
        , testCase "an empty name, . and .., and a name starting with a dash are refused, each naming its rule" $
            mapM_
                (\(raw, fragment) -> assertContains fragment =<< assertLeft (parseGateName raw))
                [("", "empty"), (".", "not ."), ("..", "not .."), ("-x", "dash")]
        , testCase
            ( "a name with a slash, a space, a NUL, a semicolon (a;b), a star (x*), a dollar (a$b) or a quote (it's) "
                <> "is refused naming the charset"
            )
            $ mapM_
                (\raw -> assertContains "letters, digits, dot, underscore and dash" =<< assertLeft (parseGateName raw))
                [ "a/b"
                , "a b"
                , "a\0b"
                , "a;b"
                , "x*"
                , "a$b"
                , "it's"
                , "a|b"
                , "a&b"
                , "a`b"
                , "a(b"
                , "a<b"
                , "a?b"
                , "a[b"
                ]
        , testCase "a name of 246 characters is itself; 247 is refused naming the limit (NAME_MAX less .json.new)" $ do
            gateNameLengthLimit @?= 246
            fmap (.unGateName) (parseGateName $ T.replicate 246 "a") @?= Right (T.replicate 246 "a")
            assertContains "246" =<< assertLeft (parseGateName $ T.replicate 247 "a")
        , testCase
            ( "the header line has its one form, and parses back; another line, or a pid past Int or negative, "
                <> "is no header"
            )
            $ do
                headerLine header @?= "# agent-session-tools gate demo started 2026-12-08T08:00:00Z supervisor 7"
                parseHeaderLine (headerLine header) @?= Just header
                parseHeaderLine "hello" @?= Nothing
                parseHeaderLine "# agent-session-tools gate a/b started 2026-12-08T08:00:00Z supervisor 7" @?= Nothing
                fmap (.supervisorPid) (parseHeaderLine $ withPid "9223372036854775807") @?= Just (Pid maxBound)
                mapM_
                    (\raw -> assertEqual (show raw) Nothing $ parseHeaderLine $ withPid raw)
                    ["9223372036854775808", "18446744073709551616", "-7"]
        , testProperty "a header line rendered and parsed is itself" $ property $ do
            line <- forAll headerLines
            parseHeaderLine (headerLine line) === Just line
        , testCase
            ( "the EXIT line is EXIT=<code>, read back as the code; EXIT=, EXIT=-1, EXIT=256, a number past Int "
                <> "(2^63 and 2^64, which a read at Int wraps to 0) and other lines are not it"
            )
            $ do
                exitLine 3 @?= "EXIT=3"
                parseExitLine "EXIT=3" @?= Just 3
                parseExitLine "EXIT=0" @?= Just 0
                parseExitLine "EXIT=255" @?= Just 255
                mapM_
                    (\line -> assertEqual (show line) Nothing $ parseExitLine line)
                    [ "EXIT="
                    , "EXIT=-1"
                    , "EXIT=256"
                    , "EXIT=9223372036854775808"
                    , "EXIT=18446744073709551616"
                    , "hello"
                    , " EXIT=3"
                    , "EXIT=3 "
                    ]
        , testCase "a log ends in a newline when its last byte is one, or when it is empty" $ do
            endsInNewline "out\n" @?= True
            endsInNewline "" @?= True
            endsInNewline "out" @?= False
        , testCase "the tree state is clean with no status row, dirty with the rows" $ do
            treeState [] @?= Clean
            treeState [modifiedRow] @?= Dirty [modifiedRow]
        , testCase "a process is live when its line is there with the identity's start ticks; else gone" $ do
            standing supervisorIdentity (Right $ statLine 7 100) @?= Live
            standing supervisorIdentity (Right $ statLine 7 101) @?= Gone
            standing supervisorIdentity (Left $ FileFailure (procStatPath $ Pid 7) Missing) @?= Gone
            standing supervisorIdentity (Right "garbage") @?= Gone
        , testCase "a pid alone is live when its line is there and parses; a missing or unparseable line is gone" $ do
            pidStanding (Right $ statLine 7 100) @?= Live
            pidStanding (Right $ statLine 7 101) @?= Live
            pidStanding (Left $ FileFailure (procStatPath $ Pid 7) Missing) @?= Gone
            pidStanding (Right "garbage") @?= Gone
        , testCase "the liveness from the record's exit: 0 passed, 1 to 255 failed with it, none or other vanished" $ do
            livenessFromExited (Just $ exitedWith 0) @?= Passed
            livenessFromExited (Just $ exitedWith 3) @?= Failed code3
            livenessFromExited Nothing @?= Vanished
            livenessFromExited (Just $ exitedWith (-9)) @?= Vanished
            livenessFromExited (Just $ exitedWith 256) @?= Vanished
        , testCase "the liveness without a usable log: a live supervisor runs; a gone one is read from the record" $ do
            livenessWithoutLog Live Nothing @?= Running
            livenessWithoutLog Live (Just $ exitedWith 3) @?= Running
            livenessWithoutLog Gone (Just $ exitedWith 0) @?= Passed
            livenessWithoutLog Gone (Just $ exitedWith 3) @?= Failed code3
            livenessWithoutLog Gone Nothing @?= Vanished
        , testCase "the liveness: EXIT=0 passed, EXIT=n failed, no EXIT line running or vanished by the standing" $ do
            livenessOf demo (Pid 7) Live (logOf "hello\nEXIT=0\n") @?= Right Passed
            livenessOf demo (Pid 7) Gone (logOf "hello\nEXIT=3\n") @?= Right (Failed code3)
            livenessOf demo (Pid 7) Live (logOf "hello\n") @?= Right Running
            livenessOf demo (Pid 7) Gone (logOf "hello\n") @?= Right Vanished
            livenessOf demo (Pid 7) Live (logOf "") @?= Right Running
        , testCase "a header naming another supervisor, or no header, is not this launch's log, the gate named" $ do
            livenessOf demo (Pid 9) Live (logOf "EXIT=0\n") @?= Left (LogNotThisLaunch demo)
            livenessOf demo (Pid 7) Live "hello\nEXIT=0\n" @?= Left (LogNotThisLaunch demo)
            livenessOf demo (Pid 7) Live "" @?= Left (LogNotThisLaunch demo)
        , testCase "the last line: the log's last line; an empty log has the empty last line" $ do
            lastLine "a\nb\n" @?= "b"
            lastLine "a\nb" @?= "b"
            lastLine "" @?= ""
        , testCase "the tail: the last 20 lines of the log" $ do
            tailLength @?= 20
            logTail (T.unlines $ map (T.pack . show) [1 .. 25 :: Int]) @?= map (T.pack . show) [6 .. 25 :: Int]
            logTail "a\n" @?= ["a"]
        , testCase "the elapsed seconds are whole seconds from one time to a later one" $
            elapsedSince (utc 8 0) (utc 8 1) @?= Seconds 60
        , testCase "a wait polls again while running under the bound, the last poll cut to the bound; else reports" $ do
            nextWaitStep (Seconds 60) (Seconds 15) (utc 8 0) (utc 8 0) Running @?= PollAfter 15
            nextWaitStep (Seconds 60) (Seconds 15) (utc 8 0) (addUTCTime 50 $ utc 8 0) Running @?= PollAfter 10
            nextWaitStep (Seconds 1) (Seconds 15) (utc 8 0) (utc 8 0) Running @?= PollAfter 1
            nextWaitStep (Seconds 60) (Seconds 15) (utc 8 0) (utc 8 1) Running @?= ReportNow
            mapM_ (\liveness -> assertEqual (show liveness) ReportNow $ stepAt (utc 8 0) liveness) ended
        , testCase "the record wait finds its supervisor's record, polls past a stale one, gives up gone or late" $ do
            recordPollInterval @?= 0.2
            step (utc 8 0) Live (Just launched) @?= RecordFound launched
            step (utc 8 0) Gone (Just launched) @?= RecordFound launched
            step (utc 8 0) Live (Just stale) @?= PollRecordAgain
            step (utc 8 0) Live Nothing @?= PollRecordAgain
            step (utc 8 0) Gone Nothing @?= GiveUp
            step (utc 8 1) Live (Just stale) @?= GiveUp
        , testCase "a record refuses a launch while its supervisor is live, and refuses nothing once it is gone" $ do
            launchRefusal launched Live @?= Just (GateStillRunning stillRunning)
            launchRefusal launched Gone @?= Nothing
        , testCase "a log's header names a gate still starting while the supervisor it names is live; gone, none" $ do
            stillStarting demo (Pid 7) Live @?= Just starting
            stillStarting demo (Pid 7) Gone @?= Nothing
        ]
  where
    starting = GateStillStartingData {name = demo, supervisor = Pid 7}
    ended = [Passed, Failed code3, Vanished]
    exitedWith code = Exited {at = utc 8 1, code}
    stepAt = nextWaitStep (Seconds 60) (Seconds 15) (utc 8 0)
    step = recordWaitStep supervisorIdentity (Seconds 60) (utc 8 0)
    stillRunning = GateStillRunningData {name = demo, supervisor = supervisorIdentity}


-- | The demo gate's log: the header for supervisor 7, then the text.
logOf :: Text -> Text
logOf text = headerLine header <> "\n" <> text


-- | The demo gate's header: supervisor 7, started at 08:00.
header :: HeaderLine
header = HeaderLine {name = demo, startedAt = utc 8 0, supervisorPid = Pid 7}


-- | The demo gate's header line with the supervisor spelled as given,
-- for a pid 'headerLine' cannot render.
withPid :: Text -> Text
withPid raw = "# agent-session-tools gate demo started 2026-12-08T08:00:00Z supervisor " <> raw


-- | Generated header lines.
headerLines :: Gen HeaderLine
headerLines = do
    name <- gateNames
    startedAt <- times
    supervisorPid <- Pid <$> Gen.int (Range.linear 1 99999)
    pure HeaderLine {name, startedAt, supervisorPid}
