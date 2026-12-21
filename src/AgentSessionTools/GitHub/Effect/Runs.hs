{-# LANGUAGE TypeFamilies #-}

{- | Reading workflow runs and their jobs: one job by id, its log (a
redirect to GitHub's storage, which answers nothing for a job no machine
took: skipped, or cancelled before a runner took it), one run by id, a
run's latest jobs (paged), and the newest completed runs of a workflow
on a branch (one page, bounded). A function whose effects include 'Runs'
and no write effect can only read them. The requests each operation
makes are a number beside the interpreter, for the paged job listing a
function of the jobs' count; the paths and a job's path segments
('jobSegments') are functions after them.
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
    , jobSegments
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
import AgentSessionTools.Profile (RecentRuns (..))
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
    -- | The newest completed runs of a workflow on a branch, at most the
    -- count given, pushes alone (pull request runs left out).
    ListWorkflowRuns :: Repository -> WorkflowId -> Branch -> RecentRuns -> Runs m (Either ApiFailure [WorkflowRun])


type instance DispatchOf Runs = Dynamic


-- | One job by id: its steps, its runner and its run's attempt; an
-- 'ApiFailure' when GitHub could not be read, 'NotFound' at the job's
-- path for a job GitHub does not have.
getJob :: (Runs :> es) => Repository -> JobId -> Eff es (Either ApiFailure Job)
getJob repository jobId = send $ GetJob repository jobId


-- | A job's log, whole: 'Nothing' for a job no machine took (skipped, or
-- cancelled before a runner took it), whose storage holds nothing; an
-- 'ApiFailure' when the API or the storage could not be read.
getJobLog :: (Runs :> es) => Repository -> JobId -> Eff es (Either ApiFailure (Maybe JobLog))
getJobLog repository jobId = send $ GetJobLog repository jobId


-- | One run by id, as its latest attempt stands; an 'ApiFailure' when
-- GitHub could not be read, 'NotFound' at the run's path for a run
-- GitHub does not have.
getRun :: (Runs :> es) => Repository -> RunId -> Eff es (Either ApiFailure WorkflowRun)
getRun repository runId = send $ GetRun repository runId


-- | A run's jobs of its latest attempt, in GitHub's order; an
-- 'ApiFailure' when GitHub could not be read.
listRunJobs :: (Runs :> es) => Repository -> RunId -> Eff es (Either ApiFailure [Job])
listRunJobs repository runId = send $ ListRunJobs repository runId


-- | The newest completed runs of the workflow on the branch, pushes
-- alone (pull request runs left out), newest first, at most the count
-- given; an 'ApiFailure' when GitHub could not be read.
listWorkflowRuns
    :: (Runs :> es) => Repository -> WorkflowId -> Branch -> RecentRuns -> Eff es (Either ApiFailure [WorkflowRun])
listWorkflowRuns repository workflowId branch recentRuns =
    send $ ListWorkflowRuns repository workflowId branch recentRuns


-- | Answer from GitHub. The job and the run are one object each. The
-- log is a redirect to GitHub's storage ("Download job logs for a
-- workflow run": "Gets a redirect URL to download a plain text file of
-- logs"), read through 'getRedirectedBody': the 302 is the one counted
-- request, the download leaves the API host with no token, and the
-- storage's 404 (a job no machine took) is 'Nothing'. A run's jobs are
-- paged by the @Link@ header under @filter=latest@ ("List jobs for a
-- workflow run"), each page object read from its bytes by @decodeJobs@
-- and its array taken whole as the page's entries. A workflow's runs
-- are one page of at most the count asked for, @status=completed@,
-- @exclude_pull_requests=true@, on the branch, newest first ("List
-- workflow runs for a workflow"): a bounded read, not a listing walked
-- to its end, so no page count is checked against a @last@ link.
runRunsGitHub :: (IOE :> es, Log :> es, Clock :> es) => Client -> Eff (Runs : es) a -> Eff es a
runRunsGitHub client = interpret_ $ \case
    GetJob repository jobId -> getOne client (jobPath repository jobId) [] decodeJob
    GetJobLog repository jobId -> decodeLog <$> getRedirectedBody client (jobLogsPath repository jobId)
    GetRun repository runId -> getOne client (runPath repository runId) [] decodeWorkflowRun
    ListRunJobs repository runId ->
        fmap concat <$> getPagesWith client (runJobsPath repository runId) [("filter", "latest")] decodeJobs entries
    ListWorkflowRuns repository workflowId branch recentRuns ->
        getOne
            client
            (workflowRunsPath repository workflowId)
            [ ("branch", branch.unBranch)
            , ("status", "completed")
            , ("exclude_pull_requests", "true")
            , ("per_page", showText recentRuns.unRecentRuns)
            ]
            decodeWorkflowRunsPage
  where
    -- A jobs page's bytes read as the jobs it holds.
    decodeJobs body = first T.pack $ Aeson.eitherDecode body >>= parseEither decodeRunJobsPage
    -- A decoded page is already its entries, so the projection is the
    -- identity.
    entries = id
    -- The log's bytes decoded under the failure and the Nothing of a
    -- storage that holds none.
    decodeLog = fmap (fmap decodeJobLog)


-- | The requests one 'getJob' makes.
getJobRequests :: Int
getJobRequests = 1


-- | The requests one 'getJobLog' makes: the 302 from the API. The
-- download of the body from GitHub's storage is not an API request: it
-- leaves the API host and moves no rate-limit counter (@x-ratelimit-used@
-- rose by one across the 302 and not across the download).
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


-- | @repos/{owner}/{repo}/actions/jobs/{job_id}@.
jobPath :: Repository -> JobId -> ApiPath
jobPath repository jobId = apiPath $ jobSegments repository jobId


-- | @repos/{owner}/{repo}/actions/jobs/{job_id}/logs@.
jobLogsPath :: Repository -> JobId -> ApiPath
jobLogsPath repository jobId = apiPath $ jobSegments repository jobId <> ["logs"]


-- | The segments of a job's path, @repos/{owner}/{repo}/actions/jobs/{job_id}@,
-- which the paths under a job extend.
jobSegments :: Repository -> JobId -> [Text]
jobSegments repository jobId = repositorySegments repository <> ["actions", "jobs", showText jobId.unJobId]


-- | @repos/{owner}/{repo}/actions/runs/{run_id}@.
runPath :: Repository -> RunId -> ApiPath
runPath repository runId = apiPath $ runSegments repository runId


-- | @repos/{owner}/{repo}/actions/runs/{run_id}/jobs@.
runJobsPath :: Repository -> RunId -> ApiPath
runJobsPath repository runId = apiPath $ runSegments repository runId <> ["jobs"]


-- | The segments of a run's path, @repos/{owner}/{repo}/actions/runs/{run_id}@,
-- which the paths under a run extend.
runSegments :: Repository -> RunId -> [Text]
runSegments repository runId = repositorySegments repository <> ["actions", "runs", showText runId.unRunId]


-- | @repos/{owner}/{repo}/actions/workflows/{workflow_id}/runs@.
workflowRunsPath :: Repository -> WorkflowId -> ApiPath
workflowRunsPath repository workflowId = apiPath $ workflowSegments repository workflowId <> ["runs"]


-- | The segments of a workflow's path,
-- @repos/{owner}/{repo}/actions/workflows/{workflow_id}@, which the
-- paths under a workflow extend.
workflowSegments :: Repository -> WorkflowId -> [Text]
workflowSegments repository workflowId =
    repositorySegments repository <> ["actions", "workflows", showText workflowId.unWorkflowId]
