{- | A report on stdout: its text, or under @--json@ the typed report as
JSON ('printReport'); and the end of a command's chain, the report
printed, then the exit its function gives ('reportAndFinish'). The one
place a report is printed.
-}
module Console.AgentSessionTools.Print
    ( printReport
    , reportAndFinish
    ) where

import Data.Aeson (ToJSON)
import Data.Text (Text)

import Data.Text.IO qualified as T

import AgentSessionTools.Cli.Types (Shared (..))
import AgentSessionTools.Exit (Exit)
import AgentSessionTools.Render (encodeReport)
import Console.AgentSessionTools.Finish (finish)


-- | Print the report as the shared options say: JSON, or its renderer's
-- text.
printReport :: (ToJSON a) => Shared -> (a -> Text) -> a -> IO ()
printReport shared render report = T.putStr $ if shared.json then encodeReport report else render report


-- | Print the report ('printReport'), then exit with the code its exit
-- function gives.
reportAndFinish :: (ToJSON a) => Shared -> (a -> Text) -> (a -> Exit) -> a -> IO b
reportAndFinish shared render exitOf report = printReport shared render report >> finish (exitOf report)
