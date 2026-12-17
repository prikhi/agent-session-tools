{- | The one place every effect gets its real interpreter. A local command
runs on 'LocalStack': git over the real programs, the real disk, the
wall clock and stderr logging; the gate's supervisor runs the same stack
with the log's events dropped, since its stderr is the gate's log. A
GitHub command runs on 'GitHubStack': the same, with the pull-request
and activity reads over the client the wiring built with the token. A
command asks only for the effects it uses; running it here gives it no
more than its own constraints allow. A posting effect (a write to
GitHub), when the first one lands, gets its printing interpreter here
under @--dry-run@: a @runGitHubDry@ beside 'runGitHub'; the local
effects' writes (a state file, a gate's log) have none.
-}
module Console.AgentSessionTools.Stack
    ( LocalStack
    , runLocal
    , runLocalSilent
    , GitHubStack
    , runGitHub
    ) where

import Effectful (Eff, IOE, runEff)

import AgentSessionTools.Clock (Clock, runClockIO)
import AgentSessionTools.Files (Files, runFilesIO)
import AgentSessionTools.Git (Git, runGitProcess)
import AgentSessionTools.GitHub.Client (Client)
import AgentSessionTools.GitHub.Effect.Activity (Activity, runActivityGitHub)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, runPullsGitHub)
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


-- | The effects of a command that reads GitHub.
type GitHubStack = Activity : Pulls : LocalStack


-- | Run a GitHub command's effects on the real machine, the reads
-- through the client.
runGitHub :: Client -> Eff GitHubStack a -> IO a
runGitHub client = runLocal . runPullsGitHub client . runActivityGitHub client
