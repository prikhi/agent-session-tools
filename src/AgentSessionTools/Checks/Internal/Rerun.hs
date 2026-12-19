{- | What @checks rerun@ decides from what it reads: the job behind the
rollup entry of the name, a duplicated name resolved by the state's
saved classifications and recorded reruns ('rollupJob'); whether the
rerun is allowed, over the run as read now, the classification saved for
the job and whether a rerun is recorded ('rerunDecision', the five
refusals in order); and the poll's next step after the post
('nextRerunPoll'). Pure; the shared reads are in
"AgentSessionTools.Checks.Internal.Read", and the command in
"AgentSessionTools.Checks" calls them, then the post and the poll.
-}
module AgentSessionTools.Checks.Internal.Rerun
    ( rollupJob
    , RerunFacts (..)
    , rerunDecision
    , RerunPollNext (..)
    , nextRerunPoll
    ) where

import Data.List.NonEmpty (NonEmpty, nonEmpty)
import Data.Maybe (fromMaybe, mapMaybe)
import Data.Ord (Down (..))
import Data.Time (NominalDiffTime, UTCTime, diffUTCTime)

import Data.List.NonEmpty qualified as NE

import AgentSessionTools.Checks.Failure
    ( AlreadyRerunData (..)
    , AttemptMovedData (..)
    , RerunError (..)
    , RerunRefusal (..)
    , forbiddenOf
    )
import AgentSessionTools.Checks.State (ChecksState (..), SavedClassification (..), rerunRecorded)
import AgentSessionTools.Checks.Types (Classified (..), rerunPollBound, rerunPollSeconds)
import AgentSessionTools.GitHub.Activity (Check (..))
import AgentSessionTools.GitHub.Checks (CheckRunProgress (..), JobId, JobName, JobRef (..), checkNameOf, jobBehind)
import AgentSessionTools.GitHub.Runs (WorkflowRun (..))
import AgentSessionTools.GitHub.Types (Seconds (..))


-- | The job behind the rollup entry of the name: a name on no entry is
-- 'RerunJobNotOnRollup', a name whose entries have no job behind them is
-- 'RerunNoJobBehind', a 'RerunError' each. One entry with a job is the
-- one, classified or not ('rerunDecision' then refuses an unclassified
-- one in its order). Several entries of the name (a job name two runs
-- on the rollup both carry) are told apart by the state: the candidates
-- are the entries whose run carries a saved classification of the name;
-- none means 'NotClassified', a 'RerunRefusal'. A candidate whose rerun
-- is recorded already is passed over while another remains, so a second
-- call reaches the other run; when every candidate is recorded they all
-- stay, and 'rerunDecision' then refuses the pick as 'AlreadyRerun' in
-- its order. The pick is the candidate classified last ('at');
-- classifications saved at one time (one @classify@ call over the
-- duplicated name saves every entry at the command's start) tie, and
-- the tie goes to the rollup's order, the first entry first. From a
-- rollup with one entry @build@ behind job 5 of run 1, the reference to
-- that job; from two entries @build@ of runs 1 and 2, both classified at
-- 09:00 and run 1's rerun recorded, run 2's job.
rollupJob :: JobName -> ChecksState -> [Check] -> Either RerunError (Either RerunRefusal JobRef)
rollupJob job state checks
    | null named = Left $ RerunJobNotOnRollup job
    | otherwise = case behind of
        [] -> Left $ RerunNoJobBehind asCheck
        [one] -> Right $ Right one
        several -> Right $ case nonEmpty $ classifiedAmong several of
            Nothing -> Left $ NotClassified job
            Just candidates -> Right $ snd $ newest $ preferUnrecorded candidates
  where
    asCheck = checkNameOf job
    named = filter ((== asCheck) . (.name)) checks
    behind = mapMaybe (jobBehind . (.facts)) named
    -- Each reference whose run carries a saved classification of the
    -- name (a 'SavedClassification', its 'Classified' under 'evidence'),
    -- with the time it was saved, in the rollup's order.
    classifiedAmong references =
        [ (classification.at, reference)
        | reference <- references
        , classification <- state.classifications
        , classification.evidence.job.runId == reference.runId
        , classification.evidence.jobName == job
        ]
    -- The candidates with no rerun recorded, or every candidate when
    -- each has one.
    preferUnrecorded :: NonEmpty (UTCTime, JobRef) -> NonEmpty (UTCTime, JobRef)
    preferUnrecorded candidates =
        fromMaybe candidates $ nonEmpty $ NE.filter (\(_, reference) -> not $ recorded reference) candidates
    recorded reference = rerunRecorded reference.runId job state
    -- The candidate saved last; the sort is stable, so a tie keeps the
    -- rollup's order and the first entry wins.
    newest :: NonEmpty (UTCTime, JobRef) -> (UTCTime, JobRef)
    newest = NE.head . NE.sortWith (Down . fst)


-- | What the rerun decision rests on.
data RerunFacts = RerunFacts
    { run :: WorkflowRun
    -- ^ The job's run as read now.
    , jobName :: JobName
    -- ^ The job's name.
    , saved :: Maybe Classified
    -- ^ The classification saved for the run and the job name, if any.
    , recorded :: Bool
    -- ^ Whether a rerun is already recorded for the run and the job name.
    }
    deriving stock (Eq, Show)


-- | The job to post a rerun for, or the 'RerunRefusal' why not: the
-- refusals tried in the order 'RerunRefusal' lists them, the first
-- clause that fits winning; a class forbids one through 'forbiddenOf'.
-- From a completed run at attempt 1, a classification at attempt 1
-- whose class is 'Flaky' and no rerun recorded, the job's id.
rerunDecision :: RerunFacts -> Either RerunRefusal JobId
rerunDecision facts = case (facts.run.progress, facts.saved) of
    (NotCompleted _, _) -> Left $ RunStillInProgress facts.run.runId
    (CompletedWith _, Nothing) -> Left $ NotClassified facts.jobName
    (CompletedWith _, Just classified)
        | classified.job.attempt /= facts.run.attempt ->
            Left $
                AttemptMoved
                    AttemptMovedData {classifiedAttempt = classified.job.attempt, currentAttempt = facts.run.attempt}
        | facts.recorded -> Left $ AlreadyRerun AlreadyRerunData {runId = facts.run.runId, jobName = facts.jobName}
        | Just forbidden <- forbiddenOf classified.redClass -> Left $ ClassForbids forbidden
        | otherwise -> Right classified.job.jobId


-- | What the poll does after a read of the run that shows the attempt
-- unmoved; a moved attempt ends the poll in the caller.
data RerunPollNext
    = -- | Print the report: the bound ('rerunPollBound') elapsed.
      ReportRerun
    | -- | Wait this long and read the run again: the poll interval
      -- ('rerunPollSeconds'), or what is left to the bound when that is
      -- shorter.
      PollRunAfter NominalDiffTime
    deriving stock (Eq, Show)


-- | The poll's next step while the attempt has not moved: before the
-- bound ('rerunPollBound'), wait the interval ('rerunPollSeconds') or
-- the time left to the bound, whichever is shorter, then read again; at
-- the bound, report. From a poll begun at 08:00:00 and now 08:00:25 the
-- step is to poll after 5 s; at 08:00:30 it is to report.
nextRerunPoll :: UTCTime -> UTCTime -> RerunPollNext
nextRerunPoll began now
    | remaining > 0 = PollRunAfter $ min (fromIntegral rerunPollSeconds.unSeconds) remaining
    | otherwise = ReportRerun
  where
    remaining = fromIntegral rerunPollBound.unSeconds - diffUTCTime now began
