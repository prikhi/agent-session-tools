{- | The wiring for the @transcript@ commands: the checkout and the
profile in use (@--profile@, else the one matching the checkout's
origin), its @[transcript]@ table, then the command under the local
stack (no token, no GitHub client), print, exit. A missing table, a
session not found or a file that could not be read stops the run with
its stop line and exit, through 'orStop'.
-}
module Console.AgentSessionTools.Command.Transcript
    ( runUsage
    , runTurns
    ) where

import Effectful (liftIO)

import AgentSessionTools.Cli.Transcript (turnsCommand, usageCommand)
import AgentSessionTools.Cli.Types (Shared)
import AgentSessionTools.Profile (TranscriptProfile (..), profileErrorExit)
import AgentSessionTools.Render (profileStop, renderTurns, renderUsage, transcriptStop)
import AgentSessionTools.Transcript (TurnsInput (..), UsageInput (..), turns, usage)
import AgentSessionTools.Transcript.Failure (transcriptErrorExit)
import AgentSessionTools.Transcript.Types (TurnsOptions (..), UsageOptions (..), turnsExit, usageExit)
import Console.AgentSessionTools.Finish (finish, orStop)
import Console.AgentSessionTools.Print (printReport)
import Console.AgentSessionTools.Setup (located, transcriptTableRequired)
import Console.AgentSessionTools.Stack (runLocal)


-- | Run @transcript usage@: the profile's @[transcript]@ table required,
-- the session's files read under the local stack; exit 0 on a report.
runUsage :: Shared -> UsageOptions -> IO ()
runUsage shared options = runLocal $ do
    here <- located usageCommand shared
    table <- orStop (profileStop usageCommand) profileErrorExit $ transcriptTableRequired here
    report <-
        usage UsageInput {projectsDir = table.projectsDir, prices = table.prices, session = options.session}
            >>= orStop (transcriptStop usageCommand table.projectsDir) transcriptErrorExit
    liftIO $ printReport shared renderUsage report
    liftIO $ finish $ usageExit report


-- | Run @transcript turns@: the profile's @[transcript]@ table required,
-- the session's jsonl read under the local stack; exit 0 on a report.
runTurns :: Shared -> TurnsOptions -> IO ()
runTurns shared options = runLocal $ do
    here <- located turnsCommand shared
    table <- orStop (profileStop turnsCommand) profileErrorExit $ transcriptTableRequired here
    report <-
        turns
            TurnsInput
                { projectsDir = table.projectsDir
                , session = options.session
                , since = options.since
                , last = options.last
                }
            >>= orStop (transcriptStop turnsCommand table.projectsDir) transcriptErrorExit
    liftIO $ printReport shared renderTurns report
    liftIO $ finish $ turnsExit report
