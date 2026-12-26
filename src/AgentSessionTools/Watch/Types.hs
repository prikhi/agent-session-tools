{- | The @watch@ types: the report ('WatchReport') with how the run ended
('WatchEnding'), which the verdict line (the text form's first line) and
the exit ('watchExit') both read; the news ('PullNews', 'NewsItem',
'NewsEvent' with the one word the text form prints for each kind,
'kindWord', and the record each kind carries); the option sums the
command line builds ('WaitMode', 'WaitSettings', 'WakeRule' with its
spelling, its parser and its help); why @watch@ failed ('WatchError')
with its exit function; the constants with their reasons
('bodyCutLength', 'firstWindowHours'); and the next command a report or
a stop line names ('watchWaitNext', 'watchWaitSetNext'). The state file
is "AgentSessionTools.Watch.State"; what counts as news is decided in
"AgentSessionTools.Watch.Internal.News".
-}
module AgentSessionTools.Watch.Types
    ( -- * The report
      WatchReport (..)
    , WatchEnding (..)
    , watchExit
    , PullNews (..)
    , NewsItem (..)
    , NewsEvent (..)
    , kindWord
    , CommentNews (..)
    , ReviewNews (..)
    , LineNews (..)
    , ThreadNews (..)
    , HeadNews (..)
    , Push (..)
    , CheckSummary (..)

      -- * Options
    , WaitMode (..)
    , WaitSettings (..)
    , WakeRule (..)
    , wakeRuleName
    , wakeRuleHelp
    , parseWakeRule

      -- * Errors
    , WatchError (..)
    , ActivityUnreadData (..)
    , watchErrorExit

      -- * Constants
    , bodyCutLength
    , firstWindowHours

      -- * Next commands
    , watchWaitNext
    , watchWaitSetNext
    ) where

import Data.Aeson (ToJSON)
import Data.Map.Strict (Map)
import Data.Text (Text)
import Data.Time (UTCTime)
import GHC.Generics (Generic)

import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Checks (Bucket, CheckName)
import AgentSessionTools.GitHub.Failure (ApiFailure, apiFailureExit)
import AgentSessionTools.GitHub.Types
    ( Branch
    , CommentSite
    , Login
    , MergeableState
    , NextCommand (..)
    , PullNumber (..)
    , ReviewState
    , Seconds (..)
    , Sha
    , ThreadResolution
    , Url
    , fromName
    )
import AgentSessionTools.Profile (ProfileName (..))
import AgentSessionTools.State (StateFailure)
import AgentSessionTools.Text (quoted, showText)


-- | One run's report: what changed on the watched pull requests since
-- the window's start, and how the run ended.
data WatchReport = WatchReport
    { since :: UTCTime
    -- ^ The window's start the verdict names: the earliest window start
    -- of the set (the whole second before the start of the last poll that
    -- read a pull request, @--since@ when earlier, or the whole second
    -- before 'firstWindowHours' back on its first poll); for an empty set,
    -- @--since@ when given, else that first-poll default.
    , pulls :: [PullNews]
    -- ^ One per watched pull request with news, in number order; a pull
    -- request with nothing new is left out.
    , ending :: WatchEnding
    -- ^ How the run ended.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON WatchReport


-- | How a run ended; the verdict line and 'watchExit' both read it, so
-- neither spells the other's rule.
data WatchEnding
    = -- | One poll, no wait asked for.
      SinglePoll
    | -- | The wait ended on an item that wakes under its rule.
      Woke
    | -- | The wait ended on a poll that found no watched pull request open
      -- and no read failed (the set is empty, or every one read merged or
      -- closed), so no item could wake it. A close or a merge inside the
      -- window is an item that wakes the wait first, so a later poll ends
      -- this way only after an earlier read failed, for a pull request
      -- whose close or merge the window does not hold.
      NothingOpen
    | -- | The wait's bound elapsed before any item woke it: the bound.
      BoundElapsed Seconds
    deriving stock (Eq, Show, Generic)


instance ToJSON WatchEnding


-- | The exit an ending stands for: a bound elapsed before the event
-- asked for is 'NotFinished' (the held news printed, the state saved,
-- the next call resumes); the one poll, a wait that woke and a wait with
-- nothing open are 'Done'.
watchExit :: WatchReport -> Exit
watchExit report = case report.ending of
    SinglePoll -> Done
    Woke -> Done
    NothingOpen -> Done
    BoundElapsed _ -> NotFinished


-- | One pull request's news.
data PullNews = PullNews
    { number :: PullNumber
    -- ^ The pull request's number.
    , title :: Text
    -- ^ Its title, as the poll read it.
    , items :: [NewsItem]
    -- ^ The items in time order, ties in the order their deciders run
    -- ('AgentSessionTools.Watch.Internal.News': the comments, the
    -- reviews, the line comments, the threads, the head, the checks, the
    -- mergeable value, the merge state, the pull request's state); within
    -- a wait, the
    -- items held before a poll's on a tie; each reported once across
    -- polls.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PullNews


-- | One item of news.
data NewsItem = NewsItem
    { at :: UTCTime
    -- ^ The event's time where GitHub dates it (a comment's creation or
    -- edit, a review's submission, a commit's committed date, a closing's
    -- time), else the poll's time (a thread's resolution, the checks, the
    -- mergeable value, the merge state, a head whose commit the timeline
    -- lacks).
    , event :: NewsEvent
    -- ^ What happened.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON NewsItem


-- | What counts as news on a watched pull request.
data NewsEvent
    = -- | A conversation comment created inside the window.
      CommentAdded CommentNews
    | -- | A conversation comment by a login in the profile's @[watch]
      -- bots@ whose @updatedAt@ moved since it was reported, or that was
      -- created before the window and edited inside it: a review bot
      -- edits one comment per push.
      CommentEdited CommentNews
    | -- | A review submitted inside the window.
      Reviewed ReviewNews
    | -- | A line comment created inside the window: a new thread's root,
      -- or a reply on an existing thread.
      LineCommented LineNews
    | -- | A thread marked resolved, or unresolved again, since it was
      -- last seen.
      ThreadChanged ThreadNews
    | -- | The head moved since it was last seen.
      HeadMoved HeadNews
    | -- | The required checks' names or vendor facts ('CheckFacts')
      -- changed since they were last seen: the summary now.
      ChecksChanged CheckSummary
    | -- | GitHub's mergeable value, the first time it is known or when it
      -- changed from the known value saved: @UNKNOWN@ is never news.
      MergeableChanged MergeableState
    | -- | GitHub's merge state reads @BEHIND@ (the head is out of date with
      -- the base, the branch named) at a head no @behind@ item was
      -- reported at: once per head, so a new head still behind (after a
      -- push) is news again and the same head is not.
      PullBehind Branch
    | -- | The pull request was closed without merging, by the login.
      PullClosed Login
    | -- | The pull request was merged, by the login.
      PullMerged Login
    | -- | The pull request was reopened, by the login.
      PullReopened Login
    deriving stock (Eq, Show, Generic)


instance ToJSON NewsEvent


-- | The kind of an item as the one word the text form prints: @comment@
-- (a new conversation comment), @edited@ (a bot's comment edited),
-- @review@, @line@ (a line comment), @thread@ (a thread resolved or
-- unresolved), @head@ (the head moved), @checks@ (the required checks'
-- summary), @mergeable@ (the mergeable value), @behind@ (behind the
-- base), @closed@, @merged@, @reopened@. From a 'Reviewed' item it is
-- @review@.
kindWord :: NewsEvent -> Text
kindWord = \case
    CommentAdded _ -> "comment"
    CommentEdited _ -> "edited"
    Reviewed _ -> "review"
    LineCommented _ -> "line"
    ThreadChanged _ -> "thread"
    HeadMoved _ -> "head"
    ChecksChanged _ -> "checks"
    MergeableChanged _ -> "mergeable"
    PullBehind _ -> "behind"
    PullClosed _ -> "closed"
    PullMerged _ -> "merged"
    PullReopened _ -> "reopened"


-- | A conversation comment.
data CommentNews = CommentNews
    { by :: Login
    -- ^ The author; @ghost@ when the account was deleted.
    , body :: Text
    -- ^ The comment's text, whole.
    , url :: Url
    -- ^ Its anchor on the pull request's page.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON CommentNews


-- | A review.
data ReviewNews = ReviewNews
    { by :: Login
    -- ^ The reviewer; @ghost@ when the account was deleted.
    , state :: ReviewState
    -- ^ Its state: approved, changes requested, commented or dismissed
    -- (GitHub's review state).
    , body :: Text
    -- ^ The review's own text, whole.
    , url :: Url
    -- ^ Its anchor on the pull request's page.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ReviewNews


-- | A line comment.
data LineNews = LineNews
    { by :: Login
    -- ^ The author; @ghost@ when the account was deleted.
    , site :: CommentSite
    -- ^ The file and line of its thread.
    , body :: Text
    -- ^ The comment's text, whole.
    , url :: Url
    -- ^ Its anchor on the pull request's page.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON LineNews


-- | A thread marked resolved or unresolved.
data ThreadNews = ThreadNews
    { site :: CommentSite
    -- ^ The file and line the thread is on.
    , resolution :: ThreadResolution
    -- ^ Its resolution now ('ThreadResolution').
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ThreadNews


-- | The head moved.
data HeadNews = HeadNews
    { from :: Sha
    -- ^ The head as last seen.
    , to :: Sha
    -- ^ The head now.
    , push :: Push
    -- ^ How the head moved, with the commit count when a plain push has
    -- one.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON HeadNews


-- | How the head moved.
data Push
    = -- | A plain push, which names no login: 'Just' the count of the
      -- pull request's own commits it added, when the timeline's window
      -- holds both heads' own commit items; 'Nothing' when either is
      -- outside the window (GitHub's timeline windows its commit items by
      -- their committed date, @Commit.committedDate@ on the GraphQL
      -- reference's commits page, so a commit made before the window and
      -- pushed inside it is absent while the head moved).
      PlainPush (Maybe Int)
    | -- | A force push, by the login.
      ForcedBy Login
    deriving stock (Eq, Show, Generic)


instance ToJSON Push


-- | The required checks' buckets counted, with the red names.
data CheckSummary = CheckSummary
    { byBucket :: Map Bucket Int
    -- ^ How many required checks fall in each bucket; a bucket with none
    -- is absent.
    , red :: [CheckName]
    -- ^ The required checks whose bucket is red (a Fail or a Cancel), in
    -- the rollup's order.
    , newlyRed :: [CheckName]
    -- ^ The red checks that were not red when last seen on the same head
    -- (every red one on a first poll, and every red one once the head
    -- moved), in the rollup's order: a standing red is no wake; a red
    -- the push did not fix is.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON CheckSummary


-- | Whether a run polls once or waits.
data WaitMode
    = -- | One poll, then the report.
      PollOnce
    | -- | Poll until an item wakes the wait or the bound elapses:
      -- @--wait@.
      WaitFor WaitSettings
    deriving stock (Eq, Show)


-- | What a wait takes: its bound, if given, and its rule.
data WaitSettings = WaitSettings
    { bound :: Maybe Seconds
    -- ^ @--bound SECS@, instead of the profile's @bound-seconds@.
    , wake :: WakeRule
    -- ^ Which items end the wait: @--wake@, @decisions@ when not given.
    }
    deriving stock (Eq, Show)


-- | Which items end a wait; the spelling is the flag's value.
data WakeRule
    = -- | @decisions@, the default: the items an agent acts on
      -- ('wakeRuleHelp' lists them).
      DecisionsOnly
    | -- | @all@: any item.
      EveryEvent
    deriving stock (Eq, Show, Bounded, Enum)


-- | A wake rule as @--wake@ spells it.
wakeRuleName :: WakeRule -> Text
wakeRuleName = \case
    DecisionsOnly -> "decisions"
    EveryEvent -> "all"


-- | The items a wake rule ends a wait on, as the help says them: under
-- @decisions@ a review approving or requesting changes, the required
-- checks all passing or skipping, a check newly red, a conflict, the
-- pull request behind its base, a close or a merge; under @all@ any
-- item.
wakeRuleHelp :: WakeRule -> Text
wakeRuleHelp = \case
    DecisionsOnly ->
        "a review approving or requesting changes, the required checks all passing or skipping, a check newly red, "
            <> "a conflict, the pull request behind its base, a close or a merge"
    EveryEvent -> "any item"


-- | A wake rule from @--wake@'s spelling; 'Nothing' for any other text.
parseWakeRule :: Text -> Maybe WakeRule
parseWakeRule = fromName wakeRuleName


-- | Why @watch@ failed; each constructor names the step that failed and
-- why.
data WatchError
    = -- | The search for the signed-in user's open pull requests failed;
      -- nothing is written.
      OpenPullsUnlisted ApiFailure
    | -- | A pull request's activity could not be read; nothing is
      -- written.
      ActivityUnread ActivityUnreadData
    | -- | A state file could not be read or written.
      WatchStateUnusable StateFailure
    deriving stock (Eq, Show)


-- | Which pull request's activity could not be read, and why.
data ActivityUnreadData = ActivityUnreadData
    { number :: PullNumber
    -- ^ The pull request whose read failed.
    , failure :: ApiFailure
    -- ^ Why.
    }
    deriving stock (Eq, Show)


-- | A GitHub read's failure through 'apiFailureExit'; a state file the
-- tool could not use exits 'Unreachable', as
-- 'AgentSessionTools.Checks.Failure.ClassifyStateUnusable' does: a file
-- the tool could not read or write.
watchErrorExit :: WatchError -> Exit
watchErrorExit = \case
    OpenPullsUnlisted failure -> apiFailureExit failure
    ActivityUnread unread -> apiFailureExit unread.failure
    WatchStateUnusable _ -> Unreachable


-- | How many characters of a body the text form prints before @...@: a
-- bot's review comment runs to pages, and the JSON form keeps the body
-- whole for a reader that wants it.
bodyCutLength :: Int
bodyCutLength = 400


-- | How far back the first poll of a pull request looks, in hours: a
-- session returning after a night sees the night's news, and an older
-- item is reached with @--since@.
firstWindowHours :: Int
firstWindowHours = 24


-- | Wait for the pull request's next decision: @agent-session-tools
-- watch N --wait@, under the profile when one was named; the profile's
-- bound and the default rule.
watchWaitNext :: Maybe ProfileName -> PullNumber -> NextCommand
watchWaitNext profile number = watchWaitSetNext profile [number] WaitSettings {bound = Nothing, wake = DecisionsOnly}


-- | Resume the same wait on the set as a call named it:
-- @agent-session-tools watch [N...] --wait@. The flags: @--bound SECS@
-- when the call gave a bound, @--wake all@ when it asked for every item
-- (the default rule needs no flag), never @--since@ (the state carries
-- the window now). The profile: @--profile@ when the call named one, the
-- name in single quotes through 'quoted', since the state dir is the
-- profile's. No number when the call named none. From the profile
-- @example@, the numbers 4 and 7, a bound of 120 and the rule @all@ it is
-- @agent-session-tools --profile 'example' watch 4 7 --wait --bound 120
-- --wake all@.
watchWaitSetNext :: Maybe ProfileName -> [PullNumber] -> WaitSettings -> NextCommand
watchWaitSetNext profile numbers settings =
    NextCommand $
        T.unwords $
            ["agent-session-tools"]
                <> maybe [] (\named -> ["--profile", quoted named.unProfileName]) profile
                <> ["watch"]
                <> map (showText . (.unPullNumber)) numbers
                <> ["--wait"]
                <> maybe [] (\bound -> ["--bound", showText bound.unSeconds]) settings.bound
                <> case settings.wake of
                    DecisionsOnly -> []
                    EveryEvent -> ["--wake", wakeRuleName EveryEvent]
