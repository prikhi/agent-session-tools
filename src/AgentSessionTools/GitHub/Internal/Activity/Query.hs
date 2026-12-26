{- | The activity query: the one GraphQL text every activity read posts,
its five connections, which read a request serves ('ActivityRead'), which
page it asks for ('ActivityPage') and the variables that say so. The
decoders of its replies are "AgentSessionTools.GitHub.Internal.Wire.Activity",
"AgentSessionTools.GitHub.Internal.Wire.Conversation" and
"AgentSessionTools.GitHub.Internal.Wire.Checks". Pure: nothing here
reaches the network.
-}
module AgentSessionTools.GitHub.Internal.Activity.Query
    ( activityDocument
    , activityQuery
    , ActivityConnection (..)
    , cursorVariable
    , includeVariable
    , ActivityRead (..)
    , readsConnection
    , sinceVariable
    , ActivityPage (..)
    , PageAfterData (..)
    , activityVariables
    ) where

import Data.Aeson (Key, Object, Value (..), toJSON, (.=))
import Data.Text (Text)
import Data.Time (UTCTime)

import Data.Aeson.KeyMap qualified as KeyMap
import Data.Text qualified as T

import AgentSessionTools.GitHub.Internal.Http.Types (GraphQLDocument (..))
import AgentSessionTools.GitHub.Types (PullNumber (..), Repository (..), RepositoryName (..), RepositoryOwner (..))


-- | The query as a document: a read.
activityDocument :: GraphQLDocument
activityDocument = Query activityQuery


-- | One query for everything the tool reads about a pull request. Each
-- connection takes its own cursor and is read only when its flag is set,
-- so a later page of one connection is the same text with that one flag
-- true and its cursor set, the conversation read is the same text with
-- the timeline's and the checks' flags false, the checks read the
-- same text with the checks' flag alone true, and the branches read the
-- same text with every flag false. The fields are GitHub's
-- GraphQL reference, objects @PullRequest@, @IssueComment@,
-- @PullRequestReview@, @PullRequestReviewThread@,
-- @PullRequestReviewComment@, @PullRequestCommit@,
-- @HeadRefForcePushedEvent@, @ClosedEvent@, @MergedEvent@,
-- @ReopenedEvent@, @StatusCheckRollup@, @CheckRun@, @StatusContext@,
-- @CheckSuite@ and @WorkflowRun@
-- (@docs.github.com/en/graphql/reference/objects@):
--
-- * @mergeStateStatus@ is read with no preview header (probed: a live
--   read answered @UNKNOWN@ on a merged pull request); it is non-null
--   in the schema, as the run's introspection of @PullRequest@'s fields
--   read it (the reference page itself not fetched), so its decoder
--   requires it.
-- * @headRefName@ (the head branch as its own repository names it) and
--   @isCrossRepository@ (whether that repository is another one) are
--   the reference's @PullRequest@ fields the branches read decodes; the
--   other reads leave them unread.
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
--   conversation read and the checks read pass @null@ and leave the
--   timeline out, and a field under @\@include(if: false)@ is absent
--   from the reply (the GraphQL spec, Directives), while the variable
--   stays used by the document, as the spec's All Variables Used rule
--   asks.
-- * A thread's @comments(first: 100)@ inside @reviewThreads@ is a sixth
--   connection, with a count and no cursor: its decoder reads it whole
--   and refuses a thread with more comments than the one page holds; the
--   failure names the field.
-- * A thread's @resolvedBy { login }@ is the user who resolved it, a
--   nullable @User@ (@PullRequestReviewThread@): null on an unresolved
--   thread, and on a resolved one whose resolver GitHub cannot name.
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
        , "      title state isDraft headRefName headRefOid isCrossRepository baseRefName mergeable "
            <> "mergeStateStatus url"
        , "      comments(first: 100, after: $commentsAfter, orderBy: {field: UPDATED_AT, direction: DESC}) "
            <> "@include(if: $readComments) {"
        , "        totalCount pageInfo { hasNextPage endCursor }"
        , "        nodes { author { __typename login } createdAt updatedAt body url }"
        , "      }"
        , "      reviews(first: 100, after: $reviewsAfter, "
            <> "states: [COMMENTED, APPROVED, CHANGES_REQUESTED, DISMISSED]) @include(if: $readReviews) {"
        , "        totalCount pageInfo { hasNextPage endCursor }"
        , "        nodes { author { __typename login } state body submittedAt commit { oid } url }"
        , "      }"
        , "      reviewThreads(first: 100, after: $threadsAfter) @include(if: $readThreads) {"
        , "        totalCount pageInfo { hasNextPage endCursor }"
        , "        nodes {"
        , "          isResolved resolvedBy { login } isOutdated path line originalLine diffSide subjectType"
        , "          comments(first: 100) {"
        , "            totalCount"
        , "            nodes { author { __typename login } createdAt updatedAt body url }"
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
        , "          ... on HeadRefForcePushedEvent { actor { __typename login } createdAt "
            <> "beforeCommit { oid } afterCommit { oid } }"
        , "          ... on ClosedEvent { actor { __typename login } createdAt }"
        , "          ... on MergedEvent { actor { __typename login } createdAt }"
        , "          ... on ReopenedEvent { actor { __typename login } createdAt }"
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
    | -- | The head commit's checks alone, with the pull request's own
      -- fields; the four other connections are left out.
      ChecksOnly
    | -- | The branches read: the pull request's own fields alone, every
      -- connection left out.
      BranchesOnly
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
    ChecksOnly -> (== ChecksConnection)
    BranchesOnly -> const False


-- | The window's start a read names, as the @since@ variable: @null@ for
-- the conversation read, the checks read and the branches read, which
-- leave the timeline out.
sinceVariable :: ActivityRead -> Value
sinceVariable = \case
    WholeActivity since -> toJSON since
    ConversationOnly -> Null
    ChecksOnly -> Null
    BranchesOnly -> Null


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
-- and @readChecks@ @false@. For the checks' first page: @since@ @null@,
-- @readChecks@ alone @true@.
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
