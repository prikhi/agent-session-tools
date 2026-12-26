{- | What @watch --wait@ decides: whether an item ends the wait under the
rule asked for ('wakes', with the all-pass rule 'allPassing'), and the
wait's next step after a poll ('nextWatchStep': from what the wait
knows, 'WaitFacts', one step of 'WatchNext'), with the wait before the
next poll ('untilNextPoll', from the wait's clock, 'WaitClock'). Pure.
-}
module AgentSessionTools.Watch.Internal.Wake
    ( wakes
    , allPassing
    , WaitClock (..)
    , WaitFacts (..)
    , WatchNext (..)
    , nextWatchStep
    , untilNextPoll
    ) where

import Data.List.NonEmpty (NonEmpty)
import Data.Time (NominalDiffTime, UTCTime, diffUTCTime)

import Data.Map.Strict qualified as Map

import AgentSessionTools.GitHub.Checks (allPass)
import AgentSessionTools.GitHub.Types (MergeableState (..), ReviewState (..), Seconds (..))
import AgentSessionTools.Watch.Types
    ( ActivityUnreadData
    , CheckSummary (..)
    , NewsEvent (..)
    , ReviewNews (..)
    , WakeRule (..)
    )


-- | Whether an item ends a wait under the rule. Under 'EveryEvent' every
-- item does. Under 'DecisionsOnly' these do, and nothing else: a review
-- approving or requesting changes; the required checks all passing
-- ('allPassing') or any newly red; the mergeable value turning
-- @CONFLICTING@; the pull request behind its base; a close; a merge.
-- From 'DecisionsOnly' and a review that approved, true; and a new
-- comment, false.
wakes :: WakeRule -> NewsEvent -> Bool
wakes rule event = case rule of
    EveryEvent -> True
    DecisionsOnly -> case event of
        Reviewed review -> review.state `elem` [ReviewApproved, ReviewChangesRequested]
        ChecksChanged summary -> allPassing summary || not (null summary.newlyRed)
        MergeableChanged Conflicting -> True
        MergeableChanged Mergeable -> False
        -- Never news: 'AgentSessionTools.Watch.Internal.News.mergeableNews'
        -- drops UNKNOWN; the constructor is matched for the sum's sake.
        MergeableChanged MergeableUnknown -> False
        PullBehind _ -> True
        PullClosed _ -> True
        PullMerged _ -> True
        PullReopened _ -> False
        CommentAdded _ -> False
        CommentEdited _ -> False
        LineCommented _ -> False
        ThreadChanged _ -> False
        HeadMoved _ -> False


-- | Whether a summary's required checks all pass, as @checks status@
-- reads green: the one rule 'allPass' over the buckets the summary
-- counts (a bucket with no check is absent, so the keys are the buckets
-- of the checks). From one passed and one skipped, true; from one passed
-- and one pending, false; from no required check, false.
allPassing :: CheckSummary -> Bool
allPassing summary = allPass $ Map.keys summary.byBucket


-- | The wait's clock at a step: its bound, its poll interval, when it
-- began and when the step is decided, from which the wait before the
-- next poll is read ('untilNextPoll').
data WaitClock = WaitClock
    { bound :: Seconds
    -- ^ The wait's bound.
    , interval :: Seconds
    -- ^ The poll interval, the profile's @poll-seconds@.
    , began :: UTCTime
    -- ^ When the wait began.
    , steppedAt :: UTCTime
    -- ^ When the step is decided: the end of the step's reads, so the
    -- reads' own time counts toward the bound.
    }
    deriving stock (Eq, Show)


-- | What the watch's wait knows after a poll, from which its next step
-- is decided.
data WaitFacts = WaitFacts
    { clock :: WaitClock
    -- ^ The wait's clock at this step.
    , woke :: Bool
    -- ^ Whether an item of this poll wakes the wait under its rule.
    , anyOpen :: Bool
    -- ^ Whether any watched pull request's last known state is open:
    -- what this poll read, or, for one whose read failed, what an
    -- earlier read or its saved state left.
    , failedRead :: Maybe (NonEmpty ActivityUnreadData)
    -- ^ The reads of this poll that failed for a reason that may pass
    -- ('AgentSessionTools.GitHub.Failure.transientFailure'), in number
    -- order, whose state is not known; 'Nothing' when every read
    -- answered.
    }
    deriving stock (Eq, Show)


-- | What the watch's wait does after a poll (the gate's wait has its
-- own step sum, 'AgentSessionTools.Gate.Internal.Wait.WaitNext').
data WatchNext
    = -- | Report: an item of this poll woke the wait.
      ReportWoke
    | -- | Report: no watched pull request is open, so no item could wake
      -- the wait.
      ReportNothingOpen
    | -- | End with the failure: the bound has elapsed with a read of this
      -- poll failed, so the state the bound's report would save was not
      -- read.
      ReportFailedRead (NonEmpty ActivityUnreadData)
    | -- | Report: the bound has elapsed.
      ReportBound
    | -- | Wait this long and poll again: the poll interval, or what is
      -- left to the bound when that is shorter.
      PollAfter NominalDiffTime
    deriving stock (Eq, Show)


-- | The watch's wait's next step after a poll, the first clause that
-- fits winning: an item that woke the wait reports; nothing open, with
-- no read failed (a failed read is never taken for a close), reports;
-- else, while time is left to the bound ('untilNextPoll'), poll again
-- after the wait it gives, a failed read among them read again then;
-- with no time left, a read failed ends with the failure, and none
-- reports on the bound, as @gate wait --bound@ does
-- ('AgentSessionTools.Gate.Internal.Wait.nextWaitStep'). From a bound of
-- 180 s and an interval of 60 s, a wait begun at 09:00:00 and a step at
-- 09:02:00 that woke nothing with a pull request open, the step is to
-- poll after 60 s; a step at 09:02:01, after 59 s; a step at 09:03:00,
-- to report on the bound, or, with a read failed at that poll, to end
-- with its failure.
nextWatchStep :: WaitFacts -> WatchNext
nextWatchStep facts = case (facts.failedRead, untilNextPoll facts.clock) of
    _ | facts.woke -> ReportWoke
    (Nothing, _) | not facts.anyOpen -> ReportNothingOpen
    (_, Just duration) -> PollAfter duration
    (Just failure, Nothing) -> ReportFailedRead failure
    (Nothing, Nothing) -> ReportBound


-- | The wait before the next poll: the interval, or what is left to the
-- bound from the wait's start when that is shorter, so the last poll
-- falls at the bound; 'Nothing' once the step's time is at or past the
-- bound. The one rule the step ('nextWatchStep') and the search read
-- again after a failure follow. From a bound of 180 s and an interval of
-- 60 s, a wait begun at 09:00:00: a step at 09:02:01 waits 59 s, one at
-- 09:03:00 none.
untilNextPoll :: WaitClock -> Maybe NominalDiffTime
untilNextPoll clock
    | remaining <= 0 = Nothing
    | otherwise = Just $ min (fromIntegral clock.interval.unSeconds) remaining
  where
    remaining = fromIntegral clock.bound.unSeconds - diffUTCTime clock.steppedAt clock.began
