{- | The wiring for @page@: the tool's data directory (cabal's, through
@Paths_agent_session_tools.getDataDir@) and the program's listing
('AgentSessionTools.Cli.programListing'), the read under the local
stack, print, exit. No profile and no checkout are read: the page is the
tool's own. A word that names no command, or a command or a group with no
page, stops with the refusal's stop line and exit 3, and a page that could not
be read with its stop line and exit 6, through 'orStop'.
-}
module Console.AgentSessionTools.Command.Page
    ( runPage
    ) where

import Effectful (liftIO)

import AgentSessionTools.Cli (programListing)
import AgentSessionTools.Cli.Types (Shared)
import AgentSessionTools.Page (CommandWord, PageInput (..), page, pageErrorExit, pageExit, pageRefusalExit)
import AgentSessionTools.Render (pageRefusalStop, pageStop, renderPage)
import Console.AgentSessionTools.Finish (finish, orStop)
import Console.AgentSessionTools.Print (printReport)
import Console.AgentSessionTools.Stack (runLocal)
import Paths_agent_session_tools (getDataDir)


-- | Run @page@: the data directory, then the read; exit 0 once the page
-- printed.
runPage :: Shared -> CommandWord -> IO ()
runPage shared command = do
    dataDir <- getDataDir
    runLocal $ do
        report <-
            page PageInput {command, commands = programListing, dataDir}
                >>= orStop pageStop pageErrorExit
                >>= orStop pageRefusalStop pageRefusalExit
        liftIO $ printReport shared renderPage report
        liftIO $ finish $ pageExit report
