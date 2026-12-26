{- | The @pr@ state files. @pulls/\<pr\>.json@: where it lies
('pullStateFile'), its shape ('SavedBody': the body as GitHub last
returned it, exact, its line ends and trailing spaces kept) and its
codec ('pullStateCodec'). A later replace compares GitHub's current
body with the saved one by equality, refusing a body that moved under
another writer; no hash is kept: the thing compared is the thing saved.
@updates/\<pr\>.json@: where it lies ('updateStateFile'), its shape
('SavedShow': the two tips @pr update@ last showed, the worktree's
@HEAD@ it read, and what the base gained, whole) and its codec
('updateStateCodec'). A later update merges and pushes only when the
tips it fetched and the @HEAD@ it read are the saved ones, by equality.
-}
module AgentSessionTools.Pull.State
    ( SavedBody (..)
    , pullStateFile
    , pullStateCodec
    , SavedShow (..)
    , updateStateFile
    , updateStateCodec
    ) where

import Data.Aeson (FromJSON, ToJSON)
import Data.Text (Text)
import GHC.Generics (Generic)
import System.FilePath ((</>))

import AgentSessionTools.GitHub.Types (PullNumber (..), Sha)
import AgentSessionTools.Pull.Update.Types (BaseGained)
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


-- | The state file @updates/\<pr\>.json@: the tips of the base and of
-- the remote head branch that the last show read, the worktree's @HEAD@
-- it read, and what the base gained as it showed it, whole. The next
-- update merges and pushes only when its fetch reads the same two tips
-- and the worktree's @HEAD@ is the same.
data SavedShow = SavedShow
    { baseTip :: Sha
    -- ^ @origin/\<base\>@ as the show read it.
    , headTip :: Sha
    -- ^ @origin/\<head\>@ as the show read it.
    , localHead :: Sha
    -- ^ The worktree's @HEAD@ as the show read it.
    , gained :: BaseGained
    -- ^ What the base gained, as shown.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON SavedShow


instance FromJSON SavedShow


-- | Where a pull request's last show lies: @updates/\<pr\>.json@ under
-- the state dir; this is the only place the path is spelled. From the
-- state dir @/s@ and pull request 7 it is @/s/updates/7.json@.
updateStateFile :: StateDir -> PullNumber -> FilePath
updateStateFile stateDir number = stateFilePath stateDir $ "updates" </> (show number.unPullNumber <> ".json")


-- | The state file: version 1, then the tips, @HEAD@ and what the base
-- gained ('recordCodec'). From the tips @a...@ and @b...@ and @HEAD@
-- @c...@ the file reads
-- @{"version":1,"baseTip":"a...","headTip":"b...","localHead":"c...","gained":{...}}@.
updateStateCodec :: StateCodec SavedShow
updateStateCodec = recordCodec 1
