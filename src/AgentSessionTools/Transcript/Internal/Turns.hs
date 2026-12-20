{- | What @transcript turns@ decides, pure: which records are the owner's
turns, by the three channels' rules ('ownersTurns' over 'turnOf': a user
record of human origin or a slash command the owner typed
('userTurnText'), a queued-command attachment of human origin
('attachmentTurnText'), an enqueue that is not one of the harness's
notifications ('enqueueTurnText')); the sort by time; the dedupe of a
turn seen in two channels within 'dedupeWindow' ('dedupeTurns'); and
the bounds @--since@ and @--last@ cut ('boundTurns'). The harness's own
tags are named lists with their reasons ('slashCommandTags',
'harnessTags').
-}
module AgentSessionTools.Transcript.Internal.Turns
    ( ownersTurns
    , turnOf
    , userTurnText
    , attachmentTurnText
    , enqueueTurnText
    , slashCommandTags
    , harnessTags
    , dedupeTurns
    , dedupeWindow
    , boundTurns
    ) where

import Data.List (sortOn)
import Data.List.NonEmpty (NonEmpty (..))
import Data.Maybe (mapMaybe)
import Data.Text (Text)
import Data.Time (NominalDiffTime, UTCTime, diffUTCTime)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Transcript.Internal.Wire
    ( AttachmentData (..)
    , QueueOperationData (..)
    , Record (..)
    , UserData (..)
    )
import AgentSessionTools.Transcript.Types (Channel (..), Turn (..))


-- | The owner's turns of a file's records: each record's turn by its
-- channel's rule ('turnOf'), sorted by time (the owner's records are
-- out of file order in some transcripts), then deduped across channels
-- ('dedupeTurns'). From a user record of human origin at 09:00, an
-- enqueue of text @x@ at 09:05:00 and a queued-command attachment of
-- human origin with the same text at 09:05:01, the turns are the typed
-- one, then @x@ once at 09:05:00 with the channels enqueue and
-- queued-command.
ownersTurns :: [Record] -> [Turn]
ownersTurns = dedupeTurns . sortOn (.at) . mapMaybe turnOf


-- | A record's turn, when the record is the owner's by its kind's rule
-- and carries a timestamp: a record without one cannot be placed and
-- is no turn (every kind a turn can sit in carries one). An assistant
-- record and any other kind are no turn.
turnOf :: Record -> Maybe Turn
turnOf = \case
    UserRecord user -> turn user.at Typed $ userTurnText user
    AttachmentRecord attachment -> turn attachment.at QueuedCommand $ attachmentTurnText attachment
    QueueOperationRecord operation -> turn operation.at QueueOperation $ enqueueTurnText operation
    AssistantRecord _ -> Nothing
    Other _ -> Nothing
  where
    turn at channel text = (\when held -> Turn {at = when, channels = channel :| [], text = held}) <$> at <*> text


-- | A user record's text when the record is the owner's, the first
-- clause that fits winning: a tool result is not; a line the harness
-- wrote in the user's role (@isMeta@: a caveat, a reminder, a peer's
-- hand-back) is not; a compaction's summary is not; one of human origin
-- is, with its text; one whose text opens with a slash command's tag
-- is (the harness writes no origin on the builtin commands and on the
-- skill commands of some versions, and the command is the owner's
-- instruction); else not. From a record of human origin with text @x@
-- it is @Just "x"@; from the same record marked meta, 'Nothing'.
userTurnText :: UserData -> Maybe Text
userTurnText user
    | user.isToolResult = Nothing
    | user.isMeta = Nothing
    | user.isCompactSummary = Nothing
    | user.origin == Just humanOrigin = user.text
    | Just text <- user.text, any (`T.isPrefixOf` text) slashCommandTags = Just text
    | otherwise = Nothing


-- | An attachment's text when it is the owner's: a queued command of
-- human origin, its prompt; any other attachment, or one of another
-- origin (a task notification, a peer's message), is not.
attachmentTurnText :: AttachmentData -> Maybe Text
attachmentTurnText attachment
    | attachment.kind /= queuedCommandKind = Nothing
    | attachment.origin /= Just humanOrigin = Nothing
    | otherwise = attachment.prompt


-- | A queue operation's text when it is the owner's: an enqueue whose
-- content does not open with one of the harness's tags
-- ('harnessTags'); a dequeue, a removal or a notification is not.
enqueueTurnText :: QueueOperationData -> Maybe Text
enqueueTurnText operation
    | operation.operation /= enqueueOperation = Nothing
    | Just content <- operation.content, any (`T.isPrefixOf` content) harnessTags = Nothing
    | otherwise = operation.content


-- | The origin kind of the owner's own records: @human@.
humanOrigin :: Text
humanOrigin = "human"


-- | The attachment type of a message typed while the agent worked, as
-- delivered: @queued_command@.
queuedCommandKind :: Text
queuedCommandKind = "queued_command"


-- | The queue operation that holds a message's text as it entered the
-- queue: @enqueue@.
enqueueOperation :: Text
enqueueOperation = "enqueue"


-- | The tags a slash command's user record opens with: a builtin
-- command (@/clear@, @/compact@, @/exit@) opens with its name, a skill
-- command with its message; both are the owner's instruction, and the
-- harness writes no origin on them in some versions, so the text is
-- the discriminator.
slashCommandTags :: [Text]
slashCommandTags = ["<command-message>", "<command-name>"]


-- | The tags the harness's own enqueues open with: a background task's
-- notification, a subagent's or another session's message. An enqueue
-- of a tag not listed here prints as a turn, the cheap failure: a
-- false positive the reader sees, where a missed turn is silent.
harnessTags :: [Text]
harnessTags = ["<task-notification>", "<agent-message", "<cross-session-message"]


-- | How far apart two channels' records of one message may be: two
-- seconds, since in the transcripts censused every queued command's
-- delivery followed its enqueue within that (26 of 26 ties within 2 s,
-- the widest 1.5 s).
dedupeWindow :: NominalDiffTime
dedupeWindow = 2


-- | Turns sorted by time, with a turn seen in two channels kept once:
-- a turn whose text equals an earlier kept turn's, within
-- 'dedupeWindow' of it, in a channel that turn has not, joins it (the
-- earliest time kept, the channels in time order); a repeat in the
-- same channel stays its own turn, since the dedupe is across channels.
-- From @x@ as an enqueue at 09:05:00 and as a queued-command attachment
-- at 09:05:01, one turn at 09:05:00 with both channels; three seconds
-- apart, two turns.
dedupeTurns :: [Turn] -> [Turn]
dedupeTurns = reverse . foldl' keep []
  where
    -- The kept turns, newest first; the candidate joins the newest
    -- kept turn that mirrors it when that one is within the window.
    keep kept candidate = case break (mirrors candidate) kept of
        (newer, mirrored : older)
            | diffUTCTime candidate.at mirrored.at <= dedupeWindow ->
                newer <> (joined mirrored candidate : older)
        _ -> candidate : kept
    mirrors candidate held = held.text == candidate.text && NE.head candidate.channels `notElem` held.channels
    joined held candidate = Turn {at = held.at, channels = held.channels <> candidate.channels, text = held.text}


-- | The turns the bounds keep, in time order: @--since@ keeps the turns
-- at or after its time; @--last@ keeps the newest so many of those
-- (every one when it asks for more than there are). From turns at
-- 09:00, 09:10 and 09:20, since 09:10 keeps the last two; last 1 keeps
-- the one at 09:20; both together keep the one at 09:20.
boundTurns :: Maybe UTCTime -> Maybe Int -> [Turn] -> [Turn]
boundTurns since newest = maybe id newestOf newest . maybe id sinceOf since
  where
    sinceOf start = filter $ \turn -> turn.at >= start
    newestOf wanted kept = drop (length kept - wanted) kept
