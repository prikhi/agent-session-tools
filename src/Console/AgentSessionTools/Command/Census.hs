{- | The wiring for the @census@ commands: the checkout and the profile
in use (@--profile@, else the one matching the checkout's origin), its
@[census]@ table when @scripts@ names no @DIR@ and its @[transcript]@
table for @commands@, then the command under the local stack (no
token, no GitHub client), print, exit. A missing table, a @DIR@ that is
not a directory, a profile row named like a generic row, a session not
found or a file that could not be read stops the run with its stop
lines and exit, through 'orStop' or 'orStops'.
-}
module Console.AgentSessionTools.Command.Census
    ( runScripts
    , runCommands
    ) where

import Effectful (liftIO)

import AgentSessionTools.Census.Commands (CommandsInput (..), commands)
import AgentSessionTools.Census.Failure (commandsErrorExit, scriptsErrorExit)
import AgentSessionTools.Census.Scripts (DirNamedData (..), ScriptsInput (..), scripts)
import AgentSessionTools.Census.Types (CommandsOptions (..), ScriptsOptions (..), commandsExit, scriptsExit)
import AgentSessionTools.Cli.Census (commandsCommand, scriptsCommand)
import AgentSessionTools.Cli.Types (Shared)
import AgentSessionTools.Profile (Profile (..), ProfileEntry (..), TranscriptProfile (..), profileErrorExit)
import AgentSessionTools.Render (commandsStops, profileStop, renderCommands, renderScripts, scriptsStops)
import Console.AgentSessionTools.Finish (finish, orStop, orStops)
import Console.AgentSessionTools.Print (printReport)
import Console.AgentSessionTools.Setup
    ( Located (..)
    , censusTableRequired
    , located
    , profileFile
    , transcriptTableRequired
    )
import Console.AgentSessionTools.Stack (runLocal)


-- | Run @census scripts@: with a @DIR@, the profile's @[census.procedures]@
-- rows and its notes-root row join the generic rows when the profile
-- has a @[census]@ table; without one, the table is required and its
-- notes root is walked; under the local stack; exit 0 on a report.
runScripts :: Shared -> ScriptsOptions -> IO ()
runScripts shared options = runLocal $ do
    here <- located scriptsCommand shared
    input <- case options.dir of
        Just dir -> pure $ DirNamed DirNamedData {dir, census = here.entry.profile.census}
        Nothing -> do
            table <- orStop (profileStop scriptsCommand) profileErrorExit (censusTableRequired here)
            pure $ ProfileNotesRoot table
    report <- scripts input >>= orStops (scriptsStops scriptsCommand $ profileFile here) scriptsErrorExit
    liftIO $ printReport shared renderScripts report
    liftIO $ finish $ scriptsExit report


-- | Run @census commands@: the profile's @[transcript]@ table required,
-- its @[census.procedures]@ rows and its notes-root row joining the
-- generic rows when the profile has a @[census]@ table, the sessions'
-- files read under the local stack; exit 0 on a report.
runCommands :: Shared -> CommandsOptions -> IO ()
runCommands shared options = runLocal $ do
    here <- located commandsCommand shared
    table <- orStop (profileStop commandsCommand) profileErrorExit $ transcriptTableRequired here
    report <-
        commands
            CommandsInput
                { projectsDir = table.projectsDir
                , sessions = options.sessions
                , census = here.entry.profile.census
                }
            >>= orStops (commandsStops commandsCommand (profileFile here) table.projectsDir) commandsErrorExit
    liftIO $ printReport shared renderCommands report
    liftIO $ finish $ commandsExit report
