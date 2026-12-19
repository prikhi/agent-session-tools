{- | The @checks@ types: the option sums the command line builds
('CheckScope', 'WriteMode'); the status report ('ChecksStatusReport', one
'CheckVerdict' per check) with the verdict the text form's first line
and the exit both read ('StatusVerdict', 'statusVerdict') and the exit
function beside it; the classify report ('ChecksClassifyReport'), the
evidence a classification rests on ('Classified', 'FailingStep',
'RedClass', 'MissingEvidence') and the tail length it keeps
('logTailLength'); and the rerun report ('ChecksRerunReport') with its
exit function and the poll's constants. The state file that keeps the
evidence is "AgentSessionTools.Checks.State"; why a @checks@ command
refuses or could not read is "AgentSessionTools.Checks.Failure".
-}
module AgentSessionTools.Checks.Types
    ( -- * Options
      CheckScope (..)
    , WriteMode (..)

      -- * The status report
    , ChecksStatusReport (..)
    , CheckVerdict (..)
    , StatusVerdict (..)
    , RequiredCounts (..)
    , statusVerdict
    , checksStatusExit

      -- * The classify report
    , ChecksClassifyReport (..)
    , Classified (..)
    , FailingStep (..)
    , RedClass (..)
    , MissingEvidence (..)
    , checksClassifyExit
    , logTailLength

      -- * The rerun report
    , ChecksRerunReport (..)
    , checksRerunExit
    , rerunPollSeconds
    , rerunPollBound
    ) where

import Data.Aeson (FromJSON, ToJSON)
import Data.Text (Text)
import GHC.Generics (Generic)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Checks
    ( Bucket (..)
    , CheckFacts
    , CheckName
    , JobName
    , JobRef
    , RunAttempt
    , StepName
    , allPass
    , isRed
    )
import AgentSessionTools.GitHub.Runs (Runner)
import AgentSessionTools.GitHub.Types (ApiPath, Branch, MergeableState (..), NonZeroExit, Seconds (..), Sha, Url)


-- | Which checks the status report lists.
data CheckScope
    = -- | The required checks alone.
      RequiredOnly
    | -- | The required checks, then the optional ones: @--all@.
      EveryCheck
    deriving stock (Eq, Show, Bounded, Enum)


-- | Whether a posting command records and polls after its post, or does
-- neither. The post itself goes through the write effect's interpreter
-- either way; under @--dry-run@ the wiring installs the interpreter that
-- sends nothing
-- ('AgentSessionTools.GitHub.Effect.RunWrites.runRunWritesDryRun'), so
-- the dry run's guarantee is the interpreter's, never a branch in the
-- command.
data WriteMode
    = -- | Record nothing and poll nothing; the interpreter installed
      -- with it posts nothing, and the report carries the request that
      -- would have been posted: @--dry-run@.
      DryRun
    | -- | Post the request, record it and poll.
      Post
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON WriteMode


-- | The head's checks: the required ones always, the optional ones under
-- @--all@; the first line of the text form counts the required buckets.
data ChecksStatusReport = ChecksStatusReport
    { headSha :: Sha
    -- ^ The commit whose rollup this is.
    , base :: Branch
    -- ^ The branch the pull request merges into: the branch a conflict
    -- is against.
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


instance ToJSON ChecksStatusReport


-- | One check on the rollup, with the tool's verdict on it.
data CheckVerdict = CheckVerdict
    { name :: CheckName
    -- ^ The check's name as the rollup shows it.
    , bucket :: Bucket
    -- ^ The bucket the facts fall in
    -- ('AgentSessionTools.GitHub.Checks.bucketOf').
    , facts :: CheckFacts
    -- ^ The vendor's values the bucket rests on.
    , url :: Maybe Url
    -- ^ A check run's details page, or a status context's target;
    -- 'Nothing' when the context names none.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON CheckVerdict


-- | What the status report says of its required checks; the
-- constructors are listed in the order 'statusVerdict' tries them, the
-- first that applies winning. The verdict line and the exit both read
-- it, so neither spells the other's rule.
data StatusVerdict
    = -- | A required check is red ('isRed': a 'Fail' or 'Cancel' bucket):
      -- how many of how many.
      RequiredRed RequiredCounts
    | -- | How many required checks there are, on a head that conflicts
      -- with its base: the verdict whatever the checks say, since a green
      -- read on a head GitHub cannot merge is a vacuous green.
      ConflictingBase Int
    | -- | A required check is still pending: how many of how many.
      RequiredPending RequiredCounts
    | -- | Every required check passes or is 'Skipping' (a skipped check
      -- does not block a merge; the rule is
      -- 'AgentSessionTools.GitHub.Checks.allPass', which the @watch@
      -- wake reads too): how many skip, of how many.
      AllPass RequiredCounts
    | -- | No required check is on the rollup yet: the checks register
      -- once their run exists.
      NoRequiredCheck
    deriving stock (Eq, Show)


-- | A count of the required checks against their total.
data RequiredCounts = RequiredCounts
    { counted :: Int
    -- ^ The checks the verdict counts: the red ones, the pending ones,
    -- or the skipping ones.
    , total :: Int
    -- ^ Every required check.
    }
    deriving stock (Eq, Show)


-- | The report's verdict: the 'StatusVerdict' constructors' conditions
-- tried in the order the sum lists them, the first clause that fits
-- winning. The optional checks never count. The mergeable state
-- @UNKNOWN@ decides nothing: GitHub computes it lazily, and a read does
-- not settle it. The green clause is 'allPass' over the required
-- checks' buckets, the rule the @watch@ wake shares; after the red and
-- the pending clauses it holds exactly when a required check exists, so
-- the empty rollup is what remains. From two required checks, one
-- failed and one passed, on a mergeable head the verdict is
-- @RequiredRed 1 of 2@; from two passed and one skipped,
-- @AllPass 1 of 3@.
statusVerdict :: ChecksStatusReport -> StatusVerdict
statusVerdict report
    | red > 0 = RequiredRed RequiredCounts {counted = red, total}
    | report.mergeable == Conflicting = ConflictingBase total
    | pending > 0 = RequiredPending RequiredCounts {counted = pending, total}
    | allPass buckets = AllPass RequiredCounts {counted = skipping, total}
    | otherwise = NoRequiredCheck
  where
    buckets = map (.bucket) report.required
    total = length buckets
    red = length $ filter isRed buckets
    pending = length $ filter (== Pending) buckets
    skipping = length $ filter (== Skipping) buckets


-- | The exit a verdict stands for: a red check and a conflicting head are
-- the subject failing; a pending check and an empty rollup are not
-- finished, since the next read may settle them; every check passing or
-- skipping is done.
statusVerdictExit :: StatusVerdict -> Exit
statusVerdictExit = \case
    RequiredRed _ -> SubjectFailed
    ConflictingBase _ -> SubjectFailed
    RequiredPending _ -> NotFinished
    NoRequiredCheck -> NotFinished
    AllPass _ -> Done


-- | The report's exit, through its verdict.
checksStatusExit :: ChecksStatusReport -> Exit
checksStatusExit = statusVerdictExit . statusVerdict


-- | The red jobs of the head classified, each with the evidence its class
-- rests on, and the red checks no workflow job stands behind.
data ChecksClassifyReport = ChecksClassifyReport
    { headSha :: Sha
    -- ^ The commit whose red jobs these are.
    , classified :: [Classified]
    -- ^ One per red job classified, in the rollup's order.
    , noJobBehind :: [CheckName]
    -- ^ The red checks with no workflow job behind them (an app's check
    -- run, or a status context: a commit status an app or a push posts),
    -- which cannot be classified; the text form prints each as
    -- @no job behind: \<name\>@.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ChecksClassifyReport


-- | A report is done, whatever it holds: a classification has no
-- failing state of its own.
checksClassifyExit :: ChecksClassifyReport -> Exit
checksClassifyExit _ = Done


-- | How many lines of the log a classification keeps: 30, the failing
-- step's own output.
logTailLength :: Int
logTailLength = 30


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
    -- ^ The first step whose conclusion is red ('isRed'); 'Nothing' when
    -- no step reached a red conclusion.
    , logTail :: Maybe [Text]
    -- ^ The log's last 'logTailLength' lines ending at its last
    -- @##[error]@ line, that line included (the plain last lines when
    -- the log has none); 'Nothing' when the job never ran on a machine
    -- and has no log.
    , onBaseBranch :: [Bucket]
    -- ^ The bucket of the job of the same name in each of the base
    -- branch's newest completed runs of the workflow, newest first; a
    -- run with no job of that name contributes nothing.
    , siblingsPassed :: Bool
    -- ^ Whether another job of the same matrix in this run passed the
    -- failing step; 'False' when no step failed.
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


-- | The class of a red job. The decided classes are tried in the order
-- they are listed, the first that applies winning, an 'Undecided'
-- falling where the evidence runs out before a clause can decide
-- ('AgentSessionTools.Checks.Internal.Classify.redClassOf'). Stopped
-- comes before RunnerFailed, since a cancelled job also leaves its
-- steps without a conclusion.
data RedClass
    = -- | The job was stopped rather than finished
      -- ('AgentSessionTools.GitHub.Checks.isStopped': cancelled, a
      -- person's cancel included; timed out; failed at startup; marked
      -- stale), the 'Cancel' bucket's conclusions.
      Stopped
    | -- | No step, or none that reached a conclusion: the runner itself
      -- failed.
      RunnerFailed
    | -- | The failing step matches a @[checks] setup-steps@ pattern: setup,
      -- not the change's own work.
      Setup
    | -- | The base branch is red on the same job: wait for the base, no
      -- rerun.
      BaseRed
    | -- | The base is green and another job of the same matrix passed the
      -- same step.
      Flaky
    | -- | None of the above with the base green: the change's own build or
      -- tests failed.
      Ours
    | -- | The evidence lacked what the rule needs: the evidence it lacked.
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
      NoBaseBranchRuns
    | -- | No step reached a red conclusion.
      NoFailingStep
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON MissingEvidence


instance FromJSON MissingEvidence


-- | What @rerun@ did: the job it posted for, or would have, the request,
-- and the run's attempt before and after.
data ChecksRerunReport = ChecksRerunReport
    { job :: JobRef
    -- ^ The job behind the rollup entry of the name: its id, its run and
    -- the attempt.
    , jobName :: JobName
    -- ^ The job's name.
    , mode :: WriteMode
    -- ^ Whether the rerun was posted, or nothing was.
    , request :: ApiPath
    -- ^ The path the rerun was posted to, or would have been under
    -- @--dry-run@: @POST@ is its method.
    , attemptBefore :: RunAttempt
    -- ^ The run's attempt when the rerun was decided.
    , attemptAfter :: Maybe RunAttempt
    -- ^ The attempt the poll saw it move to; 'Nothing' when it had not
    -- moved within the bound, or under @--dry-run@, where nothing is
    -- polled.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ChecksRerunReport


-- | A rerun whose attempt moved is done, as is a dry run; one whose
-- attempt had not moved within the bound is a write whose read-back
-- differs from the plan.
checksRerunExit :: ChecksRerunReport -> Exit
checksRerunExit report = case (report.mode, report.attemptAfter) of
    (_, Just _) -> Done
    (DryRun, Nothing) -> Done
    (Post, Nothing) -> ReadBackDiffers


-- | How long between polls of the run's attempt after a rerun: 5 s, a
-- sixth of the bound, so the poll sees the attempt move within a few
-- seconds of GitHub registering it and asks GitHub at most six times.
rerunPollSeconds :: Seconds
rerunPollSeconds = Seconds 5


-- | How long a rerun waits for the run's attempt to move: 30 s; GitHub
-- registers a rerun within seconds, so an attempt still unmoved after
-- this is reported as 'ReadBackDiffers' rather than waited on.
rerunPollBound :: Seconds
rerunPollBound = Seconds 30
