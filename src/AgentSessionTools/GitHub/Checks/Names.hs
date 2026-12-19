{- | The names and ids of a check and of the workflow job and run behind
it: a check's name on the rollup and a job's name in the jobs API, the
same text each way ('checkNameOf', 'jobNameOf'); a job's, a run's and a
workflow's database ids, a run's attempt and a step's name. Each is a
wrapper over GitHub's own value, encoding to and from JSON as its
content where a report or a state file carries it;
"AgentSessionTools.GitHub.Checks" re-exports them beside the check's
enums and the tool's bucket.
-}
module AgentSessionTools.GitHub.Checks.Names
    ( CheckName (..)
    , JobName (..)
    , checkNameOf
    , jobNameOf
    , JobId (..)
    , RunId (..)
    , RunAttempt (..)
    , WorkflowId (..)
    , StepName (..)
    ) where

import Data.Aeson (FromJSON, ToJSON)
import Data.Text (Text)


-- | A check's name as the rollup shows it (@build (ubuntu-latest)@).
newtype CheckName = CheckName {unCheckName :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON, FromJSON)


-- | A workflow job's name as the jobs API shows it; the same text as its
-- check's name, since a check run of a workflow job is named after the
-- job ('checkNameOf', 'jobNameOf').
newtype JobName = JobName {unJobName :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON, FromJSON)


-- | A job's name as the name of the check run it stands behind: the
-- same text. From @JobName "build"@ it is @CheckName "build"@.
checkNameOf :: JobName -> CheckName
checkNameOf job = CheckName job.unJobName


-- | A check's name as the job name an agent types for it (the @JOB@
-- argument): the same text. From @CheckName "build"@ it is
-- @JobName "build"@.
jobNameOf :: CheckName -> JobName
jobNameOf check = JobName check.unCheckName


-- | A job's database id; a re-run gives the job a new one.
newtype JobId = JobId {unJobId :: Int}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON, FromJSON)


-- | A workflow run's database id; a re-run keeps it.
newtype RunId = RunId {unRunId :: Int}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON, FromJSON)


-- | A workflow run's attempt; each re-run (GitHub's word) raises it.
newtype RunAttempt = RunAttempt {unRunAttempt :: Int}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON, FromJSON)


-- | A workflow's database id (@workflow_id@ on a run): the same for every
-- run of the workflow, so it names the workflow's runs on another
-- branch.
newtype WorkflowId = WorkflowId {unWorkflowId :: Int}
    deriving stock (Eq, Ord, Show)


-- | A step's name inside a job.
newtype StepName = StepName {unStepName :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON, FromJSON)
