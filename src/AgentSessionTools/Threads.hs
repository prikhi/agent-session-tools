{- | @agent-session-tools threads@: one pull request's review threads
whole, its submitted reviews and its conversation comments, each oldest
first, in one typed report. The one read is 'getConversation' of the
'Activity' effect. The one decision is the selection: 'UnresolvedThreads'
(@--unresolved@) keeps the threads not marked resolved. The report, the
selection and the error live in "AgentSessionTools.Threads.Types".
-}
module AgentSessionTools.Threads
    ( -- * The report
      ThreadsReport (..)
    , threadsExit

      -- * Running the read
    , ThreadsInput (..)
    , ThreadSelection (..)
    , threads
    , ThreadsError (..)
    , threadsErrorExit
    ) where

import Data.Bifunctor (bimap)
import Data.Functor ((<&>))
import Effectful (Eff, (:>))

import AgentSessionTools.GitHub.Activity (Conversation (..))
import AgentSessionTools.GitHub.Effect.Activity (Activity, getConversation)
import AgentSessionTools.GitHub.Types (PullNumber, Repository)
import AgentSessionTools.Threads.Types
    ( ThreadSelection (..)
    , ThreadsError (..)
    , ThreadsReport (..)
    , selectThreads
    , threadsErrorExit
    , threadsExit
    )


-- | What @threads@ reads.
data ThreadsInput = ThreadsInput
    { repository :: Repository
    -- ^ The repository the run's profile names.
    , number :: PullNumber
    -- ^ The pull request's number.
    , selection :: ThreadSelection
    -- ^ Which review threads the report keeps.
    }
    deriving stock (Eq, Show)


-- | The threads report of one pull request: the review threads the
-- selection keeps, with the reviews and the comments whole; a
-- 'ThreadsError' when the conversation could not be read. The
-- conversation is read once, through 'getConversation'.
threads :: (Activity :> es) => ThreadsInput -> Eff es (Either ThreadsError ThreadsReport)
threads input = getConversation input.repository input.number <&> bimap ConversationUnread report
  where
    report conversation =
        ThreadsReport
            { reviewThreads = selectThreads input.selection conversation.reviewThreads
            , reviews = conversation.reviews
            , comments = conversation.comments
            }
