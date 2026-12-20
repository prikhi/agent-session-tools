{- | How one invocation ends: the process exits with the report's code
through 'AgentSessionTools.Exit.exitCode'; a stop line (a refusal or an
error) prints its one stderr line, and its next command, first; a read's
failure becomes that stop line through 'orStop', and a command's several
refusals their lines, then the one next command, through 'orStops'.
-}
module Console.AgentSessionTools.Finish
    ( finish
    , stop
    , stops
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
import AgentSessionTools.Render (Stop, renderStop, usageStop)


-- | Exit the process with the exit's code.
finish :: Exit -> IO a
finish = exitWith . exitCode


-- | Print the stop line to stderr, then exit with the exit's code.
stop :: Stop -> Exit -> IO a
stop line exit = do
    T.hPutStr stderr $ renderStop line
    finish exit


-- | Print every stop line to stderr in order (a command that refuses on
-- several pre-checks prints every refusal, then the one next command
-- the last line carries), then exit with the exit's code.
stops :: NonEmpty Stop -> Exit -> IO a
stops lines' exit = do
    mapM_ (T.hPutStr stderr . renderStop) lines'
    finish exit


-- | A command line that does not parse: its stop line, exit 2.
stopUsage :: CommandLineError -> IO a
stopUsage usage = stop (usageStop usage) (commandLineErrorExit usage)


-- | The value, or the stop line and the exit the failure stands for.
orStop :: (IOE :> es) => (e -> Stop) -> (e -> Exit) -> Either e a -> Eff es a
orStop toStop toExit = either (\failure -> liftIO $ stop (toStop failure) (toExit failure)) pure


-- | The value, or the stop lines and the exit the refusals stand for.
orStops :: (IOE :> es) => (e -> NonEmpty Stop) -> (e -> Exit) -> Either e a -> Eff es a
orStops toStops toExit = either (\refusals -> liftIO $ stops (toStops refusals) (toExit refusals)) pure
