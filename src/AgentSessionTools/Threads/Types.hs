{- | The @threads@ types: the report ('ThreadsReport') with its exit
function 'threadsExit' beside it; which threads a run keeps
('ThreadSelection') with the selection 'selectThreads' beside it; and why
the read failed ('ThreadsError') with its exit function 'threadsErrorExit'
beside it. The report's element types live in
"AgentSessionTools.GitHub.Activity".
-}
module AgentSessionTools.Threads.Types
    ( ThreadsReport (..)
    , threadsExit
    , ThreadSelection (..)
    , selectThreads
    , ThreadsError (..)
    , threadsErrorExit
    ) where

import Data.Aeson (ToJSON)
import GHC.Generics (Generic)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Activity (Comment, Review, ReviewThread (..))
import AgentSessionTools.GitHub.Failure (ApiFailure, apiFailureExit)
import AgentSessionTools.GitHub.Types (ThreadResolution (..))


-- | The @threads@ report: the review threads the selection keeps, with
-- every submitted review and every conversation comment.
data ThreadsReport = ThreadsReport
    { reviewThreads :: [ReviewThread]
    -- ^ The review threads the selection keeps, oldest first, each with
    -- its comments whole: the root first, then every reply; the last is
    -- the thread's latest reply.
    , reviews :: [Review]
    -- ^ Every submitted review with its state, oldest first.
    , comments :: [Comment]
    -- ^ Every conversation comment, oldest first.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ThreadsReport


-- | A report is done, whatever it holds: every report type carries an
-- exit function ("AgentSessionTools.Exit"), and a threads report has no
-- failing state.
threadsExit :: ThreadsReport -> Exit
threadsExit _ = Done


-- | Which review threads a report keeps.
data ThreadSelection
    = -- | Every thread.
      EveryThread
    | -- | Only the threads not marked resolved: @--unresolved@.
      UnresolvedThreads
    deriving stock (Eq, Show, Bounded, Enum)


-- | The threads a selection keeps, in their order: every one, or only
-- those not marked resolved. From a resolved and an unresolved thread,
-- 'UnresolvedThreads' keeps the unresolved one and 'EveryThread' both.
selectThreads :: ThreadSelection -> [ReviewThread] -> [ReviewThread]
selectThreads = \case
    EveryThread -> id
    UnresolvedThreads -> filter ((== Unresolved) . (.resolution))


-- | Why @threads@ failed.
newtype ThreadsError
    = -- | The conversation read failed.
      ConversationUnread
      { unConversationUnread :: ApiFailure
    -- ^ The read's failure.
      }
    deriving stock (Eq, Show)


-- | The exit the read's failure stands for, through 'apiFailureExit':
-- 'UsageError' or 'Unreachable'.
threadsErrorExit :: ThreadsError -> Exit
threadsErrorExit failure = apiFailureExit failure.unConversationUnread
