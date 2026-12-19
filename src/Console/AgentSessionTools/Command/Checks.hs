{- | The wiring for the @checks@ commands: the checkout and the profile
its origin picks, the client with gh's token and the state dir, then the
command under the GitHub stack (the printing stack under @--dry-run@),
print, exit. @classify@ needs the profile's @[checks]@ table; @status@
and @rerun@ do not. The time a classification or a rerun is saved with
is read once here, through the clock, and passed in. A read that fails
stops the run with its stop line and exit, through 'orStop'.
-}
module Console.AgentSessionTools.Command.Checks
    ( runChecksStatus
    , runClassify
    , runRerun
    ) where

import Effectful (liftIO)
import System.FilePath ((</>))

import AgentSessionTools.Checks
    ( ChecksStatusInput (..)
    , ClassifyInput (..)
    , RerunInput (..)
    , checksStatus
    , classify
    , rerun
    )
import AgentSessionTools.Checks.Failure
    ( classifyErrorExit
    , rerunErrorExit
    , rerunRefusalExit
    , statusCommandErrorExit
    )
import AgentSessionTools.Checks.Types (WriteMode (..), checksClassifyExit, checksRerunExit, checksStatusExit)
import AgentSessionTools.Cli.Types (ChecksStatusOptions (..), ClassifyOptions (..), RerunOptions (..), Shared (..))
import AgentSessionTools.Clock (now)
import AgentSessionTools.GitHub.Types (PullNumber (..))
import AgentSessionTools.Profile
    ( ChecksProfile (..)
    , Profile (..)
    , ProfileEntry (..)
    , RepositoryProfile (..)
    , profileErrorExit
    )
import AgentSessionTools.Render
    ( checksStatusStop
    , classifyStop
    , profileStop
    , renderChecksClassify
    , renderChecksRerun
    , renderChecksStatus
    , rerunRefusalStop
    , rerunStop
    )
import AgentSessionTools.State (stateFilePath)
import Console.AgentSessionTools.Finish (finish, orStop)
import Console.AgentSessionTools.Print (printReport)
import Console.AgentSessionTools.Setup (ChecksSetting (..), checksSetting, checksTableRequired)
import Console.AgentSessionTools.Stack (runGitHub, runGitHubDryRun, runLocal)


-- | Run @checks status@: the rollup read under the GitHub stack, no
-- state; exit 0, 1 or 4 by the report's verdict.
runChecksStatus :: Shared -> ChecksStatusOptions -> IO ()
runChecksStatus shared options = do
    setting <- runLocal $ checksSetting "checks status" shared
    runGitHub setting.client $ do
        report <-
            checksStatus
                ChecksStatusInput
                    { repository = setting.entry.profile.repository.origin
                    , number = options.number
                    , scope = options.scope
                    }
                >>= orStop (checksStatusStop shared.profile) statusCommandErrorExit
        liftIO $ printReport shared (renderChecksStatus shared.profile options.number) report
        liftIO $ finish $ checksStatusExit report


-- | Run @checks classify@: the profile's @[checks]@ table required, the
-- state file under the state dir, the reads under the GitHub stack.
runClassify :: Shared -> ClassifyOptions -> IO ()
runClassify shared options = do
    setting <- runLocal $ checksSetting "checks classify" shared
    table <- runLocal $ orStop (profileStop "checks classify") profileErrorExit $ checksTableRequired setting
    runGitHub setting.client $ do
        moment <- now
        report <-
            classify
                ClassifyInput
                    { repository = setting.entry.profile.repository.origin
                    , number = options.number
                    , job = options.job
                    , recentRuns = table.recentRuns
                    , setupSteps = table.setupSteps
                    , stateFile = checksStateFile setting options.number
                    , now = moment
                    }
                >>= orStop (classifyStop shared.profile options.number) classifyErrorExit
        liftIO $ printReport shared renderChecksClassify report
        liftIO $ finish $ checksClassifyExit report


-- | Run @checks rerun@: the state file under the state dir, the reads
-- and the post under the GitHub stack, the printing stack under
-- @--dry-run@; a refusal is the second stop line.
runRerun :: Shared -> RerunOptions -> IO ()
runRerun shared options = do
    setting <- runLocal $ checksSetting "checks rerun" shared
    let stack = case options.mode of
            Post -> runGitHub
            DryRun -> runGitHubDryRun
    stack setting.client $ do
        moment <- now
        report <-
            rerun
                RerunInput
                    { repository = setting.entry.profile.repository.origin
                    , number = options.number
                    , job = options.job
                    , mode = options.mode
                    , stateFile = checksStateFile setting options.number
                    , now = moment
                    }
                >>= orStop (rerunStop shared.profile) rerunErrorExit
                >>= orStop (rerunRefusalStop shared.profile options.number options.job) rerunRefusalExit
        liftIO $ printReport shared renderChecksRerun report
        liftIO $ finish $ checksRerunExit report


-- | The state file @checks/\<pr\>.json@ under the setting's state dir.
checksStateFile :: ChecksSetting -> PullNumber -> FilePath
checksStateFile setting number = stateFilePath setting.stateDir $ "checks" </> show number.unPullNumber <> ".json"
