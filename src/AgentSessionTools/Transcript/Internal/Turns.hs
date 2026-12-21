{- | What @transcript turns@ decides, pure: which records are the user's
own turns (the human's messages, not the harness's), by the three
channels' rules ('usersTurns' over 'turnOf': a user record of human
origin or a slash command the user typed ('userTurnText'), a
queued-command attachment of human origin ('attachmentTurnText'), an
enqueue that is not the harness's own ('enqueueTurnText')); the sort by
time; one turn per message where the harness recorded a message in two
channels ('oneTurnPerMessage', by the record's role in a queued
message: 'Candidate', 'QueueRole', 'sameMessageWindow'); and what
@--since@ and @--last@ keep ('boundTurns'). The harness's own tags are
named lists with their reasons ('slashCommandTags', 'harnessTags').
-}
module AgentSessionTools.Transcript.Internal.Turns
    ( usersTurns
    , Candidate (..)
    , QueueRole (..)
    , turnOf
    , userTurnText
    , attachmentTurnText
    , enqueueTurnText
    , slashCommandTags
    , harnessTags
    , oneTurnPerMessage
    , sameMessageWindow
    , boundTurns
    ) where

import Data.List (sortOn)
import Data.List.NonEmpty (NonEmpty (..))
import Data.Maybe (mapMaybe)
import Data.Text (Text)
import Data.Time (NominalDiffTime, UTCTime, diffUTCTime)

import Data.Text qualified as T

import AgentSessionTools.Transcript.Internal.Wire
    ( AttachmentData (..)
    , QueueOperationData (..)
    , Record (..)
    , UserData (..)
    )
import AgentSessionTools.Transcript.Types (Channel (..), Turn (..), TurnCount (..))


-- | The user's turns of a file's records: each record's turn by its
-- channel's rule ('turnOf'), sorted by time (the user's records are out
-- of file order in some transcripts), then one turn per message across
-- the channels ('oneTurnPerMessage'). From a user record of human
-- origin at 09:00, an enqueue of text @x@ at 09:05:00 and a
-- queued-command attachment of human origin with the same text at
-- 09:05:01, the turns are the typed one, then @x@ once at 09:05:00 with
-- the channels 'QueueOperation' and 'QueuedCommand'.
usersTurns :: [Record] -> [Turn]
usersTurns = oneTurnPerMessage . sortOn (.turn.at) . mapMaybe turnOf


-- | A record's turn before the join: the turn, and the record's role in
-- a queued message, which decides what it joins.
data Candidate = Candidate
    { turn :: Turn
    -- ^ The turn, in the record's one channel.
    , role :: QueueRole
    -- ^ The record's role in a queued message, if any.
    }
    deriving stock (Eq, Show)


-- | Which record of a queued message a record is, if any: a message the
-- user types while the agent works, the harness records first as an
-- enqueue, then delivers as an attachment or as the next user turn; the
-- records of one message join into one turn, so it prints once. The
-- join ('oneTurnPerMessage') walks the candidates in time order, each
-- against the turns kept before it, so each constructor names the
-- partner written at or before its record; the attachment pair, which
-- the harness writes in either order, joins through two constructors,
-- one per order.
data QueueRole
    = -- | Not a queued message's record: a user record the user typed
      -- (@promptSource@ @typed@, or none); its message's only record,
      -- it never joins.
      NotQueued
    | -- | The enqueue, the message as it entered the queue: it joins an
      -- attachment of equal text written at or before it, within
      -- 'sameMessageWindow' (one written after it joins the enqueue
      -- through 'DeliveredAsAttachment').
      Enqueued
    | -- | Delivered as the next user turn, a user record whose
      -- @promptSource@ is @queued@: it joins the latest earlier enqueue
      -- of equal text, however long after (the harness writes the user
      -- record when the next turn starts, minutes after the enqueue).
      DeliveredAsTurn
    | -- | Delivered as a queued-command attachment while the agent
      -- worked: it joins an enqueue of equal text written at or before
      -- it, within 'sameMessageWindow' (one written after it joins the
      -- attachment through 'Enqueued').
      DeliveredAsAttachment
    deriving stock (Eq, Show, Bounded, Enum)


-- | A record's turn, when the record is the user's by its kind's rule
-- and carries a timestamp: a record without one cannot be placed and is
-- no turn (in the real transcripts this module was written from, every
-- record of those kinds carried one; one without is dropped, not
-- guessed). An assistant record and any other kind are no turn. From a
-- user record of human origin at 09:00 with the text @x@ and
-- @promptSource@ @queued@ it is the turn @x@ at 09:00 in the channel
-- 'Typed', 'DeliveredAsTurn'.
turnOf :: Record -> Maybe Candidate
turnOf = \case
    UserRecord user -> candidate user.at Typed (userRole user) $ userTurnText user
    AttachmentRecord attachment ->
        candidate attachment.at QueuedCommand DeliveredAsAttachment $ attachmentTurnText attachment
    QueueOperationRecord operation -> candidate operation.at QueueOperation Enqueued $ enqueueTurnText operation
    AssistantRecord _ -> Nothing
    Other _ -> Nothing
  where
    -- A turn from the time, the one channel and the text, when the
    -- record has the time and the text.
    candidate at channel role body = (\turn -> Candidate {turn, role}) <$> (turnIn <$> at <*> body)
      where
        turnIn time text = Turn {at = time, channels = channel :| [], text}
    userRole user
        | user.promptSource == Just queuedPromptSource = DeliveredAsTurn
        | otherwise = NotQueued


-- | A user record's text when the record is the user's, the first
-- clause that fits winning: a tool result is not; a line the harness
-- wrote in the user's role (@isMeta@: a caveat, a reminder, a
-- subagent's report as an @\<agent-message\>@) is not; a compaction's
-- summary is not; one of
-- human origin is, with its text; one whose text opens with a slash
-- command's tag is (the harness writes no origin on some slash
-- commands, and the command is the user's instruction); else not. From
-- a record of human origin with text @x@ it is @Just "x"@; from the
-- same record marked meta, 'Nothing'.
userTurnText :: UserData -> Maybe Text
userTurnText user
    | user.isToolResult = Nothing
    | user.isMeta = Nothing
    | user.isCompactSummary = Nothing
    | user.origin == Just humanOrigin = user.text
    | Just text <- user.text, any (`T.isPrefixOf` text) slashCommandTags = Just text
    | otherwise = Nothing


-- | An attachment's text when it is the user's: a queued command of
-- human origin, its prompt; any other attachment, or one of another
-- origin (a task notification, a subagent's message), is not. From a
-- queued command of human origin with the prompt @x@ it is @Just "x"@;
-- from a total-tokens reminder, 'Nothing'.
attachmentTurnText :: AttachmentData -> Maybe Text
attachmentTurnText attachment
    | attachment.kind /= queuedCommandKind = Nothing
    | attachment.origin /= Just humanOrigin = Nothing
    | otherwise = attachment.prompt


-- | A queue operation's text when it is the user's: an enqueue whose
-- content does not open with one of the harness's tags
-- ('harnessTags'); a dequeue, a removal or a notification is not. From
-- an enqueue with the content @x@ it is @Just "x"@; from a dequeue, or
-- an enqueue opening @\<task-notification\>@, 'Nothing'.
enqueueTurnText :: QueueOperationData -> Maybe Text
enqueueTurnText record
    | record.operation /= enqueueOperation = Nothing
    | Just content <- record.content, any (`T.isPrefixOf` content) harnessTags = Nothing
    | otherwise = record.content


-- | The origin kind of the user's own records: @human@.
humanOrigin :: Text
humanOrigin = "human"


-- | The @promptSource@ of a user record the harness wrote when it
-- delivered a queued message as the next turn: @queued@.
queuedPromptSource :: Text
queuedPromptSource = "queued"


-- | The attachment type of a message typed while the agent worked, as
-- delivered: @queued_command@.
queuedCommandKind :: Text
queuedCommandKind = "queued_command"


-- | The queue operation that holds a message's text as it entered the
-- queue: @enqueue@.
enqueueOperation :: Text
enqueueOperation = "enqueue"


-- | The tags a slash command's user record opens with: a builtin
-- command (@/clear@, @/compact@, @/exit@) opens with @\<command-name\>@,
-- a skill command with @\<command-message\>@; both are the user's
-- instruction, and the harness writes no origin on some of them, so the
-- text is the discriminator.
slashCommandTags :: [Text]
slashCommandTags = ["<command-message>", "<command-name>"]


-- | The tags the harness's own enqueues open with: a background task's
-- notification, a subagent's or another session's message, the last
-- two without their closing bracket, since an attribute follows the
-- name (@\<agent-message from="..."\>@). An enqueue of a tag not listed
-- here prints as a turn, the cheap failure: a false positive the reader
-- sees, where a missed turn is silent.
harnessTags :: [Text]
harnessTags = ["<task-notification>", "<agent-message", "<cross-session-message"]


-- | How far apart an enqueue and the queued-command attachment of the
-- same message may be written and still join: two seconds, since the
-- harness writes the two within a fraction of a second of each other.
sameMessageWindow :: NominalDiffTime
sameMessageWindow = 2


-- | Candidates in time order (as 'usersTurns' sorts them: each is
-- measured against the turns kept before it, so an earlier candidate
-- after a later one would pass a negative gap), as turns with a message
-- the harness recorded in two channels kept once: a candidate joins the
-- newest kept turn of equal text that lacks the candidate's channel and
-- is the partner its 'QueueRole' names (the earliest time kept, the
-- channels in time order); any other candidate, a repeat in the same
-- channel among them, is its own turn. From @x@ as an enqueue at
-- 09:05:00 and as a queued-command attachment at 09:05:01, one turn at
-- 09:05:00 with both channels; three seconds apart, two turns; as an
-- enqueue at 09:05:00 and as a queued user record at 09:09:00, one
-- turn.
oneTurnPerMessage :: [Candidate] -> [Turn]
oneTurnPerMessage = reverse . foldl' keep []
  where
    -- The kept turns, newest first: the first kept turn of the
    -- candidate's message is the latest earlier one.
    keep kept candidate = case break (sameMessage candidate) kept of
        (newer, partner : older) -> newer <> (joined partner candidate.turn : older)
        _ -> candidate.turn : kept
    sameMessage candidate earlier =
        earlier.text == candidate.turn.text
            && all (`notElem` earlier.channels) candidate.turn.channels
            && joins candidate.role earlier.channels (diffUTCTime candidate.turn.at earlier.at)
    joins role channels gap = case role of
        NotQueued -> False
        Enqueued -> QueuedCommand `elem` channels && gap <= sameMessageWindow
        DeliveredAsTurn -> QueueOperation `elem` channels
        DeliveredAsAttachment -> QueueOperation `elem` channels && gap <= sameMessageWindow
    joined earlier turn = Turn {at = earlier.at, channels = earlier.channels <> turn.channels, text = earlier.text}


-- | The turns the flags keep, in time order: @--since@ keeps the turns
-- at or after its time; @--last@ keeps the newest so many of those
-- (every one when it asks for more than there are). From turns at
-- 09:00, 09:10 and 09:20, since 09:10 keeps the last two; last 1 keeps
-- the one at 09:20; both together keep the one at 09:20.
boundTurns :: Maybe UTCTime -> Maybe TurnCount -> [Turn] -> [Turn]
boundTurns since limit = maybe id newestOf limit . maybe id sinceOf since
  where
    sinceOf start = filter $ \turn -> turn.at >= start
    newestOf wanted kept = drop (length kept - wanted.unTurnCount) kept
