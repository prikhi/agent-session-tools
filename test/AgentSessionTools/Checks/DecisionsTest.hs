{- | The checks' pure decisions, under the checks' own module name so the
suite may import the Internal modules (the fence admits a test named
under @AgentSessionTools.Checks@): which checks a classify run acts on;
the class of a red job by enumeration of 'RedClass' through 'redClassOf'
(one evidence per constructor, each missing evidence included) and the
order of its clauses, each pinned by the case the order exists for; the
failing step, the matrix siblings and whether one passed, the base
branch's buckets; what a log yields (the exit code, the tail ending at
the last error line, a cancelled log's); the job behind the rollup entry
of a name ('rollupJob', a duplicated name resolved by the state's saved
classifications and recorded reruns, a tie by the rollup's order); the
rerun decision by enumeration of 'RerunRefusal'
through 'rerunDecision' (one fact set per constructor, each forbidden
class included), the order of its clauses, and the classes a rerun may
follow; and the poll's next step. The variants are built whole through
the builders, never by a record update: three types here share the
field @job@.
-}
module AgentSessionTools.Checks.DecisionsTest
    ( tests
    ) where

import Data.List (sort)
import Data.Time (UTCTime, addUTCTime)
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
    , RerunError (..)
    , RerunRefusal (..)
    , forbiddenOf
    )
import AgentSessionTools.Checks.Internal.Classify
    ( ClassifyEvidence (..)
    , ClassifyTargets (..)
    , baseBucketsOf
    , classifiedOf
    , failingStepOf
    , logEvidence
    , redClassOf
    , selectTargets
    , siblingsOf
    , siblingsPassedStep
    )
import AgentSessionTools.Checks.Internal.Rerun
    ( RerunFacts (..)
    , RerunPollNext (..)
    , nextRerunPoll
    , rerunDecision
    , rollupJob
    )
import AgentSessionTools.Checks.State (ChecksState (..), RerunRecord (..), SavedClassification (..))
import AgentSessionTools.Checks.Types
    ( Classified (..)
    , FailingStep (..)
    , MissingEvidence (..)
    , RedClass (..)
    , logTailLength
    , rerunPollBound
    , rerunPollSeconds
    )
import AgentSessionTools.GitHub.Activity (Check, Requirement (..))
import AgentSessionTools.GitHub.Checks
    ( Bucket (..)
    , CheckConclusion (..)
    , CheckName (..)
    , CheckRunProgress (..)
    , CheckStatus (..)
    , CommitStatus (..)
    , JobId (..)
    , JobName (..)
    , JobRef (..)
    , RunAttempt (..)
    , RunId (..)
    , StepName (..)
    )
import AgentSessionTools.GitHub.Runs (Job (..), JobLog (..), Runner (..), Step (..), WorkflowRun)
import AgentSessionTools.GitHub.Types (Seconds (..), parseNonZeroExit)
import AgentSessionTools.Profile (Pattern, parsePattern)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Checks decisions"
        [ testGroup "which checks" targetTests
        , testGroup "the class" classTests
        , testGroup "the clause order" classOrderTests
        , testGroup "the evidence" evidenceTests
        , testGroup "the rollup entry" rollupTests
        , testGroup "the rerun decision" rerunTests
        ]


-- | 'selectTargets'.
targetTests :: [TestTree]
targetTests =
    [ testCase "no job named: every red required check with a job is a target, one without a job is listed" $
        selectTargets Nothing rollup
            @?= Right ClassifyTargets {targets = [failedRef], noJobBehind = [CheckName "external-gate"]}
    , testCase "a job named: every red entry of its name, required or not; the optional red job is a target" $
        selectTargets (Just $ JobName "lint (optional)") rollup
            @?= Right ClassifyTargets {targets = [lintRef], noJobBehind = []}
    , testCase "a job named with two red entries on different runs: both are targets, in the rollup's order" $
        selectTargets (Just shardName) (rollup <> [shardEntry laterRef])
            @?= Right ClassifyTargets {targets = [failedRef, laterRef], noJobBehind = []}
    , testCase "a name on no entry, a name none of whose entries is red, and a red name with no job behind it" $ do
        selectTargets (Just $ JobName "nope") rollup @?= Left (ClassifyJobNotOnRollup $ JobName "nope")
        selectTargets (Just $ JobName "check") rollup @?= Left (ClassifyJobNotRed $ CheckName "check")
        selectTargets (Just $ JobName "external-gate") rollup
            @?= Left (ClassifyNoJobBehind $ CheckName "external-gate")
    ]
  where
    rollup =
        [ checkRun "check" Required (CompletedWith ConclusionSuccess) (Just $ jobRef 100000000204 10000000200 1)
        , shardEntry failedRef
        , checkRun "docs" Required (NotCompleted CheckInProgress) (Just $ jobRef 100000000211 10000000210 1)
        , checkRun "lint (optional)" Optional (CompletedWith ConclusionFailure) (Just lintRef)
        , statusContext "external-gate" Required StatusFailure
        ]
    lintRef = jobRef 100000000221 10000000220 1


-- | 'redClassOf' and 'classifiedOf'.
classTests :: [TestTree]
classTests =
    [ testCase "every class, one evidence each, through redClassOf in the rule's order" $ do
        sort (map (show . fst) table) @?= sort (map show everyRedClass)
        mapM_ (\(expected, held) -> assertEqual (show expected) expected $ redClassOf setupSteps held) table
    , testCase "the classification carries the evidence: the failing step with its exit code, the tail, siblings" $ do
        let classified = classifiedOf setupSteps flaky
        classified.job @?= jobRef 100000000201 10000000200 1
        classified.jobName @?= shardName
        classified.failingStep @?= Just FailingStep {step = StepName "Run the tests", exitCode = Just code3}
        fmap length classified.logTail @?= Just 3
        (classified.onBaseBranch, classified.siblingsPassed, classified.redClass) @?= ([Pass], True, Flaky)
    , testCase "a job with no log classifies with no tail and no exit code; a job with no failed step has none" $ do
        let noLog = classifiedOf setupSteps $ evidence failedJob [passedSibling] [Pass] Nothing
        (noLog.logTail, fmap (.exitCode) noLog.failingStep) @?= (Nothing, Just Nothing)
        let green = classifiedOf setupSteps $ evidence greenSteps [] [Pass] (Just failedLog)
        green.failingStep @?= Nothing
    , testCase "a skipping or pending base entry decides nothing: alone it is no run; before a Fail, a red base" $ do
        let withBase buckets = redClassOf setupSteps (evidence failedJob [passedSibling] buckets (Just failedLog))
        withBase [Skipping] @?= Undecided NoBaseBranchRuns
        withBase [Pending] @?= Undecided NoBaseBranchRuns
        withBase [Skipping, Fail, Pass] @?= BaseRed
        withBase [Pending, Fail, Pass] @?= BaseRed
        withBase [Skipping, Pass, Fail] @?= Flaky
    ]
  where
    table =
        [ (Stopped, withJob $ shard (CompletedWith ConclusionCancelled) failedSteps)
        , (RunnerFailed, withJob $ shard (CompletedWith ConclusionFailure) [])
        , (Undecided NoFailingStep, withJob greenSteps)
        , (Setup, withJob setupJob)
        , (Undecided NoBaseBranchRuns, evidence failedJob [passedSibling] [] (Just failedLog))
        , (BaseRed, evidence failedJob [passedSibling] [Fail, Pass] (Just failedLog))
        , (Flaky, flaky)
        , (Undecided NoLog, evidence failedJob [] [Pass] Nothing)
        , (Ours, evidence failedJob [] [Pass] (Just failedLog))
        ]


-- | The order of 'redClassOf''s clauses, each pinned by the case the
-- order exists for: the evidence satisfies the clause and the one after
-- it, so a swap changes the class.
classOrderTests :: [TestTree]
classOrderTests =
    [ testCase "Stopped before RunnerFailed: a stopped job with no step, for each conclusion isStopped names" $
        mapM_
            ( \conclusion ->
                assertEqual (show conclusion) Stopped $
                    redClassOf setupSteps $
                        withJob $
                            shard (CompletedWith conclusion) []
            )
            [ConclusionCancelled, ConclusionTimedOut, ConclusionStartupFailure, ConclusionStale]
    , testCase "a failed job with no step is RunnerFailed; a stopped job with steps that concluded is Stopped" $ do
        redClassOf setupSteps (withJob $ shard (CompletedWith ConclusionFailure) []) @?= RunnerFailed
        redClassOf setupSteps (withJob $ shard (CompletedWith ConclusionTimedOut) failedSteps) @?= Stopped
    , testCase "a failed job whose steps all stopped short of a conclusion is RunnerFailed, as one with no step is" $
        redClassOf setupSteps (withJob $ shard (CompletedWith ConclusionFailure) unfinishedSteps) @?= RunnerFailed
    , testCase "Setup before the base clauses: a setup step failed with the base red, and with no base run" $ do
        redClassOf setupSteps (evidence setupJob [passedSibling] [Fail] (Just failedLog)) @?= Setup
        redClassOf setupSteps (evidence setupJob [passedSibling] [] (Just failedLog)) @?= Setup
    , testCase "Flaky before NoLog: a matrix job that passed the step decides before a missing log" $
        redClassOf setupSteps (evidence failedJob [passedSibling] [Pass] Nothing) @?= Flaky
    ]


-- | Every class: the six plain ones and an undecided one per missing
-- evidence.
everyRedClass :: [RedClass]
everyRedClass = [Stopped, RunnerFailed, Setup, BaseRed, Flaky, Ours] <> map Undecided [minBound .. maxBound]


-- | Evidence built whole: the job, its siblings, the base's buckets and
-- its log.
evidence :: Job -> [Job] -> [Bucket] -> Maybe JobLog -> ClassifyEvidence
evidence held siblings onBaseBranch jobLog = ClassifyEvidence {job = held, siblings, onBaseBranch, jobLog}


-- | The flaky evidence with another job in the matrix job's place: a
-- passing sibling, a green base, the log naming exit 3.
withJob :: Job -> ClassifyEvidence
withJob held = evidence held [passedSibling] [Pass] (Just failedLog)


-- | The evidence of a flaky red: the failed matrix job, its passing
-- sibling, a green base and a log naming exit 3.
flaky :: ClassifyEvidence
flaky = evidence failedJob [passedSibling] [Pass] (Just failedLog)


-- | The matrix job @Build (fast, p0:2)@ (job 100000000201) at the
-- progress with the steps.
shard :: CheckRunProgress -> [Step] -> Job
shard = job 100000000201 "Build (fast, p0:2)"


-- | The matrix job's name.
shardName :: JobName
shardName = JobName "Build (fast, p0:2)"


-- | The matrix job's reference: job 100000000201 of run 10000000200 at
-- attempt 1.
failedRef :: JobRef
failedRef = jobRef 100000000201 10000000200 1


-- | A second job of the matrix job's name on another run: job
-- 100000000901 of run 10000000900 at attempt 1.
laterRef :: JobRef
laterRef = jobRef 100000000901 10000000900 1


-- | The matrix job's rollup entry, failed, behind the reference given.
shardEntry :: JobRef -> Check
shardEntry = checkRun "Build (fast, p0:2)" Required (CompletedWith ConclusionFailure) . Just


-- | The red matrix job: set up, then the tests failed.
failedJob :: Job
failedJob = shard (CompletedWith ConclusionFailure) failedSteps


-- | The red matrix job's steps: set up, then the tests failed.
failedSteps :: [Step]
failedSteps =
    [step "Set up job" $ CompletedWith ConclusionSuccess, step "Run the tests" $ CompletedWith ConclusionFailure]


-- | Steps that never reached a conclusion: one in progress, one queued.
unfinishedSteps :: [Step]
unfinishedSteps = [step "Set up job" $ NotCompleted CheckInProgress, step "Run the tests" $ NotCompleted CheckQueued]


-- | A matrix job whose job failed while every step passed: no failing
-- step.
greenSteps :: Job
greenSteps = shard (CompletedWith ConclusionFailure) [step "Set up job" $ CompletedWith ConclusionSuccess]


-- | A matrix job whose checkout step, a setup step, failed.
setupJob :: Job
setupJob = shard (CompletedWith ConclusionFailure) [step "Check out the sources" $ CompletedWith ConclusionFailure]


-- | The green matrix job @Build (fast, p1:2)@, which passed the tests.
passedSibling :: Job
passedSibling =
    job
        100000000202
        "Build (fast, p1:2)"
        (CompletedWith ConclusionSuccess)
        [step "Set up job" $ CompletedWith ConclusionSuccess, step "Run the tests" $ CompletedWith ConclusionSuccess]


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
        fmap (.name) (failingStepOf [step "a" $ CompletedWith ConclusionCancelled]) @?= Just (StepName "a")
        failingStepOf [step "a" $ CompletedWith ConclusionSuccess, step "b" $ CompletedWith ConclusionSkipped]
            @?= Nothing
    , testCase "siblings share the stem and the matrix arity: the matrix jobs and a same-arity variant, no picker" $ do
        let picker = job 100000000200 "Build (fast)" (CompletedWith ConclusionSuccess) []
            stranger = job 100000000204 "check" (CompletedWith ConclusionSuccess) []
            variant = job 100000000205 "Build (slow, p0:2)" (CompletedWith ConclusionSuccess) []
        map (.name) (siblingsOf failedJob.name [picker, failedJob, passedSibling, stranger, variant])
            @?= [JobName "Build (fast, p1:2)", JobName "Build (slow, p0:2)"]
        siblingsOf (JobName "check") [picker, failedJob, passedSibling, stranger] @?= []
        siblingsOf (JobName "Build (fast)") [picker, failedJob, passedSibling] @?= []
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
    , testCase "two error lines: the tail ends at the last one; two exit-code lines: the code is the last one's" $ do
        let twoErrors =
                JobLog
                    { lines =
                        [ logLine 1 "a"
                        , logLine 2 "##[error]The first error"
                        , logLine 3 "b"
                        , logLine 4 "##[error]Process completed with exit code 3."
                        , logLine 5 "cleanup"
                        ]
                    }
            (code, tail') = logEvidence twoErrors
        code @?= Just code3
        tail' @?= take 4 twoErrors.lines
        let twoCodes =
                JobLog
                    { lines =
                        [ logLine 1 "##[error]Process completed with exit code 3."
                        , logLine 2 "##[error]Process completed with exit code 1."
                        ]
                    }
        fst (logEvidence twoCodes) @?= parseNonZeroExit 1
    , testCase "a cancelled log yields no exit code and a tail ending at the canceled line; no error line, the end" $ do
        let cancelled =
                JobLog {lines = [logLine 1 "a", logLine 2 "##[error]The operation was canceled.", logLine 3 "cleanup"]}
            (exitCode, tail') = logEvidence cancelled
        exitCode @?= Nothing
        tail' @?= take 2 cancelled.lines
        snd (logEvidence JobLog {lines = [logLine 1 "a", logLine 2 "b"]}) @?= [logLine 1 "a", logLine 2 "b"]
        fst (logEvidence JobLog {lines = [logLine 1 "##[error]Process completed with exit code 0."]}) @?= Nothing
    ]


-- | 'rollupJob'.
rollupTests :: [TestTree]
rollupTests =
    [ testCase "one entry with a job is the one, classified or not; no entry, and no job behind, are errors" $ do
        rollupJob shardName fresh [shardEntry failedRef] @?= Right (Right failedRef)
        rollupJob shardName (stateOf [saved (utc 9 0) failedRef] []) [shardEntry failedRef]
            @?= Right (Right failedRef)
        rollupJob (JobName "nope") fresh [shardEntry failedRef] @?= Left (RerunJobNotOnRollup $ JobName "nope")
        rollupJob (JobName "external-gate") fresh [statusContext "external-gate" Required StatusFailure]
            @?= Left (RerunNoJobBehind $ CheckName "external-gate")
    , testCase "several entries of one name: none classified is NotClassified; one is it; several, the newest" $ do
        let entries = [shardEntry laterRef, shardEntry failedRef]
        rollupJob shardName fresh entries @?= Right (Left $ NotClassified shardName)
        rollupJob shardName (stateOf [saved (utc 9 0) failedRef] []) entries @?= Right (Right failedRef)
        rollupJob shardName (stateOf [saved (utc 9 0) failedRef, saved (utc 9 5) laterRef] []) entries
            @?= Right (Right laterRef)
        rollupJob shardName (stateOf [saved (utc 9 5) failedRef, saved (utc 9 0) laterRef] []) entries
            @?= Right (Right failedRef)
    , testCase "several entries classified at one time (one classify call saved both): the first in rollup order" $ do
        let entries = [shardEntry failedRef, shardEntry laterRef]
        rollupJob shardName (stateOf [saved (utc 9 0) failedRef, saved (utc 9 0) laterRef] []) entries
            @?= Right (Right failedRef)
        rollupJob shardName (stateOf [saved (utc 9 0) laterRef, saved (utc 9 0) failedRef] []) entries
            @?= Right (Right failedRef)
    , testCase "a candidate with a rerun recorded is passed over for the other; every one recorded, the pick stays" $ do
        let entries = [shardEntry failedRef, shardEntry laterRef]
            both = stateOf [saved (utc 9 0) failedRef, saved (utc 9 0) laterRef]
        rollupJob shardName (both [rerunOf failedRef]) entries @?= Right (Right laterRef)
        rollupJob shardName (both [rerunOf failedRef, rerunOf laterRef]) entries @?= Right (Right failedRef)
    ]
  where
    fresh = stateOf [] []
    rerunOf reference = RerunRecord {runId = reference.runId, jobName = shardName, at = utc 9 30}


-- | A state holding the classifications and the rerun records given.
stateOf :: [SavedClassification] -> [RerunRecord] -> ChecksState
stateOf classifications reruns = ChecksState {classifications, reruns}


-- | A classification of the matrix job's name behind the reference,
-- saved at the time: class 'Flaky', no step, no tail, no base entry.
saved :: UTCTime -> JobRef -> SavedClassification
saved at reference =
    SavedClassification
        { at
        , evidence =
            Classified
                { job = reference
                , jobName = shardName
                , runner = Runner {name = Just "example-runner", labels = ["example-large"]}
                , failingStep = Nothing
                , logTail = Nothing
                , onBaseBranch = []
                , siblingsPassed = False
                , redClass = Flaky
                }
        }


-- | 'rerunDecision', 'forbiddenOf' and 'nextRerunPoll'.
rerunTests :: [TestTree]
rerunTests =
    [ testCase "every refusal, one fact set each, through rerunDecision in the rule's order; allowed posts the job" $ do
        map fst table @?= everyRefusal
        mapM_ (\(expected, held) -> assertEqual (show expected) (Left expected) $ rerunDecision held) table
        rerunDecision (facts completedRun (Just $ classifiedAs Flaky) False) @?= Right (JobId 100000000201)
    , testCase
        "the clause order: a running run with nothing saved is RunStillInProgress; a recorded Ours is AlreadyRerun"
        $ do
            rerunDecision (facts runningRun Nothing False) @?= Left (RunStillInProgress $ RunId 10000000200)
            rerunDecision (facts completedRun (Just $ classifiedAs Ours) True) @?= Left (AlreadyRerun recordedData)
    , testCase
        ( "the clause order: a run still in progress at attempt 2, classified at 1, is RunStillInProgress,"
            <> " recorded or not"
        )
        $ do
            rerunDecision (facts runningMoved (Just $ classifiedAs Flaky) False)
                @?= Left (RunStillInProgress $ RunId 10000000200)
            rerunDecision (facts runningMoved (Just $ classifiedAs Flaky) True)
                @?= Left (RunStillInProgress $ RunId 10000000200)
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
    facts run saved' recorded = RerunFacts {run, jobName = shardName, saved = saved', recorded}
    completedRun = workflowRun 10000000200 1 (CompletedWith ConclusionFailure)
    recordedData = AlreadyRerunData {runId = RunId 10000000200, jobName = shardName}
    table =
        [ (RunStillInProgress $ RunId 10000000200, facts runningRun Nothing False)
        , (NotClassified shardName, facts completedRun Nothing False)
        ,
            ( AttemptMoved AttemptMovedData {classifiedAttempt = RunAttempt 1, currentAttempt = RunAttempt 2}
            , facts movedRun (Just $ classifiedAs Flaky) False
            )
        , (AlreadyRerun recordedData, facts completedRun (Just $ classifiedAs Flaky) True)
        , (ClassForbids ForbidsOurs, facts completedRun (Just $ classifiedAs Ours) False)
        , (ClassForbids ForbidsBaseRed, facts completedRun (Just $ classifiedAs BaseRed) False)
        ]
            <> [ (ClassForbids $ ForbidsUndecided missing, facts completedRun (Just $ undecided missing) False)
               | missing <- [minBound .. maxBound]
               ]
    undecided = classifiedAs . Undecided
    runningRun = workflowRun 10000000200 1 (NotCompleted CheckInProgress) :: WorkflowRun
    runningMoved = workflowRun 10000000200 2 (NotCompleted CheckInProgress) :: WorkflowRun
    movedRun = workflowRun 10000000200 2 (CompletedWith ConclusionFailure)
    everyRefusal =
        [ RunStillInProgress $ RunId 10000000200
        , NotClassified shardName
        , AttemptMoved AttemptMovedData {classifiedAttempt = RunAttempt 1, currentAttempt = RunAttempt 2}
        , AlreadyRerun recordedData
        , ClassForbids ForbidsOurs
        , ClassForbids ForbidsBaseRed
        ]
            <> map (ClassForbids . ForbidsUndecided) [minBound .. maxBound]
