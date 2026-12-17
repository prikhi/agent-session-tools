{- | The wiring for @ps@: the checkout root of the current directory, the
listing under the local stack, print, exit. No profile is read: the
listing needs the root alone. A directory that is no checkout, or a
table that could not be read, stops the run with its stop line and exit
6, through 'orStop'.
-}
module Console.AgentSessionTools.Command.Ps
    ( runPs
    ) where

import Effectful (liftIO)
import System.Directory (getCurrentDirectory)

import AgentSessionTools.Cli.Types (Shared)
import AgentSessionTools.Exit (Exit (Unreachable))
import AgentSessionTools.Git (checkoutRoot)
import AgentSessionTools.Ps (PsInput (..), ps, psErrorExit, psExit)
import AgentSessionTools.Render (checkoutStop, psStop, renderPs)
import Console.AgentSessionTools.Finish (finish, orStop)
import Console.AgentSessionTools.Print (printReport)
import Console.AgentSessionTools.Stack (runLocal)


-- | Run @ps@: the checkout root, then the listing; exit 0 whatever it
-- lists.
runPs :: Shared -> IO ()
runPs shared = do
    cwd <- getCurrentDirectory
    runLocal $ do
        root <- checkoutRoot cwd >>= orStop (checkoutStop "ps" cwd) (const Unreachable)
        report <- ps PsInput {root} >>= orStop psStop psErrorExit
        liftIO $ printReport shared renderPs report
        liftIO $ finish $ psExit report
