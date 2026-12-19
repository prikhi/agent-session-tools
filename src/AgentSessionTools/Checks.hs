{- | @agent-session-tools checks@: the head's required checks and nothing
else, a red classified from its evidence before any rerun, and one
rerun per run and job name, guarded on the run's attempt. Three
commands, each over its input record. @status@ reads the head's rollup
once and sorts every check into its bucket; it writes no state.
@classify@ reads the rollup, then per distinct run the run, its jobs,
the base branch's newest completed runs of the workflow and each of
their job lists, and per red job the job and its log; decides each
job's class by the pure rule; and saves the evidence per run id and job
name in @checks/\<pr\>.json@. @rerun@ reads the rollup for the job's run,
the state and the run as it stands, decides by the pure rule, posts the
rerun (or prints it under @--dry-run@), records it before any poll, and
polls the run's attempt until it moves or the bound elapses. The types
are "AgentSessionTools.Checks.Types", the failures and refusals
"AgentSessionTools.Checks.Failure", the decisions
"AgentSessionTools.Checks.Internal.Classify" and
"AgentSessionTools.Checks.Internal.Rerun", whose poll constants are
re-exported here for the command line's help. Each function names only
the effects it uses, and none reads the clock for a saved time: the
wiring reads it once and passes it in.
-}
module AgentSessionTools.Checks
    ( -- * Status
      ChecksStatusInput (..)
    , checksStatus

      -- * Classify
    , ClassifyInput (..)
    , classify

      -- * Rerun
    , RerunInput (..)
    , rerun
    , rerunPollSeconds
    , rerunPollBound
    ) where

import Control.Monad.Trans.Except (ExceptT (..), except, runExceptT)
import Data.Bifunctor (bimap, first)
import Data.Functor ((<&>))
import Data.List (nub)
import Data.Map.Strict (Map)
import Data.Maybe (fromMaybe)
import Data.Time (UTCTime)
import Effectful (Eff, (:>))

import Data.Map.Strict qualified as Map

import AgentSessionTools.Checks.Failure
    ( ClassifyError (..)
    , RerunError (..)
    , RerunRefusal
    , StatusCommandError (..)
    )
import AgentSessionTools.Checks.Internal.Classify
    ( ClassifyEvidence (..)
    , ClassifyTargets (..)
    , RedJob (..)
    , baseBucketsOf
    , classifiedOf
    , selectTargets
    , siblingsOf
    )
import AgentSessionTools.Checks.Internal.Rerun
    ( RerunFacts (..)
    , RerunPollNext (..)
    , nextRerunPoll
    , rerunDecision
    , rerunPollBound
    , rerunPollSeconds
    )
import AgentSessionTools.Checks.Types
    ( CheckScope (..)
    , CheckVerdict (..)
    , ChecksClassify (..)
    , ChecksRerun (..)
    , ChecksState (..)
    , ChecksStatus (..)
    , Classified
    , RerunRecord (..)
    , WriteMode (..)
    , checksStateCodec
    , classificationFor
    , emptyChecksState
    , withClassification
    , withRerun
    )
import AgentSessionTools.Clock (Clock, now, wait)
import AgentSessionTools.Files (Files)
import AgentSessionTools.GitHub.Activity (Check (..), HeadChecks (..), Requirement (..))
import AgentSessionTools.GitHub.Checks
    ( CheckFacts (..)
    , CheckName (..)
    , CheckRunFacts (..)
    , JobName (..)
    , JobRef (..)
    , RunAttempt
    , RunId
    , bucketOf
    )
import AgentSessionTools.GitHub.Effect.Activity (Activity, getChecks)
import AgentSessionTools.GitHub.Effect.RunWrites (RunWrites, rerunJob)
import AgentSessionTools.GitHub.Effect.Runs (Runs, getJob, getJobLog, getRun, listRunJobs, listWorkflowRuns)
import AgentSessionTools.GitHub.Runs (Job (..), WorkflowRun (..))
import AgentSessionTools.GitHub.Types (Branch, PullNumber, Repository)
import AgentSessionTools.Log (Log)
import AgentSessionTools.Profile (Pattern)
import AgentSessionTools.State (readState, writeState)


-- | What @status@ reads.
data ChecksStatusInput = ChecksStatusInput
    { repository :: Repository
    -- ^ The repository the run's profile names.
    , number :: PullNumber
    -- ^ The pull request's number.
    , scope :: CheckScope
    -- ^ The required checks alone, or every check.
    }
    deriving stock (Eq, Show)


-- | The status report of one pull request's head: every required check
-- with its bucket and, under 'EveryCheck', every optional one; a
-- 'StatusCommandError' when the checks could not be read. The rollup is
-- read once, through 'getChecks'; nothing is written.
checksStatus :: (Activity :> es) => ChecksStatusInput -> Eff es (Either StatusCommandError ChecksStatus)
checksStatus input = getChecks input.repository input.number <&> bimap StatusRead report
  where
    report held =
        ChecksStatus
            { headSha = held.headSha
            , base = held.base
            , mergeable = held.mergeable
            , required = verdicts Required held.checks
            , optional = case input.scope of
                RequiredOnly -> Nothing
                EveryCheck -> Just $ verdicts Optional held.checks
            }
    verdicts requirement checks =
        [ CheckVerdict {name = check.name, bucket = bucketOf check.facts, facts = check.facts, url = check.url}
        | check <- checks
        , check.requirement == requirement
        ]


-- | What @classify@ reads and keeps.
data ClassifyInput = ClassifyInput
    { repository :: Repository
    -- ^ The repository the run's profile names.
    , number :: PullNumber
    -- ^ The pull request's number.
    , job :: Maybe JobName
    -- ^ The one job to classify, by its name on the rollup; every red
    -- required job when 'Nothing'.
    , recentRuns :: Int
    -- ^ How many of the base branch's newest completed runs to read, the
    -- profile's @recent-runs@.
    , setupSteps :: [Pattern]
    -- ^ The step names that are setup, the profile's @setup-steps@.
    , stateFile :: FilePath
    -- ^ The state file @checks/\<pr\>.json@.
    , now :: UTCTime
    -- ^ When the run started, saved with each classification.
    }
    deriving stock (Eq, Show)


-- | The reads of one run every red job in it shares.
data RunReads = RunReads
    { jobs :: [Job]
    -- ^ The run's jobs of its latest attempt.
    , baseJobs :: [[Job]]
    -- ^ The job lists of the base branch's newest completed runs of the
    -- workflow, newest first.
    }


-- | The classification of every red job the input names: the rollup
-- read once; then, per distinct run, the run, its jobs, the base
-- branch's newest completed runs of its workflow and each of their job
-- lists; then, per red job, the job and its log; each job's class
-- decided by the pure rule; the state read, each classification
-- replacing the entry of its run id and job name, and written whole
-- when it changed. A 'ClassifyError' when a read failed, the state
-- could not be used, or the job named is not a red job on the rollup.
classify
    :: (Activity :> es, Runs :> es, Files :> es, Log :> es)
    => ClassifyInput -> Eff es (Either ClassifyError ChecksClassify)
classify input = runExceptT $ do
    held <- reading ClassifyRead $ getChecks input.repository input.number
    selected <- except $ selectTargets input.job held.checks
    runReads <- Map.fromList <$> traverse (readRun held.base) (nub $ map (.job.runId) selected.targets)
    classified <- traverse (classifyTarget runReads) selected.targets
    state <- fromMaybe emptyChecksState <$> reading ClassifyStateUnusable (readState input.stateFile checksStateCodec)
    let state' = foldr (withClassification input.now) state (reverse classified)
    if state' == state
        then pure ()
        else reading ClassifyStateUnusable $ writeState input.stateFile checksStateCodec state'
    pure ChecksClassify {headSha = held.headSha, classified, withoutJob = selected.withoutJob}
  where
    readRun :: (Runs :> es) => Branch -> RunId -> ExceptT ClassifyError (Eff es) (RunId, RunReads)
    readRun base runId = do
        run <- reading ClassifyRead $ getRun input.repository runId
        jobs <- reading ClassifyRead $ listRunJobs input.repository runId
        baseRuns <- reading ClassifyRead $ listWorkflowRuns input.repository run.workflowId base input.recentRuns
        baseJobs <- traverse (reading ClassifyRead . listRunJobs input.repository . (.runId)) baseRuns
        pure (runId, RunReads {jobs, baseJobs})
    classifyTarget :: (Runs :> es) => Map RunId RunReads -> RedJob -> ExceptT ClassifyError (Eff es) Classified
    classifyTarget runReads target = do
        job <- reading ClassifyRead $ getJob input.repository target.job.jobId
        jobLog <- reading ClassifyRead $ getJobLog input.repository target.job.jobId
        let ofRun = Map.findWithDefault RunReads {jobs = [], baseJobs = []} target.job.runId runReads
        pure $
            classifiedOf
                input.setupSteps
                ClassifyEvidence
                    { job
                    , siblings = siblingsOf job.name ofRun.jobs
                    , onDefaultBranch = baseBucketsOf job.name ofRun.baseJobs
                    , jobLog
                    }


-- | What @rerun@ reads, posts and keeps.
data RerunInput = RerunInput
    { repository :: Repository
    -- ^ The repository the run's profile names.
    , number :: PullNumber
    -- ^ The pull request's number.
    , job :: JobName
    -- ^ The job to rerun, by its name on the rollup.
    , mode :: WriteMode
    -- ^ Post the rerun, or print it.
    , stateFile :: FilePath
    -- ^ The state file @checks/\<pr\>.json@.
    , now :: UTCTime
    -- ^ When the run started, recorded with the rerun.
    }
    deriving stock (Eq, Show)


-- | The rerun of the job: the rollup read for the job's run (a name on
-- no rollup entry, or one with no job behind it, is a 'RerunError');
-- the state read; the run read as it stands; the decision by the pure
-- rule, a 'RerunRefusal' when it refuses; else the post through
-- 'RunWrites' (printed under 'DryRun'), and under 'Post' the rerun
-- recorded in the state before any poll, then the run's attempt polled
-- through the clock until it moves or the bound elapses. A 'RerunError'
-- when a read, the post or the state failed. Of several rollup entries
-- of the name, the first with a job behind it is the one.
rerun
    :: (Activity :> es, Runs :> es, RunWrites :> es, Files :> es, Log :> es, Clock :> es)
    => RerunInput -> Eff es (Either RerunError (Either RerunRefusal ChecksRerun))
rerun input = runExceptT $ do
    held <- reading RerunRead $ getChecks input.repository input.number
    jobRef <- except $ rollupJob input.job held.checks
    state <- fromMaybe emptyChecksState <$> reading RerunStateUnusable (readState input.stateFile checksStateCodec)
    run <- reading RerunRead $ getRun input.repository jobRef.runId
    let facts =
            RerunFacts
                { run
                , jobName = input.job
                , saved = classificationFor run.runId input.job state
                , reruns = state.reruns
                }
    case rerunDecision facts of
        Left refusal -> pure $ Left refusal
        Right jobId -> do
            reading RerunWrite $ rerunJob input.repository jobId
            attemptAfter <- case input.mode of
                DryRun -> pure Nothing
                Post -> do
                    let record = RerunRecord {runId = run.runId, jobName = input.job, at = input.now}
                    reading RerunStateUnusable $ writeState input.stateFile checksStateCodec $ withRerun record state
                    ExceptT $ pollAttempt run
            pure $
                Right
                    ChecksRerun
                        { job = jobRef
                        , jobName = input.job
                        , mode = input.mode
                        , attemptBefore = run.attempt
                        , attemptAfter
                        }
  where
    -- The run's attempt once it has moved from the one posted against,
    -- or Nothing when the bound elapsed first: each poll waits through
    -- the clock, then reads the run.
    pollAttempt :: (Runs :> es, Clock :> es) => WorkflowRun -> Eff es (Either RerunError (Maybe RunAttempt))
    pollAttempt run = do
        began <- now
        let go = do
                moment <- now
                case nextRerunPoll began moment of
                    ReportRerun -> pure $ Right Nothing
                    PollRunAfter duration -> do
                        wait duration
                        getRun input.repository run.runId >>= \case
                            Left failure -> pure $ Left $ RerunRead failure
                            Right latest
                                | latest.attempt /= run.attempt -> pure $ Right $ Just latest.attempt
                                | otherwise -> go
        go


-- | The job behind the first rollup entry of the name that has one: a
-- name on no entry is 'RerunJobNotOnRollup'; a name whose entries have
-- no job behind them is 'RerunNoJobBehind'.
rollupJob :: JobName -> [Check] -> Either RerunError JobRef
rollupJob job checks
    | null named = Left $ RerunJobNotOnRollup job
    | otherwise = case [jobRef | check <- named, FromCheckRun facts <- [check.facts], Just jobRef <- [facts.job]] of
        found : _ -> Right found
        [] -> Left $ RerunNoJobBehind $ CheckName job.unJobName
  where
    named = [check | check <- checks, check.name.unCheckName == job.unJobName]


-- | A read whose failure is tagged as the command's error.
reading :: (Functor m) => (e -> e') -> m (Either e a) -> ExceptT e' m a
reading tag action = ExceptT $ first tag <$> action
