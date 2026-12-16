{- | How a run ends: the process exits with the report's code through
'AgentSessionTools.Exit.exitCode'; a refusal or an error prints its one
stderr line (and its next command) first.
-}
module Console.AgentSessionTools.Finish
    ( finish
    , refuse
    , refuseUsage
    ) where

import System.Exit (exitWith)
import System.IO (stderr)

import Data.Text.IO qualified as T

import AgentSessionTools.Cli.Types (UsageError)
import AgentSessionTools.Exit (Exit (UsageError), exitCode)
import AgentSessionTools.Render (Refusal, renderRefusal, usageRefusal)


-- | Exit the process with the exit's code.
finish :: Exit -> IO a
finish = exitWith . exitCode


-- | Print the refusal to stderr, then exit with the exit's code.
refuse :: Refusal -> Exit -> IO a
refuse refusal exit = do
    T.hPutStr stderr $ renderRefusal refusal
    finish exit


-- | A command line that does not parse: its line, exit 2.
refuseUsage :: UsageError -> IO a
refuseUsage usage = refuse (usageRefusal usage) UsageError
