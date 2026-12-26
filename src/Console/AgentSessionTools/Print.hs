{- | A report on stdout: its text, or under @--json@ the typed report as
JSON ('printReport'); the report an error carries, printed before its
stop line ('reportOfError'); and the end of a command's chain, the
report printed, then the exit its function gives ('reportAndFinish').
The one place a report is printed.
-}
module Console.AgentSessionTools.Print
    ( printReport
    , reportOfError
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


-- | Print the report an error carries, when it carries one
-- ('printReport'), and hand the answer on unchanged, so the stop line
-- follows the report.
reportOfError :: (ToJSON r) => Shared -> (r -> Text) -> (e -> Maybe r) -> Either e a -> IO (Either e a)
reportOfError shared render reportOf answer = case answer of
    Left failure -> maybe (pure ()) (printReport shared render) (reportOf failure) >> pure answer
    Right _ -> pure answer


-- | Print the report ('printReport'), then exit with the code its exit
-- function gives.
reportAndFinish :: (ToJSON a) => Shared -> (a -> Text) -> (a -> Exit) -> a -> IO b
reportAndFinish shared render exitOf report = printReport shared render report >> finish (exitOf report)
