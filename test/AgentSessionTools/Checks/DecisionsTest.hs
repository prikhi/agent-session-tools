{- | The checks' pure decisions, under the checks' own module name so the
suite may import the Internal modules (the fence admits a test named
under @AgentSessionTools.Checks@): which checks a classify run acts on;
the class of a red job by enumeration of 'RedClass' through 'redClassOf'
(one evidence per constructor, each missing evidence included); the
failing step, the matrix siblings and whether one passed, the base
branch's buckets; what a log yields (the exit code, the tail ending at
the error line, a cancelled log's); the rerun decision by enumeration of
'RerunRefusal' through 'rerunDecision' (one fact set per constructor,
each forbidden class included) and the classes a rerun may follow; and
the poll's next step. The variants are built whole through the builders,
never by a record update: three types here share the field @job@.
-}
module AgentSessionTools.Checks.DecisionsTest
    ( tests
    ) where

import Data.List (sort)
import Data.Time (addUTCTime)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.Text qualified as T

import AgentSessionTools.Build
    ( checkRun
    , classifiedAs
    , code3
    , job
    , jobRef
    , logLine
    , statusContext
    , step
    , utc
    , workflowRun
    )
import AgentSessionTools.Checks.Failure
    ( AlreadyRerunData (..)
    , AttemptMovedData (..)
    , ClassifyError (..)
    , ForbiddenClass (..)
    , RerunRefusal (..)
    )
import AgentSessionTools.Checks.Internal.Classify
    ( ClassifyEvidence (..)
    , ClassifyTargets (..)
    , RedJob (..)
    , baseBucketsOf
    , classifiedOf
    , failingStepOf
    , logEvidence
    , logTailLength
    , redClassOf
    , selectTargets
    , siblingsOf
    , siblingsPassedStep
    )
import AgentSessionTools.Checks.Internal.Rerun
    ( RerunFacts (..)
    , RerunPollNext (..)
    , forbiddenOf
    , nextRerunPoll
    , rerunDecision
    , rerunPollBound
    , rerunPollSeconds
    )
import AgentSessionTools.Checks.Types
    ( Classified (..)
    , FailingStep (..)
    , MissingEvidence (..)
    , RedClass (..)
    , RerunRecord (..)
    )
import AgentSessionTools.GitHub.Activity (Requirement (..))
import AgentSessionTools.GitHub.Checks
    ( Bucket (..)
    , CheckConclusion (..)
    , CheckName (..)
    , CheckRunProgress (..)
    , CheckStatus (..)
    , CommitStatus (..)
    , JobId (..)
    , JobName (..)
    , RunAttempt (..)
    , RunId (..)
    , StepName (..)
    )
import AgentSessionTools.GitHub.Runs (Job (..), JobLog (..), Step (..), WorkflowRun)
import AgentSessionTools.GitHub.Types (Seconds (..))
import AgentSessionTools.Profile (Pattern, parsePattern)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Checks decisions"
        [ testGroup "which checks" targetTests
        , testGroup "the class" classTests
        , testGroup "the evidence" evidenceTests
        , testGroup "the rerun decision" rerunTests
        ]


-- | 'selectTargets'.
targetTests :: [TestTree]
targetTests =
    [ testCase "no job named: every red required check with a job is a target, one without a job is listed" $
        selectTargets Nothing rollup
            @?= Right
                ClassifyTargets
                    { targets = [RedJob {name = CheckName "Build (fast, p0:2)", job = failedRef}]
                    , withoutJob = [CheckName "external-gate"]
                    }
    , testCase "a job named: every red entry of its name, required or not; the optional red job is a target" $
        selectTargets (Just $ JobName "lint (optional)") rollup
            @?= Right
                ClassifyTargets
                    { targets = [RedJob {name = CheckName "lint (optional)", job = lintRef}]
                    , withoutJob = []
                    }
    , testCase "a name on no entry, a name none of whose entries is red, and a red name with no job behind it" $ do
        selectTargets (Just $ JobName "nope") rollup @?= Left (JobNotOnRollup $ JobName "nope")
        selectTargets (Just $ JobName "check") rollup @?= Left (JobNotRed $ CheckName "check")
        selectTargets (Just $ JobName "external-gate") rollup @?= Left (NoJobBehind $ CheckName "external-gate")
    ]
  where
    rollup =
        [ checkRun "check" Required (CompletedWith ConclusionSuccess) (Just $ jobRef 100000000204 10000000200 1)
        , checkRun "Build (fast, p0:2)" Required (CompletedWith ConclusionFailure) (Just failedRef)
        , checkRun "docs" Required (NotCompleted CheckInProgress) (Just $ jobRef 100000000211 10000000210 1)
        , checkRun "lint (optional)" Optional (CompletedWith ConclusionFailure) (Just lintRef)
        , statusContext "external-gate" Required StatusFailure
        ]
    failedRef = jobRef 100000000201 10000000200 1
    lintRef = jobRef 100000000221 10000000220 1


-- | 'redClassOf' and 'classifiedOf'.
classTests :: [TestTree]
classTests =
    [ testCase "every class, one evidence each, through redClassOf in the rule's order" $ do
        sort (map (show . fst) table) @?= sort (map show everyRedClass)
        mapM_ (\(expected, held) -> assertEqual (show expected) expected $ redClassOf setupSteps held) table
    , testCase "the classification carries the evidence: the failing step with its exit code, the tail, siblings" $ do
        let held = classifiedOf setupSteps flaky
        held.job @?= jobRef 100000000201 10000000200 1
        held.jobName @?= JobName "Build (fast, p0:2)"
        held.failingStep @?= Just FailingStep {step = StepName "Run the tests", exitCode = Just code3}
        fmap length held.logTail @?= Just 3
        (held.onDefaultBranch, held.siblingsPassed, held.redClass) @?= ([Pass], True, Flaky)
    , testCase "a job with no log classifies with no tail and no exit code; a job with no failed step has none" $ do
        let noLog = classifiedOf setupSteps $ evidence failedJob [passedSibling] [Pass] Nothing
        (noLog.logTail, fmap (.exitCode) noLog.failingStep) @?= (Nothing, Just Nothing)
        let green = classifiedOf setupSteps $ evidence greenSteps [] [Pass] (Just failedLog)
        green.failingStep @?= Nothing
    , testCase "a skipping base entry decides nothing: Skipping alone is no run, Skipping then Fail is a red base" $ do
        let withBase buckets = redClassOf setupSteps (evidence failedJob [passedSibling] buckets (Just failedLog))
        withBase [Skipping] @?= Undecided NoDefaultBranchRuns
        withBase [Skipping, Fail, Pass] @?= BaseRed
        withBase [Skipping, Pass, Fail] @?= Flaky
    ]
  where
    table =
        [ (Stopped, withJob $ shard (CompletedWith ConclusionCancelled) failedSteps)
        , (RunnerFailed, withJob $ shard (CompletedWith ConclusionFailure) [])
        , (Undecided NoFailingStep, withJob greenSteps)
        , (Setup, withJob $ shard (CompletedWith ConclusionFailure) setupFailed)
        , (Undecided NoDefaultBranchRuns, evidence failedJob [passedSibling] [] (Just failedLog))
        , (BaseRed, evidence failedJob [passedSibling] [Fail, Pass] (Just failedLog))
        , (Flaky, flaky)
        , (Undecided NoLog, evidence failedJob [] [Pass] Nothing)
        , (Ours, evidence failedJob [] [Pass] (Just failedLog))
        ]
    -- The flaky evidence with another job in the shard's place.
    withJob held = evidence held [passedSibling] [Pass] (Just failedLog)
    setupFailed = [step "Check out the sources" 2 $ CompletedWith ConclusionFailure]


-- | Every class: the six plain ones and an undecided one per missing
-- evidence.
everyRedClass :: [RedClass]
everyRedClass = [Stopped, RunnerFailed, Setup, BaseRed, Flaky, Ours] <> map Undecided [minBound .. maxBound]


-- | Evidence built whole: the job, its siblings, the base's buckets and
-- its log.
evidence :: Job -> [Job] -> [Bucket] -> Maybe JobLog -> ClassifyEvidence
evidence held siblings onDefaultBranch jobLog = ClassifyEvidence {job = held, siblings, onDefaultBranch, jobLog}


-- | The evidence of a flaky red: the failed shard, its passing sibling,
-- a green base and a log naming exit 3.
flaky :: ClassifyEvidence
flaky = evidence failedJob [passedSibling] [Pass] (Just failedLog)


-- | The shard @Build (fast, p0:2)@ (job 100000000201) at the progress
-- with the steps.
shard :: CheckRunProgress -> [Step] -> Job
shard = job 100000000201 "Build (fast, p0:2)"


-- | The red shard: set up, then the tests failed.
failedJob :: Job
failedJob = shard (CompletedWith ConclusionFailure) failedSteps


-- | The red shard's steps: set up, then the tests failed.
failedSteps :: [Step]
failedSteps =
    [step "Set up job" 1 $ CompletedWith ConclusionSuccess, step "Run the tests" 6 $ CompletedWith ConclusionFailure]


-- | A shard whose job failed while every step passed: no failing step.
greenSteps :: Job
greenSteps = shard (CompletedWith ConclusionFailure) [step "Set up job" 1 $ CompletedWith ConclusionSuccess]


-- | The green shard @Build (fast, p1:2)@, which passed the tests.
passedSibling :: Job
passedSibling =
    job
        100000000202
        "Build (fast, p1:2)"
        (CompletedWith ConclusionSuccess)
        [ step "Set up job" 1 $ CompletedWith ConclusionSuccess
        , step "Run the tests" 6 $ CompletedWith ConclusionSuccess
        ]


-- | A log of three lines whose last names exit 3.
failedLog :: JobLog
failedLog = JobLog {lines = [logLine 0 "a", logLine 1 "b", logLine 2 "##[error]Process completed with exit code 3."]}


-- | The one setup pattern the tests use: a step starting @Check out@.
setupSteps :: [Pattern]
setupSteps = [either (error . T.unpack) id $ parsePattern "^Check out"]


-- | 'failingStepOf', 'siblingsOf', 'siblingsPassedStep', 'baseBucketsOf'
-- and 'logEvidence'.
evidenceTests :: [TestTree]
evidenceTests =
    [ testCase "the failing step is the first with a red conclusion; a cancelled step counts; none when all passed" $ do
        fmap (.name) (failingStepOf failedJob.steps) @?= Just (StepName "Run the tests")
        fmap (.name) (failingStepOf [step "a" 1 $ CompletedWith ConclusionCancelled]) @?= Just (StepName "a")
        failingStepOf [step "a" 1 $ CompletedWith ConclusionSuccess, step "b" 2 $ CompletedWith ConclusionSkipped]
            @?= Nothing
    , testCase "siblings share the base name and the matrix arity: the shards and a same-arity variant, no gate" $ do
        let gate = job 100000000200 "Build (fast)" (CompletedWith ConclusionSuccess) []
            stranger = job 100000000204 "check" (CompletedWith ConclusionSuccess) []
            variant = job 100000000205 "Build (slow, p0:2)" (CompletedWith ConclusionSuccess) []
        map (.name) (siblingsOf failedJob.name [gate, failedJob, passedSibling, stranger, variant])
            @?= [JobName "Build (fast, p1:2)", JobName "Build (slow, p0:2)"]
        siblingsOf (JobName "check") [gate, failedJob, passedSibling, stranger] @?= []
        siblingsOf (JobName "Build (fast)") [gate, failedJob, passedSibling] @?= []
    , testCase "a sibling passed the step when one of them completed it with success" $ do
        siblingsPassedStep (StepName "Run the tests") [passedSibling] @?= True
        siblingsPassedStep (StepName "Run the tests") [failedJob] @?= False
        siblingsPassedStep (StepName "Run the tests") [] @?= False
    , testCase "the base's buckets: one per run that has the job, newest first; a run without it contributes nothing" $
        baseBucketsOf
            failedJob.name
            [[passedSibling, failedJob], [passedSibling], [shard (CompletedWith ConclusionCancelled) []]]
            @?= [Fail, Cancel]
    , testCase "the log's exit code is the last exit-code line's; the tail ends at the last error line" $ do
        let lines' =
                [logLine second ("line " <> T.pack (show second)) | second <- [1 .. 29 :: Int]]
                    <> [logLine 30 "##[error]Process completed with exit code 3."]
                    <> [logLine second "cleanup" | second <- [31 .. 45 :: Int]]
            (exitCode, tail') = logEvidence JobLog {lines = lines'}
        exitCode @?= Just code3
        length tail' @?= logTailLength
        drop (logTailLength - 1) tail' @?= [logLine 30 "##[error]Process completed with exit code 3."]
        take 1 tail' @?= [logLine 1 "line 1"]
    , testCase "a cancelled log yields no exit code and a tail ending at the canceled line; no error line, the end" $ do
        let cancelled =
                JobLog {lines = [logLine 1 "a", logLine 2 "##[error]The operation was canceled.", logLine 3 "cleanup"]}
            (exitCode, tail') = logEvidence cancelled
        exitCode @?= Nothing
        tail' @?= take 2 cancelled.lines
        snd (logEvidence JobLog {lines = [logLine 1 "a", logLine 2 "b"]}) @?= [logLine 1 "a", logLine 2 "b"]
        fst (logEvidence JobLog {lines = [logLine 1 "##[error]Process completed with exit code 0."]}) @?= Nothing
    ]


-- | 'rerunDecision', 'forbiddenOf' and 'nextRerunPoll'.
rerunTests :: [TestTree]
rerunTests =
    [ testCase "every refusal, one fact set each, through rerunDecision in the rule's order; allowed posts the job" $ do
        map fst table @?= everyRefusal
        mapM_ (\(expected, held) -> assertEqual (show expected) (Left expected) $ rerunDecision held) table
        rerunDecision (facts completedRun (Just $ classifiedAs Flaky) []) @?= Right (JobId 100000000201)
    , testCase "the classes a rerun may follow, by enumeration through forbiddenOf" $
        map forbiddenOf everyRedClass
            @?= [Nothing, Nothing, Nothing, Just ForbidsBaseRed, Nothing, Just ForbidsOurs]
                <> map (Just . ForbidsUndecided) [minBound .. maxBound]
    , testCase "the poll: before the bound, wait the interval or what is left; at the bound, report" $ do
        let began = utc 8 0
        nextRerunPoll began began @?= PollRunAfter (fromIntegral rerunPollSeconds.unSeconds)
        nextRerunPoll began (addUTCTime 27 began) @?= PollRunAfter 3
        nextRerunPoll began (addUTCTime (fromIntegral rerunPollBound.unSeconds) began) @?= ReportRerun
        (rerunPollSeconds, rerunPollBound) @?= (Seconds 5, Seconds 30)
    ]
  where
    facts run saved reruns = RerunFacts {run, jobName = JobName "Build (fast, p0:2)", saved, reruns}
    completedRun = workflowRun 10000000200 1 "topic" (CompletedWith ConclusionFailure)
    recorded = RerunRecord {runId = RunId 10000000200, jobName = JobName "Build (fast, p0:2)", at = utc 8 30}
    table =
        [ (RunStillInProgress $ RunId 10000000200, facts runningRun (Just $ classifiedAs Flaky) [])
        , (NotClassified $ JobName "Build (fast, p0:2)", facts completedRun Nothing [])
        ,
            ( AttemptMoved AttemptMovedData {classified = RunAttempt 1, current = RunAttempt 2}
            , facts movedRun (Just $ classifiedAs Flaky) []
            )
        ,
            ( AlreadyRerun AlreadyRerunData {runId = RunId 10000000200, jobName = JobName "Build (fast, p0:2)"}
            , facts completedRun (Just $ classifiedAs Flaky) [recorded]
            )
        , (ClassForbids ForbidsOurs, facts completedRun (Just $ classifiedAs Ours) [])
        , (ClassForbids ForbidsBaseRed, facts completedRun (Just $ classifiedAs BaseRed) [])
        ]
            <> [ (ClassForbids $ ForbidsUndecided missing, facts completedRun (Just $ undecided missing) [])
               | missing <- [minBound .. maxBound]
               ]
    undecided = classifiedAs . Undecided
    runningRun = workflowRun 10000000200 1 "topic" (NotCompleted CheckInProgress) :: WorkflowRun
    movedRun = workflowRun 10000000200 2 "topic" (CompletedWith ConclusionFailure)
    everyRefusal =
        [ RunStillInProgress $ RunId 10000000200
        , NotClassified $ JobName "Build (fast, p0:2)"
        , AttemptMoved AttemptMovedData {classified = RunAttempt 1, current = RunAttempt 2}
        , AlreadyRerun AlreadyRerunData {runId = RunId 10000000200, jobName = JobName "Build (fast, p0:2)"}
        , ClassForbids ForbidsOurs
        , ClassForbids ForbidsBaseRed
        ]
            <> map (ClassForbids . ForbidsUndecided) [minBound .. maxBound]
