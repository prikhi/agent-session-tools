{-# LANGUAGE TypeFamilies #-}

{- | Writing to workflow runs: a job re-run, the one write the tool makes
to GitHub Actions, apart from the reads so a command that only reads
cannot post. Three interpreters: GitHub's, the printing one @--dry-run@
installs (it prints the request as one stdout line and posts nothing),
and the suite's fake beside the other fakes. The path is a function
beside the interpreter; the requests the operation makes are a constant
beside it.
-}
module AgentSessionTools.GitHub.Effect.RunWrites
    ( RunWrites (..)
    , rerunJob
    , runRunWritesGitHub
    , runRunWritesPrinting
    , rerunJobRequests
    , jobRerunPath
    ) where

import Data.Aeson (object)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, liftIO, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)

import Data.Text.IO qualified as T

import AgentSessionTools.Clock (Clock)
import AgentSessionTools.GitHub.Checks (JobId)
import AgentSessionTools.GitHub.Effect.Runs (jobPath)
import AgentSessionTools.GitHub.Failure (ApiFailure)
import AgentSessionTools.GitHub.Internal.Http (Client, postEmpty)
import AgentSessionTools.GitHub.Types (ApiPath (segments), Repository, apiPath, renderApiPath)
import AgentSessionTools.Log (Log)


-- | The workflow run writes.
data RunWrites :: Effect where
    -- | Re-run a job, and the jobs that depend on it, in its run.
    RerunJob :: Repository -> JobId -> RunWrites m (Either ApiFailure ())


type instance DispatchOf RunWrites = Dynamic


-- | Re-run the job and its dependent jobs in its run ("Re-run a job
-- from a workflow run": "Re-run a job and its dependent jobs in a
-- workflow run."); the run's attempt rises by one and every job of the
-- attempt gets a new id under the same run and name.
rerunJob :: (RunWrites :> es) => Repository -> JobId -> Eff es (Either ApiFailure ())
rerunJob repository jobId = send $ RerunJob repository jobId


-- | Post to GitHub: @POST .../actions/jobs/{job_id}/rerun@ with an empty
-- object (the one body field, @enable_debug_logging@, left at its
-- default), through 'postEmpty', since the 201 carries no body.
runRunWritesGitHub :: (IOE :> es, Log :> es, Clock :> es) => Client -> Eff (RunWrites : es) a -> Eff es a
runRunWritesGitHub client = interpret_ $ \case
    RerunJob repository jobId -> postEmpty client (jobRerunPath repository jobId) (object [])


-- | Print the request instead of posting it, one stdout line:
-- @dry run: POST /repos/\<owner\>/\<name\>/actions/jobs/\<id\>/rerun (nothing posted)@;
-- the answer is @Right ()@, as a landed post's would be.
runRunWritesPrinting :: (IOE :> es) => Eff (RunWrites : es) a -> Eff es a
runRunWritesPrinting = interpret_ $ \case
    RerunJob repository jobId -> do
        liftIO $ T.putStrLn $ "dry run: POST " <> renderApiPath (jobRerunPath repository jobId) <> " (nothing posted)"
        pure $ Right ()


-- | The requests one 'rerunJob' makes.
rerunJobRequests :: Int
rerunJobRequests = 1


-- | @repos/<owner>/<name>/actions/jobs/<id>/rerun@.
jobRerunPath :: Repository -> JobId -> ApiPath
jobRerunPath repository jobId = apiPath $ job.segments <> ["rerun"]
  where
    job = jobPath repository jobId
