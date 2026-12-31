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
'RerunReply' says (raises its attempt, holds it, or loses the run). The
pull writes fake records each post and does to what the world holds
what GitHub would: an opened pull request joins the held ones, numbered
after them, its head's commit the pushed branch's (a head branch the
fake checkout's remote lacks is GitHub's own 422, 'Rejected'); a draft
readied by its node id, found among the search's summaries, is marked
ready (the mutation reporting what the world's 'readyAnswer' says); a
body replace puts the new body on the held one; a pull request read after a write
answers from the world's scripted reads when it has them, so a
read-back can differ. The read of a pull request for its merge answers
from the world's held 'pullsWithMerge' (a close-out: what @pr finish@ does
for a merged pull request). The issue reads answer from the
world's scripted reads when it has them, else its held issues; the
issue write records the post and puts the new body on the held issue.
Inside the GitHub fence, so the window cut and the sort are reached as
the real interpreter reaches them.
-}
module AgentSessionTools.GitHub.Fake
    ( runPullsFake
    , runPullWritesFake
    , runActivityFake
    , runRunsFake
    , runRunWritesFake
    , runIssuesFake
    , runIssueWritesFake
    ) where

import Data.Foldable (traverse_)
import Data.Text (Text)
import Effectful (Eff)
import Effectful.Dispatch.Dynamic (interpret_)
import Effectful.State.Static.Local (get, modify)
import GHC.Records (HasField)

import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Build (codedError, rejectedWrite)
import AgentSessionTools.Fake
    ( FakeCall (..)
    , FakeCheckout (..)
    , FakeState
    , GotActivityData (..)
    , ListedOpenPullsFromHeadData (..)
    , ListedWorkflowRunsData (..)
    , RerunReply (..)
    , World (..)
    , answer
    )
import AgentSessionTools.GitHub.Activity (HeadChecks (..), PullActivity (..))
import AgentSessionTools.GitHub.Checks (RunAttempt (..))
import AgentSessionTools.GitHub.Effect.Activity (Activity (..))
import AgentSessionTools.GitHub.Effect.IssueWrites (IssueWrites (..))
import AgentSessionTools.GitHub.Effect.Issues (Issues (..), issuePath)
import AgentSessionTools.GitHub.Effect.PullWrites (PullWrites (..))
import AgentSessionTools.GitHub.Effect.Pulls (Pulls (..), pullFilesPath, pullPath, pullsPath)
import AgentSessionTools.GitHub.Effect.RunWrites (RunWrites (..), jobRerunPath)
import AgentSessionTools.GitHub.Effect.Runs (Runs (..), jobLogsPath, jobPath, runJobsPath, runPath)
import AgentSessionTools.GitHub.Failure (ApiFailure (..), RejectedCode (..), RejectedError (..))
import AgentSessionTools.GitHub.Internal.Http.Paging (WindowCut (..))
import AgentSessionTools.GitHub.Internal.Wire.Activity (cutAtWindow)
import AgentSessionTools.GitHub.Internal.Wire.Conversation (conversationOf)
import AgentSessionTools.GitHub.Issue (Issue (..))
import AgentSessionTools.GitHub.Pull
    ( NewPull (..)
    , PullHead (..)
    , PullRequest (..)
    , PullState (..)
    , PullSummary (..)
    , Title (..)
    )
import AgentSessionTools.GitHub.Runs (Job (..), WorkflowRun (..))
import AgentSessionTools.GitHub.Types
    ( MergeableState (..)
    , PullNumber (..)
    , Readiness (..)
    , Url (..)
    , graphqlPath
    , renderRepository
    )
import AgentSessionTools.GitHub.Write (WriteAnswer (..))
import AgentSessionTools.Profile (RecentRuns (..))


-- | Answer from the world: one pull request from the next of its
-- scripted reads when the world holds one (a read that answers consuming
-- it, the last repeating), else the held record.
runPullsFake :: (FakeState es) => Eff (Pulls : es) a -> Eff es a
runPullsFake = interpret_ $ \case
    GetPull repository number -> do
        held <- answer (GotPull number) $ \world ->
            case Map.lookup (repository, number) world.pullReads of
                Just (next : _) -> Right next
                _ -> case filter ((== number) . (.number)) (Map.findWithDefault [] repository world.pulls) of
                    found : _ -> Right found
                    [] -> Left $ NotFound $ pullPath repository number
        -- A read that failed answered nothing, so the script waits for
        -- the next read.
        traverse_ (\_ -> modify $ \world -> world {pullReads = Map.adjust advance (repository, number) world.pullReads}) held
        pure held
    GetPullWithMerge repository number -> answer (GotPullWithMerge number) $ \world ->
        maybe (Left $ NotFound $ pullPath repository number) Right $
            Map.lookup (repository, number) world.pullsWithMerge
    ListMyOpenPulls repository -> answer ListedMyOpenPulls $ \world ->
        Right $ Map.findWithDefault [] repository world.mine
    GetFiles repository number -> answer (GotFiles number) $ \world ->
        maybe (Left $ NotFound $ pullFilesPath repository number) Right $ Map.lookup (repository, number) world.pullFiles
    ListOpenPullsFromHead repository headBranch base ->
        answer (ListedOpenPullsFromHead ListedOpenPullsFromHeadData {headBranch, base}) $ \world ->
            Right
                [ held
                | held <- Map.findWithDefault [] repository world.pulls
                , held.head.branch == headBranch
                , held.base == base
                , held.state == Open
                ]
  where
    -- One scripted read consumed; the last stays, so it repeats.
    advance = \case
        _ : rest@(_ : _) -> rest
        lastRead -> lastRead


-- | Record the post and do to the held pull requests what GitHub would.
-- An opened pull request is numbered one past the highest held in the
-- repository, its head's commit the fake checkout's remote-tracking ref
-- of the head branch (none: the 422 GitHub answers for a head it does
-- not have), its author the world's viewer, its mergeable state not yet
-- computed; the mutation finds the draft among the search's summaries
-- by node id (none: GraphQL's not-found) and marks it and its held
-- record ready; the body replace puts the new body on the held one (not
-- held: 'NotFound' at the pull request's path).
runPullWritesFake :: (FakeState es) => Eff (PullWrites : es) a -> Eff es a
runPullWritesFake = interpret_ $ \case
    CreatePull repository new -> do
        posted <- answer (PostedPull new.head) $ \world ->
            case world.checkout >>= Map.lookup new.head . (.remoteBranches) of
                Nothing -> Left $ Rejected $ noSuchHead repository
                Just sha -> Right $ opened repository new sha world
        case posted of
            Left failure -> pure $ Left failure
            Right created -> do
                modify $ \world -> world {pulls = Map.insertWith (flip (<>)) repository [created] world.pulls}
                pure $ Right $ Posted created
    MarkReady nodeId -> do
        found <- answer (PostedReady nodeId) $ \world ->
            case [ (repository, held.number)
                 | (repository, listed) <- Map.toList world.mine
                 , held <- listed
                 , held.nodeId == nodeId
                 ] of
                key : _ -> Right key
                [] -> Left $ NotFound graphqlPath
        case found of
            Left failure -> pure $ Left failure
            Right (repository, number) -> do
                modify $ \world ->
                    world
                        { pulls = Map.adjust (map $ onNumber number readied) repository world.pulls
                        , mine = Map.adjust (map $ onNumber number readiedSummary) repository world.mine
                        }
                world :: World <- get
                pure $ Right $ Posted world.readyAnswer
    ReplaceBody repository number body -> do
        replacing <- answer (ReplacedBody number) $ \world ->
            case filter ((== number) . (.number)) (Map.findWithDefault [] repository world.pulls) of
                held : _ -> Right $ withBody body held
                [] -> Left $ NotFound $ pullPath repository number
        case replacing of
            Left failure -> pure $ Left failure
            Right replaced -> do
                modify $ \world ->
                    world {pulls = Map.adjust (map $ onNumber number $ const replaced) repository world.pulls}
                pure $ Right $ Posted replaced
  where
    -- The 422 GitHub answers for a head it does not have, in the
    -- fake's own words: the page's shape, the error on the head field.
    noSuchHead repository =
        rejectedWrite
            (pullsPath repository)
            422
            "Validation Failed"
            [(codedError CodeInvalid) {field = Just "head", resource = Just "PullRequest"}]
    -- The change applied to the held record of the number, any other kept.
    onNumber :: (HasField "number" a PullNumber) => PullNumber -> (a -> a) -> a -> a
    onNumber number change held = if held.number == number then change held else held
    -- Numbered one past the highest held in the repository.
    opened repository new sha world =
        let next = 1 + maximum (0 : map (.number.unPullNumber) (Map.findWithDefault [] repository world.pulls))
         in PullRequest
                { number = PullNumber next
                , state = Open
                , head = PullHead {branch = new.head, sha}
                , base = new.base
                , title = new.title.unTitle
                , body = new.body
                , readiness = new.readiness
                , mergeable = MergeableUnknown
                , author = world.viewer
                , url = Url $ "https://github.test/" <> renderRepository repository <> "/pull/" <> T.pack (show next)
                }
    readied = withReadiness Ready
    readiedSummary held =
        PullSummary
            { number = held.number
            , nodeId = held.nodeId
            , title = held.title
            , state = held.state
            , readiness = Ready
            , author = held.author
            , url = held.url
            , updatedAt = held.updatedAt
            }
    withReadiness readiness held = rebuilt held held.body readiness
    withBody :: Text -> PullRequest -> PullRequest
    withBody body held = rebuilt held body held.readiness
    rebuilt held body readiness =
        PullRequest
            { number = held.number
            , state = held.state
            , head = held.head
            , base = held.base
            , title = held.title
            , body
            , readiness
            , mergeable = held.mergeable
            , author = held.author
            , url = held.url
            }


-- | Answer from the world: the three reads answer from the one held
-- activity of the pull request (the next of its scripted reads when the
-- world holds one, else its held activity), the activity read alone
-- consuming a scripted read, and only when it answers, the last
-- repeating. The activity read cuts
-- the comments at the window; the conversation read answers the
-- comments, reviews and threads whole; the checks read answers the facts
-- and the checks; the branches read answers the world's held branches
-- of the pull request. A pull request not held is 'NotFound' at the pull
-- request's path, as the real interpreter re-tags GitHub's @NOT_FOUND@.
runActivityFake :: (FakeState es) => Eff (Activity : es) a -> Eff es a
runActivityFake = interpret_ $ \case
    GetActivity repository number since -> do
        held <- answer (GotActivity GotActivityData {pull = number, since}) $ \world ->
            case activityFor (repository, number) world of
                Nothing -> Left $ NotFound $ pullPath repository number
                Just found -> Right found {comments = within $ cutAtWindow since found.comments}
        -- A read that failed answered nothing, so the script waits for
        -- the next read.
        traverse_ (\_ -> modify $ consumeRead (repository, number)) held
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
    GetBranches repository number -> answer (GotBranches number) $ \world ->
        maybe (Left $ NotFound $ pullPath repository number) Right $ Map.lookup (repository, number) world.pullBranches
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


-- | Answer from the world: an issue from the next of its scripted reads
-- when the world holds one (a read that answers consuming it, the last
-- repeating), else the held issue; one not held is 'NotFound' at the
-- issue's path.
runIssuesFake :: (FakeState es) => Eff (Issues : es) a -> Eff es a
runIssuesFake = interpret_ $ \case
    GetIssue repository number -> do
        held <- answer (GotIssue number) $ \world ->
            case Map.lookup (repository, number) world.issueReads of
                Just (next : _) -> Right next
                _ ->
                    maybe (Left $ NotFound $ issuePath repository number) Right $
                        Map.lookup (repository, number) world.issues
        -- A read that failed answered nothing, so the script waits for
        -- the next read.
        traverse_
            (\_ -> modify $ \world -> world {issueReads = Map.adjust advance (repository, number) world.issueReads})
            held
        pure held
  where
    advance = \case
        _ : rest@(_ : _) -> rest
        lastRead -> lastRead


-- | Record the post and put the new body on the held issue, answering the
-- issue as GitHub's 200 does; an issue not held is 'NotFound' at its
-- path.
runIssueWritesFake :: (FakeState es) => Eff (IssueWrites : es) a -> Eff es a
runIssueWritesFake = interpret_ $ \case
    ReplaceIssueBody repository number body -> do
        replaced <- answer (ReplacedIssueBody number) $ \world ->
            maybe (Left $ NotFound $ issuePath repository number) (\held -> Right Issue {number = held.number, body}) $
                Map.lookup (repository, number) world.issues
        case replaced of
            Left failure -> pure $ Left failure
            Right issue -> do
                modify $ \world -> world {issues = Map.insert (repository, number) issue world.issues}
                pure $ Right $ Posted issue
