{- | A pull request's activity as the one GraphQL query yields it, decoded
by "AgentSessionTools.GitHub.Internal.Wire.Activity": the pull request's
own facts, its conversation comments within a window, its submitted
reviews, its review threads whole, the timeline items since the window
and the head commit's checks. The values these records share with the
rest of the GitHub layer (logins, commit ids, sites, states) are in
"AgentSessionTools.GitHub.Types".
-}
module AgentSessionTools.GitHub.Activity
    ( PullActivity (..)
    , Comment (..)
    , Review (..)
    , Thread (..)
    , TimelineItem (..)
    , TimelineEvent (..)
    , ForcePush (..)
    , Check (..)
    , Requirement (..)
    ) where

import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)
import Data.Time (UTCTime)

import AgentSessionTools.GitHub.Pull (PullState)
import AgentSessionTools.GitHub.Types
    ( Branch
    , CheckFacts
    , CheckName
    , CommentSite
    , LineStanding
    , Login
    , MergeableState
    , Readiness
    , ReviewState
    , Sha
    , ThreadResolution
    , Url
    )


-- | One pull request's activity, as GitHub last showed it.
data PullActivity = PullActivity
    { title :: Text
    , state :: PullState
    , readiness :: Readiness
    , headSha :: Sha
    -- ^ The commit the head ref points at, even once the ref is deleted.
    , base :: Branch
    , mergeable :: MergeableState
    , url :: Url
    , comments :: [Comment]
    -- ^ The conversation comments updated at or after the window's start,
    -- newest first by their update time.
    , reviews :: [Review]
    -- ^ Every submitted review, oldest first. A pending review is seen by
    -- its author alone and is not here.
    , threads :: [Thread]
    -- ^ Every review thread, oldest first, each with its comments whole.
    , timeline :: [TimelineItem]
    -- ^ The head's commits, and its force pushes, closings, mergings and
    -- reopenings, at or after the window's start, oldest first.
    , checks :: [Check]
    -- ^ The head commit's rollup: every check run and status context on it;
    -- empty while the commit has none.
    }
    deriving stock (Eq, Show)


-- | A comment in the conversation or in a review thread.
data Comment = Comment
    { by :: Login
    -- ^ The author; @ghost@ when the account was deleted.
    , at :: UTCTime
    -- ^ When it was created.
    , updatedAt :: UTCTime
    -- ^ When it was last edited; its creation time while never edited.
    , body :: Text
    , url :: Url
    }
    deriving stock (Eq, Show)


-- | A submitted review: its verdict and its own body. Its line comments
-- are the comments of the threads.
data Review = Review
    { by :: Login
    -- ^ The reviewer; @ghost@ when the account was deleted.
    , at :: UTCTime
    -- ^ When it was submitted.
    , state :: ReviewState
    , body :: Text
    , commit :: Sha
    -- ^ The head the review was made on.
    , url :: Url
    }
    deriving stock (Eq, Show)


-- | One review thread: where it sits in the diff and every comment in it.
data Thread = Thread
    { site :: CommentSite
    , resolution :: ThreadResolution
    , standing :: LineStanding
    , resolvedBy :: Maybe Login
    -- ^ Who resolved it; Nothing while it is unresolved.
    , comments :: NonEmpty Comment
    -- ^ The root first, then every reply, oldest first; the last is the
    -- thread's word.
    }
    deriving stock (Eq, Show)


-- | One thing that happened on the pull request, and when.
data TimelineItem = TimelineItem
    { at :: UTCTime
    -- ^ A commit's committed date; an event's time.
    , event :: TimelineEvent
    }
    deriving stock (Eq, Show)


-- | What happened on the pull request.
data TimelineEvent
    = -- | A commit on the head branch that the base lacks.
      Committed Sha
    | -- | The head was force-pushed.
      ForcePushed ForcePush
    | -- | The pull request was closed without merging, by the login.
      ClosedBy Login
    | -- | The pull request was merged, by the login.
      MergedBy Login
    | -- | The pull request was reopened, by the login.
      ReopenedBy Login
    deriving stock (Eq, Show)


-- | A force push of the head: who pushed, and the head before and after.
data ForcePush = ForcePush
    { by :: Login
    -- ^ The pusher; @ghost@ when the account was deleted.
    , from :: Sha
    , to :: Sha
    }
    deriving stock (Eq, Show)


-- | One check on the head commit's rollup.
data Check = Check
    { name :: CheckName
    , facts :: CheckFacts
    , requirement :: Requirement
    , url :: Maybe Url
    -- ^ A check run's details page, or a status context's target; Nothing
    -- when the context names none.
    }
    deriving stock (Eq, Show)


-- | Whether the pull request's branch protection requires the check to
-- pass before merging.
data Requirement
    = Required
    | Optional
    deriving stock (Eq, Show, Bounded, Enum)
