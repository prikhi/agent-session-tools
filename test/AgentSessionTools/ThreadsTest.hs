{- | @threads@ on the fakes, whose world holds one pull request's
activity with three review threads (resolved and current, with one
reply; unresolved and current, on the old side, with two replies;
unresolved and outdated, on the whole file, the root alone), two reviews
and three conversation comments held newest first: the report and its
golden, the comments' order, the selection by enumeration of
'ThreadResolution', the request count against the spec's constant, a
number not held as 'NotFound' at the pull request's path with its exit,
a refused token with its exit, and the exit list tied to 'threadsExit'
both ways; then the text form: the verdict ASCII, the threads and the
replies in their held order, every site form, a tab, a bullet and an
accent kept, a CRLF body as two lines with no @?@, an escape folded, an
empty line of a body kept empty, an empty section saying @none@, and the
stop line in the one form with doctor as its next command for a refused
token alone.
-}
module AgentSessionTools.ThreadsTest
    ( tests
    ) where

import Data.List (nub)
import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)
import Effectful (runPureEff)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertNotContains, assertPlainAscii, assertRight, assertVerdictAscii)
import AgentSessionTools.Build (branch, comment, fullSha, repository, review, utc)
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
            map (.site.path) report.threads @?= map Path ["src/a.hs", "src/b.hs", "src/c.hs"]
            map (length . (.comments)) report.threads @?= [2, 3, 1]
            map (.state) report.reviews @?= [ReviewChangesRequested, ReviewApproved]
            map (.at) report.comments @?= [utc 10 0, utc 11 0, utc 12 0]
            exitCode (threadsExit report) @?= exitCode Done
            assertGolden "threads.json" report
        , testCase "--unresolved keeps a thread by its resolution, each enumerated; EveryThread keeps all" $ do
            let table = [(Resolved, 0), (Unresolved, 1)]
            map fst table @?= [minBound .. maxBound]
            mapM_
                ( \(resolution, kept) -> do
                    report <- assertRight $ runWith (oneThreadOf resolution) UnresolvedThreads (PullNumber 7)
                    assertEqual (show resolution) kept $ length report.threads
                )
                table
            unresolved <- assertRight $ run UnresolvedThreads (PullNumber 7)
            map (.site.path) unresolved.threads @?= map Path ["src/b.hs", "src/c.hs"]
            every <- assertRight $ run EveryThread (PullNumber 7)
            length every.threads @?= 3
            (every.reviews, every.comments) @?= (unresolved.reviews, unresolved.comments)
        , testCase "one conversation read per run, as threadsRequests says" $ do
            let (_, _, calls) =
                    runPureEff $ runFake world $ runActivityFake $ threads $ input EveryThread (PullNumber 7)
            calls @?= [GotConversation $ PullNumber 7]
            length (filter isGitHubCall calls) @?= threadsRequests
        , testCase "a number GitHub does not have is NotFound at the pull request's path, the caller's usage error" $ do
            let missing = ThreadsRead $ NotFound $ pullPath repository $ PullNumber 8
            run EveryThread (PullNumber 8) @?= Left missing
            exitCode (threadsErrorExit missing) @?= exitCode UsageError
        , testCase "a refused token is the read's failure, unreachable" $ do
            runWith world {blockedBy = Just Challenged} EveryThread (PullNumber 7) @?= Left (ThreadsRead Challenged)
            exitCode (threadsErrorExit $ ThreadsRead Challenged) @?= exitCode Unreachable
        , testCase "the exits the reports of threads produce are exactly its help's list" $ do
            report <- assertRight $ run EveryThread (PullNumber 7)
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
            @?= [ "3 threads, 2 unresolved; 2 reviews; 3 comments"
                , "src/a.hs:12 resolved"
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
                , "reviews:"
                , "  example-reviewer 2026-12-08T09:15:00Z CHANGES_REQUESTED on b000000"
                , "    Two things."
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
            text = renderThreads ThreadsReport {threads = [], reviews = [], comments = [blank]}
        T.lines text
            @?= [ "0 threads, 0 unresolved; 0 reviews; 1 comment"
                , "reviews: none"
                , "comments:"
                , "  example-user 2026-12-08T10:00:00Z"
                , "    a"
                , ""
                , "    b"
                ]
    , testCase "an empty section says none on its heading's line; the verdict's plurals" $ do
        T.lines (renderThreads emptyReport)
            @?= ["0 threads, 0 unresolved; 0 reviews; 0 comments", "reviews: none", "comments: none"]
        let one = ThreadsReport {threads = [resolvedThread], reviews = [changesRequested], comments = [first]}
        T.takeWhile (/= '\n') (renderThreads one) @?= "1 thread, 0 unresolved; 1 review; 1 comment"
    , testCase "every site form: a line of the new side, one of the old side, the whole file, a line left null" $ do
        let sited line = thread "src/x.hs" line Resolved Current root
            root = NE.singleton $ comment "example-reviewer" (utc 9 0) "A."
            text = renderThreads ThreadsReport {threads = map sited everyLine, reviews = [], comments = []}
        filter (T.isPrefixOf "src/x.hs") (T.lines text)
            @?= ["src/x.hs:4 resolved", "src/x.hs:5 (old side) resolved", "src/x.hs resolved", "src/x.hs:? resolved"]
    , testCase "the stop line: the one form, GitHub the site; doctor next under the profile for Challenged alone" $ do
        let challenged = renderStop $ threadsStop (Just $ ProfileName "example") $ ThreadsRead Challenged
            missing = renderStop $ threadsStop Nothing $ ThreadsRead $ NotFound $ pullPath repository $ PullNumber 8
        assertPlainAscii challenged
        T.lines challenged
            @?= [ "agent-session-tools: threads: the conversation could not be read (GitHub); "
                    <> "GitHub refused the token or the account (401 or 403); run doctor."
                , "next: agent-session-tools --profile example doctor"
                ]
        T.lines missing
            @?= [ "agent-session-tools: threads: the conversation could not be read (GitHub); "
                    <> "/repos/example-org/example-repo/pulls/8: not found."
                ]
        assertNotContains "next:" $ renderStop $ threadsStop Nothing $ ThreadsRead $ ServerError 502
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
    emptyWorld {activity = Map.fromList [((repository, PullNumber 7), activity {reviewThreads = [one]})]}
  where
    one = thread "src/a.hs" (OnNewLine 1) resolution Current $ NE.singleton $ comment "example-reviewer" (utc 9 0) "A."


-- | Pull request 7's activity: the three threads, the two reviews and
-- the three conversation comments held newest first, as the query yields
-- them; no timeline item and no check.
activity :: PullActivity
activity =
    PullActivity
        { title = "Pull request 7"
        , state = Open
        , readiness = Ready
        , headSha = fullSha "a"
        , base = branch "main"
        , mergeable = Mergeable
        , url = Url "https://github.test/example-org/example-repo/pull/7"
        , comments = [third, second, first]
        , reviews = [changesRequested, approved]
        , reviewThreads = [resolvedThread, oldSideThread, fileThread]
        , timeline = []
        , checks = []
        }


-- | A review thread on the path at the line, with its comments.
thread :: Text -> LineRef -> ThreadResolution -> LineStanding -> NonEmpty Comment -> ReviewThread
thread path line resolution standing comments =
    ReviewThread {site = CommentSite {path = Path path, line}, resolution, standing, comments}


-- | A resolved thread on a current line of @src/a.hs@: the root and one
-- reply.
resolvedThread :: ReviewThread
resolvedThread =
    thread "src/a.hs" (OnNewLine 12) Resolved Current $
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


-- | A review asking for changes, with a body, on commit @b@.
changesRequested :: Review
changesRequested = review "example-reviewer" (utc 9 15) ReviewChangesRequested "Two things." (fullSha "b")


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
emptyReport = ThreadsReport {threads = [], reviews = [], comments = []}
