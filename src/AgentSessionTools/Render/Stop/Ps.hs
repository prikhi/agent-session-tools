{- | The @ps@ command's stop builder ('psStop'): the listing could not
read a table, or its own line of the process table; the file is the
site, no next command. In the one stop-line form of
"AgentSessionTools.Render.Stop".
-}
module AgentSessionTools.Render.Stop.Ps
    ( psStop
    ) where

import Data.Text qualified as T

import AgentSessionTools.Files (FileFailure (..), describeFileProblem)
import AgentSessionTools.Process.Identity (ownProcStatPath)
import AgentSessionTools.Ps (PsError (..))
import AgentSessionTools.Render.Stop (Stop (..))


-- | The process listing could not read a table, or its own line of the
-- process table: the file is the site. A process table the account may
-- not list reads @agent-session-tools: ps: the process table could not
-- be listed (/proc); permission denied; check its permissions.@
psStop :: PsError -> Stop
psStop = \case
    ProcessTableUnlisted failure ->
        stop "the process table could not be listed" failure.path (describeFileProblem failure.problem)
    SocketTableUnread failure ->
        stop "a socket table could not be read" failure.path (describeFileProblem failure.problem)
    OwnPidUnread failure ->
        stop "the own process-table line could not be read" failure.path (describeFileProblem failure.problem)
    OwnPidUnparsed why -> stop "the own process-table line does not parse" ownProcStatPath why
  where
    stop what path why = Stop {command = "ps", what, site = T.pack path, why, next = Nothing}
