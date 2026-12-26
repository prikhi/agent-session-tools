{- | The @watch@ state file @watch/\<pr\>.json@: where it lies
('watchStateFile'), its shape ('WatchState', with 'ReportedComment',
'SeenThread' and 'SeenCheck'), the state before any poll
('emptyWatchState'), its codec ('watchStateCodec'), the lookups by url
('commentReportedAt', 'reviewReported', 'lineCommentReported',
'threadSeenResolution'), and 'withSince', the state with a window start
as its @since@. The shape holds three things: the next window's start;
the reported marks, written when an item is reported and never
otherwise (the conversation comments, each with its @updatedAt@, the
reviews, the line comments and the head the last @behind@ item was
reported at); and the seen baselines, taken at every poll that read the
pull request and written at the run's end (the pull request's state, the threads with their
resolution, the head, the required checks' facts and the known
mergeable value). The vendor's facts are saved, never a bucket
('AgentSessionTools.GitHub.Checks.Bucket'), since a bucket is computed
from the facts ('AgentSessionTools.GitHub.Checks.bucketOf') and nothing
is stored that another value determines.
-}
module AgentSessionTools.Watch.State
    ( WatchState (..)
    , ReportedComment (..)
    , SeenThread (..)
    , SeenCheck (..)
    , watchStateFile
    , emptyWatchState
    , watchStateCodec
    , commentReportedAt
    , reviewReported
    , lineCommentReported
    , threadSeenResolution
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
    -- ^ The window start the next call begins at: the whole second
    -- before the start of the last poll that read the pull request
    -- ('AgentSessionTools.Watch.Internal.Window.secondBefore');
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
    -- ^ The last known mergeable value: a poll that reads @UNKNOWN@
    -- keeps the saved value; 'Nothing' until a poll reads a known one.
    , behindReportedHead :: Maybe Sha
    -- ^ The head the last @behind@ item was reported at (a mark, written
    -- when that item is reported and never otherwise); 'Nothing' until
    -- one is reported, and when the file holds no such key.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON WatchState


-- | The fields by name, through aeson's generic decoding; a 'Maybe'
-- field absent from the file reads as 'Nothing' (aeson 2.2's
-- @Data.Aeson@: @defaultOptions@ sets @allowOmittedFields@, which fills
-- a missing field with its @omittedField@, @Nothing@ for a 'Maybe'), so
-- a version-1 file without @behindReportedHead@ reads as no @behind@ item
-- reported.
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
        , behindReportedHead = Nothing
        }


-- | The state file: version 1, then the state's fields as its JSON form
-- has them ('recordCodec'). From the empty state the file reads
-- @{"version":1,"since":null,"pullState":null,"comments":[],...}@; a
-- version-1 file without the optional @behindReportedHead@ reads too.
watchStateCodec :: StateCodec WatchState
watchStateCodec = recordCodec 1


-- | The @updatedAt@ a conversation comment was reported with, by its url;
-- 'Nothing' for a comment never reported. From a state holding the url
-- @u@ reported at 09:00, the lookup of @u@ is 09:00.
commentReportedAt :: Url -> WatchState -> Maybe UTCTime
commentReportedAt url state = (.updatedAt) <$> find ((== url) . (.url)) state.comments


-- | Whether a review was reported, by its url.
reviewReported :: Url -> WatchState -> Bool
reviewReported url state = url `elem` state.reviews


-- | Whether a line comment was reported, by its url.
lineCommentReported :: Url -> WatchState -> Bool
lineCommentReported url state = url `elem` state.lineComments


-- | The resolution a thread was last seen with, by its root comment's
-- url; 'Nothing' for a thread never seen.
threadSeenResolution :: Url -> WatchState -> Maybe ThreadResolution
threadSeenResolution url state = (.resolution) <$> find ((== url) . (.url)) state.threads


-- | The state with the time given as its @since@, the window start the
-- next call begins at. From the empty state and 08:59:59, a state whose
-- since is 08:59:59 and nothing else set.
withSince :: UTCTime -> WatchState -> WatchState
withSince start state = state {since = Just start}
