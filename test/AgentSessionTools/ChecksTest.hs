{- | The @checks@ commands on the fakes, through their public surface
alone (the pure decisions are "AgentSessionTools.Checks.DecisionsTest",
inside the fence). The world holds pull request 7's head with the six
contexts of the checks reply fixture as held checks (three required
check runs: passed, failed, in progress; an optional skipped one; an
app's check with no job; a required status context), the failed matrix
job, its log, its run at attempt 1, the run's four jobs (the job that
picks the matrix, the failed matrix job, the matrix job that passed the
step, a job a GitHub-hosted runner took), and the base branch's three
completed runs with their job lists; the profile's @recent-runs@ is 2
and its one setup pattern names a checkout step. Cases: the status
report and its golden, 'checksStatusExit' by one world per clause and
per clause order, the classify report and its golden, the state file
written and its golden, a classification replaced, every error through
its exit function and the failure paths through the commands, the rerun
on the fake with the attempt raised (the record written before the
poll, proved by the record failing before any poll), the attempt held
still (six polls summing to 30 s, no sleep), the dry run through the
interpreter that posts nothing, a duplicated name resolved by the saved
classification, the request counts against the fakes' calls and the
operation constants, the exit lists tied both ways, the help's state
file tied to the path rule, and the text forms.

Coverage gaps: the live integration half of the rerun post (a real 201
and the attempt moving on GitHub) has no case here; the parity case in
"AgentSessionTools.GitHub.EffectsTest" is the post's receipt, and the
first real rerun's read-back the integration's. The checks state's
codec is 'AgentSessionTools.State.recordCodec', whose bug trap no test
reaches (the gap is written in "AgentSessionTools.GateTest"). The
run-reads lookup in @classify@ traps a run id the targets did not name
with a pure @error@; the map is built from the targets' own run ids, so
no world reaches it.
-}
module AgentSessionTools.ChecksTest
    ( tests
    ) where

import Control.Monad (forM_)
import Data.Aeson (Value)
import Data.List (nub, sort)
import Data.Text (Text)
import Data.Time (NominalDiffTime, UTCTime)
import Effectful (Eff, runPureEff)
import Effectful.State.Static.Local (State)
import System.FilePath ((</>))
import Test.Tasty (TestTree, localOption, mkTimeout, testGroup)
import Test.Tasty.HUnit (assertBool, assertEqual, assertFailure, testCase, (@?=))

import Data.Aeson qualified as Aeson
import Data.ByteString.Lazy qualified as LBS
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertNotContains, assertRight, assertVerdictAscii)
import AgentSessionTools.Build
    ( branch
    , challenged
    , checkRun
    , codedError
    , fullSha
    , job
    , jobInRun
    , jobRef
    , logLine
    , rejectedWrite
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
    , RerunError (..)
    , RerunRefusal (..)
    , StatusCommandError (..)
    , classifyErrorExit
    , rerunErrorExit
    , rerunRefusalExit
    , statusCommandErrorExit
    )
import AgentSessionTools.Checks.State
    ( ChecksState (..)
    , RerunRecord (..)
    , SavedClassification (..)
    , checksStateCodec
    , checksStateFile
    )
import AgentSessionTools.Checks.Types
    ( CheckScope (..)
    , CheckVerdict (..)
    , ChecksClassifyReport (..)
    , ChecksRerunReport (..)
    , ChecksStatusReport (..)
    , Classified (..)
    , FailingStep (..)
    , MissingEvidence (..)
    , RedClass (..)
    , WriteMode (..)
    , checksClassifyExit
    , checksRerunExit
    , checksStatusExit
    )
import AgentSessionTools.Cli.Checks
    ( checksStateFileHelp
    , checksStatusExitHelp
    , checksStatusRequests
    , classifyExitHelp
    , classifyRequests
    , rerunExitHelp
    , rerunRequests
    , rerunRequestsAtMost
    )
import AgentSessionTools.Clock (Clock)
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake
    ( FakeCall (..)
    , ListedWorkflowRunsData (..)
    , RerunReply (..)
    , World (..)
    , emptyWorld
    , groupTimeout
    , isGitHubCall
    , runClockFake
    , runFake
    , runFilesFake
    , runLogCollect
    )
import AgentSessionTools.Files (FileProblem (..), Files)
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
import AgentSessionTools.GitHub.Effect.Activity (Activity, getChecksRequests)
import AgentSessionTools.GitHub.Effect.Pulls (pullPath)
import AgentSessionTools.GitHub.Effect.RunWrites (jobRerunPath, runRunWritesDryRun)
import AgentSessionTools.GitHub.Effect.Runs
    ( Runs
    , getJobLogRequests
    , getJobRequests
    , getRunRequests
    , listRunJobsRequests
    , listWorkflowRunsRequests
    )
import AgentSessionTools.GitHub.Failure
    ( ApiFailure (..)
    , Challenge (..)
    , RejectedCode (..)
    , RejectedError (..)
    , RejectedWrite
    )
import AgentSessionTools.GitHub.Fake (runActivityFake, runRunWritesFake, runRunsFake)
import AgentSessionTools.GitHub.Pull (PullState (..))
import AgentSessionTools.GitHub.Runs (Job (..), JobLog (..), Runner (..), WorkflowRun)
import AgentSessionTools.GitHub.Types
    ( MergeStateStatus (..)
    , MergeableState (..)
    , NonZeroExit
    , PullNumber (..)
    , Readiness (..)
    , Url (..)
    , parseNonZeroExit
    )
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.HelpText (programCommands)
import AgentSessionTools.Log (Log)
import AgentSessionTools.Profile (Pattern, ProfileName (..), RecentRuns (..), parsePattern)
import AgentSessionTools.Render (renderChecksClassify, renderChecksRerun, renderChecksStatus)
import AgentSessionTools.State (StateDir (..), StateFailure (..), StateProblem (..), decodeStateFile)


-- | The checks. The rerun group runs under 'groupTimeout', so a poll
-- that never reaches its bound fails instead of hanging the suite.
tests :: TestTree
tests =
    testGroup
        "Checks"
        [ testGroup "status" statusTests
        , testGroup "classify" classifyTests
        , localOption (mkTimeout groupTimeout) $ testGroup "rerun" rerunTests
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
    , testCase "the exit by one world per clause and per clause order: red, conflicting, pending, green, empty" $ do
        mapM_
            ( \(name, held, expected) -> do
                report <- assertRight $ status held RequiredOnly
                assertEqual name (exitCode expected) $ exitCode $ checksStatusExit report
            )
            clauseWorlds
        sort (nub [exitCode exit | (_, _, exit) <- clauseWorlds]) @?= sort (map (exitCode . fst) checksStatusExitHelp)
    , testCase "a red optional check under --all leaves the exit 0; its row is followed by its classify next line" $ do
        let redOptional = checkRun "lint (optional)" Optional failed (Just $ jobRef 100000000221 10000000220 1)
            held = worldWith $ checksOf [green, redOptional]
        report <- assertRight $ status held EveryCheck
        exitCode (checksStatusExit report) @?= exitCode Done
        T.lines (renderChecksStatus (Just $ ProfileName "example") (PullNumber 7) report)
            @?= [ "OK: 1 required check passes"
                , "pass  check  " <> detailsUrl "check"
                , "optional:"
                , "fail  lint (optional)  " <> detailsUrl "lint (optional)"
                , "next: agent-session-tools --profile 'example' checks classify 7 'lint (optional)'"
                ]
    , testCase "a red optional check with no job behind it (an app's check) under --all gets no classify next line" $ do
        let redApp = checkRun "code-scan" Optional failed Nothing
        report <- assertRight $ status (worldWith $ checksOf [green, redApp]) EveryCheck
        exitCode (checksStatusExit report) @?= exitCode Done
        T.lines (renderChecksStatus Nothing (PullNumber 7) report)
            @?= [ "OK: 1 required check passes"
                , "pass  check  " <> detailsUrl "check"
                , "optional:"
                , "fail  code-scan  " <> detailsUrl "code-scan"
                ]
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
    , testCase "the next line of a pending head names watch N --wait, the command that waits for the change" $ do
        assertBool "watch is a command of the program" $ "watch" `elem` concat programCommands
        report <- assertRight $ status (worldWith $ checksOf [green, pending]) RequiredOnly
        assertContains "next: agent-session-tools watch 7 --wait\n" $
            renderChecksStatus Nothing (PullNumber 7) report
    , testCase "the help's state file is the path rule's: checks/<pr>.json under the state dir" $ do
        checksStateFile (StateDir "/s") (PullNumber 7) @?= "/s/checks/7.json"
        let relative = T.unpack $ T.replace "<pr>" "7" $ T.pack checksStateFileHelp
        "/s" </> relative @?= checksStateFile (StateDir "/s") (PullNumber 7)
    ]


-- | @checks classify@.
classifyTests :: [TestTree]
classifyTests =
    [ testCase "the report: the matrix job classified Flaky with its evidence; its golden; the state, its golden" $ do
        let (result, after, calls, waits) = classifyOn world $ classifyInput Nothing (utc 9 0)
        report <- assertRight result
        report.headSha @?= fullSha "a"
        report.noJobBehind @?= []
        classified <- one report.classified
        classified.job @?= jobRef 100000000201 10000000200 1
        classified.jobName @?= JobName "Build (fast, p0:2)"
        classified.failingStep @?= Just FailingStep {step = StepName "Run the tests", exitCode = parse3}
        fmap length classified.logTail @?= Just 30
        fmap last classified.logTail @?= Just (logLine 340 "##[error]Process completed with exit code 3.")
        (classified.onBaseBranch, classified.siblingsPassed, classified.redClass) @?= ([Pass, Pass], True, Flaky)
        exitCode (checksClassifyExit report) @?= exitCode Done
        waits @?= []
        assertGolden "checks-classify.json" report
        state <- stateOn after
        map (.at) state.classifications @?= [utc 9 0]
        map (.evidence) state.classifications @?= [classified]
        state.reruns @?= []
        stateFileOn after >>= assertGolden "checks-state.json"
        calls
            @?= [ GotChecks $ PullNumber 7
                , GotRun $ RunId 10000000200
                , ListedRunJobs $ RunId 10000000200
                , ListedWorkflowRuns ListedWorkflowRunsData {workflowId = WorkflowId 4000001, branch = branch "main"}
                , ListedRunJobs $ RunId 10000000300
                , ListedRunJobs $ RunId 10000000290
                , GotJob $ JobId 100000000201
                , GotJobLog $ JobId 100000000201
                ]
    , testCase "the request count is the constants' sum: the rollup, 2 per red job, 3 plus recent-runs per run" $ do
        let (_, _, calls, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
            expected = getChecksRequests + perRedJob + perRun
        length (filter isGitHubCall calls) @?= expected
        expected @?= 8
    , testCase "two red matrix jobs of one run: the run, its jobs and the base are read once, both saved in order" $ do
        let (result, after, calls, _) = classifyOn twoRedShards $ classifyInput Nothing (utc 9 0)
        fmap (map (.jobName) . (.classified)) result
            @?= Right [JobName "Build (fast, p0:2)", JobName "Build (fast, p1:2)"]
        filter (== GotRun (RunId 10000000200)) calls @?= [GotRun $ RunId 10000000200]
        filter (== ListedRunJobs (RunId 10000000200)) calls @?= [ListedRunJobs $ RunId 10000000200]
        length (filter isGitHubCall calls) @?= getChecksRequests + 2 * perRedJob + perRun
        -- The state file holds the two in the order they were classified.
        state <- stateOn after
        map (.evidence.jobName) state.classifications @?= [JobName "Build (fast, p0:2)", JobName "Build (fast, p1:2)"]
    , testCase "a state file of a version this tool does not write is refused by name, through the checks codec" $
        decodeStateFile checksStateCodec "{\"version\":2,\"classifications\":[],\"reruns\":[]}"
            @?= Left (StateUnknownVersion 2)
    , testCase "the base decides: the newest same-named job failed is BaseRed; both read runs skipped is Undecided" $ do
        let failedBase = worldWithBase [baseJob failed] [baseJob passed]
            (baseRed, _, _, _) = classifyOn failedBase $ classifyInput Nothing (utc 9 0)
        fmap (map (.redClass) . (.classified)) baseRed @?= Right [BaseRed]
        let skippedBase = worldWithBase [baseJob skipped'] [baseJob skipped']
            (skipped, _, _, _) = classifyOn skippedBase $ classifyInput Nothing (utc 9 0)
        fmap (map (.redClass) . (.classified)) skipped @?= Right [Undecided NoBaseBranchRuns]
    , testCase "a second classify replaces the entry of the same run id and job name; a named job alone" $ do
        let (_, after, _, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
            (again, after', _, _) = classifyOn after $ classifyInput (Just $ JobName "Build (fast, p0:2)") (utc 9 5)
        fmap (length . (.classified)) again @?= Right 1
        state <- stateOn after'
        map (.at) state.classifications @?= [utc 9 5]
    , testCase "a classify with nothing red writes no state file (a write that changes nothing is not a write)" $ do
        let (result, after, _, _) = classifyOn (worldWith allGreen) $ classifyInput Nothing (utc 9 0)
        fmap (.classified) result @?= Right []
        Map.lookup stateFile after.disk @?= Nothing
    , testCase "a job not on the rollup, one that is not red, and a red check with no job behind it: usage errors" $ do
        let errorOf input' = let (result, _, _, _) = classifyOn redContextWorld input' in result
        errorOf (classifyInput (Just $ JobName "nope") (utc 9 0)) @?= Left (ClassifyJobNotOnRollup $ JobName "nope")
        errorOf (classifyInput (Just $ JobName "check") (utc 9 0)) @?= Left (ClassifyJobNotRed $ CheckName "check")
        errorOf (classifyInput (Just $ JobName "external-gate") (utc 9 0))
            @?= Left (ClassifyNoJobBehind $ CheckName "external-gate")
        let (unnamed, _, _, _) = classifyOn redContextWorld $ classifyInput Nothing (utc 9 0)
        fmap (.noJobBehind) unnamed @?= Right [CheckName "external-gate"]
    , testCase "a blocked GitHub fails the read as ClassifyReadFailed; a state file the disk refuses is unusable" $ do
        let (blocked, _, calls, _) = classifyOn world {blockedBy = Just challenged} $ classifyInput Nothing (utc 9 0)
        blocked @?= Left (ClassifyReadFailed challenged)
        calls @?= [GotChecks $ PullNumber 7]
        let refused = world {readRefused = \path -> if path == stateFile then Just NoPermission else Nothing}
            (unusable, after, refusedCalls, _) = classifyOn refused $ classifyInput Nothing (utc 9 0)
        unusable @?= Left (ClassifyStateUnusable $ StateFailure stateFile $ StateUnreadable NoPermission)
        Map.lookup stateFile after.disk @?= Nothing
        -- The state is read right after the rollup, so a refused file costs one request, not the run's.
        refusedCalls @?= [GotChecks $ PullNumber 7]
    , testCase "every ClassifyError through classifyErrorExit: a read by its failure, the state 6, a wrong name 2" $
        mapM_
            ( \(failure, expected) ->
                assertEqual (show failure) (exitCode expected) $ exitCode $ classifyErrorExit failure
            )
            -- One row per constructor, in the sum's order.
            [ (ClassifyReadFailed challenged, Unreachable)
            , (ClassifyReadFailed $ NotFound $ pullPath repository $ PullNumber 8, UsageError)
            , (ClassifyStateUnusable unwritable, Unreachable)
            , (ClassifyJobNotOnRollup $ JobName "x", UsageError)
            , (ClassifyJobNotRed $ CheckName "x", UsageError)
            , (ClassifyNoJobBehind $ CheckName "x", UsageError)
            ]
    , testCase "the request count on a head with nothing red is classifyRequests: the rollup alone" $ do
        let (_, _, calls, _) = classifyOn (worldWith allGreen) $ classifyInput Nothing (utc 9 0)
        length (filter isGitHubCall calls) @?= classifyRequests
    , testCase "the exits classify produces are exactly its help's list" $ do
        let (result, _, _, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
        report <- assertRight result
        [exitCode $ checksClassifyExit report] @?= map (exitCode . fst) classifyExitHelp
    ]
  where
    -- The requests one red job adds (its job and its log), and the
    -- requests one distinct run adds on the main world (the run, its four
    -- jobs, the base's runs and the two base runs' job lists).
    perRedJob = getJobRequests + getJobLogRequests
    perRun = getRunRequests + listRunJobsRequests 4 + listWorkflowRunsRequests + 2 * listRunJobsRequests 1
    -- The main world's head with the status context failed: the matrix
    -- job's run and the base's runs are still held, so it classifies.
    redContextWorld = world {activity = Map.fromList [((repository, PullNumber 7), redContext)]}
    redContext = checksOf $ checkList <> [statusContext "external-gate" Required StatusFailure]
    allGreen = checksOf [green]
    -- The main world with the second matrix job red too, with its own
    -- log: two red jobs of one run.
    twoRedShards =
        world
            { activity =
                Map.fromList
                    [
                        ( (repository, PullNumber 7)
                        , checksOf $ checkList <> [secondRed]
                        )
                    ]
            , jobs = Map.insert (repository, JobId 100000000202) failedSecondShard world.jobs
            , jobLogs = Map.insert (repository, JobId 100000000202) failedLog world.jobLogs
            }
    failedSecondShard = job 100000000202 "Build (fast, p1:2)" (CompletedWith ConclusionFailure) failedShard.steps
    secondRed = checkRun "Build (fast, p1:2)" Required failed (Just $ jobRef 100000000202 10000000200 1)


-- | @checks rerun@.
rerunTests :: [TestTree]
rerunTests =
    [ testCase "after classify, the rerun posts, records before the poll, sees the move at the first poll; golden" $ do
        let (classified, after, _, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
        _ <- assertRight classified
        let (result, after', calls, waits) = rerunOn after $ rerunInput Post
        report <- assertRight result >>= assertRight
        (report.jobName, report.mode) @?= (JobName "Build (fast, p0:2)", Post)
        report.request @?= jobRerunPath repository (JobId 100000000201)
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
            (result, after', calls, waits) = rerunOn after {rerunReply = HoldsAttempt} $ rerunInput Post
        report <- assertRight result >>= assertRight
        report.attemptAfter @?= Nothing
        exitCode (checksRerunExit report) @?= exitCode ReadBackDiffers
        length waits @?= rerunRequestsAtMost - rerunRequests + 1
        waits @?= replicate 6 5
        sum waits @?= 30
        length (filter (== GotRun (RunId 10000000200)) calls) @?= 7
        length (filter isGitHubCall calls) @?= rerunRequestsAtMost
        state <- stateOn after'
        length state.reruns @?= 1
    , testCase "the record is written before the poll: a record the disk refuses ends the run with no poll, exit 5" $ do
        let (_, after, _, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
            refused = after {writeRefused = \path -> if path == stateFile then Just NoPermission else Nothing}
            (result, _, calls, waits) = rerunOn refused $ rerunInput Post
        result @?= Left (RerunRecordUnwritten $ StateFailure stateFile $ StateUnwritable NoPermission)
        exitCode (rerunErrorExit $ RerunRecordUnwritten $ StateFailure stateFile $ StateUnwritable NoPermission)
            @?= exitCode ReadBackDiffers
        waits @?= []
        calls @?= [GotChecks $ PullNumber 7, GotRun $ RunId 10000000200, PostedRerun $ JobId 100000000201]
    , testCase "a poll read that fails after the post ends the run as RerunReadFailed with the rerun recorded" $ do
        let (_, after, _, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
            (result, after', calls, waits) = rerunOn after {rerunReply = LosesRun} $ rerunInput Post
        case result of
            Left (RerunReadFailed (NotFound _)) -> pure ()
            other -> assertFailure $ "expected the poll's read to fail as NotFound, got " <> show other
        waits @?= [5]
        calls
            @?= [ GotChecks $ PullNumber 7
                , GotRun $ RunId 10000000200
                , PostedRerun $ JobId 100000000201
                , GotRun $ RunId 10000000200
                ]
        state <- stateOn after'
        length state.reruns @?= 1
    , testCase
        ( "a post GitHub refuses, a 403 with GitHub's words or a 422 typed Rejected, is RerunPostFailed, exit 3,"
            <> " nothing recorded, no poll"
        )
        $ do
            let (_, after, _, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
                -- The post alone fails, as GitHub's 403 with its words would make it.
                refusing = after {failOn = \call -> if call == posted then Just challenged else Nothing}
                posted = PostedRerun $ JobId 100000000201
                (result, after', calls, waits) = rerunOn refusing $ rerunInput Post
            result @?= Left (RerunPostFailed challenged)
            exitCode (rerunErrorExit $ RerunPostFailed challenged) @?= exitCode Refused
            waits @?= []
            calls @?= [GotChecks $ PullNumber 7, GotRun $ RunId 10000000200, PostedRerun $ JobId 100000000201]
            state <- stateOn after'
            state.reruns @?= []
            -- GitHub's 422 on the post, now typed as Rejected: the same path, exit 3, nothing recorded.
            let rejecting = after {failOn = \call -> if call == posted then Just (Rejected rejectedRerun) else Nothing}
                (rejected, afterRejected, rejectedCalls, _) = rerunOn rejecting $ rerunInput Post
            rejected @?= Left (RerunPostFailed $ Rejected rejectedRerun)
            exitCode (rerunErrorExit $ RerunPostFailed $ Rejected rejectedRerun) @?= exitCode Refused
            rejectedCalls @?= calls
            stateOn afterRejected >>= \kept -> kept.reruns @?= []
    , testCase "every RerunError through rerunErrorExit: a post GitHub refused is 3, a record unwritten after it 5"
        $ mapM_
            (\(failure, expected) -> assertEqual (show failure) (exitCode expected) $ exitCode $ rerunErrorExit failure)
        $ [ (RerunReadFailed challenged, Unreachable)
          , (RerunReadFailed $ NotFound $ pullPath repository $ PullNumber 8, UsageError)
          , (RerunPostFailed challenged, Refused)
          ]
            -- A post refused in any reply, with words or without, is 3.
            <> [ (RerunPostFailed $ Challenged Challenge {how, said}, Refused)
               | how <- [minBound .. maxBound]
               , said <- [Nothing, Just "Bad credentials"]
               ]
            <> [ (RerunPostFailed $ Rejected rejectedRerun, Refused)
               , (RerunPostFailed $ ServerError 502, Unreachable)
               , (RerunStateUnusable unwritable, Unreachable)
               , (RerunRecordUnwritten unwritable, ReadBackDiffers)
               , (RerunJobNotOnRollup $ JobName "x", UsageError)
               , (RerunNoJobBehind $ CheckName "x", UsageError)
               ]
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
    , testCase "a job name with two rollup entries: the entry whose run carries the saved classification is rerun" $ do
        let (_, after, _, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
            twoEntries =
                after
                    { activity = Map.fromList [((repository, PullNumber 7), checksOf $ laterEntry : checkList)]
                    , runs = Map.insert (repository, RunId 10000000900) (workflowRun 10000000900 1 failed) after.runs
                    }
            (result, _, calls, _) = rerunOn twoEntries $ rerunInput Post
        report <- assertRight result >>= assertRight
        report.job @?= jobRef 100000000201 10000000200 1
        filter (== PostedRerun (JobId 100000000201)) calls @?= [PostedRerun $ JobId 100000000201]
        let (none, _, _, _) = rerunOn twoEntries {disk = Map.empty} $ rerunInput Post
        none @?= Right (Left $ NotClassified $ JobName "Build (fast, p0:2)")
    , testCase
        ( "two entries of one name classified in one call: the rerun takes the first in rollup order; after a"
            <> " re-classify, the second rerun reaches the other run, whose rerun is not recorded"
        )
        $ do
            let (both, after, _, _) = classifyOn twoRuns $ classifyInput (Just $ JobName "Build (fast, p0:2)") (utc 9 0)
            fmap (map (.job) . (.classified)) both
                @?= Right [jobRef 100000000201 10000000200 1, jobRef 100000000901 10000000900 1]
            let (first, after', _, _) = rerunOn after $ rerunInput Post
            firstReport <- assertRight first >>= assertRight
            firstReport.job @?= jobRef 100000000201 10000000200 1
            let (_, after'', _, _) = classifyOn after' $ classifyInput (Just $ JobName "Build (fast, p0:2)") (utc 9 5)
                (second, _, calls, _) = rerunOn after'' $ rerunInput Post
            secondReport <- assertRight second >>= assertRight
            secondReport.job @?= jobRef 100000000901 10000000900 1
            filter (== PostedRerun (JobId 100000000901)) calls @?= [PostedRerun $ JobId 100000000901]
    , testCase "a job not on the rollup is the call's error" $ do
        let (result, _, _, _) = rerunOn world $ rerunInputFor (JobName "nope") Post
        result @?= Left (RerunJobNotOnRollup $ JobName "nope")
        exitCode (rerunErrorExit $ RerunJobNotOnRollup $ JobName "nope") @?= exitCode UsageError
    , testCase "--dry-run: the pre-checks run, nothing is posted or recorded, the report names the request; 0" $ do
        let (_, after, _, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
            (result, after', calls, waits) = dryRunOn after $ rerunInput DryRun
        report <- assertRight result >>= assertRight
        (report.mode, report.attemptAfter) @?= (DryRun, Nothing)
        report.request @?= jobRerunPath repository (JobId 100000000201)
        exitCode (checksRerunExit report) @?= exitCode Done
        filter (== PostedRerun (JobId 100000000201)) calls @?= []
        waits @?= []
        state <- stateOn after'
        state.reruns @?= []
        let (fresh, _, _, _) = dryRunOn world $ rerunInput DryRun
        fresh @?= Right (Left $ NotClassified $ JobName "Build (fast, p0:2)")
    , testCase "the exits the rerun reports, refusals and errors produce are exactly its help's list" $ do
        let (_, after, _, _) = classifyOn world $ classifyInput Nothing (utc 9 0)
            (movedRun, _, _, _) = rerunOn after $ rerunInput Post
            (still, _, _, _) = rerunOn after {rerunReply = HoldsAttempt} $ rerunInput Post
        movedReport <- assertRight movedRun >>= assertRight
        stillReport <- assertRight still >>= assertRight
        let exits =
                [ checksRerunExit movedReport
                , checksRerunExit stillReport
                , rerunRefusalExit $ NotClassified $ JobName "x"
                , rerunErrorExit $ RerunPostFailed challenged
                , rerunErrorExit $ RerunRecordUnwritten unwritable
                ]
        sort (nub $ map exitCode exits) @?= sort (map (exitCode . fst) rerunExitHelp)
    ]
  where
    laterEntry = checkRun "Build (fast, p0:2)" Required failed (Just $ jobRef 100000000901 10000000900 1)
    -- The main world with a second run, 10000000900, carrying a failed
    -- job of the matrix job's name (job 100000000901) and a passing
    -- sibling, its rollup entry after the main run's.
    twoRuns =
        world
            { activity = Map.fromList [((repository, PullNumber 7), checksOf $ checkList <> [laterEntry])]
            , runs = Map.insert (repository, RunId 10000000900) (workflowRun 10000000900 1 failed) world.runs
            , jobs = Map.insert (repository, JobId 100000000901) laterFailed world.jobs
            , jobLogs = Map.insert (repository, JobId 100000000901) failedLog world.jobLogs
            , runJobs = Map.insert (repository, RunId 10000000900) [laterFailed, laterPassed] world.runJobs
            }
    laterFailed = jobInRun 10000000900 100000000901 "Build (fast, p0:2)" failed failedShard.steps
    laterPassed = jobInRun 10000000900 100000000902 "Build (fast, p1:2)" passed passedShard.steps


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
                , "next: agent-session-tools checks classify 7"
                ]
    , testCase
        ( "status: the verdict words per clause; next classify N after a red required check, git merge with the ref"
            <> " quoted on a conflict, watch N --wait while pending or empty, none when green"
        )
        $ do
            let render = renderChecksStatus (Just $ ProfileName "example") (PullNumber 7)
                rendered held = T.lines . render <$> assertRight held
            verdicts <- traverse (\(_, held, _) -> rendered $ status held RequiredOnly) clauseWorlds
            map (take 1) verdicts
                @?= [ ["FAIL: 1 of 4 required checks red"]
                    , ["FAIL: 1 of 1 required check red"]
                    , ["FAIL: CONFLICTING with base main, 1 required check"]
                    , ["FAIL: CONFLICTING with base main, 2 required checks"]
                    , ["FAIL: CONFLICTING with base main, 0 required checks"]
                    , ["WARN: 1 of 2 required checks pending"]
                    , ["WARN: no required check yet"]
                    , ["OK: 1 required check passes"]
                    , ["OK: 2 required checks pass or skip"]
                    ]
            map (filter (T.isPrefixOf "next:")) verdicts
                @?= [ ["next: agent-session-tools --profile 'example' checks classify 7"]
                    , ["next: agent-session-tools --profile 'example' checks classify 7"]
                    , ["next: git merge 'origin/main'"]
                    , ["next: git merge 'origin/main'"]
                    , ["next: git merge 'origin/main'"]
                    , ["next: agent-session-tools --profile 'example' watch 7 --wait"]
                    , ["next: agent-session-tools --profile 'example' watch 7 --wait"]
                    , []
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
                ChecksClassifyReport
                    { headSha = fullSha "a"
                    , classified = [classifiedWith (Undecided NoLog) [] Nothing]
                    , noJobBehind = [CheckName "external-gate"]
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
        let emptyLog =
                ChecksClassifyReport
                    { headSha = fullSha "a"
                    , classified = [classifiedWith Ours [] (Just [])]
                    , noJobBehind = []
                    }
        T.lines (renderChecksClassify emptyLog) !! 5 @?= "  log tail: empty"
    , testCase "classify: every class word and every bucket word reach the text, by enumeration" $ do
        forM_ classWords $ \(redClass, word) -> do
            let text =
                    renderChecksClassify
                        ChecksClassifyReport
                            { headSha = fullSha "a"
                            , classified = [classifiedWith redClass [minBound .. maxBound] Nothing]
                            , noJobBehind = []
                            }
            assertVerdictAscii text
            assertEqual (show redClass) ("Build (fast, p0:2)  " <> word <> "  -  attempt 1") $ T.lines text !! 1
            assertEqual (show redClass) "  base: pass fail cancel pending skipping" $ T.lines text !! 3
        sort (map (show . fst) classWords)
            @?= sort (map show everyClass)
    , testCase "rerun: one line for a moved attempt and for one held still; two for a dry run, the request second" $ do
        renderChecksRerun (moved Post $ Just $ RunAttempt 2)
            @?= "OK: rerun posted for Build (fast, p0:2) of run 10000000200; attempt 1 -> 2\n"
        renderChecksRerun (moved Post Nothing)
            @?= "FAIL: rerun posted for Build (fast, p0:2) of run 10000000200; attempt still 1 after 30 s\n"
        renderChecksRerun (moved DryRun Nothing)
            @?= "OK: dry run, nothing posted\n"
                <> "request: POST /repos/example-org/example-repo/actions/jobs/100000000201/rerun\n"
    ]
  where
    everyClass = [Stopped, RunnerFailed, Setup, BaseRed, Flaky, Ours] <> map Undecided [minBound .. maxBound]
    moved mode attemptAfter =
        ChecksRerunReport
            { job = jobRef 100000000201 10000000200 1
            , jobName = JobName "Build (fast, p0:2)"
            , mode
            , request = jobRerunPath repository (JobId 100000000201)
            , attemptBefore = RunAttempt 1
            , attemptAfter
            }
    classWords =
        [ (Stopped, "Stopped")
        , (RunnerFailed, "RunnerFailed")
        , (Setup, "Setup")
        , (BaseRed, "BaseRed")
        , (Flaky, "Flaky")
        , (Ours, "Ours")
        , (Undecided NoLog, "Undecided: no log")
        , (Undecided NoBaseBranchRuns, "Undecided: no base-branch run of the job")
        , (Undecided NoFailingStep, "Undecided: no failing step")
        ]


-- | A classification of the matrix job, taken by no machine, in the
-- class with the base's buckets and the log tail given: no failing step,
-- no sibling passed.
classifiedWith :: RedClass -> [Bucket] -> Maybe [Text] -> Classified
classifiedWith redClass onBaseBranch logTail =
    Classified
        { job = jobRef 100000000201 10000000200 1
        , jobName = JobName "Build (fast, p0:2)"
        , runner = Runner {name = Nothing, labels = ["example-large"]}
        , failingStep = Nothing
        , logTail
        , onBaseBranch
        , siblingsPassed = False
        , redClass
        }


-- | The status command on a world, for the scope.
status :: World -> CheckScope -> Either StatusCommandError ChecksStatusReport
status held scope =
    let (got, _, _) = runPureEff $ runFake held $ runActivityFake $ checksStatus $ statusInput scope in got


-- | What status reads: pull request 7 of the test repository.
statusInput :: CheckScope -> ChecksStatusInput
statusInput scope = ChecksStatusInput {repository, number = PullNumber 7, scope}


-- | What classify reads: pull request 7, the job named, two base runs,
-- the one setup pattern, the state file, the time given.
classifyInput :: Maybe JobName -> UTCTime -> ClassifyInput
classifyInput jobName startedAt =
    ClassifyInput
        { repository
        , number = PullNumber 7
        , jobName
        , recentRuns = RecentRuns 2
        , setupSteps = [setupPattern]
        , stateFile
        , startedAt
        }


-- | What rerun reads and posts: the failed matrix job of pull request
-- 7, in the mode, at 09:30.
rerunInput :: WriteMode -> RerunInput
rerunInput = rerunInputFor $ JobName "Build (fast, p0:2)"


-- | GitHub's 422 on the rerun post, as the classifier types it: one
-- error with its own message.
rejectedRerun :: RejectedWrite
rejectedRerun =
    rejectedWrite
        (jobRerunPath repository $ JobId 100000000201)
        422
        "Validation Failed"
        [(codedError CodeCustom) {message = Just "the run cannot be re-run"}]


-- | What rerun reads and posts, for the job named.
rerunInputFor :: JobName -> WriteMode -> RerunInput
rerunInputFor jobName mode =
    RerunInput {repository, number = PullNumber 7, jobName, mode, stateFile, startedAt = utc 9 30}


-- | The state file on the fake disk.
stateFile :: FilePath
stateFile = "/state/checks/7.json"


-- | A state file the disk would not write.
unwritable :: StateFailure
unwritable = StateFailure stateFile $ StateUnwritable NoPermission


-- | The one setup pattern: a step starting @Check out@.
setupPattern :: Pattern
setupPattern = either (error . T.unpack) id $ parsePattern "^Check out"


-- | What a run on the fakes yields: the result, the world after, the
-- calls and the waits.
type Ran a = (a, World, [FakeCall], [NominalDiffTime])


-- | Classify on a world.
classifyOn :: World -> ClassifyInput -> Ran (Either ClassifyError ChecksClassifyReport)
classifyOn held input = onFakes held $ classify input


-- | Rerun on a world through the fake run writes.
rerunOn :: World -> RerunInput -> Ran (Either RerunError (Either RerunRefusal ChecksRerunReport))
rerunOn held input = onFakes held $ runRunWritesFake $ rerun input


-- | Rerun on a world through the run writes that post nothing, the
-- interpreter @--dry-run@ installs.
dryRunOn :: World -> RerunInput -> Ran (Either RerunError (Either RerunRefusal ChecksRerunReport))
dryRunOn held input = onFakes held $ runRunWritesDryRun $ rerun input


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
-- matrix job with its log and run, the run's four jobs, and the base
-- branch's three completed runs with their job lists (the matrix job
-- passed in the two the profile reads, failed in the third).
world :: World
world = worldWithBase [baseJob passed] [baseJob passed]


-- | The main world with the base branch's two newest runs holding the
-- job lists given (the third, which the profile's two runs never
-- reach, holds a failed matrix job).
worldWithBase :: [Job] -> [Job] -> World
worldWithBase newestJobs secondJobs =
    (worldWith sixChecks)
        { jobs = Map.fromList [((repository, JobId 100000000201), failedShard)]
        , jobLogs = Map.fromList [((repository, JobId 100000000201), failedLog)]
        , runs = Map.fromList [((repository, RunId 10000000200), workflowRun 10000000200 1 failed)]
        , runJobs =
            Map.fromList
                [ ((repository, RunId 10000000200), [matrixPicker, failedShard, passedShard, hostedCheck])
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
        , mergeState = MergeUnknown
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
    [ green
    , redRequired
    , pending
    , checkRun "lint (optional)" Optional skipped' (Just $ jobRef 100000000221 10000000220 1)
    , appCheck
    ]


-- | The required check run @check@, passed, behind the hosted job.
green :: Check
green = checkRun "check" Required passed (Just $ jobRef 100000000204 10000000200 1)


-- | The required check run of the failed matrix job.
redRequired :: Check
redRequired = checkRun "Build (fast, p0:2)" Required failed (Just $ jobRef 100000000201 10000000200 1)


-- | The required check run @docs@, in progress.
pending :: Check
pending = checkRun "docs" Required (NotCompleted CheckInProgress) (Just $ jobRef 100000000211 10000000210 1)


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


-- | One world per clause of the status exit and per clause order, with
-- its name and the exit expected: the main world's red; a red required
-- check on a conflicting head (the red clause first); a conflicting
-- head with one green check, with a pending check beside a green one,
-- and with no required check (conflicting before pending and before
-- empty); a pending check beside a green one; no required check (the
-- app's optional check alone); one green check; a green check beside a
-- skipping required one.
clauseWorlds :: [(String, World, Exit)]
clauseWorlds =
    [ ("a red required check", world, SubjectFailed)
    , ("a red required check on a conflicting head", worldWith $ checksWith Conflicting [redRequired], SubjectFailed)
    , ("conflicting with every check green", worldWith $ checksWith Conflicting [green], SubjectFailed)
    , ("conflicting with a pending required check", worldWith $ checksWith Conflicting [green, pending], SubjectFailed)
    , ("conflicting with no required check", worldWith $ checksWith Conflicting [appCheck], SubjectFailed)
    , ("a pending required check", worldWith $ checksOf [green, pending], NotFinished)
    , ("no required check while unknown", worldWith $ checksOf [appCheck], NotFinished)
    , ("every check green while unknown", worldWith $ checksOf [green], Done)
    , ("a skipping required check beside a green one", worldWith $ checksOf [green, skippingRequired], Done)
    ]
  where
    skippingRequired = checkRun "docs" Required skipped' (Just $ jobRef 100000000211 10000000210 1)


-- | The failed matrix job @Build (fast, p0:2)@: set up, checked out,
-- built, then the tests failed, the rest skipped.
failedShard :: Job
failedShard =
    job
        100000000201
        "Build (fast, p0:2)"
        (CompletedWith ConclusionFailure)
        [ step "Set up job" $ CompletedWith ConclusionSuccess
        , step "Check out the sources" $ CompletedWith ConclusionSuccess
        , step "Build" $ CompletedWith ConclusionSuccess
        , step "Run the tests" $ CompletedWith ConclusionFailure
        , step "Upload the report" $ CompletedWith ConclusionSkipped
        ]


-- | The matrix job @Build (fast, p1:2)@, which passed every step.
passedShard :: Job
passedShard =
    job
        100000000202
        "Build (fast, p1:2)"
        (CompletedWith ConclusionSuccess)
        [ step "Set up job" $ CompletedWith ConclusionSuccess
        , step "Check out the sources" $ CompletedWith ConclusionSuccess
        , step "Build" $ CompletedWith ConclusionSuccess
        , step "Run the tests" $ CompletedWith ConclusionSuccess
        , step "Upload the report" $ CompletedWith ConclusionSuccess
        ]


-- | The job @Build (fast)@ that picks the matrix.
matrixPicker :: Job
matrixPicker =
    job
        100000000200
        "Build (fast)"
        (CompletedWith ConclusionSuccess)
        [step "Pick the matrix" $ CompletedWith ConclusionSuccess]


-- | The job @check@, which a GitHub-hosted runner took.
hostedCheck :: Job
hostedCheck = job 100000000204 "check" passed [step "Run the checks" passed]


-- | A base branch run's job of the matrix job's name, at the progress.
baseJob :: CheckRunProgress -> Job
baseJob progress = job 100000000301 "Build (fast, p0:2)" progress [step "Run the tests" progress]


-- | The base branch's three completed runs, newest first.
baseRuns :: [WorkflowRun]
baseRuns =
    [ workflowRun 10000000300 1 (CompletedWith ConclusionSuccess)
    , workflowRun 10000000290 1 (CompletedWith ConclusionSuccess)
    , workflowRun 10000000280 1 (CompletedWith ConclusionFailure)
    ]


-- | The failed matrix job's log: 45 timestamped lines, a line with a tab
-- and a carriage return among the test output (echoed, so the tab stays
-- and the return folds), the exit-code line at 30, then cleanup.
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
