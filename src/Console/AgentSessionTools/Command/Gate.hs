{- | The wiring for the @gate@ commands: read the checkout, the profile
and its @[gate]@ table, the state dir and the paths, run the command
under the local stack, print, exit. The supervisor runs on the silent
stack and prints no report; the commands given @NAME@ (@wait@, @log@,
@forget@) go through one runner. A read that fails stops the run with its
stop line and exit, through 'orStop'.
-}
module Console.AgentSessionTools.Command.Gate
    ( runLaunch
    , runSupervisor
    , runWait
    , runStatus
    , runLog
    , runForget
    ) where

import Data.Aeson (ToJSON)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Effectful (Eff, liftIO)
import System.Environment (getExecutablePath)

import AgentSessionTools.Cli.Types (GateCommandOptions (..), Shared (..), WaitOptions (..))
import AgentSessionTools.Exit (Exit)
import AgentSessionTools.Gate
    ( ForgetInput (..)
    , GateError
    , GateName
    , LaunchInput (..)
    , NamedGate (..)
    , NamedGateRefusal
    , StatusInput (..)
    , SuperviseInput (..)
    , WaitInput (..)
    )
import AgentSessionTools.Gate qualified as Gate
import AgentSessionTools.Profile (GateProfile (..))
import AgentSessionTools.Render qualified as Render
import Console.AgentSessionTools.Finish (finish, orStop)
import Console.AgentSessionTools.Print (printReport)
import Console.AgentSessionTools.Setup (GateSetting (..), gateSetting)
import Console.AgentSessionTools.Stack (LocalStack, runLocal, runLocalSilent)


-- | Run @gate launch@: start the supervisor and print its record.
runLaunch :: Shared -> GateCommandOptions -> IO ()
runLaunch shared options = runLocal $ do
    found <- gateSetting "gate launch" shared
    executable <- liftIO getExecutablePath
    report <-
        Gate.launch
            LaunchInput
                { name = options.name
                , supervisorArgv = Gate.supervisorArgv executable shared.profile options.name options.command
                , recordFile = Gate.recordPath found.stateDir options.name
                , logFile = logOf found options.name
                , bound = found.table.boundSeconds
                }
            >>= orStop (Render.gateErrorStop "gate launch" shared.profile) Gate.gateErrorExit
            >>= orStop (Render.launchRefusalStop shared.profile) Gate.launchRefusalExit
    liftIO $ printReport shared Render.renderLaunched report
    liftIO $ finish $ Gate.launchedExit report


-- | Run @gate run@, the supervisor: nothing printed; the exit follows the
-- command's.
runSupervisor :: Shared -> GateCommandOptions -> IO ()
runSupervisor shared options = runLocalSilent $ do
    found <- gateSetting "gate run" shared
    exited <-
        Gate.supervise
            SuperviseInput
                { name = options.name
                , command = options.command
                , root = found.root
                , recordFile = Gate.recordPath found.stateDir options.name
                , logFile = logOf found options.name
                }
            >>= orStop Render.supervisorErrorStop Gate.supervisorErrorExit
    liftIO $ finish $ Gate.exitedExit exited


-- | Run @gate wait@: the bound from @--bound@, else the profile's.
runWait :: Shared -> WaitOptions -> IO ()
runWait shared options =
    runNamed "gate wait" waitOn (Render.renderWaited shared.profile) Gate.waitedExit shared options.name
  where
    waitOn found gate =
        Gate.waitOn
            WaitInput
                { gate
                , pollSeconds = found.table.pollSeconds
                , bound = fromMaybe found.table.boundSeconds options.bound
                }


-- | Run @gate status@.
runStatus :: Shared -> IO ()
runStatus shared = runLocal $ do
    found <- gateSetting "gate status" shared
    report <-
        Gate.status StatusInput {gatesDir = Gate.gatesDirectory found.stateDir}
            >>= orStop (Render.gateErrorStop "gate status" shared.profile) Gate.gateErrorExit
    liftIO $ printReport shared Render.renderGateStatus report
    liftIO $ finish $ Gate.gateStatusExit report


-- | Run @gate log@.
runLog :: Shared -> GateName -> IO ()
runLog = runNamed "gate log" (const Gate.gateLog) Render.renderGateLog Gate.gateLogExit


-- | Run @gate forget@: the log's path from the setting, for a log left
-- behind with no record.
runForget :: Shared -> GateName -> IO ()
runForget = runNamed "gate forget" forget Render.renderForgotten Gate.forgottenExit
  where
    forget found gate = Gate.forget ForgetInput {gate, logFile = logOf found gate.name}


-- | Run a command over a named gate: the setting, the command with its
-- two stop lines, the report printed, the exit.
runNamed
    :: (ToJSON a)
    => Text
    -> (GateSetting -> NamedGate -> Eff LocalStack (Either GateError (Either NamedGateRefusal a)))
    -> (a -> Text)
    -> (a -> Exit)
    -> Shared
    -> GateName
    -> IO ()
runNamed command run render exit shared name = runLocal $ do
    found <- gateSetting command shared
    report <-
        run found NamedGate {name, recordFile = Gate.recordPath found.stateDir name}
            >>= orStop (Render.gateErrorStop command shared.profile) Gate.gateErrorExit
            >>= orStop (Render.namedGateRefusalStop command shared.profile) Gate.namedGateRefusalExit
    liftIO $ printReport shared render report
    liftIO $ finish $ exit report


-- | The gate's log path under the setting.
logOf :: GateSetting -> GateName -> FilePath
logOf found = Gate.logPath found.table.logDir found.profileName found.root
