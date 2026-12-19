{- | A check as GitHub reports it: its names and ids on the rollup
(GitHub's @StatusCheckRollup@: every check run and status context on a
commit) and in the workflow runs behind it, the vendor enums of a check
run's status and conclusion and of a commit status, the tool's bucket
over them with the sort into it ('bucketOf'), the reads of it ('isRed',
'isConcluded'; 'isStopped' on a conclusion) and its word ('bucketWord'),
and what a check on the rollup is with the job behind it ('jobBehind').
Each enum carries its spelling and its parser, in GraphQL's spelling
and, for the two the REST jobs and runs API also sends, in REST's
lowercase; the conventions are "AgentSessionTools.GitHub.Types"'s. The
values a report carries (a name, an id but the workflow's, a bucket, a
check's facts) encode to JSON, a wrapper as its content and a sum
through aeson's generic encoding; the same values decode too, the same
way, since a state file holds a check's facts; a bucket keys a JSON
object (a report's count per bucket) through its generic key encoding.
-}
module AgentSessionTools.GitHub.Checks
    ( -- * Names and ids
      CheckName (..)
    , JobName (..)
    , checkNameOf
    , jobNameOf
    , JobId (..)
    , RunId (..)
    , RunAttempt (..)
    , WorkflowId (..)
    , StepName (..)

      -- * The vendor enums
    , CheckStatus (..)
    , checkStatusName
    , parseCheckStatus
    , checkStatusRestName
    , parseCheckStatusRest
    , CheckConclusion (..)
    , checkConclusionName
    , parseCheckConclusion
    , checkConclusionRestName
    , parseCheckConclusionRest
    , isStopped
    , CommitStatus (..)
    , commitStatusName
    , parseCommitStatus

      -- * The tool's reading
    , Bucket (..)
    , bucketWord
    , bucketOf
    , bucketOfProgress
    , isRed
    , isConcluded
    , CheckRunProgress (..)
    , CheckFacts (..)
    , jobBehind
    , CheckRunFacts (..)
    , JobRef (..)
    ) where

import Data.Aeson (FromJSON, ToJSON, ToJSONKey (..), defaultJSONKeyOptions, genericToJSONKey)
import Data.Text (Text)
import GHC.Generics (Generic)

import Data.Text qualified as T

import AgentSessionTools.GitHub.Types (fromName)


-- | A check's name as the rollup shows it (@build (ubuntu-latest)@).
newtype CheckName = CheckName {unCheckName :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON, FromJSON)


-- | A workflow job's name as the jobs API shows it; the same text as its
-- check's name, since a check run of a workflow job is named after the
-- job ('checkNameOf', 'jobNameOf').
newtype JobName = JobName {unJobName :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON, FromJSON)


-- | A job's name as the name of the check run it stands behind: the
-- same text. From @JobName "build"@ it is @CheckName "build"@.
checkNameOf :: JobName -> CheckName
checkNameOf job = CheckName job.unJobName


-- | A check's name as the job name an agent types for it (the @JOB@
-- argument): the same text. From @CheckName "build"@ it is
-- @JobName "build"@.
jobNameOf :: CheckName -> JobName
jobNameOf check = JobName check.unCheckName


-- | A job's database id; a re-run gives the job a new one.
newtype JobId = JobId {unJobId :: Int}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON, FromJSON)


-- | A workflow run's database id; a re-run keeps it.
newtype RunId = RunId {unRunId :: Int}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON, FromJSON)


-- | A workflow run's attempt; each re-run (GitHub's word) raises it.
newtype RunAttempt = RunAttempt {unRunAttempt :: Int}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON, FromJSON)


-- | A workflow's database id (@workflow_id@ on a run): the same for every
-- run of the workflow, so it names the workflow's runs on another
-- branch.
newtype WorkflowId = WorkflowId {unWorkflowId :: Int}
    deriving stock (Eq, Ord, Show)


-- | A step's name inside a job.
newtype StepName = StepName {unStepName :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON, FromJSON)


-- | GitHub's check run status; the wire string is the vendor's value
-- (@CheckStatusState@, the GraphQL reference's enums page; the REST
-- jobs and runs API spells the same six in lowercase, "Get a job for a
-- workflow run", the @status@ enum).
data CheckStatus
    = -- | The check run has been requested.
      CheckRequested
    | -- | The check run has been queued.
      CheckQueued
    | -- | The check run is in progress.
      CheckInProgress
    | -- | The check run has been completed.
      CheckCompleted
    | -- | The check run is in waiting state.
      CheckWaiting
    | -- | The check run is in pending state.
      CheckPending
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON CheckStatus


instance FromJSON CheckStatus


-- | A check run status as GraphQL spells it.
checkStatusName :: CheckStatus -> Text
checkStatusName = \case
    CheckRequested -> "REQUESTED"
    CheckQueued -> "QUEUED"
    CheckInProgress -> "IN_PROGRESS"
    CheckCompleted -> "COMPLETED"
    CheckWaiting -> "WAITING"
    CheckPending -> "PENDING"


-- | A check run status from GraphQL's spelling; 'Nothing' for a spelling
-- GitHub does not list, which the decoder reports by name.
parseCheckStatus :: Text -> Maybe CheckStatus
parseCheckStatus = fromName checkStatusName


-- | A check run status as the REST jobs and runs API spells it: the
-- GraphQL spelling in lowercase (@in_progress@), the REST reference's
-- @status@ list.
checkStatusRestName :: CheckStatus -> Text
checkStatusRestName = T.toLower . checkStatusName


-- | A check run status from REST's spelling; 'Nothing' for a spelling
-- GitHub does not list, which the decoder reports by name.
parseCheckStatusRest :: Text -> Maybe CheckStatus
parseCheckStatusRest = fromName checkStatusRestName


-- | GitHub's check run conclusion; the wire string is the vendor's value
-- (@CheckConclusionState@, the GraphQL reference's enums page).
data CheckConclusion
    = -- | The check run requires action.
      ConclusionActionRequired
    | -- | The check run has timed out.
      ConclusionTimedOut
    | -- | The check run has been cancelled.
      ConclusionCancelled
    | -- | The check run has failed.
      ConclusionFailure
    | -- | The check run has succeeded.
      ConclusionSuccess
    | -- | The check run was neutral.
      ConclusionNeutral
    | -- | The check run was skipped.
      ConclusionSkipped
    | -- | The check run has failed at startup.
      ConclusionStartupFailure
    | -- | The check run was marked stale by GitHub; only GitHub uses it.
      ConclusionStale
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON CheckConclusion


instance FromJSON CheckConclusion


-- | A check run conclusion as GraphQL spells it.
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


-- | A check run conclusion from GraphQL's spelling; 'Nothing' for a
-- spelling GitHub does not list, which the decoder reports by name.
parseCheckConclusion :: Text -> Maybe CheckConclusion
parseCheckConclusion = fromName checkConclusionName


-- | A check run conclusion as the REST jobs and runs API spells it: the
-- GraphQL spelling in lowercase (@timed_out@). The REST reference's
-- @conclusion@ list ("Get a job for a workflow run") holds seven of the
-- nine: @success@, @failure@, @neutral@, @cancelled@, @skipped@,
-- @timed_out@ and @action_required@; @startup_failure@ and @stale@ are
-- GraphQL's alone, and the spelling here is the one REST would use, so
-- the function is total over the enum.
checkConclusionRestName :: CheckConclusion -> Text
checkConclusionRestName = T.toLower . checkConclusionName


-- | A check run conclusion from REST's spelling; 'Nothing' for a
-- spelling GitHub does not list, which the decoder reports by name. The
-- two spellings REST never sends are accepted, since the spelling
-- function is total.
parseCheckConclusionRest :: Text -> Maybe CheckConclusion
parseCheckConclusionRest = fromName checkConclusionRestName


-- | Whether a conclusion says the run was stopped rather than finished:
-- the 'Cancel' bucket's four (cancelled, a person's cancel included;
-- timed out; failed at startup; marked stale), each named so a
-- conclusion added later is sorted here by hand, never by a catch-all.
-- Failure and action required are finished runs; success, neutral and
-- skipped are not red at all.
isStopped :: CheckConclusion -> Bool
isStopped = \case
    ConclusionCancelled -> True
    ConclusionTimedOut -> True
    ConclusionStartupFailure -> True
    ConclusionStale -> True
    ConclusionActionRequired -> False
    ConclusionFailure -> False
    ConclusionSuccess -> False
    ConclusionNeutral -> False
    ConclusionSkipped -> False


-- | GitHub's commit status state; the wire string is the vendor's value
-- (@StatusState@, the GraphQL reference's enums page).
data CommitStatus
    = -- | The status is expected.
      StatusExpected
    | -- | The status is errored.
      StatusError
    | -- | The status is failing.
      StatusFailure
    | -- | The status is pending.
      StatusPending
    | -- | The status is successful.
      StatusSuccess
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON CommitStatus


instance FromJSON CommitStatus


-- | A commit status state as GraphQL spells it.
commitStatusName :: CommitStatus -> Text
commitStatusName = \case
    StatusExpected -> "EXPECTED"
    StatusError -> "ERROR"
    StatusFailure -> "FAILURE"
    StatusPending -> "PENDING"
    StatusSuccess -> "SUCCESS"


-- | A commit status state from GraphQL's spelling; 'Nothing' for a
-- spelling GitHub does not list, which the decoder reports by name.
parseCommitStatus :: Text -> Maybe CommitStatus
parseCommitStatus = fromName commitStatusName


-- | The tool's verdict on one check; every vendor value lands in exactly
-- one constructor. The word is gh's: @gh pr checks --json bucket@ sorts a
-- check into these five values (gh v2.74.2,
-- @pkg/cmd/pr/checks/aggregate.go@), total over the vendor values. The
-- constructors' order (Pass, Fail, Cancel, Pending, Skipping) is the
-- order a summary lists the buckets in and the key order of a JSON
-- object keyed by them: 'Ord' is derived from it and keys a count per
-- bucket.
data Bucket
    = -- | ConclusionSuccess, StatusSuccess.
      Pass
    | -- | ConclusionFailure, ConclusionActionRequired, StatusError,
      -- StatusFailure. A Fail or a Cancel on a required check is a red
      -- check.
      Fail
    | -- | ConclusionCancelled, ConclusionTimedOut,
      -- ConclusionStartupFailure, ConclusionStale; red, as Fail is.
      Cancel
    | -- | Every NotCompleted status (every status short of COMPLETED),
      -- StatusExpected, StatusPending.
      Pending
    | -- | ConclusionSkipped, ConclusionNeutral; neither red nor pending.
      Skipping
    deriving stock (Eq, Ord, Show, Bounded, Enum, Generic)


instance ToJSON Bucket


instance FromJSON Bucket


-- | As a JSON object's key, the constructor's name (@"Pass"@), the
-- spelling its value encoding uses; the class's own default would encode
-- a map keyed by it as an array of pairs.
instance ToJSONKey Bucket where
    toJSONKey = genericToJSONKey defaultJSONKeyOptions


-- | A bucket as gh's word for it, the one spelling every renderer uses:
-- @pass@, @fail@, @cancel@, @pending@, @skipping@.
bucketWord :: Bucket -> Text
bucketWord = \case
    Pass -> "pass"
    Fail -> "fail"
    Cancel -> "cancel"
    Pending -> "pending"
    Skipping -> "skipping"


-- | The bucket a check falls in, from its facts: the mapping the
-- 'Bucket' constructors' own haddocks state, a check run's through
-- 'bucketOfProgress' and a status context's by its state. From a check
-- run completed with @FAILURE@ it is 'Fail'; from a status context
-- @PENDING@, 'Pending'.
bucketOf :: CheckFacts -> Bucket
bucketOf = \case
    FromCheckRun facts -> bucketOfProgress facts.progress
    FromStatusContext state -> case state of
        StatusSuccess -> Pass
        StatusError -> Fail
        StatusFailure -> Fail
        StatusExpected -> Pending
        StatusPending -> Pending


-- | The bucket a check run's progress falls in: every status short of
-- completed is 'Pending'; a conclusion sorts as the 'Bucket' haddocks
-- state. From @CompletedWith ConclusionCancelled@ it is 'Cancel'.
bucketOfProgress :: CheckRunProgress -> Bucket
bucketOfProgress = \case
    NotCompleted _ -> Pending
    CompletedWith conclusion -> case conclusion of
        ConclusionSuccess -> Pass
        ConclusionFailure -> Fail
        ConclusionActionRequired -> Fail
        ConclusionCancelled -> Cancel
        ConclusionTimedOut -> Cancel
        ConclusionStartupFailure -> Cancel
        ConclusionStale -> Cancel
        ConclusionSkipped -> Skipping
        ConclusionNeutral -> Skipping


-- | Whether a bucket is a red check: 'Fail' and 'Cancel' are, so a
-- cancelled job is red. 'Pending' and 'Skipping' are not.
isRed :: Bucket -> Bool
isRed = \case
    Pass -> False
    Fail -> True
    Cancel -> True
    Pending -> False
    Skipping -> False


-- | Whether a bucket is a verdict on a finished check: 'Pass', 'Fail'
-- and 'Cancel' are; a 'Pending' check has none yet and a 'Skipping' one
-- never ran, so neither says whether the check would have passed.
isConcluded :: Bucket -> Bool
isConcluded = \case
    Pass -> True
    Fail -> True
    Cancel -> True
    Pending -> False
    Skipping -> False


-- | A check run's progress: GitHub pairs COMPLETED with a conclusion and
-- nothing else (probed: 151 completed runs all with a conclusion, 10
-- unfinished all without); the decoder refuses the other pairings by
-- name.
data CheckRunProgress
    = -- | Not yet completed, at this status.
      NotCompleted CheckStatus
    | -- | Completed, with this conclusion.
      CompletedWith CheckConclusion
    deriving stock (Eq, Show, Generic)


instance ToJSON CheckRunProgress


instance FromJSON CheckRunProgress


-- | What a check on the rollup is: a check run (a workflow job or an
-- app's check) or a status context.
data CheckFacts
    = -- | A check run, with its facts.
      FromCheckRun CheckRunFacts
    | -- | From a status context, its state.
      FromStatusContext CommitStatus
    deriving stock (Eq, Show, Generic)


instance ToJSON CheckFacts


instance FromJSON CheckFacts


-- | The workflow job behind a check, when one stands there: a check
-- run's job; 'Nothing' for an app's check run and for a status context.
-- From the facts of a check run whose job is @JobRef {jobId = 5, ...}@
-- it is that reference; from a status context, 'Nothing'.
jobBehind :: CheckFacts -> Maybe JobRef
jobBehind = \case
    FromCheckRun facts -> facts.job
    FromStatusContext _ -> Nothing


-- | A check run's progress and the workflow job behind it, when one
-- stands there.
data CheckRunFacts = CheckRunFacts
    { progress :: CheckRunProgress
    -- ^ How far the run got.
    , job :: Maybe JobRef
    -- ^ Nothing when no workflow run stands behind the check run (an
    -- app's check).
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON CheckRunFacts


instance FromJSON CheckRunFacts


-- | A workflow job behind a check run: the job's id, its run's id and the
-- run's attempt.
data JobRef = JobRef
    { jobId :: JobId
    -- ^ The job's own id.
    , runId :: RunId
    -- ^ The workflow run the job belongs to.
    , attempt :: RunAttempt
    -- ^ The run's attempt the job ran in.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON JobRef


instance FromJSON JobRef
