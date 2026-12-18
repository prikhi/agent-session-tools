{- | @agent-session-tools threads@: the whole review conversation of one
pull request, read before any reply or fix so a disposition follows each
thread's last word: every review thread whole with its resolution and
its line's standing, the review bodies with their states and the
conversation comments, each oldest first, in one typed report whose exit
function ('threadsExit') is beside it; the read takes a 'ThreadsInput'
(the repository, the number, which threads to keep). The one read is the
conversation read of the 'Activity' effect; the one decision here is the
selection ('selectThreads'): @--unresolved@ keeps the threads not marked
resolved, and the reviews and the comments stay. The report, the
selection and why the read failed ('ThreadsError', with its exit
function) are "AgentSessionTools.Threads.Types", exported from here as
well.
-}
module AgentSessionTools.Threads
    ( -- * The report
      ThreadsReport (..)
    , threadsExit

      -- * Running the read
    , ThreadsInput (..)
    , ThreadSelection (..)
    , threads
    , selectThreads
    , ThreadsError (..)
    , threadsErrorExit
    ) where

import Data.Bifunctor (bimap)
import Data.Functor ((<&>))
import Effectful (Eff, (:>))

import AgentSessionTools.GitHub.Activity (Conversation (..), ReviewThread (..))
import AgentSessionTools.GitHub.Effect.Activity (Activity, getConversation)
import AgentSessionTools.GitHub.Types (PullNumber, Repository, ThreadResolution (..))
import AgentSessionTools.Threads.Types
    ( ThreadSelection (..)
    , ThreadsError (..)
    , ThreadsReport (..)
    , threadsErrorExit
    , threadsExit
    )


-- | What @threads@ reads.
data ThreadsInput = ThreadsInput
    { repository :: Repository
    -- ^ The profile's repository.
    , number :: PullNumber
    -- ^ The pull request's number.
    , selection :: ThreadSelection
    -- ^ Which review threads the report keeps.
    }
    deriving stock (Eq, Show)


-- | Read the conversation, then keep the threads the selection names;
-- the reviews and the comments stay whole. Answers a 'ThreadsError' when
-- the conversation could not be read.
threads :: (Activity :> es) => ThreadsInput -> Eff es (Either ThreadsError ThreadsReport)
threads input = getConversation input.repository input.number <&> bimap ThreadsRead report
  where
    report conversation =
        ThreadsReport
            { threads = selectThreads input.selection conversation.reviewThreads
            , reviews = conversation.reviews
            , comments = conversation.comments
            }


-- | The threads a selection keeps, in their order: every one, or those
-- not marked resolved. From a resolved and an unresolved thread,
-- 'UnresolvedThreads' keeps the unresolved one alone and 'EveryThread'
-- both.
selectThreads :: ThreadSelection -> [ReviewThread] -> [ReviewThread]
selectThreads = \case
    EveryThread -> id
    UnresolvedThreads -> filter ((== Unresolved) . (.resolution))
