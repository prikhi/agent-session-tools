{- | A workflow run and its jobs as the REST Actions API shows them: a
job with its steps and the machine that ran it ('Job', 'Step', 'Runner'),
a run with its attempt and its workflow ('WorkflowRun'), and a job's log
as lines ('JobLog'). The ids, names and progress they share with the
rollup are "AgentSessionTools.GitHub.Checks"'s, so 'CheckRunProgress'
carries a status or a conclusion, from whichever API sent it. The
runner, which a report carries and a state file holds, encodes to and
decodes from JSON through aeson's generic encoding; the rest are read
and judged, never stored. A field the tool does not read is not
decoded (the rule of "AgentSessionTools.GitHub.Internal.Wire").
-}
module AgentSessionTools.GitHub.Runs
    ( Job (..)
    , Step (..)
    , Runner (..)
    , WorkflowRun (..)
    , JobLog (..)
    ) where

import Data.Aeson (FromJSON, ToJSON)
import Data.Text (Text)
import GHC.Generics (Generic)

import AgentSessionTools.GitHub.Checks (CheckRunProgress, JobId, JobName, RunAttempt, RunId, StepName, WorkflowId)


-- | One job of a workflow run (@GET /repos/{owner}/{repo}/actions/jobs/{job_id}@,
-- "Get a job for a workflow run").
data Job = Job
    { jobId :: JobId
    -- ^ The job's id; a re-run gives the job a new one.
    , name :: JobName
    -- ^ The job's name, the same text as its check's on the rollup.
    , runId :: RunId
    -- ^ The run the job belongs to.
    , attempt :: RunAttempt
    -- ^ The run's attempt the job ran in.
    , progress :: CheckRunProgress
    -- ^ How far the job got: its status, and its conclusion once
    -- completed.
    , steps :: [Step]
    -- ^ Its steps as the API lists them, in order; none for a job no
    -- machine took (skipped, or cancelled before a runner took it).
    , runner :: Runner
    -- ^ The machine that ran it, and the labels it asked for.
    }
    deriving stock (Eq, Show)


-- | One step of a job.
data Step = Step
    { name :: StepName
    -- ^ The step's name as the workflow spells it.
    , progress :: CheckRunProgress
    -- ^ How far the step got: the check run's enum, shared, since a
    -- step's @status@ and @conclusion@ take the same values (the module
    -- header).
    }
    deriving stock (Eq, Show)


-- | The machine a job ran on, from the jobs API.
data Runner = Runner
    { name :: Maybe Text
    -- ^ The runner's name (@runner_name@); 'Nothing' while no machine
    -- took the job (skipped, or cancelled before a runner took it).
    , labels :: [Text]
    -- ^ The labels the job asked for (@labels@), present whether or not
    -- a machine took it.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Runner


instance FromJSON Runner


-- | One workflow run (@GET /repos/{owner}/{repo}/actions/runs/{run_id}@,
-- "Get a workflow run"): the latest attempt's facts.
data WorkflowRun = WorkflowRun
    { runId :: RunId
    -- ^ The run's id; a re-run keeps it.
    , attempt :: RunAttempt
    -- ^ The latest attempt (@run_attempt@).
    , workflowId :: WorkflowId
    -- ^ The workflow the run is of (@workflow_id@).
    , progress :: CheckRunProgress
    -- ^ How far the latest attempt got.
    }
    deriving stock (Eq, Show)


-- | A job's log as GitHub serves it: every line whole, its timestamp
-- included, the byte order mark the file opens with dropped.
newtype JobLog = JobLog {lines :: [Text]}
    deriving stock (Eq, Show)
