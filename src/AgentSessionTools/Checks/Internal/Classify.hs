{- | What @checks classify@ decides from what it reads: which red checks
it classifies and which it cannot ('selectTargets'); the class of a red
job from its evidence ('redClassOf', the first clause that fits winning)
and the evidence record it prints and saves ('classifiedOf'); the failing
step, the matrix siblings of a job (the other jobs of its matrix in the
run) and whether one of them passed the step, the base branch's buckets
for the job, and what the log yields (the exit code and the tail that
ends at the last error line). Pure; the shared reads are in
"AgentSessionTools.Checks.Internal.Read", and the command in
"AgentSessionTools.Checks" calls them.
-}
module AgentSessionTools.Checks.Internal.Classify
    ( -- * Which checks
      ClassifyTargets (..)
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
    ) where

import Data.Char (isDigit)
import Data.List (find)
import Data.Maybe (isNothing, listToMaybe, mapMaybe)
import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Checks.Failure (ClassifyError (..))
import AgentSessionTools.Checks.Types
    ( Classified (..)
    , FailingStep (..)
    , MissingEvidence (..)
    , RedClass (..)
    , logTailLength
    )
import AgentSessionTools.GitHub.Activity (Check (..), Requirement (..))
import AgentSessionTools.GitHub.Checks
    ( Bucket
    , CheckConclusion (..)
    , CheckName
    , CheckRunProgress (..)
    , JobName (..)
    , JobRef (..)
    , StepName (..)
    , bucketOf
    , bucketOfProgress
    , checkNameOf
    , isConcluded
    , isRed
    , isStopped
    , jobBehind
    )
import AgentSessionTools.GitHub.Runs (Job (..), JobLog (..), Step (..))
import AgentSessionTools.GitHub.Types (NonZeroExit, parseNonZeroExit)
import AgentSessionTools.Profile (Pattern, patternMatches)
import AgentSessionTools.Text (readDecimal)


-- | What a classify run reads: the red jobs to classify, and the red
-- checks no job stands behind.
data ClassifyTargets = ClassifyTargets
    { targets :: [JobRef]
    -- ^ The jobs behind the red checks that have one, in the rollup's
    -- order.
    , noJobBehind :: [CheckName]
    -- ^ The red checks with no job behind them (an app's check run, a
    -- status context).
    }
    deriving stock (Eq, Show)


-- | Which checks a classify run acts on. With no job named: every red
-- required check, those with a job behind them as targets, the others
-- listed. With a job named: every red check of that name, required or
-- not, since a red optional check is classified by name; a job and its
-- check share one name, so 'checkNameOf' turns the job name into the
-- check name matched on the rollup. A name on no rollup entry is
-- 'ClassifyJobNotOnRollup', a name none of whose entries is red is
-- 'ClassifyJobNotRed', and a red name with no job behind any entry is
-- 'ClassifyNoJobBehind'; a 'ClassifyError' each. From a rollup of a
-- failed required job @build@ and a failed required status context
-- @deploy-approval@, with no job named, the target is the job behind
-- @build@ and @deploy-approval@ is listed with no job behind it.
selectTargets :: Maybe JobName -> [Check] -> Either ClassifyError ClassifyTargets
selectTargets wanted checks = case wanted of
    Nothing -> Right $ targetsOf [check | check <- checks, check.requirement == Required, redCheck check]
    Just job
        | null named -> Left $ ClassifyJobNotOnRollup job
        | null red -> Left $ ClassifyJobNotRed asCheck
        | null (targetsOf red).targets -> Left $ ClassifyNoJobBehind asCheck
        | otherwise -> Right $ targetsOf red
      where
        asCheck = checkNameOf job
        named = filter ((== asCheck) . (.name)) checks
        red = filter redCheck named
  where
    redCheck check = isRed $ bucketOf check.facts
    targetsOf red =
        ClassifyTargets
            { targets = mapMaybe (jobBehind . (.facts)) red
            , noJobBehind = [check.name | check <- red, isNothing $ jobBehind check.facts]
            }


-- | What a red job's class rests on, as read: the job itself, the other
-- jobs of its matrix in the same run, the base branch's buckets for a
-- job of the same name, and its log when it has one.
data ClassifyEvidence = ClassifyEvidence
    { job :: Job
    -- ^ The red job, with its progress, steps and runner.
    , siblings :: [Job]
    -- ^ The other jobs of the same matrix in the same run
    -- ('siblingsOf').
    , onBaseBranch :: [Bucket]
    -- ^ The base branch's buckets for the job's name, newest first
    -- ('baseBucketsOf').
    , jobLog :: Maybe JobLog
    -- ^ The job's log; 'Nothing' when no machine took the job (skipped,
    -- or cancelled before a runner took it).
    }
    deriving stock (Eq, Show)


-- | The classification from the evidence and the profile's setup
-- patterns: the job's reference and name, its runner, the failing step
-- with the exit code the log names, the log's tail, the base's buckets,
-- whether another job of the matrix passed the step, and the class
-- 'redClassOf' decides. From the evidence of job 5 of run 1 whose step
-- @test@ failed, a log naming exit 3, a passing base and a passing
-- sibling, the classification is @Flaky@ with the step @test@ at exit 3.
classifiedOf :: [Pattern] -> ClassifyEvidence -> Classified
classifiedOf setupSteps evidence =
    Classified
        { job = JobRef {jobId = evidence.job.jobId, runId = evidence.job.runId, attempt = evidence.job.attempt}
        , jobName = evidence.job.name
        , runner = evidence.job.runner
        , failingStep = (\failed -> FailingStep {step = failed.name, exitCode}) <$> failing
        , logTail
        , onBaseBranch = evidence.onBaseBranch
        , siblingsPassed = maybe False (\failed -> siblingsPassedStep failed.name evidence.siblings) failing
        , redClass = redClassOf setupSteps evidence
        }
  where
    failing = failingStepOf evidence.job.steps
    (exitCode, logTail) = case logEvidence <$> evidence.jobLog of
        Nothing -> (Nothing, Nothing)
        Just (code, tailLines) -> (code, Just tailLines)


-- | The class of a red job: the 'RedClass' conditions tried in the order
-- the sum lists them, an 'Undecided' falling where its evidence runs
-- out, the first clause that fits winning. Stopped comes before
-- RunnerFailed, since a cancelled job also leaves its steps without a
-- conclusion. From a failed job whose step @Run the tests@ failed, a
-- base whose newest run passed it and a matrix job that passed it, the
-- class is 'Flaky'.
redClassOf :: [Pattern] -> ClassifyEvidence -> RedClass
redClassOf setupSteps evidence
    | CompletedWith conclusion <- evidence.job.progress, isStopped conclusion = Stopped
    | all notCompleted evidence.job.steps = RunnerFailed
    | Nothing <- failing = Undecided NoFailingStep
    | Just failed <- failing, any (`patternMatches` failed.name.unStepName) setupSteps = Setup
    | [] <- concluded = Undecided NoBaseBranchRuns
    | newest : _ <- concluded, isRed newest = BaseRed
    | Just failed <- failing, siblingsPassedStep failed.name evidence.siblings = Flaky
    | Nothing <- evidence.jobLog = Undecided NoLog
    | otherwise = Ours
  where
    failing = failingStepOf evidence.job.steps
    concluded = filter isConcluded evidence.onBaseBranch
    notCompleted held = case held.progress of
        NotCompleted _ -> True
        CompletedWith _ -> False


-- | The first step whose conclusion is red ('isRed': a Fail or Cancel
-- bucket), in the job's order; 'Nothing' when none is. From steps that
-- passed, failed and were skipped, the failed one.
failingStepOf :: [Step] -> Maybe Step
failingStepOf = find $ isRed . bucketOfProgress . (.progress)


-- | The matrix siblings of a job among the jobs given: the other jobs
-- (never the job itself) whose name has the same stem (the text before
-- @ (@) and the same arity (the count of comma-separated values inside
-- the parentheses; a name with none has arity 0). @Build (fast, p0:2)@
-- and @Build (fast, p1:2)@ are siblings; @Build (fast)@ is not one of
-- theirs, its arity being 1.
siblingsOf :: JobName -> [Job] -> [Job]
siblingsOf name jobs = [job | job <- jobs, job.name /= name, matrixKey job.name == matrixKey name]
  where
    matrixKey jobName = case T.breakOn " (" jobName.unJobName of
        (stem, "") -> (stem, 0 :: Int)
        (stem, rest) -> (stem, length $ T.splitOn "," $ T.dropWhileEnd (== ')') $ T.drop 2 rest)


-- | Whether any of the jobs has a step of the name that completed with
-- success.
siblingsPassedStep :: StepName -> [Job] -> Bool
siblingsPassedStep name = any $ any passed . (.steps)
  where
    passed held = held.name == name && held.progress == CompletedWith ConclusionSuccess


-- | The bucket of the job of the name in each run's jobs, in the runs'
-- order (newest first as the listing gives them): one bucket per run,
-- whatever the listing repeats (a run's latest attempt lists one job per
-- name; the @take 1@ holds that shape); a run with no job of that name
-- contributes nothing. From two runs, the first with the job passed and
-- the second without it, the one bucket 'Pass'.
baseBucketsOf :: JobName -> [[Job]] -> [Bucket]
baseBucketsOf name runs =
    [bucketOfProgress job.progress | jobs <- runs, job <- take 1 $ filter ((== name) . (.name)) jobs]


-- | What a log yields: the exit code of the last
-- @##[error]Process completed with exit code N.@ line through
-- 'parseNonZeroExit' ('Nothing' when no line names one; the marker
-- follows the line's timestamp, so it is found mid-line), and the tail
-- of 'logTailLength' lines ending at the last @##[error]@ line, that
-- line included, else the log's last lines. The tail ends at the last
-- error line rather than the file's end, since the post-step cleanup
-- that follows a failure (hundreds of lines on a self-hosted runner)
-- would otherwise hide it. From a log of 45 lines whose line 30 is the
-- exit-code line, the code is 3 and the tail is lines 1 to 30.
logEvidence :: JobLog -> (Maybe NonZeroExit, [Text])
logEvidence jobLog = (exitCode, lastLines throughLastError)
  where
    exitCode = listToMaybe $ mapMaybe exitCodeOf $ reverse jobLog.lines
    throughLastError = case [index | (index, line) <- zip [1 :: Int ..] jobLog.lines, errorMarker `T.isInfixOf` line] of
        [] -> jobLog.lines
        indices -> take (last indices) jobLog.lines
    lastLines kept = drop (length kept - logTailLength) kept
    exitCodeOf line = do
        rest <- T.stripPrefix exitPrefix $ snd $ T.breakOn exitPrefix line
        readDecimal (T.takeWhile isDigit rest) >>= parseNonZeroExit
    errorMarker = "##[error]"
    exitPrefix = "##[error]Process completed with exit code "
