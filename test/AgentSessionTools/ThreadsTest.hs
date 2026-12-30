{- | @threads@ on the fakes, whose world holds one pull request's
activity with four review threads (resolved and current, with one reply;
unresolved and current, on the old side, with two replies; unresolved
and outdated, on the whole file, the root alone; resolved and outdated,
on a line GitHub does not name, the root alone), four reviews (one per
submitted state) and three conversation comments held newest first: the
report and its golden, the comments' order, the selection by enumeration
of 'ThreadSelection' and of 'ThreadResolution', the request count against
the spec's constant, a number not held as 'NotFound' at the pull
request's path with its exit, a refused token with its exit, and the
exit list tied to 'threadsExit' both ways; then the text form: the
verdict ASCII, the threads and the replies in their held order, every
site form, a tab, a bullet and an accent kept, a body with @\\r\\n@ line
ends as two lines with no @?@, an escape folded, an empty line of a body
kept empty, a time with a fraction of a second at the fixed width, an
empty section saying @none@, and the stop line's next command under the
run's profile. The stop line's form and every failure's next command
live in "AgentSessionTools.RenderTest".
-}
module AgentSessionTools.ThreadsTest
    ( tests
    ) where

import Data.List (nub)
import Data.Time (UTCTime (..), fromGregorian)
import Effectful (runPureEff)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertNotContains, assertRight, assertVerdictAscii)
import AgentSessionTools.Build (branch, challenged, comment, fullSha, login, repository, review, thread, utc)
import AgentSessionTools.Cli.Threads (threadsExitHelp, threadsRequests)
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake (FakeCall (..), World (..), emptyWorld, isGitHubCall, runFake)
import AgentSessionTools.GitHub.Activity (Comment (..), PullActivity (..), Review (..), ReviewThread (..))
import AgentSessionTools.GitHub.Effect.Pulls (pullPath)
import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Fake (runActivityFake)
import AgentSessionTools.GitHub.Pull (PullState (..))
import AgentSessionTools.GitHub.Types
    ( CommentSite (..)
    , LineRef (..)
    , LineStanding (..)
    , MergeStateStatus (..)
    , MergeableState (..)
    , Path (..)
    , PullNumber (..)
    , Readiness (..)
    , ReviewState (..)
    , ThreadResolution (..)
    , Url (..)
    )
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Profile (ProfileName (..))
import AgentSessionTools.Render (renderStop, renderThreads, threadsStop)
import AgentSessionTools.Threads
    ( ThreadSelection (..)
    , ThreadsError (..)
    , ThreadsInput (..)
    , ThreadsReport (..)
    , threads
    , threadsErrorExit
    , threadsExit
    )


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Threads"
        [ testCase "the report: the threads and the reviews as held, the comments oldest first; its golden" $ do
            report <- assertRight $ run EveryThread (PullNumber 7)
            map (.site.path) report.reviewThreads @?= map Path ["src/a.hs", "src/b.hs", "src/c.hs", "src/d.hs"]
            map (length . (.comments)) report.reviewThreads @?= [2, 3, 1, 1]
            map (.state) report.reviews
                @?= [ReviewChangesRequested, ReviewCommented, ReviewDismissed, ReviewApproved]
            map (.at) report.comments @?= [utc 10 0, utc 11 0, utc 12 0]
            exitCode (threadsExit report) @?= exitCode Done
            assertGolden "threads.json" report
        , testCase "the selection, each constructor enumerated through the command: the threads each keeps" $ do
            let table =
                    [ (EveryThread, ["src/a.hs", "src/b.hs", "src/c.hs", "src/d.hs"])
                    , (UnresolvedThreads, ["src/b.hs", "src/c.hs"])
                    ]
            map fst table @?= [minBound .. maxBound]
            mapM_
                ( \(selection, kept) -> do
                    report <- assertRight $ run selection (PullNumber 7)
                    assertEqual (show selection) (map Path kept) $ map (.site.path) report.reviewThreads
                )
                table
            unresolved <- assertRight $ run UnresolvedThreads (PullNumber 7)
            every <- assertRight $ run EveryThread (PullNumber 7)
            (every.reviews, every.comments) @?= (unresolved.reviews, unresolved.comments)
        , testCase "--unresolved keeps a thread by its resolution: the three shapes listed, resolved ones dropped" $ do
            -- The sum carries a payload, so it has no Bounded or Enum and its
            -- three shapes are listed by hand: resolved by a login, resolved
            -- by no one, unresolved.
            let table = [(Resolved $ Just $ login "example-user", 0), (Resolved Nothing, 0), (Unresolved, 1)]
            mapM_
                ( \(resolution, kept) -> do
                    report <- assertRight $ runWith (oneThreadOf resolution) UnresolvedThreads (PullNumber 7)
                    assertEqual (show resolution) kept $ length report.reviewThreads
                )
                table
        , testCase "one conversation read per run, as threadsRequests says" $ do
            let (_, _, calls) =
                    runPureEff $ runFake world $ runActivityFake $ threads $ input EveryThread (PullNumber 7)
            calls @?= [GotConversation $ PullNumber 7]
            length (filter isGitHubCall calls) @?= threadsRequests
        , testCase "the conversation read answers from the scripted head: a world holding activityReads alone" $ do
            let scripted = emptyWorld {activityReads = Map.fromList [((repository, PullNumber 7), [activity])]}
            runWith scripted EveryThread (PullNumber 7) @?= run EveryThread (PullNumber 7)
        , testCase "a number GitHub does not have is NotFound at the pull request's path, the caller's usage error" $ do
            let missing = ConversationUnread $ NotFound $ pullPath repository $ PullNumber 8
            run EveryThread (PullNumber 8) @?= Left missing
            exitCode (threadsErrorExit missing) @?= exitCode UsageError
        , testCase "a refused token is the read's failure, unreachable" $ do
            runWith world {blockedBy = Just challenged} EveryThread (PullNumber 7)
                @?= Left (ConversationUnread challenged)
            exitCode (threadsErrorExit $ ConversationUnread challenged) @?= exitCode Unreachable
        , testCase "the exits the reports of threads produce are exactly its help's list" $ do
            report <- assertRight $ run EveryThread (PullNumber 7)
            -- The report as read and an empty one: the exit is one constant, whatever the report holds.
            nub [threadsExit report, threadsExit emptyReport] @?= map fst threadsExitHelp
        , testGroup "the text" textTests
        ]


-- | The text form.
textTests :: [TestTree]
textTests =
    [ testCase "the verdict is ASCII with the counts; then each thread whole, the reviews, the comments, in order" $ do
        report <- assertRight $ run EveryThread (PullNumber 7)
        let text = renderThreads report
        assertVerdictAscii text
        T.lines text
            @?= [ "4 threads, 2 unresolved; 4 reviews; 3 comments"
                , "src/a.hs:12 resolved by example-user"
                , "  example-reviewer 2026-12-08T09:00:00Z"
                , "    Rename this."
                , "  example-user 2026-12-08T09:30:00Z"
                , "    Done."
                , "src/b.hs:3 (old side) unresolved"
                , "  example-reviewer 2026-12-08T09:05:00Z"
                , "    Why the\ttab \x2022 caf\x00e9"
                , "  example-user 2026-12-08T09:35:00Z"
                , "    first"
                , "    second"
                , "  example-reviewer 2026-12-08T09:40:00Z"
                , "    ?[31mstill red"
                , "src/c.hs unresolved outdated"
                , "  example-reviewer 2026-12-08T09:10:00Z"
                , "    Split this file."
                , "src/d.hs:? resolved outdated"
                , "  example-reviewer 2026-12-08T09:12:00Z"
                , "    Which line?"
                , "reviews:"
                , "  example-reviewer 2026-12-08T09:15:00Z CHANGES_REQUESTED on b000000"
                , "    Two things."
                , "  example-user 2026-12-08T09:20:00Z COMMENTED on d000000"
                , "    Looks fine."
                , "  example-reviewer 2026-12-08T09:45:00Z DISMISSED on e000000"
                , "  example-reviewer 2026-12-08T09:50:00Z APPROVED on c000000"
                , "comments:"
                , "  example-user 2026-12-08T10:00:00Z"
                , "    First."
                , "  example-reviewer 2026-12-08T11:00:00Z"
                , "    Second."
                , "  example-user 2026-12-08T12:00:00Z"
                , "    Third."
                ]
    , testCase "a CRLF body is two lines with no ?; a tab, a bullet and an accent stay; an escape becomes ?" $ do
        report <- assertRight $ run EveryThread (PullNumber 7)
        let text = renderThreads report
        assertContains "    first\n    second\n" text
        assertNotContains "\r" text
        assertContains "    Why the\ttab \x2022 caf\x00e9\n" text
        assertContains "    ?[31mstill red\n" text
        assertNotContains "\x1b" text
    , testCase "an empty line of a body is an empty line, not four spaces" $ do
        let blank = comment "example-user" (utc 10 0) "a\n\nb"
            text = renderThreads ThreadsReport {reviewThreads = [], reviews = [], comments = [blank]}
        T.lines text
            @?= [ "0 threads, 0 unresolved; 0 reviews; 1 comment"
                , "reviews: none"
                , "comments:"
                , "  example-user 2026-12-08T10:00:00Z"
                , "    a"
                , ""
                , "    b"
                ]
    , testCase "a time with a fraction of a second prints at the fixed width, the fraction dropped" $ do
        let halfPast = comment "example-user" (UTCTime (fromGregorian 2026 12 8) 36000.5) "A."
            text = renderThreads ThreadsReport {reviewThreads = [], reviews = [], comments = [halfPast]}
        assertContains "  example-user 2026-12-08T10:00:00Z\n" text
    , testCase "an empty section says none on its heading's line; the verdict's plurals" $ do
        T.lines (renderThreads emptyReport)
            @?= ["0 threads, 0 unresolved; 0 reviews; 0 comments", "reviews: none", "comments: none"]
        let one = ThreadsReport {reviewThreads = [resolvedThread], reviews = [changesRequested], comments = [first]}
        T.takeWhile (/= '\n') (renderThreads one) @?= "1 thread, 0 unresolved; 1 review; 1 comment"
    , testCase "every site form: a line of the new side, one of the old side, the whole file, a line left null" $ do
        let sited line = thread "src/x.hs" line (Resolved Nothing) Current root
            root = NE.singleton $ comment "example-reviewer" (utc 9 0) "A."
            text = renderThreads ThreadsReport {reviewThreads = map sited everyLine, reviews = [], comments = []}
        filter (T.isPrefixOf "src/x.hs") (T.lines text)
            @?= ["src/x.hs:4 resolved", "src/x.hs:5 (old side) resolved", "src/x.hs resolved", "src/x.hs:? resolved"]
    , testCase "the stop line's next command carries the run's profile, quoted, for a refused token" $
        T.lines (renderStop $ threadsStop (Just $ ProfileName "example") $ ConversationUnread challenged)
            @?= [ "agent-session-tools: threads: the conversation could not be read (GitHub); "
                    <> "GitHub refused the token or the account (403); GitHub said: Resource not accessible by "
                    <> "personal access token."
                , "next: agent-session-tools --profile 'example' doctor"
                ]
    ]
  where
    everyLine = [OnNewLine 4, OnOldLine 5, OnFile, OnUnknownLine]


-- | The command on the world, for the selection and the number.
run :: ThreadSelection -> PullNumber -> Either ThreadsError ThreadsReport
run = runWith world


-- | The command on a world, for the selection and the number.
runWith :: World -> ThreadSelection -> PullNumber -> Either ThreadsError ThreadsReport
runWith held selection number =
    let (got, _, _) = runPureEff $ runFake held $ runActivityFake $ threads $ input selection number in got


-- | What the command reads: the repository tests use, the number and the
-- selection.
input :: ThreadSelection -> PullNumber -> ThreadsInput
input selection number = ThreadsInput {repository, number, selection}


-- | A world holding pull request 7's activity.
world :: World
world = emptyWorld {activity = Map.fromList [((repository, PullNumber 7), activity)]}


-- | A world holding pull request 7 with one thread of the resolution, on
-- a line of the new side, current, with its root alone.
oneThreadOf :: ThreadResolution -> World
oneThreadOf resolution =
    emptyWorld {activity = Map.fromList [((repository, PullNumber 7), activityWithThreads [one])]}
  where
    one = thread "src/a.hs" (OnNewLine 1) resolution Current $ NE.singleton $ comment "example-reviewer" (utc 9 0) "A."


-- | Pull request 7's activity: the four threads, the four reviews and
-- the three conversation comments held newest first, as the query yields
-- them; no timeline item and no check.
activity :: PullActivity
activity = activityWithThreads [resolvedThread, oldSideThread, fileThread, unknownLineThread]


-- | Pull request 7's activity with the review threads given: the four
-- reviews and the three conversation comments held newest first, as the
-- query yields them; no timeline item and no check.
activityWithThreads :: [ReviewThread] -> PullActivity
activityWithThreads reviewThreads =
    PullActivity
        { title = "Pull request 7"
        , state = Open
        , readiness = Ready
        , headSha = fullSha "a"
        , base = branch "main"
        , mergeable = Mergeable
        , mergeState = MergeClean
        , url = Url "https://github.test/example-org/example-repo/pull/7"
        , comments = [third, second, first]
        , reviews = [changesRequested, commented, dismissed, approved]
        , reviewThreads
        , timeline = []
        , checks = []
        }


-- | A thread on a current line of @src/a.hs@, resolved by the user who
-- replied: the root and one reply.
resolvedThread :: ReviewThread
resolvedThread =
    thread "src/a.hs" (OnNewLine 12) (Resolved $ Just $ login "example-user") Current $
        comment "example-reviewer" (utc 9 0) "Rename this." NE.:| [comment "example-user" (utc 9 30) "Done."]


-- | An unresolved thread on a current line of the old side of
-- @src/b.hs@: a root with a tab, a bullet and an accent, a reply with
-- CRLF line ends, and a reply with an escape.
oldSideThread :: ReviewThread
oldSideThread =
    thread "src/b.hs" (OnOldLine 3) Unresolved Current $
        comment "example-reviewer" (utc 9 5) "Why the\ttab \x2022 caf\x00e9"
            NE.:| [ comment "example-user" (utc 9 35) "first\r\nsecond"
                  , comment "example-reviewer" (utc 9 40) "\x1b[31mstill red"
                  ]


-- | An unresolved thread on the whole of @src/c.hs@, outdated: the root
-- alone.
fileThread :: ReviewThread
fileThread =
    thread "src/c.hs" OnFile Unresolved Outdated $
        NE.singleton $
            comment "example-reviewer" (utc 9 10) "Split this file."


-- | A thread on a line of @src/d.hs@ GitHub does not name, outdated,
-- resolved by no one GitHub can name: the root alone.
unknownLineThread :: ReviewThread
unknownLineThread =
    thread "src/d.hs" OnUnknownLine (Resolved Nothing) Outdated $
        NE.singleton $
            comment "example-reviewer" (utc 9 12) "Which line?"


-- | A review asking for changes, with a body, on commit @b@.
changesRequested :: Review
changesRequested = review "example-reviewer" (utc 9 15) ReviewChangesRequested "Two things." (fullSha "b")


-- | A comment review, with a body, on commit @d@.
commented :: Review
commented = review "example-user" (utc 9 20) ReviewCommented "Looks fine." (fullSha "d")


-- | A dismissed review with no body, on commit @e@.
dismissed :: Review
dismissed = review "example-reviewer" (utc 9 45) ReviewDismissed "" (fullSha "e")


-- | An approval with no body, on commit @c@.
approved :: Review
approved = review "example-reviewer" (utc 9 50) ReviewApproved "" (fullSha "c")


-- | The first conversation comment, at 10:00.
first :: Comment
first = comment "example-user" (utc 10 0) "First."


-- | The second, at 11:00.
second :: Comment
second = comment "example-reviewer" (utc 11 0) "Second."


-- | The third, at 12:00.
third :: Comment
third = comment "example-user" (utc 12 0) "Third."


-- | A report with nothing in it.
emptyReport :: ThreadsReport
emptyReport = ThreadsReport {reviewThreads = [], reviews = [], comments = []}
