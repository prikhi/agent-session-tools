{- | The @pr@ state file @pulls/\<pr\>.json@: where it lies
('pullStateFile'), its shape ('SavedBody': the body as GitHub last
returned it, exact, its line ends and trailing spaces kept) and its
codec ('pullStateCodec'). A later replace compares GitHub's current
body with the saved one by equality, refusing a body that moved under
another writer; no hash is kept: the thing compared is the thing saved.
-}
module AgentSessionTools.Pull.State
    ( SavedBody (..)
    , pullStateFile
    , pullStateCodec
    ) where

import Data.Aeson (FromJSON, ToJSON)
import Data.Text (Text)
import GHC.Generics (Generic)
import System.FilePath ((</>))

import AgentSessionTools.GitHub.Types (PullNumber (..))
import AgentSessionTools.State (StateCodec, StateDir, recordCodec, stateFilePath)


-- | The state file @pulls/\<pr\>.json@: the body as GitHub last returned
-- it, exact (its line ends and trailing spaces kept), since the next
-- replace compares GitHub's body with it by equality.
newtype SavedBody = SavedBody {body :: Text}
    deriving stock (Eq, Show, Generic)


instance ToJSON SavedBody


instance FromJSON SavedBody


-- | Where a pull request's saved body lies: @pulls/\<pr\>.json@ under
-- the state dir; this is the only place the path is spelled. From the
-- state dir @/s@ and pull request 7 it is @/s/pulls/7.json@.
pullStateFile :: StateDir -> PullNumber -> FilePath
pullStateFile stateDir number = stateFilePath stateDir $ "pulls" </> (show number.unPullNumber <> ".json")


-- | The state file: version 1, then the body ('recordCodec'). From a
-- saved body @"A body.\\n"@ the file reads
-- @{"version":1,"body":"A body.\\n"}@.
pullStateCodec :: StateCodec SavedBody
pullStateCodec = recordCodec 1
