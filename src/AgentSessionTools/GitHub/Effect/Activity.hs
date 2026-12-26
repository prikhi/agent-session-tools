{-# LANGUAGE TypeFamilies #-}

{- | Reading a pull request's activity, its conversation, its head's checks or its branches:
one GraphQL query per pull request, asked whole, or with the timeline
and the checks left out and no window, or with the checks alone, or
with no connection (the branches); each
connection paged on its own cursor and checked against its stated count.
A function whose effects include 'Activity' and no write effect can only
read. The query and its variables are
"AgentSessionTools.GitHub.Internal.Activity.Query"; the reply decoders
are "AgentSessionTools.GitHub.Internal.Wire.Activity" (the activity and
the window cut), "AgentSessionTools.GitHub.Internal.Wire.Conversation",
"AgentSessionTools.GitHub.Internal.Wire.Checks" and
"AgentSessionTools.GitHub.Internal.Wire.Branches". The requests each
read makes are a number ('getActivityRequests',
'getConversationRequests', 'getChecksRequests', 'getBranchesRequests'),
plus one per page past the first of any connection.
-}
module AgentSessionTools.GitHub.Effect.Activity
    ( Activity (..)
    , getActivity
    , getConversation
    , getChecks
    , getBranches
    , runActivityGitHub
    , getActivityRequests
    , getConversationRequests
    , getChecksRequests
    , getBranchesRequests
    ) where

import Data.Aeson (Object, Value (..))
import Data.Aeson.Types (Parser)
import Data.Bifunctor (first)
import Data.Time (UTCTime)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)

import AgentSessionTools.Clock (Clock)
import AgentSessionTools.GitHub.Activity (Conversation, HeadChecks, PullActivity, PullBranches)
import AgentSessionTools.GitHub.Effect.Pulls (pullPath)
import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Internal.Activity.Query
    ( ActivityConnection (..)
    , ActivityPage (..)
    , ActivityRead (..)
    , PageAfterData (..)
    , activityDocument
    , activityVariables
    )
import AgentSessionTools.GitHub.Internal.Http (Client, followConnection, postGraphQL)
import AgentSessionTools.GitHub.Internal.Http.Paging (Connection, WindowCut (..))
import AgentSessionTools.GitHub.Internal.Wire.Activity
    ( ActivityReply (..)
    , activityOf
    , cutAtWindow
    , decodeActivityReply
    , decodeChecksPage
    , decodeCommentsPage
    , decodeReviewThreadsPage
    , decodeReviewsPage
    , decodeTimelinePage
    )
import AgentSessionTools.GitHub.Internal.Wire.Branches (decodeBranchesReply)
import AgentSessionTools.GitHub.Internal.Wire.Checks (ChecksReply (..), decodeChecksReply, headChecksOf)
import AgentSessionTools.GitHub.Internal.Wire.Conversation
    ( ConversationReply (..)
    , conversationOf
    , decodeConversationReply
    )
import AgentSessionTools.GitHub.Types (PullNumber, Repository)
import AgentSessionTools.Log (Log)


-- | The activity reads.
data Activity :: Effect where
    -- | One pull request's activity, with the window starting at the time.
    GetActivity :: Repository -> PullNumber -> UTCTime -> Activity m (Either ApiFailure PullActivity)
    -- | One pull request's conversation: every comment, review and thread,
    -- with no window.
    GetConversation :: Repository -> PullNumber -> Activity m (Either ApiFailure Conversation)
    -- | One pull request's head checks: the head's rollup whole, with the
    -- pull request's facts the checks' reader needs.
    GetChecks :: Repository -> PullNumber -> Activity m (Either ApiFailure HeadChecks)
    -- | One pull request's branches and merge state, with no connection.
    GetBranches :: Repository -> PullNumber -> Activity m (Either ApiFailure PullBranches)


type instance DispatchOf Activity = Dynamic


-- | One pull request's activity, with the window starting at the time:
-- the comments updated at or after it and the timeline items since it.
getActivity
    :: (Activity :> es) => Repository -> PullNumber -> UTCTime -> Eff es (Either ApiFailure PullActivity)
getActivity repository number since = send $ GetActivity repository number since


-- | One pull request's conversation, whole: every conversation comment,
-- every submitted review and every review thread, with no window; an
-- 'ApiFailure' when GitHub could not be read, 'NotFound' at the pull
-- request's path for a pull request GitHub does not have. A thread with
-- more than 100 comments fails the read as 'Undecodable', naming the
-- field: its comments are a one-page connection of the query.
getConversation :: (Activity :> es) => Repository -> PullNumber -> Eff es (Either ApiFailure Conversation)
getConversation repository number = send $ GetConversation repository number


-- | One pull request's head checks: every check run and status context
-- on the head commit's rollup, with the head's commit id, the base
-- branch and the mergeable state; an 'ApiFailure' when GitHub could not
-- be read, 'NotFound' at the pull request's path for a pull request
-- GitHub does not have.
getChecks :: (Activity :> es) => Repository -> PullNumber -> Eff es (Either ApiFailure HeadChecks)
getChecks repository number = send $ GetChecks repository number


-- | One pull request's branches and merge state: its state, its head
-- branch and commit, whether that branch is in another repository, its
-- base and GitHub's merge state; an 'ApiFailure' when GitHub could not be
-- read, 'NotFound' at the pull request's path for a pull request GitHub
-- does not have.
getBranches :: (Activity :> es) => Repository -> PullNumber -> Eff es (Either ApiFailure PullBranches)
getBranches repository number = send $ GetBranches repository number


-- | Answer from GitHub: the query's first page, then each connection
-- that has a next page followed on its own cursor, the nodes checked
-- against the first page's stated count. The comments of the activity
-- read, newest first, end at the first one older than the window: a
-- listing read short is not paged on and not count-checked. The
-- conversation read asks the same query with the timeline and the checks
-- left out and no window, and follows its three connections to their
-- ends. The checks read asks it with the checks alone and follows that
-- one connection. The branches read asks it with every connection left
-- out, one request. A pull request GitHub does not have answers
-- @NOT_FOUND@, which is 'NotFound' at the pull request's path.
runActivityGitHub :: (IOE :> es, Log :> es, Clock :> es) => Client -> Eff (Activity : es) a -> Eff es a
runActivityGitHub client = interpret_ $ \case
    GetActivity repository number since -> readActivity client repository number since
    GetConversation repository number -> readConversation client repository number
    GetChecks repository number -> readChecks client repository number
    GetBranches repository number ->
        notFoundAtPull repository number
            <$> postGraphQL
                client
                activityDocument
                (Object $ activityVariables repository number BranchesOnly FirstPage)
                decodeBranchesReply


-- | The requests one 'getActivity' makes while no connection runs past
-- its first page; one more per further page. The rate-limit cost: one
-- query moved @x-ratelimit-used@ by 1 on a pull request whose first page
-- held 143 timeline items, 109 rollup contexts, 12 reviews and 7
-- comments (read 2026-12-16).
getActivityRequests :: Int
getActivityRequests = 1


-- | The requests one 'getConversation' makes while no connection runs
-- past its first page; one more per further page of 100 threads, 100
-- reviews or 100 comments. The rate-limit cost: one request costs one
-- point, probed with @rateLimit { cost }@ added to a copy of the query
-- (the entry "The conversation read is a second operation of the
-- activity effect, over the one query" in @docs/agents/decisions.md@).
getConversationRequests :: Int
getConversationRequests = 1


-- | The requests one 'getChecks' makes while the rollup fits one page of
-- 100 contexts; one more per further 100. The rate-limit cost: one
-- query of the checks alone costs one point at a node count of 101,
-- probed with @rateLimit { cost nodeCount }@ added to a copy of the
-- query on a rollup of 86 contexts.
getChecksRequests :: Int
getChecksRequests = 1


-- | The requests one 'getBranches' makes: one, since it follows no
-- connection.
getBranchesRequests :: Int
getBranchesRequests = 1


-- | The first page, then every connection followed to its end; a
-- @NOT_FOUND@ on the way names the pull request's path.
readActivity
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> Repository
    -> PullNumber
    -> UTCTime
    -> Eff es (Either ApiFailure PullActivity)
readActivity client repository number since =
    notFoundAtPull repository number <$> do
        postGraphQL client activityDocument (Object $ variablesFor FirstPage) decodeActivityReply >>= \case
            Left failure -> pure $ Left failure
            Right reply -> do
                comments <-
                    followActivity client variablesFor CommentsConnection decodeCommentsPage (cutAtWindow since) $
                        reply.comments
                reviews <-
                    followActivity client variablesFor ReviewsConnection decodeReviewsPage AllWithin reply.reviews
                reviewThreads <-
                    followActivity client variablesFor ReviewThreadsConnection decodeReviewThreadsPage AllWithin $
                        reply.reviewThreads
                timeline <-
                    followActivity client variablesFor TimelineConnection decodeTimelinePage AllWithin $
                        reply.timeline
                checks <-
                    followActivity client variablesFor ChecksConnection decodeChecksPage AllWithin reply.checks
                pure $ activityOf reply.pull <$> comments <*> reviews <*> reviewThreads <*> timeline <*> checks
  where
    variablesFor = activityVariables repository number (WholeActivity since)


-- | The first page of the three connections, then each followed to its
-- end with no window cut; an 'ApiFailure' when GitHub could not be read,
-- a @NOT_FOUND@ on the way re-tagged 'NotFound' at the pull request's
-- path.
readConversation
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> Repository
    -> PullNumber
    -> Eff es (Either ApiFailure Conversation)
readConversation client repository number =
    notFoundAtPull repository number <$> do
        postGraphQL client activityDocument (Object $ variablesFor FirstPage) decodeConversationReply >>= \case
            Left failure -> pure $ Left failure
            Right reply -> do
                comments <-
                    followActivity client variablesFor CommentsConnection decodeCommentsPage AllWithin $
                        reply.comments
                reviews <-
                    followActivity client variablesFor ReviewsConnection decodeReviewsPage AllWithin reply.reviews
                reviewThreads <-
                    followActivity client variablesFor ReviewThreadsConnection decodeReviewThreadsPage AllWithin $
                        reply.reviewThreads
                pure $ conversationOf <$> comments <*> reviews <*> reviewThreads
  where
    variablesFor = activityVariables repository number ConversationOnly


-- | The first page of the checks connection with the pull request's
-- facts, then the connection followed to its end with no window cut; an
-- 'ApiFailure' when GitHub could not be read, a @NOT_FOUND@ on the way
-- re-tagged 'NotFound' at the pull request's path.
readChecks
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> Repository
    -> PullNumber
    -> Eff es (Either ApiFailure HeadChecks)
readChecks client repository number =
    notFoundAtPull repository number <$> do
        postGraphQL client activityDocument (Object $ variablesFor FirstPage) decodeChecksReply >>= \case
            Left failure -> pure $ Left failure
            Right reply ->
                fmap (headChecksOf reply.pull)
                    <$> followActivity client variablesFor ChecksConnection decodeChecksPage AllWithin reply.checks
  where
    variablesFor = activityVariables repository number ChecksOnly


-- | One connection followed past its first page on its own cursor: each
-- later page asks the query with the variables for the page after the
-- cursor (the one connection's flag true), its nodes judged by the
-- window cut; the decoder, the cut and the first page are passed through
-- to 'followConnection'. From a comments connection whose first page has
-- a next page after @c1@, the query is asked once more with
-- @commentsAfter@ @"c1"@ and @readComments@ alone true, and both pages'
-- nodes come back as one list.
followActivity
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> (ActivityPage -> Object)
    -> ActivityConnection
    -> (Value -> Parser (Connection a))
    -> ([a] -> WindowCut a)
    -> Connection a
    -> Eff es (Either ApiFailure [a])
followActivity client variablesFor connection =
    followConnection client activityDocument $ \cursor ->
        variablesFor $ PageAfter PageAfterData {connection, cursor}


-- | A @NOT_FOUND@ re-tagged as the pull request's path, which is what
-- the caller asked for; every other failure as it is. From 'NotFound' at
-- @/graphql@ for @example-org/example-repo@ number 7 it is 'NotFound' at
-- @/repos/example-org/example-repo/pulls/7@; a 'Challenged' is itself.
notFoundAtPull :: Repository -> PullNumber -> Either ApiFailure a -> Either ApiFailure a
notFoundAtPull repository number = first $ \case
    NotFound _ -> NotFound $ pullPath repository number
    other -> other
