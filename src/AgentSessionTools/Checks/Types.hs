{- | The @checks@ types: the option sums the command line builds
('CheckScope', 'WriteMode'); the status report ('ChecksStatus', one
'CheckVerdict' per check) with the one classification its verdict line
and its exit both read ('StatusVerdict', 'statusVerdict') and the exit
function beside it; the classify report ('ChecksClassify') and the
evidence a classification rests on ('Classified', 'FailingStep',
'RedClass', 'MissingEvidence'), which the agent reads and the state file
keeps; the rerun report ('ChecksRerun') with its exit function; and the
state file @checks/\<pr\>.json@ ('ChecksState', its codec and the helpers
over its shape). Why a @checks@ command refuses or could not read is
"AgentSessionTools.Checks.Failure". The evidence's records derive their
JSON instances generically, as the gate's record does, so the state file
reads as the report does.
-}
module AgentSessionTools.Checks.Types
    ( -- * Options
      CheckScope (..)
    , WriteMode (..)

      -- * The status report
    , ChecksStatus (..)
    , CheckVerdict (..)
    , StatusVerdict (..)
    , RequiredCounts (..)
    , statusVerdict
    , statusVerdictExit
    , checksStatusExit

      -- * The classify report
    , ChecksClassify (..)
    , Classified (..)
    , FailingStep (..)
    , RedClass (..)
    , MissingEvidence (..)
    , checksClassifyExit

      -- * The rerun report
    , ChecksRerun (..)
    , checksRerunExit

      -- * The state file
    , ChecksState (..)
    , SavedClassification (..)
    , RerunRecord (..)
    , emptyChecksState
    , checksStateCodec
    , classificationFor
    , withClassification
    , withRerun
    ) where

import Data.Aeson (FromJSON (..), ToJSON (..), Value (..))
import Data.Text (Text)
import Data.Time (UTCTime)
import GHC.Generics (Generic)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Checks
    ( Bucket (..)
    , CheckFacts
    , CheckName
    , JobName
    , JobRef (..)
    , RunAttempt
    , RunId
    , StepName
    , isRed
    )
import AgentSessionTools.GitHub.Runs (Runner)
import AgentSessionTools.GitHub.Types (Branch, MergeableState (..), NonZeroExit, Sha, Url)
import AgentSessionTools.State (StateCodec (..))


-- | Which checks the status report lists.
data CheckScope
    = -- | The required checks alone.
      RequiredOnly
    | -- | The required checks, then the optional ones: @--all@.
      EveryCheck
    deriving stock (Eq, Show, Bounded, Enum)


-- | Whether a posting command posts or prints what it would post.
data WriteMode
    = -- | Print the request and post nothing: @--dry-run@.
      DryRun
    | -- | Post the request.
      Post
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON WriteMode


-- | The head's checks: the required ones always, the optional ones under
-- @--all@; the first line of the text form counts the required buckets.
data ChecksStatus = ChecksStatus
    { headSha :: Sha
    -- ^ The commit whose rollup this is.
    , base :: Branch
    -- ^ The branch the pull request merges into, which a conflicting
    -- head is merged with.
    , mergeable :: MergeableState
    -- ^ Whether GitHub finds the head mergeable, as read; @UNKNOWN@ while
    -- GitHub has not computed it.
    , required :: [CheckVerdict]
    -- ^ Every check branch protection requires, in the rollup's order.
    , optional :: Maybe [CheckVerdict]
    -- ^ The checks it does not require, in the rollup's order; 'Just'
    -- under @--all@ alone.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ChecksStatus


-- | One check on the rollup, with the tool's verdict on it.
data CheckVerdict = CheckVerdict
    { name :: CheckName
    -- ^ The check's name as the rollup shows it.
    , bucket :: Bucket
    -- ^ The tool's verdict, computed from the facts.
    , facts :: CheckFacts
    -- ^ The vendor's values the verdict rests on.
    , url :: Maybe Url
    -- ^ A check run's details page, or a status context's target;
    -- 'Nothing' when the context names none.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON CheckVerdict


-- | What the status report says of its required checks, decided in this
-- order, the first that applies winning: the verdict line and the exit
-- both read it, so neither spells the other's rule.
data StatusVerdict
    = -- | A required check is red (failed or cancelled): how many of how
      -- many.
      RequiredRed RequiredCounts
    | -- | The head conflicts with its base, whatever the checks say: a
      -- green read on a head GitHub cannot merge is a vacuous green; how
      -- many required checks there are.
      ConflictingBase Int
    | -- | A required check is still pending: how many of how many.
      RequiredPending RequiredCounts
    | -- | No required check is on the rollup yet: the checks register
      -- once their run exists.
      NoRequiredCheck
    | -- | Every required check passes or is skipping: how many.
      AllPass Int
    deriving stock (Eq, Show)


-- | A count of the required checks against their total.
data RequiredCounts = RequiredCounts
    { counted :: Int
    -- ^ The checks the verdict counts: the red ones, or the pending ones.
    , total :: Int
    -- ^ Every required check.
    }
    deriving stock (Eq, Show)


-- | The report's verdict, the first clause that fits winning: any
-- required check red; the head conflicting with its base; any required
-- check pending; no required check at all; else every one passes. The
-- mergeable state @UNKNOWN@ decides nothing: GitHub computes it lazily,
-- and a read does not settle it. From two required checks, one failed
-- and one passed, on a mergeable head the verdict is @RequiredRed 1 of
-- 2@.
statusVerdict :: ChecksStatus -> StatusVerdict
statusVerdict report
    | red > 0 = RequiredRed RequiredCounts {counted = red, total}
    | report.mergeable == Conflicting = ConflictingBase total
    | pending > 0 = RequiredPending RequiredCounts {counted = pending, total}
    | total == 0 = NoRequiredCheck
    | otherwise = AllPass total
  where
    total = length report.required
    red = length $ filter (isRed . (.bucket)) report.required
    pending = length $ filter ((== Pending) . (.bucket)) report.required


-- | The exit a verdict stands for: a red check and a conflicting head are
-- the subject failing; a pending check and an empty rollup are not
-- finished, since the next read may settle them; every check passing is
-- done.
statusVerdictExit :: StatusVerdict -> Exit
statusVerdictExit = \case
    RequiredRed _ -> SubjectFailed
    ConflictingBase _ -> SubjectFailed
    RequiredPending _ -> NotFinished
    NoRequiredCheck -> NotFinished
    AllPass _ -> Done


-- | The report's exit, through its verdict.
checksStatusExit :: ChecksStatus -> Exit
checksStatusExit = statusVerdictExit . statusVerdict


-- | The red jobs of the head classified, each with the evidence its class
-- rests on, and the red checks no workflow job stands behind.
data ChecksClassify = ChecksClassify
    { headSha :: Sha
    -- ^ The commit whose red jobs these are.
    , classified :: [Classified]
    -- ^ One per red job classified, in the rollup's order.
    , withoutJob :: [CheckName]
    -- ^ The red checks with no workflow job behind them (an app's check
    -- run, a status context), which cannot be classified.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ChecksClassify


-- | A report is done, whatever it holds: a classification has no
-- failing state of its own.
checksClassifyExit :: ChecksClassify -> Exit
checksClassifyExit _ = Done


-- | The evidence a classification rests on, printed with the class so
-- the agent can disagree; saved, and the class read again by @rerun@.
data Classified = Classified
    { job :: JobRef
    -- ^ The job's id, its run and the run's attempt as classified.
    , jobName :: JobName
    -- ^ The job's name as the rollup shows it.
    , runner :: Runner
    -- ^ The machine that ran it, and the labels it asked for.
    , failingStep :: Maybe FailingStep
    -- ^ The first step that failed or was cancelled; 'Nothing' when no
    -- step reached a red conclusion.
    , logTail :: Maybe [Text]
    -- ^ The log's last lines ending at its last error line (else its
    -- last lines); 'Nothing' when the job never ran on a machine and has
    -- no log.
    , onDefaultBranch :: [Bucket]
    -- ^ The bucket of the job of the same name in each of the base
    -- branch's newest completed runs of the workflow, newest first; a
    -- run with no job of that name contributes nothing.
    , siblingsPassed :: Bool
    -- ^ Whether a sibling matrix job of this run passed the failing
    -- step.
    , redClass :: RedClass
    -- ^ The class the rule decided from the fields above.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Classified


instance FromJSON Classified


-- | The step that failed.
data FailingStep = FailingStep
    { step :: StepName
    -- ^ The step's name.
    , exitCode :: Maybe NonZeroExit
    -- ^ From the log line @##[error]Process completed with exit code
    -- N.@; 'Nothing' when the log has none (a cancelled step, or no
    -- log).
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON FailingStep


instance FromJSON FailingStep


-- | The class of a red job, decided in this order: the first that
-- applies wins. Stopped comes before RunnerFailed, since a cancelled job
-- also leaves its steps without a conclusion.
data RedClass
    = -- | The job timed out or was cancelled, a person's cancel included.
      Stopped
    | -- | No step reached a conclusion: the runner itself failed.
      RunnerFailed
    | -- | The failing step matches a @[checks] setup-steps@ pattern: setup,
      -- not the change's own work.
      Setup
    | -- | The base branch is red on the same job: wait for the base, no
      -- rerun.
      BaseRed
    | -- | The base is green and a sibling matrix job passed the same
      -- step.
      Flaky
    | -- | None of the above with the base green: the change's own build or
      -- tests failed.
      Ours
    | -- | The evidence lacked what the rule needs: what.
      Undecided MissingEvidence
    deriving stock (Eq, Show, Generic)


instance ToJSON RedClass


instance FromJSON RedClass


-- | What the evidence lacked.
data MissingEvidence
    = -- | The job never ran on a machine, so it has no log to read.
      NoLog
    | -- | The base branch has no completed run of the workflow whose job
      -- of this name passed, failed or was cancelled.
      NoDefaultBranchRuns
    | -- | No step reached a red conclusion.
      NoFailingStep
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON MissingEvidence


instance FromJSON MissingEvidence


-- | What @rerun@ did: the job it posted for, or would have, and the
-- run's attempt before and after.
data ChecksRerun = ChecksRerun
    { job :: JobRef
    -- ^ The job as the rollup named it.
    , jobName :: JobName
    -- ^ The job's name.
    , mode :: WriteMode
    -- ^ Whether the rerun was posted or printed.
    , attemptBefore :: RunAttempt
    -- ^ The run's attempt when the rerun was decided.
    , attemptAfter :: Maybe RunAttempt
    -- ^ The attempt the poll saw it move to; 'Nothing' when it had not
    -- moved within the bound, or under @--dry-run@, where nothing is
    -- polled.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ChecksRerun


-- | A rerun whose attempt moved is done, as is a dry run; one whose
-- attempt had not moved within the bound is a write whose read-back
-- differs from the plan.
checksRerunExit :: ChecksRerun -> Exit
checksRerunExit report = case (report.mode, report.attemptAfter) of
    (_, Just _) -> Done
    (DryRun, Nothing) -> Done
    (Post, Nothing) -> ReadBackDiffers


-- | The state file @checks/\<pr\>.json@: every classification saved for
-- the pull request, and every rerun recorded.
data ChecksState = ChecksState
    { classified :: [SavedClassification]
    -- ^ The classifications, one per run id and job name, in the order
    -- they were saved.
    , reruns :: [RerunRecord]
    -- ^ The reruns posted, in order.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ChecksState


instance FromJSON ChecksState


-- | One classification as saved: when, and the evidence, whose job
-- carries the run id and whose name is the key beside it.
data SavedClassification = SavedClassification
    { at :: UTCTime
    -- ^ When it was saved.
    , evidence :: Classified
    -- ^ The evidence and the class, as @classify@ printed them.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON SavedClassification


instance FromJSON SavedClassification


-- | One rerun posted: for which run and job name, and when.
data RerunRecord = RerunRecord
    { runId :: RunId
    -- ^ The run the job belongs to.
    , jobName :: JobName
    -- ^ The job's name.
    , at :: UTCTime
    -- ^ When the rerun was posted.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON RerunRecord


instance FromJSON RerunRecord


-- | The state before anything was saved: a file not written yet.
emptyChecksState :: ChecksState
emptyChecksState = ChecksState {classified = [], reruns = []}


-- | The state file: version 1, then the state's fields as its JSON form
-- has them. From a fresh state the file reads
-- @{"version":1,"classified":[],"reruns":[]}@. A record whose generic
-- encoding is not an object cannot happen (a record's generic encoding
-- is always one), so that case is a bug trap, not a file.
checksStateCodec :: StateCodec ChecksState
checksStateCodec =
    StateCodec
        { version = 1
        , encode = \state -> case toJSON state of
            Object fields -> fields
            -- A record's generic encoding is an object; anything else is a
            -- bug in the instance, not a file to write.
            other -> error $ "a checks state encodes as an object, not " <> show other
        , decode = \case
            1 -> Just $ parseJSON . Object
            _ -> Nothing
        }


-- | The classification saved for the run and the job name, if any.
classificationFor :: RunId -> JobName -> ChecksState -> Maybe Classified
classificationFor runId jobName state =
    case [saved.evidence | saved <- state.classified, sameKey saved.evidence] of
        found : _ -> Just found
        [] -> Nothing
  where
    sameKey evidence = evidence.job.runId == runId && evidence.jobName == jobName


-- | The state with the classification saved at the time: an entry of
-- the same run id and job name is replaced, else the entry is appended.
-- From a state holding job @a@ of run 1 and a new classification of
-- job @a@ of run 1, the state holds the new one alone.
withClassification :: UTCTime -> Classified -> ChecksState -> ChecksState
withClassification at evidence state =
    ChecksState {classified = others <> [SavedClassification {at, evidence}], reruns = state.reruns}
  where
    others = filter (not . sameKey . (.evidence)) state.classified
    sameKey held = held.job.runId == evidence.job.runId && held.jobName == evidence.jobName


-- | The state with the rerun recorded, appended.
withRerun :: RerunRecord -> ChecksState -> ChecksState
withRerun record state = ChecksState {classified = state.classified, reruns = state.reruns <> [record]}
