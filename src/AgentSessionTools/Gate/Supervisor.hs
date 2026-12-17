{- | @agent-session-tools gate run@: the supervisor, this same executable
started detached by @launch@, the one gate command that writes where the
five others read. It reads its own identity, writes the log's header
first, then the tree state, runs the gate's command with its output
appended to the log, writes the record once the command runs, and ends
the log with the @EXIT=@ line, last, the exit written into the record
too. The commands that read what it writes are in
"AgentSessionTools.Gate", which re-exports 'supervise' and its input.
-}
module AgentSessionTools.Gate.Supervisor
    ( SuperviseInput (..)
    , supervise
    ) where

import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (except, runExceptT)
import Data.Bifunctor (first)
import Effectful (Eff, (:>))

import Data.Text.Encoding qualified as TE

import AgentSessionTools.Clock (Clock, now)
import AgentSessionTools.Files (Files, appendBytes, readBytes)
import AgentSessionTools.Gate.Failure (SupervisorError (..))
import AgentSessionTools.Gate.Internal.Run (HeaderLine (..), endsInNewline, exitLine, headerLine, treeState)
import AgentSessionTools.Gate.Types (Exited (..), GateName, Launched (..), launchedCodec)
import AgentSessionTools.Git (Git, statusRows)
import AgentSessionTools.Log (Log)
import AgentSessionTools.Process
    ( Argv
    , Logged (..)
    , LoggedRun (..)
    , Process
    , ProcessIdentity (..)
    , ownProcStatPath
    , parseProcessIdentity
    , programExitCode
    , runLogged
    )
import AgentSessionTools.State (writeState)
import AgentSessionTools.Text (decodeLenient)


-- | What the supervisor needs.
data SuperviseInput = SuperviseInput
    { name :: GateName
    -- ^ The gate's name.
    , command :: Argv
    -- ^ The command to run.
    , root :: FilePath
    -- ^ The checkout root, where the command runs and whose tree state
    -- the record keeps.
    , recordFile :: FilePath
    -- ^ The record's path ('AgentSessionTools.Gate.Internal.Read.recordPath').
    , logFile :: FilePath
    -- ^ The log's path ('AgentSessionTools.Gate.Internal.Read.logPath').
    }
    deriving stock (Eq, Show)


-- | Supervise: read its own identity, write the log's header, read the
-- tree state, run the command with its output appended to the log and
-- write the record once it runs, wait, append the @EXIT=@ line on a
-- fresh line, write the exit into the record. The header goes before
-- the tree state so a second @launch@ finds it while @git status@ runs,
-- which a slow hook holds for seconds; a tree state that cannot be read
-- leaves the log with the header alone. The @EXIT=@ line is appended
-- even when the record could not be written, so the log stays whole.
-- Answers a 'SupervisorError' when a read or a write failed, else the
-- 'Exited' it wrote. The 'Log' constraint is 'writeState''s, which logs
-- each state write; "Console.AgentSessionTools.Command.Gate" runs the
-- supervisor on the silent stack, which drops those events.
supervise
    :: (Files :> es, Process :> es, Git :> es, Clock :> es, Log :> es)
    => SuperviseInput -> Eff es (Either SupervisorError Exited)
supervise input = runExceptT $ do
    ownLine <- lift (readBytes ownProcStatPath) >>= except . first OwnLineUnread
    own <- except $ first OwnLineUnparsed $ parseProcessIdentity $ decodeLenient ownLine
    startedAt <- lift now
    append $ TE.encodeUtf8 (headerLine HeaderLine {name = input.name, startedAt, supervisorPid = own.pid}) <> "\n"
    rows <- lift (statusRows input.root) >>= except . first TreeStateUnread
    let record child =
            Launched
                { name = input.name
                , supervisor = own
                , process = child
                , cwd = input.root
                , command = input.command
                , logPath = input.logFile
                , startedAt
                , tree = treeState rows
                , exited = Nothing
                }
    -- The record write's outcome rides in atStart, so the EXIT= line is
    -- appended before a failed write is raised.
    logged <-
        lift (runLogged run $ \child -> (child,) <$> writeState input.recordFile launchedCodec (record child))
            >>= except . first CommandNotStarted
    exitedAt <- lift now
    let code = programExitCode logged.exit
        (child, written) = logged.atStart
    soFar <- lift $ readBytes input.logFile
    append $ (if either (const False) endsInNewline soFar then "" else "\n") <> TE.encodeUtf8 (exitLine code) <> "\n"
    except $ first RecordUnwritable written
    let exited = Exited {at = exitedAt, code}
    lift (writeState input.recordFile launchedCodec (record child) {exited = Just exited})
        >>= except . first RecordUnwritable
    pure exited
  where
    run = LoggedRun {argv = input.command, directory = input.root, logFile = input.logFile}
    append bytes = lift (appendBytes input.logFile bytes) >>= except . first LogUnappendable
