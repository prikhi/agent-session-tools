{- | The wiring for @watch@: the checkout and the profile its origin
picks, its @[watch]@ table required, the client with gh's token and the
state dir, then the command under the GitHub stack, print, exit. The
clock is the command's own: it reads the time per poll. A read that
fails stops the command with its stop line and exit, through 'orStop'.
-}
module Console.AgentSessionTools.Command.Watch
    ( runWatch
    ) where

import Effectful (liftIO)

import AgentSessionTools.Cli.Types (Shared (..), WatchOptions (..))
import AgentSessionTools.Profile
    ( Profile (..)
    , ProfileEntry (..)
    , RepositoryProfile (..)
    , WatchProfile (..)
    , profileErrorExit
    )
import AgentSessionTools.Render (profileStop, renderWatch, watchStop)
import AgentSessionTools.Watch (WatchInput (..), watch)
import AgentSessionTools.Watch.Types (watchErrorExit, watchExit)
import Console.AgentSessionTools.Finish (finish, orStop)
import Console.AgentSessionTools.Print (printReport)
import Console.AgentSessionTools.Setup (GitHubSetting (..), Located (..), gitHubSetting, watchTableRequired)
import Console.AgentSessionTools.Stack (runGitHub, runLocal)


-- | Run @watch@: the profile's @[watch]@ table required, the state
-- files under the state dir, the reads and the wait under the GitHub
-- stack; exit 0 once the report printed, 4 when the wait's bound
-- elapsed, 2 when a number names no pull request of the profile's
-- repository, 6 when GitHub or a state file could not be read.
runWatch :: Shared -> WatchOptions -> IO ()
runWatch shared options = do
    setting <- runLocal $ gitHubSetting "watch" shared
    table <- runLocal $ orStop (profileStop "watch") profileErrorExit $ watchTableRequired setting
    runGitHub setting.client $ do
        report <-
            watch
                WatchInput
                    { repository = setting.here.entry.profile.repository.origin
                    , numbers = options.numbers
                    , since = options.since
                    , wait = options.wait
                    , bots = table.bots
                    , pollSeconds = table.pollSeconds
                    , boundSeconds = table.boundSeconds
                    , stateDir = setting.here.stateDir
                    }
                >>= orStop (watchStop shared.profile) watchErrorExit
        liftIO $ printReport shared (renderWatch shared.profile options.numbers options.wait) report
        liftIO $ finish $ watchExit report
