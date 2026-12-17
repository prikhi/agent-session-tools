{-# LANGUAGE TypeFamilies #-}

{- | Reading a pull request's activity: one GraphQL query per pull request
for its comments (newest first by @updatedAt@, read until the first
older than the window), reviews, review threads, timeline items since
the window, the head's rollup with the required flag and run attempt,
and whether it is mergeable; each connection is paged on its own cursor
and checked against its stated count. A function whose effects include
'Activity' and no write effect can only read. The query and its
variables are beside the interpreter; the decoders of its reply and the
window cut are "AgentSessionTools.GitHub.Internal.Wire.Activity". The
requests one read makes are a constant beside it, plus one per page past
the first of any connection, which the parity test checks against the
fixture server's count.
-}
module AgentSessionTools.GitHub.Effect.Activity
    ( Activity (..)
    , getActivity
    , runActivityGitHub
    , getActivityRequests

      -- * The query
    , activityQuery
    , ActivityConnection (..)
    , cursorVariable
    , includeVariable
    , ActivityPage (..)
    , PageAfterData (..)
    , activityVariables
    ) where

import Data.Aeson (Key, Object, Value (..), (.=))
import Data.Aeson.Types (Parser)
import Data.Bifunctor (first)
import Data.Text (Text)
import Data.Time (UTCTime)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)

import Data.Aeson.KeyMap qualified as KeyMap
import Data.Text qualified as T

import AgentSessionTools.Clock (Clock)
import AgentSessionTools.GitHub.Activity (PullActivity)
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
import AgentSessionTools.GitHub.Types (PullNumber (..), Repository (..), RepositoryName (..), RepositoryOwner (..))
import AgentSessionTools.Log (Log)


-- | The activity read.
data Activity :: Effect where
    -- | One pull request's activity, with the window starting at the time.
    GetActivity :: Repository -> PullNumber -> UTCTime -> Activity m (Either ApiFailure PullActivity)


type instance DispatchOf Activity = Dynamic


-- | One pull request's activity, with the window starting at the time:
-- the comments updated at or after it and the timeline items since it.
getActivity
    :: (Activity :> es) => Repository -> PullNumber -> UTCTime -> Eff es (Either ApiFailure PullActivity)
getActivity repository number since = send $ GetActivity repository number since


-- | Answer from GitHub: the query's first page, then each connection
-- that has a next page followed on its own cursor, the nodes checked
-- against the first page's stated count. The comments, newest first,
-- end at the first one older than the window: a listing read short is
-- not paged on and not count-checked. A pull request GitHub does not
-- have answers @NOT_FOUND@, which is 'NotFound' at the pull request's
-- path.
runActivityGitHub :: (IOE :> es, Log :> es, Clock :> es) => Client -> Eff (Activity : es) a -> Eff es a
runActivityGitHub client = interpret_ $ \case
    GetActivity repository number since -> readActivity client repository number since


-- | The requests one 'getActivity' makes while no connection runs past
-- its first page; one more per further page. The rate-limit cost: one
-- query moved @x-ratelimit-used@ by 1 on a pull request whose first page
-- held 143 timeline items, 109 rollup contexts, 12 reviews and 7
-- comments (read 2026-12-16).
getActivityRequests :: Int
getActivityRequests = 1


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
    retagged <$> do
        postGraphQL client document (Object $ variables FirstPage) decodeActivityReply >>= \case
            Left failure -> pure $ Left failure
            Right reply -> do
                comments <- follow CommentsConnection decodeCommentsPage (cutAtWindow since) reply.comments
                reviews <- follow ReviewsConnection decodeReviewsPage AllWithin reply.reviews
                reviewThreads <-
                    follow ReviewThreadsConnection decodeReviewThreadsPage AllWithin reply.reviewThreads
                timeline <- follow TimelineConnection decodeTimelinePage AllWithin reply.timeline
                checks <- follow ChecksConnection decodeChecksPage AllWithin reply.checks
                pure $ activityOf reply.pull <$> comments <*> reviews <*> reviewThreads <*> timeline <*> checks
  where
    document = Query activityQuery
    variables = activityVariables repository number since
    follow
        :: (IOE :> es, Log :> es, Clock :> es)
        => ActivityConnection
        -> (Value -> Parser (Connection a))
        -> ([a] -> WindowCut a)
        -> Connection a
        -> Eff es (Either ApiFailure [a])
    follow which =
        followConnection client document (\cursor -> variables $ PageAfter PageAfterData {connection = which, cursor})
    retagged = first $ \case
        NotFound _ -> NotFound $ pullPath repository number
        other -> other


-- | One query for everything the tool reads about a pull request. Each
-- connection takes its own cursor and is read only when its flag is set,
-- so a later page of one connection is the same text with that one flag
-- true and its cursor set. The fields are GitHub's GraphQL reference,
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
-- * @commits(last: 1)@ is the head commit (probed: its @oid@ equals
--   @headRefOid@); its rollup is @null@ while the commit has no check.
-- * @isRequired(pullRequestNumber:)@ is the branch protection's word on a
--   check run or a status context for this pull request.
activityQuery :: Text
activityQuery =
    T.unlines
        [ "query($owner: String!, $name: String!, $number: Int!, $since: DateTime!, $commentsAfter: String, "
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


-- | Which page a request asks for.
data ActivityPage
    = -- | The pull request's facts and the first page of every connection.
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


-- | The query's variables for a page. For @example-org/example-repo@,
-- number 7, a window starting 2026-01-01T00:00:00Z and the first page:
-- @owner@, @name@, @number@ and @since@ set, every cursor @null@, every
-- read flag @true@. For the timeline's page after @c1@: the same facts,
-- @timelineAfter@ @"c1"@ and @readTimeline@ @true@, the other cursors
-- @null@ and the other flags @false@.
activityVariables :: Repository -> PullNumber -> UTCTime -> ActivityPage -> Object
activityVariables repository number since page =
    KeyMap.fromList $
        [ "owner" .= repository.owner.unRepositoryOwner
        , "name" .= repository.name.unRepositoryName
        , "number" .= number.unPullNumber
        , "since" .= since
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
        FirstPage -> True
        PageAfter paged -> paged.connection == connection
