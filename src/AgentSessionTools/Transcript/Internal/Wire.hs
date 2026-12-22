{- | Decoders for the transcript's record shapes: one line of the
harness's jsonl into a 'Record' (an assistant record with its usage; the
three kinds a user's turn can sit in, @user@, @attachment@ and
@queue-operation@; any other kind kept as 'Other'
with its type string, an open set the harness grows freely), a whole
file into its records, or the first line that does not decode, by its
number; and a subagent's meta file into its description. A second
decoder reads the same lines for the Bash commands of an assistant
record's tool-use blocks: one line ('decodeLineCommands') or a whole
file ('decodeCommands'), under the same line rules. Each line is checked
as UTF-8 first (text's 'TE.decodeUtf8''), then aeson owns the JSON
('eitherDecodeStrictText' to a value, then 'withObject' and the key
readers), the timestamp decodes through aeson's @FromJSON UTCTime@ and
bytestring's "Data.ByteString.Char8" splits the lines. The harness's
format has no documentation page for its record shapes: they were read
from real transcripts, which the suite's fixtures were written from (the
derivation in "AgentSessionTools.TranscriptTest"); the usage object's
counts are the vendor's (the prompt-caching page, Tracking cache
performance:
<https://platform.claude.com/docs/en/build-with-claude/prompt-caching>).
-}
module AgentSessionTools.Transcript.Internal.Wire
    ( Record (..)
    , AssistantData (..)
    , MessageId (..)
    , UserData (..)
    , AttachmentData (..)
    , QueueOperationData (..)
    , decodeTranscript
    , decodeRecord
    , decodeCommands
    , decodeLineCommands
    , decodeSubagentMeta
    ) where

import Data.Aeson (Object, Value (..), eitherDecodeStrict', eitherDecodeStrictText, withObject, (.!=), (.:), (.:?))
import Data.Aeson.Types (Parser, parseEither)
import Data.Bifunctor (first)
import Data.ByteString (ByteString)
import Data.Either (fromRight)
import Data.Foldable (toList)
import Data.Text (Text)
import Data.Time (UTCTime)

import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString.Char8 qualified as BC
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Profile.Types (ModelName (..))
import AgentSessionTools.Transcript.Failure (LineNotUtf8Data (..), LineUndecodableData (..), TranscriptProblem (..))
import AgentSessionTools.Transcript.Types (Tokens (..))


-- | One record of a transcript, by its @type@: the kinds the commands
-- read, each with the fields they read, and every other kind by name.
data Record
    = -- | @assistant@: one content block of a model's message.
      AssistantRecord AssistantData
    | -- | @user@: a turn the user typed, a tool result, or a line the
      -- harness wrote in the user's role.
      UserRecord UserData
    | -- | @attachment@: what the harness attached to a turn.
      AttachmentRecord AttachmentData
    | -- | @queue-operation@: a message queue's operation.
      QueueOperationRecord QueueOperationData
    | -- | Any other kind: its @type@ string.
      Other Text
    deriving stock (Eq, Show)


-- | An assistant record's fields.
data AssistantData = AssistantData
    { at :: Maybe UTCTime
    -- ^ @timestamp@, when the record has one.
    , messageId :: Maybe MessageId
    -- ^ @message.id@; 'Nothing' when null or missing.
    , model :: Maybe ModelName
    -- ^ @message.model@; 'Nothing' when null or missing.
    , usage :: Maybe Tokens
    -- ^ @message.usage@'s four counts; 'Nothing' when null, missing, or
    -- missing any of the four.
    , cacheWriteOneHour :: Int
    -- ^ @message.usage.cache_creation.ephemeral_1h_input_tokens@: the
    -- part of the usage's @cache_creation_input_tokens@ written at the
    -- one-hour tier, read apart so the usage report can warn when it is
    -- not 0; 0 when the usage, the @cache_creation@ object or the count
    -- is null or missing (older files carry no @cache_creation@).
    }
    deriving stock (Eq, Show)


-- | A message's id as the transcript spells it, shared by every record
-- of one message (one record per content block).
newtype MessageId = MessageId {unMessageId :: Text}
    deriving stock (Eq, Ord, Show)


-- | A user record's fields.
data UserData = UserData
    { at :: Maybe UTCTime
    -- ^ @timestamp@, when the record has one.
    , isMeta :: Bool
    -- ^ @isMeta@: a line the harness wrote in the user's role (a caveat,
    -- a reminder, a subagent's report as an @\<agent-message\>@); false
    -- when missing.
    , isCompactSummary :: Bool
    -- ^ @isCompactSummary@: the summary a compaction wrote; false when
    -- missing.
    , isToolResult :: Bool
    -- ^ Whether @toolUseResult@ is present: a tool's result.
    , origin :: Maybe Text
    -- ^ @origin.kind@: @human@, @peer@, @task-notification@ and the
    -- harness's other kinds; 'Nothing' when missing.
    , promptSource :: Maybe Text
    -- ^ @promptSource@: @typed@, @queued@ (a message typed while the
    -- agent worked, delivered as this turn), @system@ and the harness's
    -- other words; 'Nothing' when missing.
    , text :: Maybe Text
    -- ^ @message.content@ as text: the string as is, or the @text@
    -- blocks of an array joined by one blank line, a block of another
    -- type as @[\<its type\>]@; 'Nothing' when missing.
    }
    deriving stock (Eq, Show)


-- | An attachment record's fields.
data AttachmentData = AttachmentData
    { at :: Maybe UTCTime
    -- ^ @timestamp@, when the record has one.
    , kind :: Text
    -- ^ @attachment.type@: @queued_command@, @total_tokens_reminder@ and
    -- the harness's other kinds; a record lacking it fails its line.
    , origin :: Maybe Text
    -- ^ @attachment.origin.kind@; 'Nothing' when missing.
    , prompt :: Maybe Text
    -- ^ @attachment.prompt@, a queued command's text; 'Nothing' when
    -- missing.
    }
    deriving stock (Eq, Show)


-- | A queue-operation record's fields.
data QueueOperationData = QueueOperationData
    { at :: Maybe UTCTime
    -- ^ @timestamp@, when the record has one.
    , operation :: Text
    -- ^ @operation@: @enqueue@, @dequeue@, @remove@, @popAll@; a record
    -- lacking it fails its line.
    , content :: Maybe Text
    -- ^ @content@, the message's text; 'Nothing' when missing.
    }
    deriving stock (Eq, Show)


-- | A whole file as its records, line by line: an empty file (no
-- bytes) is 'NoRecord'; the first line that is not UTF-8 names its
-- number, from 1, and the length of its longest valid UTF-8 prefix, a
-- byte offset from 0 (text's 'TE.validateUtf8Chunk'); the first line
-- that does not decode ('decodeRecord') names its number with the
-- decoder's message, a partial last line (a file still being written)
-- refused like any other. From two records and a third line @{"type"@
-- the result names line 3; from a second line holding the byte 0xFF
-- after the six bytes @{"a":"@, line 2 at offset 6.
decodeTranscript :: ByteString -> Either TranscriptProblem [Record]
decodeTranscript = decodeLines decodeRecord


-- | A whole file as the Bash commands of its assistant records, in
-- file order, with the line rules of 'decodeTranscript' (an empty file,
-- no bytes, is 'NoRecord'; the first line not UTF-8, or not decoding,
-- names its number): each line's commands ('decodeLineCommands') joined. From an
-- assistant record whose content holds one @Bash@ tool-use block with
-- the command @true@, then a user record, the result is @["true"]@.
decodeCommands :: ByteString -> Either TranscriptProblem [Text]
decodeCommands = fmap concat . decodeLines decodeLineCommands


-- | A whole file line by line through a line decoder: an empty file (no
-- bytes) is 'NoRecord'; the first line that is not UTF-8 names its
-- number, from 1, and the length of its longest valid UTF-8 prefix, a
-- byte offset from 0 (text's 'TE.validateUtf8Chunk'); the first line
-- the decoder refuses names its number with the decoder's message.
-- From 'decodeRecord' over two lines, the second not JSON, the result
-- is 'LineUndecodable' at line 2; over no bytes, 'NoRecord'.
decodeLines :: (Text -> Either Text a) -> ByteString -> Either TranscriptProblem [a]
decodeLines decodeLine bytes = case BC.lines bytes of
    [] -> Left NoRecord
    raws -> traverse numbered $ zip [1 ..] raws
  where
    numbered (line, raw) = do
        text <- first (const $ notUtf8 line raw) $ TE.decodeUtf8' raw
        first (\why -> LineUndecodable LineUndecodableData {line, why}) $ decodeLine text
    notUtf8 line raw = LineNotUtf8 LineNotUtf8Data {line, offset = fst $ TE.validateUtf8Chunk raw}


-- | One line, already UTF-8, as a record: JSON with a @type@ string,
-- else the decoder's message. From
-- @{"type":"queue-operation","operation":"enqueue","content":"x"}@
-- (no timestamp) it is @QueueOperationRecord@ with 'Nothing' for the
-- time, @enqueue@ and @x@; from @{"type":"mode"}@, @Other "mode"@;
-- @{"a":1}@ and @not json@ are refused, as are an attachment record
-- without its @attachment@ object or its @type@ and a queue-operation
-- record without its @operation@.
decodeRecord :: Text -> Either Text Record
decodeRecord text = first T.pack $ eitherDecodeStrictText text >>= parseEither record
  where
    record = withObject "record" $ \object -> do
        kind <- object .: "type"
        case kind :: Text of
            "assistant" -> AssistantRecord <$> assistant object
            "user" -> UserRecord <$> user object
            "attachment" -> AttachmentRecord <$> attachment object
            "queue-operation" -> QueueOperationRecord <$> queueOperation object
            _ -> pure $ Other kind


-- | One line, already UTF-8, as the Bash commands it holds: a record of
-- type @assistant@ whose @message.content@ is an array yields the
-- @input.command@ of each block of type @tool_use@ whose @name@ is
-- @Bash@; a record of another type (the record kinds are open), an
-- assistant record whose content is absent or a string, and a block of
-- another type or another name (the block types are open) yield none.
-- Refused (as 'decodeRecord' refuses a known type in a shape no real
-- file showed): a line that is not a JSON object with a @type@ string,
-- an assistant content that is neither absent, a string nor an array,
-- a content-array block that is not an object or has no @type@, and a
-- @Bash@ block whose @input.command@ is absent or not a string. From
-- @{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash","input":{"command":"true"}}]}}@
-- it is @["true"]@; from @{"type":"user"}@, @[]@.
decodeLineCommands :: Text -> Either Text [Text]
decodeLineCommands text = first T.pack $ eitherDecodeStrictText text >>= parseEither record
  where
    record = withObject "record" $ \object -> do
        kind <- object .: "type"
        case kind :: Text of
            "assistant" -> do
                message <- object .:? "message" .!= KeyMap.empty
                content <- message .:? "content"
                case content of
                    Nothing -> pure []
                    Just (String _) -> pure []
                    Just (Array blocks) -> concat <$> traverse blockCommands (toList blocks)
                    Just _ -> fail "content: expected a string or an array of blocks"
            _ -> pure []
    blockCommands = withObject "block" $ \block -> do
        kind <- block .: "type"
        name <- block .:? "name"
        case (kind :: Text, name :: Maybe Text) of
            ("tool_use", Just "Bash") -> do
                input <- block .:? "input" .!= KeyMap.empty
                command <- input .: "command"
                pure [command]
            _ -> pure []


-- | A subagent's meta file's @description@, when the file decodes and
-- holds a string one; a meta that does not decode is no description,
-- since the meta is optional and a subagent file may have none. From
-- @{"agentType":"general-purpose","description":"an example lane"}@ it
-- is @Just "an example lane"@; from @{"agentType":"x"}@ and from
-- @not json@, 'Nothing'.
decodeSubagentMeta :: ByteString -> Maybe Text
decodeSubagentMeta bytes = fromRight Nothing $ eitherDecodeStrict' bytes >>= parseEither description
  where
    description = withObject "meta" (.:? "description")


-- | An assistant record's fields: each of @message.id@, @message.model@
-- and @message.usage@ 'Nothing' when null or missing, the usage
-- 'Nothing' too when any of its four counts is, and the one-hour tier 0
-- when missing. From
-- @{"type":"assistant","message":{"id":"m","model":"x","usage":{"input_tokens":1,@
-- @"cache_creation_input_tokens":2,"cache_read_input_tokens":3,"output_tokens":4}}}@
-- (no timestamp) it is 'Nothing' for the time, @m@, @x@, the four
-- counts 1, 2, 3 and 4, and 0 for the one-hour tier.
assistant :: Object -> Parser AssistantData
assistant object = do
    at <- object .:? "timestamp"
    message <- object .:? "message" .!= KeyMap.empty
    messageId <- fmap MessageId <$> message .:? "id"
    model <- fmap ModelName <$> message .:? "model"
    (usage, cacheWriteOneHour) <- usageCounts =<< message .:? "usage" .!= KeyMap.empty
    pure AssistantData {at, messageId, model, usage, cacheWriteOneHour}
  where
    -- The usage object's four counts, when all four are there, and its
    -- one-hour tier's count, 0 when absent.
    usageCounts usage = do
        inputCount <- usage .:? "input_tokens"
        cacheWriteCount <- usage .:? "cache_creation_input_tokens"
        cacheReadCount <- usage .:? "cache_read_input_tokens"
        outputCount <- usage .:? "output_tokens"
        cacheCreation <- usage .:? "cache_creation" .!= KeyMap.empty
        cacheWriteOneHour <- cacheCreation .:? "ephemeral_1h_input_tokens" .!= 0
        let tokens = do
                input <- inputCount
                cacheWrite <- cacheWriteCount
                cacheRead <- cacheReadCount
                output <- outputCount
                pure Tokens {input, cacheWrite, cacheRead, output}
        pure (tokens, cacheWriteOneHour)


-- | A user record's fields: the flags false when missing, the content
-- as text when it is a string or an array of blocks. From
-- @{"type":"user","message":{"content":"x"},"origin":{"kind":"human"},"promptSource":"typed"}@
-- (no timestamp) it is 'Nothing' for the time, no flag set, @human@,
-- @typed@ and @x@.
user :: Object -> Parser UserData
user object = do
    at <- object .:? "timestamp"
    isMeta <- object .:? "isMeta" .!= False
    isCompactSummary <- object .:? "isCompactSummary" .!= False
    let isToolResult = KeyMap.member "toolUseResult" object
    origin <- originKind object
    promptSource <- object .:? "promptSource"
    message <- object .:? "message" .!= KeyMap.empty
    text <- message .:? "content" >>= traverse contentText
    pure UserData {at, isMeta, isCompactSummary, isToolResult, origin, promptSource, text}


-- | A content value as text: a string as is; an array's @text@ blocks
-- joined by one blank line, a block of another type as @[\<its type\>]@;
-- a value of another type, a block that is not an object, and a text
-- block without its @text@ are refused (the line fails). From
-- @[{"type":"text","text":"a"},{"type":"image"},{"type":"text","text":"b"}]@
-- it is @"a\\n\\n[image]\\n\\nb"@.
contentText :: Value -> Parser Text
contentText = \case
    String text -> pure text
    Array blocks -> T.intercalate "\n\n" <$> traverse blockText (toList blocks)
    _ -> fail "content: expected a string or an array of blocks"
  where
    blockText = withObject "block" $ \block -> do
        kind <- block .: "type"
        case kind :: Text of
            "text" -> block .: "text"
            _ -> pure $ "[" <> kind <> "]"


-- | An attachment record's fields: refused without an @attachment@
-- object with a @type@. From
-- @{"type":"attachment","attachment":{"type":"queued_command","origin":{"kind":"human"},"prompt":"x"}}@
-- (no timestamp) it is 'Nothing' for the time, @queued_command@, @human@
-- and @x@.
attachment :: Object -> Parser AttachmentData
attachment object = do
    at <- object .:? "timestamp"
    held <- object .: "attachment"
    kind <- held .: "type"
    origin <- originKind held
    prompt <- held .:? "prompt"
    pure AttachmentData {at, kind, origin, prompt}


-- | A queue-operation record's fields: refused without @operation@. From
-- @{"type":"queue-operation","operation":"enqueue","content":"x"}@ (no
-- timestamp) it is 'Nothing' for the time, @enqueue@ and @x@.
queueOperation :: Object -> Parser QueueOperationData
queueOperation object = do
    at <- object .:? "timestamp"
    operation <- object .: "operation"
    content <- object .:? "content"
    pure QueueOperationData {at, operation, content}


-- | An object's @origin.kind@, 'Nothing' when the object has no
-- @origin@ or the origin no @kind@. From @{"origin":{"kind":"human"}}@
-- it is @Just "human"@; from @{}@, 'Nothing'.
originKind :: Object -> Parser (Maybe Text)
originKind object = do
    origin <- object .:? "origin" .!= KeyMap.empty
    origin .:? "kind"
