{- | Decoders from the conversation read's reply into a 'Conversation'.
The first reply's three connections, each read by the per-connection
page decoder of "AgentSessionTools.GitHub.Internal.Wire.Activity", and
the conversation ("AgentSessionTools.GitHub.Activity") from their nodes
whole, each of its three lists sorted oldest first. The query is beside
its interpreter in "AgentSessionTools.GitHub.Effect.Activity".
-}
module AgentSessionTools.GitHub.Internal.Wire.Conversation
    ( ConversationReply (..)
    , decodeConversationReply
    , conversationOf
    ) where

import Data.Aeson (Value)
import Data.Aeson.Types (Parser)
import Data.List (sortOn)

import Data.List.NonEmpty qualified as NE

import AgentSessionTools.GitHub.Activity (Comment (..), Conversation (..), Review (..), ReviewThread (..))
import AgentSessionTools.GitHub.Internal.Http.Paging (Connection)
import AgentSessionTools.GitHub.Internal.Wire.Activity
    ( decodeCommentsPage
    , decodeReviewThreadsPage
    , decodeReviewsPage
    )


-- | The first reply to the conversation read: the first page of each of
-- its three connections.
data ConversationReply = ConversationReply
    { comments :: Connection Comment
    -- ^ The first page of the conversation comments, newest first by
    -- update time as the query orders them.
    , reviews :: Connection Review
    -- ^ The first page of the submitted reviews.
    , reviewThreads :: Connection ReviewThread
    -- ^ The first page of the review threads.
    }
    deriving stock (Eq, Show)


-- | The reply's @data@ to the conversation read's first page: the three
-- connections, each read from the one pull request object. From a reply
-- whose pull request holds 6 comments, 19 reviews and 6 threads on one
-- page each, the three connections hold those nodes with no next page.
decodeConversationReply :: Value -> Parser ConversationReply
decodeConversationReply value = do
    comments <- decodeCommentsPage value
    reviews <- decodeReviewsPage value
    reviewThreads <- decodeReviewThreadsPage value
    pure ConversationReply {comments, reviews, reviewThreads}


-- | The conversation from every connection's nodes, whole, each list
-- sorted oldest first: the comments by their creation time, since the
-- query yields them newest first by update time; the reviews by their
-- submission time and the threads by their root comment's creation time,
-- since their connections take no order. The sort is stable: two created
-- in the same second keep the query's order. From comments created at
-- 12:00, 10:00 and 11:00 the conversation's comments are the ones at
-- 10:00, 11:00 and 12:00.
conversationOf :: [Comment] -> [Review] -> [ReviewThread] -> Conversation
conversationOf comments reviews reviewThreads =
    Conversation
        { comments = sortOn (.at) comments
        , reviews = sortOn (.at) reviews
        , reviewThreads = sortOn ((.at) . NE.head . (.comments)) reviewThreads
        }
