{- | @agent-session-tools watch@: what changed on the watched pull
requests since each one's last poll, each item reported once, with a
bounded wait that ends on the kind of news asked for. The command over
the effects; its decisions are pure: the window's start
("AgentSessionTools.Watch.Internal.Window"), the news
("AgentSessionTools.Watch.Internal.News") and the wait's next step
("AgentSessionTools.Watch.Internal.Wake"). The types are
"AgentSessionTools.Watch.Types", the state file
"AgentSessionTools.Watch.State".
-}
module AgentSessionTools.Watch
    ( WatchInput (..)
    , watch
    ) where

import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT (..), runExceptT)
import Data.Bifunctor (first)
import Data.Foldable (traverse_)
import Data.List (nub, sort)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (UTCTime, addUTCTime)
import Effectful (Eff, (:>))

import AgentSessionTools.Clock (Clock, now, wait)
import AgentSessionTools.Files (Files)
import AgentSessionTools.GitHub.Effect.Activity (Activity, getActivity)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, listMyOpenPulls)
import AgentSessionTools.GitHub.Pull (PullState (..), PullSummary (..))
import AgentSessionTools.GitHub.Types (Login, PullNumber, Repository, Seconds)
import AgentSessionTools.Log (Log)
import AgentSessionTools.State (StateDir, readState, writeState)
import AgentSessionTools.Watch.Internal.News (PollFacts (..), mergedItems, newsOf)
import AgentSessionTools.Watch.Internal.Wake (WaitFacts (..), WatchNext (..), nextWatchStep, wakes)
import AgentSessionTools.Watch.Internal.Window (reportSince, secondBefore, windowStart)
import AgentSessionTools.Watch.State (WatchState (..), emptyWatchState, watchStateCodec, watchStateFile, withSince)
import AgentSessionTools.Watch.Types
    ( ActivityUnreadData (..)
    , NewsItem (..)
    , PullNews (..)
    , WaitMode (..)
    , WaitSettings (..)
    , WatchEnding (..)
    , WatchError (..)
    , WatchReport (..)
    , firstWindowHours
    )


-- | What @watch@ reads, waits on and keeps.
data WatchInput = WatchInput
    { repository :: Repository
    -- ^ The repository the command's profile names.
    , numbers :: [PullNumber]
    -- ^ The pull requests to watch, each polled once in number order
    -- whatever the order or the repeats given; none means the signed-in
    -- user's open pull requests of the repository, through one search
    -- ('listMyOpenPulls').
    , since :: Maybe UTCTime
    -- ^ @--since TIME@ when given;
    -- 'AgentSessionTools.Watch.Internal.Window.windowStart' takes it
    -- only when earlier than the saved start.
    , mode :: WaitMode
    -- ^ One poll, or a wait under @--wait@.
    , bots :: [Login]
    -- ^ The logins whose edited comments count as news, the profile's
    -- @[watch] bots@.
    , pollSeconds :: Seconds
    -- ^ Between polls under @--wait@, the profile's @poll-seconds@.
    , boundSeconds :: Seconds
    -- ^ The wait's bound when @--bound@ names none, the profile's
    -- @bound-seconds@.
    , stateDir :: StateDir
    -- ^ The state dir, where @watch/\<pr\>.json@ lives.
    }
    deriving stock (Eq, Show)


-- | One watched pull request through a run: its file, its window's
-- start, the state carried from poll to poll and the items held.
data WatchedPull = WatchedPull
    { number :: PullNumber
    -- ^ The pull request's number.
    , file :: FilePath
    -- ^ Its state file.
    , windowStart :: UTCTime
    -- ^ The window's start, chosen once by
    -- 'AgentSessionTools.Watch.Internal.Window.windowStart' before the
    -- first poll and read by every poll of the run.
    , carried :: WatchState
    -- ^ The state the last poll left; before the first poll, the saved
    -- state.
    , held :: [NewsItem]
    -- ^ The items held so far, in time order; none before the first poll.
    }


-- | One watched pull request after a poll.
data Polled = Polled
    { pull :: WatchedPull
    -- ^ The pull request with this poll's state carried and its items
    -- held.
    , title :: Text
    -- ^ The title as this poll read it.
    , fresh :: [NewsItem]
    -- ^ This poll's items alone, which the wake rule reads.
    }


-- | Poll the watched pull requests, save each state file whole, and
-- report the news with how the run ended. The set resolved (the numbers
-- given, else one search, 'listMyOpenPulls'), each pull request's state
-- file read (a missing file is the empty state), then the poll loop: one
-- activity read per pull request ('getActivity'), the news decided
-- purely ('newsOf'). Under 'PollOnce' one poll and the report. Under
-- 'WaitFor' a poll every 'pollSeconds' through the clock until the step
-- ('nextWatchStep') reports: an item woke the wait under its rule (the
-- report holds every item held and the waking poll's), no watched pull
-- request is open, or the bound elapsed ('NotFinished', the held items
-- reported). The window does not advance within the run; the record of
-- reported items, not the window, stops a repeat. Every state file is
-- written whole at the end, its @since@ the whole second before the
-- last poll's start ('secondBefore'), each write logged; a write that
-- fails ends the run as 'WatchStateUnusable', the files before it
-- written and the rest as they were. A read that fails ends the run as
-- 'OpenPullsUnlisted', 'ActivityUnread' or, for a state file,
-- 'WatchStateUnusable', nothing written.
watch
    :: (Activity :> es, Pulls :> es, Files :> es, Log :> es, Clock :> es)
    => WatchInput -> Eff es (Either WatchError WatchReport)
watch input = runExceptT $ do
    numbers <- case input.numbers of
        [] -> sort . map (.number) <$> ExceptT (first OpenPullsUnlisted <$> listMyOpenPulls input.repository)
        -- A search lists each pull request once; a caller may type a
        -- number twice.
        given -> pure $ nub $ sort given
    began <- lift now
    let firstWindowStart = secondBefore $ addUTCTime (negate $ fromIntegral firstWindowHours * 3600) began
    loaded <- traverse (load firstWindowStart) numbers
    (ending, polledAt, polled) <- loop began loaded
    traverse_ (save polledAt . (.pull)) polled
    pure
        WatchReport
            { since = reportSince (map (.pull.windowStart) polled) input.since firstWindowStart
            , pulls = [newsOn one | one <- polled, not (null one.pull.held)]
            , ending
            }
  where
    -- A pull request before its first poll: its state file read, its
    -- window's start chosen.
    load firstWindowStart number = do
        let file = watchStateFile input.stateDir number
        saved <- fromMaybe emptyWatchState <$> ExceptT (first WatchStateUnusable <$> readState file watchStateCodec)
        let start = windowStart saved.since firstWindowStart input.since
        pure WatchedPull {number, file, windowStart = start, carried = saved, held = []}
    -- The pull request's news for the report: its number, the title the
    -- last poll read, every item held.
    newsOn one = PullNews {number = one.pull.number, title = one.title, items = one.pull.held}
    -- One poll of every watched pull request, then the next step: the
    -- report, or a wait and another poll with the items held and the
    -- states carried.
    loop began watchedPulls = do
        polledAt <- lift now
        polled <- traverse (poll polledAt) watchedPulls
        case input.mode of
            PollOnce -> pure (SinglePoll, polledAt, polled)
            WaitFor settings -> do
                let bound = fromMaybe input.boundSeconds settings.bound
                    freshItems = concatMap (.fresh) polled
                    facts =
                        WaitFacts
                            { bound
                            , interval = input.pollSeconds
                            , began
                            , polledAt
                            , woke = any (wakes settings.wake . (.event)) freshItems
                            , anyOpen = any ((== Just Open) . (.pull.carried.pullState)) polled
                            }
                case nextWatchStep facts of
                    ReportWoke -> pure (Woke, polledAt, polled)
                    ReportNothingOpen -> pure (NothingOpen, polledAt, polled)
                    ReportBound -> pure (BoundElapsed bound, polledAt, polled)
                    PollAfter duration -> lift (wait duration) >> loop began (map (.pull) polled)
    -- One poll of one pull request: the activity read, the news decided,
    -- the items held in time order, the state carried.
    poll polledAt watched = do
        activity <-
            ExceptT $
                first (\failure -> ActivityUnread ActivityUnreadData {number = watched.number, failure})
                    <$> getActivity input.repository watched.number watched.windowStart
        let facts = PollFacts {number = watched.number, activity, polledAt, windowStart = watched.windowStart}
            (freshNews, carried) = newsOf input.bots watched.carried facts
            held = mergedItems watched.held freshNews.items
        pure
            Polled
                { pull =
                    WatchedPull
                        { number = watched.number
                        , file = watched.file
                        , windowStart = watched.windowStart
                        , carried
                        , held
                        }
                , title = freshNews.title
                , fresh = freshNews.items
                }
    -- The state file written whole, its since the whole second before
    -- the last poll's start.
    save polledAt watched =
        ExceptT $
            first WatchStateUnusable
                <$> writeState watched.file watchStateCodec (withSince (secondBefore polledAt) watched.carried)
