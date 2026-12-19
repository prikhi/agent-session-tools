{- | What @checks classify@ decides from what it reads: which red checks
it classifies and which it cannot ('selectTargets'); the class of a red
job from its evidence ('redClassOf', the rule in constructor order) and
the evidence record it prints and saves ('classifiedOf'); the failing
step, the matrix siblings of a job and whether one of them passed the
step, the base branch's buckets for the job, and what the log yields
(the exit code and the tail that ends at the error line). Pure; the
reads are in "AgentSessionTools.Checks".
-}
module AgentSessionTools.Checks.Internal.Classify
    ( -- * Which checks
      RedJob (..)
    , ClassifyTargets (..)
    , selectTargets

      -- * The evidence and the class
    , ClassifyEvidence (..)
    , classifiedOf
    , redClassOf
    , failingStepOf
    , siblingsOf
    , siblingsPassedStep
    , baseBucketsOf
    , logEvidence
    , logTailLength
    ) where

import Data.Char (isDigit)
import Data.List (find)
import Data.Maybe (listToMaybe, mapMaybe)
import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Checks.Failure (ClassifyError (..))
import AgentSessionTools.Checks.Types
    ( Classified (..)
    , FailingStep (..)
    , MissingEvidence (..)
    , RedClass (..)
    )
import AgentSessionTools.GitHub.Activity (Check (..), Requirement (..))
import AgentSessionTools.GitHub.Checks
    ( Bucket (..)
    , CheckConclusion (..)
    , CheckFacts (..)
    , CheckName (..)
    , CheckRunFacts (..)
    , CheckRunProgress (..)
    , JobName (..)
    , JobRef (..)
    , StepName (..)
    , bucketOf
    , bucketOfProgress
    , isRed
    )
import AgentSessionTools.GitHub.Runs (Job (..), JobLog (..), Step (..))
import AgentSessionTools.GitHub.Types (NonZeroExit, parseNonZeroExit)
import AgentSessionTools.Profile (Pattern, patternMatches)
import AgentSessionTools.Text (readDecimal)


-- | A red check with the workflow job behind it.
data RedJob = RedJob
    { name :: CheckName
    -- ^ The check's name as the rollup shows it.
    , job :: JobRef
    -- ^ The job behind it.
    }
    deriving stock (Eq, Show)


-- | What a classify run reads: the red jobs to classify, and the red
-- checks no job stands behind.
data ClassifyTargets = ClassifyTargets
    { targets :: [RedJob]
    -- ^ The red checks with a job behind them, in the rollup's order.
    , withoutJob :: [CheckName]
    -- ^ The red checks with none (an app's check run, a status context).
    }
    deriving stock (Eq, Show)


-- | Which checks a classify run acts on. With no job named: every red
-- required check, those with a job behind them as targets, the others
-- listed. With a job named: every red check of that name, required or
-- not, since a red optional check is classified by name; a name on no
-- rollup entry is 'JobNotOnRollup', a name none of whose entries is red
-- is 'JobNotRed', and a red name with no job behind any entry is
-- 'NoJobBehind'. From a rollup of a failed required job @build@ and a
-- failed required status context @gate@, with no job named, the target
-- is @build@ and @gate@ is listed without a job.
selectTargets :: Maybe JobName -> [Check] -> Either ClassifyError ClassifyTargets
selectTargets wanted checks = case wanted of
    Nothing -> Right $ targetsOf [check | check <- checks, check.requirement == Required, redCheck check]
    Just job
        | null named -> Left $ JobNotOnRollup job
        | null red -> Left $ JobNotRed $ CheckName job.unJobName
        | null (targetsOf red).targets -> Left $ NoJobBehind $ CheckName job.unJobName
        | otherwise -> Right $ targetsOf red
      where
        named = [check | check <- checks, check.name.unCheckName == job.unJobName]
        red = filter redCheck named
  where
    redCheck check = isRed $ bucketOf check.facts
    targetsOf red =
        ClassifyTargets
            { targets = mapMaybe target red
            , withoutJob = [check.name | check <- red, Nothing <- [jobBehind check]]
            }
    target check = (\job -> RedJob {name = check.name, job}) <$> jobBehind check
    jobBehind check = case check.facts of
        FromCheckRun facts -> facts.job
        FromStatusContext _ -> Nothing


-- | What a red job's class rests on, as read: the job itself, its
-- matrix siblings in the same run, the base branch's buckets for a job
-- of the same name, and its log when it has one.
data ClassifyEvidence = ClassifyEvidence
    { job :: Job
    -- ^ The red job, with its progress, steps and runner.
    , siblings :: [Job]
    -- ^ The other jobs of the same run that are its matrix siblings
    -- ('siblingsOf').
    , onDefaultBranch :: [Bucket]
    -- ^ The base branch's buckets for the job's name, newest first
    -- ('baseBucketsOf').
    , jobLog :: Maybe JobLog
    -- ^ The job's log; 'Nothing' when no machine took the job.
    }
    deriving stock (Eq, Show)


-- | The classification from the evidence and the profile's setup
-- patterns: the job's reference and name, its runner, the failing step
-- with the exit code the log names, the log's tail, the base's buckets,
-- whether a sibling passed the step, and the class 'redClassOf' decides.
classifiedOf :: [Pattern] -> ClassifyEvidence -> Classified
classifiedOf setupSteps evidence =
    Classified
        { job = JobRef {jobId = evidence.job.jobId, runId = evidence.job.runId, attempt = evidence.job.attempt}
        , jobName = evidence.job.name
        , runner = evidence.job.runner
        , failingStep = (\step -> FailingStep {step = step.name, exitCode = fst =<< fromLog}) <$> failing
        , logTail = snd <$> fromLog
        , onDefaultBranch = evidence.onDefaultBranch
        , siblingsPassed = maybe False (\step -> siblingsPassedStep step.name evidence.siblings) failing
        , redClass = redClassOf setupSteps evidence
        }
  where
    failing = failingStepOf evidence.job.steps
    fromLog = logEvidence <$> evidence.jobLog


-- | The class of a red job, the first clause that fits winning: the job
-- timed out or was cancelled; no step reached a conclusion; no step
-- reached a red conclusion; the failing step's name matches a setup
-- pattern; the base branch has no run whose job of this name passed,
-- failed or was cancelled (a skipping entry decides nothing); the
-- newest such entry is red; a sibling passed the failing step; the job
-- has no log; else the change's own red. From a failed job whose step
-- @Run the tests@ failed, a base whose newest run passed it and a
-- sibling shard that passed it, the class is 'Flaky'.
redClassOf :: [Pattern] -> ClassifyEvidence -> RedClass
redClassOf setupSteps evidence
    | stopped evidence.job.progress = Stopped
    | all notConcluded evidence.job.steps = RunnerFailed
    | Nothing <- failing = Undecided NoFailingStep
    | Just step <- failing, any (`patternMatches` step.name.unStepName) setupSteps = Setup
    | [] <- judged = Undecided NoDefaultBranchRuns
    | newest : _ <- judged, isRed newest = BaseRed
    | Just step <- failing, siblingsPassedStep step.name evidence.siblings = Flaky
    | Nothing <- evidence.jobLog = Undecided NoLog
    | otherwise = Ours
  where
    failing = failingStepOf evidence.job.steps
    judged = [bucket | bucket <- evidence.onDefaultBranch, bucket `elem` [Pass, Fail, Cancel]]
    stopped = \case
        CompletedWith ConclusionTimedOut -> True
        CompletedWith ConclusionCancelled -> True
        _ -> False
    notConcluded step = case step.progress of
        NotCompleted _ -> True
        CompletedWith _ -> False


-- | The first step whose conclusion is red (failed, cancelled, timed
-- out), in the job's order; 'Nothing' when none is. From steps that
-- passed, failed and were skipped, the failed one.
failingStepOf :: [Step] -> Maybe Step
failingStepOf = find $ isRed . bucketOfProgress . (.progress)


-- | The matrix siblings of a job among the jobs given: those whose name
-- shares the base (the text before @ (@) and the matrix arity (the count
-- of comma-separated values inside the parentheses; a name with none
-- has arity 0) and differs from it. @Build (fast, p0:2)@ and @Build
-- (fast, p1:2)@ are siblings; @Build (fast)@ is not one of theirs, its
-- arity being 1.
siblingsOf :: JobName -> [Job] -> [Job]
siblingsOf name jobs = [job | job <- jobs, job.name /= name, matrixKey job.name == matrixKey name]
  where
    matrixKey held = case T.breakOn " (" held.unJobName of
        (base, "") -> (base, 0 :: Int)
        (base, rest) -> (base, length $ T.splitOn "," $ T.dropWhileEnd (== ')') $ T.drop 2 rest)


-- | Whether any of the jobs has a step of the name that completed with
-- success.
siblingsPassedStep :: StepName -> [Job] -> Bool
siblingsPassedStep name = any $ any passed . (.steps)
  where
    passed step = step.name == name && step.progress == CompletedWith ConclusionSuccess


-- | The bucket of the job of the name in each run's jobs, in the runs'
-- order (newest first as the listing gives them); a run with no job of
-- that name contributes nothing. From two runs, the first with the job
-- passed and the second without it, the one bucket 'Pass'.
baseBucketsOf :: JobName -> [[Job]] -> [Bucket]
baseBucketsOf name runs =
    [bucketOfProgress job.progress | jobs <- runs, job <- take 1 $ filter ((== name) . (.name)) jobs]


-- | What a log yields: the exit code of the last
-- @##[error]Process completed with exit code N.@ line through
-- 'parseNonZeroExit' ('Nothing' when no line names one), and the tail
-- of 'logTailLength' lines ending at the last @##[error]@ line, that
-- line included, else the log's last lines. From a log of 45 lines
-- whose line 30 is the exit-code line, the code is 3 and the tail is
-- lines 1 to 30.
logEvidence :: JobLog -> (Maybe NonZeroExit, [Text])
logEvidence held = (exitCode, lastLines tailEnd)
  where
    exitCode = listToMaybe $ mapMaybe exitCodeOf $ reverse held.lines
    tailEnd = case [index | (index, line) <- zip [1 :: Int ..] held.lines, errorMarker `T.isInfixOf` line] of
        [] -> held.lines
        indices -> take (last indices) held.lines
    lastLines held' = drop (length held' - logTailLength) held'
    exitCodeOf line = do
        rest <- T.stripPrefix exitPrefix $ snd $ T.breakOn exitPrefix line
        readDecimal (T.takeWhile isDigit rest) >>= parseNonZeroExit
    errorMarker = "##[error]"
    exitPrefix = "##[error]Process completed with exit code "


-- | How many lines of the log a classification keeps: 30, the failing
-- step's own output. The tail ends at the last error line rather than
-- the file's end, since the post-step cleanup that follows a failure
-- (hundreds of lines on a self-hosted runner) would otherwise hide it.
logTailLength :: Int
logTailLength = 30
