{- | How one invocation ends: the process exits with the report's code
through 'AgentSessionTools.Exit.exitCode'. Before the exit, a stop
prints its stderr lines, one per refusal or one per path an error names,
then its next command. 'orStop' turns a read's failure into its stop
line; 'orStops' turns several refusals, or an error's several paths,
into their lines, then the one next command.
-}
module Console.AgentSessionTools.Finish
    ( finish
    , stop
    , stopUsage
    , orStop
    , orStops
    ) where

import Data.List.NonEmpty (NonEmpty)
import Effectful (Eff, IOE, liftIO, (:>))
import System.Exit (exitWith)
import System.IO (stderr)

import Data.Text.IO qualified as T

import AgentSessionTools.Cli.Types (CommandLineError, commandLineErrorExit)
import AgentSessionTools.Exit (Exit, exitCode)
import AgentSessionTools.Render (Stop, renderStop, renderStops, usageStop)


-- | Exit the process with the exit's code.
finish :: Exit -> IO a
finish = exitWith . exitCode


-- | Print the stop line to stderr, then exit with the exit's code.
stop :: Stop -> Exit -> IO a
stop line exit = do
    T.hPutStr stderr $ renderStop line
    finish exit


-- | A command line that does not parse: its stop line, exit 2.
stopUsage :: CommandLineError -> IO a
stopUsage usage = stop (usageStop usage) (commandLineErrorExit usage)


-- | The value, or the stop line and the exit the failure stands for.
orStop :: (IOE :> es) => (e -> Stop) -> (e -> Exit) -> Either e a -> Eff es a
orStop toStop toExit = either (\failure -> liftIO $ stop (toStop failure) (toExit failure)) pure


-- | The value, or the stop lines (one per refusal, or one per path an
-- error names, rendered in order by 'renderStops', the one next command
-- on the last) and the exit the failure stands for.
orStops :: (IOE :> es) => (e -> NonEmpty Stop) -> (e -> Exit) -> Either e a -> Eff es a
orStops toStops toExit = either (\failure -> liftIO $ stops (toStops failure) (toExit failure)) pure
  where
    stops stopLines exit = do
        T.hPutStr stderr $ renderStops stopLines
        finish exit
