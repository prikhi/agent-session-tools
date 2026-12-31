{- | The one place every effect gets its real interpreter. A local command
runs on 'LocalStack': git over the real programs, the real disk, the
wall clock and stderr logging; the gate's supervisor runs the same stack
with the log's events dropped, since its stderr is the gate's log. A
GitHub command runs on 'GitHubStack': the same, with the pull-request,
activity, workflow-run and issue reads and the run, pull and issue
writes over the client the wiring built with the token, git's push, and
git's close-out of a merged pull request; under @--dry-run@ the writes
post nothing, the push runs nothing and the close-out writes nothing but
its fetch's remote-tracking refs and @FETCH_HEAD@. A command asks only for the effects it uses; running
it here gives it no more than its own constraints allow.
-}
module Console.AgentSessionTools.Stack
    ( LocalStack
    , runLocal
    , runLocalSilent
    , GitHubStack
    , runGitHub
    , runGitHubDryRun
    , runGitHubFor
    ) where

import Effectful (Eff, IOE, runEff)

import AgentSessionTools.Clock (Clock, runClockIO)
import AgentSessionTools.Files (Files, runFilesIO)
import AgentSessionTools.Git (Git, runGitProcess)
import AgentSessionTools.Git.Push (GitPush, runGitPushFor)
import AgentSessionTools.Git.Worktree (GitWorktree, runGitWorktreeProcess)
import AgentSessionTools.GitHub.Client (Client)
import AgentSessionTools.GitHub.Effect.Activity (Activity, runActivityGitHub)
import AgentSessionTools.GitHub.Effect.IssueWrites (IssueWrites, runIssueWritesFor)
import AgentSessionTools.GitHub.Effect.Issues (Issues, runIssuesGitHub)
import AgentSessionTools.GitHub.Effect.PullWrites (PullWrites, runPullWritesFor)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, runPullsGitHub)
import AgentSessionTools.GitHub.Effect.RunWrites (RunWrites, runRunWritesFor)
import AgentSessionTools.GitHub.Effect.Runs (Runs, runRunsGitHub)
import AgentSessionTools.GitHub.Write (WriteMode (..))
import AgentSessionTools.Log (Log, runLogNowhere, runLogStderr)
import AgentSessionTools.Process (Process, runProcessIO)


-- | The effects of a command that never calls GitHub.
type LocalStack = '[Git, Process, Files, Clock, Log, IOE]


-- | Run a local command's effects on the real machine.
runLocal :: Eff LocalStack a -> IO a
runLocal = runEff . runLogStderr . runClockIO . runFilesIO . runProcessIO . runGitProcess


-- | 'runLocal' with the log's events dropped: for the gate's supervisor,
-- whose stderr is the gate's log.
runLocalSilent :: Eff LocalStack a -> IO a
runLocalSilent = runEff . runLogNowhere . runClockIO . runFilesIO . runProcessIO . runGitProcess


-- | The effects of a command that reads GitHub, and may post to it or
-- push to it through git.
type GitHubStack =
    GitWorktree : IssueWrites : Issues : GitPush : PullWrites : RunWrites : Runs : Activity : Pulls : LocalStack


-- | Run a GitHub command's effects on the real machine, the reads and
-- the writes through the client.
runGitHub :: Client -> Eff GitHubStack a -> IO a
runGitHub = runGitHubFor Post


-- | 'runGitHub' with the writes posting nothing: for @--dry-run@, where
-- every read is real, the run write answers as if it had landed without
-- being sent, a pull write answers the request it would have sent, and a
-- push answers as git's taken push would, with nothing run.
runGitHubDryRun :: Client -> Eff GitHubStack a -> IO a
runGitHubDryRun = runGitHubFor DryRun


-- | The stack under the mode: every read real, each write effect's
-- interpreter picked by the effect's own function ('runRunWritesFor',
-- 'runPullWritesFor', 'runGitPushFor', 'runIssueWritesFor'), so the
-- wiring decides nothing; the close-out's git runs as git always does,
-- the command itself making no local write under @--dry-run@ but its
-- fetch's remote-tracking refs and @FETCH_HEAD@.
runGitHubFor :: WriteMode -> Client -> Eff GitHubStack a -> IO a
runGitHubFor mode client =
    runLocal
        . runPullsGitHub client
        . runActivityGitHub client
        . runRunsGitHub client
        . runRunWritesFor mode client
        . runPullWritesFor mode client
        . runGitPushFor mode
        . runIssuesGitHub client
        . runIssueWritesFor mode client
        . runGitWorktreeProcess
