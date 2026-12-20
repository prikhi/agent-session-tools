{- | The transcript's decoders, under the transcript's own module name so
the suite may import the Internal modules (the fence admits a test
named under @AgentSessionTools.Transcript@): the fixture session
decoded whole (the records per kind counted; the fields of one record
of each kind the commands read), the old-form agent file's drifting
usage read as written, the new-form agent's attachment of another kind;
hand-written lines for the edges (a line without a type, a line that
is not JSON, the smallest records, a null usage, a usage missing a
count, a null model, a timestamp with milliseconds, a content array
with a block of another type, a queue operation without content, an
attachment without an origin or without its object); the file's line
numbering with a bad third line, a partial last line and an empty file;
and the meta's description, a meta without one, one that is not JSON
and one whose description is not a string. The fixtures' derivation is
the header of "AgentSessionTools.TranscriptTest".
-}
module AgentSessionTools.Transcript.WireTest
    ( tests
    ) where

import Data.Bifunctor (first)
import Data.Maybe (mapMaybe)
import Data.Text (Text)
import Data.Time (addUTCTime)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

import Data.ByteString.Lazy qualified as LBS

import AgentSessionTools.Assert (assertContains, assertLeft, assertRight)
import AgentSessionTools.Build (clock, modelName, tokens)
import AgentSessionTools.Fixture (fixtureFile)
import AgentSessionTools.Transcript.Failure (LineUndecodableData (..))
import AgentSessionTools.Transcript.Internal.Wire
    ( AssistantData (..)
    , AttachmentData (..)
    , QueueOperationData (..)
    , Record (..)
    , UserData (..)
    , decodeAgentMeta
    , decodeRecord
    , decodeTranscript
    )
import AgentSessionTools.Transcript.Types (Tokens (..))


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Transcript wire"
        [ testGroup "the fixture session" fixtureTests
        , testGroup "one line" lineTests
        , testGroup "a whole file" fileTests
        , testGroup "a meta file" metaTests
        ]


-- | The fixture files decoded whole.
fixtureTests :: [TestTree]
fixtureTests =
    [ testCase "the session's 36 records by kind: 6 assistant, 14 user, 4 attachment, 6 queue operations, 6 other" $ do
        records <- sessionRecords
        length records @?= 36
        (length $ assistants records, length $ users records) @?= (6, 14)
        (length $ attachments records, length $ operations records) @?= (4, 6)
        [kind | Other kind <- records]
            @?= ["last-prompt", "mode", "api-request", "file-history-snapshot", "system", "system"]
    , testCase "the typed turn: its time, no flags, human origin, the string content as text" $ do
        records <- sessionRecords
        one (\user -> user.text == Just "Start the example run.") (users records)
            @?= UserData
                { at = Just $ clock 9 0 0
                , isMeta = False
                , isCompactSummary = False
                , isToolResult = False
                , origin = Just "human"
                , text = Just "Start the example run."
                }
    , testCase "a tool result is marked, its block as [tool_result]; the caveat is meta; the summary is marked" $ do
        records <- sessionRecords
        let toolResult = one (.isToolResult) (users records)
        toolResult.text @?= Just "[tool_result]"
        let caveat = one (\held -> held.text == caveatText) (users records)
        caveat.isMeta @?= True
        let summary = one (.isCompactSummary) (users records)
        summary.origin @?= Nothing
    , testCase "an assistant record: its id, model and usage; null ones are none; the synthetic's zeros" $ do
        records <- sessionRecords
        let first' = one (\held -> held.at == Just (clock 9 0 5)) (assistants records)
        (first'.messageId, first'.model, first'.usage)
            @?= (Just "msg_example_0001", Just $ modelName "claude-example-5", Just $ tokens 100 2000 30000 400)
        let nulls = one (\held -> held.messageId == Just "msg_example_0003") (assistants records)
        (nulls.model, nulls.usage) @?= (Nothing, Nothing)
        let synthetic = one (\held -> held.model == Just (modelName "<synthetic>")) (assistants records)
        synthetic.usage @?= Just (tokens 0 0 0 0)
    , testCase "the attachments: the human queued command's prompt and origin; the reminder has neither" $ do
        records <- sessionRecords
        let human = one (\held -> held.origin == Just "human") (attachments records)
        (human.at, human.kind, human.prompt)
            @?= (Just $ addUTCTime 1.5 $ clock 9 5 0, "queued_command", Just "Also check the example log.")
        let reminder = one (\held -> held.kind == "total_tokens_reminder") (attachments records)
        (reminder.origin, reminder.prompt) @?= (Nothing, Nothing)
    , testCase "the queue operations: an enqueue with its content, a dequeue with none, the removal's content" $ do
        records <- sessionRecords
        map (.operation) (operations records) @?= ["enqueue", "remove", "enqueue", "dequeue", "enqueue", "popAll"]
        let dequeue = one (\held -> held.operation == "dequeue") (operations records)
        dequeue.content @?= Nothing
        let removal = one (\held -> held.operation == "remove") (operations records)
        removal.content @?= Just "Also check the example log."
    , testCase "the old-form agent file: one message's three records carry the stream-start usage then the final" $ do
        records <- agentRecords "agent-0123456789abcdef0.jsonl"
        map (fmap (.output) . (.usage)) (assistants records) @?= [Just 4, Just 4, Just 348]
        map (.messageId) (assistants records) @?= replicate 3 (Just "msg_agent_0001")
    , testCase "the new-form agent file: an attachment of another kind, with no origin or prompt" $ do
        records <- agentRecords "agent-0123456789abcdef1.jsonl"
        map (\held -> (held.kind, held.origin, held.prompt)) (attachments records) @?= [("date", Nothing, Nothing)]
    ]


-- | 'decodeRecord' on hand-written lines.
lineTests :: [TestTree]
lineTests =
    [ testCase "a line without a type is refused naming the key; one that is not JSON, or a non-string type, too" $ do
        assertContains "type" =<< assertLeft (decodeRecord "{\"a\":1}")
        _ <- assertLeft $ decodeRecord "not json"
        _ <- assertLeft $ decodeRecord "{\"type\":3}"
        pure ()
    , testCase "the smallest records: a user with every field missing, an assistant with no message" $ do
        decodeRecord "{\"type\":\"user\"}"
            @?= Right
                ( UserRecord
                    UserData
                        { at = Nothing
                        , isMeta = False
                        , isCompactSummary = False
                        , isToolResult = False
                        , origin = Nothing
                        , text = Nothing
                        }
                )
        decodeRecord "{\"type\":\"assistant\"}"
            @?= Right
                (AssistantRecord AssistantData {at = Nothing, messageId = Nothing, model = Nothing, usage = Nothing})
    , testCase "a null usage, a usage missing a count and a null model are each none" $ do
        usageOf "{\"type\":\"assistant\",\"message\":{\"id\":\"m\",\"model\":\"x\",\"usage\":null}}" @?= Nothing
        usageOf
            ( "{\"type\":\"assistant\",\"message\":{\"id\":\"m\",\"model\":\"x\",\"usage\":"
                <> "{\"input_tokens\":1,\"cache_creation_input_tokens\":1,\"cache_read_input_tokens\":1}}}"
            )
            @?= Nothing
        modelOf "{\"type\":\"assistant\",\"message\":{\"id\":\"m\",\"model\":null}}" @?= Nothing
    , testCase "a timestamp with milliseconds decodes to the time" $
        atOf "{\"type\":\"user\",\"timestamp\":\"2026-12-08T09:05:00.100Z\"}" @?= Just (addUTCTime 0.1 $ clock 9 5 0)
    , testCase "a content array joins its text blocks by a blank line, a block of another type as its type" $
        textOf
            ( "{\"type\":\"user\",\"message\":{\"content\":[{\"type\":\"text\",\"text\":\"a\"},"
                <> "{\"type\":\"image\"},{\"type\":\"text\",\"text\":\"b\"}]}}"
            )
            @?= Just "a\n\n[image]\n\nb"
    , testCase "a queue operation without content, and an attachment without an origin, carry none" $ do
        decodeRecord "{\"type\":\"queue-operation\",\"operation\":\"dequeue\"}"
            @?= Right (QueueOperationRecord QueueOperationData {at = Nothing, operation = "dequeue", content = Nothing})
        decodeRecord "{\"type\":\"attachment\",\"attachment\":{\"type\":\"date\"}}"
            @?= Right
                (AttachmentRecord AttachmentData {at = Nothing, kind = "date", origin = Nothing, prompt = Nothing})
    , testCase "an attachment record without its attachment object is refused" $ do
        _ <- assertLeft $ decodeRecord "{\"type\":\"attachment\"}"
        pure ()
    ]
  where
    usageOf line = case decodeRecord line of
        Right (AssistantRecord held) -> held.usage
        _ -> Nothing
    modelOf line = case decodeRecord line of
        Right (AssistantRecord held) -> held.model
        _ -> Nothing
    atOf line = case decodeRecord line of
        Right (UserRecord held) -> held.at
        _ -> Nothing
    textOf line = case decodeRecord line of
        Right (UserRecord held) -> held.text
        _ -> Nothing


-- | 'decodeTranscript'.
fileTests :: [TestTree]
fileTests =
    [ testCase "a third line that is not JSON names line 3 with the decoder's message" $ do
        failure <- assertLeft $ decodeTranscript "{\"type\":\"mode\"}\n{\"type\":\"mode\"}\nnope\n"
        failure.line @?= 3
        assertContains "nope" failure.why
    , testCase "a partial last line (a file still being written) names its line" $
        first (.line) (decodeTranscript "{\"type\":\"mode\"}\n{\"type\":\"us") @?= Left 2
    , testCase "an empty file holds no record; a trailing newline adds none" $ do
        decodeTranscript "" @?= Right []
        fmap length (decodeTranscript "{\"type\":\"mode\"}\n") @?= Right 1
    ]


-- | 'decodeAgentMeta'.
metaTests :: [TestTree]
metaTests =
    [ testCase "the fixture meta's description; a meta without one, one not JSON and a non-string one are none" $ do
        meta <- LBS.toStrict <$> fixtureFile "transcript/example-session/subagents/agent-0123456789abcdef0.meta.json"
        decodeAgentMeta meta @?= Just "example lane"
        decodeAgentMeta "{\"agentType\":\"x\"}" @?= Nothing
        decodeAgentMeta "nope" @?= Nothing
        decodeAgentMeta "{\"description\":3}" @?= Nothing
    ]


-- | The fixture session's records.
sessionRecords :: IO [Record]
sessionRecords = fixtureRecords "transcript/example-session.jsonl"


-- | A fixture agent file's records.
agentRecords :: FilePath -> IO [Record]
agentRecords name = fixtureRecords $ "transcript/example-session/subagents/" <> name


-- | A fixture file's records, whole.
fixtureRecords :: FilePath -> IO [Record]
fixtureRecords name = assertRight . decodeTranscript . LBS.toStrict =<< fixtureFile name


-- | The assistant records.
assistants :: [Record] -> [AssistantData]
assistants = mapMaybe $ \case
    AssistantRecord held -> Just held
    _ -> Nothing


-- | The user records.
users :: [Record] -> [UserData]
users = mapMaybe $ \case
    UserRecord held -> Just held
    _ -> Nothing


-- | The attachment records.
attachments :: [Record] -> [AttachmentData]
attachments = mapMaybe $ \case
    AttachmentRecord held -> Just held
    _ -> Nothing


-- | The queue-operation records.
operations :: [Record] -> [QueueOperationData]
operations = mapMaybe $ \case
    QueueOperationRecord held -> Just held
    _ -> Nothing


-- | The caveat record's text, as the fixture spells it.
caveatText :: Maybe Text
caveatText = Just "<local-command-caveat>Caveat: example caveat</local-command-caveat>"


-- | The one record the predicate picks; a case names what it looked
-- for by the predicate's text in the failure's absence.
one :: (Show a) => (a -> Bool) -> [a] -> a
one picks held = case filter picks held of
    [found] -> found
    _ -> error $ "expected one record, got " <> show (filter picks held)
