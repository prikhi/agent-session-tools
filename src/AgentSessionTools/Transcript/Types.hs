{- | The @transcript@ types: how the command line names a session
('SessionRef', through 'parseSessionRef'; 'SessionId') and where a
session's files sit ('sessionFileName', 'subagentsDirOf', 'metaFileOf',
'sessionIdOf', the extension 'jsonlExtension'); the usage report
('UsageReport': the session's tokens and cost per model over its jsonl
and its subagent files, each subagent's beneath, with 'ModelUsage',
'Tokens', 'Cost', 'SubagentUsage' and 'SubagentName') and the turns
report ('TurnsReport': the user's turns from the three channels, with
'Turn' and 'Channel', which both forms print as the harness's own word
for the record, @user@, @queued_command@ or @enqueue@, through
'channelWord'), each with its exit function beside it; the sessions'
Bash commands as read ('CommandsRead': each session's 'SessionCommands',
each 'BashCommand' with the file it sits in, 'CommandSource', and the
empty session files passed over); and the
option records the command line builds ('UsageOptions', 'TurnsOptions',
with 'TurnCount' through 'parseTurnCount'). Why a transcript command
stops is "AgentSessionTools.Transcript.Failure".
-}
module AgentSessionTools.Transcript.Types
    ( -- * Naming a session
      SessionRef (..)
    , SessionId (..)
    , parseSessionRef
    , jsonlExtension
    , sessionFileName
    , subagentsDirOf
    , metaFileOf
    , sessionIdOf

      -- * The sessions' commands
    , CommandsRead (..)
    , SessionCommands (..)
    , BashCommand (..)
    , CommandSource (..)

      -- * The usage report
    , UsageReport (..)
    , ModelUsage (..)
    , Tokens (..)
    , Cost (..)
    , SubagentUsage (..)
    , SubagentName (..)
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
    , TurnCount (..)
    , parseTurnCount
    ) where

import Data.Aeson (ToJSON (..))
import Data.Char (isDigit)
import Data.Fixed (Micro)
import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)
import Data.Time (UTCTime)
import GHC.Generics (Generic)
import System.FilePath (replaceExtension, takeBaseName, takeDirectory, (</>))

import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Profile.Types (ModelName)
import AgentSessionTools.Text (readDecimal, showText)


-- | How the command line names a session.
data SessionRef
    = -- | A session id, found as @\<id\>.jsonl@ under the first directory
      -- beneath the profile's projects dir, in name order, that holds it.
      ById SessionId
    | -- | A jsonl's path; its subagents dir is
      -- @\<dir\>/\<base name\>/subagents/@.
      ByPath FilePath
    deriving stock (Eq, Show)


-- | A session's id, the jsonl's base name.
newtype SessionId = SessionId {unSessionId :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | A session reference from the command line, the first clause that
-- fits winning: an empty text is refused, naming @SESSION@; a text
-- holding a @/@ or ending in @.jsonl@ is a path; else it is a session
-- id, whose form is not checked. From @example-session@ it is
-- @ById "example-session"@; from @a/b.jsonl@ and from @b.jsonl@,
-- @ByPath@ of the text; from @a.jsonl.bak@, @ById@ of it.
parseSessionRef :: Text -> Either Text SessionRef
parseSessionRef raw
    | T.null raw = Left "SESSION is a session id or a jsonl's path, not an empty one"
    | "/" `T.isInfixOf` raw || T.pack jsonlExtension `T.isSuffixOf` raw = Right $ ByPath $ T.unpack raw
    | otherwise = Right $ ById $ SessionId raw


-- | The extension of a transcript file, with its dot: @.jsonl@.
jsonlExtension :: String
jsonlExtension = ".jsonl"


-- | A session's jsonl's name under its directory: the id with the
-- extension. From the id @s@ it is @s.jsonl@.
sessionFileName :: SessionId -> FilePath
sessionFileName session = T.unpack session.unSessionId <> jsonlExtension


-- | A session's subagents dir: beside its jsonl, under the jsonl's base
-- name. From @/p/d/s.jsonl@ it is @/p/d/s/subagents@.
subagentsDirOf :: FilePath -> FilePath
subagentsDirOf file = takeDirectory file </> takeBaseName file </> "subagents"


-- | A subagent's meta file: beside its jsonl, the extension replaced by
-- @.meta.json@. From @/p/d/s/subagents/agent-1.jsonl@ it is
-- @/p/d/s/subagents/agent-1.meta.json@.
metaFileOf :: FilePath -> FilePath
metaFileOf file = replaceExtension file "meta.json"


-- | The session's id for the report: the id as named, or the path's
-- base name. From @ById "s"@ it is @s@; from @ByPath "/p/d/s.jsonl"@,
-- @s@.
sessionIdOf :: SessionRef -> SessionId
sessionIdOf = \case
    ById session -> session
    ByPath path -> SessionId $ T.pack $ takeBaseName path


-- | What a read of the sessions' commands answers.
data CommandsRead = CommandsRead
    { bySession :: [SessionCommands]
    -- ^ The commands by session: each session read, with its commands,
    -- in the order the sessions were named or listed.
    , emptyFiles :: Int
    -- ^ How many session jsonls were passed over as empty (no bytes):
    -- the harness makes a session's file before it writes its first
    -- record, so a read over every session meets one.
    }
    deriving stock (Eq, Show)


-- | The Bash commands one session's transcript holds: those of its
-- jsonl, then those of every jsonl under its subagents dir, each
-- file's commands in the order the file holds them.
data SessionCommands = SessionCommands
    { session :: SessionId
    -- ^ The top-level session's id; a subagent's commands count under
    -- it.
    , commands :: [BashCommand]
    -- ^ Every @Bash@ tool call's command: the session jsonl's commands
    -- first, then the subagents'.
    }
    deriving stock (Eq, Show)


-- | One @Bash@ tool call, as the assistant wrote it.
data BashCommand = BashCommand
    { text :: Text
    -- ^ The command's text, whole.
    , source :: CommandSource
    -- ^ Which of the session's files holds it.
    }
    deriving stock (Eq, Show)


-- | Which of a session's files a command sits in.
data CommandSource
    = -- | The session's own jsonl.
      FromSessionJsonl
    | -- | A subagent's jsonl under the subagents dir.
      FromSubagentJsonl
    deriving stock (Eq, Show, Bounded, Enum)


-- | A session's spend: its tokens and cost per model over its jsonl and
-- every jsonl under its subagents dir, with each subagent's beneath;
-- read by the agent reporting a run's cost.
data UsageReport = UsageReport
    { session :: SessionId
    -- ^ The session's id.
    , file :: FilePath
    -- ^ The session's jsonl as resolved, so the agent's next read names
    -- the path.
    , byModel :: [ModelUsage]
    -- ^ One entry per model seen in the jsonl and its subagent files
    -- together, sorted by model name.
    , subagents :: [SubagentUsage]
    -- ^ One entry per subagent file, sorted by name; none when the
    -- session has no subagents dir.
    , leftOut :: Int
    -- ^ The assistant records left out of the sums, over every file: no
    -- message id, no model or no usage.
    , cacheWriteOneHour :: Int
    -- ^ The part of the 'cacheWrite' tokens written at the one-hour
    -- tier (@cache_creation.ephemeral_1h_input_tokens@), over every
    -- file, each message counted once as the sums are. The one-hour
    -- tokens are priced at the profile's one @cache-write@ price, the
    -- five-minute tier's, and the vendor prices their tier higher, so a
    -- count above 0 makes the cost a floor; the text form warns when
    -- it is.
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
    -- ^ Its cost at the profile's prices, 0 when it has no tokens at
    -- all; 'Nothing' when it has tokens and the profile has no price
    -- row for it.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ModelUsage


-- | Token counts by kind, as the harness's usage object names them (the
-- vendor's prompt-caching page, Tracking cache performance:
-- <https://platform.claude.com/docs/en/build-with-claude/prompt-caching>).
data Tokens = Tokens
    { input :: Int
    -- ^ @input_tokens@: the input tokens neither read from nor written
    -- to the cache.
    , cacheWrite :: Int
    -- ^ @cache_creation_input_tokens@: the tokens written to the cache,
    -- both tiers together, since the page says it equals the sum of the
    -- @cache_creation@ object's five-minute and one-hour counts.
    , cacheRead :: Int
    -- ^ @cache_read_input_tokens@: the tokens read from the cache.
    , output :: Int
    -- ^ @output_tokens@.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Tokens


-- | A cost in US dollars to the microdollar (six decimals): computed
-- exactly and rounded half-even once. The JSON form is aeson's number,
-- which prints a value under 0.1 with an exponent (@9.525e-3@), the
-- form every JSON reader takes as the same number.
newtype Cost = Cost {unCost :: Micro}
    deriving stock (Eq, Show)
    deriving newtype (ToJSON)


-- | One subagent's spend.
data SubagentUsage = SubagentUsage
    { name :: SubagentName
    -- ^ Its file's name without the extension.
    , description :: Maybe Text
    -- ^ The @description@ of its @.meta.json@ when the file is there,
    -- decodes and holds a string one; 'Nothing' when the file is
    -- absent, does not decode or holds none.
    , byModel :: [ModelUsage]
    -- ^ One entry per model seen in its file, sorted by model name.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON SubagentUsage


-- | A subagent's file name without the extension (@agent-\<17 hex\>@).
newtype SubagentName = SubagentName {unSubagentName :: Text}
    deriving stock (Eq, Show)
    deriving newtype (ToJSON)


-- | A usage report is done, whatever it holds.
usageExit :: UsageReport -> Exit
usageExit _ = Done


-- | The user's turns from the three channels, in time order, each once
-- with the channels it was seen in; read by the agent resuming a
-- session, before it trusts any summary.
data TurnsReport = TurnsReport
    { session :: SessionId
    -- ^ The session's id.
    , file :: FilePath
    -- ^ The session's jsonl as resolved, so the agent's next read names
    -- the path.
    , turns :: [Turn]
    -- ^ The turns kept, oldest first.
    , found :: Int
    -- ^ How many turns the session holds before @--since@ and @--last@
    -- cut; the verdict prints it beside how many are shown.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON TurnsReport


-- | A turn of the user's, verbatim.
data Turn = Turn
    { at :: UTCTime
    -- ^ When it was written: the earliest of its channels' timestamps.
    -- The JSON form is aeson's, the fraction trimmed of its trailing
    -- zeros (@09:05:00.1Z@), where the text form prints three places.
    , channels :: NonEmpty Channel
    -- ^ Every channel it was seen in, in time order: an enqueue and its
    -- delivery are one turn.
    , text :: Text
    -- ^ The text as the harness holds it.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Turn


-- | Where a user's turn can sit in the transcript.
data Channel
    = -- | A user record whose content is the typed text: one whose
      -- @origin.kind@ is @human@, or a slash command the user typed.
      Typed
    | -- | An attachment record of the queued-command kind, of the same
      -- origin: a message typed while the agent worked, as delivered.
      QueuedCommand
    | -- | A record of type queue-operation with an enqueue operation
      -- whose content does not open with one of the harness's own tags
      -- (the three of
      -- 'AgentSessionTools.Transcript.Internal.Turns.harnessTags', two
      -- of them without their closing bracket): the message as it
      -- entered the queue.
      QueueOperation
    deriving stock (Eq, Show, Bounded, Enum)


-- | The harness's own word for the channel ('channelWord'), the one the
-- text form prints.
instance ToJSON Channel where
    toJSON = toJSON . channelWord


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
    , last :: Maybe TurnCount
    -- ^ @--last N@: keep the newest N.
    }
    deriving stock (Eq, Show)


-- | How many of the newest turns @--last N@ keeps: 1 or more.
newtype TurnCount = TurnCount {unTurnCount :: Int}
    deriving stock (Eq, Show)


-- | A turn count from its text, the first clause that fits winning:
-- decimal digits through 'readDecimal' (read as an unbounded
-- 'Integer', then bounded by 'Int'), 1 or more; digits past the bound
-- are refused naming the bound; anything else (0, a sign, a space, a
-- letter) is refused naming the rule; a refusal names @N@ and carries
-- the text. From @3@ it is 3; @0@, @x@, @-1@ and @" 3"@ are refused as
-- not a whole number of 1 or more, @99999999999999999999@ as past the
-- bound.
parseTurnCount :: Text -> Either Text TurnCount
parseTurnCount raw = case readDecimal raw of
    Just number | number >= 1 -> Right $ TurnCount number
    Nothing
        | not (T.null raw)
        , T.all isDigit raw ->
            Left $ "N is at most " <> showText (maxBound :: Int) <> ", not " <> raw
    _ -> Left $ "N is a whole number of 1 or more, not " <> raw
