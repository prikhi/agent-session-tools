{- | How a run ends: the process exits with the report's code through
'AgentSessionTools.Exit.exitCode'; a stop line (a refusal or an error)
prints its one stderr line, and its next command, first.
-}
module Console.AgentSessionTools.Finish
    ( finish
    , stop
    , stopUsage
    ) where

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


-- | A command line that does not parse: its stop line, exit 2.
stopUsage :: CommandLineError -> IO a
stopUsage usage = stop (usageStop usage) (commandLineErrorExit usage)
