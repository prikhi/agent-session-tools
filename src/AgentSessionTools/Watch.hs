{- | @agent-session-tools watch@: what changed on the watched pull
requests since each one's last poll, each item reported once, with a
bounded wait that ends on the kind of news asked for. The command over
the effects; its decisions are pure: the window's start
("AgentSessionTools.Watch.Internal.Window"), the news
("AgentSessionTools.Watch.Internal.News") and the wait's next step
("AgentSessionTools.Watch.Internal.Wake"). Under a wait, a read that
fails for a reason that may pass is read again at the next poll. The
types are
"AgentSessionTools.Watch.Types", the state file
"AgentSessionTools.Watch.State".
-}
module AgentSessionTools.Watch
    ( WatchInput (..)
    , watch
    ) where

import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT (..), runExceptT, throwE)
import Data.Bifunctor (first)
import Data.Foldable (traverse_)
import Data.List (nub, sort)
import Data.List.NonEmpty (NonEmpty (..), nonEmpty)
import Data.Maybe (fromMaybe, isJust)
import Data.Text (Text)
import Data.Time (UTCTime, addUTCTime)
import Effectful (Eff, (:>))

import AgentSessionTools.Clock (Clock, now, wait)
import AgentSessionTools.Files (Files)
import AgentSessionTools.GitHub.Effect.Activity (Activity, getActivity)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, listMyOpenPulls)
import AgentSessionTools.GitHub.Failure (ApiFailure, transientFailure)
import AgentSessionTools.GitHub.Pull (PullState (..), PullSummary (..))
import AgentSessionTools.GitHub.Types (Login, PullNumber, Repository, Seconds)
import AgentSessionTools.Log
    ( AfterFailedRead (..)
    , Log
    , LogEvent (..)
    , WaitReadFailedData (..)
    , WaitedRead (..)
    , logEvent
    )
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
-- start, the state carried from poll to poll, the items held, its last
-- read that answered and the failure of the last poll's read.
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
    , lastRead :: Maybe LastRead
    -- ^ The last poll whose read of it answered; 'Nothing' before one
    -- has.
    , failedRead :: Maybe ApiFailure
    -- ^ Why the last poll's read failed, a failure that may pass, under a
    -- wait ('transientFailure'); 'Nothing' when that read answered, and
    -- before the first poll.
    }


-- | A poll whose read of a pull request answered.
data LastRead = LastRead
    { polledAt :: UTCTime
    -- ^ When that poll started: the state file's next @since@ is the
    -- whole second before it.
    , title :: Text
    -- ^ The title that read gave.
    }


-- | One watched pull request after a poll.
data Polled = Polled
    { pull :: WatchedPull
    -- ^ The pull request with this poll's state carried and its items
    -- held, or, when its read failed, as before the poll with the
    -- failure.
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
-- ('nextWatchStep', timed from the end of the poll's reads) reports: an
-- item woke the wait under its rule (the report holds every item held
-- and the waking poll's), no watched pull request is open, or the bound
-- elapsed ('NotFinished', the held items reported). Under 'WaitFor' a
-- read that fails for a reason that may pass ('transientFailure') does
-- not end the run: the search is read again after the step's wait; a
-- pull request's read leaves it as it was before the poll and is read
-- again at the next poll, and the wait does not end as nothing open
-- while a read failed; each such failure is logged once, at the step
-- ('WaitReadFailed', with what followed), except the one that ends the
-- run: the bound reached with a read failed at that poll ends the run
-- with the first failed pull request's failure, in number order, nothing
-- printed or written, so the items held print at a later call. The
-- window does not advance within the run; the record of reported items,
-- not the window, stops a repeat. Every state file of a pull request
-- read in the run is written whole at the end, its @since@ the whole
-- second before the start of the last poll that read it
-- ('secondBefore'), each write logged; a pull request no poll read keeps
-- its file as it was; a write that fails ends the run as
-- 'WatchStateUnusable', the files before it written and the rest as they
-- were. A read that fails, and is not read again, ends the run as
-- 'OpenPullsUnlisted', 'ActivityUnread' or, for a state file,
-- 'WatchStateUnusable', nothing written.
watch
    :: (Activity :> es, Pulls :> es, Files :> es, Log :> es, Clock :> es)
    => WatchInput -> Eff es (Either WatchError WatchReport)
watch input = runExceptT $ do
    began <- lift now
    numbers <- case input.numbers of
        [] -> sort . map (.number) <$> search began
        -- A search lists each pull request once; a caller may type a
        -- number twice.
        given -> pure $ nub $ sort given
    let firstWindowStart = secondBefore $ addUTCTime (negate $ fromIntegral firstWindowHours * 3600) began
    loaded <- traverse (load firstWindowStart) numbers
    (ending, polled) <- loop began loaded
    traverse_ save polled
    pure
        WatchReport
            { since = reportSince (map (.windowStart) polled) input.since firstWindowStart
            , pulls =
                -- A pull request holds items only after a read that
                -- answered, which is its last read.
                [ PullNews {number = one.number, title = answered.title, items = one.held}
                | one <- polled
                , not (null one.held)
                , Just answered <- [one.lastRead]
                ]
            , ending
            }
  where
    -- The wait's settings, under 'WaitFor' alone.
    waitSettings = case input.mode of
        WaitFor settings -> Just settings
        PollOnce -> Nothing
    -- The wait's bound: the call's, else the profile's.
    boundOf settings = fromMaybe input.boundSeconds settings.bound
    -- The search for the open pull requests; under a wait, a failure that
    -- may pass is read again after the step's wait, until the bound, when
    -- it ends the run.
    search began = do
        listed <- lift $ listMyOpenPulls input.repository
        case listed of
            Right found -> pure found
            Left failure -> do
                searchedAt <- lift now
                case searchStep began searchedAt failure of
                    Just (PollAfter duration) -> do
                        lift $ logEvent $ waitReadFailed OpenPullsSearch failure ReadAgainAtNextPoll
                        lift $ wait duration
                        search began
                    _ -> throwE $ OpenPullsUnlisted failure
    -- The wait's step after a failed search, under a wait and for a
    -- failure that may pass, else none: no pull request has been read, so
    -- nothing woke the wait and none is known open, and the step is a
    -- wait and the search again, or, at the bound, the failure
    -- ('ReportFailedRead'), the two steps a failed read with nothing open
    -- can take.
    searchStep :: UTCTime -> UTCTime -> ApiFailure -> Maybe (WatchNext ApiFailure)
    searchStep began steppedAt failure = do
        settings <- waitSettings
        if transientFailure failure
            then
                Just $
                    nextWatchStep
                        WaitFacts
                            { bound = boundOf settings
                            , interval = input.pollSeconds
                            , began
                            , steppedAt
                            , woke = False
                            , anyOpen = False
                            , failedRead = Just failure
                            }
            else Nothing
    -- A pull request before its first poll: its state file read, its
    -- window's start chosen.
    load firstWindowStart number = do
        let file = watchStateFile input.stateDir number
        saved <- fromMaybe emptyWatchState <$> ExceptT (first WatchStateUnusable <$> readState file watchStateCodec)
        let start = windowStart saved.since firstWindowStart input.since
        pure
            WatchedPull
                { number
                , file
                , windowStart = start
                , carried = saved
                , held = []
                , lastRead = Nothing
                , failedRead = Nothing
                }
    -- One poll of every watched pull request, then the next step, timed
    -- from the end of the poll's reads: the report, or a wait and another
    -- poll with the items held and the states carried; each failed read
    -- logged once with what followed, but the one that ends the run.
    loop began watchedPulls = do
        polledAt <- lift now
        polled <- traverse (poll polledAt) watchedPulls
        let pulls = map (.pull) polled
            failedReads =
                [ActivityUnreadData {number = one.number, failure} | one <- pulls, Just failure <- [one.failedRead]]
            logFailed afterwards = traverse_ (\failed -> lift $ logEvent $ pullReadFailed failed afterwards)
        case waitSettings of
            Nothing -> pure (SinglePoll, pulls)
            Just settings -> do
                steppedAt <- lift now
                let bound = boundOf settings
                    freshItems = concatMap (.fresh) polled
                    facts =
                        WaitFacts
                            { bound
                            , interval = input.pollSeconds
                            , began
                            , steppedAt
                            , woke = any (wakes settings.wake . (.event)) freshItems
                            , anyOpen = any ((== Just Open) . (.carried.pullState)) pulls
                            , failedRead = nonEmpty failedReads
                            }
                case nextWatchStep facts of
                    ReportWoke -> logFailed WaitEndedFirst failedReads >> pure (Woke, pulls)
                    ReportNothingOpen -> logFailed WaitEndedFirst failedReads >> pure (NothingOpen, pulls)
                    ReportFailedRead (firstFailed :| laterFailed) -> do
                        logFailed WaitEndedFirst laterFailed
                        throwE $ ActivityUnread firstFailed
                    ReportBound -> logFailed WaitEndedFirst failedReads >> pure (BoundElapsed bound, pulls)
                    PollAfter duration -> do
                        logFailed ReadAgainAtNextPoll failedReads
                        lift $ wait duration
                        loop began pulls
    -- The log's record of a pull request's failed read.
    pullReadFailed failed = waitReadFailed (PullActivityRead failed.number) failed.failure
    -- The log's record of a failed read under the wait.
    waitReadFailed reading failure afterwards = WaitReadFailed WaitReadFailedData {reading, failure, afterwards}
    -- One poll of one pull request: the activity read, the news decided,
    -- the items held in time order, the state carried; under a wait, a
    -- read that failed for a reason that may pass leaves the pull request
    -- as it was, with the failure.
    poll polledAt watched = do
        answered <- lift $ getActivity input.repository watched.number watched.windowStart
        case answered of
            Right activity -> do
                let facts = PollFacts {number = watched.number, activity, polledAt, windowStart = watched.windowStart}
                    (freshNews, carried) = newsOf input.bots watched.carried facts
                pure
                    Polled
                        { pull =
                            WatchedPull
                                { number = watched.number
                                , file = watched.file
                                , windowStart = watched.windowStart
                                , carried
                                , held = mergedItems watched.held freshNews.items
                                , lastRead = Just LastRead {polledAt, title = freshNews.title}
                                , failedRead = Nothing
                                }
                        , fresh = freshNews.items
                        }
            Left failure
                | isJust waitSettings && transientFailure failure ->
                    pure
                        Polled
                            { pull =
                                WatchedPull
                                    { number = watched.number
                                    , file = watched.file
                                    , windowStart = watched.windowStart
                                    , carried = watched.carried
                                    , held = watched.held
                                    , lastRead = watched.lastRead
                                    , failedRead = Just failure
                                    }
                            , fresh = []
                            }
                | otherwise -> throwE $ ActivityUnread ActivityUnreadData {number = watched.number, failure}
    -- The state file written whole, its since the whole second before
    -- the start of the last poll that read it; a pull request no poll
    -- read keeps its file.
    save watched = case watched.lastRead of
        Just answered ->
            ExceptT $
                first WatchStateUnusable
                    <$> writeState
                        watched.file
                        watchStateCodec
                        (withSince (secondBefore answered.polledAt) watched.carried)
        Nothing -> pure ()
