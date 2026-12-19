{- | What @watch --wait@ decides: whether an item ends the wait under the
rule asked for ('wakes'), and the wait's next step after a poll
('nextWatchStep'). Pure; the poll loop in "AgentSessionTools.Watch" calls
them.
-}
module AgentSessionTools.Watch.Internal.Wake
    ( wakes
    , WatchNext (..)
    , nextWatchStep
    ) where

import Data.Time (NominalDiffTime, UTCTime, diffUTCTime)

import Data.Map.Strict qualified as Map

import AgentSessionTools.GitHub.Checks (Bucket (..))
import AgentSessionTools.GitHub.Types (MergeableState (..), ReviewState (..), Seconds (..))
import AgentSessionTools.Watch.Types (CheckSummary (..), NewsEvent (..), ReviewNews (..), WakeRule (..))


-- | Whether an item ends a wait under the rule: under 'EveryEvent' every
-- item does; under 'DecisionsOnly' a review approving or requesting
-- changes, the required checks all passing (at least one, every one in
-- 'Pass') or any red, the mergeable value turning @CONFLICTING@, a close
-- and a merge do, and nothing else. From 'DecisionsOnly' and a review
-- that approved, true; and a new comment, false.
wakes :: WakeRule -> NewsEvent -> Bool
wakes rule event = case rule of
    EveryEvent -> True
    DecisionsOnly -> case event of
        Reviewed review -> review.state `elem` [ReviewApproved, ReviewChangesRequested]
        ChecksChanged summary -> Map.keys summary.byBucket == [Pass] || not (null summary.red)
        MergeChanged Conflicting -> True
        MergeChanged Mergeable -> False
        MergeChanged MergeableUnknown -> False
        PullClosed _ -> True
        PullMerged _ -> True
        PullReopened _ -> False
        NewComment _ -> False
        CommentEdited _ -> False
        LineCommented _ -> False
        ThreadChanged _ -> False
        HeadMoved _ -> False


-- | What a wait does after a poll.
data WatchNext
    = -- | Print the report: an item of this poll woke the wait.
      ReportWoke
    | -- | Print the report: the bound would elapse before the next poll.
      ReportBound
    | -- | Wait this long and poll again: the poll interval.
      PollWatchAfter NominalDiffTime
    deriving stock (Eq, Show)


-- | The wait's next step after a poll, the first clause that fits
-- winning: an item that woke the wait reports; the time waited so far
-- (from the wait's start to this poll) plus one interval passing the
-- bound reports on the bound; else poll again after the interval. From a
-- bound of 180 s and a poll of 60 s, a wait begun at 09:00:00 and a poll
-- at 09:02:00 that woke nothing, the step is to poll after 60 s; at
-- 09:03:00 it is to report on the bound.
nextWatchStep :: Seconds -> Seconds -> UTCTime -> UTCTime -> Bool -> WatchNext
nextWatchStep bound poll began polledAt woke
    | woke = ReportWoke
    | diffUTCTime polledAt began + interval > fromIntegral bound.unSeconds = ReportBound
    | otherwise = PollWatchAfter interval
  where
    interval = fromIntegral poll.unSeconds
