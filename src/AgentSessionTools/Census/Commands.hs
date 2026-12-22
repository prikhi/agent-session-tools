{- | @agent-session-tools census commands@: every Bash command of the
sessions' transcripts, matched whole against the procedure table, one
row per procedure ranked by distinct sessions. Its only effect is
'Files'. The input ('CommandsInput') is the profile's projects dir, the
sessions named and the profile's @[census]@ table when it has one. The
sessions' commands are read through the transcript's read
('sessionCommands'), the credential-looking ones dropped and counted,
the rest matched against every row. The rules live in
"AgentSessionTools.Census.Internal.Commands" and
"AgentSessionTools.Census.Internal.Classify", the table in
"AgentSessionTools.Census.Internal.Table", the report in
"AgentSessionTools.Census.Types" and why it stops in
"AgentSessionTools.Census.Failure".
-}
module AgentSessionTools.Census.Commands
    ( CommandsInput (..)
    , commands
    ) where

import Control.Monad.Trans.Except (ExceptT (..), except, runExceptT, withExceptT)
import Data.Bifunctor (first)
import Effectful (Eff, (:>))

import AgentSessionTools.Census.Failure (CommandsError (..))
import AgentSessionTools.Census.Internal.Commands (Tabulated (..), keptCommands, tabulate)
import AgentSessionTools.Census.Internal.Table (wholeTable)
import AgentSessionTools.Census.Types (CommandsReport (..), profileTableOf)
import AgentSessionTools.Files (Files)
import AgentSessionTools.Profile (CensusProfile, ProjectsDir)
import AgentSessionTools.Transcript (sessionCommands)
import AgentSessionTools.Transcript.Types (CommandsRead (..), SessionRef)


-- | What @census commands@ needs.
data CommandsInput = CommandsInput
    { projectsDir :: ProjectsDir
    -- ^ Where the harness keeps transcripts: a named session is looked
    -- up here; with none named, every session here is read.
    , sessions :: [SessionRef]
    -- ^ The sessions as named; none for every session under the
    -- projects dir.
    , census :: Maybe CensusProfile
    -- ^ The profile's @[census]@ table, when it has one: its rows and
    -- its notes-root row join the procedure table.
    }
    deriving stock (Eq, Show)


-- | The census of the commands: the table built, the sessions' commands
-- read, the credential-looking ones dropped, the rest tabulated.
-- Answers a 'CommandsError' when a profile row is named like a generic
-- row, when a named session is not found, or when a dir could not be
-- listed or a file read or decoded.
commands :: (Files :> es) => CommandsInput -> Eff es (Either CommandsError CommandsReport)
commands input = runExceptT $ do
    table <- except $ first CommandsTableProblem $ wholeTable input.census
    found <- withExceptT TranscriptsUnread $ ExceptT $ sessionCommands input.projectsDir input.sessions
    let (kept, dropped) = keptCommands found.bySession
        tabulated = tabulate table kept
    pure
        CommandsReport
            { sessions = length found.bySession
            , commands = length kept
            , dropped
            , unmatched = tabulated.unmatched
            , emptyFiles = found.emptyFiles
            , profileTable = profileTableOf input.census
            , rows = tabulated.rows
            }
