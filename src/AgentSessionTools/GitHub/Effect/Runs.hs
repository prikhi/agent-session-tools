{-# LANGUAGE TypeFamilies #-}

{- | Reading workflow runs and their jobs: one job by id, its log (a
redirect to GitHub's storage, which answers nothing for a job no machine
took), one run by id, a run's latest jobs (paged), and the newest
completed runs of a workflow on a branch (one page, bounded). A function
whose effects include 'Runs' and no write effect can only read them. The
paths are functions beside the interpreter; the requests each operation
makes are a constant beside it, which the parity test checks against the
fixture server's count.
-}
module AgentSessionTools.GitHub.Effect.Runs
    ( Runs (..)
    , getJob
    , getJobLog
    , getRun
    , listRunJobs
    , listWorkflowRuns
    , runRunsGitHub

      -- * Requests per operation
    , getJobRequests
    , getJobLogRequests
    , getRunRequests
    , listRunJobsRequests
    , listWorkflowRunsRequests

      -- * Paths
    , jobPath
    , jobLogsPath
    , runPath
    , runJobsPath
    , workflowRunsPath
    ) where

import Data.Aeson.Types (parseEither)
import Data.Bifunctor (first)
import Data.Text (Text)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)

import Data.Aeson qualified as Aeson
import Data.Text qualified as T

import AgentSessionTools.Clock (Clock)
import AgentSessionTools.GitHub.Checks (JobId (..), RunId (..), WorkflowId (..))
import AgentSessionTools.GitHub.Failure (ApiFailure)
import AgentSessionTools.GitHub.Internal.Http (Client, getOne, getPagesWith, getRedirectedBody, pageSize)
import AgentSessionTools.GitHub.Internal.Wire.Runs
    ( decodeJob
    , decodeJobLog
    , decodeRunJobsPage
    , decodeWorkflowRun
    , decodeWorkflowRunsPage
    )
import AgentSessionTools.GitHub.Runs (Job, JobLog, WorkflowRun)
import AgentSessionTools.GitHub.Types (ApiPath, Branch (unBranch), Repository, apiPath, repositorySegments)
import AgentSessionTools.Log (Log)
import AgentSessionTools.Text (showText)


-- | The workflow run reads.
data Runs :: Effect where
    -- | One job by id.
    GetJob :: Repository -> JobId -> Runs m (Either ApiFailure Job)
    -- | A job's log; 'Nothing' for a job no machine took.
    GetJobLog :: Repository -> JobId -> Runs m (Either ApiFailure (Maybe JobLog))
    -- | One run by id, as its latest attempt stands.
    GetRun :: Repository -> RunId -> Runs m (Either ApiFailure WorkflowRun)
    -- | A run's jobs of its latest attempt.
    ListRunJobs :: Repository -> RunId -> Runs m (Either ApiFailure [Job])
    -- | The newest completed runs of a workflow on a branch, at most this
    -- many, pushes alone.
    ListWorkflowRuns :: Repository -> WorkflowId -> Branch -> Int -> Runs m (Either ApiFailure [WorkflowRun])


type instance DispatchOf Runs = Dynamic


-- | One job by id: its steps, its runner and its run's attempt.
getJob :: (Runs :> es) => Repository -> JobId -> Eff es (Either ApiFailure Job)
getJob repository jobId = send $ GetJob repository jobId


-- | A job's log, whole: 'Nothing' for a job no machine took (skipped, or
-- cancelled before a runner took it), whose storage holds nothing.
getJobLog :: (Runs :> es) => Repository -> JobId -> Eff es (Either ApiFailure (Maybe JobLog))
getJobLog repository jobId = send $ GetJobLog repository jobId


-- | One run by id, as its latest attempt stands.
getRun :: (Runs :> es) => Repository -> RunId -> Eff es (Either ApiFailure WorkflowRun)
getRun repository runId = send $ GetRun repository runId


-- | A run's jobs of its latest attempt, in GitHub's order.
listRunJobs :: (Runs :> es) => Repository -> RunId -> Eff es (Either ApiFailure [Job])
listRunJobs repository runId = send $ ListRunJobs repository runId


-- | The newest completed runs of the workflow on the branch, pushes
-- alone (pull request runs left out), newest first, at most this many.
listWorkflowRuns
    :: (Runs :> es) => Repository -> WorkflowId -> Branch -> Int -> Eff es (Either ApiFailure [WorkflowRun])
listWorkflowRuns repository workflowId branch newest = send $ ListWorkflowRuns repository workflowId branch newest


-- | Answer from GitHub. The job and the run are one object each. The
-- log is a redirect to GitHub's storage ("Download job logs for a
-- workflow run": "Gets a redirect URL to download a plain text file of
-- logs"), read through 'getRedirectedBody': the 302 is the one counted
-- request, the download leaves the API host with no token, and the
-- storage's 404 (a job no machine took) is 'Nothing'. A run's jobs are
-- paged by the @Link@ header under @filter=latest@ ("List jobs for a
-- workflow run"). A workflow's runs are one page of at most the count
-- asked for, @status=completed@, @exclude_pull_requests=true@, on the
-- branch, newest first ("List workflow runs for a workflow"): a bounded
-- read, not a listing walked to its end, so no count is checked.
runRunsGitHub :: (IOE :> es, Log :> es, Clock :> es) => Client -> Eff (Runs : es) a -> Eff es a
runRunsGitHub client = interpret_ $ \case
    GetJob repository jobId -> getOne client (jobPath repository jobId) [] decodeJob
    GetJobLog repository jobId -> fmap (fmap decodeJobLog) <$> getRedirectedBody client (jobLogsPath repository jobId)
    GetRun repository runId -> getOne client (runPath repository runId) [] decodeWorkflowRun
    ListRunJobs repository runId ->
        fmap concat <$> getPagesWith client (runJobsPath repository runId) [("filter", "latest")] decodeJobs id
    ListWorkflowRuns repository workflowId branch newest ->
        getOne
            client
            (workflowRunsPath repository workflowId)
            [ ("branch", branch.unBranch)
            , ("status", "completed")
            , ("exclude_pull_requests", "true")
            , ("per_page", showText newest)
            ]
            decodeWorkflowRunsPage
  where
    decodeJobs body = first T.pack $ Aeson.eitherDecode body >>= parseEither decodeRunJobsPage


-- | The requests one 'getJob' makes.
getJobRequests :: Int
getJobRequests = 1


-- | The requests one 'getJobLog' makes: the 302 from the API. The
-- download of the body from GitHub's storage is not an API request: it
-- leaves the API host and moves no rate-limit counter (read 2026-12-18:
-- @x-ratelimit-used@ rose by one across the 302 and not across the
-- download).
getJobLogRequests :: Int
getJobLogRequests = 1


-- | The requests one 'getRun' makes.
getRunRequests :: Int
getRunRequests = 1


-- | The requests one 'listRunJobs' makes for a run with this many jobs:
-- one per page of 'pageSize', at least one.
listRunJobsRequests :: Int -> Int
listRunJobsRequests jobs = max 1 $ (jobs + pageSize - 1) `div` pageSize


-- | The requests one 'listWorkflowRuns' makes: one page.
listWorkflowRunsRequests :: Int
listWorkflowRunsRequests = 1


-- | @repos/<owner>/<name>/actions/jobs/<id>@.
jobPath :: Repository -> JobId -> ApiPath
jobPath repository jobId = apiPath $ jobSegments repository jobId


-- | @repos/<owner>/<name>/actions/jobs/<id>/logs@.
jobLogsPath :: Repository -> JobId -> ApiPath
jobLogsPath repository jobId = apiPath $ jobSegments repository jobId <> ["logs"]


-- | The segments of a job's path: @repos/<owner>/<name>/actions/jobs/<id>@.
jobSegments :: Repository -> JobId -> [Text]
jobSegments repository jobId = repositorySegments repository <> ["actions", "jobs", showText jobId.unJobId]


-- | @repos/<owner>/<name>/actions/runs/<id>@.
runPath :: Repository -> RunId -> ApiPath
runPath repository runId = apiPath $ runSegments repository runId


-- | @repos/<owner>/<name>/actions/runs/<id>/jobs@.
runJobsPath :: Repository -> RunId -> ApiPath
runJobsPath repository runId = apiPath $ runSegments repository runId <> ["jobs"]


-- | The segments of a run's path: @repos/<owner>/<name>/actions/runs/<id>@.
runSegments :: Repository -> RunId -> [Text]
runSegments repository runId = repositorySegments repository <> ["actions", "runs", showText runId.unRunId]


-- | @repos/<owner>/<name>/actions/workflows/<id>/runs@.
workflowRunsPath :: Repository -> WorkflowId -> ApiPath
workflowRunsPath repository workflowId =
    apiPath $ repositorySegments repository <> ["actions", "workflows", workflowText workflowId, "runs"]


-- | A workflow id as a path segment.
workflowText :: WorkflowId -> Text
workflowText workflowId = showText workflowId.unWorkflowId
