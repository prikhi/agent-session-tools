{- | The check types the GitHub modules and their callers share (the
design document's Shared types block, its check types): a check's
names and ids on the rollup (GitHub's @StatusCheckRollup@: every check
run and status context on a commit), the vendor enums of a check run's
status and conclusion and of a commit status, the tool's bucket over
them, and what a check on the rollup is. Each enum carries its spelling
and its parser; the conventions are "AgentSessionTools.GitHub.Types"'s.
-}
module AgentSessionTools.GitHub.Checks
    ( -- * Names and ids
      CheckName (..)
    , JobName (..)
    , JobId (..)
    , RunId (..)
    , RunAttempt (..)
    , StepName (..)

      -- * The vendor enums
    , CheckStatus (..)
    , checkStatusName
    , parseCheckStatus
    , CheckConclusion (..)
    , checkConclusionName
    , parseCheckConclusion
    , CommitStatus (..)
    , commitStatusName
    , parseCommitStatus

      -- * The tool's reading
    , Bucket (..)
    , CheckRunProgress (..)
    , CheckFacts (..)
    , CheckRunFacts (..)
    , JobRef (..)
    ) where

import Data.Text (Text)

import AgentSessionTools.GitHub.Types (fromName)


-- | A check's name as the rollup shows it (@build (ubuntu-latest)@).
newtype CheckName = CheckName {unCheckName :: Text}
    deriving stock (Eq, Ord, Show)


-- | A workflow job's name as the jobs API shows it; the same text as its
-- check's name.
newtype JobName = JobName {unJobName :: Text}
    deriving stock (Eq, Ord, Show)


-- | A job's database id; a re-run gives the job a new one.
newtype JobId = JobId {unJobId :: Int}
    deriving stock (Eq, Ord, Show)


-- | A workflow run's database id; a re-run keeps it.
newtype RunId = RunId {unRunId :: Int}
    deriving stock (Eq, Ord, Show)


-- | A workflow run's attempt; each re-run (GitHub's word) raises it.
newtype RunAttempt = RunAttempt {unRunAttempt :: Int}
    deriving stock (Eq, Ord, Show)


-- | A step's name inside a job.
newtype StepName = StepName {unStepName :: Text}
    deriving stock (Eq, Ord, Show)


-- | GitHub's check run status; the wire string is the vendor's value
-- (@CheckStatusState@, the GraphQL reference's enums page).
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
    deriving stock (Eq, Show, Bounded, Enum)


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
    deriving stock (Eq, Show, Bounded, Enum)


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
    deriving stock (Eq, Show, Bounded, Enum)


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
-- @pkg/cmd/pr/checks/aggregate.go@), total over the vendor values.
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
    deriving stock (Eq, Show, Bounded, Enum)


-- | A check run's progress: GitHub pairs COMPLETED with a conclusion and
-- nothing else (probed: 151 completed runs all with a conclusion, 10
-- unfinished all without); the decoder refuses the other pairings by
-- name.
data CheckRunProgress
    = -- | Not yet completed, at this status.
      NotCompleted CheckStatus
    | -- | Completed, with this conclusion.
      CompletedWith CheckConclusion
    deriving stock (Eq, Show)


-- | What a check on the rollup is: a check run (a workflow job or an
-- app's check) or a commit status.
data CheckFacts
    = -- | A check run, with its facts.
      FromCheckRun CheckRunFacts
    | -- | From a status context, its state.
      FromStatusContext CommitStatus
    deriving stock (Eq, Show)


-- | A check run's progress and the workflow job behind it, when one
-- stands there.
data CheckRunFacts = CheckRunFacts
    { progress :: CheckRunProgress
    -- ^ How far the run got.
    , job :: Maybe JobRef
    -- ^ Nothing when no workflow run stands behind the check run (an
    -- app's check).
    }
    deriving stock (Eq, Show)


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
    deriving stock (Eq, Show)
