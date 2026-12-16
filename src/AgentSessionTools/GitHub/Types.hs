{- | The closed types every reader of GitHub shares: GitHub's values,
decoded from the vendor's strings by "AgentSessionTools.GitHub.Internal.Wire"
(an unknown value fails decoding by name), the repository, and the path a
request names. A value with rules has its parser beside it. The failures
every GitHub call answers with are "AgentSessionTools.GitHub.Failure";
the pull request as GitHub shows it is "AgentSessionTools.GitHub.Pull".

TODO: the GitHub layer becomes its own package when a second consumer
imports it.
-}
module AgentSessionTools.GitHub.Types
    ( -- * Numbers, ids and names
      PullNumber (..)
    , Sha (unSha)
    , mkSha
    , Login (..)
    , Branch (..)
    , Path (..)
    , Url (..)
    , CheckName (..)
    , JobName (..)
    , JobId (..)
    , RunId (..)
    , RunAttempt (..)
    , StepName (..)
    , NextCommand (..)
    , Seconds (..)
    , NonZeroExit (unNonZeroExit)
    , mkNonZeroExit

      -- * Comments and reviews
    , CommentSite (..)
    , LineRef (..)
    , ThreadResolution (..)
    , LineStanding (..)
    , Readiness (..)
    , ReviewState (..)
    , reviewStateName
    , parseReviewState

      -- * Checks
    , CheckStatus (..)
    , checkStatusName
    , parseCheckStatus
    , CheckConclusion (..)
    , checkConclusionName
    , parseCheckConclusion
    , CommitStatus (..)
    , commitStatusName
    , parseCommitStatus
    , MergeableState (..)
    , mergeableStateName
    , parseMergeableState
    , Bucket (..)
    , CheckRunProgress (..)
    , CheckFacts (..)
    , CheckRunFacts (..)
    , JobRef (..)

      -- * The repository
    , RepoRef (..)
    , Owner (..)
    , RepoName (..)
    , parseRepoRef
    , renderRepoRef
    , repoSegments

      -- * Paths on the API
    , ApiPath
    , ApiRoot (..)
    , apiPath
    , graphqlPath
    , apiPathRoot
    , apiPathPieces
    , renderApiPath
    ) where

import Data.Char (isDigit, isHexDigit, isLower)
import Data.Text (Text)

import Data.Text qualified as T


-- | A pull request's number in its repository.
newtype PullNumber = PullNumber {unPullNumber :: Int}
    deriving stock (Eq, Ord, Show)


-- | A full 40-digit commit id.
newtype Sha = Sha {unSha :: Text}
    deriving stock (Eq, Ord, Show)


-- | Accept 40 lowercase hex digits; an abbreviation or an upper-case digit
-- is refused.
mkSha :: Text -> Either Text Sha
mkSha raw
    | T.length raw == 40 && T.all lowerHex raw = Right $ Sha raw
    | otherwise = Left $ "not a full commit id (40 lowercase hex digits): " <> raw
  where
    lowerHex c = isHexDigit c && (isDigit c || isLower c)


-- | A GitHub login, bots included (`example-bot[bot]`).
newtype Login = Login {unLogin :: Text}
    deriving stock (Eq, Ord, Show)


-- | A branch name without `refs/heads/`.
newtype Branch = Branch {unBranch :: Text}
    deriving stock (Eq, Ord, Show)


-- | A path inside the repository.
newtype Path = Path {unPath :: Text}
    deriving stock (Eq, Ord, Show)


-- | An https URL as GitHub returned it.
newtype Url = Url {unUrl :: Text}
    deriving stock (Eq, Show)


-- | A check's name as the rollup shows it (`build (ubuntu-latest)`).
newtype CheckName = CheckName {unCheckName :: Text}
    deriving stock (Eq, Ord, Show)


-- | A workflow job's name as the jobs API shows it; the same text as its check's name.
newtype JobName = JobName {unJobName :: Text}
    deriving stock (Eq, Ord, Show)


-- | A job's database id; a rerun gives the job a new one.
newtype JobId = JobId {unJobId :: Int}
    deriving stock (Eq, Ord, Show)


-- | A workflow run's database id; a rerun keeps it.
newtype RunId = RunId {unRunId :: Int}
    deriving stock (Eq, Ord, Show)


-- | A workflow run's attempt; a manual retry or a rerun raises it.
newtype RunAttempt = RunAttempt {unRunAttempt :: Int}
    deriving stock (Eq, Ord, Show)


-- | A step's name inside a job.
newtype StepName = StepName {unStepName :: Text}
    deriving stock (Eq, Show)


-- | A command the agent can run as printed: whole, no placeholder.
newtype NextCommand = NextCommand {unNextCommand :: Text}
    deriving stock (Eq, Show)


-- | A duration in whole seconds.
newtype Seconds = Seconds {unSeconds :: Int}
    deriving stock (Eq, Ord, Show)


-- | A process exit code other than zero; the parser refuses zero.
newtype NonZeroExit = NonZeroExit {unNonZeroExit :: Int}
    deriving stock (Eq, Show)


-- | Accept any exit code but zero.
mkNonZeroExit :: Int -> Either Text NonZeroExit
mkNonZeroExit = \case
    0 -> Left "an exit code of zero is not a failure"
    code -> Right $ NonZeroExit code


-- | Where an inline comment sits.
data CommentSite = CommentSite
    { path :: Path
    , line :: LineRef
    }
    deriving stock (Eq, Show)


-- | The line an inline comment refers to.
data LineRef
    = -- | a line of the new file
      OnNewLine Int
    | -- | a removed line
      OnOldLine Int
    | -- | the whole file
      OnFile
    | -- | the reply named no line
      OnUnknownLine
    deriving stock (Eq, Show)


-- | Whether a review thread was marked resolved.
data ThreadResolution
    = Resolved
    | Unresolved
    deriving stock (Eq, Show, Bounded, Enum)


-- | Whether a thread's line survived later pushes.
data LineStanding
    = Current
    | -- | the line moved under a later push
      Outdated
    deriving stock (Eq, Show, Bounded, Enum)


-- | Whether a pull request is a draft.
data Readiness
    = Draft
    | Ready
    deriving stock (Eq, Show, Bounded, Enum)


-- | GitHub's review states; the wire string is the vendor's value.
data ReviewState
    = ReviewPending
    | ReviewCommented
    | ReviewApproved
    | ReviewChangesRequested
    | ReviewDismissed
    deriving stock (Eq, Show, Bounded, Enum)


-- | A review state as GitHub spells it (GraphQL's @PullRequestReviewState@).
reviewStateName :: ReviewState -> Text
reviewStateName = \case
    ReviewPending -> "PENDING"
    ReviewCommented -> "COMMENTED"
    ReviewApproved -> "APPROVED"
    ReviewChangesRequested -> "CHANGES_REQUESTED"
    ReviewDismissed -> "DISMISSED"


-- | A review state from GitHub's spelling.
parseReviewState :: Text -> Maybe ReviewState
parseReviewState = fromName reviewStateName


-- | GitHub's check run status; the wire string is the vendor's value.
data CheckStatus
    = CheckRequested
    | CheckQueued
    | CheckInProgress
    | CheckCompleted
    | CheckWaiting
    | CheckPending
    deriving stock (Eq, Show, Bounded, Enum)


-- | A check run status as GitHub spells it (GraphQL's @CheckStatusState@).
checkStatusName :: CheckStatus -> Text
checkStatusName = \case
    CheckRequested -> "REQUESTED"
    CheckQueued -> "QUEUED"
    CheckInProgress -> "IN_PROGRESS"
    CheckCompleted -> "COMPLETED"
    CheckWaiting -> "WAITING"
    CheckPending -> "PENDING"


-- | A check run status from GitHub's spelling.
parseCheckStatus :: Text -> Maybe CheckStatus
parseCheckStatus = fromName checkStatusName


-- | GitHub's check run conclusion; the wire string is the vendor's value.
data CheckConclusion
    = ConclusionActionRequired
    | ConclusionTimedOut
    | ConclusionCancelled
    | ConclusionFailure
    | ConclusionSuccess
    | ConclusionNeutral
    | ConclusionSkipped
    | ConclusionStartupFailure
    | ConclusionStale
    deriving stock (Eq, Show, Bounded, Enum)


-- | A check run conclusion as GitHub spells it (GraphQL's
-- @CheckConclusionState@).
checkConclusionName :: CheckConclusion -> Text
checkConclusionName = \case
    ConclusionActionRequired -> "ACTION_REQUIRED"
    ConclusionTimedOut -> "TIMED_OUT"
    ConclusionCancelled -> "CANCELLED"
    ConclusionFailure -> "FAILURE"
    ConclusionSuccess -> "SUCCESS"
    ConclusionNeutral -> "NEUTRAL"
    ConclusionSkipped -> "SKIPPED"
    ConclusionStartupFailure -> "STARTUP_FAILURE"
    ConclusionStale -> "STALE"


-- | A check run conclusion from GitHub's spelling.
parseCheckConclusion :: Text -> Maybe CheckConclusion
parseCheckConclusion = fromName checkConclusionName


-- | GitHub's commit status state; the wire string is the vendor's value.
data CommitStatus
    = StatusExpected
    | StatusError
    | StatusFailure
    | StatusPending
    | StatusSuccess
    deriving stock (Eq, Show, Bounded, Enum)


-- | A commit status state as GitHub spells it (GraphQL's @StatusState@).
commitStatusName :: CommitStatus -> Text
commitStatusName = \case
    StatusExpected -> "EXPECTED"
    StatusError -> "ERROR"
    StatusFailure -> "FAILURE"
    StatusPending -> "PENDING"
    StatusSuccess -> "SUCCESS"


-- | A commit status state from GitHub's spelling.
parseCommitStatus :: Text -> Maybe CommitStatus
parseCommitStatus = fromName commitStatusName


-- | GitHub's mergeable state; the wire string is the vendor's value.
data MergeableState
    = Mergeable
    | Conflicting
    | -- | GitHub has not computed it yet
      MergeableUnknown
    deriving stock (Eq, Show, Bounded, Enum)


-- | A mergeable state as GitHub spells it (GraphQL's @MergeableState@).
mergeableStateName :: MergeableState -> Text
mergeableStateName = \case
    Mergeable -> "MERGEABLE"
    Conflicting -> "CONFLICTING"
    MergeableUnknown -> "UNKNOWN"


-- | A mergeable state from GitHub's spelling.
parseMergeableState :: Text -> Maybe MergeableState
parseMergeableState = fromName mergeableStateName


-- | The value whose spelling is the text, if any; an unknown spelling is
-- Nothing, so a decoder can fail by name.
fromName :: (Bounded a, Enum a) => (a -> Text) -> Text -> Maybe a
fromName spell raw = lookup raw [(spell value, value) | value <- [minBound .. maxBound]]


-- | A check's reading, total over the vendor values; computed in Checks.Internal.Bucket, read by checks & watch.
data Bucket
    = -- | ConclusionSuccess, StatusSuccess
      Pass
    | -- | ConclusionFailure, ConclusionActionRequired, StatusError, StatusFailure
      Fail
    | -- | ConclusionCancelled, ConclusionTimedOut, ConclusionStartupFailure, ConclusionStale; red, as Fail is
      Cancel
    | -- | every NotCompleted status, StatusExpected, StatusPending
      Pending
    | -- | ConclusionSkipped, ConclusionNeutral; neither red nor pending
      Skipping
    deriving stock (Eq, Show, Bounded, Enum)


-- | A check run's progress: GitHub pairs COMPLETED with a conclusion & nothing else; the decoder refuses the other pairings by name.
data CheckRunProgress
    = NotCompleted CheckStatus
    | CompletedWith CheckConclusion
    deriving stock (Eq, Show)


-- | What a check on the rollup is: a check run (a workflow job or an app's check) or a commit status.
data CheckFacts
    = FromCheckRun CheckRunFacts
    | FromStatusContext CommitStatus
    deriving stock (Eq, Show)


-- | A check run's facts.
data CheckRunFacts = CheckRunFacts
    { progress :: CheckRunProgress
    , job :: Maybe JobRef
    -- ^ Nothing when no workflow run stands behind the check run (an app's check)
    }
    deriving stock (Eq, Show)


-- | A job on the rollup, by its run.
data JobRef = JobRef
    { jobId :: JobId
    , runId :: RunId
    , attempt :: RunAttempt
    }
    deriving stock (Eq, Show)


-- | A repository on GitHub, such as @example-org/example-repo@.
data RepoRef = RepoRef
    { owner :: Owner
    , name :: RepoName
    }
    deriving stock (Eq, Ord, Show)


-- | The user or organisation that owns a repository.
newtype Owner = Owner {unOwner :: Text}
    deriving stock (Eq, Ord, Show)


-- | A repository's name within its owner.
newtype RepoName = RepoName {unRepoName :: Text}
    deriving stock (Eq, Ord, Show)


-- | Read @owner/name@; both parts must be non-empty and contain no further
-- slash.
parseRepoRef :: Text -> Either Text RepoRef
parseRepoRef raw = case T.splitOn "/" raw of
    [o, n] | not (T.null o) && not (T.null n) -> Right $ RepoRef (Owner o) (RepoName n)
    _ -> Left $ "not owner/name: " <> raw


-- | @owner/name@.
renderRepoRef :: RepoRef -> Text
renderRepoRef r = r.owner.unOwner <> "/" <> r.name.unRepoName


-- | @repos/<owner>/<name>@ as API path segments, the prefix of every
-- repository endpoint.
repoSegments :: RepoRef -> [Text]
repoSegments r = ["repos", r.owner.unOwner, r.name.unRepoName]


-- | A path on the API, as segments under one of its roots. It holds no
-- host, query or credentials, so it is safe in logs and errors.
data ApiPath = ApiPath ApiRoot [Text]
    deriving stock (Eq, Show)


-- | Which root a path is under.
data ApiRoot
    = -- | The REST API, at the API root.
      RestRoot
    | -- | The GraphQL endpoint, @graphql@ under the API root.
      GraphQLRoot
    deriving stock (Eq, Show, Bounded, Enum)


-- | A path under the REST API from its segments, such as
-- @["repos", "example-org", "example-repo"]@.
apiPath :: [Text] -> ApiPath
apiPath = ApiPath RestRoot


-- | The GraphQL endpoint.
graphqlPath :: ApiPath
graphqlPath = ApiPath GraphQLRoot []


-- | The root a path is under.
apiPathRoot :: ApiPath -> ApiRoot
apiPathRoot (ApiPath root _) = root


-- | The path's segments below its root.
apiPathPieces :: ApiPath -> [Text]
apiPathPieces (ApiPath _ segments) = segments


-- | @/repos/example-org/example-repo@ for a path under the REST API;
-- @/graphql@ for GraphQL.
renderApiPath :: ApiPath -> Text
renderApiPath (ApiPath root segments) = prefix <> T.concat (map ("/" <>) segments)
  where
    prefix = case root of
        RestRoot -> ""
        GraphQLRoot -> "/graphql"
