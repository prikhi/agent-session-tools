{- | The @transcript@ types: how the command line names a session
('SessionRef', through 'parseSessionRef'; 'SessionId'); the usage report
('UsageReport': the session's tokens and cost per model over its jsonl
and its subagent files, each subagent's beneath, with 'ModelUsage',
'Tokens', 'Cost', 'AgentUsage' and 'AgentName') and the turns report
('TurnsReport': the owner's turns from the three channels, with 'Turn'
and 'Channel', whose harness word the text form prints through
'channelWord'), each with its exit function beside it; and the option
records the command line builds ('UsageOptions', 'TurnsOptions'). Why a
transcript command stops is "AgentSessionTools.Transcript.Failure".
-}
module AgentSessionTools.Transcript.Types
    ( -- * Naming a session
      SessionRef (..)
    , SessionId (..)
    , parseSessionRef

      -- * The usage report
    , UsageReport (..)
    , ModelUsage (..)
    , Tokens (..)
    , Cost (..)
    , AgentUsage (..)
    , AgentName (..)
    , usageExit

      -- * The turns report
    , TurnsReport (..)
    , Turn (..)
    , Channel (..)
    , channelWord
    , turnsExit

      -- * Options
    , UsageOptions (..)
    , TurnsOptions (..)
    ) where

import Data.Aeson (ToJSON)
import Data.Fixed (Micro)
import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)
import Data.Time (UTCTime)
import GHC.Generics (Generic)

import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Profile.Types (ModelName)


-- | How the command line names a session.
data SessionRef
    = -- | A session id, found as @\<id\>.jsonl@ under any project dir of
      -- the profile's projects dir.
      ById SessionId
    | -- | A jsonl's path; its subagents dir is
      -- @\<dir\>/\<base name\>/subagents/@.
      ByPath FilePath
    deriving stock (Eq, Show)


-- | A session's id, the jsonl's base name.
newtype SessionId = SessionId {unSessionId :: Text}
    deriving stock (Eq, Show)
    deriving newtype (ToJSON)


-- | A session reference from the command line, the first clause that
-- fits winning: an empty text is refused, naming @SESSION@; a text
-- holding a @/@ or ending in @.jsonl@ is a path; else it is a session
-- id, whose form is not checked. From @example-session@ it is
-- @ById "example-session"@; from @a/b.jsonl@ and from @b.jsonl@,
-- @ByPath@ of the text.
parseSessionRef :: Text -> Either Text SessionRef
parseSessionRef raw
    | T.null raw = Left "SESSION is a session id or a jsonl's path, not an empty one"
    | "/" `T.isInfixOf` raw || ".jsonl" `T.isSuffixOf` raw = Right $ ByPath $ T.unpack raw
    | otherwise = Right $ ById $ SessionId raw


-- | A session's spend: its tokens and cost per model over its jsonl and
-- every file under its subagents dir, with each subagent's beneath;
-- read by the agent reporting a run's cost.
data UsageReport = UsageReport
    { session :: SessionId
    -- ^ The session's id.
    , file :: FilePath
    -- ^ The session's jsonl as resolved, so the next read names the
    -- path.
    , byModel :: [ModelUsage]
    -- ^ One entry per model seen in the jsonl and its subagent files
    -- together, sorted by model name.
    , agents :: [AgentUsage]
    -- ^ One entry per subagent file, sorted by name; none when the
    -- session has no subagents dir.
    , withoutUsage :: Int
    -- ^ The assistant records with a null or missing message id, model
    -- or usage, over every file: the records the sums leave out.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON UsageReport


-- | One model's tokens and cost.
data ModelUsage = ModelUsage
    { model :: ModelName
    -- ^ The model as the transcript spells it.
    , tokens :: Tokens
    -- ^ Its tokens, summed over its messages.
    , cost :: Maybe Cost
    -- ^ Its cost at the profile's prices; 'Nothing' when the profile has
    -- no price row for it, which the text form prints as WARN.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ModelUsage


-- | Token counts by kind, as the harness's usage object names them.
data Tokens = Tokens
    { input :: Int
    -- ^ @input_tokens@.
    , cacheWrite :: Int
    -- ^ @cache_creation_input_tokens@, both cache tiers together.
    , cacheRead :: Int
    -- ^ @cache_read_input_tokens@.
    , output :: Int
    -- ^ @output_tokens@.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Tokens


-- | A cost in US dollars to the microdollar: computed exactly and
-- rounded half-even once; the JSON form is a number.
newtype Cost = Cost {unCostUsd :: Micro}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | One subagent's spend.
data AgentUsage = AgentUsage
    { agent :: AgentName
    -- ^ The subagent.
    , description :: Maybe Text
    -- ^ The @description@ of its @.meta.json@, when the file is there
    -- and holds one.
    , byModel :: [ModelUsage]
    -- ^ One entry per model seen in its file, sorted by model name.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON AgentUsage


-- | A subagent's file name without the extension.
newtype AgentName = AgentName {unAgentName :: Text}
    deriving stock (Eq, Show)
    deriving newtype (ToJSON)


-- | A usage report is done, whatever it holds.
usageExit :: UsageReport -> Exit
usageExit _ = Done


-- | The owner's turns from the three channels, in time order, each once
-- with the channels it was seen in; read on resume.
data TurnsReport = TurnsReport
    { session :: SessionId
    -- ^ The session's id.
    , file :: FilePath
    -- ^ The session's jsonl as resolved.
    , turns :: [Turn]
    -- ^ The turns kept, oldest first.
    , found :: Int
    -- ^ How many turns the session holds before @--since@ and @--last@
    -- cut, so the verdict says how many were left out.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON TurnsReport


-- | A turn of the owner's, verbatim.
data Turn = Turn
    { at :: UTCTime
    -- ^ When it was written: the earliest of its channels' timestamps.
    , channels :: NonEmpty Channel
    -- ^ Every channel it was seen in, in time order: an enqueue and its
    -- delivery within two seconds are one turn.
    , text :: Text
    -- ^ The text as the harness holds it; the text form folds it, the
    -- JSON form keeps it exact.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Turn


-- | Where an owner's turn can sit in the transcript.
data Channel
    = -- | A user record whose content is the typed text: one of human
      -- origin, or a slash command the owner typed.
      Typed
    | -- | An attachment record of the queued-command kind, of human
      -- origin: a message typed while the agent worked, as delivered.
      QueuedCommand
    | -- | A record of type queue-operation with an enqueue operation that
      -- is not one of the harness's notifications: the message as it
      -- entered the queue.
      QueueOperation
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON Channel


-- | A channel as the harness's own word for its record: @user@,
-- @queued_command@, @enqueue@.
channelWord :: Channel -> Text
channelWord = \case
    Typed -> "user"
    QueuedCommand -> "queued_command"
    QueueOperation -> "enqueue"


-- | A turns report is done, whatever it holds.
turnsExit :: TurnsReport -> Exit
turnsExit _ = Done


-- | What @transcript usage@ takes: @SESSION@.
newtype UsageOptions = UsageOptions {session :: SessionRef}
    deriving stock (Eq, Show)


-- | What @transcript turns@ takes.
data TurnsOptions = TurnsOptions
    { session :: SessionRef
    -- ^ @SESSION@.
    , since :: Maybe UTCTime
    -- ^ @--since TIME@: keep the turns at or after it.
    , last :: Maybe Int
    -- ^ @--last N@: keep the newest N.
    }
    deriving stock (Eq, Show)
