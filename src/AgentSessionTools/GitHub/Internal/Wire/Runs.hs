{- | Decoders from the REST Actions API's JSON into "AgentSessionTools.GitHub.Runs":
a job with its steps, a run, the page objects a run's jobs and a
workflow's runs come in, and a job's log from its bytes. The fixtures under
@test/fixtures/github/@ (@job-*.json@, @run*.json@, @workflow-runs.json@,
@job-log-*.txt@) are synthetic replies in the captured shape with neutral
values. A status or conclusion the tool does not know fails by name; a
job or step completed with no conclusion is refused at decoding, as a
rollup's check run is; a field the tool does not read is not decoded.
-}
module AgentSessionTools.GitHub.Internal.Wire.Runs
    ( decodeJob
    , decodeWorkflowRun
    , decodeRunJobsPage
    , decodeWorkflowRunsPage
    , decodeJobLog
    ) where

import Data.Aeson (Object, Value, withObject, (.:), (.:?))
import Data.Aeson.Types (Parser)
import Data.Foldable (toList)
import Data.Maybe (fromMaybe)

import Data.Aeson qualified as Aeson
import Data.ByteString.Lazy qualified as LBS
import Data.Text qualified as T

import AgentSessionTools.GitHub.Checks
    ( CheckRunProgress
    , JobId (..)
    , JobName (..)
    , RunAttempt (..)
    , RunId (..)
    , StepName (..)
    , WorkflowId (..)
    , parseCheckConclusionRest
    , parseCheckStatusRest
    )
import AgentSessionTools.GitHub.Internal.Wire (vendorValue)
import AgentSessionTools.GitHub.Internal.Wire.Activity (progressOf)
import AgentSessionTools.GitHub.Runs (Job (..), JobLog (..), Runner (..), Step (..), WorkflowRun (..))
import AgentSessionTools.Text (decodeLenient)


-- | A job object ("Get a job for a workflow run"): its id, name, run and
-- attempt, its progress from @status@ and @conclusion@ in REST's
-- spelling, its steps in order, and the runner (@runner_name@ null while
-- no machine took the job) with the job's @labels@. From a job whose
-- @status@ is @completed@ and @conclusion@ @failure@ the progress is
-- @CompletedWith ConclusionFailure@.
decodeJob :: Value -> Parser Job
decodeJob = withObject "job" $ \job -> do
    jobId <- JobId <$> job .: "id"
    name <- JobName <$> job .: "name"
    runId <- RunId <$> job .: "run_id"
    attempt <- RunAttempt <$> job .: "run_attempt"
    progress <- progressFields job
    steps <- job .: "steps" >>= Aeson.withArray "steps" (traverse decodeStep . toList)
    runnerName <- job .:? "runner_name"
    labels <- job .: "labels"
    let runner = Runner {name = runnerName, labels}
    pure Job {jobId, name, runId, attempt, progress, steps, runner}


-- | A step of a job: its name and its progress from @status@ and
-- @conclusion@ in REST's spelling. From
-- @{"name": "Build", "status": "completed", "conclusion": "skipped", "number": 5}@
-- the step is @Build@ at @CompletedWith ConclusionSkipped@; the number
-- is not read.
decodeStep :: Value -> Parser Step
decodeStep = withObject "step" $ \step -> do
    name <- StepName <$> step .: "name"
    progress <- progressFields step
    pure Step {name, progress}


-- | A workflow run object ("Get a workflow run"): its id, the latest
-- attempt, the workflow's id, and its progress from @status@ and
-- @conclusion@ in REST's spelling. From
-- @{"id": 7, "run_attempt": 2, "workflow_id": 3, "status": "in_progress", "conclusion": null, ...}@
-- the run is 7 at attempt 2 of workflow 3, @NotCompleted CheckInProgress@.
decodeWorkflowRun :: Value -> Parser WorkflowRun
decodeWorkflowRun = withObject "workflow run" $ \run -> do
    runId <- RunId <$> run .: "id"
    attempt <- RunAttempt <$> run .: "run_attempt"
    workflowId <- WorkflowId <$> run .: "workflow_id"
    progress <- progressFields run
    pure WorkflowRun {runId, attempt, workflowId, progress}


-- | The page object a run's jobs come in ("List jobs for a workflow
-- run"): the jobs under @jobs@. Its @total_count@ is not read: it
-- follows the @filter@ asked for, and a listing's completeness is the
-- @Link@ header's to state. From @{"total_count": 2, "jobs": [a, b]}@
-- the jobs are @a@ and @b@ through 'decodeJob'.
decodeRunJobsPage :: Value -> Parser [Job]
decodeRunJobsPage =
    withObject "jobs page" $ \page -> page .: "jobs" >>= Aeson.withArray "jobs" (traverse decodeJob . toList)


-- | The page object a workflow's runs come in ("List workflow runs for a
-- workflow"): the runs under @workflow_runs@, newest first as GitHub
-- lists them. Its @total_count@ is not read: GitHub caps it (2500 was
-- read for two workflows whose runs number more), so it states nothing
-- the page does not. From @{"total_count": 2500, "workflow_runs": [a, b]}@
-- the runs are @a@ and @b@ through 'decodeWorkflowRun'.
decodeWorkflowRunsPage :: Value -> Parser [WorkflowRun]
decodeWorkflowRunsPage =
    withObject "runs page" $ \page ->
        page .: "workflow_runs" >>= Aeson.withArray "workflow_runs" (traverse decodeWorkflowRun . toList)


-- | A job's log from the bytes GitHub's storage serves: the UTF-8 byte
-- order mark it opens with dropped, an invalid byte read as U+FFFD, the
-- text split on the newline, a carriage return ending a line dropped
-- (the body rule of "AgentSessionTools.Threads.Render"), each line kept
-- whole with its timestamp. From the bytes @\\xEF\\xBB\\xBF2026-01-01T00:00:00.0000000Z a\\r\\nb\\n@
-- the lines are @2026-01-01T00:00:00.0000000Z a@ and @b@.
decodeJobLog :: LBS.ByteString -> JobLog
decodeJobLog bytes = JobLog {lines = map dropReturn $ T.lines $ decodeLenient $ LBS.toStrict $ withoutMark bytes}
  where
    withoutMark raw = fromMaybe raw $ LBS.stripPrefix byteOrderMark raw
    byteOrderMark = LBS.pack [0xEF, 0xBB, 0xBF]
    dropReturn line = fromMaybe line $ T.stripSuffix "\r" line


-- | An object's @status@ and nullable @conclusion@ in REST's spelling,
-- paired as a rollup's check run's are: completed with a conclusion,
-- else the status alone; the other pairings are refused by name. From
-- @"status": "completed", "conclusion": "failure"@ the progress is
-- @CompletedWith ConclusionFailure@; from @"status": "queued",
-- "conclusion": null@ it is @NotCompleted CheckQueued@.
progressFields :: Object -> Parser CheckRunProgress
progressFields object = do
    status <- object .: "status" >>= vendorValue "status" parseCheckStatusRest
    conclusion <- object .:? "conclusion" >>= traverse (vendorValue "conclusion" parseCheckConclusionRest)
    either fail pure $ progressOf status conclusion
