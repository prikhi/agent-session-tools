{- | How one invocation ends: the process exits with the report's code
through 'AgentSessionTools.Exit.exitCode'; a stop line (a refusal or an
error) prints its stderr line, or one per path when an error names
several, and its next command, first; a read's failure becomes that stop
line through 'orStop', and a command's several refusals, or an error's
several paths, their lines, then the one next command, through
'orStops'.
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


-- | The value, or the stop lines (every refusal, or every path an error
-- names, rendered in order by 'renderStops', the one next command on the
-- last) and the exit the failure stands for.
orStops :: (IOE :> es) => (e -> NonEmpty Stop) -> (e -> Exit) -> Either e a -> Eff es a
orStops toStops toExit = either (\refusals -> liftIO $ stops (toStops refusals) (toExit refusals)) pure
  where
    stops stopLines exit = do
        T.hPutStr stderr $ renderStops stopLines
        finish exit
