{- | Decoders from the conversation read's reply into 'AgentSessionTools.GitHub.Activity.Conversation'.
The first reply's three connections, each read by the per-connection
page decoder of "AgentSessionTools.GitHub.Internal.Wire.Activity", and
the conversation from their nodes whole, its comments sorted oldest
first by creation.
The query is beside its interpreter in
"AgentSessionTools.GitHub.Effect.Activity"; the fixtures under
@test/fixtures/github/conversation*.json@ are the reply's shape with
neutral values, derived from the activity query's captured replies with
the timeline and the commits left out.
-}
module AgentSessionTools.GitHub.Internal.Wire.Conversation
    ( ConversationReply (..)
    , decodeConversationReply
    , conversationOf
    ) where

import Data.Aeson (Value)
import Data.Aeson.Types (Parser)
import Data.List (sortOn)

import AgentSessionTools.GitHub.Activity (Comment (..), Conversation (..), Review, ReviewThread)
import AgentSessionTools.GitHub.Internal.Http.Paging (Connection)
import AgentSessionTools.GitHub.Internal.Wire.Activity (decodeCommentsPage, decodeReviewThreadsPage, decodeReviewsPage)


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


-- | The conversation from every connection's nodes, whole: the comments
-- sorted oldest first by creation, since the query yields them newest
-- first by update time; the reviews and the threads as the query yields
-- them, oldest first. From comments created at 12:00, 10:00 and 11:00
-- the conversation's comments are the ones at 10:00, 11:00 and 12:00.
conversationOf :: [Comment] -> [Review] -> [ReviewThread] -> Conversation
conversationOf comments reviews reviewThreads =
    Conversation {comments = sortOn (.at) comments, reviews, reviewThreads}
