{- | The wiring for @threads@: the checkout and the profile its origin
picks (the repository is the profile's), the client with gh's token, the
conversation read under the GitHub stack, print, exit. A read that fails
stops the run with its stop line and exit, through 'orStop'. No state
file is read or written.
-}
module Console.AgentSessionTools.Command.Threads
    ( runThreads
    ) where

import Effectful (liftIO)
import System.Directory (getCurrentDirectory)

import AgentSessionTools.Cli.Types (Shared (..), ThreadsOptions (..))
import AgentSessionTools.Doctor (Timed (..))
import AgentSessionTools.Git (gitFailureExit)
import AgentSessionTools.Profile
    ( Profile (..)
    , ProfileEntry (..)
    , RepositoryProfile (..)
    , profileErrorExit
    , profilesDirectory
    )
import AgentSessionTools.Render (checkoutStop, profileStop, renderThreads, threadsStop)
import AgentSessionTools.Threads (ThreadsInput (..), threads, threadsErrorExit, threadsExit)
import Console.AgentSessionTools.Finish (finish, orStop)
import Console.AgentSessionTools.Print (printReport)
import Console.AgentSessionTools.Setup (Setting (..), gitHubClient, locate, profileRequired)
import Console.AgentSessionTools.Stack (runGitHub, runLocal)


-- | Run @threads@: the checkout, the profile its origin picks and the
-- client under the local stack, then the read under the GitHub stack;
-- exit 0 once the report printed, 2 when the number names no pull
-- request of the profile's repository, 6 when GitHub could not be read.
runThreads :: Shared -> ThreadsOptions -> IO ()
runThreads shared options = do
    cwd <- getCurrentDirectory
    profilesDir <- profilesDirectory
    (repository, client) <- runLocal $ do
        setting <- locate profilesDir shared.profile cwd >>= orStop (profileStop "threads") profileErrorExit
        checkout <- orStop (checkoutStop "threads" cwd) gitFailureExit setting.checkout.value
        entry <- orStop (profileStop "threads") profileErrorExit $ profileRequired setting checkout
        client <- gitHubClient "threads"
        pure (entry.profile.repository.origin, client)
    runGitHub client $ do
        report <-
            threads ThreadsInput {repository, number = options.number, selection = options.selection}
                >>= orStop (threadsStop shared.profile) threadsErrorExit
        liftIO $ printReport shared renderThreads report
        liftIO $ finish $ threadsExit report
