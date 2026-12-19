{- | The @watch@ state file @watch/\<pr\>.json@: where it lies
('watchStateFile'), its shape ('WatchState': the last poll's start, the
pull request's state, the comments reported with each one's @updatedAt@,
the reviews and line comments reported, the threads with their last
reported resolution, the last head, the required checks' facts and the
last known mergeable value), its codec, and the helpers over its shape
(what is saved for a url, the state with the poll's start set). The
vendor's facts are saved, never a bucket; the decision that reads and
rewrites the lists is "AgentSessionTools.Watch.Internal.News".
-}
module AgentSessionTools.Watch.State
    ( WatchState (..)
    , SeenComment (..)
    , SeenThread (..)
    , SavedCheck (..)
    , watchStateFile
    , emptyWatchState
    , watchStateCodec
    , commentSeenAt
    , reviewReported
    , lineCommentReported
    , threadResolutionSaved
    , withSince
    ) where

import Data.Aeson (FromJSON, ToJSON)
import Data.List (find)
import Data.Time (UTCTime)
import GHC.Generics (Generic)
import System.FilePath ((</>))

import AgentSessionTools.GitHub.Checks (CheckFacts, CheckName)
import AgentSessionTools.GitHub.Pull (PullState)
import AgentSessionTools.GitHub.Types (MergeableState, PullNumber (..), Sha, ThreadResolution, Url)
import AgentSessionTools.State (StateCodec, StateDir, recordCodec, stateFilePath)


-- | The state file @watch/\<pr\>.json@: what was reported of one pull
-- request, so a later poll reports each item once. Lists of records,
-- never maps keyed by a wrapper, so an agent reading the file sees the
-- keys named.
data WatchState = WatchState
    { since :: Maybe UTCTime
    -- ^ The last poll's start, which the next call's window begins at;
    -- 'Nothing' before the first poll.
    , pullState :: Maybe PullState
    -- ^ The pull request's state as last read; 'Nothing' before the
    -- first poll.
    , comments :: [SeenComment]
    -- ^ The conversation comments reported, each with the @updatedAt@ it
    -- was last seen with.
    , reviews :: [Url]
    -- ^ The reviews reported, by url.
    , lineComments :: [Url]
    -- ^ The line comments reported, by url.
    , threads :: [SeenThread]
    -- ^ The threads seen, by their root comment's url, each with the
    -- resolution last reported.
    , headSha :: Maybe Sha
    -- ^ The head as last reported; 'Nothing' before the first poll.
    , checks :: [SavedCheck]
    -- ^ The required checks as last reported: each name with the
    -- vendor's facts.
    , mergeable :: Maybe MergeableState
    -- ^ The mergeable value as last known; never @UNKNOWN@, which is not
    -- saved over a known value; 'Nothing' while no poll knew it.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON WatchState


instance FromJSON WatchState


-- | A conversation comment as reported.
data SeenComment = SeenComment
    { url :: Url
    -- ^ Its anchor, the comment's identity.
    , updatedAt :: UTCTime
    -- ^ Its @updatedAt@ when last seen; a later one on a bot's comment is
    -- an edit.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON SeenComment


instance FromJSON SeenComment


-- | A review thread as last seen.
data SeenThread = SeenThread
    { url :: Url
    -- ^ The root comment's anchor, the thread's one handle.
    , resolution :: ThreadResolution
    -- ^ Its resolution when last seen.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON SeenThread


instance FromJSON SeenThread


-- | A required check as last reported: the vendor's facts, never a
-- bucket.
data SavedCheck = SavedCheck
    { name :: CheckName
    -- ^ The check's name as the rollup shows it.
    , facts :: CheckFacts
    -- ^ A check run's progress and job, or a status context's state.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON SavedCheck


instance FromJSON SavedCheck


-- | Where a pull request's watch state lies: @watch/\<pr\>.json@ under
-- the state dir, the one spelling of the path. From the state dir @/s@
-- and pull request 7 it is @/s/watch/7.json@.
watchStateFile :: StateDir -> PullNumber -> FilePath
watchStateFile stateDir number = stateFilePath stateDir $ "watch" </> (show number.unPullNumber <> ".json")


-- | The state before any poll: a file not written yet.
emptyWatchState :: WatchState
emptyWatchState =
    WatchState
        { since = Nothing
        , pullState = Nothing
        , comments = []
        , reviews = []
        , lineComments = []
        , threads = []
        , headSha = Nothing
        , checks = []
        , mergeable = Nothing
        }


-- | The state file: version 1, then the state's fields as its JSON form
-- has them ('recordCodec'). From the empty state the file reads
-- @{"version":1,"since":null,"pullState":null,"comments":[],...}@.
watchStateCodec :: StateCodec WatchState
watchStateCodec = recordCodec 1


-- | The @updatedAt@ a reported conversation comment was last seen with,
-- by its url; 'Nothing' for a comment not reported. From a state holding
-- the url @u@ at 09:00, the lookup of @u@ is 09:00.
commentSeenAt :: Url -> WatchState -> Maybe UTCTime
commentSeenAt url state = (.updatedAt) <$> find ((== url) . (.url)) state.comments


-- | Whether a review was reported, by its url.
reviewReported :: Url -> WatchState -> Bool
reviewReported url state = url `elem` state.reviews


-- | Whether a line comment was reported, by its url.
lineCommentReported :: Url -> WatchState -> Bool
lineCommentReported url state = url `elem` state.lineComments


-- | The resolution a thread was last seen with, by its root comment's
-- url; 'Nothing' for a thread not seen.
threadResolutionSaved :: Url -> WatchState -> Maybe ThreadResolution
threadResolutionSaved url state = (.resolution) <$> find ((== url) . (.url)) state.threads


-- | The state with the poll's start as its @since@, which the next
-- call's window begins at. From the empty state and 09:00, a state whose
-- since is 09:00 and nothing else set.
withSince :: UTCTime -> WatchState -> WatchState
withSince polledAt state = state {since = Just polledAt}
