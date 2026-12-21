{- | The wiring for @watch@: the checkout and the profile in use
(@--profile@, else the one matching the checkout's origin), its @[watch]@
table required, the client with gh's token and the state dir, then the
command under the GitHub stack, print, exit. No time is read here:
@watch@ reads the clock itself, once per poll. A read that fails stops
the command with its stop line and exit, through 'orStop'.
-}
module Console.AgentSessionTools.Command.Watch
    ( runWatch
    ) where

import Data.List (nub, sort)
import Effectful (liftIO)

import AgentSessionTools.Cli.Types (Shared (..), WatchOptions (..))
import AgentSessionTools.Profile (WatchProfile (..), profileErrorExit)
import AgentSessionTools.Render (profileStop, renderWatch, watchStop)
import AgentSessionTools.Watch (WatchInput (..), watch)
import AgentSessionTools.Watch.Types (watchErrorExit, watchExit)
import Console.AgentSessionTools.Finish (finish, orStop)
import Console.AgentSessionTools.Print (printReport)
import Console.AgentSessionTools.Setup
    ( GitHubSetting (..)
    , Located (..)
    , gitHubSetting
    , repositoryInUse
    , watchTableRequired
    )
import Console.AgentSessionTools.Stack (runGitHub, runLocal)


-- | Run @watch@: the profile's @[watch]@ table required, the state
-- files under the state dir, the reads and the wait under the GitHub
-- stack; the numbers as the set the command polls (once each, in number
-- order), so the next line names the same set. Exit 0 once the report
-- printed, 4 when the wait's bound elapsed, 2 when a number names no
-- pull request of the profile's repository, 6 when GitHub or a state
-- file could not be read.
runWatch :: Shared -> WatchOptions -> IO ()
runWatch shared options = do
    setting <- runLocal $ gitHubSetting "watch" shared
    table <- runLocal $ orStop (profileStop "watch") profileErrorExit $ watchTableRequired setting
    let numbers = nub $ sort options.numbers
    runGitHub setting.client $ do
        report <-
            watch
                WatchInput
                    { repository = repositoryInUse setting.here
                    , numbers
                    , since = options.since
                    , mode = options.mode
                    , bots = table.bots
                    , pollSeconds = table.pollSeconds
                    , boundSeconds = table.boundSeconds
                    , stateDir = setting.here.stateDir
                    }
                >>= orStop (watchStop shared.profile) watchErrorExit
        liftIO $ printReport shared (renderWatch shared.profile numbers options.mode) report
        liftIO $ finish $ watchExit report
