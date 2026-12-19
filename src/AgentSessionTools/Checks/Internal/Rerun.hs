{- | What @checks rerun@ decides from what it reads: whether the rerun is
allowed, over the run as read now, the classification saved for the job
and the reruns recorded ('rerunDecision', the five refusals in order);
and the poll's next step after the post ('nextRerunPoll'), with the
poll's interval and bound as named constants. Pure; the reads, the post
and the poll are in "AgentSessionTools.Checks".
-}
module AgentSessionTools.Checks.Internal.Rerun
    ( RerunFacts (..)
    , rerunDecision
    , forbiddenOf
    , RerunPollNext (..)
    , nextRerunPoll
    , rerunPollSeconds
    , rerunPollBound
    ) where

import Data.Time (NominalDiffTime, UTCTime, diffUTCTime)

import AgentSessionTools.Checks.Failure
    ( AlreadyRerunData (..)
    , AttemptMovedData (..)
    , ForbiddenClass (..)
    , RerunRefusal (..)
    )
import AgentSessionTools.Checks.Types (Classified (..), RedClass (..), RerunRecord (..))
import AgentSessionTools.GitHub.Checks (CheckRunProgress (..), JobId, JobName, JobRef (..))
import AgentSessionTools.GitHub.Runs (WorkflowRun (..))
import AgentSessionTools.GitHub.Types (Seconds (..))


-- | What the rerun decision rests on.
data RerunFacts = RerunFacts
    { run :: WorkflowRun
    -- ^ The job's run as read now.
    , jobName :: JobName
    -- ^ The job's name.
    , saved :: Maybe Classified
    -- ^ The classification saved for the run and the job name, if any.
    , reruns :: [RerunRecord]
    -- ^ Every rerun recorded for the pull request.
    }
    deriving stock (Eq, Show)


-- | The job to post a rerun for, or why not, the first clause that fits
-- winning: the run is still in progress; no classification is saved;
-- the run's attempt is not the classified one; a rerun is recorded for
-- the run and the job name; the class forbids one. From a completed run
-- at attempt 1, a classification at attempt 1 whose class is 'Flaky'
-- and no rerun recorded, the job's id.
rerunDecision :: RerunFacts -> Either RerunRefusal JobId
rerunDecision facts = case (facts.run.progress, facts.saved) of
    (NotCompleted _, _) -> Left $ RunStillInProgress facts.run.runId
    (CompletedWith _, Nothing) -> Left $ NotClassified facts.jobName
    (CompletedWith _, Just evidence)
        | evidence.job.attempt /= facts.run.attempt ->
            Left $ AttemptMoved AttemptMovedData {classified = evidence.job.attempt, current = facts.run.attempt}
        | recorded -> Left $ AlreadyRerun AlreadyRerunData {runId = facts.run.runId, jobName = facts.jobName}
        | Just forbidden <- forbiddenOf evidence.redClass -> Left $ ClassForbids forbidden
        | otherwise -> Right evidence.job.jobId
  where
    recorded = any (\record -> record.runId == facts.run.runId && record.jobName == facts.jobName) facts.reruns


-- | Why a class forbids a rerun, if it does: the change's own red is
-- fixed, a red base is waited for, an undecided class is classified
-- again; a stopped, runner-failed, setup or flaky job may be rerun.
forbiddenOf :: RedClass -> Maybe ForbiddenClass
forbiddenOf = \case
    Ours -> Just ForbidsOurs
    BaseRed -> Just ForbidsBaseRed
    Undecided missing -> Just $ ForbidsUndecided missing
    Stopped -> Nothing
    RunnerFailed -> Nothing
    Setup -> Nothing
    Flaky -> Nothing


-- | What the poll does after a read of the run.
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


-- | How long between polls of the run's attempt after a rerun: 5 s, a
-- sixth of the bound, so the poll sees the attempt move within a few
-- seconds of GitHub registering it and asks GitHub at most six times.
rerunPollSeconds :: Seconds
rerunPollSeconds = Seconds 5


-- | How long a rerun waits for the run's attempt to move: 30 s, the
-- design's figure; GitHub registers a rerun within seconds, so an
-- attempt still unmoved after this is read back as differing from the
-- plan rather than waited on.
rerunPollBound :: Seconds
rerunPollBound = Seconds 30
