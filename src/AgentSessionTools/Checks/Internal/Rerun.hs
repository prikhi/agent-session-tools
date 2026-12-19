{- | What @checks rerun@ decides from what it reads: the job behind the
rollup entry of the name, a duplicated name resolved by the saved
classifications ('rollupJob'); whether the rerun is allowed, over the
run as read now, the classification saved for the job and whether a
rerun is recorded ('rerunDecision', the five refusals in order); and the
poll's next step after the post ('nextRerunPoll'). Pure; the reads, the
post and the poll are in "AgentSessionTools.Checks".
-}
module AgentSessionTools.Checks.Internal.Rerun
    ( rollupJob
    , RerunFacts (..)
    , rerunDecision
    , RerunPollNext (..)
    , nextRerunPoll
    ) where

import Data.List (maximumBy)
import Data.Maybe (mapMaybe)
import Data.Ord (comparing)
import Data.Time (NominalDiffTime, UTCTime, diffUTCTime)

import AgentSessionTools.Checks.Failure
    ( AlreadyRerunData (..)
    , AttemptMovedData (..)
    , RerunError (..)
    , RerunRefusal (..)
    , forbiddenOf
    )
import AgentSessionTools.Checks.State (SavedClassification (..))
import AgentSessionTools.Checks.Types (Classified (..), rerunPollBound, rerunPollSeconds)
import AgentSessionTools.GitHub.Activity (Check (..))
import AgentSessionTools.GitHub.Checks (CheckRunProgress (..), JobId, JobName, JobRef (..), checkNameOf, jobBehind)
import AgentSessionTools.GitHub.Runs (WorkflowRun (..))
import AgentSessionTools.GitHub.Types (Seconds (..))


-- | The job behind the rollup entry of the name: a name on no entry is
-- 'RerunJobNotOnRollup', a name whose entries have no job behind them is
-- 'RerunNoJobBehind', a 'RerunError' each. One entry with a job is the
-- one, classified or not ('rerunDecision' then refuses an unclassified
-- one in its order). Several entries of the name (a matrix name shared
-- across runs) are told apart by the classifications saved: the entry
-- whose run carries a saved classification of the name; none means
-- 'NotClassified', a 'RerunRefusal'; several, the one classified last.
-- From a rollup with one entry @build@ behind job 5 of run 1, the
-- reference to that job; from two entries @build@ of runs 1 and 2 with
-- run 2's classified, run 2's job.
rollupJob :: JobName -> [SavedClassification] -> [Check] -> Either RerunError (Either RerunRefusal JobRef)
rollupJob job saved checks
    | null named = Left $ RerunJobNotOnRollup job
    | otherwise = case behind of
        [] -> Left $ RerunNoJobBehind asCheck
        [one] -> Right $ Right one
        several -> Right $ case classifiedAmong several of
            [] -> Left $ NotClassified job
            candidates -> Right $ snd $ maximumBy (comparing fst) candidates
  where
    asCheck = checkNameOf job
    named = filter ((== asCheck) . (.name)) checks
    behind = mapMaybe (jobBehind . (.facts)) named
    -- Each reference whose run carries a saved classification of the
    -- name, with the time it was saved.
    classifiedAmong references =
        [ (classification.at, reference)
        | reference <- references
        , classification <- saved
        , classification.evidence.job.runId == reference.runId
        , classification.evidence.jobName == job
        ]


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


-- | The job to post a rerun for, or the 'RerunRefusal' why not, the
-- first clause that fits winning: the run is still in progress; no
-- classification is saved; the run's attempt is not the classified one;
-- a rerun is recorded for the run and the job name; the class forbids
-- one. From a completed run at attempt 1, a classification at attempt 1
-- whose class is 'Flaky' and no rerun recorded, the job's id.
rerunDecision :: RerunFacts -> Either RerunRefusal JobId
rerunDecision facts = case (facts.run.progress, facts.saved) of
    (NotCompleted _, _) -> Left $ RunStillInProgress facts.run.runId
    (CompletedWith _, Nothing) -> Left $ NotClassified facts.jobName
    (CompletedWith _, Just evidence)
        | evidence.job.attempt /= facts.run.attempt ->
            Left $
                AttemptMoved AttemptMovedData {attemptClassified = evidence.job.attempt, current = facts.run.attempt}
        | facts.recorded -> Left $ AlreadyRerun AlreadyRerunData {runId = facts.run.runId, jobName = facts.jobName}
        | Just forbidden <- forbiddenOf evidence.redClass -> Left $ ClassForbids forbidden
        | otherwise -> Right evidence.job.jobId


-- | What the poll does after a read of the run that shows the attempt
-- unmoved; a moved attempt ends the poll in the caller.
data RerunPollNext
    = -- | Print the report: the bound elapsed.
      ReportRerun
    | -- | Wait this long and read the run again: the poll interval, or
      -- what is left to the bound when that is shorter.
      PollRunAfter NominalDiffTime
    deriving stock (Eq, Show)


-- | The poll's next step while the attempt has not moved: before the
-- bound, wait the interval or the time left to it, whichever is
-- shorter, then read again; at the bound, report. From a poll begun at
-- 08:00:00 and now 08:00:25 the step is to poll after 5 s; at 08:00:30
-- it is to report.
nextRerunPoll :: UTCTime -> UTCTime -> RerunPollNext
nextRerunPoll began now
    | remaining > 0 = PollRunAfter $ min (fromIntegral rerunPollSeconds.unSeconds) remaining
    | otherwise = ReportRerun
  where
    remaining = fromIntegral rerunPollBound.unSeconds - diffUTCTime now began
