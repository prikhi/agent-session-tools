{- | Decoders from the activity query's answer into
"AgentSessionTools.GitHub.Activity"; the query itself is beside its
interpreter in "AgentSessionTools.GitHub.Effect.Activity". The fixtures
under @test/fixtures/github/activity-*.json@ are the query's captured
replies with neutral values. An enum value the tool does not know fails
by name; an impossible pairing of the wire's fields (a check run
completed with no conclusion, a thread unresolved with a resolver) is
refused at decoding.
-}
module AgentSessionTools.GitHub.Internal.Wire.Activity
    ( -- * The first reply
      ActivityReply (..)
    , PullFacts (..)
    , decodeActivityReply
    , activityOf

      -- * One connection, for a later page
    , decodeCommentsPage
    , decodeReviewsPage
    , decodeThreadsPage
    , decodeTimelinePage
    , decodeChecksPage

      -- * Nodes
    , decodeComment
    , decodeReview
    , decodeThread
    , decodeTimelineItem
    , decodeCheck
    , progressOf
    , ghostLogin
    ) where

import Control.Applicative ((<|>))
import Control.Monad (when, (>=>))
import Data.Aeson (Object, Value (..), withObject, (.:), (.:?))
import Data.Aeson.Types (Parser)
import Data.Foldable (toList)
import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)

import Data.Aeson qualified as Aeson
import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.GitHub.Activity
    ( Check (..)
    , Comment (..)
    , ForcePush (..)
    , PullActivity (..)
    , Requirement (..)
    , Review (..)
    , Thread (..)
    , TimelineEvent (..)
    , TimelineItem (..)
    )
import AgentSessionTools.GitHub.Internal.Http.Paging (Connection (..), decodeConnection)
import AgentSessionTools.GitHub.Internal.Wire (decodeLogin, decodeSha, decodeTime, readinessOf)
import AgentSessionTools.GitHub.Pull (PullState (..))
import AgentSessionTools.GitHub.Types
    ( Branch (..)
    , CheckConclusion
    , CheckFacts (..)
    , CheckName (..)
    , CheckRunFacts (..)
    , CheckRunProgress (..)
    , CheckStatus (..)
    , CommentSite (..)
    , JobId (..)
    , JobRef (..)
    , LineRef (..)
    , LineStanding (..)
    , Login (..)
    , MergeableState
    , Path (..)
    , Readiness
    , RunAttempt (..)
    , RunId (..)
    , Sha
    , ThreadResolution (..)
    , Url (..)
    , checkStatusName
    , parseCheckConclusion
    , parseCheckStatus
    , parseCommitStatus
    , parseMergeableState
    , parseReviewState
    )


-- | The first reply: the pull request's facts and the first page of each
-- connection.
data ActivityReply = ActivityReply
    { pull :: PullFacts
    , comments :: Connection Comment
    , reviews :: Connection Review
    , threads :: Connection Thread
    , timeline :: Connection TimelineItem
    , checks :: Connection Check
    }
    deriving stock (Eq, Show)


-- | The pull request's own fields of the query.
data PullFacts = PullFacts
    { title :: Text
    , state :: PullState
    , readiness :: Readiness
    , headSha :: Sha
    , base :: Branch
    , mergeable :: MergeableState
    , url :: Url
    }
    deriving stock (Eq, Show)


-- | The answer's @data@ to a first page.
decodeActivityReply :: Value -> Parser ActivityReply
decodeActivityReply = atPullRequest $ \o -> do
    pull <- decodePullFacts o
    comments <- commentsOf o
    reviews <- reviewsOf o
    threads <- threadsOf o
    timeline <- timelineOf o
    checks <- checksOf o
    pure ActivityReply {pull, comments, reviews, threads, timeline, checks}


-- | The activity from the pull request's facts and every connection's
-- nodes, whole.
activityOf :: PullFacts -> [Comment] -> [Review] -> [Thread] -> [TimelineItem] -> [Check] -> PullActivity
activityOf facts comments reviews threads timeline checks =
    PullActivity
        { title = facts.title
        , state = facts.state
        , readiness = facts.readiness
        , headSha = facts.headSha
        , base = facts.base
        , mergeable = facts.mergeable
        , url = facts.url
        , comments
        , reviews
        , threads
        , timeline
        , checks
        }


-- | The answer's @data@ to a page of the comments.
decodeCommentsPage :: Value -> Parser (Connection Comment)
decodeCommentsPage = atPullRequest commentsOf


-- | The answer's @data@ to a page of the reviews.
decodeReviewsPage :: Value -> Parser (Connection Review)
decodeReviewsPage = atPullRequest reviewsOf


-- | The answer's @data@ to a page of the review threads.
decodeThreadsPage :: Value -> Parser (Connection Thread)
decodeThreadsPage = atPullRequest threadsOf


-- | The answer's @data@ to a page of the timeline items.
decodeTimelinePage :: Value -> Parser (Connection TimelineItem)
decodeTimelinePage = atPullRequest timelineOf


-- | The answer's @data@ to a page of the head commit's checks.
decodeChecksPage :: Value -> Parser (Connection Check)
decodeChecksPage = atPullRequest checksOf


-- | The pull request object under @data.repository.pullRequest@.
atPullRequest :: (Object -> Parser a) -> Value -> Parser a
atPullRequest decode =
    withObject "data" (.: "repository")
        >=> withObject "repository" (.: "pullRequest")
        >=> withObject "pullRequest" decode


-- | The pull request's own fields. @state@ is @OPEN@, @CLOSED@ or
-- @MERGED@ (@PullRequestState@); @mergeable@ is @UNKNOWN@ while GitHub
-- computes it.
decodePullFacts :: Object -> Parser PullFacts
decodePullFacts o = do
    title <- o .: "title"
    state <- o .: "state" >>= pullStateOf
    readiness <- readinessOf <$> o .: "isDraft"
    headSha <- o .: "headRefOid" >>= decodeSha
    base <- Branch <$> o .: "baseRefName"
    mergeable <- o .: "mergeable" >>= vendorValue "mergeable" parseMergeableState
    url <- Url <$> o .: "url"
    pure PullFacts {title, state, readiness, headSha, base, mergeable, url}


-- | A pull request state from GraphQL's spelling.
pullStateOf :: Text -> Parser PullState
pullStateOf = \case
    "OPEN" -> pure Open
    "CLOSED" -> pure Closed
    "MERGED" -> pure Merged
    other -> fail $ "state: unknown value " <> show other


-- | The @comments@ connection of a pull request object.
commentsOf :: Object -> Parser (Connection Comment)
commentsOf o = o .: "comments" >>= decodeConnection decodeComment


-- | The @reviews@ connection of a pull request object.
reviewsOf :: Object -> Parser (Connection Review)
reviewsOf o = o .: "reviews" >>= decodeConnection decodeReview


-- | The @reviewThreads@ connection of a pull request object.
threadsOf :: Object -> Parser (Connection Thread)
threadsOf o = o .: "reviewThreads" >>= decodeConnection decodeThread


-- | The @timelineItems@ connection of a pull request object. Its stated
-- size is @filteredCount@, the count after @since@ and the item types
-- are applied; @totalCount@ ignores both. On a page after a cursor it
-- counts the items after that cursor (probed: 142 on the first page, 42
-- on the second), so only the first page's count is the whole listing's.
timelineOf :: Object -> Parser (Connection TimelineItem)
timelineOf o = o .: "timelineItems" >>= withObject "timelineItems" connection
  where
    connection t = do
        nodes <- t .: "nodes" >>= Aeson.withArray "nodes" (traverse decodeTimelineItem . filter (/= Null) . toList)
        (hasNextPage, endCursor) <-
            t .: "pageInfo" >>= withObject "pageInfo" (\p -> (,) <$> p .: "hasNextPage" <*> p .:? "endCursor")
        totalCount <- t .: "filteredCount"
        pure Connection {nodes, hasNextPage, endCursor, totalCount}


-- | The head commit's rollup contexts, from @commits(last: 1)@: an empty
-- connection, with nothing stated, while the rollup is @null@.
checksOf :: Object -> Parser (Connection Check)
checksOf o = do
    commits <- o .: "commits" >>= withObject "commits" (.: "nodes")
    headCommit <- case commits of
        [one] -> withObject "PullRequestCommit" (.: "commit") one
        _ -> fail $ "commits: expected the one head commit, got " <> show (length commits)
    rollup <- withObject "commit" (.:? "statusCheckRollup") headCommit
    case rollup of
        Nothing -> pure Connection {nodes = [], hasNextPage = False, endCursor = Nothing, totalCount = 0}
        Just r -> withObject "statusCheckRollup" (.: "contexts") r >>= decodeConnection decodeCheck


-- | An @IssueComment@ or a @PullRequestReviewComment@: its author (the
-- ghost login when the account is gone), times, body and url.
decodeComment :: Value -> Parser Comment
decodeComment = withObject "comment" $ \o -> do
    by <- o .:? "author" >>= actorOf
    at <- o .: "createdAt" >>= decodeTime
    updatedAt <- o .: "updatedAt" >>= decodeTime
    body <- o .: "body"
    url <- Url <$> o .: "url"
    pure Comment {by, at, updatedAt, body, url}


-- | A @PullRequestReview@: its author, state, body, submission time, the
-- commit it was made on and its url. A review with no submission time
-- (a pending one) or no commit fails by name.
decodeReview :: Value -> Parser Review
decodeReview = withObject "review" $ \o -> do
    by <- o .:? "author" >>= actorOf
    at <- o .: "submittedAt" >>= decodeTime
    state <- o .: "state" >>= vendorValue "state" parseReviewState
    body <- o .: "body"
    commit <- o .: "commit" >>= withObject "commit" ((.: "oid") >=> decodeSha)
    url <- Url <$> o .: "url"
    pure Review {by, at, state, body, commit, url}


-- | A @PullRequestReviewThread@: its site, whether it is resolved and by
-- whom, whether its line is outdated, and its comments, the root first.
-- Unresolved with a resolver is refused; a thread with no comment, or
-- with more comments than its one page holds, is refused by name.
decodeThread :: Value -> Parser Thread
decodeThread = withObject "thread" $ \o -> do
    site <- CommentSite . Path <$> o .: "path" <*> lineRefOf o
    resolved <- o .: "isResolved"
    resolvedBy <- o .:? "resolvedBy" >>= traverse decodeLogin
    resolution <- case (resolved, resolvedBy) of
        (True, _) -> pure Resolved
        (False, Nothing) -> pure Unresolved
        (False, Just _) -> fail "isResolved: false, yet resolvedBy names a login"
    standing <- standingOf <$> o .: "isOutdated"
    comments <- o .: "comments" >>= wholeConnection "comments" decodeComment >>= nonEmptyOf "comments"
    pure Thread {site, resolution, standing, resolvedBy, comments}


-- | Where a thread sits, from the vendor's fields: @subjectType@ @FILE@
-- is the whole file; for @LINE@, @diffSide@ @RIGHT@ is a line of the new
-- file and @LEFT@ a line of the old one, at @line@ ("the line in the file
-- to which this thread refers", null once later pushes moved the diff
-- under it) or else at @originalLine@ ("the original line in the file to
-- which this thread refers"); neither set is a line GitHub does not name.
-- From @{subjectType: LINE, diffSide: RIGHT, line: null, originalLine:
-- 45}@ the site is @OnNewLine 45@, with the thread's standing saying it
-- is outdated.
lineRefOf :: Object -> Parser LineRef
lineRefOf o = do
    subject <- o .: "subjectType"
    side <- o .: "diffSide"
    line <- o .:? "line"
    originalLine <- o .:? "originalLine"
    case subject :: Text of
        "FILE" -> pure OnFile
        "LINE" -> do
            onLine <- case side :: Text of
                "RIGHT" -> pure OnNewLine
                "LEFT" -> pure OnOldLine
                other -> fail $ "diffSide: unknown value " <> show other
            pure $ maybe OnUnknownLine onLine (line <|> originalLine)
        other -> fail $ "subjectType: unknown value " <> show other


-- | A timeline item by its @__typename@: a commit at its committed date;
-- a force push, a closing, a merging or a reopening at its time, by its
-- actor (the ghost login when the account is gone). A force push whose
-- before or after commit GitHub no longer has fails by name.
decodeTimelineItem :: Value -> Parser TimelineItem
decodeTimelineItem = withObject "timeline item" $ \o ->
    o .: "__typename" >>= \case
        ("PullRequestCommit" :: Text) -> o .: "commit" >>= withObject "commit" committed
        "HeadRefForcePushedEvent" -> do
            at <- o .: "createdAt" >>= decodeTime
            by <- o .:? "actor" >>= actorOf
            from <- o .: "beforeCommit" >>= withObject "beforeCommit" ((.: "oid") >=> decodeSha)
            to <- o .: "afterCommit" >>= withObject "afterCommit" ((.: "oid") >=> decodeSha)
            pure TimelineItem {at, event = ForcePushed ForcePush {by, from, to}}
        "ClosedEvent" -> actorEvent ClosedBy o
        "MergedEvent" -> actorEvent MergedBy o
        "ReopenedEvent" -> actorEvent ReopenedBy o
        other -> fail $ "__typename: unknown value " <> show other
  where
    committed c = do
        at <- c .: "committedDate" >>= decodeTime
        sha <- c .: "oid" >>= decodeSha
        pure TimelineItem {at, event = Committed sha}
    actorEvent make o = do
        at <- o .: "createdAt" >>= decodeTime
        by <- o .:? "actor" >>= actorOf
        pure TimelineItem {at, event = make by}


-- | A rollup context by its @__typename@: a @CheckRun@ (its name, its
-- progress from status and conclusion, the job behind it when a workflow
-- run stands behind it, its details url and the required flag) or a
-- @StatusContext@ (its context as the name, its state, its target url and
-- the required flag). A check run's job is its own @databaseId@ with its
-- workflow run's @databaseId@ and @runAttempt@.
decodeCheck :: Value -> Parser Check
decodeCheck = withObject "context" $ \o ->
    o .: "__typename" >>= \case
        ("CheckRun" :: Text) -> do
            name <- CheckName <$> o .: "name"
            status <- o .: "status" >>= vendorValue "status" parseCheckStatus
            conclusion <- o .:? "conclusion" >>= traverse (vendorValue "conclusion" parseCheckConclusion)
            progress <- either fail pure $ progressOf status conclusion
            run <- o .: "checkSuite" >>= withObject "checkSuite" (.:? "workflowRun")
            job <- traverse (jobOf o) run
            url <- fmap Url <$> o .:? "detailsUrl"
            requirement <- requirementOf <$> o .: "isRequired"
            pure Check {name, facts = FromCheckRun CheckRunFacts {progress, job}, requirement, url}
        "StatusContext" -> do
            name <- CheckName <$> o .: "context"
            state <- o .: "state" >>= vendorValue "state" parseCommitStatus
            url <- fmap Url <$> o .:? "targetUrl"
            requirement <- requirementOf <$> o .: "isRequired"
            pure Check {name, facts = FromStatusContext state, requirement, url}
        other -> fail $ "__typename: unknown value " <> show other
  where
    jobOf o = withObject "workflowRun" $ \r -> do
        jobId <- JobId <$> o .: "databaseId"
        runId <- RunId <$> r .: "databaseId"
        attempt <- RunAttempt <$> r .: "runAttempt"
        pure JobRef {jobId, runId, attempt}


-- | A check run's progress from its status and conclusion: GitHub pairs
-- @COMPLETED@ with a conclusion and nothing else, so @COMPLETED@ with none
-- and any other status with one are refused, by name. From @COMPLETED@
-- and @SUCCESS@ the progress is @CompletedWith ConclusionSuccess@; from
-- @IN_PROGRESS@ and none, @NotCompleted CheckInProgress@.
progressOf :: CheckStatus -> Maybe CheckConclusion -> Either String CheckRunProgress
progressOf CheckCompleted (Just conclusion) = Right $ CompletedWith conclusion
progressOf CheckCompleted Nothing = Left "conclusion: none, yet the status is COMPLETED"
progressOf status Nothing = Right $ NotCompleted status
progressOf status (Just _) = Left $ "conclusion: set, yet the status is " <> T.unpack (checkStatusName status)


-- | The login GitHub shows for a deleted account: "I take the place of
-- user accounts that have been deleted" (@github.com/ghost@).
ghostLogin :: Login
ghostLogin = Login "ghost"


-- | An @Actor@'s login; GitHub sends @null@ for a deleted account, which
-- reads as 'ghostLogin'.
actorOf :: Maybe Value -> Parser Login
actorOf = maybe (pure ghostLogin) decodeLogin


-- | The @isOutdated@ flag as a standing.
standingOf :: Bool -> LineStanding
standingOf outdated = if outdated then Outdated else Current


-- | The @isRequired@ flag as a requirement.
requirementOf :: Bool -> Requirement
requirementOf required = if required then Required else Optional


-- | A nested connection read whole on one page: its nodes, refused by
-- name when GitHub states more than the page holds. A listing past one
-- page would need a query by the node's id.
wholeConnection :: String -> (Value -> Parser a) -> Value -> Parser [a]
wholeConnection field decode = withObject field $ \c -> do
    stated <- c .: "totalCount"
    nodes <- c .: "nodes" >>= Aeson.withArray "nodes" (traverse decode . filter (/= Null) . toList)
    when (stated /= length nodes) $
        fail $
            field <> ": GitHub stated " <> show (stated :: Int) <> ", the page holds " <> show (length nodes)
    pure nodes


-- | At least one entry, else a failure naming the field.
nonEmptyOf :: String -> [a] -> Parser (NonEmpty a)
nonEmptyOf field = maybe (fail $ field <> ": none") pure . NE.nonEmpty


-- | A vendor enum's value from its spelling, else a failure naming the
-- field and the spelling.
vendorValue :: String -> (Text -> Maybe a) -> Text -> Parser a
vendorValue field parse raw = maybe (fail $ field <> ": unknown value " <> show raw) pure $ parse raw
