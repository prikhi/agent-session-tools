{- | Decoders for the transcript's record shapes: one line of the
harness's jsonl into a 'Record' (an assistant record with its usage; the
three kinds an owner's turn can sit in; any other kind kept as 'Other'
with its type string, an open set the harness grows freely), a whole
file into its records with the first line that does not decode named,
and a subagent's meta file into its description. aeson owns the JSON
('eitherDecodeStrict'' to a value, then 'withObject' and the key
readers), the timestamp decodes through aeson's @FromJSON UTCTime@ and
bytestring's "Data.ByteString.Char8" splits the lines. The harness's
format has no documentation page: the shapes are the census of real
transcripts the suite's fixtures were written from (the derivation in
"AgentSessionTools.TranscriptTest").
-}
module AgentSessionTools.Transcript.Internal.Wire
    ( Record (..)
    , AssistantData (..)
    , UserData (..)
    , AttachmentData (..)
    , QueueOperationData (..)
    , decodeRecord
    , decodeTranscript
    , decodeAgentMeta
    ) where

import Data.Aeson (Object, Value (..), eitherDecodeStrict', withObject, (.!=), (.:), (.:?))
import Data.Aeson.Types (Parser, parseEither)
import Data.Bifunctor (first)
import Data.ByteString (ByteString)
import Data.Either (fromRight)
import Data.Foldable (toList)
import Data.Text (Text)
import Data.Time (UTCTime)

import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString.Char8 qualified as C8
import Data.Text qualified as T

import AgentSessionTools.Profile.Types (ModelName (..))
import AgentSessionTools.Transcript.Failure (LineUndecodableData (..))
import AgentSessionTools.Transcript.Types (Tokens (..))


-- | One record of a transcript, by its @type@: the kinds the commands
-- read, each with the fields they read, and every other kind by name.
data Record
    = -- | @assistant@: one content block of a model's message.
      AssistantRecord AssistantData
    | -- | @user@: a typed turn, a tool result, or a line the harness
      -- wrote in the user's role.
      UserRecord UserData
    | -- | @attachment@: what the harness attached to a turn.
      AttachmentRecord AttachmentData
    | -- | @queue-operation@: a message queue's enqueue, dequeue or
      -- removal.
      QueueOperationRecord QueueOperationData
    | -- | Any other kind: its @type@ string.
      Other Text
    deriving stock (Eq, Show)


-- | An assistant record's fields.
data AssistantData = AssistantData
    { at :: Maybe UTCTime
    -- ^ @timestamp@, when the record has one.
    , messageId :: Maybe Text
    -- ^ @message.id@, shared by every record of one message; 'Nothing'
    -- when null or missing.
    , model :: Maybe ModelName
    -- ^ @message.model@; 'Nothing' when null or missing.
    , usage :: Maybe Tokens
    -- ^ @message.usage@'s four counts; 'Nothing' when null, missing, or
    -- missing any of the four.
    }
    deriving stock (Eq, Show)


-- | A user record's fields.
data UserData = UserData
    { at :: Maybe UTCTime
    -- ^ @timestamp@, when the record has one.
    , isMeta :: Bool
    -- ^ @isMeta@: a line the harness wrote in the user's role (a caveat,
    -- a reminder, a peer's message); false when missing.
    , isCompactSummary :: Bool
    -- ^ @isCompactSummary@: the summary a compaction wrote; false when
    -- missing.
    , isToolResult :: Bool
    -- ^ Whether @toolUseResult@ is present: a tool's result.
    , origin :: Maybe Text
    -- ^ @origin.kind@: @human@, @peer@, @task-notification@; 'Nothing'
    -- when missing.
    , text :: Maybe Text
    -- ^ @message.content@ as text: the string as is, or the @text@
    -- blocks of an array joined by one blank line with a block of
    -- another type as @[\<its type\>]@; 'Nothing' when missing.
    }
    deriving stock (Eq, Show)


-- | An attachment record's fields.
data AttachmentData = AttachmentData
    { at :: Maybe UTCTime
    -- ^ @timestamp@, when the record has one.
    , kind :: Text
    -- ^ @attachment.type@: @queued_command@, @total_tokens_reminder@ and
    -- the harness's other kinds.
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
    -- ^ @operation@: @enqueue@, @dequeue@, @remove@, @popAll@.
    , content :: Maybe Text
    -- ^ @content@, the message's text; 'Nothing' when missing.
    }
    deriving stock (Eq, Show)


-- | One line as a record: JSON with a @type@ string, else the decoder's
-- message. From
-- @{"type":"queue-operation","operation":"enqueue","content":"x"}@
-- (no timestamp) it is @QueueOperationRecord@ with 'Nothing' for the
-- time, @enqueue@ and @x@; from @{"type":"mode"}@, @Other "mode"@;
-- @{"a":1}@ and @not json@ are refused.
decodeRecord :: ByteString -> Either Text Record
decodeRecord raw = first T.pack $ eitherDecodeStrict' raw >>= parseEither record
  where
    record = withObject "record" $ \object -> do
        kind <- object .: "type"
        case kind :: Text of
            "assistant" -> AssistantRecord <$> assistant object
            "user" -> UserRecord <$> user object
            "attachment" -> AttachmentRecord <$> attachment object
            "queue-operation" -> QueueOperationRecord <$> queueOperation object
            _ -> pure $ Other kind


-- | An assistant record's fields: each of @message.id@, @message.model@
-- and @message.usage@ 'Nothing' when null or missing, and the usage
-- 'Nothing' too when any of its four counts is.
assistant :: Object -> Parser AssistantData
assistant object = do
    at <- object .:? "timestamp"
    message <- object .:? "message"
    messageId <- maybe (pure Nothing) (.:? "id") message
    model <- maybe (pure Nothing) (fmap (fmap ModelName) . (.:? "model")) message
    usage <- maybe (pure Nothing) (\held -> held .:? "usage" >>= maybe (pure Nothing) tokens) message
    pure AssistantData {at, messageId, model, usage}
  where
    tokens held = do
        input <- held .:? "input_tokens"
        cacheWrite <- held .:? "cache_creation_input_tokens"
        cacheRead <- held .:? "cache_read_input_tokens"
        output <- held .:? "output_tokens"
        pure $ Tokens <$> input <*> cacheWrite <*> cacheRead <*> output


-- | A user record's fields: the flags false when missing, the content
-- as text when it is a string or an array of blocks.
user :: Object -> Parser UserData
user object = do
    at <- object .:? "timestamp"
    isMeta <- object .:? "isMeta" .!= False
    isCompactSummary <- object .:? "isCompactSummary" .!= False
    origin <- originKind object
    message <- object .:? "message"
    text <- maybe (pure Nothing) (\held -> held .:? "content" >>= traverse contentText) message
    pure UserData {at, isMeta, isCompactSummary, isToolResult = KeyMap.member "toolUseResult" object, origin, text}


-- | A content value as text: a string as is; an array's @text@ blocks
-- joined by one blank line, a block of another type as @[\<its type\>]@.
-- From @[{"type":"text","text":"a"},{"type":"image"},{"type":"text","text":"b"}]@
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


-- | An attachment record's fields: the attachment's type, origin and
-- prompt.
attachment :: Object -> Parser AttachmentData
attachment object = do
    at <- object .:? "timestamp"
    held <- object .: "attachment"
    kind <- held .: "type"
    origin <- originKind held
    prompt <- held .:? "prompt"
    pure AttachmentData {at, kind, origin, prompt}


-- | A queue-operation record's fields.
queueOperation :: Object -> Parser QueueOperationData
queueOperation object = do
    at <- object .:? "timestamp"
    operation <- object .: "operation"
    content <- object .:? "content"
    pure QueueOperationData {at, operation, content}


-- | An object's @origin.kind@, 'Nothing' when the object has no
-- @origin@ or the origin no @kind@.
originKind :: Object -> Parser (Maybe Text)
originKind object = object .:? "origin" >>= maybe (pure Nothing) (.:? "kind")


-- | A whole file as its records, line by line through 'decodeRecord';
-- the first line that does not decode names its number, from 1, with
-- the decoder's message, a partial last line (a file still being
-- written) as any other. From two records and a third line @{"type"@
-- the result names line 3.
decodeTranscript :: ByteString -> Either LineUndecodableData [Record]
decodeTranscript bytes = traverse numbered $ zip [1 ..] $ C8.lines bytes
  where
    numbered (line, raw) = first (\why -> LineUndecodableData {line, why}) $ decodeRecord raw


-- | A subagent's meta file's @description@, when the file decodes and
-- holds a string one; a meta that does not decode is no description,
-- since the meta is optional and a subagent file may have none. From
-- @{"agentType":"general-purpose","description":"an example lane"}@ it
-- is @Just "an example lane"@; from @{"agentType":"x"}@ and from
-- @not json@, 'Nothing'.
decodeAgentMeta :: ByteString -> Maybe Text
decodeAgentMeta bytes = fromRight Nothing $ eitherDecodeStrict' bytes >>= parseEither description
  where
    description = withObject "meta" (.:? "description")
