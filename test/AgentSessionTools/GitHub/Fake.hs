{- | The in-memory interpreters of the GitHub effects, answered from the
'World' the way GitHub answers: a missing pull request is 'NotFound' at
the path the real interpreter would ask, the activity's comments are cut
at the window as the real interpreter cuts them, the conversation is
the held activity's comments, reviews and threads through the real
interpreter's own 'conversationOf', so the sort is one function, and the
head checks are the held activity's facts and checks. The runs fake
answers jobs, logs, runs and listings from the world's maps, a job or
run not held 'NotFound' at the real interpreter's path; the run writes
fake records the post and does to the held run what the world's
'RerunReply' says (raises its attempt, holds it, or loses the run).
Inside the GitHub fence, so the window cut
and the sort are reached as the real interpreter reaches them.
-}
module AgentSessionTools.GitHub.Fake
    ( runPullsFake
    , runActivityFake
    , runRunsFake
    , runRunWritesFake
    ) where

import Effectful (Eff)
import Effectful.Dispatch.Dynamic (interpret_)
import Effectful.State.Static.Local (modify)

import Data.Map.Strict qualified as Map

import AgentSessionTools.Fake
    ( FakeCall (..)
    , FakeState
    , ListedWorkflowRunsData (..)
    , RerunReply (..)
    , World (..)
    , answer
    )
import AgentSessionTools.GitHub.Activity (HeadChecks (..), PullActivity (..))
import AgentSessionTools.GitHub.Checks (RunAttempt (..))
import AgentSessionTools.GitHub.Effect.Activity (Activity (..))
import AgentSessionTools.GitHub.Effect.Pulls (Pulls (..), pullFilesPath, pullPath)
import AgentSessionTools.GitHub.Effect.RunWrites (RunWrites (..), jobRerunPath)
import AgentSessionTools.GitHub.Effect.Runs (Runs (..), jobLogsPath, jobPath, runJobsPath, runPath)
import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Internal.Http.Paging (WindowCut (..))
import AgentSessionTools.GitHub.Internal.Wire.Activity (cutAtWindow)
import AgentSessionTools.GitHub.Internal.Wire.Conversation (conversationOf)
import AgentSessionTools.GitHub.Pull (PullRequest (..))
import AgentSessionTools.GitHub.Runs (Job (..), WorkflowRun (..))
import AgentSessionTools.Profile (RecentRuns (..))


-- | Answer from the world.
runPullsFake :: (FakeState es) => Eff (Pulls : es) a -> Eff es a
runPullsFake = interpret_ $ \case
    GetPull repository number -> answer (GotPull number) $ \world ->
        case filter ((== number) . (.number)) (Map.findWithDefault [] repository world.pulls) of
            found : _ -> Right found
            [] -> Left $ NotFound $ pullPath repository number
    ListMyOpenPulls repository -> answer ListedMyOpenPulls $ \world ->
        Right $ Map.findWithDefault [] repository world.mine
    GetFiles repository number -> answer (GotFiles number) $ \world ->
        maybe (Left $ NotFound $ pullFilesPath repository number) Right $ Map.lookup (repository, number) world.pullFiles


-- | Answer from the world: the three reads answer from the one held
-- activity of the pull request (the next of its scripted reads when the
-- world holds one, else its held activity), the activity read alone
-- consuming a scripted read, the last repeating. The activity read cuts
-- the comments at the window; the conversation read answers the
-- comments, reviews and threads whole; the checks read answers the facts
-- and the checks. A pull request not held is 'NotFound' at the pull
-- request's path, as the real interpreter re-tags GitHub's @NOT_FOUND@.
runActivityFake :: (FakeState es) => Eff (Activity : es) a -> Eff es a
runActivityFake = interpret_ $ \case
    GetActivity repository number since -> do
        held <- answer (GotActivity number since) $ \world ->
            case activityFor (repository, number) world of
                Nothing -> Left $ NotFound $ pullPath repository number
                Just found -> Right found {comments = within $ cutAtWindow since found.comments}
        modify $ consumeRead (repository, number)
        pure held
    GetConversation repository number -> answer (GotConversation number) $ \world ->
        case activityFor (repository, number) world of
            Nothing -> Left $ NotFound $ pullPath repository number
            Just held -> Right $ conversationOf held.comments held.reviews held.reviewThreads
    GetChecks repository number -> answer (GotChecks number) $ \world ->
        case activityFor (repository, number) world of
            Nothing -> Left $ NotFound $ pullPath repository number
            Just held ->
                Right
                    HeadChecks
                        { headSha = held.headSha
                        , base = held.base
                        , mergeable = held.mergeable
                        , checks = held.checks
                        }
  where
    within = \case
        AllWithin kept -> kept
        ReadShort kept -> kept
    -- The next scripted read of the pull request, else its held activity.
    activityFor key world = case Map.lookup key world.activityReads of
        Just (next : _) -> Just next
        _ -> Map.lookup key world.activity
    -- One scripted read consumed; the last stays, so it repeats.
    consumeRead key world = world {activityReads = Map.adjust advance key world.activityReads}
    advance = \case
        _ : rest@(_ : _) -> rest
        lastRead -> lastRead


-- | Answer from the world's maps: a job, a run or a run's job list not
-- held is 'NotFound' at the path the real interpreter would ask; a job
-- held with no log answers 'Nothing', as the storage's 404 does; a
-- workflow with no runs held on the branch answers none, as GitHub's
-- empty page does, the newest first and at most the recent runs asked
-- for.
runRunsFake :: (FakeState es) => Eff (Runs : es) a -> Eff es a
runRunsFake = interpret_ $ \case
    GetJob repository jobId -> answer (GotJob jobId) $ \world ->
        maybe (Left $ NotFound $ jobPath repository jobId) Right $ Map.lookup (repository, jobId) world.jobs
    GetJobLog repository jobId -> answer (GotJobLog jobId) $ \world ->
        case Map.lookup (repository, jobId) world.jobs of
            Nothing -> Left $ NotFound $ jobLogsPath repository jobId
            Just _ -> Right $ Map.lookup (repository, jobId) world.jobLogs
    GetRun repository runId -> answer (GotRun runId) $ \world ->
        maybe (Left $ NotFound $ runPath repository runId) Right $ Map.lookup (repository, runId) world.runs
    ListRunJobs repository runId -> answer (ListedRunJobs runId) $ \world ->
        maybe (Left $ NotFound $ runJobsPath repository runId) Right $ Map.lookup (repository, runId) world.runJobs
    ListWorkflowRuns repository workflowId branch recentRuns ->
        answer (ListedWorkflowRuns ListedWorkflowRunsData {workflowId, branch}) $ \world ->
            Right $
                take recentRuns.unRecentRuns $
                    Map.findWithDefault [] (repository, workflowId, branch) world.workflowRuns


-- | Record the post and answer as GitHub's 201 does; then the held run
-- of the job (found through the held job) follows the world's
-- 'RerunReply': its attempt raised by one, so a poll after the post sees
-- it move; held still; or removed, so the poll's read fails. A job not
-- held is 'NotFound' at the rerun path.
runRunWritesFake :: (FakeState es) => Eff (RunWrites : es) a -> Eff es a
runRunWritesFake = interpret_ $ \case
    RerunJob repository jobId -> do
        posted <- answer (PostedRerun jobId) $ \world ->
            maybe (Left $ NotFound $ jobRerunPath repository jobId) (Right . (.runId)) $
                Map.lookup (repository, jobId) world.jobs
        case posted of
            Left failure -> pure $ Left failure
            Right runId -> do
                modify $ \world -> case world.rerunReply of
                    RaisesAttempt -> world {runs = Map.adjust raise (repository, runId) world.runs}
                    HoldsAttempt -> world
                    LosesRun -> world {runs = Map.delete (repository, runId) world.runs}
                pure $ Right ()
  where
    raise run =
        WorkflowRun
            { runId = run.runId
            , attempt = RunAttempt $ run.attempt.unRunAttempt + 1
            , workflowId = run.workflowId
            , progress = run.progress
            }
