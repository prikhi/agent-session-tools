{- | The executable: parse the command line and hand the invocation to its
command's wiring module ("Console.AgentSessionTools.Command.*"), nothing
else. Each wiring module reads what its command needs, runs it under the
stack, prints and exits with the report's code.
-}
module Console.AgentSessionTools.Main
    ( run
    ) where

import System.Environment (getArgs)

import AgentSessionTools.Cli (parseArgs)
import AgentSessionTools.Cli.Types (Command (..), Invocation (..), Parsed (..))
import Console.AgentSessionTools.Command.Doctor qualified as Doctor
import Console.AgentSessionTools.Finish (refuseUsage)


-- | Run the tool with the process's arguments.
run :: IO ()
run =
    getArgs >>= \args -> case parseArgs args of
        Left usage -> refuseUsage usage
        Right (ShowText text) -> putStr text
        Right (Run invocation) -> dispatch invocation


-- | Each command to its wiring module.
dispatch :: Invocation -> IO ()
dispatch Invocation {shared, command} = case command of
    Doctor -> Doctor.runDoctor shared
    Scan -> Doctor.runScan shared
