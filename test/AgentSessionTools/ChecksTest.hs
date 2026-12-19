{- | The @checks@ commands on the fakes, through their public surface
alone (the pure decisions are "AgentSessionTools.Checks.DecisionsTest",
inside the fence). The world holds pull request 7's head with the six
contexts of the checks reply fixture as held checks (three required
check runs: passed, failed, in progress; an optional skipped one; an
app's check with no job; a required status context), the failed shard's
job, its log, its run at attempt 1, the run's four jobs (the gate, the
failed shard, the shard that passed the step, the hosted check), and the
base branch's three completed runs with their job lists; the profile's
@recent-runs@ is 2 and its one setup pattern names a checkout step.
Cases: the status report and its golden, 'checksStatusExit' by one world
per clause, the classify report and its golden, the state file written
and its golden, a classification replaced, the three job errors and
their exit, the rerun on the fake with the attempt raised (the record
written before the poll), the attempt held still (six polls summing to
30 s, no sleep), the dry run through the printing interpreter, the
request counts against the fakes' calls, the exit lists tied both ways,
and the text forms.

Coverage gaps: the printing interpreter's stdout line is not captured
here (the suite captures no stdout; the sandboxed live run in the pull
request shows it); the live integration half of the rerun post (a real
201 and the attempt moving on GitHub) has no case, since no red job
exists on the tool's own repository and the build posts nothing: the
parity case in "AgentSessionTools.GitHub.EffectsTest" is the post's
receipt, and the first real rerun's read-back the integration's.
-}
module AgentSessionTools.ChecksTest
    ( tests
    ) where

import Data.Aeson (Value)
import Data.List (nub, sort)
import Data.Text (Text)
import Data.Time (NominalDiffTime, UTCTime)
import Effectful (Eff, runEff, runPureEff)
import Effectful.State.Static.Local (State)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, assertFailure, testCase, (@?=))

import Data.Aeson qualified as Aeson
import Data.ByteString.Lazy qualified as LBS
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertNotContains, assertRight, assertVerdictAscii)
import AgentSessionTools.Build
    ( branch
    , checkRun
    , fullSha
    , job
    , jobRef
    , logLine
    , repository
    , statusContext
    , step
    , utc
    , workflowRun
    )
import AgentSessionTools.Checks
    ( ChecksStatusInput (..)
    , ClassifyInput (..)
    , RerunInput (..)
    , checksStatus
    , classify
    , rerun
    )
import AgentSessionTools.Checks.Failure
    ( ClassifyError (..)
    , RerunError
    , RerunRefusal (..)
    , StatusCommandError (..)
    , classifyErrorExit
    , rerunRefusalExit
    , statusCommandErrorExit
    )
import AgentSessionTools.Checks.Types
    ( CheckScope (..)
    , CheckVerdict (..)
    , ChecksClassify (..)
    , ChecksRerun (..)
    , ChecksState (..)
    , ChecksStatus (..)
    , Classified (..)
    , FailingStep (..)
    , MissingEvidence (..)
    , RedClass (..)
    , RerunRecord (..)
    , SavedClassification (..)
    , WriteMode (..)
    , checksClassifyExit
    , checksRerunExit
    , checksStateCodec
    , checksStatusExit
    )
import AgentSessionTools.Cli.Checks
    ( checksStatusExitHelp
    , checksStatusRequests
    , classifyExitHelp
    , classifyRequests
    , rerunExitHelp
    , rerunRequests
    )
import AgentSessionTools.Clock (Clock)
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake
    ( FakeCall (..)
    , World (..)
    , emptyWorld
    , isGitHubCall
    , runClockFake
    , runFake
    , runFilesFake
    , runLogCollect
    )
import AgentSessionTools.Files (Files)
import AgentSessionTools.GitHub.Activity (Check (..), PullActivity (..), Requirement (..))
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
    , WorkflowId (..)
    )
import AgentSessionTools.GitHub.Effect.Activity (Activity)
import AgentSessionTools.GitHub.Effect.Pulls (pullPath)
import AgentSessionTools.GitHub.Effect.RunWrites (runRunWritesPrinting)
import AgentSessionTools.GitHub.Effect.Runs (Runs)
import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Fake (runActivityFake, runRunWritesFake, runRunsFake)
import AgentSessionTools.GitHub.Pull (PullState (..))
import AgentSessionTools.GitHub.Runs (Job (..), JobLog (..), Runner (..), WorkflowRun)
import AgentSessionTools.GitHub.Types
    ( MergeableState (..)
    , NonZeroExit
    , PullNumber (..)
    , Readiness (..)
    , Url (..)
    , parseNonZeroExit
    )
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Log (Log)
import AgentSessionTools.Profile (Pattern, ProfileName (..), parsePattern)
import AgentSessionTools.Render (renderChecksClassify, renderChecksRerun, renderChecksStatus)
import AgentSessionTools.State (decodeStateFile)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Checks"
        [ testGroup "status" statusTests
        , testGroup "classify" classifyTests
        , testGroup "rerun" rerunTests
        , testGroup "the text" textTests
        ]


-- | @checks status@.
statusTests :: [TestTree]
statusTests =
    [ testCase "the report: the required checks with their buckets, the optional ones under --all; its golden" $ do
        report <- assertRight $ status world EveryCheck
        (report.headSha, report.base, report.mergeable) @?= (fullSha "a", branch "main", MergeableUnknown)
        map (\check -> (check.name, check.bucket)) report.required
            @?= [ (CheckName "check", Pass)
                , (CheckName "Build (fast, p0:2)", Fail)
                , (CheckName "docs", Pending)
                , (CheckName "external-gate", Pass)
                ]
        fmap (map (\check -> (check.name, check.bucket))) report.optional
            @?= Just [(CheckName "lint (optional)", Skipping), (CheckName "code-scan", Pass)]
        exitCode (checksStatusExit report) @?= exitCode SubjectFailed
        assertGolden "checks-status.json" report
        required <- assertRight $ status world RequiredOnly
        (required.optional, required.required) @?= (Nothing, report.required)
    , testCase "the exit by one world per clause: red, conflicting, pending, no required check, all green" $ do
        mapM_
            ( \(name, held, expected) -> do
                report <- assertRight $ status held RequiredOnly
                assertEqual name (exitCode expected) $ exitCode $ checksStatusExit report
            )
            clauseWorlds
        sort (nub [exitCode exit | (_, _, exit) <- clauseWorlds]) @?= sort (map (exitCode . fst) checksStatusExitHelp)
    , testCase "one checks read per run, as checksStatusRequests says" $ do
        let (_, _, calls) = runPureEff $ runFake world $ runActivityFake $ checksStatus $ statusInput RequiredOnly
        calls @?= [GotChecks $ PullNumber 7]
        length (filter isGitHubCall calls) @?= checksStatusRequests
    , testCase "a number GitHub does not have is NotFound at the pull request's path, the caller's usage error" $ do
        let missing = StatusRead $ NotFound $ pullPath repository $ PullNumber 8
            input = ChecksStatusInput {repository, number = PullNumber 8, scope = RequiredOnly}
            (got, _, _) = runPureEff $ runFake world $ runActivityFake $ checksStatus input
        got @?= Left missing
        exitCode (statusCommandErrorExit missing) @?= exitCode UsageError
    ]


-- | @checks classify@.
classifyTests :: [TestTree]
classifyTests =
    [ testCase "the report: the shard classified Flaky with its evidence; its golden; the state and its golden" $ do
        let (result, after, calls, waits) = classifyOn world $ classifyInput Nothing (utc 9 0)
        report <- assertRight result
        report.headSha @?= fullSha "a"
        report.withoutJob @?= []
        held <- one report.classified
        held.job @?= jobRef 100000000201 10000000200 1
        held.jobName @?= JobName "Build (fast, p0:2)"
        held.failingStep @?= Just FailingStep {step = StepName "Run the tests", exitCode = parse3}
        fmap length held.logTail @?= Just 30
        fmap last held.logTail @?= Just (logLine 340 "##[error]Process completed with exit code 3.")
        (held.onDefaultBranch, held.siblingsPassed, held.redClass) @?= ([Pass, Pass], True, Flaky)
        exitCode (checksClassifyExit report) @?= exitCode Done
        waits @?= []
        assertGolden "checks-classify.json" report
        state <- stateOn after
        map (.at) state.classified @?= [utc 9 0]
        map (.evidence) state.classified @?= [held]
        state.reruns @?= []
        stateFileOn after >>= assertGolden "checks-state.json"
        length (filter isGitHubCall calls) @?= 8
        calls
            @?= [ GotChecks $ PullNumber 7
                , GotRun $ RunId 10000000200
                , ListedRunJobs $ RunId 10000000200
                , ListedWorkflowRuns (WorkflowId 4000001) (branch "main")
                , ListedRunJobs $ RunId 10000000300
                , ListedRunJobs $ RunId 10000000290
                , GotJob $ JobId 100000000201
                , GotJobLog $ JobId 100000000201
                ]
    , testCase "the base decides: the newest same-named job failed is BaseRed; both read runs skipped is Undecided" $ do
        let failedBase = worldWithBase [baseJob failed] [baseJob passed]
            (baseRed, _, _, _) = classifyOn failedBase $ classifyInput Nothing (utc 9 0)
        fmap (map (.redClass) . (.classified)) baseRed @?= Right [BaseRed]
        let skippedBase = worldWithBase [baseJob skipped'] [baseJob skipped']
            (skipped, _, _, _) = classifyOn skippedBase $ classifyInput Nothing (utc 9 0)
        fmap (map (.redClass) . (.classified)) skipped @?= Right [Undecided NoDefaultBranchRuns]
    , testCase "a second classify replaces the entry of the same run id and job name; a named job alone" $ do
        let (_, after, _, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
            (again, after', _, _) = classifyOn after $ classifyInput (Just $ JobName "Build (fast, p0:2)") (utc 9 5)
        fmap (length . (.classified)) again @?= Right 1
        state <- stateOn after'
        map (.at) state.classified @?= [utc 9 5]
    , testCase "a classify with nothing red writes no state file (a write that changes nothing is not a write)" $ do
        let (result, after, _, _) = classifyOn (worldWith allGreen) $ classifyInput Nothing (utc 9 0)
        fmap (.classified) result @?= Right []
        Map.lookup stateFile after.disk @?= Nothing
    , testCase "a job not on the rollup, one that is not red, and a red check with no job behind it: usage errors" $ do
        let errorOf input' = let (result, _, _, _) = classifyOn redContextWorld input' in result
        errorOf (classifyInput (Just $ JobName "nope") (utc 9 0)) @?= Left (JobNotOnRollup $ JobName "nope")
        errorOf (classifyInput (Just $ JobName "check") (utc 9 0)) @?= Left (JobNotRed $ CheckName "check")
        errorOf (classifyInput (Just $ JobName "external-gate") (utc 9 0))
            @?= Left (NoJobBehind $ CheckName "external-gate")
        map
            (exitCode . classifyErrorExit)
            [JobNotOnRollup $ JobName "x", JobNotRed $ CheckName "x", NoJobBehind $ CheckName "x"]
            @?= replicate 3 (exitCode UsageError)
        let (unnamed, _, _, _) = classifyOn redContextWorld $ classifyInput Nothing (utc 9 0)
        fmap (.withoutJob) unnamed @?= Right [CheckName "external-gate"]
    , testCase "the request count on a head with nothing red is classifyRequests: the rollup alone" $ do
        let (_, _, calls, _) = classifyOn (worldWith allGreen) $ classifyInput Nothing (utc 9 0)
        length (filter isGitHubCall calls) @?= classifyRequests
    , testCase "the exits classify produces are exactly its help's list" $ do
        let (result, _, _, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
        report <- assertRight result
        [exitCode $ checksClassifyExit report] @?= map (exitCode . fst) classifyExitHelp
    ]
  where
    -- The main world's head with the status context failed: the shard's
    -- run and the base's runs are still held, so the shard classifies.
    redContextWorld = world {activity = Map.fromList [((repository, PullNumber 7), redContext)]}
    redContext = checksOf $ checkList <> [statusContext "external-gate" Required StatusFailure]
    allGreen = checksOf [checkRun "check" Required passed (Just $ jobRef 100000000204 10000000200 1)]


-- | @checks rerun@.
rerunTests :: [TestTree]
rerunTests =
    [ testCase "after classify, the rerun posts, records before the poll, sees the move at the first poll; golden" $ do
        let (classified, after, _, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
        _ <- assertRight classified
        let (result, after', calls, waits) = rerunOn after $ rerunInput Post
        report <- assertRight result >>= assertRight
        (report.jobName, report.mode) @?= (JobName "Build (fast, p0:2)", Post)
        (report.attemptBefore, report.attemptAfter) @?= (RunAttempt 1, Just $ RunAttempt 2)
        exitCode (checksRerunExit report) @?= exitCode Done
        assertGolden "checks-rerun.json" report
        waits @?= [5]
        calls
            @?= [ GotChecks $ PullNumber 7
                , GotRun $ RunId 10000000200
                , PostedRerun $ JobId 100000000201
                , GotRun $ RunId 10000000200
                ]
        length (filter isGitHubCall calls) @?= rerunRequests
        state <- stateOn after'
        state.reruns
            @?= [RerunRecord {runId = RunId 10000000200, jobName = JobName "Build (fast, p0:2)", at = utc 9 30}]
    , testCase "the attempt held still: six polls summing to 30 s on the fake clock, no move, exit 5; record kept" $ do
        let (_, after, _, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
            (result, after', calls, waits) = rerunOn after {rerunMovesAttempt = False} $ rerunInput Post
        report <- assertRight result >>= assertRight
        report.attemptAfter @?= Nothing
        exitCode (checksRerunExit report) @?= exitCode ReadBackDiffers
        waits @?= replicate 6 5
        sum waits @?= 30
        length (filter (== GotRun (RunId 10000000200)) calls) @?= 7
        state <- stateOn after'
        length state.reruns @?= 1
    , testCase "the refusals through the command: a fresh state is NotClassified; after a rerun, AttemptMoved; 3" $ do
        let (fresh, _, _, _) = rerunOn world $ rerunInput Post
        fresh @?= Right (Left $ NotClassified $ JobName "Build (fast, p0:2)")
        let (_, after, _, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
            (_, after', _, _) = rerunOn after $ rerunInput Post
            (second, _, calls, _) = rerunOn after' $ rerunInput Post
        case second of
            Right (Left (AttemptMoved _)) -> pure ()
            other -> assertFailure $ "expected AttemptMoved after the fake raised the attempt, got " <> show other
        filter (== PostedRerun (JobId 100000000201)) calls @?= []
        exitCode (rerunRefusalExit $ NotClassified $ JobName "x") @?= exitCode Refused
    , testCase "a job not on the rollup is the call's error" $ do
        let (result, _, _, _) = rerunOn world $ rerunInputFor (JobName "nope") Post
        case result of
            Left (failure :: RerunError) -> assertContains "nope" $ T.pack $ show failure
            Right other -> assertFailure $ "expected an error, got " <> show other
    , testCase "--dry-run: the pre-checks run, the printing interpreter answers, nothing posted or recorded; 0" $ do
        let (_, after, _, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
        (result, after', calls, waits) <- dryRunOn after $ rerunInput DryRun
        report <- assertRight result >>= assertRight
        (report.mode, report.attemptAfter) @?= (DryRun, Nothing)
        exitCode (checksRerunExit report) @?= exitCode Done
        filter (== PostedRerun (JobId 100000000201)) calls @?= []
        waits @?= []
        state <- stateOn after'
        state.reruns @?= []
        (fresh, _, _, _) <- dryRunOn world $ rerunInput DryRun
        fresh @?= Right (Left $ NotClassified $ JobName "Build (fast, p0:2)")
    , testCase "the exits the rerun reports and refusals produce are exactly its help's list" $ do
        let (_, after, _, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
            (movedRun, _, _, _) = rerunOn after $ rerunInput Post
            (still, _, _, _) = rerunOn after {rerunMovesAttempt = False} $ rerunInput Post
        movedReport <- assertRight movedRun >>= assertRight
        stillReport <- assertRight still >>= assertRight
        let refused = rerunRefusalExit $ NotClassified $ JobName "x"
            exits = [checksRerunExit movedReport, checksRerunExit stillReport, refused]
        sort (nub $ map exitCode exits) @?= sort (map (exitCode . fst) rerunExitHelp)
    ]


-- | The text forms.
textTests :: [TestTree]
textTests =
    [ testCase "status: the verdict ASCII with the counts, one aligned line per check, the optional section" $ do
        report <- assertRight $ status world EveryCheck
        let text = renderChecksStatus Nothing (PullNumber 7) report
        assertVerdictAscii text
        T.lines text
            @?= [ "FAIL: 1 of 4 required checks red"
                , "pass     check               " <> detailsUrl "check"
                , "fail     Build (fast, p0:2)  " <> detailsUrl "Build (fast, p0:2)"
                , "pending  docs                " <> detailsUrl "docs"
                , "pass     external-gate       -"
                , "optional:"
                , "skipping  lint (optional)  " <> detailsUrl "lint (optional)"
                , "pass      code-scan        " <> detailsUrl "code-scan"
                ]
    , testCase "status: the verdict words per clause, the merge next on a conflict, the status next if pending" $ do
        let render = renderChecksStatus (Just $ ProfileName "example") (PullNumber 7)
            rendered held = T.lines . render <$> assertRight held
        verdicts <- traverse (\(_, held, _) -> rendered $ status held RequiredOnly) clauseWorlds
        map (take 1) verdicts
            @?= [ ["FAIL: 1 of 4 required checks red"]
                , ["FAIL: CONFLICTING with base main, 1 required check"]
                , ["WARN: 1 of 2 required checks pending"]
                , ["WARN: no required check yet"]
                , ["OK: 1 required check passes"]
                ]
        map (filter (T.isPrefixOf "next:")) verdicts
            @?= [ []
                , ["next: git merge origin/main"]
                , ["next: agent-session-tools --profile 'example' checks status 7"]
                , ["next: agent-session-tools --profile 'example' checks status 7"]
                , []
                ]
    , testCase "classify: the count, then the job's heading and its evidence, the tail's lines indented and folded" $ do
        let (result, _, _, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
        report <- assertRight result
        let text = renderChecksClassify report
        assertVerdictAscii text
        take 5 (T.lines text)
            @?= [ "1 red job classified"
                , "Build (fast, p0:2)  Flaky  example-runner  attempt 1"
                , "  failing step: Run the tests, exit 3"
                , "  base: pass pass"
                , "  siblings passed: yes"
                ]
        T.lines text !! 5 @?= "  log tail:"
        length (T.lines text) @?= 6 + 30
        assertContains ("    " <> logLine 340 "##[error]Process completed with exit code 3.") text
        assertContains "    " text
        assertNotContains "\r" text
        assertContains "colou?r" text
    , testCase "classify: a check without a job and a job without a log or a failing step render their own words" $ do
        let held =
                ChecksClassify
                    { headSha = fullSha "a"
                    , classified = [noLogClassified]
                    , withoutJob = [CheckName "external-gate"]
                    }
        T.lines (renderChecksClassify held)
            @?= [ "1 red job classified, 1 without a job"
                , "Build (fast, p0:2)  Undecided: no log  -  attempt 1"
                , "  failing step: none"
                , "  base: none"
                , "  siblings passed: no"
                , "  log: none"
                , "no job behind: external-gate"
                ]
    , testCase "rerun: one line for a moved attempt, for one held still, and for a dry run" $ do
        renderChecksRerun (moved Post $ Just $ RunAttempt 2)
            @?= "OK: rerun posted for Build (fast, p0:2) of run 10000000200; attempt 1 -> 2\n"
        renderChecksRerun (moved Post Nothing)
            @?= "FAIL: rerun posted for Build (fast, p0:2) of run 10000000200; attempt still 1 after 30 s\n"
        renderChecksRerun (moved DryRun Nothing)
            @?= "OK: dry run, nothing posted; would rerun Build (fast, p0:2) of run 10000000200 at attempt 1\n"
    ]
  where
    moved mode attemptAfter =
        ChecksRerun
            { job = jobRef 100000000201 10000000200 1
            , jobName = JobName "Build (fast, p0:2)"
            , mode
            , attemptBefore = RunAttempt 1
            , attemptAfter
            }
    noLogClassified =
        Classified
            { job = jobRef 100000000201 10000000200 1
            , jobName = JobName "Build (fast, p0:2)"
            , runner = Runner {name = Nothing, labels = ["example-large"]}
            , failingStep = Nothing
            , logTail = Nothing
            , onDefaultBranch = []
            , siblingsPassed = False
            , redClass = Undecided NoLog
            }


-- | The status command on a world, for the scope.
status :: World -> CheckScope -> Either StatusCommandError ChecksStatus
status held scope =
    let (got, _, _) = runPureEff $ runFake held $ runActivityFake $ checksStatus $ statusInput scope in got


-- | What status reads: pull request 7 of the test repository.
statusInput :: CheckScope -> ChecksStatusInput
statusInput scope = ChecksStatusInput {repository, number = PullNumber 7, scope}


-- | What classify reads: pull request 7, the job named, two base runs,
-- the one setup pattern, the state file, the time given.
classifyInput :: Maybe JobName -> UTCTime -> ClassifyInput
classifyInput job' now =
    ClassifyInput
        { repository
        , number = PullNumber 7
        , job = job'
        , recentRuns = 2
        , setupSteps = [setupPattern]
        , stateFile
        , now
        }


-- | What rerun reads and posts: the failed shard of pull request 7, in
-- the mode, at 09:30.
rerunInput :: WriteMode -> RerunInput
rerunInput = rerunInputFor $ JobName "Build (fast, p0:2)"


-- | What rerun reads and posts, for the job named.
rerunInputFor :: JobName -> WriteMode -> RerunInput
rerunInputFor job' mode = RerunInput {repository, number = PullNumber 7, job = job', mode, stateFile, now = utc 9 30}


-- | The state file on the fake disk.
stateFile :: FilePath
stateFile = "/state/checks/7.json"


-- | The one setup pattern: a step starting @Check out@.
setupPattern :: Pattern
setupPattern = either (error . T.unpack) id $ parsePattern "^Check out"


-- | What a run on the fakes yields: the result, the world after, the
-- calls and the waits.
type Ran a = (a, World, [FakeCall], [NominalDiffTime])


-- | Classify on a world.
classifyOn :: World -> ClassifyInput -> Ran (Either ClassifyError ChecksClassify)
classifyOn held input = onFakes held $ classify input


-- | Rerun on a world through the fake run writes.
rerunOn :: World -> RerunInput -> Ran (Either RerunError (Either RerunRefusal ChecksRerun))
rerunOn held input = onFakes held $ runRunWritesFake $ rerun input


-- | Rerun on a world through the printing run writes, which need IO.
dryRunOn :: World -> RerunInput -> IO (Ran (Either RerunError (Either RerunRefusal ChecksRerun)))
dryRunOn held input = do
    (((result, waits), _), after, calls) <-
        runEff $
            runFake held $
                runFilesFake $
                    runRunsFake $
                        runActivityFake $
                            runLogCollect $
                                runClockFake (utc 9 30) $
                                    runRunWritesPrinting $
                                        rerun input
    pure (result, after, calls, waits)


-- | A program on every fake, from the world: its result, the world
-- after, the calls and the waits.
onFakes :: World -> Eff '[Clock, Log, Activity, Runs, Files, State World, State [FakeCall]] a -> Ran a
onFakes held program =
    let (((result, waits), _), after, calls) =
            runPureEff $
                runFake held $
                    runFilesFake $
                        runRunsFake $
                            runActivityFake $
                                runLogCollect $
                                    runClockFake (utc 9 30) program
     in (result, after, calls, waits)


-- | The state file as the world holds it, decoded through its codec.
stateOn :: World -> IO ChecksState
stateOn held = do
    bytes <- maybe (assertFailure "no state file written") pure $ Map.lookup stateFile held.disk
    assertRight $ decodeStateFile checksStateCodec $ LBS.fromStrict bytes


-- | The state file as the world holds it, as JSON with its version.
stateFileOn :: World -> IO Value
stateFileOn held = do
    bytes <- maybe (assertFailure "no state file written") pure $ Map.lookup stateFile held.disk
    assertRight $ Aeson.eitherDecode $ LBS.fromStrict bytes


-- | The one classification of a report.
one :: [a] -> IO a
one = \case
    [held] -> pure held
    other -> assertFailure $ "expected one classification, got " <> show (length other)


-- | Exit code 3 through its parser.
parse3 :: Maybe NonZeroExit
parse3 = parseNonZeroExit 3


-- | The main world: pull request 7 with the six held checks, the failed
-- shard with its log and run, the run's four jobs, and the base branch's
-- three completed runs with their job lists (the shard passed in the two
-- the profile reads, failed in the third).
world :: World
world = worldWithBase [baseJob passed] [baseJob passed]


-- | The main world with the base branch's two newest runs holding the
-- job lists given (the third, which the profile's two runs never
-- reach, holds a failed shard).
worldWithBase :: [Job] -> [Job] -> World
worldWithBase newestJobs secondJobs =
    (worldWith sixChecks)
        { jobs = Map.fromList [((repository, JobId 100000000201), failedShard)]
        , jobLogs = Map.fromList [((repository, JobId 100000000201), failedLog)]
        , runs = Map.fromList [((repository, RunId 10000000200), workflowRun 10000000200 1 "topic" failed)]
        , runJobs =
            Map.fromList
                [ ((repository, RunId 10000000200), [gate, failedShard, passedShard, hostedCheck])
                , ((repository, RunId 10000000300), newestJobs)
                , ((repository, RunId 10000000290), secondJobs)
                , ((repository, RunId 10000000280), [baseJob failed])
                ]
        , workflowRuns = Map.fromList [((repository, WorkflowId 4000001, branch "main"), baseRuns)]
        }


-- | A world holding pull request 7's head with the checks given and
-- nothing else.
worldWith :: PullActivity -> World
worldWith held = emptyWorld {activity = Map.fromList [((repository, PullNumber 7), held)]}


-- | Pull request 7's head: commit @a@ on base @main@, mergeability not
-- computed, the checks given, no comment, review, thread or timeline
-- item.
checksOf :: [Check] -> PullActivity
checksOf = checksWith MergeableUnknown


-- | Pull request 7's head at the mergeable state, with the checks given.
checksWith :: MergeableState -> [Check] -> PullActivity
checksWith mergeable checks =
    PullActivity
        { title = "Pull request 7"
        , state = Open
        , readiness = Ready
        , headSha = fullSha "a"
        , base = branch "main"
        , mergeable
        , url = Url "https://github.test/example-org/example-repo/pull/7"
        , comments = []
        , reviews = []
        , reviewThreads = []
        , timeline = []
        , checks
        }


-- | The six contexts of the checks reply fixture as held checks: the
-- five check runs, then the passed status context.
sixChecks :: PullActivity
sixChecks = checksOf $ checkList <> [statusContext "external-gate" Required StatusSuccess]


-- | The five check runs of the checks reply fixture as held checks.
checkList :: [Check]
checkList =
    [ checkRun "check" Required passed (Just $ jobRef 100000000204 10000000200 1)
    , checkRun "Build (fast, p0:2)" Required failed (Just $ jobRef 100000000201 10000000200 1)
    , checkRun "docs" Required (NotCompleted CheckInProgress) (Just $ jobRef 100000000211 10000000210 1)
    , checkRun "lint (optional)" Optional skipped' (Just $ jobRef 100000000221 10000000220 1)
    , appCheck
    ]


-- | An app's check run @code-scan@: no workflow run behind it.
appCheck :: Check
appCheck = checkRun "code-scan" Optional passed Nothing


-- | Completed with success.
passed :: CheckRunProgress
passed = CompletedWith ConclusionSuccess


-- | Completed with failure.
failed :: CheckRunProgress
failed = CompletedWith ConclusionFailure


-- | Completed as skipped.
skipped' :: CheckRunProgress
skipped' = CompletedWith ConclusionSkipped


-- | One world per clause of the status exit, with its name and the exit
-- expected: the main world's red; a conflicting head with one green
-- check; a pending check beside a green one; no required check (the
-- app's optional check alone); one green check with mergeability not
-- computed.
clauseWorlds :: [(String, World, Exit)]
clauseWorlds =
    [ ("a red required check", world, SubjectFailed)
    , ("conflicting with every check green", worldWith $ checksWith Conflicting [green], SubjectFailed)
    , ("a pending required check", worldWith $ checksOf [green, pending], NotFinished)
    , ("no required check while unknown", worldWith $ checksOf [appCheck], NotFinished)
    , ("every check green while unknown", worldWith $ checksOf [green], Done)
    ]
  where
    green = checkRun "check" Required passed (Just $ jobRef 100000000204 10000000200 1)
    pending = checkRun "docs" Required (NotCompleted CheckInProgress) (Just $ jobRef 100000000211 10000000210 1)


-- | The failed shard @Build (fast, p0:2)@: set up, checked out, built,
-- then the tests failed, the rest skipped.
failedShard :: Job
failedShard =
    job
        100000000201
        "Build (fast, p0:2)"
        (CompletedWith ConclusionFailure)
        [ step "Set up job" 1 $ CompletedWith ConclusionSuccess
        , step "Check out the sources" 2 $ CompletedWith ConclusionSuccess
        , step "Build" 5 $ CompletedWith ConclusionSuccess
        , step "Run the tests" 6 $ CompletedWith ConclusionFailure
        , step "Upload the report" 7 $ CompletedWith ConclusionSkipped
        ]


-- | The shard @Build (fast, p1:2)@, which passed every step.
passedShard :: Job
passedShard =
    job
        100000000202
        "Build (fast, p1:2)"
        (CompletedWith ConclusionSuccess)
        [ step "Set up job" 1 $ CompletedWith ConclusionSuccess
        , step "Check out the sources" 2 $ CompletedWith ConclusionSuccess
        , step "Build" 5 $ CompletedWith ConclusionSuccess
        , step "Run the tests" 6 $ CompletedWith ConclusionSuccess
        , step "Upload the report" 7 $ CompletedWith ConclusionSuccess
        ]


-- | The gate job @Build (fast)@, which picks the shards.
gate :: Job
gate =
    job
        100000000200
        "Build (fast)"
        (CompletedWith ConclusionSuccess)
        [step "Pick the shards" 2 $ CompletedWith ConclusionSuccess]


-- | The hosted job @check@.
hostedCheck :: Job
hostedCheck = job 100000000204 "check" passed [step "Run the checks" 3 passed]


-- | A base branch run's job of the shard's name, at the progress.
baseJob :: CheckRunProgress -> Job
baseJob progress = job 100000000301 "Build (fast, p0:2)" progress [step "Run the tests" 6 progress]


-- | The base branch's three completed runs, newest first.
baseRuns :: [WorkflowRun]
baseRuns =
    [ workflowRun 10000000300 1 "main" (CompletedWith ConclusionSuccess)
    , workflowRun 10000000290 1 "main" (CompletedWith ConclusionSuccess)
    , workflowRun 10000000280 1 "main" (CompletedWith ConclusionFailure)
    ]


-- | The failed shard's log: 45 timestamped lines, a line with a tab and
-- a carriage return among the test output (echoed, so the tab stays and
-- the return folds), the exit-code line at 30, then cleanup.
failedLog :: JobLog
failedLog =
    JobLog
        { lines =
            [logLine second ("line " <> T.pack (show second)) | second <- [1 .. 20 :: Int]]
                <> [logLine 21 "colou\rr\tx"]
                <> [logLine second ("test " <> T.pack (show second)) | second <- [22 .. 29 :: Int]]
                <> [logLine 340 "##[error]Process completed with exit code 3."]
                <> [logLine second "cleanup" | second <- [341 .. 355 :: Int]]
        }


-- | A check's details page as the builder spells it.
detailsUrl :: Text -> Text
detailsUrl name = "https://github.test/example-org/example-repo/actions/runs/10000000200/job/" <> name
