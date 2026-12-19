{- | @agent-session-tools watch@: what changed on the watched pull
requests since each one's last poll, each item reported once, with a
bounded wait that ends on the kind of news asked for. One command over
the effects: resolve the set (the numbers given, else the signed-in
user's open pull requests through the one search), read each pull
request's state file, poll each through the one activity read, decide
the news purely ('AgentSessionTools.Watch.Internal.News.newsOf'), then
print or hold ('AgentSessionTools.Watch.Internal.Wake'), and save every
state file whole at the end. The types are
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
import Data.List (nub, sort, sortOn)
import Data.Maybe (fromMaybe)
import Data.Time (UTCTime, addUTCTime)
import Effectful (Eff, (:>))

import AgentSessionTools.Clock (Clock, now, wait)
import AgentSessionTools.Files (Files)
import AgentSessionTools.GitHub.Effect.Activity (Activity, getActivity)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, listMyOpenPulls)
import AgentSessionTools.GitHub.Pull (PullSummary (..))
import AgentSessionTools.GitHub.Types (Login, PullNumber, Repository, Seconds)
import AgentSessionTools.Log (Log)
import AgentSessionTools.State (StateDir, readState, writeState)
import AgentSessionTools.Watch.Internal.News (PollFacts (..), newsOf)
import AgentSessionTools.Watch.Internal.Wake (WatchNext (..), nextWatchStep, wakes)
import AgentSessionTools.Watch.State (WatchState (..), emptyWatchState, watchStateCodec, watchStateFile, withSince)
import AgentSessionTools.Watch.Types
    ( News (..)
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
    -- ^ The pull requests to watch; none means the signed-in user's open
    -- pull requests of the repository, through the one search.
    , since :: Maybe UTCTime
    -- ^ @--since TIME@: every pull request's window starts here, instead
    -- of at its last poll's start.
    , wait :: WaitMode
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


-- | One watched pull request's course through a run: its file, its
-- window, the state carried from poll to poll and the items held.
data WatchedPull = WatchedPull
    { number :: PullNumber
    -- ^ The pull request's number.
    , file :: FilePath
    -- ^ Its state file.
    , window :: UTCTime
    -- ^ The window's start every poll of the run reads with: @--since@,
    -- else the saved last poll's start, else 'firstWindowHours' back from
    -- the run's first poll.
    , carried :: WatchState
    -- ^ The state as the last poll left it (as saved, before the first).
    , held :: Maybe PullNews
    -- ^ The title and every item held so far, once polled; 'Nothing'
    -- before the first poll.
    }


-- | The news on the watched pull requests, and how the run ended: the
-- set resolved, each pull request's state file read (a missing file is
-- the empty state), then the poll loop. Under 'PollOnce' one poll and
-- the report. Under 'WaitFor' a poll every 'pollSeconds' through the
-- clock until an item wakes the wait under its rule (the report holds
-- every item held and the waking poll's) or the bound elapses (the held
-- items, exit 4); the window does not advance within the run, and the
-- reported items, not the window, keep an item from printing twice.
-- Every state file is written whole at the end, its @since@ the last
-- poll's start. A 'WatchError' when a read failed (nothing written) or a
-- state file could not be used.
watch
    :: (Activity :> es, Pulls :> es, Files :> es, Log :> es, Clock :> es)
    => WatchInput -> Eff es (Either WatchError WatchReport)
watch input = runExceptT $ do
    numbers <- case input.numbers of
        [] -> sort . map (.number) <$> ExceptT (first WatchRead <$> listMyOpenPulls input.repository)
        given -> pure $ nub $ sort given
    began <- lift now
    let firstWindow = addUTCTime (negate $ fromIntegral firstWindowHours * 3600) began
    opened <- traverse (open firstWindow) numbers
    (ending, polledAt, courses) <- loop began opened
    traverse_ (save polledAt) courses
    pure
        WatchReport
            { since = fromMaybe (earliest firstWindow $ map (.window) courses) input.since
            , pulls = [news | course <- courses, Just news <- [course.held], not (null news.items)]
            , ending
            }
  where
    -- The course of a pull request before its first poll: its state file
    -- read, its window chosen.
    open firstWindow number = do
        let file = watchStateFile input.stateDir number
        saved <- fromMaybe emptyWatchState <$> ExceptT (first WatchStateUnusable <$> readState file watchStateCodec)
        pure
            WatchedPull
                { number
                , file
                , window = fromMaybe (fromMaybe firstWindow saved.since) input.since
                , carried = saved
                , held = Nothing
                }
    -- One poll of every course, then the next step: the report, or a
    -- wait and another poll with the items held and the states carried.
    loop began courses = do
        polledAt <- lift now
        polled <- traverse (poll polledAt) courses
        let fresh = concatMap snd polled
            next = map fst polled
        case input.wait of
            PollOnce -> pure (SinglePoll, polledAt, next)
            WaitFor settings -> do
                let bound = fromMaybe input.boundSeconds settings.bound
                    woke = any (wakes settings.wake . (.event)) fresh
                case nextWatchStep bound input.pollSeconds began polledAt woke of
                    ReportWoke -> pure (Woke, polledAt, next)
                    ReportBound -> pure (BoundElapsed bound, polledAt, next)
                    PollWatchAfter duration -> lift (wait duration) >> loop began next
    -- One poll of one course: the activity read, the news decided, the
    -- items held in time order, the state carried.
    poll polledAt course = do
        activity <- ExceptT $ first WatchRead <$> getActivity input.repository course.number course.window
        let facts = PollFacts {number = course.number, activity, polledAt, window = course.window}
            (fresh, carried) = newsOf input.bots facts course.carried
            before = maybe [] (.items) course.held
            items = sortOn (.seenAt) $ before <> fresh.items
            news = PullNews {number = fresh.number, title = fresh.title, items}
            watched =
                WatchedPull
                    { number = course.number
                    , file = course.file
                    , window = course.window
                    , carried
                    , held = Just news
                    }
        pure (watched, fresh.items)
    save polledAt course =
        ExceptT $
            first WatchStateUnusable
                <$> writeState course.file watchStateCodec (withSince polledAt course.carried)
    earliest fallback = \case
        [] -> fallback
        windows -> minimum windows
