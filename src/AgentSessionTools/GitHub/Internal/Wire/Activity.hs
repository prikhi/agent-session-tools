{- | Decoders from the activity query's reply into "AgentSessionTools.GitHub.Activity".
The query itself is "AgentSessionTools.GitHub.Internal.Activity.Query".
An enum value the tool does not know fails by name; an impossible
pairing of the wire's fields (a check run completed with no conclusion)
is refused at decoding. 'activityOf' builds the activity from every
connection's nodes whole. The window cut the comments pass through is
here too. The pull request object's reader ('atPullRequest') and the
facts' decoder ('decodePullFacts') are exported, since another reply of
the query carries the same object.
-}
module AgentSessionTools.GitHub.Internal.Wire.Activity
    ( -- * The first reply
      ActivityReply (..)
    , PullFacts (..)
    , decodeActivityReply
    , activityOf
    , atPullRequest
    , decodePullFacts

      -- * One connection, for a later page
    , decodeCommentsPage
    , decodeReviewsPage
    , decodeReviewThreadsPage
    , decodeTimelinePage
    , decodeChecksPage

      -- * Nodes
    , decodeComment
    , decodeReview
    , decodeReviewThread
    , decodeTimelineItem
    , decodeCheck
    , progressOf

      -- * The window
    , cutAtWindow
    ) where

import Control.Applicative ((<|>))
import Control.Monad (when, (>=>))
import Data.Aeson (Object, Value (..), withObject, (.:), (.:?))
import Data.Aeson.Types (Parser)
import Data.Foldable (toList)
import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)
import Data.Time (UTCTime)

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
    , ReviewThread (..)
    , TimelineEvent (..)
    , TimelineItem (..)
    )
import AgentSessionTools.GitHub.Checks
    ( CheckConclusion
    , CheckFacts (..)
    , CheckName (..)
    , CheckRunFacts (..)
    , CheckRunProgress (..)
    , CheckStatus (..)
    , JobId (..)
    , JobRef (..)
    , RunAttempt (..)
    , RunId (..)
    , checkStatusName
    , parseCheckConclusion
    , parseCheckStatus
    , parseCommitStatus
    )
import AgentSessionTools.GitHub.Internal.Http.Paging (Connection (..), WindowCut (..), decodeConnection)
import AgentSessionTools.GitHub.Internal.Wire
    ( decodeBranch
    , decodeLogin
    , decodeSha
    , decodeTime
    , readinessOf
    , vendorValue
    )
import AgentSessionTools.GitHub.Pull (PullState, parsePullState)
import AgentSessionTools.GitHub.Types
    ( Branch
    , CommentSite (..)
    , LineRef (..)
    , LineStanding (..)
    , Login (unLogin)
    , MergeStateStatus
    , MergeableState
    , Path (..)
    , Readiness
    , Sha
    , ThreadResolution (..)
    , Url (..)
    , ghostLogin
    , parseLogin
    , parseMergeStateStatus
    , parseMergeableState
    , parseReviewState
    )


-- | The first reply: the pull request's facts and the first page of each
-- connection.
data ActivityReply = ActivityReply
    { pull :: PullFacts
    -- ^ The pull request's own fields.
    , comments :: Connection Comment
    -- ^ The first page of the conversation comments.
    , reviews :: Connection Review
    -- ^ The first page of the submitted reviews.
    , reviewThreads :: Connection ReviewThread
    -- ^ The first page of the review threads.
    , timeline :: Connection TimelineItem
    -- ^ The first page of the timeline items.
    , checks :: Connection Check
    -- ^ The first page of the head commit's rollup contexts.
    }
    deriving stock (Eq, Show)


-- | The pull request's own fields of the query.
data PullFacts = PullFacts
    { title :: Text
    -- ^ The title, one line.
    , state :: PullState
    -- ^ Open, closed or merged.
    , readiness :: Readiness
    -- ^ Draft or ready.
    , headSha :: Sha
    -- ^ The commit the head ref points at.
    , base :: Branch
    -- ^ The branch it merges into.
    , mergeable :: MergeableState
    -- ^ Whether it can be merged, as GitHub last computed it.
    , mergeState :: MergeStateStatus
    -- ^ GitHub's merge state, @BEHIND@ among its values.
    , url :: Url
    -- ^ Its page on the web.
    }
    deriving stock (Eq, Show)


-- | The reply's @data@ to a first page.
decodeActivityReply :: Value -> Parser ActivityReply
decodeActivityReply = atPullRequest $ \pullRequest -> do
    pull <- decodePullFacts pullRequest
    comments <- commentsOf pullRequest
    reviews <- reviewsOf pullRequest
    reviewThreads <- reviewThreadsOf pullRequest
    timeline <- timelineOf pullRequest
    checks <- checksOf pullRequest
    pure ActivityReply {pull, comments, reviews, reviewThreads, timeline, checks}


-- | The activity from the pull request's facts and every connection's
-- nodes, whole.
activityOf
    :: PullFacts -> [Comment] -> [Review] -> [ReviewThread] -> [TimelineItem] -> [Check] -> PullActivity
activityOf facts comments reviews reviewThreads timeline checks =
    PullActivity
        { title = facts.title
        , state = facts.state
        , readiness = facts.readiness
        , headSha = facts.headSha
        , base = facts.base
        , mergeable = facts.mergeable
        , mergeState = facts.mergeState
        , url = facts.url
        , comments
        , reviews
        , reviewThreads
        , timeline
        , checks
        }


-- | The reply's @data@ to a page of the comments.
decodeCommentsPage :: Value -> Parser (Connection Comment)
decodeCommentsPage = atPullRequest commentsOf


-- | The reply's @data@ to a page of the reviews.
decodeReviewsPage :: Value -> Parser (Connection Review)
decodeReviewsPage = atPullRequest reviewsOf


-- | The reply's @data@ to a page of the review threads.
decodeReviewThreadsPage :: Value -> Parser (Connection ReviewThread)
decodeReviewThreadsPage = atPullRequest reviewThreadsOf


-- | The reply's @data@ to a page of the timeline items.
decodeTimelinePage :: Value -> Parser (Connection TimelineItem)
decodeTimelinePage = atPullRequest timelineOf


-- | The reply's @data@ to a page of the head commit's checks.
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
-- computes it; @mergeStateStatus@ is one of the eight values of
-- @MergeStateStatus@, required, an unlisted one failing by name. From
-- @{"mergeable": "MERGEABLE", "mergeStateStatus": "BEHIND", ...}@ the
-- facts carry 'Mergeable' and 'MergeBehind'.
decodePullFacts :: Object -> Parser PullFacts
decodePullFacts pullRequest = do
    title <- pullRequest .: "title"
    state <- pullRequest .: "state" >>= vendorValue "state" parsePullState
    readiness <- readinessOf <$> pullRequest .: "isDraft"
    headSha <- pullRequest .: "headRefOid" >>= decodeSha
    base <- pullRequest .: "baseRefName" >>= decodeBranch
    mergeable <- pullRequest .: "mergeable" >>= vendorValue "mergeable" parseMergeableState
    mergeState <- pullRequest .: "mergeStateStatus" >>= vendorValue "mergeStateStatus" parseMergeStateStatus
    url <- Url <$> pullRequest .: "url"
    pure PullFacts {title, state, readiness, headSha, base, mergeable, mergeState, url}


-- | The @comments@ connection of a pull request object.
commentsOf :: Object -> Parser (Connection Comment)
commentsOf pullRequest = pullRequest .: "comments" >>= decodeConnection "totalCount" decodeComment


-- | The @reviews@ connection of a pull request object.
reviewsOf :: Object -> Parser (Connection Review)
reviewsOf pullRequest = pullRequest .: "reviews" >>= decodeConnection "totalCount" decodeReview


-- | The @reviewThreads@ connection of a pull request object.
reviewThreadsOf :: Object -> Parser (Connection ReviewThread)
reviewThreadsOf pullRequest = pullRequest .: "reviewThreads" >>= decodeConnection "totalCount" decodeReviewThread


-- | The @timelineItems@ connection of a pull request object. Its stated
-- size is @filteredCount@, the count after @since@ and the item types
-- are applied; @totalCount@ ignores both. On a page after a cursor it
-- counts the items after that cursor (probed: 142 on the first page, 42
-- on the second), so only the first page's count is the whole listing's.
timelineOf :: Object -> Parser (Connection TimelineItem)
timelineOf pullRequest = pullRequest .: "timelineItems" >>= decodeConnection "filteredCount" decodeTimelineItem


-- | The head commit's rollup contexts, from @commits(last: 1)@: an empty
-- connection, with nothing stated, while the rollup is @null@.
checksOf :: Object -> Parser (Connection Check)
checksOf pullRequest = do
    commits <- pullRequest .: "commits" >>= withObject "commits" (.: "nodes")
    headCommit <- case commits of
        [one] -> withObject "PullRequestCommit" (.: "commit") one
        _ -> fail $ "commits: expected the one head commit, got " <> show (length commits)
    rollup <- withObject "commit" (.:? "statusCheckRollup") headCommit
    case rollup of
        Nothing -> pure Connection {nodes = [], hasNextPage = False, endCursor = Nothing, totalCount = 0}
        Just found -> withObject "statusCheckRollup" (.: "contexts") found >>= decodeConnection "totalCount" decodeCheck


-- | An @IssueComment@ or a @PullRequestReviewComment@: its author (the
-- ghost login when the account is gone), times, body and url.
decodeComment :: Value -> Parser Comment
decodeComment = withObject "comment" $ \comment -> do
    by <- comment .:? "author" >>= actorOf
    at <- comment .: "createdAt" >>= decodeTime
    updatedAt <- comment .: "updatedAt" >>= decodeTime
    body <- comment .: "body"
    url <- Url <$> comment .: "url"
    pure Comment {by, at, updatedAt, body, url}


-- | A @PullRequestReview@: its author, state, body, submission time, the
-- commit it was made on and its url. A review with no submission time
-- (a pending one) or no commit fails by name.
decodeReview :: Value -> Parser Review
decodeReview = withObject "review" $ \review -> do
    by <- review .:? "author" >>= actorOf
    at <- review .: "submittedAt" >>= decodeTime
    state <- review .: "state" >>= vendorValue "state" parseReviewState
    body <- review .: "body"
    commit <- review .: "commit" >>= withObject "commit" ((.: "oid") >=> decodeSha)
    url <- Url <$> review .: "url"
    pure Review {by, at, state, body, commit, url}


-- | A @PullRequestReviewThread@: its site, whether it is resolved and by
-- whom (@isResolved@ and @resolvedBy { login }@ through 'resolutionOf'),
-- whether its line is outdated, and its comments, the root first. A
-- thread with no comment, or with more comments than its one page holds,
-- is refused by name.
decodeReviewThread :: Value -> Parser ReviewThread
decodeReviewThread = withObject "thread" $ \thread -> do
    site <- CommentSite . Path <$> thread .: "path" <*> lineRefOf thread
    resolver <- thread .:? "resolvedBy" >>= traverse decodeLogin
    resolution <- (`resolutionOf` resolver) <$> thread .: "isResolved"
    standing <- standingOf <$> thread .: "isOutdated"
    comments <- thread .: "comments" >>= wholeConnection "comments" decodeComment >>= nonEmptyOf "comments"
    pure ReviewThread {site, resolution, standing, comments}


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
lineRefOf thread = do
    subject <- thread .: "subjectType"
    side <- thread .: "diffSide"
    line <- thread .:? "line"
    originalLine <- thread .:? "originalLine"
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
decodeTimelineItem = withObject "timeline item" $ \item ->
    item .: "__typename" >>= \case
        ("PullRequestCommit" :: Text) -> item .: "commit" >>= withObject "commit" committed
        "HeadRefForcePushedEvent" -> do
            at <- item .: "createdAt" >>= decodeTime
            by <- item .:? "actor" >>= actorOf
            from <- item .: "beforeCommit" >>= withObject "beforeCommit" ((.: "oid") >=> decodeSha)
            to <- item .: "afterCommit" >>= withObject "afterCommit" ((.: "oid") >=> decodeSha)
            pure TimelineItem {at, event = ForcePushed ForcePush {by, from, to}}
        "ClosedEvent" -> actorEvent ClosedBy item
        "MergedEvent" -> actorEvent MergedBy item
        "ReopenedEvent" -> actorEvent ReopenedBy item
        other -> fail $ "__typename: unknown value " <> show other
  where
    committed commit = do
        at <- commit .: "committedDate" >>= decodeTime
        sha <- commit .: "oid" >>= decodeSha
        pure TimelineItem {at, event = Committed sha}
    actorEvent make item = do
        at <- item .: "createdAt" >>= decodeTime
        by <- item .:? "actor" >>= actorOf
        pure TimelineItem {at, event = make by}


-- | A rollup context by its @__typename@: a @CheckRun@ (its name, its
-- progress from status and conclusion, the job behind it when a workflow
-- run stands behind it, its details url and the required flag) or a
-- @StatusContext@ (its context as the name, its state, its target url and
-- the required flag). A check run's job is its own @databaseId@ with its
-- workflow run's @databaseId@ and @runAttempt@.
decodeCheck :: Value -> Parser Check
decodeCheck = withObject "context" $ \context ->
    context .: "__typename" >>= \case
        ("CheckRun" :: Text) -> do
            name <- CheckName <$> context .: "name"
            status <- context .: "status" >>= vendorValue "status" parseCheckStatus
            conclusion <- context .:? "conclusion" >>= traverse (vendorValue "conclusion" parseCheckConclusion)
            progress <- either fail pure $ progressOf status conclusion
            run <- context .: "checkSuite" >>= withObject "checkSuite" (.:? "workflowRun")
            job <- traverse (jobOf context) run
            url <- fmap Url <$> context .:? "detailsUrl"
            requirement <- requirementOf <$> context .: "isRequired"
            pure Check {name, facts = FromCheckRun CheckRunFacts {progress, job}, requirement, url}
        "StatusContext" -> do
            name <- CheckName <$> context .: "context"
            state <- context .: "state" >>= vendorValue "state" parseCommitStatus
            url <- fmap Url <$> context .:? "targetUrl"
            requirement <- requirementOf <$> context .: "isRequired"
            pure Check {name, facts = FromStatusContext state, requirement, url}
        other -> fail $ "__typename: unknown value " <> show other
  where
    jobOf context = withObject "workflowRun" $ \run -> do
        jobId <- JobId <$> context .: "databaseId"
        runId <- RunId <$> run .: "databaseId"
        attempt <- RunAttempt <$> run .: "runAttempt"
        pure JobRef {jobId, runId, attempt}


-- | A check run's progress from its status and conclusion: GitHub pairs
-- @COMPLETED@ with a conclusion and nothing else (probed: 151 completed
-- runs all with a conclusion, 10 unfinished all without), so @COMPLETED@
-- with none and any other status with one are refused, by name. From
-- @COMPLETED@ and @SUCCESS@ the progress is @CompletedWith
-- ConclusionSuccess@; from @IN_PROGRESS@ and none, @NotCompleted
-- CheckInProgress@.
progressOf :: CheckStatus -> Maybe CheckConclusion -> Either String CheckRunProgress
progressOf CheckCompleted (Just conclusion) = Right $ CompletedWith conclusion
progressOf CheckCompleted Nothing = Left "conclusion: none, yet the status is COMPLETED"
progressOf status Nothing = Right $ NotCompleted status
progressOf status (Just _) = Left $ "conclusion: set, yet the status is " <> T.unpack (checkStatusName status)


-- | An @Actor@'s login: @null@ (a deleted account) reads as 'ghostLogin';
-- a @Bot@ by its @__typename@ whose login lacks the @[bot]@ suffix gains
-- it, since GraphQL names a GitHub App by its bare slug where the web,
-- REST and the profile spell @name[bot]@ (the GraphQL reference's @Bot@
-- object, on its Apps page, describes @login@ as the actor's username
-- and spells no suffix rule, so the live reads decide); an actor node
-- without the @__typename@ key (an older capture), or of any other
-- type, reads its login as sent. From
-- @{"__typename": "Bot", "login": "example-bot"}@ it is
-- @example-bot[bot]@; from @{"login": "example-user"}@, @example-user@.
actorOf :: Maybe Value -> Parser Login
actorOf = maybe (pure ghostLogin) $ \actor -> do
    login <- decodeLogin actor
    typename <- withObject "Actor" (.:? "__typename") actor
    case typename of
        Just ("Bot" :: Text)
            | not ("[bot]" `T.isSuffixOf` login.unLogin) ->
                either (fail . T.unpack) pure $ parseLogin $ login.unLogin <> "[bot]"
        _ -> pure login


-- | The @isResolved@ flag and the @resolvedBy@ login as a resolution: an
-- unresolved thread is 'Unresolved' whatever @resolvedBy@ says; a
-- resolved one carries the login when GitHub names one, 'Nothing' when
-- it sends null. From @isResolved@ true and the login @example-user@ it
-- is @Resolved (Just example-user)@; from true and null, @Resolved
-- Nothing@; from false and any login, 'Unresolved'.
resolutionOf :: Bool -> Maybe Login -> ThreadResolution
resolutionOf resolved resolver = if resolved then Resolved resolver else Unresolved


-- | The @isOutdated@ flag as a standing.
standingOf :: Bool -> LineStanding
standingOf outdated = if outdated then Outdated else Current


-- | The @isRequired@ flag as a requirement.
requirementOf :: Bool -> Requirement
requirementOf required = if required then Required else Optional


-- | A nested connection read whole on one page: its nodes, refused by
-- name when GitHub states more than the page holds. A listing past one
-- page would need a query by the node's id: the trigger is the first
-- refusal seen on a real pull request (a thread of more than 100
-- comments), which the failure names.
wholeConnection :: String -> (Value -> Parser a) -> Value -> Parser [a]
wholeConnection field decode = withObject field $ \connection -> do
    stated <- connection .: "totalCount"
    nodes <- connection .: "nodes" >>= Aeson.withArray "nodes" (traverse decode . filter (/= Null) . toList)
    when (stated /= length nodes) $
        fail $
            field <> ": GitHub stated " <> show (stated :: Int) <> ", the page holds " <> show (length nodes)
    pure nodes


-- | At least one entry, else a failure naming the field.
nonEmptyOf :: String -> [a] -> Parser (NonEmpty a)
nonEmptyOf field = maybe (fail $ field <> ": none") pure . NE.nonEmpty


-- | The comments of a page, newest first by update time, cut at the first
-- one updated before the window's start. For a window from 10:00 and a
-- page updated at 12:00, 11:00, 09:00 and 08:00, the first two are kept
-- and the listing is read short.
cutAtWindow :: UTCTime -> [Comment] -> WindowCut Comment
cutAtWindow since comments
    | length kept == length comments = AllWithin kept
    | otherwise = ReadShort kept
  where
    kept = takeWhile ((>= since) . (.updatedAt)) comments
