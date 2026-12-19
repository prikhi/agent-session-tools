{- | The @watch@ types: the report ('WatchReport') with how the run ended,
the sum the verdict line and the exit both read ('WatchEnding',
'watchExit'); the news ('PullNews', 'News', 'NewsEvent' and the record
each kind carries); the option sums the command line builds ('WaitMode',
'WaitSettings', 'WakeRule' with its spelling and parser); why @watch@
failed ('WatchError') with its exit function; the constants with their
reasons ('bodyCutLength', 'firstWindowHours'); and the next command a
report or a stop line names ('watchWaitNext', 'watchWaitSetNext'). The
state file is "AgentSessionTools.Watch.State"; what counts as news is
decided in "AgentSessionTools.Watch.Internal.News".
-}
module AgentSessionTools.Watch.Types
    ( -- * The report
      WatchReport (..)
    , WatchEnding (..)
    , watchExit
    , PullNews (..)
    , News (..)
    , NewsEvent (..)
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
    , parseWakeRule

      -- * Errors
    , WatchError (..)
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
    ( CommentSite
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
    -- ^ The window's start the verdict names: @--since@ when given, else
    -- the earliest window of the set (a pull request's last poll's
    -- start, or 'firstWindowHours' back on its first poll).
    , pulls :: [PullNews]
    -- ^ One per watched pull request with news, in number order; a pull
    -- request with nothing new is left out.
    , ending :: WatchEnding
    -- ^ How the run ended: the one poll, the wait woken, or its bound
    -- elapsed.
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
    | -- | The wait's bound elapsed before any item woke it: the bound.
      BoundElapsed Seconds
    deriving stock (Eq, Show, Generic)


instance ToJSON WatchEnding


-- | The exit an ending stands for: a bound elapsed before the event
-- asked for is not finished (the held news printed, the state saved, the
-- next call resumes); the one poll and a wait that woke are done.
watchExit :: WatchReport -> Exit
watchExit report = case report.ending of
    SinglePoll -> Done
    Woke -> Done
    BoundElapsed _ -> NotFinished


-- | One pull request's news.
data PullNews = PullNews
    { number :: PullNumber
    -- ^ The pull request's number.
    , title :: Text
    -- ^ Its title, as the poll read it.
    , items :: [News]
    -- ^ The items in time order, ties in the order the kinds are decided
    -- (a comment, a review, a line comment, a thread, the head, the
    -- checks, the mergeable value, the pull request's state); each
    -- reported once across polls.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PullNews


-- | One piece of news.
data News = News
    { seenAt :: UTCTime
    -- ^ The event's time where GitHub dates it (a comment's creation or
    -- edit, a review's submission, a commit's committed date, a closing's
    -- time), else the poll's time (a thread's resolution, the checks, the
    -- mergeable value, a head whose commit the timeline lacks).
    , event :: NewsEvent
    -- ^ What happened.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON News


-- | What counts as news on a watched pull request.
data NewsEvent
    = -- | A conversation comment created inside the window.
      NewComment CommentNews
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
      -- last reported.
      ThreadChanged ThreadNews
    | -- | The head moved since it was last reported.
      HeadMoved HeadNews
    | -- | The required checks' names or facts changed since they were
      -- last reported: the summary now.
      ChecksChanged CheckSummary
    | -- | GitHub's mergeable value, the first time it is known or when it
      -- changed from the known value saved: @UNKNOWN@ is never news.
      MergeChanged MergeableState
    | -- | The pull request was closed without merging, by the login.
      PullClosed Login
    | -- | The pull request was merged, by the login.
      PullMerged Login
    | -- | The pull request was reopened, by the login.
      PullReopened Login
    deriving stock (Eq, Show, Generic)


instance ToJSON NewsEvent


-- | A conversation comment.
data CommentNews = CommentNews
    { by :: Login
    -- ^ The author; @ghost@ when the account was deleted.
    , body :: Text
    -- ^ The comment's text, whole; the text form cuts it at
    -- 'bodyCutLength'.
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
    -- ^ Its verdict.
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
    -- ^ Whether it is marked resolved now, and by whom when GitHub names
    -- the resolver.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ThreadNews


-- | The head moved.
data HeadNews = HeadNews
    { from :: Sha
    -- ^ The head as last reported.
    , to :: Sha
    -- ^ The head now.
    , commits :: Maybe Int
    -- ^ The pull request's own commits the push added, as the timeline
    -- lists them: 'Just' the count of its commit items after the
    -- reported head's own, when the timeline's window holds both heads'
    -- own items; 'Nothing' after a force push, and when either item is
    -- outside the window (the timeline's commit items are windowed by
    -- their committed date, so a commit made before the window and
    -- pushed inside it is absent while the head moved).
    , push :: Push
    -- ^ How the head moved.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON HeadNews


-- | How the head moved.
data Push
    = -- | A plain push, which names no login.
      PlainPush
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


-- | What a wait takes.
data WaitSettings = WaitSettings
    { bound :: Maybe Seconds
    -- ^ @--bound SECS@, instead of the profile's @bound-seconds@.
    , wake :: WakeRule
    -- ^ Which items end the wait: @--wake@, @decisions@ when not given.
    }
    deriving stock (Eq, Show)


-- | Which items end a wait; the spelling is the flag's value.
data WakeRule
    = -- | The items an agent acts on: a review approving or requesting
      -- changes, the required checks all passing or any red, a conflict,
      -- a close, a merge (@decisions@, the default).
      DecisionsOnly
    | -- | Any item (@all@).
      EveryEvent
    deriving stock (Eq, Show, Bounded, Enum)


-- | A wake rule as @--wake@ spells it.
wakeRuleName :: WakeRule -> Text
wakeRuleName = \case
    DecisionsOnly -> "decisions"
    EveryEvent -> "all"


-- | A wake rule from @--wake@'s spelling; 'Nothing' for any other text.
parseWakeRule :: Text -> Maybe WakeRule
parseWakeRule = fromName wakeRuleName


-- | Why @watch@ failed; each constructor names the step that failed and
-- why.
data WatchError
    = -- | A read of GitHub failed: the search for the open pull requests,
      -- or a pull request's activity; nothing is written.
      WatchRead ApiFailure
    | -- | A state file could not be read or written.
      WatchStateUnusable StateFailure
    deriving stock (Eq, Show)


-- | A GitHub read's failure through 'apiFailureExit'; a state file the
-- tool could not use is unreachable.
watchErrorExit :: WatchError -> Exit
watchErrorExit = \case
    WatchRead failure -> apiFailureExit failure
    WatchStateUnusable _ -> Unreachable


-- | How many characters of a body the text form prints before @...@:
-- 400, the design's figure; a bot's review comment runs to pages, and
-- the JSON form keeps the body whole for a reader that wants it.
bodyCutLength :: Int
bodyCutLength = 400


-- | How far back the first poll of a pull request looks: 24 hours, the
-- design's figure; a session returning after a night sees the night's
-- news, and an older item is reached with @--since@.
firstWindowHours :: Int
firstWindowHours = 24


-- | Wait for the pull request's next decision: @agent-session-tools
-- watch N --wait@, under the profile when one was named; the profile's
-- bound and the default rule.
watchWaitNext :: Maybe ProfileName -> PullNumber -> NextCommand
watchWaitNext profile number = watchWaitSetNext profile [number] WaitSettings {bound = Nothing, wake = DecisionsOnly}


-- | Resume the same wait on the set as a call named it:
-- @agent-session-tools watch [N...] --wait@, then @--bound SECS@ when the
-- call gave a bound and @--wake all@ when it asked for every item (the
-- default rule needs no flag), under the profile when one was named (the
-- state dir is the profile's, so the next command must name the same
-- one; the name in single quotes through 'quoted', so a name with a
-- space runs as is); no number for the signed-in user's open pull
-- requests, and never @--since@, since the state carries the window now.
-- From the profile @example@, the numbers 4 and 7, a bound of 120 and
-- the rule @all@ it is @agent-session-tools --profile 'example' watch 4
-- 7 --wait --bound 120 --wake all@.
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
