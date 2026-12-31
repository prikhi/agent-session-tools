{- | @watch@ on the fakes, through its public surface alone (the pure
decisions are "AgentSessionTools.Watch.DecisionsTest", inside the fence).
The main world holds two pull requests polled once before (their state
files on the fake disk, the last poll at 08:00): pull request 7 with two
new comments (one long, one with an escape), a bot's comment edited
since it was reported, a human's edit, a bot's comment created before
the window and edited inside it, a human's old comment, an older one the
window cuts, an approval and two older reviews, a new thread and a reply
on a resolved one whose resolver is now named, a plain push of one
commit, a red required check, an optional red one and a conflict; pull
request 8 with a force push, a first required check, a first mergeable
value and a merge state behind its base. The later world adds pull
request 6 reopened, pull request 7 closed with its thread resolved and
pull request 8 merged, its mergeable value not computed.
Cases: the first poll's report and its golden, the state file and its
golden, the second poll reporting nothing, the later poll's report and
its golden, the behind item through a push and again (with @UNKNOWN@
and @CLEAN@ reads between) and from a version-1 file lacking its mark,
@UNKNOWN@ as nothing and never saved over a known value, the
wait on the fake clock (woken by an approval, and by the pull request
going behind its base; the bound with the held
items, exit 4, the waits' sum, the remainder; every item under @--wake
all@; nothing open ending the wait at once; a mixed set waiting on; a
standing red not waking, a second red and a head move waking; a read that
fails for a reason that may pass read again at the next poll, the held
items kept and the read logged, ending the wait with its failure only at
the bound, the first in number order, never as nothing open; a wake
beside a failed read, its news and its file at its last read; a lasting
failure after a passing one; the step timed from the end of the reads;
the search read again the same way, and ending the wait at once for a
lasting failure; a failure that will not pass, and a single poll,
ending at once), @--since@
widening the window and never narrowing it, a never-reported item
revealed after a poll, the saved start the whole second before the start
of the last poll that read the pull request, the request counts against the fakes' calls, the failures with
their exits and what is written, the exit list tied both ways, the
help's state file tied to the path rule, and the text form (the verdict
words per ending, the heading, every kind's line, the fold, the cut at
its boundary, the next lines: @pr update N@ after a behind item and a
@CONFLICTING@ one, @pr finish N@ after a merged item, under the profile
too, and the bound's).
-}
module AgentSessionTools.WatchTest
    ( tests
    ) where

import Data.Aeson (Object, Value)
import Data.ByteString (ByteString)
import Data.List (nub)
import Data.Time (NominalDiffTime, UTCTime (..), addUTCTime, fromGregorian)
import Effectful (Eff, runPureEff)
import Effectful.State.Static.Local (State)
import System.FilePath ((</>))
import Test.Tasty (TestTree, localOption, mkTimeout, testGroup)
import Test.Tasty.HUnit (assertEqual, assertFailure, testCase, (@?=))

import Data.Aeson qualified as Aeson
import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString.Lazy qualified as LBS
import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertLastLine, assertNotContains, assertRight, assertVerdictAscii)
import AgentSessionTools.Build
    ( branch
    , challenged
    , checkRun
    , closing
    , committed
    , conversationComment
    , editedComment
    , forcePushed
    , fullSha
    , jobRef
    , login
    , merging
    , pullActivity
    , reopening
    , repository
    , reviewNumbered
    , summary
    , thread
    , threadComment
    , utc
    )
import AgentSessionTools.Cli.Watch (watchExitHelp, watchRequests, watchStateFileHelp)
import AgentSessionTools.Clock (Clock)
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake
    ( FakeCall (..)
    , GotActivityData (..)
    , World (..)
    , emptyWorld
    , groupTimeout
    , isGitHubCall
    , runClockFake
    , runClockFakeStepping
    , runFake
    , runFilesFake
    , runLogCollect
    )
import AgentSessionTools.Files (FileProblem (..), Files)
import AgentSessionTools.GitHub.Activity
    ( Check (..)
    , Comment (..)
    , PullActivity (mergeState)
    , Requirement (..)
    , Review (..)
    , ReviewThread (..)
    , TimelineItem
    )
import AgentSessionTools.GitHub.Checks
    ( Bucket (..)
    , CheckConclusion (..)
    , CheckName (..)
    , CheckRunProgress (..)
    , CheckStatus (..)
    )
import AgentSessionTools.GitHub.Effect.Activity (Activity)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, pullPath)
import AgentSessionTools.GitHub.Failure (ApiFailure (..), TransportProblem (..))
import AgentSessionTools.GitHub.Fake (runActivityFake, runPullsFake)
import AgentSessionTools.GitHub.Pull (PullState (..))
import AgentSessionTools.GitHub.Types
    ( LineRef (..)
    , LineStanding (..)
    , MergeStateStatus (..)
    , MergeableState (..)
    , PullNumber (..)
    , ReviewState (..)
    , Seconds (..)
    , Sha
    , ThreadResolution (..)
    , Url (..)
    )
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Log (AfterFailedRead (..), Log, LogEvent (..), WaitReadFailedData (..), WaitedRead (..))
import AgentSessionTools.Profile (ProfileName (..))
import AgentSessionTools.Render (renderWatch)
import AgentSessionTools.State (StateDir (..), StateFailure (..), StateProblem (..), decodeStateFile, encodeStateFile)
import AgentSessionTools.Watch (WatchInput (..), watch)
import AgentSessionTools.Watch.State
    ( ReportedComment (..)
    , SeenCheck (..)
    , SeenThread (..)
    , WatchState (..)
    , watchStateCodec
    , watchStateFile
    )
import AgentSessionTools.Watch.Types
    ( ActivityUnreadData (..)
    , CheckSummary (..)
    , CommentNews (..)
    , HeadNews (..)
    , NewsEvent (..)
    , NewsItem (..)
    , PullNews (..)
    , Push (..)
    , ReviewNews (..)
    , WaitMode (..)
    , WaitSettings (..)
    , WakeRule (..)
    , WatchEnding (..)
    , WatchError (..)
    , WatchReport (..)
    , bodyCutLength
    , kindWord
    , watchErrorExit
    , watchExit
    )


-- | The checks. The whole group runs under 'groupTimeout', since every
-- case that runs the command may wait: a poll loop that never reaches
-- its bound fails instead of hanging the suite.
tests :: TestTree
tests =
    localOption (mkTimeout groupTimeout) $
        testGroup
            "Watch"
            [ testGroup "one poll" pollTests
            , testGroup "the wait" waitTests
            , testGroup "the set and the failures" setTests
            , testGroup "the text" textTests
            ]


-- | One poll of the main world, and of the later one.
pollTests :: [TestTree]
pollTests =
    [ testCase "the first poll: eight kinds across the two pull requests, in time order; its golden" $ do
        let (result, _, _, waits) = watchOn world $ input [7, 8] Nothing PollOnce
        report <- assertRight result
        report.since @?= utc 8 0
        report.ending @?= SinglePoll
        map (.number) report.pulls @?= [PullNumber 7, PullNumber 8]
        map kindsOf report.pulls
            @?= [ ["head", "edited", "edited", "comment", "comment", "review", "line", "line", "checks", "mergeable"]
                , ["head", "checks", "mergeable", "behind"]
                ]
        map (map (.at) . (.items)) report.pulls
            @?= [ [utc 8 20, utc 8 25, utc 8 35, utc 8 40, utc 8 42, utc 8 45, utc 8 50, utc 8 55, utc 9 0, utc 9 0]
                , [utc 9 0, utc 9 0, utc 9 0, utc 9 0]
                ]
        [base | PullNews {items} <- report.pulls, NewsItem {event = PullBehind base} <- items] @?= [branch "main"]
        exitCode (watchExit report) @?= exitCode Done
        waits @?= []
        assertGolden "watch.json" report
    , testCase "the plain push counts the commits after the seen head; the force push names its pusher, no count" $ do
        report <- assertRight $ resultOf $ watchOn world $ input [7, 8] Nothing PollOnce
        [move | PullNews {items} <- report.pulls, NewsItem {event = HeadMoved move} <- items]
            @?= [ HeadNews {from = fullSha "a", to = fullSha "b", push = PlainPush $ Just 1}
                , HeadNews {from = fullSha "c", to = fullSha "d", push = ForcedBy $ login "example-user"}
                ]
    , testCase "the checks summary: the required checks by bucket, the red and newly red named; an optional never" $ do
        report <- assertRight $ resultOf $ watchOn world $ input [7, 8] Nothing PollOnce
        [counted | PullNews {items} <- report.pulls, NewsItem {event = ChecksChanged counted} <- items]
            @?= [ CheckSummary {byBucket = Map.fromList [(Pass, 1), (Fail, 1)], red = [build], newlyRed = [build]}
                , CheckSummary {byBucket = Map.fromList [(Pass, 1)], red = [], newlyRed = []}
                ]
    , testCase "the state after the poll: the marks in the order first written, the baselines seen; its golden" $ do
        let (_, after, _, _) = watchOn world $ input [7, 8] Nothing PollOnce
        state <- stateOn after 7
        state.since @?= Just (justBefore $ utc 9 0)
        state.pullState @?= Just Open
        map (\mark -> (mark.url, mark.updatedAt)) state.comments
            @?= [ (botEdited.url, utc 8 35)
                , (humanEdited.url, utc 7 10)
                , (longComment.url, utc 8 42)
                , (newComment.url, utc 8 40)
                , (botLate.url, utc 8 25)
                ]
        state.reviews @?= map (.url) [oldCommented, approval]
        state.lineComments @?= [(NE.last oldThread.comments).url, (NE.head newThread.comments).url]
        map (.resolution) state.threads @?= [Resolved $ Just $ login "example-user", Unresolved]
        state.headSha @?= Just (fullSha "b")
        map (.name) state.checks @?= [CheckName "check", build]
        state.mergeable @?= Just Conflicting
        state.behindReportedHead @?= Nothing
        stateFileOn after 7 >>= assertGolden "watch-state.json"
        eight <- stateOn after 8
        (eight.headSha, eight.mergeable, eight.behindReportedHead)
            @?= (Just $ fullSha "d", Just Mergeable, Just $ fullSha "d")
        map (.name) eight.checks @?= [CheckName "check"]
        eightFile <- stateFileOn after 8
        assertEqual
            "the mark's stored form when set: the head's sha under behindReportedHead"
            (Just $ Aeson.toJSON $ fullSha "d")
            (case eightFile of Aeson.Object whole -> KeyMap.lookup "behindReportedHead" whole; _ -> Nothing)
    , testCase "a later poll of the same world reports nothing: the reported set holds; the file is rewritten" $ do
        let (_, after, _, _) = watchOn world $ input [7, 8] Nothing PollOnce
            (again, after', calls, _) = watchOnAt (utc 10 0) after $ input [7, 8] Nothing PollOnce
            sinceFirst = justBefore $ utc 9 0
        report <- assertRight again
        (report.pulls, report.since, report.ending) @?= ([], sinceFirst, SinglePoll)
        calls
            @?= [ GotActivity GotActivityData {pull = PullNumber 7, since = sinceFirst}
                , GotActivity GotActivityData {pull = PullNumber 8, since = sinceFirst}
                ]
        -- A quiet pull request's file still moves on to the later poll.
        state <- stateOn after' 7
        state.since @?= Just (justBefore $ utc 10 0)
    , testCase "the later poll: a thread resolved, a close, a merge, a reopening, with login and time; its golden" $ do
        report <- assertRight $ resultOf $ watchOn laterWorld $ input [6, 7, 8] Nothing PollOnce
        map (map (\item -> (item.at, kindWord item.event)) . (.items)) report.pulls
            @?= [[(utc 9 12, "reopened")], [(utc 9 0, "thread"), (utc 9 5, "closed")], [(utc 9 10, "merged")]]
        [by | PullNews {items} <- report.pulls, NewsItem {event = PullClosed by} <- items]
            @?= [login "example-reviewer"]
        [by | PullNews {items} <- report.pulls, NewsItem {event = PullMerged by} <- items] @?= [login "example-user"]
        [by | PullNews {items} <- report.pulls, NewsItem {event = PullReopened by} <- items] @?= [login "example-user"]
        assertGolden "watch-later-poll.json" report
    , testCase "behind, a push, behind again: each behind reported, the mark on its head; UNKNOWN and CLEAN never" $ do
        let behindOn sha = (pullActivity 9 Open (fullSha sha) Mergeable [] [] [] [] []) {mergeState = MergeBehind}
            settled sha value = (pullActivity 9 Open (fullSha sha) Mergeable [] [] [] [] []) {mergeState = value}
            scripted = [behindOn "e", settled "e" MergeUnknown, behindOn "e", settled "f" MergeClean, behindOn "f"]
            once held = watchOn held $ input [9] Nothing PollOnce
            (first, afterFirst, _, _) = once $ waitWorld scripted
            (second, afterSecond, _, _) = once afterFirst
            (third, afterThird, _, _) = once afterSecond
            (fourth, afterFourth, _, _) = once afterThird
            (fifth, afterFifth, _, _) = once afterFourth
            behindItems result = [base | PullNews {items} <- result.pulls, NewsItem {event = PullBehind base} <- items]
            reportKinds result = map kindsOf result.pulls
        reports <- traverse assertRight [first, second, third, fourth, fifth]
        map behindItems reports @?= [[branch "main"], [], [], [], [branch "main"]]
        map reportKinds (drop 1 reports) @?= [[], [], [["head"]], [["behind"]]]
        marks <-
            traverse (fmap (.behindReportedHead) . (`stateOn` 9)) [afterFirst, afterSecond, afterThird, afterFourth]
        marks @?= [Just $ fullSha "e", Just $ fullSha "e", Just $ fullSha "e", Just $ fullSha "e"]
        fifthState <- stateOn afterFifth 9
        fifthState.behindReportedHead @?= Just (fullSha "f")
    , testCase "a version-1 state file without behindReportedHead reads as no behind reported: the item prints" $ do
        whole <- assertRight (Aeson.eitherDecodeStrict (stateBytesOf $ settledState Open "d") :: Either String Object)
        (KeyMap.lookup "version" whole, KeyMap.member "behindReportedHead" whole) @?= (Just $ Aeson.Number 1, True)
        let lacking = Aeson.encode $ KeyMap.delete "behindReportedHead" whole
            held = world {disk = Map.insert (file 8) (LBS.toStrict lacking) world.disk}
        saved <- stateOn held 8
        saved.behindReportedHead @?= Nothing
        report <- assertRight $ resultOf $ watchOn held $ input [8] Nothing PollOnce
        [base | PullNews {items} <- report.pulls, NewsItem {event = PullBehind base} <- items] @?= [branch "main"]
    , testCase "UNKNOWN mergeable is nothing, and the seen known value stays" $ do
        let (_, after, _, _) = watchOn world $ input [7, 8] Nothing PollOnce
            notComputed = activity7Of newThread Open MergeableUnknown pushes7
            unknown = Map.insert (repository, PullNumber 7) notComputed after.activity
            (result, after', _, _) = watchOn after {activity = unknown} $ input [7] Nothing PollOnce
        report <- assertRight result
        report.pulls @?= []
        state <- stateOn after' 7
        state.mergeable @?= Just Conflicting
    ]
  where
    build = CheckName "build"


-- | The wait on the fake clock.
waitTests :: [TestTree]
waitTests =
    [ testCase "woken at the second poll by an approval under decisions: the held items, the poll's, one wait" $ do
        let (result, _, calls, waits) = watchOn (waitWorld [activity9Of [], approved]) $ input [9] Nothing decisions
        report <- assertRight result
        report.ending @?= Woke
        map kindsOf report.pulls @?= [["comment", "checks", "mergeable", "review"]]
        exitCode (watchExit report) @?= exitCode Done
        waits @?= [60]
        calls @?= replicate 2 (GotActivity GotActivityData {pull = PullNumber 9, since = firstWindowStart})
    , testCase "nothing wakes: the bound elapses with the held items, exit 4, the waits summing to the bound" $ do
        let (result, after, calls, waits) = watchOn (waitWorld [activity9Of []]) $ input [9] Nothing decisions
        report <- assertRight result
        report.ending @?= BoundElapsed (Seconds 180)
        map kindsOf report.pulls @?= [["comment", "checks", "mergeable"]]
        exitCode (watchExit report) @?= exitCode NotFinished
        waits @?= replicate 3 60
        sum waits @?= 180
        length (filter isGitHubCall calls) @?= 4
        state <- stateOn after 9
        state.since @?= Just (justBefore $ utc 9 3)
    , testCase "--bound replaces the profile's bound; the next call resumes from the saved state and holds nothing" $ do
        let bounded = WaitFor WaitSettings {bound = Just $ Seconds 120, wake = DecisionsOnly}
            (result, after, _, waits) = watchOn (waitWorld [activity9Of []]) $ input [9] Nothing bounded
        report <- assertRight result
        (report.ending, waits) @?= (BoundElapsed $ Seconds 120, [60, 60])
        let (again, _, _, waits') = watchOn after $ input [9] Nothing bounded
        reportAgain <- assertRight again
        (reportAgain.pulls, reportAgain.ending, waits') @?= ([], BoundElapsed $ Seconds 120, [60, 60])
    , testCase "a read that fails for the network is read again at the next poll: the held items kept, logged" $ do
        let failing = (waitWorld [activity9Of [], approved]) {callFailures = [Nothing, Just connectionRefused]}
            ((result, _, calls, waits), events) = watchLoggedOn failing $ input [9] Nothing decisions
        report <- assertRight result
        report.ending @?= Woke
        map kindsOf report.pulls @?= [["comment", "checks", "mergeable", "review"]]
        waits @?= [60, 60]
        calls @?= replicate 3 (GotActivity GotActivityData {pull = PullNumber 9, since = firstWindowStart})
        events
            @?= [failed9 connectionRefused ReadAgainAtNextPoll, StateWritten $ file 9]
    , testCase "a server error at every read: read again to the bound, then the wait ends with it, nothing written" $ do
        let failing = (waitWorld [activity9Of []]) {failOn = serverErrorOn isActivityRead}
            ((result, after, calls, waits), events) = watchLoggedOn failing $ input [9] Nothing decisions
            unread = ActivityUnread ActivityUnreadData {number = PullNumber 9, failure = ServerError 502}
        result @?= Left unread
        exitCode (watchErrorExit unread) @?= exitCode Unreachable
        waits @?= replicate 3 60
        length calls @?= 4
        events @?= replicate 3 (failed9 (ServerError 502) ReadAgainAtNextPoll)
        Map.lookup (file 9) after.disk @?= Nothing
    , testCase "two reads failing at the bound: the first in number order ends the wait, the other is logged" $ do
        let open8 = pullActivity 8 Open (fullSha "d") MergeableUnknown [] [] [] [] []
            both =
                (waitWorld [activity9Of []])
                    { activity = Map.fromList [((repository, PullNumber 8), open8)]
                    , failOn = serverErrorOn isActivityRead
                    }
            minute = WaitFor WaitSettings {bound = Just $ Seconds 60, wake = DecisionsOnly}
            ((result, _, _, waits), events) = watchLoggedOn both $ input [8, 9] Nothing minute
        result @?= Left (ActivityUnread ActivityUnreadData {number = PullNumber 8, failure = ServerError 502})
        waits @?= [60]
        events
            @?= [ failedOf 8 (ServerError 502) ReadAgainAtNextPoll
                , failed9 (ServerError 502) ReadAgainAtNextPoll
                , failed9 (ServerError 502) WaitEndedFirst
                ]
    , testCase "a lasting failure after a passing one in one poll: the run ends, the earlier one logged first" $ do
        let open8 = pullActivity 8 Open (fullSha "d") MergeableUnknown [] [] [] [] []
            mixed =
                (waitWorld [activity9Of []])
                    { activity = Map.fromList [((repository, PullNumber 8), open8)]
                    , callFailures = [Just connectionRefused, Just challenged]
                    }
            ((result, _, _, waits), events) = watchLoggedOn mixed $ input [8, 9] Nothing decisions
        result @?= Left (ActivityUnread ActivityUnreadData {number = PullNumber 9, failure = challenged})
        (waits, events) @?= ([], [failedOf 8 connectionRefused WaitEndedFirst])
    , testCase "the search read again waits what is left to the bound: a bound no multiple of the poll" $ do
        let failing = world {failOn = serverErrorOn (== ListedMyOpenPulls)}
            hundred = WaitFor WaitSettings {bound = Just $ Seconds 100, wake = DecisionsOnly}
            (result, _, calls, waits) = watchOn failing $ input [] Nothing hundred
        (result, waits, length calls) @?= (Left $ OpenPullsUnlisted $ ServerError 502, [60, 40], 3)
    , testCase "a search failing under --wait for a reason that will not pass ends the wait at once" $ do
        let refusedSearch = world {failOn = \call -> if call == ListedMyOpenPulls then Just challenged else Nothing}
            (result, _, calls, waits) = watchOn refusedSearch $ input [] Nothing decisions
        (result, waits, calls) @?= (Left $ OpenPullsUnlisted challenged, [], [ListedMyOpenPulls])
    , testCase "a failed read is never taken for a close: beside a merged pull request the wait runs to the bound" $ do
        let merged8 = pullActivity 8 Merged (fullSha "d") MergeableUnknown [] [] [] [] []
            mixed =
                emptyWorld
                    { activity = Map.fromList [((repository, PullNumber 8), merged8)]
                    , activityReads = Map.fromList [((repository, PullNumber 9), [activity9Of []])]
                    , disk = Map.fromList [(file 8, stateBytesOf $ settledState Merged "d")]
                    , -- The second call, pull request 9's first read, fails.
                      callFailures = [Nothing, Just connectionRefused]
                    }
            (result, _, _, waits) = watchOn mixed $ input [8, 9] Nothing decisions
        report <- assertRight result
        (report.ending, waits) @?= (BoundElapsed $ Seconds 180, replicate 3 60)
        map kindsOf report.pulls @?= [["comment", "checks", "mergeable"]]
    , testCase "woken while a read failed: its news reported, its failure logged, its file at its last read" $ do
        let commented8 = pullActivity 8 Open (fullSha "d") MergeableUnknown [newComment] [] [] [] []
            twoWorld =
                emptyWorld
                    { activityReads =
                        Map.fromList
                            [ ((repository, PullNumber 8), [commented8])
                            , ((repository, PullNumber 9), [activity9Of [], approved])
                            ]
                    }
            failingSecond = twoWorld {callFailures = [Nothing, Nothing, Just connectionRefused]}
            ((woken, after, _, waits), events) = watchLoggedOn failingSecond $ input [8, 9] Nothing decisions
        report <- assertRight woken
        (report.ending, waits) @?= (Woke, [60])
        map (\news -> (news.number, kindsOf news)) report.pulls
            @?= [(PullNumber 8, ["comment"]), (PullNumber 9, ["comment", "checks", "mergeable", "review"])]
        assertEqual
            "the failed read of 8 is logged once, the wait having ended before reading it again"
            [ WaitReadFailed
                WaitReadFailedData
                    { reading = PullActivityRead $ PullNumber 8
                    , failure = connectionRefused
                    , afterwards = WaitEndedFirst
                    }
            ]
            (filter isReadFailure events)
        saved8 <- stateOn after 8
        saved9 <- stateOn after 9
        (saved8.since, saved9.since) @?= (Just $ justBefore $ utc 9 0, Just $ justBefore $ utc 9 1)
        let readOf8 = GotActivity GotActivityData {pull = PullNumber 8, since = firstWindowStart}
            never8 = twoWorld {failOn = serverErrorOn (== readOf8)}
            (wokenAgain, afterAgain, _, _) = watchOn never8 $ input [8, 9] Nothing decisions
        reportAgain <- assertRight wokenAgain
        (reportAgain.ending, map (.number) reportAgain.pulls) @?= (Woke, [PullNumber 9])
        Map.lookup (file 8) afterAgain.disk @?= Nothing
    , testCase "the step is timed from the end of the poll's reads: a slow poll shortens the wait to the bound" $ do
        let short = WaitFor WaitSettings {bound = Just $ Seconds 100, wake = DecisionsOnly}
            -- Every read of the clock moves it on 30 s, so each poll's
            -- reads end 30 s after it starts.
            (result, _, _, waits) = watchSteppingOn 30 (waitWorld [activity9Of []]) $ input [9] Nothing short
        report <- assertRight result
        (report.ending, waits) @?= (BoundElapsed $ Seconds 100, [40])
    , testCase "a failure that will not pass ends the wait at once: a number GitHub does not have, no wait" $ do
        let (result, _, calls, waits) = watchOn world $ input [99] Nothing decisions
            notFound = NotFound $ pullPath repository $ PullNumber 99
        result @?= Left (ActivityUnread ActivityUnreadData {number = PullNumber 99, failure = notFound})
        (waits, calls) @?= ([], [GotActivity GotActivityData {pull = PullNumber 99, since = firstWindowStart}])
    , testCase "a single poll ends at once on a failure that may pass: no wait, no read again" $ do
        let failing = (waitWorld [activity9Of []]) {callFailures = [Just connectionRefused]}
            ((result, _, calls, waits), events) = watchLoggedOn failing $ input [9] Nothing PollOnce
        result @?= Left (ActivityUnread ActivityUnreadData {number = PullNumber 9, failure = NoReply ConnectionRefused})
        (waits, length calls, events) @?= ([], 1, [])
    , testCase "the search that fails for the network under --wait is read again after the poll interval" $ do
        let listed = [summary 9 "example-user" Open (utc 8 0)]
            searched =
                (waitWorld [activity9Of [], approved])
                    { mine = Map.fromList [(repository, listed)]
                    , callFailures = [Just connectionRefused]
                    }
            ((result, _, calls, waits), events) = watchLoggedOn searched $ input [] Nothing decisions
        report <- assertRight result
        report.ending @?= Woke
        waits @?= [60, 60]
        calls
            @?= [ListedMyOpenPulls, ListedMyOpenPulls]
                <> replicate 2 (GotActivity GotActivityData {pull = PullNumber 9, since = firstWindowStart})
        events
            @?= [ WaitReadFailed
                    WaitReadFailedData
                        { reading = OpenPullsSearch
                        , failure = connectionRefused
                        , afterwards = ReadAgainAtNextPoll
                        }
                , StateWritten $ file 9
                ]
    , testCase "a search that fails to the bound ends the wait with its failure: four searches, three waits" $ do
        let failing = world {failOn = serverErrorOn (== ListedMyOpenPulls)}
            (result, _, calls, waits) = watchOn failing $ input [] Nothing decisions
        (result, waits, calls)
            @?= (Left $ OpenPullsUnlisted $ ServerError 502, replicate 3 60, replicate 4 ListedMyOpenPulls)
    , testCase "--wake all ends the wait on the first poll's new comment: no wait" $ do
        let (result, _, _, waits) = watchOn (waitWorld [activity9Of []]) $ input [9] Nothing everyEvent
        report <- assertRight result
        (report.ending, waits) @?= (Woke, [])
    , testCase "a bound shorter than the poll interval still waits once, to the bound, where the report comes" $ do
        let short = WaitFor WaitSettings {bound = Just $ Seconds 30, wake = DecisionsOnly}
            (result, _, _, waits) = watchOn (waitWorld [activity9Of []]) $ input [9] Nothing short
        report <- assertRight result
        (report.ending, waits) @?= (BoundElapsed $ Seconds 30, [30])
    , testCase "a bound that is no multiple of the poll: the last wait is the remainder, the report at the bound" $ do
        let twenty = WaitFor WaitSettings {bound = Just $ Seconds 20, wake = DecisionsOnly}
            polling = (input [9] Nothing twenty) {pollSeconds = Seconds 15}
            (result, _, _, waits) = watchOn (waitWorld [activity9Of []]) polling
        report <- assertRight result
        (report.ending, waits) @?= (BoundElapsed $ Seconds 20, [15, 5])
    , testCase "an empty set under --wait ends after its one poll: nothing could wake it; exit 0, no wait" $ do
        let (result, _, calls, waits) = watchOn world $ input [] Nothing decisions
        report <- assertRight result
        (report.pulls, report.ending, waits, calls) @?= ([], NothingOpen, [], [ListedMyOpenPulls])
        exitCode (watchExit report) @?= exitCode Done
    , testCase "a set with no open pull request under --wait ends after its one poll: exit 0, no wait" $ do
        let (result, _, _, waits) = watchOn allClosedWorld $ input [7, 8] Nothing decisions
        report <- assertRight result
        (report.pulls, report.ending, waits) @?= ([], NothingOpen, [])
        exitCode (watchExit report) @?= exitCode Done
    , testCase "a mixed set keeps waiting: one open quiet pull request beside a merged one runs to the bound" $ do
        let merged8 = pullActivity 8 Merged (fullSha "d") MergeableUnknown [] [] [] [] []
            mixed =
                emptyWorld
                    { activityReads = Map.fromList [((repository, PullNumber 9), [activity9Of []])]
                    , activity = Map.fromList [((repository, PullNumber 8), merged8)]
                    , disk = Map.fromList [(file 8, stateBytesOf $ settledState Merged "d")]
                    }
            (result, _, _, waits) = watchOn mixed $ input [8, 9] Nothing decisions
        report <- assertRight result
        (report.ending, waits) @?= (BoundElapsed $ Seconds 180, replicate 3 60)
    , testCase "a standing red beside another check's change does not wake the wait: the bound, nothing newly red" $ do
        let attempt2 = Just $ jobRef 100000000204 10000000200 2
            pendingCheck = checkRun "check" Required (NotCompleted CheckInProgress) attempt2
            changed = polledWorld [activity7, activity7Checks [pendingCheck, redCheck, optionalRed]]
            (result, _, _, waits) = watchOn changed $ input [7] Nothing decisions
        report <- assertRight result
        (report.ending, waits) @?= (BoundElapsed $ Seconds 180, replicate 3 60)
        [counted.newlyRed | PullNews {items} <- report.pulls, NewsItem {event = ChecksChanged counted} <- items]
            @?= [[]]
    , testCase "a second red beside a standing one wakes the wait: the new name alone is newly red" $ do
        let attempt2 = Just $ jobRef 100000000204 10000000200 2
            checkRed = checkRun "check" Required (CompletedWith ConclusionFailure) attempt2
            reddened = polledWorld [activity7, activity7Checks [checkRed, redCheck, optionalRed]]
            (result, _, _, waits) = watchOn reddened $ input [7] Nothing decisions
        report <- assertRight result
        (report.ending, waits) @?= (Woke, [60])
        [counted.newlyRed | PullNews {items} <- report.pulls, NewsItem {event = ChecksChanged counted} <- items]
            @?= [[CheckName "check"]]
    , testCase
        ( "the pull request going behind its base wakes the wait under decisions, at the second poll (mergeable:"
            <> " the first poll's held item)"
        )
        $ do
            let quiet = pullActivity 9 Open (fullSha "e") Mergeable [] [] [] [] []
                behind = quiet {mergeState = MergeBehind}
                (result, _, _, waits) = watchOn (waitWorld [quiet, behind]) $ input [9] Nothing decisions
            report <- assertRight result
            (report.ending, waits, map kindsOf report.pulls) @?= (Woke, [60], [["mergeable", "behind"]])
    , testCase "the state and the held items carry across polls: a comment then its edit, each once" $ do
        let botComment updatedAt = editedComment 31 "example-bot[bot]" (utc 8 50) updatedAt "Summary."
            posted = activity9With [botComment $ utc 8 50]
            edited = activity9With [botComment $ utc 9 1]
            (result, _, _, waits) = watchOn (waitWorld [posted, edited]) $ input [9] Nothing decisions
        report <- assertRight result
        map kindsOf report.pulls @?= [["comment", "checks", "mergeable", "edited"]]
        waits @?= replicate 3 60
    , testCase "a head move with the same red on the new head: every red is newly red, so the wait wakes" $ do
        let moved = polledWorld [activity7, activity7At $ fullSha "c"]
            (result, _, _, waits) = watchOn moved $ input [7] Nothing decisions
        report <- assertRight result
        (report.ending, waits) @?= (Woke, [60])
        [counted.newlyRed | PullNews {items} <- report.pulls, NewsItem {event = ChecksChanged counted} <- items]
            @?= [[CheckName "build"]]
    , testCase "the held items and a later poll's merge in time order: a later poll's earlier item prints first" $ do
        let early = conversationComment 32 "example-user" (utc 8 40) "Earlier."
            late = conversationComment 33 "example-user" (utc 8 50) "Later."
            first = activity9With [late]
            approving = reviewNumbered 9 "example-reviewer" (utc 9 0) ReviewApproved "" (fullSha "e")
            second = activity9Of' [late, early] [approving]
        report <- assertRight $ resultOf $ watchOn (waitWorld [first, second]) $ input [9] Nothing decisions
        map (map (\item -> (item.at, kindWord item.event)) . (.items)) report.pulls
            @?= [
                    [ (utc 8 40, "comment")
                    , (utc 8 50, "comment")
                    , (utc 9 0, "checks")
                    , (utc 9 0, "mergeable")
                    , (utc 9 0, "review")
                    ]
                ]
        map (T.take 20) (drop 2 $ T.lines $ renderWatch Nothing [PullNumber 9] decisions report)
            @?= [ "2026-12-08T08:40:00Z"
                , "    Earlier."
                , "2026-12-08T08:50:00Z"
                , "    Later."
                , "2026-12-08T09:00:00Z"
                , "2026-12-08T09:00:00Z"
                , "2026-12-08T09:00:00Z"
                ]
    ]


-- | The set, the request counts and the failures.
setTests :: [TestTree]
setTests =
    [ testCase "two numbers: two activity reads at the saved windows, no search; watchRequests per pull request" $ do
        let (_, _, calls, _) = watchOn world $ input [7, 8] Nothing PollOnce
        calls
            @?= [ GotActivity GotActivityData {pull = PullNumber 7, since = utc 8 0}
                , GotActivity GotActivityData {pull = PullNumber 8, since = utc 8 0}
                ]
        length (filter isGitHubCall calls) @?= 2 * watchRequests
    , testCase "no number: the search, then one read per open pull request, the report in number order" $ do
        let listed = [summary 8 "example-user" Open (utc 8 0), summary 7 "example-user" Open (utc 8 0)]
            searched = world {mine = Map.fromList [(repository, listed)]}
            (result, _, calls, _) = watchOn searched $ input [] Nothing PollOnce
        report <- assertRight result
        map (.number) report.pulls @?= [PullNumber 7, PullNumber 8]
        calls
            @?= [ ListedMyOpenPulls
                , GotActivity GotActivityData {pull = PullNumber 7, since = utc 8 0}
                , GotActivity GotActivityData {pull = PullNumber 8, since = utc 8 0}
                ]
    , testCase "--since widens the window: the items never reported inside it print; the reported set still holds" $ do
        let (result, _, calls, _) = watchOn world $ input [7] (Just $ utc 7 0) PollOnce
        report <- assertRight result
        report.since @?= utc 7 0
        calls @?= [GotActivity GotActivityData {pull = PullNumber 7, since = utc 7 0}]
        map kindsOf report.pulls
            @?= [
                    [ "comment"
                    , "comment"
                    , "line"
                    , "comment"
                    , "review"
                    , "head"
                    , "edited"
                    , "comment"
                    , "comment"
                    , "review"
                    , "line"
                    , "line"
                    , "checks"
                    , "mergeable"
                    ]
                ]
        -- The human's edited comment was reported before: no second report under the wider window.
        [c.url | PullNews {items} <- report.pulls, NewsItem {event = CommentAdded c} <- items]
            @?= map (.url) [botLate, humanLate, olderComment, newComment, longComment]
    , testCase "--since later than the saved start leaves the window as saved: the flag only widens" $ do
        let (result, _, calls, _) = watchOn world $ input [7] (Just $ utc 8 30) PollOnce
        report <- assertRight result
        report.since @?= utc 8 0
        calls @?= [GotActivity GotActivityData {pull = PullNumber 7, since = utc 8 0}]
        [c.url | PullNews {items} <- report.pulls, NewsItem {event = CommentEdited c} <- items]
            @?= map (.url) [botLate, botEdited]
    , testCase "after one poll, --since earlier reveals the older review the poll saw but never reported" $ do
        let (_, after, _, _) = watchOn world $ input [7] Nothing PollOnce
            (again, _, _, _) = watchOn after $ input [7] (Just $ utc 7 0) PollOnce
        report <- assertRight again
        [r.url | PullNews {items} <- report.pulls, NewsItem {event = Reviewed r} <- items] @?= [oldChanges.url]
    , testCase "the report's since for a set is the earliest of its windows" $ do
        let earlier = world {disk = Map.insert (file 8) (stateBytesOf $ prior8At $ utc 7 30) world.disk}
            (result, _, calls, _) = watchOn earlier $ input [7, 8] Nothing PollOnce
        report <- assertRight result
        report.since @?= utc 7 30
        calls
            @?= [ GotActivity GotActivityData {pull = PullNumber 7, since = utc 8 0}
                , GotActivity GotActivityData {pull = PullNumber 8, since = utc 7 30}
                ]
    , testCase "--since with an empty set: the report's since is the flag's value" $ do
        let (result, _, _, _) = watchOn world $ input [] (Just $ utc 7 0) PollOnce
        report <- assertRight result
        (report.since, report.pulls) @?= (utc 7 0, [])
    , testCase "the empty set: the first-poll window, no pull request, no file written, the one search" $ do
        let (result, after, calls, _) = watchOn world $ input [] Nothing PollOnce
        report <- assertRight result
        (report.since, report.pulls, report.ending) @?= (firstWindowStart, [], SinglePoll)
        calls @?= [ListedMyOpenPulls]
        Map.keys after.disk @?= Map.keys world.disk
    , testCase "a never-polled pull request's first poll saves its head as seen and reports no head move" $ do
        let (result, after, _, _) = watchOn (waitWorld [activity9Of []]) $ input [9] Nothing PollOnce
        report <- assertRight result
        map kindsOf report.pulls @?= [["comment", "checks", "mergeable"]]
        state <- stateOn after 9
        state.headSha @?= Just (fullSha "e")
    , testCase "polled once then read closed with no closing item: the ghost login, via the command" $ do
        let (_, after, _, _) = watchOn (waitWorld [activity9Of []]) $ input [9] Nothing PollOnce
            closed = after {activityReads = Map.fromList [((repository, PullNumber 9), [activity9In Closed])]}
        report <- assertRight $ resultOf $ watchOn closed $ input [9] Nothing PollOnce
        map (map (\item -> (item.at, kindWord item.event)) . (.items)) report.pulls @?= [[(utc 9 0, "closed")]]
        [by | PullNews {items} <- report.pulls, NewsItem {event = PullClosed by} <- items] @?= [login "ghost"]
    , testCase "repeated or unsorted numbers are polled once each, in number order" $ do
        let (result, _, calls, _) = watchOn world $ input [8, 7, 7] Nothing PollOnce
        report <- assertRight result
        map (.number) report.pulls @?= [PullNumber 7, PullNumber 8]
        calls
            @?= [ GotActivity GotActivityData {pull = PullNumber 7, since = utc 8 0}
                , GotActivity GotActivityData {pull = PullNumber 8, since = utc 8 0}
                ]
    , testCase "a number GitHub does not have is NotFound at the pull request's path, the caller's usage error" $ do
        let (result, _, _, _) = watchOn world $ input [99] Nothing PollOnce
            notFound = NotFound $ pullPath repository $ PullNumber 99
            missing = ActivityUnread ActivityUnreadData {number = PullNumber 99, failure = notFound}
        result @?= Left missing
        exitCode (watchErrorExit missing) @?= exitCode UsageError
    , testCase "a refused token is the read's failure, unreachable, and no state file is written" $ do
        let blocked = (waitWorld [activity9Of []]) {blockedBy = Just challenged}
            (result, after, _, _) = watchOn blocked $ input [9] Nothing PollOnce
            unread = ActivityUnread ActivityUnreadData {number = PullNumber 9, failure = challenged}
        result @?= Left unread
        exitCode (watchErrorExit unread) @?= exitCode Unreachable
        Map.lookup (file 9) after.disk @?= Nothing
        let (listing, _, _, _) = watchOn blocked $ input [] Nothing PollOnce
        listing @?= Left (OpenPullsUnlisted challenged)
    , testCase "a state file the disk refuses to read is unusable, unreachable, before any request" $ do
        let refused = world {readRefused = \path -> if path == file 7 then Just NoPermission else Nothing}
            (result, _, calls, _) = watchOn refused $ input [7] Nothing PollOnce
            failure = WatchStateUnusable $ StateFailure (file 7) $ StateUnreadable NoPermission
        result @?= Left failure
        exitCode (watchErrorExit failure) @?= exitCode Unreachable
        calls @?= []
    , testCase "a state write the disk refuses: unreachable, the files before it written, the rest not" $ do
        let refused = world {writeRefused = \path -> if path == file 8 then Just NoPermission else Nothing}
            (result, after, _, _) = watchOn refused $ input [7, 8] Nothing PollOnce
            failure = WatchStateUnusable $ StateFailure (file 8) $ StateUnwritable NoPermission
        result @?= Left failure
        exitCode (watchErrorExit failure) @?= exitCode Unreachable
        state <- stateOn after 7
        state.since @?= Just (justBefore $ utc 9 0)
        eight <- stateOn after 8
        eight.since @?= Just (utc 8 0)
    , testCase "a first poll of a pull request merged inside the window reports the merge once, from its item" $ do
        let merged = emptyWorld {activity = Map.fromList [((repository, PullNumber 9), mergedActivity9)]}
            (result, after, _, _) = watchOn merged $ input [9] Nothing PollOnce
        report <- assertRight result
        [(item.at, by) | PullNews {items} <- report.pulls, item@NewsItem {event = PullMerged by} <- items]
            @?= [(utc 8 30, login "example-user")]
        again <- assertRight $ resultOf $ watchOn after $ input [9] Nothing PollOnce
        [() | PullNews {items} <- again.pulls, NewsItem {event = PullMerged _} <- items] @?= []
    , testCase "an item dated in the poll's own second is read next time: the saved start is the second before" $ do
        -- GitHub dates items at whole seconds: a comment made after a
        -- read that began at 09:00:00.5 is dated 09:00:00, below a window
        -- that started at the read's own clock.
        let halfPast = UTCTime (fromGregorian 2026 12 8) (9 * 3600 + 0.5)
            late = conversationComment 41 "example-user" (utc 9 0) "In the poll's second."
            lateReview = reviewNumbered 9 "example-reviewer" (utc 9 0) ReviewCommented "Also then." (fullSha "e")
            (_, after, _, _) = watchOnAt halfPast (waitWorld [activity9With []]) $ input [9] Nothing PollOnce
            secondRead = activity9Of' [late] [lateReview]
            later = after {activityReads = Map.fromList [((repository, PullNumber 9), [secondRead])]}
        report <- assertRight $ resultOf $ watchOnAt (utc 9 1) later $ input [9] Nothing PollOnce
        map kindsOf report.pulls @?= [["comment", "review"]]
        state <- stateOn after 9
        state.since @?= Just (UTCTime (fromGregorian 2026 12 8) (9 * 3600 - 1))
    , testCase "a closing whose item GitHub's timeline lacks: the ghost login at the poll's time, via the command" $ do
        let (_, after, _, _) = watchOn world $ input [7] Nothing PollOnce
            closed = activity7Of newThread Closed Conflicting pushes7
            lacking = after {activity = Map.insert (repository, PullNumber 7) closed after.activity}
        report <- assertRight $ resultOf $ watchOn lacking $ input [7] Nothing PollOnce
        [(item.at, by) | PullNews {items} <- report.pulls, item@NewsItem {event = PullClosed by} <- items]
            @?= [(utc 9 0, login "ghost")]
    , testCase "the exits the reports produce are exactly the help's list, both ways" $ do
        once <- assertRight $ resultOf $ watchOn world $ input [7, 8] Nothing PollOnce
        woke <- assertRight $ resultOf $ watchOn (waitWorld [activity9Of []]) $ input [9] Nothing everyEvent
        bounded <- assertRight $ resultOf $ watchOn (waitWorld [activity9Of []]) $ input [9] Nothing decisions
        nothingOpen <- assertRight $ resultOf $ watchOn allClosedWorld $ input [7, 8] Nothing decisions
        nub (map watchExit [once, woke, bounded, nothingOpen]) @?= map fst watchExitHelp
    , testCase "the help's state file is the path rule's: watch/<pr>.json under the state dir" $ do
        watchStateFile (StateDir "/s") (PullNumber 7) @?= "/s/watch/7.json"
        let relative = T.unpack $ T.replace "<pr>" "7" $ T.pack watchStateFileHelp
        "/s" </> relative @?= watchStateFile (StateDir "/s") (PullNumber 7)
    ]


-- | The text form.
textTests :: [TestTree]
textTests =
    [ testCase "the verdict ASCII with the counts, then per pull request its heading and one line per item" $ do
        report <- assertRight $ resultOf $ watchOn world $ input [7, 8] Nothing PollOnce
        let text = renderWatch Nothing [PullNumber 7, PullNumber 8] PollOnce report
        assertVerdictAscii text
        take 2 (T.lines text)
            @?= ["OK: 14 items on 2 pull requests since 2026-12-08T08:00:00Z", "== #7 Pull request 7"]
        assertContains "2026-12-08T08:20:00Z  head       a000000 -> b000000  1 commit\n" text
        assertContains ("2026-12-08T08:25:00Z  edited     example-bot[bot]  " <> botLate.url.unUrl <> "\n") text
        assertContains "\n    Checks summary.\n" text
        assertContains ("2026-12-08T08:40:00Z  comment    example-user  " <> newComment.url.unUrl <> "\n") text
        assertContains "\n    Hello?[31m there.\n" text
        assertContains ("2026-12-08T08:45:00Z  review     example-reviewer  APPROVED  " <> approval.url.unUrl) text
        assertContains "\n    Ship it.\n" text
        assertContains ("2026-12-08T08:50:00Z  line       example-reviewer  src/a.hs:12  " <> rootUrl newThread) text
        assertContains "2026-12-08T09:00:00Z  checks     pass 1 fail 1  red: build  new red: build\n" text
        assertContains "2026-12-08T09:00:00Z  mergeable  CONFLICTING\nnext: agent-session-tools pr update 7\n" text
        assertContains "== #8 Pull request 8\n2026-12-08T09:00:00Z  head       c000000 -> d000000  force push by " text
        assertContains "2026-12-08T09:00:00Z  checks     pass 1\n" text
        assertContains "2026-12-08T09:00:00Z  mergeable  MERGEABLE\n2026-12-08T09:00:00Z  behind     main\n" text
        assertContains "  behind     main\nnext: agent-session-tools pr update 8\n" text
        -- The next lines are the two items' alone: CONFLICTING and behind name pr update; with no merged
        -- item, nothing else does (a merged item names pr finish: the later poll's case).
        filter ("next:" `T.isPrefixOf`) (T.lines text)
            @?= ["next: agent-session-tools pr update 7", "next: agent-session-tools pr update 8"]
        assertNotContains "\x1b" text
    , testCase
        ( "the pr update line rides --profile; a behind item that woke the wait prints it before the bound's next"
            <> " line, the ending substituted"
        )
        $ do
            let quiet = pullActivity 9 Open (fullSha "e") MergeableUnknown [] [] [] [] []
                settings = WaitSettings {bound = Just $ Seconds 60, wake = EveryEvent}
                heldBehind = quiet {mergeState = MergeBehind}
            woke <- assertRight $ resultOf $ watchOn (waitWorld [heldBehind]) $ input [9] Nothing (WaitFor settings)
            let text = renderWatch (Just $ ProfileName "example") [PullNumber 9] (WaitFor settings) woke
            assertVerdictAscii text
            assertContains "  behind  main\nnext: agent-session-tools --profile 'example' pr update 9\n" text
            let bounded = woke {ending = BoundElapsed $ Seconds 60}
                boundText = renderWatch Nothing [PullNumber 9] (WaitFor settings) bounded
            filter ("next:" `T.isPrefixOf`) (T.lines boundText)
                @?= [ "next: agent-session-tools pr update 9"
                    , "next: agent-session-tools watch 9 --wait --bound 60 --wake all"
                    ]
    , testCase "the later poll's lines: a thread's site and resolution, the closing, merging and reopening logins" $ do
        report <- assertRight $ resultOf $ watchOn laterWorld $ input [6, 7, 8] Nothing PollOnce
        let text = renderWatch Nothing [PullNumber 6, PullNumber 7, PullNumber 8] PollOnce report
        -- The earliest window of the set: pull request 6's saved start.
        take 1 (T.lines text) @?= ["OK: 4 items on 3 pull requests since 2026-12-08T08:00:00Z"]
        assertContains "== #6 Pull request 6\n2026-12-08T09:12:00Z  reopened  example-user\n" text
        assertContains "2026-12-08T09:00:00Z  thread    src/a.hs:12  resolved by example-reviewer\n" text
        assertContains "2026-12-08T09:05:00Z  closed    example-reviewer\n" text
        assertContains "== #8 Pull request 8\n2026-12-08T09:10:00Z  merged    example-user\n" text
    , testCase "a merged item names pr finish N as its next line, under --profile too" $ do
        report <- assertRight $ resultOf $ watchOn laterWorld $ input [6, 7, 8] Nothing PollOnce
        let text = renderWatch Nothing [PullNumber 6, PullNumber 7, PullNumber 8] PollOnce report
            profiled =
                renderWatch (Just $ ProfileName "example") [PullNumber 6, PullNumber 7, PullNumber 8] PollOnce report
        assertContains "2026-12-08T09:10:00Z  merged    example-user\nnext: agent-session-tools pr finish 8\n" text
        assertContains "merged    example-user\nnext: agent-session-tools --profile 'example' pr finish 8\n" profiled
    , testCase "every bucket's word, the empty summary and a plain push with no count have their lines" $ do
        -- Pull request 7 keeps its seen head and loses its one required
        -- check; pull request 8's head moves with no commit item.
        let bare7 = pullActivity 7 Open (fullSha "a") Conflicting [] [] [] [] []
            mixed8 = pullActivity 8 Open (fullSha "d") MergeableUnknown [] [] [] [] mixedChecks
            activities = [((repository, PullNumber 7), bare7), ((repository, PullNumber 8), mixed8)]
            held = world {activity = Map.fromList activities}
        report <- assertRight $ resultOf $ watchOn held $ input [7, 8] Nothing PollOnce
        let text = renderWatch Nothing [PullNumber 7, PullNumber 8] PollOnce report
        assertContains "2026-12-08T09:00:00Z  checks     no required check\n" text
        assertContains "2026-12-08T09:00:00Z  head       c000000 -> d000000  push\n" text
        assertContains
            ( "2026-12-08T09:00:00Z  checks     pass 1 fail 1 cancel 1 pending 1 skipping 1  red: build, stopped"
                <> "  new red: build, stopped\n"
            )
            text
    , testCase "a body is cut at bodyCutLength characters with ...; the JSON form keeps it whole" $ do
        report <- assertRight $ resultOf $ watchOn world $ input [7] Nothing PollOnce
        let text = renderWatch Nothing [PullNumber 7] PollOnce report
            cutLines = [line | line <- T.lines text, "    " `T.isPrefixOf` line, T.length line > bodyCutLength]
        map T.length cutLines @?= [4 + bodyCutLength + 3]
        map (T.takeEnd 3) cutLines @?= ["..."]
        let whole = [c.body | PullNews {items} <- report.pulls, NewsItem {event = CommentAdded c} <- items]
        map T.length (filter (== longComment.body) whole) @?= [450]
    , testCase "the cut counts after the line ends are stripped: a CRLF body cut at its CR prints no ?" $ do
        let crlf = conversationComment 8 "example-user" (utc 8 43) (T.replicate 399 "x" <> "\r\n" <> T.replicate 20 "y")
            held = world {activity = Map.insert (repository, PullNumber 7) (activity7Only [crlf]) world.activity}
        report <- assertRight $ resultOf $ watchOn held $ input [7] Nothing PollOnce
        let text = renderWatch Nothing [PullNumber 7] PollOnce report
        assertContains ("\n    " <> T.replicate 399 "x" <> "\n") text
        assertNotContains "?" text
    , testCase "a carriage return inside a body's line, not before a newline, is a control: shown as ?" $ do
        let lone = conversationComment 8 "example-user" (utc 8 43) "a\rb"
            held = world {activity = Map.insert (repository, PullNumber 7) (activity7Only [lone]) world.activity}
        report <- assertRight $ resultOf $ watchOn held $ input [7] Nothing PollOnce
        assertContains "\n    a?b\n" $ renderWatch Nothing [PullNumber 7] PollOnce report
    , testCase "the cut is at 400 characters, the design's figure: a body of 400 prints whole, one of 401 is cut" $ do
        let whole = conversationComment 8 "example-user" (utc 8 43) (T.replicate 400 "w")
            over = conversationComment 9 "example-user" (utc 8 44) (T.replicate 401 "v")
            held = world {activity = Map.insert (repository, PullNumber 7) (activity7Only [whole, over]) world.activity}
        report <- assertRight $ resultOf $ watchOn held $ input [7] Nothing PollOnce
        let text = renderWatch Nothing [PullNumber 7] PollOnce report
        assertContains ("\n    " <> T.replicate 400 "w" <> "\n") text
        assertContains ("\n    " <> T.replicate 400 "v" <> "...\n") text
        bodyCutLength @?= 400
    , testCase "the verdict's since prints at whole seconds, as the item lines do: a fraction is dropped" $ do
        let fraction = UTCTime (fromGregorian 2026 12 8) (7 * 3600 + 0.5)
        report <- assertRight $ resultOf $ watchOn world $ input [7] (Just fraction) PollOnce
        take 1 (T.lines $ renderWatch Nothing [PullNumber 7] PollOnce report)
            @?= ["OK: 14 items on 1 pull request since 2026-12-08T07:00:00Z"]
    , testCase "nothing new says so with the since; the bound's WARN names the held count and the next line" $ do
        let (_, after, _, _) = watchOn world $ input [7, 8] Nothing PollOnce
        again <- assertRight $ resultOf $ watchOn after $ input [7, 8] Nothing PollOnce
        renderWatch Nothing [PullNumber 7, PullNumber 8] PollOnce again
            @?= "OK: nothing new since 2026-12-08T08:59:59Z\n"
        bounded <- assertRight $ resultOf $ watchOn (waitWorld [activity9Of []]) $ input [9] Nothing decisions
        let text = renderWatch (Just $ ProfileName "example") [PullNumber 9] decisions bounded
        assertVerdictAscii text
        take 1 (T.lines text) @?= ["WARN: bound of 180 s elapsed, 3 items held, nothing woke"]
        assertLastLine "next: agent-session-tools --profile 'example' watch 9 --wait" text
        assertLastLine "next: agent-session-tools watch --wait" $ renderWatch Nothing [] decisions bounded
    , testCase "a wait with nothing open says so after its verdict, with no next line" $ do
        nothingOpen <- assertRight $ resultOf $ watchOn allClosedWorld $ input [7, 8] Nothing decisions
        renderWatch Nothing [PullNumber 7, PullNumber 8] decisions nothingOpen
            @?= "OK: nothing new since 2026-12-08T08:00:00Z; no watched pull request is open\n"
    , testCase "a wait with nothing open whose poll found an item counts it on the verdict, the suffix kept" $ do
        let late = conversationComment 51 "example-user" (utc 8 50) "Late."
            closed7 = pullActivity 7 Closed (fullSha "b") MergeableUnknown [late] [] [] [] []
            held = allClosedWorld {activity = Map.insert (repository, PullNumber 7) closed7 allClosedWorld.activity}
        found <- assertRight $ resultOf $ watchOn held $ input [7, 8] Nothing decisions
        let text = renderWatch Nothing [PullNumber 7, PullNumber 8] decisions found
        take 2 (T.lines text)
            @?= [ "OK: 1 item on 1 pull request since 2026-12-08T08:00:00Z; no watched pull request is open"
                , "== #7 Pull request 7"
                ]
        assertNotContains "next:" text
    , testCase "a wait that woke prints the OK verdict with every item, the held ones first, and no next line" $ do
        woke <- assertRight $ resultOf $ watchOn (waitWorld [activity9Of [], approved]) $ input [9] Nothing decisions
        let text = renderWatch Nothing [PullNumber 9] decisions woke
        take 1 (T.lines text) @?= ["OK: 4 items on 1 pull request since 2026-12-07T08:59:59Z"]
        assertContains "2026-12-08T09:00:00Z  review     example-reviewer  APPROVED  " text
        assertNotContains "next:" text
    , testCase "the bound's next line resumes the same wait: the call's --bound and --wake all ride along" $ do
        let quiet = pullActivity 9 Open (fullSha "e") MergeableUnknown [] [] [] [] []
            settings = WaitSettings {bound = Just $ Seconds 120, wake = EveryEvent}
        bounded <- assertRight $ resultOf $ watchOn (waitWorld [quiet]) $ input [9] Nothing (WaitFor settings)
        assertLastLine "next: agent-session-tools watch 9 --wait --bound 120 --wake all" $
            renderWatch Nothing [PullNumber 9] (WaitFor settings) bounded
    ]
  where
    mixedChecks =
        [ checkRun "check" Required (CompletedWith ConclusionSuccess) Nothing
        , checkRun "build" Required (CompletedWith ConclusionFailure) Nothing
        , checkRun "stopped" Required (CompletedWith ConclusionCancelled) Nothing
        , checkRun "slow" Required (NotCompleted CheckQueued) Nothing
        , checkRun "docs" Required (CompletedWith ConclusionSkipped) Nothing
        ]


-- | The root comment's url of a thread, as text.
rootUrl :: ReviewThread -> T.Text
rootUrl held = (NE.head held.comments).url.unUrl


-- | The kind words of a pull request's items, in order.
kindsOf :: PullNews -> [T.Text]
kindsOf news = map (kindWord . (.event)) news.items


-- | The result of a run, the rest dropped.
resultOf :: Ran a -> a
resultOf (result, _, _, _) = result


-- | A wait under the default rule, the profile's bound.
decisions :: WaitMode
decisions = WaitFor WaitSettings {bound = Nothing, wake = DecisionsOnly}


-- | A wait that any item ends, the profile's bound.
everyEvent :: WaitMode
everyEvent = WaitFor WaitSettings {bound = Nothing, wake = EveryEvent}


-- | Pull request 9's activity with an approval added: what the second
-- read of the woken wait answers.
approved :: PullActivity
approved = activity9Of [reviewNumbered 9 "example-reviewer" (utc 9 0) ReviewApproved "" (fullSha "e")]


-- | The window start of a pull request never polled: the whole second
-- before 24 hours back from the fake clock's start, 08:59:59 on
-- 2026-12-07.
firstWindowStart :: UTCTime
firstWindowStart = justBefore $ UTCTime (fromGregorian 2026 12 7) (9 * 3600)


-- | The whole second before a whole-second time: what a poll at that
-- time saves as the next window's start.
justBefore :: UTCTime -> UTCTime
justBefore = addUTCTime (-1)


-- | What a run on the fakes yields: the result, the world after, the
-- calls and the waits.
type Ran a = (a, World, [FakeCall], [NominalDiffTime])


-- | The command on a world, from 09:00 on the fake clock.
watchOn :: World -> WatchInput -> Ran (Either WatchError WatchReport)
watchOn = watchOnAt (utc 9 0)


-- | The command on a world, from the time given on the fake clock.
watchOnAt :: UTCTime -> World -> WatchInput -> Ran (Either WatchError WatchReport)
watchOnAt start held = fst . watchLoggedAt start held


-- | The command on a world, from 09:00 on the fake clock, with the log
-- events it emitted, in order.
watchLoggedOn :: World -> WatchInput -> (Ran (Either WatchError WatchReport), [LogEvent])
watchLoggedOn = watchLoggedAt (utc 9 0)


-- | The command on a world, from the time given on the fake clock, with
-- the log events it emitted, in order.
watchLoggedAt :: UTCTime -> World -> WatchInput -> (Ran (Either WatchError WatchReport), [LogEvent])
watchLoggedAt start held program =
    let (((result, waits), events), after, calls) =
            runPureEff $
                runFake held $
                    runFilesFake $
                        runPullsFake $
                            runActivityFake $
                                runLogCollect $
                                    runClockFake start (watch program :: Eff Stack (Either WatchError WatchReport))
     in ((result, after, calls, waits), events)


-- | A server error (502) on every call the test names, every other call
-- answering: a failure that may pass, which never does.
serverErrorOn :: (FakeCall -> Bool) -> FakeCall -> Maybe ApiFailure
serverErrorOn failing call = if failing call then Just $ ServerError 502 else Nothing


-- | The network's refused connection: a failure that may pass.
connectionRefused :: ApiFailure
connectionRefused = NoReply ConnectionRefused


-- | The log's record of pull request 9's read failing so, with what the
-- wait did next.
failed9 :: ApiFailure -> AfterFailedRead -> LogEvent
failed9 = failedOf 9


-- | The log's record of a pull request's read failing so, with what the
-- wait did next.
failedOf :: Int -> ApiFailure -> AfterFailedRead -> LogEvent
failedOf number failure afterwards =
    WaitReadFailed WaitReadFailedData {reading = PullActivityRead $ PullNumber number, failure, afterwards}


-- | Whether a log event is a read's failure under a wait.
isReadFailure :: LogEvent -> Bool
isReadFailure = \case
    WaitReadFailed _ -> True
    _ -> False


-- | The command on a world, from 09:00 on a fake clock that moves on by
-- the step after every read of the time.
watchSteppingOn :: NominalDiffTime -> World -> WatchInput -> Ran (Either WatchError WatchReport)
watchSteppingOn step held program =
    let (((result, waits), _), after, calls) =
            runPureEff $
                runFake held $
                    runFilesFake $
                        runPullsFake $
                            runActivityFake $
                                runLogCollect $
                                    runClockFakeStepping
                                        step
                                        (utc 9 0)
                                        (watch program :: Eff Stack (Either WatchError WatchReport))
     in (result, after, calls, waits)


-- | Whether a call is an activity read.
isActivityRead :: FakeCall -> Bool
isActivityRead = \case
    GotActivity _ -> True
    _ -> False


-- | The effects a run on the fakes installs, innermost first.
type Stack = '[Clock, Log, Activity, Pulls, Files, State World, State [FakeCall]]


-- | What the command reads: the numbers, the window's start if given,
-- the wait mode; the bot is @example-bot[bot]@, the poll 60 s, the bound
-- 180 s, the state dir @/state@.
input :: [Int] -> Maybe UTCTime -> WaitMode -> WatchInput
input numbers since mode =
    WatchInput
        { repository
        , numbers = map PullNumber numbers
        , since
        , mode
        , bots = [login "example-bot[bot]"]
        , pollSeconds = Seconds 60
        , boundSeconds = Seconds 180
        , stateDir = StateDir "/state"
        }


-- | A pull request's state file on the fake disk.
file :: Int -> FilePath
file number = watchStateFile (StateDir "/state") (PullNumber number)


-- | The state file of a pull request as the world holds it, decoded
-- through its codec.
stateOn :: World -> Int -> IO WatchState
stateOn held number = do
    bytes <- maybe (assertFailure $ "no state file for " <> show number) pure $ Map.lookup (file number) held.disk
    assertRight $ decodeStateFile watchStateCodec $ LBS.fromStrict bytes


-- | The state file of a pull request as the world holds it, as JSON with
-- its version.
stateFileOn :: World -> Int -> IO Value
stateFileOn held number = do
    bytes <- maybe (assertFailure $ "no state file for " <> show number) pure $ Map.lookup (file number) held.disk
    assertRight $ Aeson.eitherDecode $ LBS.fromStrict bytes


-- | The main world: pull requests 7 and 8 with their activities, and
-- the state files of a poll at 08:00 on the disk.
world :: World
world =
    emptyWorld
        { activity = Map.fromList [((repository, PullNumber 7), activity7), ((repository, PullNumber 8), activity8)]
        , disk = Map.fromList [(file 7, stateBytesOf prior7), (file 8, stateBytesOf prior8)]
        }


-- | The world after the main world's poll, polled later: pull request 6
-- (saved closed) reopened by the user at 09:12, pull request 7 closed
-- by the reviewer at 09:05 with its new thread resolved, pull request 8
-- merged by the user at 09:10.
laterWorld :: World
laterWorld =
    after
        { activity =
            Map.fromList
                [ ((repository, PullNumber 6), reopened6)
                , ((repository, PullNumber 7), activity7Of resolvedNewThread Closed Conflicting closed7)
                , ((repository, PullNumber 8), activity8Of Merged [merging "example-user" (utc 9 10)])
                ]
        , disk = Map.insert (file 6) (stateBytesOf $ settledState Closed "f") after.disk
        }
  where
    (_, after, _, _) = watchOn world $ input [7, 8] Nothing PollOnce
    closed7 = pushes7 <> [closing "example-reviewer" (utc 9 5)]
    reopened6 = pullActivity 6 Open (fullSha "f") MergeableUnknown [] [] [] [reopening "example-user" (utc 9 12)] []


-- | A state as its file's bytes.
stateBytesOf :: WatchState -> ByteString
stateBytesOf = LBS.toStrict . encodeStateFile watchStateCodec


-- | A world whose two pull requests are saved closed and merged, read so
-- again with nothing new: nothing open to wait on.
allClosedWorld :: World
allClosedWorld =
    emptyWorld
        { activity =
            Map.fromList
                [ ((repository, PullNumber 7), pullActivity 7 Closed (fullSha "b") MergeableUnknown [] [] [] [] [])
                , ((repository, PullNumber 8), pullActivity 8 Merged (fullSha "d") MergeableUnknown [] [] [] [] [])
                ]
        , disk =
            Map.fromList
                [(file 7, stateBytesOf $ settledState Closed "b"), (file 8, stateBytesOf $ settledState Merged "d")]
        }


-- | A state saved at 08:00 in the pull request's state at the head, with
-- nothing else seen.
settledState :: PullState -> T.Text -> WatchState
settledState state sha =
    WatchState
        { since = Just $ utc 8 0
        , pullState = Just state
        , comments = []
        , reviews = []
        , lineComments = []
        , threads = []
        , headSha = Just $ fullSha sha
        , checks = []
        , mergeable = Nothing
        , behindReportedHead = Nothing
        }


-- | Pull request 9 merged at 08:30 by the user, its merging on the
-- timeline, nothing else: a first poll inside the window.
mergedActivity9 :: PullActivity
mergedActivity9 = pullActivity 9 Merged (fullSha "e") MergeableUnknown [] [] [] [merging "example-user" (utc 8 30)] []


-- | A world holding pull request 9, never polled, whose successive
-- activity reads answer the list given, the last repeating.
waitWorld :: [PullActivity] -> World
waitWorld answers = emptyWorld {activityReads = Map.fromList [((repository, PullNumber 9), answers)]}


-- | Pull request 7's activity: open at head @b@, conflicting, with the
-- comments, the reviews, the two threads, the two commits and the three
-- checks.
activity7 :: PullActivity
activity7 = activity7Of newThread Open Conflicting pushes7


-- | Pull request 7's activity with the new thread as given (unresolved,
-- or resolved since), in the state, at the mergeable value, with the
-- timeline items given.
activity7Of :: ReviewThread -> PullState -> MergeableState -> [TimelineItem] -> PullActivity
activity7Of newest state mergeable timeline =
    pullActivity
        7
        state
        (fullSha "b")
        mergeable
        comments7
        [oldCommented, oldChanges, approval]
        [oldThread, newest]
        timeline
        [greenCheck, redCheck, optionalRed]


-- | Pull request 7's activity as the main world holds it, at the head
-- given: the same comments, reviews, threads, commits and checks.
activity7At :: Sha -> PullActivity
activity7At headSha =
    pullActivity
        7
        Open
        headSha
        Conflicting
        comments7
        [oldCommented, oldChanges, approval]
        [oldThread, newThread]
        pushes7
        [greenCheck, redCheck, optionalRed]


-- | Pull request 7's activity as the main world holds it, with the
-- checks given in place of its three.
activity7Checks :: [Check] -> PullActivity
activity7Checks =
    pullActivity
        7
        Open
        (fullSha "b")
        Conflicting
        comments7
        [oldCommented, oldChanges, approval]
        [oldThread, newThread]
        pushes7


-- | The main world after its poll, with pull request 7's successive
-- activity reads scripted as given, the last repeating: a wait over a
-- pull request whose every item was reported.
polledWorld :: [PullActivity] -> World
polledWorld scripted = after {activityReads = Map.fromList [((repository, PullNumber 7), scripted)]}
  where
    (_, after, _, _) = watchOn world $ input [7, 8] Nothing PollOnce


-- | Pull request 9 in the state given, at head @e@, mergeable, with its
-- one required check in progress and nothing else: what a read after a
-- close answers when the timeline lacks the closing item.
activity9In :: PullState -> PullActivity
activity9In state = pullActivity 9 state (fullSha "e") Mergeable [] [] [] [] [checkInProgress]


-- | Pull request 7's activity with the conversation comments given
-- alone (no review, no thread), at head @b@ after its two commits, with
-- the one green check.
activity7Only :: [Comment] -> PullActivity
activity7Only comments = pullActivity 7 Open (fullSha "b") Conflicting comments [] [] pushes7 [greenCheck]


-- | Pull request 7's conversation comments, newest first by update time.
comments7 :: [Comment]
comments7 = [longComment, newComment, botEdited, humanEdited, botLate, humanLate, olderComment]


-- | Pull request 8's activity in the later world, in the state with the
-- timeline items given: at head @d@, one required check passed, nothing
-- else; unlike 'activity8', its mergeable value not computed and its
-- merge state not behind.
activity8Of :: PullState -> [TimelineItem] -> PullActivity
activity8Of state timeline = pullActivity 8 state (fullSha "d") MergeableUnknown [] [] [] timeline [greenCheck]


-- | Pull request 8's activity: open, force-pushed from @c@ to @d@ at
-- 08:30 by @example-user@, mergeable and behind its base @main@, one
-- required check passed.
activity8 :: PullActivity
activity8 =
    (pullActivity 8 Open (fullSha "d") Mergeable [] [] [] [forced] [greenCheck]) {mergeState = MergeBehind}
  where
    forced = forcePushed "example-user" (utc 8 30) (fullSha "c") (fullSha "d")


-- | Pull request 9's activity with the reviews given: open at head @e@,
-- mergeable, one new comment at 08:50 and one required check in progress.
activity9Of :: [Review] -> PullActivity
activity9Of = activity9Of' [conversationComment 21 "example-user" (utc 8 50) "Hi."]


-- | Pull request 9's activity with the comments given and no review.
activity9With :: [Comment] -> PullActivity
activity9With comments = activity9Of' comments []


-- | Pull request 9's activity with the comments and the reviews given:
-- open at head @e@, mergeable, one required check in progress.
activity9Of' :: [Comment] -> [Review] -> PullActivity
activity9Of' comments reviews = pullActivity 9 Open (fullSha "e") Mergeable comments reviews [] [] [checkInProgress]


-- | Pull request 9's required check @check@, in progress.
checkInProgress :: Check
checkInProgress = checkRun "check" Required (NotCompleted CheckInProgress) (Just $ jobRef 100000000204 10000000200 1)


-- | What the poll at 08:00 left of pull request 7: the bot's and the
-- human's comments reported with their old update times, the commented
-- review reported, the old thread seen resolved by no one, the head at
-- @a@, the one green check and a mergeable head.
prior7 :: WatchState
prior7 =
    WatchState
        { since = Just $ utc 8 0
        , pullState = Just Open
        , comments =
            [ ReportedComment {url = botEdited.url, updatedAt = utc 7 0}
            , ReportedComment {url = humanEdited.url, updatedAt = utc 7 10}
            ]
        , reviews = [oldCommented.url]
        , lineComments = []
        , threads = [SeenThread {url = (NE.head oldThread.comments).url, resolution = Resolved Nothing}]
        , headSha = Just $ fullSha "a"
        , checks = [SeenCheck {name = greenCheck.name, facts = greenCheck.facts}]
        , mergeable = Just Mergeable
        , behindReportedHead = Nothing
        }


-- | What the poll at 08:00 left of pull request 8: the head at @c@, no
-- check and no known mergeable value.
prior8 :: WatchState
prior8 = prior8At $ utc 8 0


-- | Pull request 8's prior state with the poll's start given.
prior8At :: UTCTime -> WatchState
prior8At since =
    WatchState
        { since = Just since
        , pullState = Just Open
        , comments = []
        , reviews = []
        , lineComments = []
        , threads = []
        , headSha = Just $ fullSha "c"
        , checks = []
        , mergeable = Nothing
        , behindReportedHead = Nothing
        }


-- | A new comment by the user at 08:40, with an escape in its body.
newComment :: Comment
newComment = conversationComment 1 "example-user" (utc 8 40) "Hello\x1b[31m there."


-- | A new comment by the user at 08:42 whose body runs to 450 characters.
longComment :: Comment
longComment = conversationComment 7 "example-user" (utc 8 42) (T.replicate 450 "x")


-- | The bot's comment reported at 07:00 and edited at 08:35.
botEdited :: Comment
botEdited = editedComment 2 "example-bot[bot]" (utc 7 0) (utc 8 35) "Review summary, updated."


-- | The human's comment reported at 07:10 and edited at 08:30.
humanEdited :: Comment
humanEdited = editedComment 3 "example-user" (utc 7 10) (utc 8 30) "Fixed a typo."


-- | A bot's comment created at 07:20, before the window, never reported,
-- edited at 08:25.
botLate :: Comment
botLate = editedComment 4 "example-bot[bot]" (utc 7 20) (utc 8 25) "Checks summary."


-- | A human's comment created at 07:30, before the window, never
-- reported, edited at 08:15.
humanLate :: Comment
humanLate = editedComment 5 "example-user" (utc 7 30) (utc 8 15) "Old remark."


-- | A human's comment created at 07:45 and edited at 07:50, which the
-- window from 08:00 cuts.
olderComment :: Comment
olderComment = editedComment 6 "example-user" (utc 7 45) (utc 7 50) "Older."


-- | The reviewer's approval at 08:45 on head @b@.
approval :: Review
approval = reviewNumbered 1 "example-reviewer" (utc 8 45) ReviewApproved "Ship it." (fullSha "b")


-- | The user's comment review at 07:50, reported.
oldCommented :: Review
oldCommented = reviewNumbered 2 "example-user" (utc 7 50) ReviewCommented "Looks fine." (fullSha "a")


-- | The reviewer's changes-requested review at 07:55, never reported,
-- before the window.
oldChanges :: Review
oldChanges = reviewNumbered 3 "example-reviewer" (utc 7 55) ReviewChangesRequested "Two things." (fullSha "a")


-- | A new unresolved thread on @src/a.hs@ line 12, its root at 08:50.
newThread :: ReviewThread
newThread =
    thread "src/a.hs" (OnNewLine 12) Unresolved Current $
        NE.singleton $
            threadComment 11 "example-reviewer" (utc 8 50) "Rename this."


-- | The new thread as resolved since, by the reviewer.
resolvedNewThread :: ReviewThread
resolvedNewThread =
    thread "src/a.hs" (OnNewLine 12) (Resolved $ Just $ login "example-reviewer") Current newThread.comments


-- | A thread on the whole of @src/b.hs@, outdated, resolved by the user,
-- its root at 07:40 and a reply at 08:55.
oldThread :: ReviewThread
oldThread =
    thread "src/b.hs" OnFile (Resolved $ Just $ login "example-user") Outdated $
        threadComment 12 "example-reviewer" (utc 7 40) "Split this."
            NE.:| [threadComment 13 "example-user" (utc 8 55) "Done."]


-- | Pull request 7's commits @a@ at 08:05 and @b@ at 08:20.
pushes7 :: [TimelineItem]
pushes7 = [committed (fullSha "a") (utc 8 5), committed (fullSha "b") (utc 8 20)]


-- | The required check @check@, passed.
greenCheck :: Check
greenCheck = checkRun "check" Required (CompletedWith ConclusionSuccess) (Just $ jobRef 100000000204 10000000200 1)


-- | The required check @build@, failed.
redCheck :: Check
redCheck = checkRun "build" Required (CompletedWith ConclusionFailure) (Just $ jobRef 100000000201 10000000200 1)


-- | The optional check @lint@, failed: never news.
optionalRed :: Check
optionalRed = checkRun "lint" Optional (CompletedWith ConclusionFailure) Nothing
