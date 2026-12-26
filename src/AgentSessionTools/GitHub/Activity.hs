{- | A pull request's activity, its conversation, its head's checks or its branches, as one query yields them:
the pull request's own facts (its merge state among them), its
conversation comments within a window,
its submitted reviews, its review threads whole, the timeline items
since the window and the head commit's checks ('PullActivity'), with
the reads of a timeline event (the commit it is, 'commitOf'; the force
push it is, 'forcePushOf'; the login that put the pull request in a
state, 'stateChangedBy'); the same query's comments, reviews and
threads whole with no window, the
timeline and the checks left out ('Conversation'); and the head commit's
checks with the facts their reader needs, nothing else ('HeadChecks');
and the pull request's branches and merge state alone, with no
connection ('PullBranches', where its head is, 'HeadRepository').
The values these records share with the rest of the GitHub layer
(logins, commit ids, sites, states) are in
"AgentSessionTools.GitHub.Types". A comment, a review and a thread
encode to JSON through aeson's generic encoding, since a report carries
them.
-}
module AgentSessionTools.GitHub.Activity
    ( PullActivity (..)
    , Conversation (..)
    , HeadChecks (..)
    , PullBranches (..)
    , HeadRepository (..)
    , Comment (..)
    , Review (..)
    , ReviewThread (..)
    , TimelineItem (..)
    , TimelineEvent (..)
    , commitOf
    , forcePushOf
    , stateChangedBy
    , ForcePush (..)
    , Check (..)
    , Requirement (..)
    ) where

import Data.Aeson (ToJSON)
import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)
import Data.Time (UTCTime)
import GHC.Generics (Generic)

import AgentSessionTools.GitHub.Checks (CheckFacts, CheckName)
import AgentSessionTools.GitHub.Pull (PullHead, PullState (..))
import AgentSessionTools.GitHub.Types
    ( Branch
    , CommentSite
    , LineStanding
    , Login
    , MergeStateStatus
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
    -- ^ The title, one line.
    , state :: PullState
    -- ^ Open, closed or merged.
    , readiness :: Readiness
    -- ^ Draft or ready.
    , headSha :: Sha
    -- ^ The commit the head ref points at, even once the ref is deleted.
    , base :: Branch
    -- ^ The branch it merges into.
    , mergeable :: MergeableState
    -- ^ Whether it can be merged, as GitHub last computed it.
    , mergeState :: MergeStateStatus
    -- ^ GitHub's merge state: @BEHIND@ when the head is out of date with
    -- the base, @UNKNOWN@ while GitHub computes it.
    , url :: Url
    -- ^ Its page on the web.
    , comments :: [Comment]
    -- ^ The conversation comments updated at or after the window's start,
    -- newest first by their update time.
    , reviews :: [Review]
    -- ^ Every submitted review, oldest first. A pending review is seen by
    -- its author alone and is not here.
    , reviewThreads :: [ReviewThread]
    -- ^ Every review thread, oldest first, each with its comments whole.
    , timeline :: [TimelineItem]
    -- ^ The head's commits, and its force pushes, closings, mergings and
    -- reopenings, at or after the window's start, oldest first.
    , checks :: [Check]
    -- ^ The head commit's rollup: every check run and status context on it;
    -- empty while the commit has none.
    }
    deriving stock (Eq, Show)


-- | The comments, reviews and review threads of one pull request, whole:
-- the activity query's three conversation connections with no window,
-- nothing of the timeline or the checks. Each of the three lists is
-- oldest first by creation (a review's: its submission), the decoder's
-- own sort, not GitHub's order.
data Conversation = Conversation
    { comments :: [Comment]
    -- ^ Every conversation comment, oldest first by creation.
    , reviews :: [Review]
    -- ^ Every submitted review, oldest first by submission; the pending
    -- state is left out by the query's @states@ filter.
    , reviewThreads :: [ReviewThread]
    -- ^ Every review thread, oldest first by its root comment's creation,
    -- each with its comments whole.
    }
    deriving stock (Eq, Show)


-- | The head commit's checks of one pull request, with the facts that
-- judge them: the head itself, the base branch a conflicting head would
-- merge into, and whether GitHub finds the head mergeable; the activity
-- query's checks connection with the other four connections left out.
data HeadChecks = HeadChecks
    { headSha :: Sha
    -- ^ The commit the head ref points at, whose rollup this is.
    , base :: Branch
    -- ^ The branch the pull request merges into.
    , mergeable :: MergeableState
    -- ^ Whether it can be merged, as GitHub last computed it; @UNKNOWN@
    -- while GitHub has not computed it, which a read does not settle.
    , checks :: [Check]
    -- ^ The head commit's rollup: every check run and status context on
    -- it, in the rollup's order; empty while the commit has none.
    }
    deriving stock (Eq, Show)


-- | A pull request's branches and its merge state, nothing else: what an
-- update of its branch reads.
data PullBranches = PullBranches
    { state :: PullState
    -- ^ Open, closed or merged.
    , head :: PullHead
    -- ^ The head branch, as its own repository names it, and its commit.
    , headRepository :: HeadRepository
    -- ^ Whether the head branch is in this repository.
    , base :: Branch
    -- ^ The branch the pull request merges into.
    , mergeState :: MergeStateStatus
    -- ^ GitHub's merge state, @BEHIND@ and @DIRTY@ among its values.
    }
    deriving stock (Eq, Show)


-- | Where a pull request's head branch is (@isCrossRepository@ on the
-- reference's @PullRequest@ object).
data HeadRepository
    = -- | In the repository the pull request is in.
      HeadInThisRepository
    | -- | In another one: a fork's branch.
      HeadInAnotherRepository
    deriving stock (Eq, Show, Bounded, Enum)


-- | A comment in the conversation or in a review thread.
data Comment = Comment
    { by :: Login
    -- ^ The author; @ghost@ when the account was deleted.
    , at :: UTCTime
    -- ^ When it was created.
    , updatedAt :: UTCTime
    -- ^ When it was last edited; its creation time while never edited.
    , body :: Text
    -- ^ The comment's text.
    , url :: Url
    -- ^ Its anchor on the pull request's page.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Comment


-- | A submitted review: its verdict and its own body. Its line comments
-- are the comments of the threads.
data Review = Review
    { by :: Login
    -- ^ The reviewer; @ghost@ when the account was deleted.
    , at :: UTCTime
    -- ^ When it was submitted.
    , state :: ReviewState
    -- ^ Its state: approved, changes requested, commented or dismissed
    -- (GitHub's review state).
    , body :: Text
    -- ^ The review's own text.
    , commit :: Sha
    -- ^ The head the review was made on.
    , url :: Url
    -- ^ Its anchor on the pull request's page.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Review


-- | One review thread: where it sits in the diff and every comment in it.
data ReviewThread = ReviewThread
    { site :: CommentSite
    -- ^ The file and line the thread is on.
    , resolution :: ThreadResolution
    -- ^ Whether it was marked resolved, and by whom when GitHub names
    -- the resolver.
    , standing :: LineStanding
    -- ^ Whether its line survived later pushes.
    , comments :: NonEmpty Comment
    -- ^ The root first, then every reply, oldest first; the last is the
    -- thread's latest reply.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ReviewThread


-- | One thing that happened on the pull request, and when.
data TimelineItem = TimelineItem
    { at :: UTCTime
    -- ^ A commit's committed date; an event's time.
    , event :: TimelineEvent
    -- ^ What happened.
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


-- | The commit an event is, when it is one. From @Committed a@ it is
-- @Just a@; from a force push, 'Nothing'.
commitOf :: TimelineEvent -> Maybe Sha
commitOf = \case
    Committed sha -> Just sha
    ForcePushed _ -> Nothing
    ClosedBy _ -> Nothing
    MergedBy _ -> Nothing
    ReopenedBy _ -> Nothing


-- | The force push an event is, when it is one. From @ForcePushed push@
-- it is @Just push@; from a commit, 'Nothing'.
forcePushOf :: TimelineEvent -> Maybe ForcePush
forcePushOf = \case
    ForcePushed push -> Just push
    Committed _ -> Nothing
    ClosedBy _ -> Nothing
    MergedBy _ -> Nothing
    ReopenedBy _ -> Nothing


-- | The login that put the pull request into the state, when the event
-- is that change: a closing for 'Closed', a merging for 'Merged', a
-- reopening for 'Open'; 'Nothing' for any other event. From 'Merged' and
-- @MergedBy example-user@ it is @Just example-user@; from 'Merged' and a
-- closing, 'Nothing'.
stateChangedBy :: PullState -> TimelineEvent -> Maybe Login
stateChangedBy state = \case
    ClosedBy by | state == Closed -> Just by
    MergedBy by | state == Merged -> Just by
    ReopenedBy by | state == Open -> Just by
    ClosedBy _ -> Nothing
    MergedBy _ -> Nothing
    ReopenedBy _ -> Nothing
    Committed _ -> Nothing
    ForcePushed _ -> Nothing


-- | A force push of the head: who pushed, and the head before and after.
data ForcePush = ForcePush
    { by :: Login
    -- ^ The pusher; @ghost@ when the account was deleted.
    , from :: Sha
    -- ^ The head before the push.
    , to :: Sha
    -- ^ The head after it.
    }
    deriving stock (Eq, Show)


-- | One check on the head commit's rollup.
data Check = Check
    { name :: CheckName
    -- ^ The check's name as the rollup shows it.
    , facts :: CheckFacts
    -- ^ A check run's facts, or a status context's state.
    , requirement :: Requirement
    -- ^ Whether branch protection requires it.
    , url :: Maybe Url
    -- ^ A check run's details page, or a status context's target; Nothing
    -- when the context names none.
    }
    deriving stock (Eq, Show)


-- | Whether the pull request's branch protection requires the check to
-- pass before merging.
data Requirement
    = -- | Required by branch protection.
      Required
    | -- | Not required.
      Optional
    deriving stock (Eq, Show, Bounded, Enum)
