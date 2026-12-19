{- | @agent-session-tools checks@: the head's required checks and nothing
else, a red check classified from its evidence before any rerun, and one
rerun per workflow run and job name, guarded on the run's attempt. Three
commands over the effects, each with its input record: @status@,
@classify@ (the class by 'classifiedOf', the evidence saved) and @rerun@
(the decision by 'rerunDecision', then the post, the record and the
poll). The types are "AgentSessionTools.Checks.Types", the failures and
refusals "AgentSessionTools.Checks.Failure", the reads the commands share
"AgentSessionTools.Checks.Internal.Read", the decisions
"AgentSessionTools.Checks.Internal.Classify" and
"AgentSessionTools.Checks.Internal.Rerun".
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
    ) where

import Control.Monad.Trans.Except (ExceptT (..), except, runExceptT)
import Data.Bifunctor (bimap)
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
    , baseBucketsOf
    , classifiedOf
    , selectTargets
    , siblingsOf
    )
import AgentSessionTools.Checks.Internal.Read (orFail, readChecksState, readRollup, readRun)
import AgentSessionTools.Checks.Internal.Rerun
    ( RerunFacts (..)
    , RerunPollNext (..)
    , nextRerunPoll
    , rerunDecision
    , rollupJob
    )
import AgentSessionTools.Checks.State
    ( ChecksState (..)
    , RerunRecord (..)
    , checksStateCodec
    , classificationFor
    , rerunRecorded
    , withClassifications
    , withRerun
    )
import AgentSessionTools.Checks.Types
    ( CheckScope (..)
    , CheckVerdict (..)
    , ChecksClassifyReport (..)
    , ChecksRerunReport (..)
    , ChecksStatusReport (..)
    , Classified
    , WriteMode (..)
    )
import AgentSessionTools.Clock (Clock, now, wait)
import AgentSessionTools.Files (Files)
import AgentSessionTools.GitHub.Activity (Check (..), HeadChecks (..), Requirement (..))
import AgentSessionTools.GitHub.Checks (JobName, JobRef (..), RunAttempt, RunId (..), bucketOf)
import AgentSessionTools.GitHub.Effect.Activity (Activity, getChecks)
import AgentSessionTools.GitHub.Effect.RunWrites (RunWrites, jobRerunPath, rerunJob)
import AgentSessionTools.GitHub.Effect.Runs (Runs, getJob, getJobLog, getRun, listRunJobs, listWorkflowRuns)
import AgentSessionTools.GitHub.Runs (Job (..), WorkflowRun (..))
import AgentSessionTools.GitHub.Types (Branch, PullNumber, Repository)
import AgentSessionTools.Log (Log)
import AgentSessionTools.Profile (Pattern, RecentRuns)
import AgentSessionTools.State (writeState)


-- | What @status@ reads.
data ChecksStatusInput = ChecksStatusInput
    { repository :: Repository
    -- ^ The repository the command's profile names.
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
checksStatus
    :: (Activity :> es) => ChecksStatusInput -> Eff es (Either StatusCommandError ChecksStatusReport)
checksStatus input = getChecks input.repository input.number <&> bimap StatusRead report
  where
    report rollup =
        ChecksStatusReport
            { headSha = rollup.headSha
            , base = rollup.base
            , mergeable = rollup.mergeable
            , required = verdicts Required rollup.checks
            , optional = case input.scope of
                RequiredOnly -> Nothing
                EveryCheck -> Just $ verdicts Optional rollup.checks
            }
    verdicts requirement checks =
        [ CheckVerdict {name = check.name, bucket = bucketOf check.facts, facts = check.facts, url = check.url}
        | check <- checks
        , check.requirement == requirement
        ]


-- | What @classify@ reads and keeps.
data ClassifyInput = ClassifyInput
    { repository :: Repository
    -- ^ The repository the command's profile names.
    , number :: PullNumber
    -- ^ The pull request's number.
    , jobName :: Maybe JobName
    -- ^ The one job to classify, by its name on the rollup; every red
    -- required job when 'Nothing'.
    , recentRuns :: RecentRuns
    -- ^ How many of the base branch's newest completed runs to read, the
    -- profile's @recent-runs@.
    , setupSteps :: [Pattern]
    -- ^ The step-name patterns whose match classifies a red job as
    -- 'AgentSessionTools.Checks.Types.Setup', the profile's
    -- @setup-steps@.
    , stateFile :: FilePath
    -- ^ The state file @checks/\<pr\>.json@.
    , startedAt :: UTCTime
    -- ^ When the command started, saved with each classification.
    }
    deriving stock (Eq, Show)


-- | The reads every red job of one run shares.
data RunReads = RunReads
    { jobs :: [Job]
    -- ^ The run's jobs of its latest attempt.
    , baseJobs :: [[Job]]
    -- ^ The job lists of the base branch's newest completed runs of the
    -- workflow, newest first.
    }


-- | Classify every red job the input names and save the evidence: the
-- rollup read once; then, per distinct run, the run, its jobs, the base
-- branch's newest completed runs of its workflow and each of their job
-- lists; then, per red job, the job and its log; each job's class
-- decided by 'classifiedOf'; the state read, each classification
-- replacing the entry of its run id and job name, and written whole
-- when it changed. A 'ClassifyError' when a read failed, the state
-- could not be used, or the job named is not a red job on the rollup.
classify
    :: (Activity :> es, Runs :> es, Files :> es, Log :> es)
    => ClassifyInput -> Eff es (Either ClassifyError ChecksClassifyReport)
classify input = runExceptT $ do
    rollup <- readRollup ClassifyReadFailed input.repository input.number
    selected <- except $ selectTargets input.jobName rollup.checks
    runReads <- Map.fromList <$> traverse (runReadsOf rollup.base) (nub $ map (.runId) selected.targets)
    classified <- traverse (classifyTarget runReads) selected.targets
    state <- readChecksState ClassifyStateUnusable input.stateFile
    let state' = withClassifications input.startedAt classified state
    if state' == state
        then pure ()
        else orFail ClassifyStateUnusable $ writeState input.stateFile checksStateCodec state'
    pure ChecksClassifyReport {headSha = rollup.headSha, classified, withoutJob = selected.withoutJob}
  where
    runReadsOf :: (Runs :> es) => Branch -> RunId -> ExceptT ClassifyError (Eff es) (RunId, RunReads)
    runReadsOf base runId = do
        run <- readRun ClassifyReadFailed input.repository runId
        jobs <- orFail ClassifyReadFailed $ listRunJobs input.repository runId
        baseRuns <- orFail ClassifyReadFailed $ listWorkflowRuns input.repository run.workflowId base input.recentRuns
        baseJobs <- traverse (orFail ClassifyReadFailed . listRunJobs input.repository . (.runId)) baseRuns
        pure (runId, RunReads {jobs, baseJobs})
    classifyTarget :: (Runs :> es) => Map RunId RunReads -> JobRef -> ExceptT ClassifyError (Eff es) Classified
    classifyTarget runReads target = do
        job <- orFail ClassifyReadFailed $ getJob input.repository target.jobId
        jobLog <- orFail ClassifyReadFailed $ getJobLog input.repository target.jobId
        -- The map holds every target's run id by construction, so a miss
        -- is a bug in this function, not a run GitHub lacks.
        let ofRun =
                fromMaybe (error $ "no reads for run " <> show target.runId.unRunId <> ", which a target names") $
                    Map.lookup target.runId runReads
        pure $
            classifiedOf
                input.setupSteps
                ClassifyEvidence
                    { job
                    , siblings = siblingsOf job.name ofRun.jobs
                    , onBaseBranch = baseBucketsOf job.name ofRun.baseJobs
                    , jobLog
                    }


-- | What @rerun@ reads, posts and keeps.
data RerunInput = RerunInput
    { repository :: Repository
    -- ^ The repository the command's profile names.
    , number :: PullNumber
    -- ^ The pull request's number.
    , jobName :: JobName
    -- ^ The job to rerun, by its name on the rollup.
    , mode :: WriteMode
    -- ^ Post the rerun, or post nothing.
    , stateFile :: FilePath
    -- ^ The state file @checks/\<pr\>.json@.
    , startedAt :: UTCTime
    -- ^ When the command started, recorded with the rerun.
    }
    deriving stock (Eq, Show)


-- | Post one rerun of the job and record it: the rollup read for the
-- job's run ('rollupJob', a 'RerunError' for a name on no rollup entry
-- or with no job behind it); the state read; the run read as it stands;
-- the decision by 'rerunDecision', a 'RerunRefusal' when it refuses;
-- else the post through 'RunWrites' (under 'DryRun' nothing is posted
-- and nothing recorded, the report carrying the request); under 'Post'
-- the rerun recorded in the state before any poll, then the run's
-- attempt polled through the clock until it moves or the bound elapses.
-- A 'RerunError' when a read, the post or the state failed.
rerun
    :: (Activity :> es, Runs :> es, RunWrites :> es, Files :> es, Log :> es, Clock :> es)
    => RerunInput -> Eff es (Either RerunError (Either RerunRefusal ChecksRerunReport))
rerun input = runExceptT $ do
    rollup <- readRollup RerunReadFailed input.repository input.number
    state <- readChecksState RerunStateUnusable input.stateFile
    resolved <- except $ rollupJob input.jobName state.classified rollup.checks
    case resolved of
        Left refusal -> pure $ Left refusal
        Right jobRef -> do
            run <- readRun RerunReadFailed input.repository jobRef.runId
            let facts =
                    RerunFacts
                        { run
                        , jobName = input.jobName
                        , saved = classificationFor run.runId input.jobName state
                        , recorded = rerunRecorded run.runId input.jobName state
                        }
            case rerunDecision facts of
                Left refusal -> pure $ Left refusal
                Right jobId -> do
                    orFail RerunPostFailed $ rerunJob input.repository jobId
                    attemptAfter <- case input.mode of
                        DryRun -> pure Nothing
                        Post -> do
                            let record = RerunRecord {runId = run.runId, jobName = input.jobName, at = input.startedAt}
                            orFail RerunRecordUnwritten $
                                writeState input.stateFile checksStateCodec $
                                    withRerun record state
                            ExceptT $ pollAttempt input.repository run
                    pure $
                        Right
                            ChecksRerunReport
                                { job = jobRef
                                , jobName = input.jobName
                                , mode = input.mode
                                , request = jobRerunPath input.repository jobId
                                , attemptBefore = run.attempt
                                , attemptAfter
                                }
  where
    -- The run's attempt once it has moved from the one posted against,
    -- or Nothing when the bound elapsed first: each poll waits through
    -- the clock, then reads the run; a read that fails ends the poll as
    -- 'RerunReadFailed', the rerun recorded already.
    pollAttempt
        :: (Runs :> es, Clock :> es) => Repository -> WorkflowRun -> Eff es (Either RerunError (Maybe RunAttempt))
    pollAttempt repository run = do
        began <- now
        let go = do
                moment <- now
                case nextRerunPoll began moment of
                    ReportRerun -> pure $ Right Nothing
                    PollRunAfter duration -> do
                        wait duration
                        getRun repository run.runId >>= \case
                            Left failure -> pure $ Left $ RerunReadFailed failure
                            Right latest
                                | latest.attempt /= run.attempt -> pure $ Right $ Just latest.attempt
                                | otherwise -> go
        go
