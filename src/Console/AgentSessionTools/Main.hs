{- | The executable: parse the command line and hand the invocation to its
command's wiring module ("Console.AgentSessionTools.Command.*"), nothing
else. Until the command line exists, a placeholder: one line on stderr and
the usage exit.
-}
module Console.AgentSessionTools.Main
    ( run
    ) where

import System.Exit (exitWith)
import System.IO (hPutStrLn, stderr)

import AgentSessionTools.Exit (Exit (UsageError), exitCode)


-- | Run the tool with the process's arguments.
run :: IO ()
run = do
    hPutStrLn stderr "agent-session-tools: no commands yet; see --help once the command line exists"
    exitWith $ exitCode UsageError
