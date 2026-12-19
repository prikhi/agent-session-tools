{- | The one place every effect gets its real interpreter. A local command
runs on 'LocalStack': git over the real programs, the real disk, the
wall clock and stderr logging; the gate's supervisor runs the same stack
with the log's events dropped, since its stderr is the gate's log. A
GitHub command runs on 'GitHubStack': the same, with the pull-request,
activity and workflow-run reads and the run writes over the client the
wiring built with the token; under @--dry-run@ the run writes print
instead of posting. A command asks only for the effects it uses; running
it here gives it no more than its own constraints allow.
-}
module Console.AgentSessionTools.Stack
    ( LocalStack
    , runLocal
    , runLocalSilent
    , GitHubStack
    , runGitHub
    , runGitHubDryRun
    ) where

import Effectful (Eff, IOE, runEff)

import AgentSessionTools.Clock (Clock, runClockIO)
import AgentSessionTools.Files (Files, runFilesIO)
import AgentSessionTools.Git (Git, runGitProcess)
import AgentSessionTools.GitHub.Client (Client)
import AgentSessionTools.GitHub.Effect.Activity (Activity, runActivityGitHub)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, runPullsGitHub)
import AgentSessionTools.GitHub.Effect.RunWrites (RunWrites, runRunWritesGitHub, runRunWritesPrinting)
import AgentSessionTools.GitHub.Effect.Runs (Runs, runRunsGitHub)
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


-- | The effects of a command that reads GitHub, and may post to it.
type GitHubStack = RunWrites : Runs : Activity : Pulls : LocalStack


-- | Run a GitHub command's effects on the real machine, the reads and
-- the writes through the client.
runGitHub :: Client -> Eff GitHubStack a -> IO a
runGitHub client =
    runLocal . runPullsGitHub client . runActivityGitHub client . runRunsGitHub client . runRunWritesGitHub client


-- | 'runGitHub' with the run writes printed instead of posted: for
-- @--dry-run@, where every read is real and the one write is a stdout
-- line.
runGitHubDryRun :: Client -> Eff GitHubStack a -> IO a
runGitHubDryRun client =
    runLocal . runPullsGitHub client . runActivityGitHub client . runRunsGitHub client . runRunWritesPrinting
