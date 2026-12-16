-- | The executable's entry: the tool's run.
module Main (main) where

import Console.AgentSessionTools.Main qualified


-- | Run the tool.
main :: IO ()
main = Console.AgentSessionTools.Main.run
