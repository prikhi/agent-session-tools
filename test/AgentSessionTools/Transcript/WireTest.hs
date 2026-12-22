{- | The transcript's decoders, under the transcript's own module name so
the suite may import the Internal modules (the fence admits a test
named under @AgentSessionTools.Transcript@): the fixture session
decoded whole (the records per kind counted; the fields of one record
of each kind the commands read; the one-hour tier), the old-form
subagent file's drifting usage read as written, the new-form subagent's
attachment of another kind and its one-hour tier; hand-written lines
for the edges (a line without a
type, a line that is not JSON, the smallest records, a message without
its id or its usage, a null usage, a usage missing a count or with a
count of the wrong type, a null model, a timestamp with milliseconds, a
content array with a block of another type, a content of another type,
a block without its type, a text block without its text, a queue
operation without content or without
its operation, an attachment without an origin, without its object or
without its type); the file's line numbering with a bad third line, a
partial last line, an empty line, an empty file and a line that is not
UTF-8; the Bash-command decoder over the same lines (the census
fixture session's Bash commands whole, the credential-looking one
among them, since dropping credential-looking commands is the
census's job, not the decoder's; hand-written lines for a Bash block,
a Bash input carrying a description and a timeout, a tool-use block of
another name, a Write block whose content holds a command, a text
block, a user record (its content array holding a Bash block too), an
assistant content that is a string, and the refusals: a content of
another shape, a block not an object, a block without its type, a Bash
block whose command is absent or not a string, a line that is not
JSON); and the meta's description, a meta without one, one that is not
JSON and one whose description is not a string. The old and new forms
are the ones the header of "AgentSessionTools.TranscriptTest" names,
with the fixtures' derivation; the census fixture's is in the header of
"AgentSessionTools.CensusTest".
-}
module AgentSessionTools.Transcript.WireTest
    ( tests
    ) where

import Data.Bifunctor (first)
import Data.Maybe (mapMaybe)
import Data.Text (Text)
import Data.Time (UTCTime, addUTCTime)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

import Data.ByteString.Lazy qualified as LBS

import AgentSessionTools.Assert (assertContains, assertLeft, assertRight)
import AgentSessionTools.Build (clock, modelName, tokens)
import AgentSessionTools.Fixture (fixtureFile)
import AgentSessionTools.Transcript.Failure
    ( LineNotUtf8Data (..)
    , LineUndecodableData (..)
    , TranscriptProblem (..)
    )
import AgentSessionTools.Transcript.Internal.Wire
    ( AssistantData (..)
    , AttachmentData (..)
    , MessageId (..)
    , QueueOperationData (..)
    , Record (..)
    , UserData (..)
    , decodeCommands
    , decodeLineCommands
    , decodeRecord
    , decodeSubagentMeta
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
        , testGroup "the commands of a line and of a file" commandTests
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
    , testCase "the typed turn: its time; not a tool result, not meta, not a summary; human origin; typed; text" $ do
        records <- sessionRecords
        typedTurn <- one "the typed turn" (\user -> user.text == Just "Start the example run.") (users records)
        typedTurn
            @?= UserData
                { at = Just $ clock 9 0 0
                , isMeta = False
                , isCompactSummary = False
                , isToolResult = False
                , origin = Just "human"
                , promptSource = Just "typed"
                , text = Just "Start the example run."
                }
    , testCase "the queued delivery is a user record of human origin written as the queue delivered it" $ do
        records <- sessionRecords
        delivered <- one "the queued delivery" (\user -> user.text == Just "Then stop.") (users records)
        (delivered.origin, delivered.promptSource) @?= (Just "human", Just "queued")
    , testCase
        "a tool result is marked, its block standing as its type; the caveat is meta; the summary: no origin"
        $ do
            records <- sessionRecords
            toolResult <- one "the tool result" (.isToolResult) (users records)
            toolResult.text @?= Just "[tool_result]"
            caveat <- one "the caveat" (\user -> user.text == caveatText) (users records)
            caveat.isMeta @?= True
            summary <- one "the compact summary" (.isCompactSummary) (users records)
            summary.origin @?= Nothing
    , testCase "an assistant record: its id, model, usage and one-hour tier; nulls are none; synthetic zeros" $ do
        records <- sessionRecords
        earliest <- one "the first assistant record" (atTime $ clock 9 0 5) (assistants records)
        earliest.messageId @?= Just (MessageId "msg_example_0001")
        earliest.model @?= Just (modelName "claude-example-5")
        (earliest.usage, earliest.cacheWriteOneHour) @?= (Just $ tokens 100 2000 30000 400, 0)
        second <- one "the second message" (messageIs "msg_example_0002") (assistants records)
        (second.usage, second.cacheWriteOneHour) @?= (Just $ tokens 50 1000 20000 200, 300)
        nulls <- one "the null-model record" (messageIs "msg_example_0003") (assistants records)
        (nulls.model, nulls.usage, nulls.cacheWriteOneHour) @?= (Nothing, Nothing, 0)
        synthetic <-
            one "the synthetic record" (modelIs "<synthetic>") (assistants records)
        (synthetic.usage, synthetic.cacheWriteOneHour) @?= (Just $ tokens 0 0 0 0, 0)
    , testCase "the attachments: the human queued command's prompt and origin; the reminder has neither" $ do
        records <- sessionRecords
        human <- one "the human queued command" (\attachment -> attachment.origin == Just "human") (attachments records)
        (human.at, human.kind, human.prompt)
            @?= (Just $ addUTCTime 1.5 $ clock 9 5 0, "queued_command", Just "Also check the example log.")
        reminder <- one "the reminder" (\attachment -> attachment.kind == "total_tokens_reminder") (attachments records)
        (reminder.origin, reminder.prompt) @?= (Nothing, Nothing)
    , testCase "the queue operations in file order, each with its content: the dequeue's none, the popAll's empty" $ do
        records <- sessionRecords
        map (.operation) (operations records) @?= ["enqueue", "remove", "enqueue", "dequeue", "enqueue", "popAll"]
        map (.content) (operations records)
            @?= [ Just "Also check the example log."
                , Just "Also check the example log."
                , Just "Then stop."
                , Nothing
                , Just "<task-notification>example task done</task-notification>"
                , Just ""
                ]
    , testCase "the old-form subagent file: a message's three records carry the stream-start usage then the final" $ do
        records <- subagentRecords "agent-0123456789abcdef0.jsonl"
        map (fmap (.output) . (.usage)) (assistants records) @?= [Just 4, Just 4, Just 348]
        map (.messageId) (assistants records) @?= replicate 3 (Just $ MessageId "msg_agent_0001")
    , testCase "the new-form subagent file: another attachment kind, no origin or prompt; its one-hour tier" $ do
        records <- subagentRecords "agent-0123456789abcdef1.jsonl"
        map (\attachment -> (attachment.kind, attachment.origin, attachment.prompt)) (attachments records)
            @?= [("date", Nothing, Nothing)]
        map (.cacheWriteOneHour) (assistants records) @?= [40, 40]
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
                        , promptSource = Nothing
                        , text = Nothing
                        }
                )
        decodeRecord "{\"type\":\"assistant\"}"
            @?= Right
                ( AssistantRecord
                    AssistantData
                        { at = Nothing
                        , messageId = Nothing
                        , model = Nothing
                        , usage = Nothing
                        , cacheWriteOneHour = 0
                        }
                )
    , testCase "a message without its id, or without its usage, decodes with none: lenient under a known type" $ do
        noId <- assistantOf $ "{\"type\":\"assistant\",\"message\":{\"model\":\"x\",\"usage\":" <> fourCounts <> "}}"
        (noId.messageId, noId.usage) @?= (Nothing, Just $ tokens 1 1 1 1)
        noUsage <- assistantOf "{\"type\":\"assistant\",\"message\":{\"id\":\"m\",\"model\":\"x\"}}"
        (noUsage.messageId, noUsage.usage) @?= (Just $ MessageId "m", Nothing)
    , testCase "a null usage, a usage missing a count and a null model are each none" $ do
        nullUsage <- assistantOf "{\"type\":\"assistant\",\"message\":{\"id\":\"m\",\"model\":\"x\",\"usage\":null}}"
        nullUsage.usage @?= Nothing
        missingCount <-
            assistantOf $
                "{\"type\":\"assistant\",\"message\":{\"id\":\"m\",\"model\":\"x\",\"usage\":"
                    <> "{\"input_tokens\":1,\"cache_creation_input_tokens\":1,\"cache_read_input_tokens\":1}}}"
        missingCount.usage @?= Nothing
        nullModel <- assistantOf "{\"type\":\"assistant\",\"message\":{\"id\":\"m\",\"model\":null}}"
        nullModel.model @?= Nothing
    , testCase "a usage count of the wrong JSON type is refused: the line fails" $ do
        _ <-
            assertLeft $
                decodeRecord $
                    "{\"type\":\"assistant\",\"message\":{\"usage\":{\"input_tokens\":\"1\","
                        <> "\"cache_creation_input_tokens\":1,\"cache_read_input_tokens\":1,\"output_tokens\":1}}}"
        pure ()
    , testCase "the one-hour tier is read from the cache_creation object, 0 when the object or the count is absent" $ do
        tiered <-
            assistantOf $
                "{\"type\":\"assistant\",\"message\":{\"usage\":"
                    <> "{\"cache_creation\":{\"ephemeral_5m_input_tokens\":2,\"ephemeral_1h_input_tokens\":7}}}}"
        tiered.cacheWriteOneHour @?= 7
        noTier <- assistantOf "{\"type\":\"assistant\",\"message\":{\"usage\":{\"cache_creation\":{}}}}"
        noTier.cacheWriteOneHour @?= 0
        noObject <- assistantOf "{\"type\":\"assistant\",\"message\":{\"usage\":{\"input_tokens\":1}}}"
        noObject.cacheWriteOneHour @?= 0
    , testCase "a timestamp with milliseconds decodes to the time" $ do
        user <- userOf "{\"type\":\"user\",\"timestamp\":\"2026-12-08T09:05:00.100Z\"}"
        user.at @?= Just (addUTCTime 0.1 $ clock 9 5 0)
    , testCase "a content array joins its text blocks by a blank line, a block of another type as its type" $ do
        user <-
            userOf $
                "{\"type\":\"user\",\"message\":{\"content\":[{\"type\":\"text\",\"text\":\"a\"},"
                    <> "{\"type\":\"image\"},{\"type\":\"text\",\"text\":\"b\"}]}}"
        user.text @?= Just "a\n\n[image]\n\nb"
    , testCase
        "a content of another type, a block not an object or without its type, a text block without its text: refused"
        $ do
            _ <- assertLeft $ decodeRecord "{\"type\":\"user\",\"message\":{\"content\":3}}"
            _ <- assertLeft $ decodeRecord "{\"type\":\"user\",\"message\":{\"content\":[\"a\"]}}"
            _ <- assertLeft $ decodeRecord "{\"type\":\"user\",\"message\":{\"content\":[{\"text\":\"a\"}]}}"
            _ <- assertLeft $ decodeRecord "{\"type\":\"user\",\"message\":{\"content\":[{\"type\":\"text\"}]}}"
            pure ()
    , testCase "a queue operation without content, and an attachment without an origin, carry none" $ do
        decodeRecord "{\"type\":\"queue-operation\",\"operation\":\"dequeue\"}"
            @?= Right (QueueOperationRecord QueueOperationData {at = Nothing, operation = "dequeue", content = Nothing})
        decodeRecord "{\"type\":\"attachment\",\"attachment\":{\"type\":\"date\"}}"
            @?= Right
                (AttachmentRecord AttachmentData {at = Nothing, kind = "date", origin = Nothing, prompt = Nothing})
    , testCase
        "an attachment record without its object or its type, and a queue operation without its operation: refused"
        $ do
            _ <- assertLeft $ decodeRecord "{\"type\":\"attachment\"}"
            _ <- assertLeft $ decodeRecord "{\"type\":\"attachment\",\"attachment\":{\"prompt\":\"x\"}}"
            _ <- assertLeft $ decodeRecord "{\"type\":\"queue-operation\",\"content\":\"x\"}"
            pure ()
    ]
  where
    fourCounts =
        "{\"input_tokens\":1,\"cache_creation_input_tokens\":1,\"cache_read_input_tokens\":1,\"output_tokens\":1}"


-- | 'decodeTranscript'.
fileTests :: [TestTree]
fileTests =
    [ testCase "a third line that is not JSON names line 3 with the decoder's message, which quotes the line" $ do
        failure <- assertLeft $ decodeTranscript "{\"type\":\"mode\"}\n{\"type\":\"mode\"}\nnope\n"
        failure @?= undecodableAt 3 "nope"
    , testCase "a partial last line (a file still being written) names its line" $
        first lineOf (decodeTranscript "{\"type\":\"mode\"}\n{\"type\":\"us") @?= Left (Just 2)
    , testCase "an empty line inside the file is refused as any line that is not JSON, naming its number" $
        decodeTranscript "{\"type\":\"mode\"}\n\n{\"type\":\"mode\"}\n"
            @?= Left (LineUndecodable LineUndecodableData {line = 2, why = endOfInput})
    , testCase "a trailing newline adds no record" $
        fmap length (decodeTranscript "{\"type\":\"mode\"}\n") @?= Right 1
    , testCase "an empty file holds no record, which is a problem of its own: a transcript holds at least its first" $
        decodeTranscript "" @?= Left NoRecord
    , testCase "a line holding a byte that is not UTF-8 names its line and the offset where its valid UTF-8 ends" $
        decodeTranscript "{\"type\":\"mode\"}\n{\"a\":\"\xff\"}\n"
            @?= Left (LineNotUtf8 LineNotUtf8Data {line = 2, offset = 6})
    ]


-- | 'decodeLineCommands' and 'decodeCommands', the Bash-command decoder.
commandTests :: [TestTree]
commandTests =
    [ testCase "the census fixture's main file holds five Bash commands in file order, the credential-looking too" $ do
        commands <- assertRight . decodeCommands . LBS.toStrict =<< fixtureFile "transcript/census-session.jsonl"
        length commands @?= 5
        take 1 commands @?= ["git status --short"]
        -- The second, the long launch, is pinned in CensusTest.
        drop 2 commands
            @?= [ "GH_TOKEN=example-value gh pr view 7"
                , "for i in $(seq 1 3); do echo $i; done"
                , "ls /srv/example/notes/run-a"
                ]
    , testCase "the census fixture's subagent file holds two Bash commands" $ do
        commands <- assertRight . decodeCommands . LBS.toStrict =<< fixtureFile censusSubagent
        commands @?= ["git status --short", "make check 2>&1 | tail -n 5"]
    , testCase "the example fixture through the Bash-command decoder: its one Bash command; the same line rules" $ do
        commands <- assertRight . decodeCommands . LBS.toStrict =<< fixtureFile "transcript/example-session.jsonl"
        commands @?= ["true"]
        -- A file with no record and a bad second line are refused as the record decoder refuses them.
        decodeCommands "" @?= Left NoRecord
        first lineOf (decodeCommands "{\"type\":\"mode\"}\nnope\n") @?= Left (Just 2)
    , testCase "a Bash block yields its command; a description and a timeout beside it change nothing" $ do
        decodeLineCommands
            (assistantWith "{\"type\":\"tool_use\",\"id\":\"t\",\"name\":\"Bash\",\"input\":{\"command\":\"true\"}}")
            @?= Right ["true"]
        decodeLineCommands
            ( assistantWith $
                "{\"type\":\"tool_use\",\"id\":\"t\",\"name\":\"Bash\","
                    <> "\"input\":{\"command\":\"git status\",\"description\":\"Show it\",\"timeout\":600000}}"
            )
            @?= Right ["git status"]
    , testCase "two Bash blocks of one record yield both, in order" $
        decodeLineCommands
            ( assistantWith $
                "{\"type\":\"tool_use\",\"id\":\"t1\",\"name\":\"Bash\",\"input\":{\"command\":\"a\"}},"
                    <> "{\"type\":\"tool_use\",\"id\":\"t2\",\"name\":\"Bash\",\"input\":{\"command\":\"b\"}}"
            )
            @?= Right ["a", "b"]
    , testCase "a tool-use block of another name, a Write block holding a command, and a text block yield none" $ do
        decodeLineCommands
            (assistantWith "{\"type\":\"tool_use\",\"id\":\"t\",\"name\":\"Read\",\"input\":{\"file_path\":\"/f\"}}")
            @?= Right []
        decodeLineCommands
            ( assistantWith $
                "{\"type\":\"tool_use\",\"id\":\"t\",\"name\":\"Write\","
                    <> "\"input\":{\"file_path\":\"/tmp/x.sh\",\"content\":\"nohup sleep 1 &\\n\"}}"
            )
            @?= Right []
        decodeLineCommands (assistantWith "{\"type\":\"text\",\"text\":\"nohup sleep 1 &\"}") @?= Right []
        -- A block of another name carrying a command key is not a Bash call: the name decides, not the key.
        decodeLineCommands (assistantWith "{\"type\":\"tool_use\",\"name\":\"Other\",\"input\":{\"command\":\"x\"}}")
            @?= Right []
    , testCase "a user record, an assistant without content, and one whose content is a string yield none" $ do
        decodeLineCommands "{\"type\":\"user\",\"message\":{\"content\":\"nohup sleep 1 &\"}}" @?= Right []
        -- The record's type decides: a user record whose content array holds a Bash block yields none.
        decodeLineCommands
            ( "{\"type\":\"user\",\"message\":{\"content\":"
                <> "[{\"type\":\"tool_use\",\"name\":\"Bash\",\"input\":{\"command\":\"true\"}}]}}"
            )
            @?= Right []
        decodeLineCommands "{\"type\":\"assistant\"}" @?= Right []
        decodeLineCommands "{\"type\":\"assistant\",\"message\":{\"content\":\"nohup sleep 1 &\"}}" @?= Right []
    , testCase
        ( "a content of another shape, a block not an object or without its type, a Bash block without a "
            <> "string command, a non-JSON line: refused"
        )
        $ do
            assertContains "content"
                =<< assertLeft (decodeLineCommands "{\"type\":\"assistant\",\"message\":{\"content\":{}}}")
            _ <- assertLeft $ decodeLineCommands "{\"type\":\"assistant\",\"message\":{\"content\":3}}"
            -- A null content is an absent one to aeson's optional key reader, as the record decoder reads it.
            decodeLineCommands "{\"type\":\"assistant\",\"message\":{\"content\":null}}" @?= Right []
            _ <- assertLeft $ decodeLineCommands "{\"type\":\"assistant\",\"message\":{\"content\":[\"a\"]}}"
            _ <- assertLeft $ decodeLineCommands (assistantWith "{\"name\":\"Bash\",\"input\":{\"command\":\"a\"}}")
            _ <- assertLeft $ decodeLineCommands $ bashWith "{\"command\":3}"
            _ <- assertLeft $ decodeLineCommands $ bashWith "{}"
            _ <- assertLeft $ decodeLineCommands (assistantWith "{\"type\":\"tool_use\",\"name\":\"Bash\"}")
            assertContains "type" =<< assertLeft (decodeLineCommands "{\"a\":1}")
            _ <- assertLeft $ decodeLineCommands "not json"
            pure ()
    ]
  where
    assistantWith blocks = "{\"type\":\"assistant\",\"message\":{\"content\":[" <> blocks <> "]}}"
    bashWith input = assistantWith $ "{\"type\":\"tool_use\",\"name\":\"Bash\",\"input\":" <> input <> "}"
    censusSubagent = "transcript/census-session/subagents/agent-0123456789abcdef2.jsonl"


-- | 'decodeSubagentMeta'.
metaTests :: [TestTree]
metaTests =
    [ testCase "the fixture meta's description; a meta without one, one not JSON and a non-string one are none" $ do
        meta <- LBS.toStrict <$> fixtureFile "transcript/example-session/subagents/agent-0123456789abcdef0.meta.json"
        decodeSubagentMeta meta @?= Just "example lane"
        decodeSubagentMeta "{\"agentType\":\"x\"}" @?= Nothing
        decodeSubagentMeta "nope" @?= Nothing
        decodeSubagentMeta "{\"description\":3}" @?= Nothing
    ]


-- | The fixture session's records.
sessionRecords :: IO [Record]
sessionRecords = fixtureRecords "transcript/example-session.jsonl"


-- | A fixture subagent file's records.
subagentRecords :: FilePath -> IO [Record]
subagentRecords name = fixtureRecords $ "transcript/example-session/subagents/" <> name


-- | A fixture file's records, whole.
fixtureRecords :: FilePath -> IO [Record]
fixtureRecords name = assertRight . decodeTranscript . LBS.toStrict =<< fixtureFile name


-- | The assistant records.
assistants :: [Record] -> [AssistantData]
assistants = mapMaybe $ \case
    AssistantRecord assistant -> Just assistant
    _ -> Nothing


-- | The user records.
users :: [Record] -> [UserData]
users = mapMaybe $ \case
    UserRecord user -> Just user
    _ -> Nothing


-- | The attachment records.
attachments :: [Record] -> [AttachmentData]
attachments = mapMaybe $ \case
    AttachmentRecord attachment -> Just attachment
    _ -> Nothing


-- | The queue-operation records.
operations :: [Record] -> [QueueOperationData]
operations = mapMaybe $ \case
    QueueOperationRecord operation -> Just operation
    _ -> Nothing


-- | The line decoded as an assistant record, or a failure naming the
-- line, so a refused line is told from a field decoded as none.
assistantOf :: Text -> IO AssistantData
assistantOf line =
    assertRight (decodeRecord line) >>= \case
        AssistantRecord assistant -> pure assistant
        other -> assertFailure $ "expected an assistant record, got " <> show other


-- | The line decoded as a user record, or a failure naming the line.
userOf :: Text -> IO UserData
userOf line =
    assertRight (decodeRecord line) >>= \case
        UserRecord user -> pure user
        other -> assertFailure $ "expected a user record, got " <> show other


-- | The problem of a line at the number that does not decode, with the
-- decoder's message quoting the text.
undecodableAt :: Int -> Text -> TranscriptProblem
undecodableAt line text =
    LineUndecodable LineUndecodableData {line, why = "Unexpected \"" <> text <> "\", expecting JSON value"}


-- | aeson's message for an empty line.
endOfInput :: Text
endOfInput = "Unexpected end-of-input, expecting JSON value"


-- | The line a problem names, when it names one.
lineOf :: TranscriptProblem -> Maybe Int
lineOf = \case
    LineNotUtf8 notUtf8 -> Just notUtf8.line
    LineUndecodable undecodable -> Just undecodable.line
    FileUnreadable _ -> Nothing
    NoRecord -> Nothing


-- | The caveat record's text, as the fixture spells it.
caveatText :: Maybe Text
caveatText = Just "<local-command-caveat>Caveat: example caveat</local-command-caveat>"


-- | Whether an assistant record is of the message id.
messageIs :: Text -> AssistantData -> Bool
messageIs messageId assistant = assistant.messageId == Just (MessageId messageId)


-- | Whether an assistant record is of the model.
modelIs :: Text -> AssistantData -> Bool
modelIs model assistant = assistant.model == Just (modelName model)


-- | Whether an assistant record is at the time.
atTime :: UTCTime -> AssistantData -> Bool
atTime time assistant = assistant.at == Just time


-- | The one record the predicate picks; when none or several match,
-- the failure names the label and shows the matches.
one :: (Show a) => String -> (a -> Bool) -> [a] -> IO a
one label picks records = case filter picks records of
    [found] -> pure found
    matches -> assertFailure $ label <> ": expected one record, got " <> show matches
