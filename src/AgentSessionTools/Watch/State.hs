{- | The @watch@ state file @watch/\<pr\>.json@: where it lies
('watchStateFile'), its shape ('WatchState': the last poll's start; the
reported marks, written when an item was reported and never otherwise,
which are the conversation comments with each one's @updatedAt@, the
reviews and the line comments; the seen baselines, written at every
poll, which are the pull request's state, the threads with their
resolution, the head, the required checks' facts and the known mergeable
value), its codec ('watchStateCodec'), and the lookups by url
('reportedUpdatedAt', 'reviewReported', 'lineCommentReported',
'threadResolutionSeen') with the state at the poll's start ('withSince').
The vendor's facts are saved, never a bucket; the decision that reads and
rewrites the lists is "AgentSessionTools.Watch.Internal.News".
-}
module AgentSessionTools.Watch.State
    ( WatchState (..)
    , ReportedComment (..)
    , SeenThread (..)
    , SeenCheck (..)
    , watchStateFile
    , emptyWatchState
    , watchStateCodec
    , reportedUpdatedAt
    , reviewReported
    , lineCommentReported
    , threadResolutionSeen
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
-- request, so a later poll reports each item once, and what was last
-- seen of it, so a change against it is news. Lists of records, never
-- maps keyed by a wrapper, so an agent reading the file sees the keys
-- named.
data WatchState = WatchState
    { since :: Maybe UTCTime
    -- ^ The last poll's start, which the next call's window begins at;
    -- 'Nothing' before the first poll.
    , pullState :: Maybe PullState
    -- ^ The pull request's state as last seen; 'Nothing' before the
    -- first poll.
    , comments :: [ReportedComment]
    -- ^ The conversation comments reported, each with the @updatedAt@ it
    -- was reported with.
    , reviews :: [Url]
    -- ^ The reviews reported, by url alone: an edit of a review is not
    -- news.
    , lineComments :: [Url]
    -- ^ The line comments reported, by url alone: an edit of a line
    -- comment is not news.
    , threads :: [SeenThread]
    -- ^ The threads last seen, by their root comment's url, each with its
    -- resolution.
    , headSha :: Maybe Sha
    -- ^ The head as last seen; 'Nothing' before the first poll.
    , checks :: [SeenCheck]
    -- ^ The required checks as last seen: each name with the vendor's
    -- facts.
    , mergeable :: Maybe MergeableState
    -- ^ The mergeable value as last seen known: never @UNKNOWN@ (a poll
    -- that reads it keeps the value saved); 'Nothing' while no poll read
    -- a known one.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON WatchState


instance FromJSON WatchState


-- | A conversation comment as reported.
data ReportedComment = ReportedComment
    { url :: Url
    -- ^ Its anchor on the pull request's page, the comment's identity.
    , updatedAt :: UTCTime
    -- ^ Its @updatedAt@ when it was reported.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ReportedComment


instance FromJSON ReportedComment


-- | A review thread as last seen.
data SeenThread = SeenThread
    { url :: Url
    -- ^ The root comment's anchor on the pull request's page, the
    -- thread's identity.
    , resolution :: ThreadResolution
    -- ^ Its resolution when last seen.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON SeenThread


instance FromJSON SeenThread


-- | A required check as last seen: the vendor's facts, never a bucket.
data SeenCheck = SeenCheck
    { name :: CheckName
    -- ^ The check's name as the rollup shows it.
    , facts :: CheckFacts
    -- ^ A check run's progress and job, or a status context's state.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON SeenCheck


instance FromJSON SeenCheck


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


-- | The @updatedAt@ a conversation comment was reported with, by its url;
-- 'Nothing' for a comment never reported. From a state holding the url
-- @u@ reported at 09:00, the lookup of @u@ is 09:00.
reportedUpdatedAt :: Url -> WatchState -> Maybe UTCTime
reportedUpdatedAt url state = (.updatedAt) <$> find ((== url) . (.url)) state.comments


-- | Whether a review was reported, by its url.
reviewReported :: Url -> WatchState -> Bool
reviewReported url state = url `elem` state.reviews


-- | Whether a line comment was reported, by its url.
lineCommentReported :: Url -> WatchState -> Bool
lineCommentReported url state = url `elem` state.lineComments


-- | The resolution a thread was last seen with, by its root comment's
-- url; 'Nothing' for a thread never seen.
threadResolutionSeen :: Url -> WatchState -> Maybe ThreadResolution
threadResolutionSeen url state = (.resolution) <$> find ((== url) . (.url)) state.threads


-- | The state with the poll's start as its @since@, which the next
-- call's window begins at. From the empty state and 09:00, a state whose
-- since is 09:00 and nothing else set.
withSince :: UTCTime -> WatchState -> WatchState
withSince polledAt state = state {since = Just polledAt}
