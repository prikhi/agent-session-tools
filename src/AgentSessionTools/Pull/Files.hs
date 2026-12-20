{- | @agent-session-tools pr files@: every file a pull request changes,
past GitHub's per-page cut (every page fetched by the request layer),
in one typed report. The one read is 'getFiles' of the 'Pulls' effect.
The types are "AgentSessionTools.Pull.Types", the errors
"AgentSessionTools.Pull.Failure".
-}
module AgentSessionTools.Pull.Files
    ( FilesInput (..)
    , listFiles
    ) where

import Data.Bifunctor (bimap)
import Data.Functor ((<&>))
import Effectful (Eff, (:>))

import AgentSessionTools.GitHub.Effect.Pulls (Pulls, getFiles)
import AgentSessionTools.GitHub.Types (PullNumber, Repository)
import AgentSessionTools.Pull.Failure (PullError (..))
import AgentSessionTools.Pull.Types (PullFilesReport (..))


-- | What @files@ reads.
data FilesInput = FilesInput
    { repository :: Repository
    -- ^ The repository the command's profile names.
    , number :: PullNumber
    -- ^ The pull request's number.
    }
    deriving stock (Eq, Show)


-- | The files report of one pull request: every file it changes, in
-- GitHub's order; a 'PullError' when the listing could not be read.
listFiles :: (Pulls :> es) => FilesInput -> Eff es (Either PullError PullFilesReport)
listFiles input =
    getFiles input.repository input.number
        <&> bimap PullReadFailed (\files -> PullFilesReport {number = input.number, files})
