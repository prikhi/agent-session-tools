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

import Data.ByteString (ByteString)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (UTCTime (..), addUTCTime, fromGregorian)
import Hedgehog (Gen, forAll, property, (===))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))
import Test.Tasty.Hedgehog (testProperty)

import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Hedgehog.Gen qualified as Gen
import Hedgehog.Range qualified as Range

import AgentSessionTools.Assert (assertContains, assertLeft)
import AgentSessionTools.Build (utc)
import AgentSessionTools.Files (FileFailure (..), FileProblem (..))
import AgentSessionTools.Gate.Internal.Launch
    ( RecordWaitNext (..)
    , launchRefusal
    , recordPollInterval
    , recordWaitStep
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
    , livenessOf
    , logTail
    , nextWaitStep
    , standing
    , tailLength
    )
import AgentSessionTools.Gate.Types
    ( GateErrorKind (..)
    , GateName (unGateName)
    , GateStillRunningData (..)
    , LaunchRefusal (..)
    , Launched (..)
    , Liveness (..)
    , ProcessStanding (..)
    , TreeState (..)
    , parseGateName
    )
import AgentSessionTools.Git (StatusLetter (..), StatusRow (..))
import AgentSessionTools.GitHub.Types (NonZeroExit, Seconds (..), parseNonZeroExit)
import AgentSessionTools.Process (Argv (..), Pid (..), ProcessIdentity (..), StartTicks (..), procStatPath)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Gate decisions"
        [ testCase "a gate name is one word with no slash, NUL or space, not . or .., not starting with a dash" $ do
            mapM_ (\raw -> fmap (.unGateName) (parseGateName raw) @?= Right raw) ["build", "a.b-c_1", "x"]
            mapM_
                (\(raw, fragment) -> assertContains fragment =<< assertLeft (parseGateName raw))
                [ ("", "empty")
                , (".", "not .")
                , ("..", "not ..")
                , ("a/b", "slash")
                , ("a b", "space")
                , ("a\0b", "NUL")
                , ("-x", "dash")
                ]
        , testCase "the header line has the design's form, and parses back; another line is no header" $ do
            headerLine header @?= "# agent-session-tools gate demo started 2026-12-08T08:00:00Z supervisor 7"
            parseHeaderLine (headerLine header) @?= Just header
            parseHeaderLine "hello" @?= Nothing
            parseHeaderLine "# agent-session-tools gate a/b started 2026-12-08T08:00:00Z supervisor 7" @?= Nothing
        , testProperty "a header line rendered and parsed is itself" $ property $ do
            line <- forAll headerLines
            parseHeaderLine (headerLine line) === Just line
        , testCase "the EXIT line is EXIT=<code>, read back as the code; EXIT=, EXIT=-1 and other lines are not it" $ do
            exitLine 3 @?= "EXIT=3"
            parseExitLine "EXIT=3" @?= Just 3
            parseExitLine "EXIT=0" @?= Just 0
            mapM_ (\line -> parseExitLine line @?= Nothing) ["EXIT=", "EXIT=-1", "hello", " EXIT=3", "EXIT=3 "]
            endsInNewline "out\n" @?= True
            endsInNewline "" @?= True
            endsInNewline "out" @?= False
            treeState [] @?= Clean
            treeState [modifiedRow] @?= Dirty [modifiedRow]
        , testCase "a process is live when its line is there with the identity's start ticks; else gone" $ do
            standing supervisorId (Right $ statLine 7 100) @?= Live
            standing supervisorId (Right $ statLine 7 101) @?= Gone
            standing supervisorId (Left $ FileFailure (procStatPath $ Pid 7) Missing) @?= Gone
            standing supervisorId (Right "garbage") @?= Gone
        , testCase "the liveness: EXIT=0 passed, EXIT=n failed, no EXIT line running or vanished by the standing" $ do
            livenessOf (Pid 7) Live (logOf "hello\nEXIT=0\n") @?= Right Passed
            livenessOf (Pid 7) Gone (logOf "hello\nEXIT=3\n") @?= Right (Failed code3)
            livenessOf (Pid 7) Live (logOf "hello\n") @?= Right Running
            livenessOf (Pid 7) Gone (logOf "hello\n") @?= Right Vanished
            livenessOf (Pid 7) Live (logOf "") @?= Right Running
        , testCase "a header naming another supervisor, or no header, is not this launch's log" $ do
            livenessOf (Pid 9) Live (logOf "EXIT=0\n") @?= Left LogNotThisLaunch
            livenessOf (Pid 7) Live "hello\nEXIT=0\n" @?= Left LogNotThisLaunch
            livenessOf (Pid 7) Live "" @?= Left LogNotThisLaunch
        , testCase "the last line and the tail: the last 20 lines; an empty log has the empty last line" $ do
            lastLine "a\nb\n" @?= "b"
            lastLine "a\nb" @?= "b"
            lastLine "" @?= ""
            tailLength @?= 20
            logTail (T.unlines $ map (T.pack . show) [1 .. 25 :: Int]) @?= map (T.pack . show) [6 .. 25 :: Int]
            logTail "a\n" @?= ["a"]
            elapsedSince (utc 8 0) (utc 8 1) @?= Seconds 60
        , testCase "a wait polls again while running under the bound, the last poll cut to the bound; else reports" $ do
            nextWaitStep (Seconds 60) (Seconds 15) (utc 8 0) (utc 8 0) Running @?= PollAfter 15
            nextWaitStep (Seconds 60) (Seconds 15) (utc 8 0) (addUTCTime 50 $ utc 8 0) Running @?= PollAfter 10
            nextWaitStep (Seconds 1) (Seconds 15) (utc 8 0) (utc 8 0) Running @?= PollAfter 1
            nextWaitStep (Seconds 60) (Seconds 15) (utc 8 0) (utc 8 1) Running @?= ReportNow
            mapM_ (\liveness -> nextWaitStep (Seconds 60) (Seconds 15) (utc 8 0) (utc 8 0) liveness @?= ReportNow) ended
        , testCase "the record wait finds its supervisor's record, polls past a stale one, gives up gone or late" $ do
            step (utc 8 0) Live (Just launched) @?= RecordFound launched
            step (utc 8 0) Gone (Just launched) @?= RecordFound launched
            step (utc 8 0) Live (Just stale) @?= PollRecordAgain
            step (utc 8 0) Live Nothing @?= PollRecordAgain
            step (utc 8 0) Gone Nothing @?= GiveUp
            step (utc 8 1) Live (Just stale) @?= GiveUp
            recordPollInterval @?= 0.2
            launchRefusal launched Live @?= Just (GateStillRunning stillRunning)
            launchRefusal launched Gone @?= Nothing
        ]
  where
    ended = [Passed, Failed code3, Vanished]
    step = recordWaitStep supervisorId (Seconds 60) (utc 8 0)
    stillRunning = GateStillRunningData {name = demo, supervisor = supervisorId}


-- | The demo gate's log: the header for supervisor 7, then the text.
logOf :: Text -> Text
logOf text = headerLine header <> "\n" <> text


-- | The demo gate's header: supervisor 7, started at 08:00.
header :: HeaderLine
header = HeaderLine {name = demo, startedAt = utc 8 0, supervisor = Pid 7}


-- | A @/proc/<pid>/stat@ line whose field 22 is the ticks.
statLine :: Int -> Int -> ByteString
statLine pid ticks =
    TE.encodeUtf8 $
        T.pack (show pid) <> " (x) S 1 7 7 0 -1 4194560 0 0 0 0 0 0 0 0 20 0 1 0 " <> T.pack (show ticks) <> " 1000 0\n"


-- | The gate every case names.
demo :: GateName
demo = either (error . T.unpack) id $ parseGateName "demo"


-- | The supervisor's identity: pid 7 at ticks 100.
supervisorId :: ProcessIdentity
supervisorId = ProcessIdentity {pid = Pid 7, startTicks = StartTicks 100}


-- | A fresh record of the demo gate under the supervisor.
launched :: Launched
launched =
    Launched
        { name = demo
        , supervisor = supervisorId
        , process = ProcessIdentity {pid = Pid 8, startTicks = StartTicks 101}
        , cwd = "/srv/example-repo"
        , command = Argv "sh" ["-c", "echo hello; exit 3"]
        , logPath = "/tmp/demo.log"
        , startedAt = utc 8 0
        , tree = Clean
        , exited = Nothing
        }


-- | An earlier launch's record of the same name: another supervisor.
stale :: Launched
stale =
    Launched
        { name = demo
        , supervisor = ProcessIdentity {pid = Pid 5, startTicks = StartTicks 50}
        , process = ProcessIdentity {pid = Pid 6, startTicks = StartTicks 51}
        , cwd = "/srv/example-repo"
        , command = Argv "sh" ["-c", "echo hello; exit 3"]
        , logPath = "/tmp/demo.log"
        , startedAt = utc 7 0
        , tree = Clean
        , exited = Nothing
        }


-- | Exit code 3.
code3 :: NonZeroExit
code3 = fromMaybe (error "nonzero") $ parseNonZeroExit 3


-- | A modified file in the work tree.
modifiedRow :: StatusRow
modifiedRow = StatusRow {index = Unmodified, workTree = Modified, path = "src/a.hs", renamedFrom = Nothing}


-- | Generated header lines.
headerLines :: Gen HeaderLine
headerLines = do
    name <- gateNames
    startedAt <- times
    supervisor <- Pid <$> Gen.int (Range.linear 1 99999)
    pure HeaderLine {name, startedAt, supervisor}


-- | Generated gate names: a word, which starts with a letter or digit.
gateNames :: Gen GateName
gateNames = either (error . T.unpack) id . parseGateName . T.pack <$> word


-- | Generated times in December 2026, to the millisecond.
times :: Gen UTCTime
times = do
    day <- fromGregorian 2026 12 <$> Gen.int (Range.linear 1 28)
    milliseconds <- Gen.int (Range.linear 0 86399999)
    pure $ UTCTime day $ fromIntegral milliseconds / 1000


-- | A word of letters, digits, dots, dashes and underscores, starting
-- with a letter or digit.
word :: Gen String
word = (:) <$> Gen.alphaNum <*> Gen.string (Range.linear 0 12) (Gen.element $ ['a' .. 'z'] <> ['0' .. '9'] <> "._-")
