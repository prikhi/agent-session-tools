{-# LANGUAGE TypeFamilies #-}

{- | Reading a pull request's activity, every connection or its conversation alone:
one GraphQL query per pull request. The activity read fetches the
comments (newest first by @updatedAt@, read until the first older than
the window), the reviews, the review threads, the timeline items since
the window, the head's rollup with the required flag and run attempt,
and whether it is mergeable. The conversation read asks the same query
with the timeline and the checks left out and no window, so every
comment, review and thread comes whole. Each connection is paged on its
own cursor and checked against its stated count. A function whose
effects include 'Activity' and no write effect can only read. The query
and its variables are beside the interpreter; the decoders of its reply
and the window cut are "AgentSessionTools.GitHub.Internal.Wire.Activity";
the conversation reply's decoders are
"AgentSessionTools.GitHub.Internal.Wire.Conversation". The requests one
read makes are a constant beside it, plus one per page past the first of
any connection, which the parity test checks against the fixture
server's count.
-}
module AgentSessionTools.GitHub.Effect.Activity
    ( Activity (..)
    , getActivity
    , getConversation
    , runActivityGitHub
    , getActivityRequests
    , getConversationRequests

      -- * The query
    , activityQuery
    , ActivityConnection (..)
    , cursorVariable
    , includeVariable
    , ActivityRead (..)
    , ActivityPage (..)
    , PageAfterData (..)
    , activityVariables
    ) where

import Data.Aeson (Key, Object, Value (..), toJSON, (.=))
import Data.Aeson.Types (Parser)
import Data.Bifunctor (first)
import Data.Text (Text)
import Data.Time (UTCTime)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)

import Data.Aeson.KeyMap qualified as KeyMap
import Data.Text qualified as T

import AgentSessionTools.Clock (Clock)
import AgentSessionTools.GitHub.Activity (Conversation, PullActivity)
import AgentSessionTools.GitHub.Effect.Pulls (pullPath)
import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Internal.Http (Client, followConnection, postGraphQL)
import AgentSessionTools.GitHub.Internal.Http.Paging (Connection, WindowCut (..))
import AgentSessionTools.GitHub.Internal.Http.Types (GraphQLDocument (..))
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
import AgentSessionTools.GitHub.Internal.Wire.Conversation
    ( ConversationReply (..)
    , conversationOf
    , decodeConversationReply
    )
import AgentSessionTools.GitHub.Types (PullNumber (..), Repository (..), RepositoryName (..), RepositoryOwner (..))
import AgentSessionTools.Log (Log)


-- | The activity reads.
data Activity :: Effect where
    -- | One pull request's activity, with the window starting at the time.
    GetActivity :: Repository -> PullNumber -> UTCTime -> Activity m (Either ApiFailure PullActivity)
    -- | One pull request's conversation: every comment, review and thread,
    -- with no window.
    GetConversation :: Repository -> PullNumber -> Activity m (Either ApiFailure Conversation)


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
-- more than 100 comments is refused: its comments are a one-page
-- connection of the query, and the failure names the field.
getConversation :: (Activity :> es) => Repository -> PullNumber -> Eff es (Either ApiFailure Conversation)
getConversation repository number = send $ GetConversation repository number


-- | Answer from GitHub: the query's first page, then each connection
-- that has a next page followed on its own cursor, the nodes checked
-- against the first page's stated count. The comments of the activity
-- read, newest first, end at the first one older than the window: a
-- listing read short is not paged on and not count-checked. The
-- conversation read asks the same query with the timeline and the checks
-- left out and no window, and follows its three connections to their
-- ends. A pull request GitHub does not have answers @NOT_FOUND@, which
-- is 'NotFound' at the pull request's path.
runActivityGitHub :: (IOE :> es, Log :> es, Clock :> es) => Client -> Eff (Activity : es) a -> Eff es a
runActivityGitHub client = interpret_ $ \case
    GetActivity repository number since -> readActivity client repository number since
    GetConversation repository number -> readConversation client repository number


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


-- | The query as a document: a read.
activityDocument :: GraphQLDocument
activityDocument = Query activityQuery


-- | One query for everything the tool reads about a pull request. Each
-- connection takes its own cursor and is read only when its flag is set,
-- so a later page of one connection is the same text with that one flag
-- true and its cursor set, and the conversation read is the same text
-- with the timeline's and the checks' flags false. The fields are
-- GitHub's GraphQL reference,
-- objects @PullRequest@, @IssueComment@, @PullRequestReview@,
-- @PullRequestReviewThread@, @PullRequestReviewComment@,
-- @PullRequestCommit@, @HeadRefForcePushedEvent@, @ClosedEvent@,
-- @MergedEvent@, @ReopenedEvent@, @StatusCheckRollup@, @CheckRun@,
-- @StatusContext@, @CheckSuite@ and @WorkflowRun@
-- (@docs.github.com/en/graphql/reference/objects@):
--
-- * @comments@ are ordered newest first by @updatedAt@
--   (@IssueCommentOrder@), so a window cut can end the listing early.
-- * @reviews@ asks for the submitted states only: a pending review is
--   seen by its author alone and has no @submittedAt@.
-- * A review's line comments are not asked for: @PullRequestReviewComment@
--   has no @diffSide@, so a line comment can be placed only by its thread,
--   and every line comment is in a thread (probed: the reviews' comment
--   totals and the threads' comment totals agree on three pull requests).
-- * @timelineItems@ takes @since@ and the item types; its @totalCount@
--   ignores both (probed: 6 under every filter, against 10, 4, 1 and 0
--   nodes), so the query asks for @filteredCount@.
-- * @$since@ is nullable (@since: DateTime@ is a nullable argument of
--   @timelineItems@, the reference's @PullRequest@ object): the
--   conversation read passes @null@ and leaves the timeline out, and a
--   field under @\@include(if: false)@ is absent from the reply (the
--   GraphQL spec, Directives), while the variable stays used by the
--   document, as the spec's All Variables Used rule asks.
-- * A thread's @comments(first: 100)@ inside @reviewThreads@ is a sixth
--   connection, with a count and no cursor: its decoder reads it whole
--   and refuses a thread with more comments than the one page holds; the
--   failure names the field.
-- * @commits(last: 1)@ is the head commit (probed: its @oid@ equals
--   @headRefOid@); its rollup is @null@ while the commit has no check.
-- * @isRequired(pullRequestNumber:)@ is the branch protection's word on a
--   check run or a status context for this pull request.
activityQuery :: Text
activityQuery =
    T.unlines
        [ "query($owner: String!, $name: String!, $number: Int!, $since: DateTime, $commentsAfter: String, "
            <> "$reviewsAfter: String, $threadsAfter: String, $timelineAfter: String, $checksAfter: String, "
            <> "$readComments: Boolean!, $readReviews: Boolean!, $readThreads: Boolean!, $readTimeline: Boolean!, "
            <> "$readChecks: Boolean!) {"
        , "  repository(owner: $owner, name: $name) {"
        , "    pullRequest(number: $number) {"
        , "      title state isDraft headRefOid baseRefName mergeable url"
        , "      comments(first: 100, after: $commentsAfter, orderBy: {field: UPDATED_AT, direction: DESC}) "
            <> "@include(if: $readComments) {"
        , "        totalCount pageInfo { hasNextPage endCursor }"
        , "        nodes { author { login } createdAt updatedAt body url }"
        , "      }"
        , "      reviews(first: 100, after: $reviewsAfter, "
            <> "states: [COMMENTED, APPROVED, CHANGES_REQUESTED, DISMISSED]) @include(if: $readReviews) {"
        , "        totalCount pageInfo { hasNextPage endCursor }"
        , "        nodes { author { login } state body submittedAt commit { oid } url }"
        , "      }"
        , "      reviewThreads(first: 100, after: $threadsAfter) @include(if: $readThreads) {"
        , "        totalCount pageInfo { hasNextPage endCursor }"
        , "        nodes {"
        , "          isResolved isOutdated path line originalLine diffSide subjectType"
        , "          comments(first: 100) {"
        , "            totalCount"
        , "            nodes { author { login } createdAt updatedAt body url }"
        , "          }"
        , "        }"
        , "      }"
        , "      timelineItems(first: 100, after: $timelineAfter, since: $since, "
            <> "itemTypes: [PULL_REQUEST_COMMIT, HEAD_REF_FORCE_PUSHED_EVENT, CLOSED_EVENT, MERGED_EVENT, "
            <> "REOPENED_EVENT]) @include(if: $readTimeline) {"
        , "        filteredCount pageInfo { hasNextPage endCursor }"
        , "        nodes {"
        , "          __typename"
        , "          ... on PullRequestCommit { commit { oid committedDate } }"
        , "          ... on HeadRefForcePushedEvent { actor { login } createdAt "
            <> "beforeCommit { oid } afterCommit { oid } }"
        , "          ... on ClosedEvent { actor { login } createdAt }"
        , "          ... on MergedEvent { actor { login } createdAt }"
        , "          ... on ReopenedEvent { actor { login } createdAt }"
        , "        }"
        , "      }"
        , "      commits(last: 1) @include(if: $readChecks) {"
        , "        nodes {"
        , "          commit {"
        , "            oid"
        , "            statusCheckRollup {"
        , "              contexts(first: 100, after: $checksAfter) {"
        , "                totalCount pageInfo { hasNextPage endCursor }"
        , "                nodes {"
        , "                  __typename"
        , "                  ... on CheckRun { name status conclusion databaseId detailsUrl "
            <> "isRequired(pullRequestNumber: $number) checkSuite { workflowRun { databaseId runAttempt } } }"
        , "                  ... on StatusContext { context state targetUrl isRequired(pullRequestNumber: $number) }"
        , "                }"
        , "              }"
        , "            }"
        , "          }"
        , "        }"
        , "      }"
        , "    }"
        , "  }"
        , "}"
        ]


-- | The five connections of the query, each paged on its own cursor.
data ActivityConnection
    = -- | The conversation comments.
      CommentsConnection
    | -- | The submitted reviews.
      ReviewsConnection
    | -- | The review threads.
      ReviewThreadsConnection
    | -- | The timeline items.
      TimelineConnection
    | -- | The head commit's rollup contexts.
      ChecksConnection
    deriving stock (Eq, Show, Bounded, Enum)


-- | The variable that carries a connection's cursor.
cursorVariable :: ActivityConnection -> Key
cursorVariable = \case
    CommentsConnection -> "commentsAfter"
    ReviewsConnection -> "reviewsAfter"
    ReviewThreadsConnection -> "threadsAfter"
    TimelineConnection -> "timelineAfter"
    ChecksConnection -> "checksAfter"


-- | The variable that says whether a connection is read at all.
includeVariable :: ActivityConnection -> Key
includeVariable = \case
    CommentsConnection -> "readComments"
    ReviewsConnection -> "readReviews"
    ReviewThreadsConnection -> "readThreads"
    TimelineConnection -> "readTimeline"
    ChecksConnection -> "readChecks"


-- | Which read a request serves.
data ActivityRead
    = -- | Every connection of the activity, with the window starting at
      -- the time.
      WholeActivity UTCTime
    | -- | The conversation alone: the comments, the reviews and the
      -- review threads, with no window; the timeline and the checks are
      -- left out.
      ConversationOnly
    deriving stock (Eq, Show)


-- | Whether a read's first page asks for the connection.
readsConnection :: ActivityRead -> ActivityConnection -> Bool
readsConnection = \case
    WholeActivity _ -> const True
    ConversationOnly -> \case
        CommentsConnection -> True
        ReviewsConnection -> True
        ReviewThreadsConnection -> True
        TimelineConnection -> False
        ChecksConnection -> False


-- | The window's start a read names, as the @since@ variable: @null@ for
-- the conversation read, which leaves the timeline out.
sinceVariable :: ActivityRead -> Value
sinceVariable = \case
    WholeActivity since -> toJSON since
    ConversationOnly -> Null


-- | Which page a request asks for.
data ActivityPage
    = -- | The pull request's facts and the first page of every connection
      -- the read asks for.
      FirstPage
    | -- | The page of one connection after a cursor; the other
      -- connections are left out.
      PageAfter PageAfterData
    deriving stock (Eq, Show)


-- | A later page of one connection.
data PageAfterData = PageAfterData
    { connection :: ActivityConnection
    -- ^ The connection paged.
    , cursor :: Text
    -- ^ The cursor the page follows.
    }
    deriving stock (Eq, Show)


-- | The query's variables for a read and a page. For
-- @example-org/example-repo@, number 7, the whole activity from
-- 2026-01-01T00:00:00Z and the first page: @owner@, @name@, @number@ and
-- @since@ set, every cursor @null@, every read flag @true@. For the
-- timeline's page after @c1@: the same facts, @timelineAfter@ @"c1"@ and
-- @readTimeline@ @true@, the other cursors @null@ and the other flags
-- @false@. For the conversation's first page: @since@ @null@,
-- @readComments@, @readReviews@ and @readThreads@ @true@, @readTimeline@
-- and @readChecks@ @false@.
activityVariables :: Repository -> PullNumber -> ActivityRead -> ActivityPage -> Object
activityVariables repository number activityRead page =
    KeyMap.fromList $
        [ "owner" .= repository.owner.unRepositoryOwner
        , "name" .= repository.name.unRepositoryName
        , "number" .= number.unPullNumber
        , "since" .= sinceVariable activityRead
        ]
            <> concat
                [ [cursorVariable connection .= cursorOf connection, includeVariable connection .= readOf connection]
                | connection <- [minBound .. maxBound]
                ]
  where
    cursorOf connection = case page of
        PageAfter paged | paged.connection == connection -> Just paged.cursor
        _ -> Nothing
    readOf connection = case page of
        FirstPage -> readsConnection activityRead connection
        PageAfter paged -> paged.connection == connection
