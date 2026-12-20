{-# LANGUAGE TypeFamilies #-}

{- | Writing to workflow runs: a job re-run, the one write the tool makes
to GitHub Actions, kept apart from the reads, so a command that only
reads cannot post. Two interpreters: GitHub's, and the one @--dry-run@
installs, which posts nothing and answers as a landed post would;
'runRunWritesFor' picks one by the mode. The path is a function beside
the interpreter; the requests the operation makes are a constant beside
it.
-}
module AgentSessionTools.GitHub.Effect.RunWrites
    ( RunWrites (..)
    , rerunJob
    , runRunWritesFor
    , runRunWritesGitHub
    , runRunWritesDryRun
    , rerunJobRequests
    , jobRerunPath
    ) where

import Data.Aeson (object)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)

import AgentSessionTools.Clock (Clock)
import AgentSessionTools.GitHub.Checks (JobId)
import AgentSessionTools.GitHub.Effect.Runs (jobSegments)
import AgentSessionTools.GitHub.Failure (ApiFailure)
import AgentSessionTools.GitHub.Internal.Http (Client, postEmpty)
import AgentSessionTools.GitHub.Types (ApiPath, Repository, apiPath)
import AgentSessionTools.GitHub.Write (WriteMode (..))
import AgentSessionTools.Log (Log)


-- | The workflow run writes.
data RunWrites :: Effect where
    -- | Re-run a job, and the jobs that depend on it, in its run.
    RerunJob :: Repository -> JobId -> RunWrites m (Either ApiFailure ())


type instance DispatchOf RunWrites = Dynamic


-- | Re-run the job and its dependent jobs in its run ("Re-run a job
-- from a workflow run": "Re-run a job and its dependent jobs in a
-- workflow run."); the run's attempt rises by one and every job of the
-- attempt gets a new id under the same run and name. An 'ApiFailure'
-- when GitHub refused or could not take the post.
rerunJob :: (RunWrites :> es) => Repository -> JobId -> Eff es (Either ApiFailure ())
rerunJob repository jobId = send $ RerunJob repository jobId


-- | The interpreter the mode picks: GitHub's under 'Post', the one that
-- posts nothing under 'DryRun'.
runRunWritesFor
    :: (IOE :> es, Log :> es, Clock :> es) => WriteMode -> Client -> Eff (RunWrites : es) a -> Eff es a
runRunWritesFor = \case
    Post -> runRunWritesGitHub
    DryRun -> const runRunWritesDryRun


-- | Post to GitHub: @POST .../actions/jobs/{job_id}/rerun@ with an empty
-- object as the body (its one field, @enable_debug_logging@, left at its
-- default); the reply is a 201 with no body, so 'postEmpty'.
runRunWritesGitHub :: (IOE :> es, Log :> es, Clock :> es) => Client -> Eff (RunWrites : es) a -> Eff es a
runRunWritesGitHub client = interpret_ $ \case
    RerunJob repository jobId -> postEmpty client (jobRerunPath repository jobId) (object [])


-- | Post nothing and answer @Right ()@, as a landed post's reply would:
-- the interpreter @--dry-run@ installs, so the command runs its
-- pre-checks and its report, which carries the request it would have
-- posted, with nothing sent.
runRunWritesDryRun :: Eff (RunWrites : es) a -> Eff es a
runRunWritesDryRun = interpret_ $ \case
    RerunJob _ _ -> pure $ Right ()


-- | The requests one 'rerunJob' makes.
rerunJobRequests :: Int
rerunJobRequests = 1


-- | @repos/{owner}/{repo}/actions/jobs/{job_id}/rerun@.
jobRerunPath :: Repository -> JobId -> ApiPath
jobRerunPath repository jobId = apiPath $ jobSegments repository jobId <> ["rerun"]
