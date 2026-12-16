{- | A report on stdout: its text, or under @--json@ the typed report as
JSON. The one place a report is printed.
-}
module Console.AgentSessionTools.Print
    ( printReport
    ) where

import Data.Aeson (ToJSON)
import Data.Text (Text)

import Data.Text.IO qualified as T

import AgentSessionTools.Cli.Types (Shared (..))
import AgentSessionTools.Render (encodeReport)


-- | Print the report as the shared options say: JSON, or its renderer's
-- text.
printReport :: (ToJSON a) => Shared -> (a -> Text) -> a -> IO ()
printReport shared render report = T.putStr $ if shared.json then encodeReport report else render report
