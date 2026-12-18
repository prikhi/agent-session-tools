{- | The @threads@ types: the report (the review threads kept, the
reviews and the conversation comments) with its exit function beside
it, which threads a run keeps ('ThreadSelection'), and why the read
failed ('ThreadsError') with its exit function beside it. The report's
element types are "AgentSessionTools.GitHub.Activity"'s.
-}
module AgentSessionTools.Threads.Types
    ( ThreadsReport (..)
    , threadsExit
    , ThreadSelection (..)
    , ThreadsError (..)
    , threadsErrorExit
    ) where

import Data.Aeson (ToJSON)
import GHC.Generics (Generic)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Activity (Comment, Review, ReviewThread)
import AgentSessionTools.GitHub.Failure (ApiFailure, apiFailureExit)


-- | The whole review conversation of one pull request, as GitHub last
-- showed it: what is read before any reply or fix.
data ThreadsReport = ThreadsReport
    { threads :: [ReviewThread]
    -- ^ The review threads the selection keeps, oldest first, each with
    -- its comments whole: the root first, then every reply; the last is
    -- the thread's word.
    , reviews :: [Review]
    -- ^ Every submitted review with its state, oldest first.
    , comments :: [Comment]
    -- ^ Every conversation comment, oldest first.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ThreadsReport


-- | A report is done, whatever it holds.
threadsExit :: ThreadsReport -> Exit
threadsExit _ = Done


-- | Which review threads a report keeps.
data ThreadSelection
    = -- | Every thread.
      EveryThread
    | -- | The threads not marked resolved: @--unresolved@.
      UnresolvedThreads
    deriving stock (Eq, Show, Bounded, Enum)


-- | Why @threads@ failed.
newtype ThreadsError = ThreadsRead
    { unThreadsRead :: ApiFailure
    -- ^ The conversation read's failure.
    }
    deriving stock (Eq, Show)


-- | The exit the read's failure stands for, through 'apiFailureExit': a
-- number naming no pull request is the caller's, the rest unreachable.
threadsErrorExit :: ThreadsError -> Exit
threadsErrorExit failure = apiFailureExit failure.unThreadsRead
