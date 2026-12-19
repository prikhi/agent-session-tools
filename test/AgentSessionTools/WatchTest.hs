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
request 8 with a force push, a first required check and an uncomputed
mergeable value. Cases: the first poll's report and its golden, the
state file and its golden, the second poll reporting nothing, a thread
resolved and the closings on a later poll, @UNKNOWN@ as nothing and never
saved over a known value, the wait on the fake clock (woken by an
approval; the bound with the held items, exit 4, the waits' sum; every
item under @--wake all@), @--since@ widening the window, the request
counts against the fakes' calls, the failures with their exits and no
file written, the exit list tied both ways, the help's state file tied
to the path rule, and the text form (the verdict words per ending, the
heading, the item lines, the fold, the cut, the next line).

Coverage gaps: a closing whose timeline item fell outside the window
(the @ghost@ login at the poll's time) is unreachable through the
command, since the saved window overlaps the previous poll; the
decisions test reaches the clause directly.
-}
module AgentSessionTools.WatchTest
    ( tests
    ) where

import Data.Aeson (Value)
import Data.List (nub, sort)
import Data.Text (Text)
import Data.Time (NominalDiffTime, UTCTime (..), fromGregorian)
import Effectful (Eff, runPureEff)
import Effectful.State.Static.Local (State)
import System.FilePath ((</>))
import Test.Tasty (TestTree, localOption, mkTimeout, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

import Data.Aeson qualified as Aeson
import Data.ByteString.Lazy qualified as LBS
import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertNotContains, assertRight, assertVerdictAscii)
import AgentSessionTools.Build
    ( checkRun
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
    , World (..)
    , emptyWorld
    , isGitHubCall
    , runClockFake
    , runFake
    , runFilesFake
    , runLogCollect
    )
import AgentSessionTools.Files (FileProblem (..), Files)
import AgentSessionTools.GitHub.Activity
    ( Check (..)
    , Comment (..)
    , PullActivity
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
import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Fake (runActivityFake, runPullsFake)
import AgentSessionTools.GitHub.Pull (PullState (..))
import AgentSessionTools.GitHub.Types
    ( LineRef (..)
    , LineStanding (..)
    , MergeableState (..)
    , PullNumber (..)
    , ReviewState (..)
    , Seconds (..)
    , ThreadResolution (..)
    , Url (..)
    )
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Log (Log)
import AgentSessionTools.Profile (ProfileName (..))
import AgentSessionTools.Render (renderWatch)
import AgentSessionTools.State (StateDir (..), StateFailure (..), StateProblem (..), decodeStateFile, encodeStateFile)
import AgentSessionTools.Watch (WatchInput (..), watch)
import AgentSessionTools.Watch.State
    ( SavedCheck (..)
    , SeenComment (..)
    , SeenThread (..)
    , WatchState (..)
    , watchStateCodec
    , watchStateFile
    )
import AgentSessionTools.Watch.Types
    ( CheckSummary (..)
    , CommentNews (..)
    , HeadNews (..)
    , News (..)
    , NewsEvent (..)
    , PullNews (..)
    , Push (..)
    , WaitMode (..)
    , WaitSettings (..)
    , WakeRule (..)
    , WatchEnding (..)
    , WatchError (..)
    , WatchReport (..)
    , bodyCutLength
    , watchErrorExit
    , watchExit
    )


-- | The checks. The wait group runs under 'waitGroupTimeout', so a poll
-- loop that never reaches its bound fails instead of hanging the suite.
tests :: TestTree
tests =
    localOption (mkTimeout waitGroupTimeout) $
        testGroup
            "Watch"
            [ testGroup "one poll" pollTests
            , testGroup "the wait" waitTests
            , testGroup "the set and the failures" setTests
            , testGroup "the text" textTests
            ]


-- | The wait group's timeout, 10 s in tasty's microseconds, as the
-- checks' rerun group runs: the whole suite runs in about 3 s on the
-- fake clock, which never sleeps, so 10 s tells a slow machine from a
-- hang.
waitGroupTimeout :: Integer
waitGroupTimeout = 10_000_000


-- | One poll of the main world.
pollTests :: [TestTree]
pollTests =
    [ testCase "the first poll: every kind at least once across the two pull requests, in time order; its golden" $ do
        let (result, _, _, waits) = watchOn world $ input [7, 8] Nothing PollOnce
        report <- assertRight result
        report.since @?= utc 8 0
        report.ending @?= SinglePoll
        map (.number) report.pulls @?= [PullNumber 7, PullNumber 8]
        map (map kindOf . (.items)) report.pulls
            @?= [ ["head", "edited", "edited", "comment", "comment", "review", "line", "line", "checks", "mergeable"]
                , ["head", "checks"]
                ]
        map (map (.seenAt) . (.items)) report.pulls
            @?= [ [utc 8 20, utc 8 25, utc 8 35, utc 8 40, utc 8 42, utc 8 45, utc 8 50, utc 8 55, utc 9 0, utc 9 0]
                , [utc 9 0, utc 9 0]
                ]
        exitCode (watchExit report) @?= exitCode Done
        waits @?= []
        assertGolden "watch.json" report
    , testCase "the plain push counts the commits after the saved head; the force push names its pusher, no count" $ do
        report <- assertRight $ resultOf $ watchOn world $ input [7, 8] Nothing PollOnce
        [move | PullNews {items} <- report.pulls, News {event = HeadMoved move} <- items]
            @?= [ HeadNews {from = fullSha "a", to = fullSha "b", commits = Just 1, push = PlainPush}
                , HeadNews
                    { from = fullSha "c"
                    , to = fullSha "d"
                    , commits = Nothing
                    , push = ForcedBy $ login "example-user"
                    }
                ]
    , testCase "the checks summary: the required checks by bucket, the red named; an optional check never counts" $ do
        report <- assertRight $ resultOf $ watchOn world $ input [7, 8] Nothing PollOnce
        [summary' | PullNews {items} <- report.pulls, News {event = ChecksChanged summary'} <- items]
            @?= [ CheckSummary {byBucket = Map.fromList [(Pass, 1), (Fail, 1)], red = [CheckName "build"]}
                , CheckSummary {byBucket = Map.fromList [(Pass, 1)], red = []}
                ]
    , testCase "the state after the poll: since the poll's time, every item marked, the vendor's facts; its golden" $ do
        let (_, after, _, _) = watchOn world $ input [7, 8] Nothing PollOnce
        state <- stateOn after 7
        state.since @?= Just (utc 9 0)
        state.pullState @?= Just Open
        sort (map (.url) state.comments)
            @?= sort (map (.url) [botEdited, humanEdited, newComment, longComment, botLate, humanLate])
        [seen.updatedAt | seen <- state.comments, seen.url == botEdited.url] @?= [utc 8 35]
        sort state.reviews @?= sort (map (.url) [oldCommented, oldChanges, approval])
        sort state.lineComments @?= sort (map (.url) $ concatMap (NE.toList . (.comments)) [oldThread, newThread])
        map (.resolution) state.threads @?= [Resolved $ Just $ login "example-user", Unresolved]
        state.headSha @?= Just (fullSha "b")
        map (.name) state.checks @?= [CheckName "check", CheckName "build"]
        state.mergeable @?= Just Conflicting
        stateFileOn after 7 >>= assertGolden "watch-state.json"
        eight <- stateOn after 8
        (eight.headSha, eight.mergeable) @?= (Just $ fullSha "d", Nothing)
        map (.name) eight.checks @?= [CheckName "check"]
    , testCase "a second poll of the same world reports nothing: the reported set holds; the file is rewritten" $ do
        let (_, after, _, _) = watchOn world $ input [7, 8] Nothing PollOnce
            (again, after', calls, _) = watchOn after $ input [7, 8] Nothing PollOnce
        report <- assertRight again
        (report.pulls, report.since, report.ending) @?= ([], utc 9 0, SinglePoll)
        calls @?= [GotActivity (PullNumber 7) (utc 9 0), GotActivity (PullNumber 8) (utc 9 0)]
        state <- stateOn after' 7
        state.since @?= Just (utc 9 0)
    , testCase "a thread resolved since, a close and a merge are news on a later poll, with the login and the time" $ do
        let (_, after, _, _) = watchOn world $ input [7, 8] Nothing PollOnce
            later =
                after
                    { activity =
                        Map.fromList
                            [ ((repository, PullNumber 7), activity7Of resolvedNewThread Closed Conflicting closed7)
                            , ((repository, PullNumber 8), activity8Of Merged [merging "example-user" (utc 9 10)])
                            ]
                    }
            (result, _, _, _) = watchOn later $ input [7, 8] Nothing PollOnce
        report <- assertRight result
        map (map (\item -> (item.seenAt, kindOf item)) . (.items)) report.pulls
            @?= [[(utc 9 0, "thread"), (utc 9 5, "closed")], [(utc 9 10, "merged")]]
        [by | PullNews {items} <- report.pulls, News {event = PullClosed by} <- items] @?= [login "example-reviewer"]
        [by | PullNews {items} <- report.pulls, News {event = PullMerged by} <- items] @?= [login "example-user"]
    , testCase "UNKNOWN mergeable is nothing, and the saved known value stays" $ do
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
    closed7 = pushes7 <> [closing "example-reviewer" (utc 9 5)]


-- | The wait on the fake clock.
waitTests :: [TestTree]
waitTests =
    [ testCase "woken at the second poll by an approval under decisions: the held items, the poll's, one wait" $ do
        let (result, _, calls, waits) = watchOn (waitWorld [activity9Of [], approved]) $ input [9] Nothing decisions
        report <- assertRight result
        report.ending @?= Woke
        map (map kindOf . (.items)) report.pulls @?= [["comment", "checks", "mergeable", "review"]]
        exitCode (watchExit report) @?= exitCode Done
        waits @?= [60]
        calls @?= replicate 2 (GotActivity (PullNumber 9) firstWindow)
    , testCase "nothing wakes: the bound elapses with the held items, exit 4, the waits summing to the bound" $ do
        let (result, after, calls, waits) = watchOn (waitWorld [activity9Of []]) $ input [9] Nothing decisions
        report <- assertRight result
        report.ending @?= BoundElapsed (Seconds 180)
        map (map kindOf . (.items)) report.pulls @?= [["comment", "checks", "mergeable"]]
        exitCode (watchExit report) @?= exitCode NotFinished
        waits @?= replicate 3 60
        sum waits @?= 180
        length (filter isGitHubCall calls) @?= 4
        state <- stateOn after 9
        state.since @?= Just (utc 9 3)
    , testCase "--bound replaces the profile's bound; the next call resumes from the saved state and holds nothing" $ do
        let bounded = WaitFor WaitSettings {bound = Just $ Seconds 120, wake = DecisionsOnly}
            (result, after, _, waits) = watchOn (waitWorld [activity9Of []]) $ input [9] Nothing bounded
        report <- assertRight result
        (report.ending, waits) @?= (BoundElapsed $ Seconds 120, [60, 60])
        let (again, _, _, waits') = watchOn after $ input [9] Nothing bounded
        reportAgain <- assertRight again
        (reportAgain.pulls, reportAgain.ending, waits') @?= ([], BoundElapsed $ Seconds 120, [60, 60])
    , testCase "--wake all ends the wait on the first poll's new comment: no wait" $ do
        let (result, _, _, waits) = watchOn (waitWorld [activity9Of []]) $ input [9] Nothing everyEvent
        report <- assertRight result
        (report.ending, waits) @?= (Woke, [])
    ]


-- | The set, the request counts and the failures.
setTests :: [TestTree]
setTests =
    [ testCase "two numbers: two activity reads at the saved windows, no search; watchRequests per pull request" $ do
        let (_, _, calls, _) = watchOn world $ input [7, 8] Nothing PollOnce
        calls @?= [GotActivity (PullNumber 7) (utc 8 0), GotActivity (PullNumber 8) (utc 8 0)]
        length (filter isGitHubCall calls) @?= 2 * watchRequests
    , testCase "no number: the search, then one read per open pull request, the report in number order" $ do
        let listed = [summary 8 "example-user" Open (utc 8 0), summary 7 "example-user" Open (utc 8 0)]
            searched = world {mine = Map.fromList [(repository, listed)]}
            (result, _, calls, _) = watchOn searched $ input [] Nothing PollOnce
        report <- assertRight result
        map (.number) report.pulls @?= [PullNumber 7, PullNumber 8]
        calls @?= [ListedMyOpenPulls, GotActivity (PullNumber 7) (utc 8 0), GotActivity (PullNumber 8) (utc 8 0)]
    , testCase "--since widens the window: the items never reported inside it print; the reported set still holds" $ do
        let (result, _, calls, _) = watchOn world $ input [7] (Just $ utc 7 0) PollOnce
        report <- assertRight result
        report.since @?= utc 7 0
        calls @?= [GotActivity (PullNumber 7) (utc 7 0)]
        map (map kindOf . (.items)) report.pulls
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
        [c.url | PullNews {items} <- report.pulls, News {event = NewComment c} <- items]
            @?= map (.url) [botLate, humanLate, olderComment, newComment, longComment]
    , testCase "a number GitHub does not have is NotFound at the pull request's path, the caller's usage error" $ do
        let (result, _, _, _) = watchOn world $ input [99] Nothing PollOnce
            missing = WatchRead $ NotFound $ pullPath repository $ PullNumber 99
        result @?= Left missing
        exitCode (watchErrorExit missing) @?= exitCode UsageError
    , testCase "a refused token is the read's failure, unreachable, and no state file is written" $ do
        let blocked = (waitWorld [activity9Of []]) {blockedBy = Just Challenged}
            (result, after, _, _) = watchOn blocked $ input [9] Nothing PollOnce
        result @?= Left (WatchRead Challenged)
        exitCode (watchErrorExit $ WatchRead Challenged) @?= exitCode Unreachable
        Map.lookup (file 9) after.disk @?= Nothing
    , testCase "a state file the disk refuses to read is unusable, unreachable, before any request" $ do
        let refused = world {readRefused = \path -> if path == file 7 then Just NoPermission else Nothing}
            (result, _, calls, _) = watchOn refused $ input [7] Nothing PollOnce
            failure = WatchStateUnusable $ StateFailure (file 7) $ StateUnreadable NoPermission
        result @?= Left failure
        exitCode (watchErrorExit failure) @?= exitCode Unreachable
        calls @?= []
    , testCase "the exits the reports produce are exactly the help's list, both ways" $ do
        once <- assertRight $ resultOf $ watchOn world $ input [7, 8] Nothing PollOnce
        woke <- assertRight $ resultOf $ watchOn (waitWorld [activity9Of []]) $ input [9] Nothing everyEvent
        bounded <- assertRight $ resultOf $ watchOn (waitWorld [activity9Of []]) $ input [9] Nothing decisions
        nub (map watchExit [once, woke, bounded]) @?= map fst watchExitHelp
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
            @?= ["OK: 12 news items on 2 pull requests since 2026-12-08T08:00:00Z", "== #7 Pull request 7"]
        assertContains "2026-12-08T08:20:00Z  head       a000000 -> b000000  1 commit\n" text
        assertContains ("2026-12-08T08:25:00Z  edited     example-bot[bot]  " <> botLate.url.unUrl <> "\n") text
        assertContains "\n    Checks summary.\n" text
        assertContains ("2026-12-08T08:40:00Z  comment    example-user  " <> newComment.url.unUrl <> "\n") text
        assertContains "\n    Hello?[31m there.\n" text
        assertContains ("2026-12-08T08:45:00Z  review     example-reviewer  APPROVED  " <> approval.url.unUrl) text
        assertContains "\n    Ship it.\n" text
        assertContains ("2026-12-08T08:50:00Z  line       example-reviewer  src/a.hs:12  " <> rootUrl newThread) text
        assertContains "2026-12-08T09:00:00Z  checks     pass 1 fail 1  red: build\n" text
        assertContains "2026-12-08T09:00:00Z  mergeable  CONFLICTING\n" text
        assertContains "== #8 Pull request 8\n2026-12-08T09:00:00Z  head       c000000 -> d000000  force push by " text
        assertContains "2026-12-08T09:00:00Z  checks     pass 1\n" text
        assertNotContains "next:" text
        assertNotContains "\x1b" text
    , testCase "a body is cut at bodyCutLength characters with ...; the JSON form keeps it whole" $ do
        report <- assertRight $ resultOf $ watchOn world $ input [7] Nothing PollOnce
        let text = renderWatch Nothing [PullNumber 7] PollOnce report
            cutLines = [line | line <- T.lines text, "    " `T.isPrefixOf` line, T.length line > bodyCutLength]
        map T.length cutLines @?= [4 + bodyCutLength + 3]
        map (T.takeEnd 3) cutLines @?= ["..."]
        let whole = [c.body | PullNews {items} <- report.pulls, News {event = NewComment c} <- items]
        map T.length (filter (== longComment.body) whole) @?= [450]
    , testCase "nothing new says so with the since; the bound's WARN names the held count and the next line" $ do
        let (_, after, _, _) = watchOn world $ input [7, 8] Nothing PollOnce
        again <- assertRight $ resultOf $ watchOn after $ input [7, 8] Nothing PollOnce
        renderWatch Nothing [PullNumber 7, PullNumber 8] PollOnce again
            @?= "OK: nothing new since 2026-12-08T09:00:00Z\n"
        bounded <- assertRight $ resultOf $ watchOn (waitWorld [activity9Of []]) $ input [9] Nothing decisions
        let text = renderWatch (Just $ ProfileName "example") [PullNumber 9] decisions bounded
        assertVerdictAscii text
        take 1 (T.lines text) @?= ["WARN: bound of 180 s elapsed, 3 items held, nothing woke"]
        last (T.lines text) @?= "next: agent-session-tools --profile 'example' watch 9 --wait"
        last (T.lines $ renderWatch Nothing [] decisions bounded) @?= "next: agent-session-tools watch --wait"
    , testCase "a wait that woke prints the OK verdict with every item, the held ones first, and no next line" $ do
        woke <- assertRight $ resultOf $ watchOn (waitWorld [activity9Of [], approved]) $ input [9] Nothing decisions
        let text = renderWatch Nothing [PullNumber 9] decisions woke
        take 1 (T.lines text) @?= ["OK: 4 news items on 1 pull request since 2026-12-07T09:00:00Z"]
        assertContains "2026-12-08T09:00:00Z  review     example-reviewer  APPROVED  " text
        assertNotContains "next:" text
    , testCase "the bound's next line resumes the same wait: the call's --bound and --wake all ride along" $ do
        let quiet = pullActivity 9 Open (fullSha "e") MergeableUnknown [] [] [] [] []
            settings = WaitSettings {bound = Just $ Seconds 120, wake = EveryEvent}
        bounded <- assertRight $ resultOf $ watchOn (waitWorld [quiet]) $ input [9] Nothing (WaitFor settings)
        last (T.lines $ renderWatch Nothing [PullNumber 9] (WaitFor settings) bounded)
            @?= "next: agent-session-tools watch 9 --wait --bound 120 --wake all"
    ]
  where
    rootUrl held = (NE.head held.comments).url.unUrl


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


-- | The window of a pull request never polled: 24 hours back from the
-- fake clock's start, 09:00 on 2026-12-07.
firstWindow :: UTCTime
firstWindow = UTCTime (fromGregorian 2026 12 7) (9 * 3600)


-- | The kind of an item as the text form's word, for a compact listing.
kindOf :: News -> Text
kindOf item = case item.event of
    NewComment _ -> "comment"
    CommentEdited _ -> "edited"
    Reviewed _ -> "review"
    LineCommented _ -> "line"
    ThreadChanged _ -> "thread"
    HeadMoved _ -> "head"
    ChecksChanged _ -> "checks"
    MergeChanged _ -> "mergeable"
    PullClosed _ -> "closed"
    PullMerged _ -> "merged"
    PullReopened _ -> "reopened"


-- | What a run on the fakes yields: the result, the world after, the
-- calls and the waits.
type Ran a = (a, World, [FakeCall], [NominalDiffTime])


-- | The command on a world, from 09:00 on the fake clock.
watchOn :: World -> WatchInput -> Ran (Either WatchError WatchReport)
watchOn held program =
    let (((result, waits), _), after, calls) =
            runPureEff $
                runFake held $
                    runFilesFake $
                        runPullsFake $
                            runActivityFake $
                                runLogCollect $
                                    runClockFake (utc 9 0) (watch program :: Eff Stack (Either WatchError WatchReport))
     in (result, after, calls, waits)


-- | The effects a run on the fakes installs, innermost first.
type Stack = '[Clock, Log, Activity, Pulls, Files, State World, State [FakeCall]]


-- | What the command reads: the numbers, the window's start if given,
-- the wait mode; the bot is @example-bot[bot]@, the poll 60 s, the bound
-- 180 s, the state dir @/state@.
input :: [Int] -> Maybe UTCTime -> WaitMode -> WatchInput
input numbers since wait =
    WatchInput
        { repository
        , numbers = map PullNumber numbers
        , since
        , wait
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
        , disk = Map.fromList [(file 7, stateBytes prior7), (file 8, stateBytes prior8)]
        }
  where
    stateBytes = LBS.toStrict . encodeStateFile watchStateCodec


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
        [longComment, newComment, botEdited, humanEdited, botLate, humanLate, olderComment]
        [oldCommented, oldChanges, approval]
        [oldThread, newest]
        timeline
        [greenCheck, redCheck, optionalRed]


-- | Pull request 8's activity in the state with the timeline items
-- given: at head @d@, its mergeable value not computed, one required
-- check passed, nothing else.
activity8Of :: PullState -> [TimelineItem] -> PullActivity
activity8Of state timeline = pullActivity 8 state (fullSha "d") MergeableUnknown [] [] [] timeline [greenCheck]


-- | Pull request 8's activity: open, force-pushed from @c@ to @d@ at
-- 08:30 by @example-user@.
activity8 :: PullActivity
activity8 = activity8Of Open [forcePushed "example-user" (utc 8 30) (fullSha "c") (fullSha "d")]


-- | Pull request 9's activity with the reviews given: open at head @e@,
-- mergeable, one new comment at 08:50 and one required check in progress.
activity9Of :: [Review] -> PullActivity
activity9Of reviews =
    pullActivity
        9
        Open
        (fullSha "e")
        Mergeable
        [conversationComment 21 "example-user" (utc 8 50) "Hi."]
        reviews
        []
        []
        [checkRun "check" Required (NotCompleted CheckInProgress) (Just $ jobRef 100000000204 10000000200 1)]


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
            [ SeenComment {url = botEdited.url, updatedAt = utc 7 0}
            , SeenComment {url = humanEdited.url, updatedAt = utc 7 10}
            ]
        , reviews = [oldCommented.url]
        , lineComments = []
        , threads = [SeenThread {url = (NE.head oldThread.comments).url, resolution = Resolved Nothing}]
        , headSha = Just $ fullSha "a"
        , checks = [SavedCheck {name = greenCheck.name, facts = greenCheck.facts}]
        , mergeable = Just Mergeable
        }


-- | What the poll at 08:00 left of pull request 8: the head at @c@, no
-- check and no known mergeable value.
prior8 :: WatchState
prior8 =
    WatchState
        { since = Just $ utc 8 0
        , pullState = Just Open
        , comments = []
        , reviews = []
        , lineComments = []
        , threads = []
        , headSha = Just $ fullSha "c"
        , checks = []
        , mergeable = Nothing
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
