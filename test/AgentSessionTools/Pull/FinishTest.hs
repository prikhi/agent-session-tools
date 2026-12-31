{- | @pr finish@ on the fakes through its public surface, its text and
its stop lines; its pure decisions are
"AgentSessionTools.Pull.Finish.DecisionsTest"'s. The close-out is what
@pr finish@ does for one merged pull request in this checkout. The world
holds one checkout at @\/w@ on @main@ at @b0@ (@b0...@, the commit
@fullSha "b0"@), and pull request 7 from @topic@ into @main@, merged as
@m1@ (@d1...@), a merge commit of @b0@ and the head @h1@ (@c1...@); the
remote holds @m1@ and the clone lacks it until the fetch. Its branch
@topic@ at @h1@ is in the linked worktree @\/wt\/topic@ with the scratch
file @msg.txt@ (the profile's pattern @msg*.txt@) and the ignored
@build\/@; the remote deleted @topic@; its body's @Ticks:@ item names a
box of issue 34, whose body has CRLF line ends. Cases: the whole run
(its golden @pr-finish.json@: the tick first, the copy, the removal, the
deletion, the fast-forward, the @cd@ line), its request count, the dry
run (@pr-finish-dry-run.json@: the tick's request, no local write but
the fetch); two pull requests ticking one issue and one ticking two; the
linked worktree's four refusals at once, the main checkout's two at
once, the rest alone, the next line read for the open one, the closed
one and the Ticks ones; each proof failing or unreadable; the base held,
diverged, at its tip, held by no worktree, not on the remote; the main
checkout holding the head, switched to the base or, kept, its base moved
by its ref; git declining the deletion; GitHub keeping the head branch;
a stacked pull request whose base an earlier one deleted, a base an
earlier one checked out, two pull requests of one head (made already,
or into two bases, read in no worktree), an integration branch whose tip
the first's base move set (proved again: carried, or kept), the main
checkout the first switched onto a later one's head, a branch reused for
a follow-up; the failures before and after a write, a
second pull request's failure after the first's removal among them; the
text, each outcome's and each fate's words, and every stop line.
Coverage gaps: git declining the removal, the switch or the base's move
is reached by no run, since the fake declines each only for a state the
pre-checks refuse or the plan reads, so their words are the render
cases' over built reports; the scratch file's words for a fate other
than made, to make, kept and stopped, and the removal's and the
switch's words for a write not reached, are reached by no outcome (the
scratch files are the first write, the worktree's step the second); and
the wiring lines that feed the command (the in-use profile's scratch
patterns, the working directory, the state root, @--profile@ handed to
the stops, the stops' printing and the mode's pick of the issue write's
interpreter, in "Console.AgentSessionTools.PullInput"'s @finishInput@,
"Console.AgentSessionTools.Command.Pull" and
"Console.AgentSessionTools.Stack") are outside the suite's reach. They
are run live with the built binary on a scratch repository, each named
with what it shows: an untracked file only another profile's patterns
name refuses; the run inside the worktree it removes prints the @cd@
line; a finish from inside the worktree with a scratch file puts its
copy under the main checkout's @finished\/\<pr\>\/@; a refusal under
@--profile P@ prints a next line naming it; two refusals print two stop
lines; a @--dry-run@ writes nothing local; and a merged pull request
finished by the built binary, its branch proof read from the pull ref.
-}
module AgentSessionTools.Pull.FinishTest
    ( tests
    ) where

import Control.Monad (forM_)
import Data.Foldable (toList)
import Data.Function ((&))
import Data.List (sort)
import Data.List.NonEmpty (NonEmpty (..))
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Effectful (runPureEff)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, assertFailure, testCase, (@?=))

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertLeft, assertNotContains, assertPlainAscii, assertRight)
import AgentSessionTools.Build (branch, fullSha, repository, scratchPattern)
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Fake
    ( FakeCall (..)
    , FakeCheckout (..)
    , FakeCommit (..)
    , FakeWorktree (..)
    , GitWriteAtData (..)
    , World (..)
    , emptyWorld
    , fakeCheckout
    , isGitHubCall
    , runFake
    , runFilesFake
    , runGitFake
    , runGitWorktreeFake
    )
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), PathKind (..))
import AgentSessionTools.Git
    ( GitDeclinedData (..)
    , GitFailure (..)
    , RangeCommit (..)
    , StatusLetter (..)
    , StatusRow (..)
    )
import AgentSessionTools.Git.Worktree
    ( GitWorktreeFailure (..)
    , PullFetchRefs (..)
    , WorktreeExitedData (..)
    , WorktreeRead (..)
    , fetchPullRefsRequests
    )
import AgentSessionTools.GitHub.Effect.IssueWrites (replaceIssueBodyRequests, runIssueWritesDryRun)
import AgentSessionTools.GitHub.Effect.Issues (getIssueRequests)
import AgentSessionTools.GitHub.Effect.Pulls (getPullWithMergeRequests)
import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Failure.Challenge (Challenge (..), ChallengeReply (..))
import AgentSessionTools.GitHub.Fake (runIssueWritesFake, runIssuesFake, runPullsFake)
import AgentSessionTools.GitHub.Issue (Issue (..), IssueNumber (..))
import AgentSessionTools.GitHub.Pull (PullHead (..), PullHeadRepository (..), PullMergeState (..), PullWithMerge (..))
import AgentSessionTools.GitHub.Types
    ( Branch
    , NextCommand (..)
    , NonZeroExit
    , PullNumber (..)
    , Sha
    , apiPath
    , parseNonZeroExit
    , parseRepository
    )
import AgentSessionTools.GitHub.Write (WriteMode (..), writeRequestLine)
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Process (ProcessFailure (..))
import AgentSessionTools.Pull.Finish (finishPulls)
import AgentSessionTools.Pull.Finish.Render (renderPullFinish)
import AgentSessionTools.Pull.Finish.Types
    ( BaseDivergedData (..)
    , BaseFastForwardData (..)
    , BaseInLinkedData (..)
    , BaseMove (..)
    , BranchAheadData (..)
    , BranchProof (..)
    , IssueTicks (..)
    , KeptBy (..)
    , MergeProof (..)
    , MergeUnreadable (..)
    , MovedFact (..)
    , PartOfWithoutTicks (..)
    , PullFinishEntry (..)
    , PullFinishError (..)
    , PullFinishFailure (..)
    , PullFinishInput (..)
    , PullFinishOutcome (..)
    , PullFinishRefusal (..)
    , PullFinishRefusedPull (..)
    , PullFinishReport (..)
    , PullFinishStep (..)
    , PullFinishWrite (..)
    , RemoteHead (..)
    , ScratchCopies (..)
    , ScratchCopy (..)
    , ScratchKindData (..)
    , ScratchSetting (..)
    , StepDeclinedData (..)
    , Tick (..)
    , TickOtherPullData (..)
    , TickSeveralData (..)
    , TickSharedData (..)
    , TickWordsData (..)
    , TickWriteData (..)
    , TicksWrite (..)
    , TipMovedData (..)
    , UntrackedData (..)
    , WorktreeMovedData (..)
    , WorktreePathData (..)
    , WorktreeRowData (..)
    , WorktreeStep (..)
    , pullFinishErrorExit
    , pullFinishExit
    , pullFinishRefusalExit
    )
import AgentSessionTools.Render (Stop (..), pullFinishRefusalStops, pullFinishStop, renderStops)
import AgentSessionTools.ScratchFiles (ScratchPattern)


-- | The groups.
tests :: TestTree
tests =
    testGroup
        "Pull.Finish"
        [ testGroup "the run" commandTests
        , testGroup "the refusals" refusalTests
        , testGroup "the proofs and the base" proofTests
        , testGroup "the failures" failureTests
        , testGroup "the text and the stops" textTests
        ]


-- | The run whole, its request count, its dry run and the ticks.
commandTests :: [TestTree]
commandTests =
    [ testCase "the whole run: the tick, the copy, the removal, the deletion, the fast-forward, the cd line" $ do
        let (answer, after, calls) = finishOn world7 input7
        report <- reportOf answer
        assertGolden "pr-finish.json" report
        pullFinishExit report @?= Done
        report.workingDirectoryRemoved @?= True
        filter (not . isRead) calls
            @?= [ FetchedPullRefs $ pure fetch7
                , ReplacedIssueBody $ IssueNumber 34
                , RemovedWorktree "/wt/topic"
                , DeletedBranch topic
                , FastForwarded GitWriteAtData {worktree = "/w", branch = main'}
                ]
        assertEqual "the issue's box ticked, its CRLF kept" (Just ticked34) $
            (.body) <$> Map.lookup (repository, IssueNumber 34) after.issues
        assertEqual "the scratch file's copy, under the main checkout's state dir" (Just "draft\n") $
            Map.lookup "/s/-w/finished/7/msg.txt" after.disk
        assertEqual
            "nothing left under the removed worktree"
            []
            [path | path <- Map.keys after.disk, "/wt/topic" `T.isPrefixOf` T.pack path]
        assertEqual
            "the branch deleted, the base fast-forwarded"
            (Map.fromList [(main', m1)])
            ((.localBranches) $ checkoutOf after)
    , testCase "the request count: the pull request's read, the fetch, and the issue's read, write and read-back" $ do
        let (_, _, calls) = finishOn world7 input7
        length (filter isGitHubCall calls)
            @?= getPullWithMergeRequests
                + fetchPullRefsRequests
                + getIssueRequests
                + replaceIssueBodyRequests
                + getIssueRequests
    , testCase
        ( "the dry run makes every read and the fetch, its one git write, reports the tick's request unsent and"
            <> " writes nothing else"
        )
        $ do
            let (answer, after, calls) = finishOn world7 dryInput7
            report <- reportOf answer
            assertGolden "pr-finish-dry-run.json" report
            pullFinishExit report @?= Done
            report.workingDirectoryRemoved @?= False
            [request | IssueTicks {write = TicksNotSent request} <- report.issueTicks]
                & map writeRequestLine
                & (@?= ["PATCH /repos/example-org/example-repo/issues/34"])
            filter (not . isRead) calls @?= [FetchedPullRefs $ pure fetch7]
            assertEqual "the scratch file is where it was" (Just "draft\n") $ Map.lookup "/wt/topic/msg.txt" after.disk
            length (filter isGitHubCall calls) @?= getPullWithMergeRequests + fetchPullRefsRequests + getIssueRequests
    , testCase "a tick already present is unchanged: nothing sent, the issue read once and no more" $ do
        let ticked = Issue {number = IssueNumber 34, body = ticked34}
            present = world7 {issues = Map.fromList [((repository, IssueNumber 34), ticked)]}
            (answer, _, calls) = finishOn present input7
        report <- reportOf answer
        map (.write) report.issueTicks @?= [TicksUnchanged]
        assertEqual "nothing replaced" [] [() | ReplacedIssueBody _ <- calls]
        assertEqual "the issue read once" [IssueNumber 34] [issue | GotIssue issue <- calls]
    , testCase "an issue named after Part of with no Ticks line is a WARN, and the run still exits 0" $ do
        let warned = withBody "Part of #34 and Part of #40.\n\n- Ticks: #34 Tick the box\n" world7
        report <- reportOf $ fstOf $ finishOn warned input7
        report.partOfWithoutTicks @?= [PartOfWithoutTicks {pull = PullNumber 7, issue = IssueNumber 40}]
        pullFinishExit report @?= Done
        take 1 (T.lines $ renderPullFinish report) @?= ["WARN: 1 done"]
    , testCase
        ( "two pull requests ticking two boxes of one issue: the issue read once and written once; one ticking two"
            <> " issues: each read and written"
        )
        $ do
            let pullWithMerge9 = mergedPull (PullNumber 9) (branch "other") main' "- Ticks: #34 Read the merged\n"
                both =
                    world7 {pullsWithMerge = Map.insert (repository, PullNumber 9) pullWithMerge9 world7.pullsWithMerge}
                (answer, after, calls) =
                    finishOn both $ inputWith Post [scratchPattern "msg*.txt"] (PullNumber 7 :| [PullNumber 9])
            report <- reportOf answer
            map (map (.lineNumber) . (.ticks)) report.issueTicks @?= [[3, 4]]
            [call | call@(GotIssue _) <- calls] @?= [GotIssue $ IssueNumber 34, GotIssue $ IssueNumber 34]
            [call | call@(ReplacedIssueBody _) <- calls] @?= [ReplacedIssueBody $ IssueNumber 34]
            assertContains "- [x] Read the merged pull request (#9)\r\n- [x] Tick the box it finished (#7)\r\n" $
                maybe "" (.body) (Map.lookup (repository, IssueNumber 34) after.issues)
            let twoIssues =
                    withBody "- Ticks: #34 Tick the box\n- Ticks: #35 Ship\n" world7
                        & \world -> world {issues = Map.insert (repository, IssueNumber 35) issue35 world.issues}
                (_, _, twoCalls) = finishOn twoIssues input7
            [issue | ReplacedIssueBody issue <- twoCalls] @?= [IssueNumber 34, IssueNumber 35]
            length (filter isGitHubCall twoCalls)
                @?= getPullWithMergeRequests
                    + fetchPullRefsRequests
                    + 2 * (2 * getIssueRequests + replaceIssueBodyRequests)
    ]


-- | The refusals; each case is the world of 7 with one fact changed.
refusalTests :: [TestTree]
refusalTests =
    [ testCase "an open pull request is refused, with watch N --wait next" $ do
        refusals <- refusalsOf $ fstOf $ finishOn (withMerge MergeStateOpen world7) input7
        refusals @?= PullFinishRefusedPull {number = PullNumber 7, refusal = PullStillOpen} :| []
        runNextLine refusals @?= Just (NextCommand "agent-session-tools watch 7 --wait")
        pullFinishRefusalExit refusals @?= Refused
    , testCase "a pull request closed unmerged is refused, with no next line" $ do
        refusals <- refusalsOf $ fstOf $ finishOn (withMerge MergeStateClosed world7) input7
        fmap (.refusal) refusals @?= PullClosedUnmerged :| []
        runNextLine refusals @?= Nothing
    , testCase "a head in a fork is refused" $ do
        let forked = either (error . T.unpack) id $ parseRepository "example-user/example-repo"
            fromFork = withPull (\held -> held {headRepository = HeadInFork forked}) world7
        refusals <- refusalsOf $ fstOf $ finishOn fromFork input7
        fmap (.refusal) refusals @?= HeadInOtherRepository topic :| []
    , testCase "a head whose repository is gone is refused in its own words" $ do
        gone <- refusalsOf $ fstOf $ finishOn (withPull (\held -> held {headRepository = HeadForkGone}) world7) input7
        fmap (.refusal) gone @?= HeadRepositoryGone topic :| []
    , testCase "an untracked file no pattern names is refused, saying whether the profile names any pattern" $ do
        let stray = withRows [untracked "msg.txt", untracked "notes.txt"] world7
        refusals <- refusalsOf $ fstOf $ finishOn stray input7
        fmap (.refusal) refusals
            @?= UnnamedUntracked UntrackedData {worktree = "/wt/topic", path = "notes.txt", setting = PatternsInUse}
                :| []
        withoutPatterns <- refusalsOf $ fstOf $ finishOn world7 (inputWith Post [] (PullNumber 7 :| []))
        fmap (.refusal) withoutPatterns
            @?= UnnamedUntracked UntrackedData {worktree = "/wt/topic", path = "msg.txt", setting = NoPatternInUse}
                :| []
    , testCase
        ( "a tracked change, an untracked symbolic link a scratch pattern names, a submodule and a lock: at once,"
            <> " in order"
        )
        $ do
            let modified = StatusRow Modified Unmodified "a.txt" Nothing
                busyWorld =
                    world7
                        { links = Map.fromList [("/wt/topic/msg2.txt", "/elsewhere")]
                        , disk = Map.insert "/wt/topic/lib/dep/.git" "gitdir: x\n" world7.disk
                        , checkout =
                            Just
                                (checkoutOf world7)
                                    { lockedWorktrees = ["/wt/topic"]
                                    , gitlinksIn = Map.fromList [("/wt/topic", ["lib/dep", "lib/absent"])]
                                    , worktrees = [linkedWith "/wt/topic" h1 [modified, untracked "msg2.txt"]]
                                    }
                        }
            refusals <- refusalsOf $ fstOf $ finishOn busyWorld input7
            fmap (.refusal) refusals
                @?= LinkedTrackedChange WorktreeRowData {worktree = "/wt/topic", row = modified}
                    :| [ ScratchNotAFile ScratchKindData {worktree = "/wt/topic", path = "msg2.txt", kind = LinkPath}
                       , SubmoduleCheckedOut WorktreePathData {worktree = "/wt/topic", path = "lib/dep"}
                       , WorktreeLocked "/wt/topic"
                       ]
    , testCase "the main checkout holding the head: a tracked change, then the base in a linked worktree, refused" $ do
        let modified = StatusRow Modified Unmodified "a.txt" Nothing
            held =
                world7
                    { checkout =
                        Just
                            (checkoutOf world7)
                                { currentBranch = Just topic
                                , status = [modified]
                                , worktrees =
                                    [ FakeWorktree
                                        { path = "/wt/main"
                                        , branch = Just main'
                                        , head = b0
                                        , rows = []
                                        , busy = Nothing
                                        }
                                    ]
                                }
                    }
        refusals <- refusalsOf $ fstOf $ finishOn held $ inputFrom "/w"
        fmap (.refusal) refusals
            @?= MainTrackedChange WorktreeRowData {worktree = "/w", row = modified}
                :| [BaseInLinkedWorktree BaseInLinkedData {base = main', worktree = "/wt/main"}]
    , testCase "a Ticks line matching no box, several, or one ticked by another, refused; pr body N --current next" $ do
        let cases =
                [
                    ( "- Ticks: #34 No such box\n"
                    , TickMatchesNone TickWordsData {issue = IssueNumber 34, words = "No such box"}
                    )
                ,
                    ( "- Ticks: #34 Read\n"
                    , TickMatchesSeveral TickSeveralData {issue = IssueNumber 34, words = "Read", lineNumbers = [3, 5]}
                    )
                ,
                    ( "- Ticks: #34 Read the issue\n"
                    , TickTakenElsewhere
                        TickOtherPullData {issue = IssueNumber 34, lineNumber = 5, line = "- [x] Read the issue (#3)\r"}
                    )
                ]
        forM_ cases $ \(body, expected) -> do
            refusals <- refusalsOf $ fstOf $ finishOn (withBody body world7) input7
            fmap (.refusal) refusals @?= expected :| []
            runNextLine refusals @?= Just (NextCommand "agent-session-tools pr body 7 --current")
    , testCase "a Ticks line naming an issue GitHub does not have is refused, pr body N --current next" $ do
        refusals <- refusalsOf $ fstOf $ finishOn (withBody "- Ticks: #99 Tick the box\n" world7) input7
        fmap (.refusal) refusals
            @?= TickIssueAbsent TickWordsData {issue = IssueNumber 99, words = "Tick the box"} :| []
        runNextLine refusals @?= Just (NextCommand "agent-session-tools pr body 7 --current")
    , testCase
        ( "two pull requests of the run ticking one open box: the later refused before any write, pr body N"
            <> " --current next, under --dry-run alike"
        )
        $ do
            let pullWithMerge9 = mergedPull (PullNumber 9) (branch "other") main' pullWithMerge7.body
                both =
                    world7 {pullsWithMerge = Map.insert (repository, PullNumber 9) pullWithMerge9 world7.pullsWithMerge}
            forM_ [Post, DryRun] $ \mode -> do
                let (answer, _, calls) =
                        finishOn both $ inputWith mode [scratchPattern "msg*.txt"] (PullNumber 7 :| [PullNumber 9])
                refusals <- refusalsOf answer
                refusals
                    @?= PullFinishRefusedPull
                        { number = PullNumber 9
                        , refusal =
                            TickSharedInRun
                                TickSharedData
                                    { issue = IssueNumber 34
                                    , lineNumber = 4
                                    , line = "- [ ] Tick the box it finished\r"
                                    , earlier = PullNumber 7
                                    }
                        }
                        :| []
                runNextLine refusals @?= Just (NextCommand "agent-session-tools pr body 9 --current")
                assertEqual "no issue written" [] [() | ReplacedIssueBody _ <- calls]
    , testCase "a head in the base's repository passes whatever case the profile spells it in" $ do
        -- GitHub answers a request naming the repository in another case; the fake holds it under the
        -- profile's spelling.
        let spelled = either (error . T.unpack) id $ parseRepository "Example-Org/Example-Repo"
            underSpelled =
                world7
                    { pullsWithMerge = Map.fromList [((spelled, PullNumber 7), pullWithMerge7)]
                    , issues = Map.fromList [((spelled, IssueNumber 34), issue34)]
                    }
        report <- reportOf $ fstOf $ finishOn underSpelled input7 {repository = spelled}
        pullFinishExit report @?= Done
    , testCase
        ( "the refusals by pull request in number order, a number given twice refused once; the run's one next"
            <> " line is the first refusal's that has one (3, closed unmerged, has none)"
        )
        $ do
            let two =
                    world7
                        { pullsWithMerge =
                            Map.insert
                                (repository, PullNumber 3)
                                (mergedPull (PullNumber 3) (branch "three") main' "") {merge = MergeStateClosed}
                                $ Map.insert
                                    (repository, PullNumber 7)
                                    (pullWithMerge7 {merge = MergeStateOpen})
                                    world7.pullsWithMerge
                        }
            refusals <-
                refusalsOf $
                    fstOf $
                        finishOn two $
                            inputWith Post [scratchPattern "msg*.txt"] (PullNumber 7 :| [PullNumber 3, PullNumber 7])
            fmap (.number) refusals @?= PullNumber 3 :| [PullNumber 7]
            runNextLine refusals @?= Just (NextCommand "agent-session-tools watch 7 --wait")
    , testCase "two refusals with next lines: the run's one next line is the lower number's" $ do
        let refusals =
                PullFinishRefusedPull {number = PullNumber 3, refusal = PullStillOpen}
                    :| [PullFinishRefusedPull {number = PullNumber 7, refusal = PullStillOpen}]
        assertEqual "the first refusal's next line" (Just (NextCommand "agent-session-tools watch 3 --wait")) $
            runNextLine refusals
    , testCase "under --dry-run a refusal refuses alike, nothing fetched" $ do
        let (answer, _, calls) =
                finishOn (withMerge MergeStateOpen world7) dryInput7
        refusals <- refusalsOf answer
        pullFinishRefusalExit refusals @?= Refused
        assertEqual "no fetch" [] [() | FetchedPullRefs _ <- calls]
    ]


-- | The proofs failing or unreadable, the base's moves, the main
-- checkout's switch and git's decline.
proofTests :: [TestTree]
proofTests =
    [ testCase "a merge commit not on the base keeps everything local; the tick is still made; exit 1" $ do
        let off =
                withCommitsOnRemote (Map.fromList [(m1, FakeCommit {parents = [h1], subject = "Elsewhere"})]) $
                    withUpstream (Map.fromList [(main', b0)]) world7
            (answer, after, calls) = finishOn off input7
        report <- reportOf answer
        map (.outcome) (toList report.pulls) @?= [OutcomeKept KeptByMergeProof]
        map (.mergeProof) (toList report.pulls) @?= [MergeNotOnBase m1]
        pullFinishExit report @?= SubjectFailed
        assertEqual "the tick made" [IssueNumber 34] [issue | ReplacedIssueBody issue <- calls]
        assertEqual "no removal" [] [() | RemovedWorktree _ <- calls]
        assertEqual "the scratch file stays" (Just "draft\n") $ Map.lookup "/wt/topic/msg.txt" after.disk
    , testCase "a merge commit absent after the fetch reads unreadable here, and keeps everything local" $ do
        let absent = world7 {checkout = Just (checkoutOf world7) {remoteObjects = Map.empty}}
            (answer, after, calls) = finishOn absent input7
        report <- reportOf answer
        map (.mergeProof) (toList report.pulls) @?= [MergeUnreadableHere $ MergeCommitAbsent m1]
        assertEqual
            "no removal, no deletion"
            []
            [() | call <- calls, call == RemovedWorktree "/wt/topic" || call == DeletedBranch topic]
        assertEqual "the scratch file stays" (Just "draft\n") $ Map.lookup "/wt/topic/msg.txt" after.disk
    , testCase "a branch ahead of the head keeps the worktree and the branch; the base still moves; exit 1" $ do
        let (answer, _, calls) = finishOn ahead7 input7
        report <- reportOf answer
        map (.outcome) (toList report.pulls) @?= [OutcomeKept KeptByBranchProof]
        map (.branchProof) (toList report.pulls)
            @?= [BranchAhead BranchAheadData {tip = l1, commits = [RangeCommit {sha = l1, subject = "Local work"}]}]
        assertEqual "no removal" [] [() | RemovedWorktree _ <- calls]
        assertEqual "no deletion" [] [() | DeletedBranch _ <- calls]
        assertEqual "the base fast-forwarded" [()] [() | FastForwarded _ <- calls]
        pullFinishExit report @?= SubjectFailed
    , testCase "a branch ahead lists every commit the head lacks, a merged side branch's among them" $ do
        let graphWith =
                Map.union
                    ( Map.fromList
                        [ (l1, FakeCommit {parents = [h1], subject = "Local work"})
                        , (s1, FakeCommit {parents = [b0], subject = "Side work"})
                        , (l2, FakeCommit {parents = [l1, s1], subject = "Local merge"})
                        ]
                    )
                    (checkoutOf world7).graph
            merged =
                world7
                    { checkout =
                        Just
                            (checkoutOf world7)
                                { localBranches = Map.fromList [(main', b0), (topic, l2)]
                                , graph = graphWith
                                , worktrees = [linkedWith "/wt/topic" l2 [untracked "msg.txt"]]
                                }
                    }
        report <- reportOf $ fstOf $ finishOn merged input7
        sort [commit.subject | BranchAhead ahead <- map (.branchProof) (toList report.pulls), commit <- ahead.commits]
            @?= (["Local merge", "Local work", "Side work"] :: [Text])
    , testCase "a head commit absent after the fetch reads the branch proof unreadable, and keeps the branch" $ do
        let unread = withPull (withHead PullHead {branch = topic, sha = a9}) world7
            (answer, _, calls) = finishOn unread input7
        report <- reportOf answer
        map (.branchProof) (toList report.pulls) @?= [BranchUnreadable a9]
        map (.outcome) (toList report.pulls) @?= [OutcomeKept KeptByBranchProof]
        assertEqual "no deletion" [] [() | DeletedBranch _ <- calls]
    , testCase "the main checkout holding the head is switched to the base, then the branch deleted" $ do
        let onMain =
                world7 {checkout = Just (checkoutOf world7) {currentBranch = Just topic, headSha = h1, worktrees = []}}
            (answer, after, calls) = finishOn onMain $ inputFrom "/w"
        report <- reportOf answer
        map (.worktree) (toList report.pulls) @?= [SwitchMain "/w"]
        map (.outcome) (toList report.pulls) @?= [OutcomeDone]
        assertEqual "switched to the base" [GitWriteAtData {worktree = "/w", branch = main'}] $
            [at | SwitchedBranch at <- calls]
        assertEqual "the branch deleted" [topic] [named | DeletedBranch named <- calls]
        let held = checkoutOf after
        assertEqual "the main checkout on the base" (Just main') held.currentBranch
    , testCase "with no local base the main checkout's switch makes it at origin/<base>" $ do
        let noBase =
                world7
                    { checkout =
                        Just
                            (checkoutOf world7)
                                { currentBranch = Just topic
                                , headSha = h1
                                , worktrees = []
                                , localBranches = Map.fromList [(topic, h1)]
                                }
                    }
            (answer, after, calls) = finishOn noBase $ inputFrom "/w"
        report <- reportOf answer
        map (.baseMove) (toList report.pulls) @?= [NoLocalBase]
        assertEqual "the new branch made" [main'] [at.branch | SwitchedNewBranch at <- calls]
        Map.lookup main' (checkoutOf after).localBranches @?= Just m1
    , testCase "the main checkout holding a head the branch proof keeps: the base's ref moved, the head untouched" $ do
        let kept =
                world7
                    { checkout =
                        Just
                            (checkoutOf world7)
                                { currentBranch = Just topic
                                , headSha = l1
                                , worktrees = []
                                , localBranches = Map.fromList [(main', b0), (topic, l1)]
                                , graph = withCommit l1 [h1] "Local work"
                                }
                    }
            (answer, after, calls) = finishOn kept $ inputFrom "/w"
        report <- reportOf answer
        map (.outcome) (toList report.pulls) @?= [OutcomeKept KeptByBranchProof]
        assertEqual "the base's ref moved" [main'] [named | MovedBranchRef named <- calls]
        assertEqual "no fast-forward in the main checkout" [] [() | FastForwarded _ <- calls]
        let held = checkoutOf after
        assertEqual
            "the base at the remote's tip, the kept head where it was"
            (Map.fromList [(main', m1), (topic, l1)])
            held.localBranches
        pullFinishExit report @?= SubjectFailed
    , testCase "a base no worktree has checked out moves by its ref from the tip read" $ do
        let elsewhere =
                world7
                    { checkout =
                        Just
                            (checkoutOf world7)
                                { currentBranch = Just dev
                                , localBranches = Map.fromList [(main', b0), (topic, h1), (dev, b0)]
                                }
                    }
            (answer, after, calls) = finishOn elsewhere input7
        report <- reportOf answer
        map (.baseMove) (toList report.pulls)
            @?= [BaseFastForward BaseFastForwardData {from = b0, to = m1, holder = Nothing}]
        assertEqual
            "the ref moved, no fast-forward"
            ([main'], [])
            ([named | MovedBranchRef named <- calls], [() | FastForwarded _ <- calls])
        Map.lookup main' (checkoutOf after).localBranches @?= Just m1
    , testCase "a base whose own worktree has a tracked change is left as it is; exit 1" $ do
        let held =
                world7 {checkout = Just (checkoutOf world7) {status = [StatusRow Modified Unmodified "a.txt" Nothing]}}
        report <- reportOf $ fstOf $ finishOn held input7
        map (.baseMove) (toList report.pulls) @?= [BaseHeldByChange "/w"]
        pullFinishExit report @?= SubjectFailed
    , testCase "a base at the remote's tip already reads unchanged whatever its worktree holds; exit 0" $ do
        let atTip =
                world7
                    { checkout =
                        Just
                            (checkoutOf world7)
                                { status = [StatusRow Modified Unmodified "a.txt" Nothing]
                                , localBranches = Map.fromList [(main', m1), (topic, h1)]
                                , graph = withCommit m1 [b0, h1] "Merge"
                                }
                    }
        report <- reportOf $ fstOf $ finishOn atTip input7
        map (.baseMove) (toList report.pulls) @?= [BaseUnchanged m1]
        pullFinishExit report @?= Done
    , testCase "a base with commits origin/<base> lacks is left as it is, diverged; exit 1" $ do
        let diverged =
                world7
                    { checkout =
                        Just
                            (checkoutOf world7)
                                { localBranches = Map.fromList [(main', x1), (topic, h1)]
                                , graph = withCommit x1 [b0] "Local base"
                                }
                    }
            (answer, _, calls) = finishOn diverged input7
        report <- reportOf answer
        map (.baseMove) (toList report.pulls) @?= [BaseDiverged BaseDivergedData {local = x1, remote = m1}]
        assertEqual "no move" [] [() | FastForwarded _ <- calls]
        pullFinishExit report @?= SubjectFailed
    , testCase "a base the remote deleted: that pull request reads not on the remote, the other done; exit 1" $ do
        let pullWithMerge9 = mergedPull (PullNumber 9) (branch "other") stack ""
            stale = Map.insert stack b0 (checkoutOf world7).remoteBranches
            deleted =
                world7
                    { pullsWithMerge = Map.insert (repository, PullNumber 9) pullWithMerge9 world7.pullsWithMerge
                    , checkout = Just (checkoutOf world7) {remoteBranches = stale}
                    }
            (answer, after, _) =
                finishOn deleted $ inputWith Post [scratchPattern "msg*.txt"] (PullNumber 7 :| [PullNumber 9])
        report <- reportOf answer
        [(entry.number, entry.mergeProof, entry.baseMove) | entry <- toList report.pulls, entry.number == PullNumber 9]
            @?= [(PullNumber 9, MergeUnreadableHere $ NoRemoteBase stack, BaseNotOnRemote)]
        [entry.outcome | entry <- toList report.pulls, entry.number == PullNumber 7] @?= [OutcomeDone]
        assertEqual "the deleted base's stale ref pruned" False $ Map.member stack (checkoutOf after).remoteBranches
        pullFinishExit report @?= SubjectFailed
    , testCase
        ( "a second pull request into the same base, with no worktree and no local branch: nothing removed or"
            <> " deleted for it, and the base, moved by the first, not moved again"
        )
        $ do
            let pullWithMerge9 = mergedPull (PullNumber 9) (branch "other") main' ""
                both =
                    world7 {pullsWithMerge = Map.insert (repository, PullNumber 9) pullWithMerge9 world7.pullsWithMerge}
                (answer, _, calls) =
                    finishOn both $ inputWith Post [scratchPattern "msg*.txt"] (PullNumber 7 :| [PullNumber 9])
            report <- reportOf answer
            map (.outcome) (toList report.pulls) @?= [OutcomeDone, OutcomeDone]
            [named | DeletedBranch named <- calls] @?= [topic]
            [() | FastForwarded _ <- calls] @?= [()]
    , testCase
        ( "a stacked pull request whose base an earlier one deleted: the base read again before its writes,"
            <> " no local base, nothing moved; exit 0"
        )
        $ do
            -- 9's base is 7's head, topic, which 7's close-out deletes; GitHub kept topic at m1.
            let stacked = mergedPull (PullNumber 9) (branch "child") topic ""
                both =
                    withUpstream (Map.fromList [(main', m1), (topic, m1)]) $
                        world7 {pullsWithMerge = Map.insert (repository, PullNumber 9) stacked world7.pullsWithMerge}
                (answer, after, calls) =
                    finishOn both $ inputWith Post [scratchPattern "msg*.txt"] (PullNumber 7 :| [PullNumber 9])
            report <- reportOf answer
            assertEqual
                "both done, 9's base read with no local branch"
                [(PullNumber 7, OutcomeDone), (PullNumber 9, OutcomeDone)]
                [(entry.number, entry.outcome) | entry <- toList report.pulls]
            assertEqual
                "9's base move re-read"
                [NoLocalBase]
                [entry.baseMove | entry <- toList report.pulls, entry.number == PullNumber 9]
            assertEqual "no fast-forward of the deleted base" [] [at | FastForwarded at <- calls, at.branch == topic]
            assertEqual "no ref move of the deleted base" [] [named | MovedBranchRef named <- calls, named == topic]
            assertEqual "the deleted base stays deleted" Nothing $ Map.lookup topic (checkoutOf after).localBranches
            pullFinishExit report @?= Done
    , testCase
        ( "a base an earlier pull request checked out in the main checkout: the later one fast-forwards it"
            <> " there, never by its ref"
        )
        $ do
            -- 7's head is in the main checkout and in /wt/again, so git declines 7's deletion and its
            -- base move is not reached; the main checkout is on main by then.
            let other = mergedPull (PullNumber 9) (branch "other") main' ""
                both =
                    world7
                        { pullsWithMerge = Map.insert (repository, PullNumber 9) other world7.pullsWithMerge
                        , checkout =
                            Just
                                (checkoutOf world7)
                                    { currentBranch = Just topic
                                    , headSha = h1
                                    , worktrees = [linkedWith "/wt/again" h1 []]
                                    }
                        }
                (answer, after, calls) =
                    finishOn both (inputFrom "/w") {numbers = PullNumber 7 :| [PullNumber 9]}
            report <- reportOf answer
            assertEqual
                "9 done"
                [OutcomeDone]
                [entry.outcome | entry <- toList report.pulls, entry.number == PullNumber 9]
            assertEqual "no ref move of the checked-out base" [] [named | MovedBranchRef named <- calls]
            assertEqual
                "the fast-forward in the main checkout that has the base"
                [GitWriteAtData {worktree = "/w", branch = main'}]
                [at | FastForwarded at <- calls]
            assertEqual "the base at the remote's tip" (Just m1) $ Map.lookup main' (checkoutOf after).localBranches
    , testCase
        ( "a later pull request the branch proof keeps: its base moved in the main checkout an earlier one"
            <> " switched to it, never by its ref"
        )
        $ do
            -- 7's head is in the main checkout and in /wt/again, so git declines 7's deletion; 9's branch is one
            -- local commit past its head, which the branch proof keeps.
            let other = branch "otherhead"
                kept = mergedPull (PullNumber 9) other main' ""
                both =
                    world7
                        { pullsWithMerge = Map.insert (repository, PullNumber 9) kept world7.pullsWithMerge
                        , checkout =
                            Just
                                (checkoutOf world7)
                                    { currentBranch = Just topic
                                    , headSha = h1
                                    , worktrees = [linkedWith "/wt/again" h1 []]
                                    , localBranches = Map.insert other l1 (checkoutOf world7).localBranches
                                    , graph = withCommit l1 [h1] "Local work"
                                    }
                        }
                (answer, _, calls) = finishOn both (inputFrom "/w") {numbers = PullNumber 7 :| [PullNumber 9]}
            report <- reportOf answer
            assertEqual
                "9 kept by its branch proof"
                [OutcomeKept KeptByBranchProof]
                [entry.outcome | entry <- toList report.pulls, entry.number == PullNumber 9]
            assertEqual "no ref move of the checked-out base" [] [named | MovedBranchRef named <- calls]
            assertEqual
                "the fast-forward in the main checkout"
                [GitWriteAtData {worktree = "/w", branch = main'}]
                [at | FastForwarded at <- calls]
    , testCase
        ( "an integration branch's child finished first: the parent's branch, moved by the child's base move,"
            <> " proved again and deleted; exit 0"
        )
        $ do
            -- 7 is child into stack; 9 is stack into main, its head at stack's remote tip m1. Local stack at b0,
            -- in no worktree, moves by its ref for 7, so 9 proves it again on m1.
            let (answer, after, calls) = finishOn (integrationWorld m1) integrationInput
            report <- reportOf answer
            assertEqual
                "both done"
                [(PullNumber 7, OutcomeDone), (PullNumber 9, OutcomeDone)]
                [(entry.number, entry.outcome) | entry <- toList report.pulls]
            assertEqual
                "9's branch proof read again on the tip 7's base move set"
                [BranchCarried m1]
                [entry.branchProof | entry <- toList report.pulls, entry.number == PullNumber 9]
            assertEqual "stack moved by its ref for 7" [stack] [named | MovedBranchRef named <- calls]
            assertEqual "child, then stack, deleted" [child, stack] [named | DeletedBranch named <- calls]
            assertEqual "stack gone" Nothing $ Map.lookup stack (checkoutOf after).localBranches
            pullFinishExit report @?= Done
    , testCase
        ( "a tip the run's own base move set that the head does not carry: kept by the branch proof, the"
            <> " branch kept, the base still moved; exit 1"
        )
        $ do
            -- As above, with 9's head at h1, which m1, the tip 7's base move sets, is past.
            let (answer, _, calls) = finishOn (integrationWorld h1) integrationInput
            report <- reportOf answer
            assertEqual
                "9 kept by its branch proof read again"
                [OutcomeKept KeptByBranchProof]
                [entry.outcome | entry <- toList report.pulls, entry.number == PullNumber 9]
            assertEqual "only child deleted" [child] [named | DeletedBranch named <- calls]
            assertEqual
                "9's base fast-forwarded in the main checkout"
                [GitWriteAtData {worktree = "/w", branch = main'}]
                [at | FastForwarded at <- calls]
            pullFinishExit report @?= SubjectFailed
    , testCase
        ( "the main checkout switched by the first onto the later one's head: the later one switches it to"
            <> " its own base and deletes its branch; exit 0"
        )
        $ do
            -- The main checkout is on child; 7 is child into stack, 9 is stack into main, stack at its
            -- remote tip m1, so 7's base move is unchanged.
            let switched =
                    integrationWorld m1
                        & \world ->
                            world
                                { checkout =
                                    Just
                                        (checkoutOf world)
                                            { currentBranch = Just child
                                            , headSha = h1
                                            , localBranches = Map.fromList [(main', b0), (child, h1), (stack, m1)]
                                            }
                                }
                (answer, _, calls) = finishOn switched integrationInput
            report <- reportOf answer
            assertEqual
                "both done"
                [(PullNumber 7, OutcomeDone), (PullNumber 9, OutcomeDone)]
                [(entry.number, entry.outcome) | entry <- toList report.pulls]
            assertEqual
                "9's step read now: the main checkout's switch"
                [SwitchMain "/w"]
                [entry.worktree | entry <- toList report.pulls, entry.number == PullNumber 9]
            assertEqual "7's switch, then 9's" [stack, main'] [at.branch | SwitchedBranch at <- calls]
            assertEqual "child, then stack, deleted" [child, stack] [named | DeletedBranch named <- calls]
            assertEqual
                "main fast-forwarded in the main checkout"
                [GitWriteAtData {worktree = "/w", branch = main'}]
                [at | FastForwarded at <- calls]
            pullFinishExit report @?= Done
    , testCase
        ( "two pull requests of one head: the second's copy, removal and deletion read as made by the first;"
            <> " no copies listed for it"
        )
        $ do
            let sameHead = mergedPull (PullNumber 9) topic dev ""
                both =
                    withUpstream (Map.fromList [(main', m1), (dev, m1)]) $
                        world7 {pullsWithMerge = Map.insert (repository, PullNumber 9) sameHead world7.pullsWithMerge}
                (answer, _, calls) =
                    finishOn both $ inputWith Post [scratchPattern "msg*.txt"] (PullNumber 7 :| [PullNumber 9])
            report <- reportOf answer
            assertEqual "both done" [OutcomeDone, OutcomeDone] $ map (.outcome) (toList report.pulls)
            assertEqual "one removal" ["/wt/topic"] [path | RemovedWorktree path <- calls]
            assertEqual "one deletion" [topic] [named | DeletedBranch named <- calls]
            assertEqual
                "no copies for the second"
                [Nothing]
                [entry.copies | entry <- toList report.pulls, entry.number == PullNumber 9]
    , testCase
        ( "two pull requests of one head in the main checkout into two bases: the second reads its head in no"
            <> " worktree, its branch deleted by the first; exit 0"
        )
        $ do
            let sameHead = mergedPull (PullNumber 9) topic dev ""
                both =
                    withUpstream (Map.fromList [(main', m1), (dev, m1)]) $
                        world7
                            { pullsWithMerge = Map.insert (repository, PullNumber 9) sameHead world7.pullsWithMerge
                            , checkout =
                                Just (checkoutOf world7) {currentBranch = Just topic, headSha = h1, worktrees = []}
                            }
                (answer, _, calls) = finishOn both (inputFrom "/w") {numbers = PullNumber 7 :| [PullNumber 9]}
            report <- reportOf answer
            assertEqual
                "9 done, its head read in no worktree"
                [(OutcomeDone, NoWorktree)]
                [(entry.outcome, entry.worktree) | entry <- toList report.pulls, entry.number == PullNumber 9]
            assertEqual "one switch, the first's" [main'] [at.branch | SwitchedBranch at <- calls]
            assertEqual "one deletion, the first's" [topic] [named | DeletedBranch named <- calls]
            pullFinishExit report @?= Done
    , testCase "git declining the branch's deletion ends that pull request, the base unmoved; exit 1" $ do
        -- The branch is checked out in a second worktree, which is why git declines its deletion.
        let checkedOutTwice =
                world7 {checkout = Just (checkoutOf world7) {worktrees = [linked7, linkedWith "/wt/again" h1 []]}}
            (answer, _, calls) = finishOn checkedOutTwice input7
        report <- reportOf answer
        map (.outcome) (toList report.pulls)
            @?= [ OutcomeDeclined
                    StepDeclinedData
                        { step = StepDeleteBranch
                        , output =
                            GitDeclinedData
                                { code = exitCode 1
                                , stderr = "error: cannot delete branch 'topic' used by worktree at '/wt/again'\n"
                                , stdout = ""
                                }
                        }
                ]
        assertEqual "no fast-forward" [] [() | FastForwarded _ <- calls]
        pullFinishExit report @?= SubjectFailed
    , testCase "a head branch GitHub kept is named, never deleted on the remote; its local branch still goes" $ do
        let kept = withUpstream (Map.fromList [(main', m1), (topic, h1)]) world7
            (answer, _, calls) = finishOn kept input7
        report <- reportOf answer
        map (.remoteHead) (toList report.pulls) @?= [HeadKeptOnRemote]
        assertEqual "the local branch deleted" [topic] [named | DeletedBranch named <- calls]
    ]


-- | The failures before and after a write.
failureTests :: [TestTree]
failureTests =
    [ testCase "GitHub refusing the first write, a tick, exits 3 with nothing written" $ do
        let refusing = world7 {failOn = refusedTick}
        stopped <- failureOf $ fstOf $ finishOn refusing input7
        stopped.writes @?= []
        pullFinishErrorExit stopped @?= Refused
    , testCase "an issue read back without its tick exits 5, the write named" $ do
        let other = world7 {issueReads = Map.fromList [((repository, IssueNumber 34), [issue34, issue34])]}
        stopped <- failureOf $ fstOf $ finishOn other input7
        stopped.failure @?= PullFinishTickReadBack (IssueNumber 34)
        stopped.writes @?= [TicksWritten $ IssueNumber 34]
        pullFinishErrorExit stopped @?= ReadBackDiffers
    , testCase "a scratch file still there after its removal exits 5, rm -f next while no cd line is due" $ do
        let staying = world7 {removeRefused = (== "/wt/topic/msg.txt")}
        stopped <- failureOf $ fstOf $ finishOn staying input7
        stopped.failure @?= PullFinishFileStayed "/wt/topic/msg.txt"
        stopped.cd @?= Nothing
        pullFinishErrorExit stopped @?= ReadBackDiffers
        let stop = pullFinishStop "pr finish" Nothing stopped
        assertEqual "the next line removes the file" (Just (NextCommand "rm -f '/wt/topic/msg.txt'")) stop.next
    , testCase
        ( "a failure after a removal, a second pull request's scratch file left after its removal: the cd line"
            <> " next, the rm -f and the writes in its why"
        )
        $ do
            let other = branch "otherhead"
                second = mergedPull (PullNumber 9) other main' ""
                otherTree =
                    FakeWorktree
                        { path = "/wt/other"
                        , branch = Just other
                        , head = h1
                        , rows = [untracked "msg.txt"]
                        , busy = Nothing
                        }
                both =
                    world7
                        { pullsWithMerge = Map.insert (repository, PullNumber 9) second world7.pullsWithMerge
                        , disk = Map.insert "/wt/other/msg.txt" "draft\n" world7.disk
                        , removeRefused = (== "/wt/other/msg.txt")
                        , checkout =
                            Just
                                (checkoutOf world7)
                                    { worktrees = [linked7, otherTree]
                                    , localBranches = Map.insert other h1 (checkoutOf world7).localBranches
                                    }
                        }
            stopped <-
                failureOf $
                    fstOf $
                        finishOn both $
                            inputWith Post [scratchPattern "msg*.txt"] (PullNumber 7 :| [PullNumber 9])
            stopped.failure @?= PullFinishFileStayed "/wt/other/msg.txt"
            assertEqual "the first's removal among the writes" True (WorktreeRemoved "/wt/topic" `elem` stopped.writes)
            stopped.cd @?= Just "/w"
            pullFinishErrorExit stopped @?= ReadBackDiffers
            let stop = pullFinishStop "pr finish" Nothing stopped
            stop.next @?= Just (NextCommand "cd '/w'")
            assertContains "remove it with rm -f '/wt/other/msg.txt'" stop.why
            assertContains "the worktree /wt/topic removed" stop.why
    , testCase "a pull request GitHub does not have exits 2" $ do
        stopped <- failureOf $ fstOf $ finishOn world7 (inputWith Post [scratchPattern "msg*.txt"] (PullNumber 8 :| []))
        stopped.failure
            @?= PullFinishGitHubUnread (NotFound $ apiPath ["repos", "example-org", "example-repo", "pulls", "8"])
        pullFinishErrorExit stopped @?= UsageError
    , testCase "a refused fetch exits 6 with doctor next, nothing written" $ do
        let refused = world7 {checkout = Just (checkoutOf world7) {fetchRefused = Just "fatal: no route"}}
            (answer, _, calls) = finishOn refused input7
        stopped <- failureOf answer
        stopped.failure
            @?= PullFinishWorktreeGitFailed
                ( WorktreeGitExited
                    WorktreeExitedData {read = ReadPullFetch, code = exitCode 128, line = "fatal: no route"}
                )
        stopped.writes @?= []
        pullFinishErrorExit stopped @?= Unreachable
        let stop = pullFinishStop "pr finish" Nothing stopped
        assertEqual "the stop names the fetch" "the fetch from origin failed" stop.what
        assertEqual "nothing written to GitHub" [] [() | ReplacedIssueBody _ <- calls]
    ]


-- | The text and the stop lines.
textTests :: [TestTree]
textTests =
    [ testCase "the text: the verdict, the items, the tick's line and the cd line last, in plain ASCII" $ do
        report <- reportOf $ fstOf $ finishOn world7 input7
        let text = renderPullFinish report
        assertPlainAscii text
        T.lines text & take 2 & (@?= ["OK: 1 done", "#7 done"])
        assertContains "  merge proof: d10000000000 is on origin/main\n" text
        assertContains "  branch proof: topic at c10000000000 carried by the pull request, deleted\n" text
        assertContains "  worktree: /wt/topic removed\n" text
        assertContains "  scratch: /wt/topic/msg.txt -> /s/-w/finished/7/msg.txt copied and removed\n" text
        assertContains "  ignored: build/ (removed with the worktree, uncopied)\n" text
        assertContains "  base: main fast-forward b00000000000 -> d10000000000, moved\n" text
        assertContains "issue #34 ticks: body replaced and read back\n" text
        assertContains "  line 4: - [x] Tick the box it finished (#7)\n" text
        T.lines text & last & (@?= "next: cd '/w'")
    , testCase "each item says what became of it: removed before a declined deletion, kept under a proof" $ do
        let twice = world7 {checkout = Just (checkoutOf world7) {worktrees = [linked7, linkedWith "/wt/again" h1 []]}}
        declined <- reportOf $ fstOf $ finishOn twice input7
        assertContains "  worktree: /wt/topic removed\n" $ renderPullFinish declined
        kept <- reportOf $ fstOf $ finishOn ahead7 input7
        assertContains "  worktree: /wt/topic kept\n" $ renderPullFinish kept
    , testCase
        ( "a branch reused for a follow-up: the earlier pull request says what it kept, the later what it"
            <> " removed, whichever number is older"
        )
        $ do
            -- One head, topic at l1 in /wt/topic: the pull request merged at h1 is kept by its branch proof,
            -- the one merged at l1 removes the worktree and deletes the branch.
            let atHead sha = withHead PullHead {branch = topic, sha}
                reused olderHead newerHead =
                    ahead7
                        { pullsWithMerge =
                            Map.fromList
                                [ ((repository, PullNumber 7), atHead olderHead pullWithMerge7)
                                , ((repository, PullNumber 9), atHead newerHead pull9)
                                ]
                        }
                pull9 = mergedPull (PullNumber 9) topic main' ""
                both = inputWith Post [scratchPattern "msg*.txt"] (PullNumber 7 :| [PullNumber 9])
                textOf world = renderPullFinish <$> reportOf (fstOf $ finishOn world both)
                keptLine number =
                    "#"
                        <> number
                        <> " kept by the branch proof: this pull request removed none of its worktree, scratch files"
                        <> " or branch"
            keptFirst <- textOf $ reused h1 l1
            assertContains (keptLine "7") keptFirst
            assertContains "#9 done" keptFirst
            assertContains "  worktree: /wt/topic removed" keptFirst
            assertNotContains "its worktree, scratch files and branch kept" keptFirst
            keptLast <- textOf $ reused l1 h1
            assertContains "#7 done" keptLast
            assertContains "  worktree: /wt/topic removed" keptLast
            assertContains (keptLine "9") keptLast
            assertNotContains "its worktree, scratch files and branch kept" keptLast
    , testCase "the verdict names a base left as it is, an unreadable proof reads FAIL" $ do
        let held =
                world7 {checkout = Just (checkoutOf world7) {status = [StatusRow Modified Unmodified "a.txt" Nothing]}}
        report <- reportOf $ fstOf $ finishOn held input7
        take 1 (T.lines $ renderPullFinish report) @?= ["FAIL: 1 base left as it is"]
        let absent = world7 {checkout = Just (checkoutOf world7) {remoteObjects = Map.empty}}
        unreadable <- reportOf $ fstOf $ finishOn absent input7
        assertContains "  merge proof: FAIL unreadable, " $ renderPullFinish unreadable
    , testCase "the dry run's verdict names the fetch's refs and FETCH_HEAD as the only things written" $ do
        report <- reportOf $ fstOf $ finishOn world7 (inputWith DryRun [scratchPattern "msg*.txt"] (PullNumber 7 :| []))
        take 1 (T.lines $ renderPullFinish report)
            @?= ["OK: dry run, nothing written but the fetch's remote-tracking refs and FETCH_HEAD; 1 planned"]
    , testCase "the copies' dir is listed only where a copy was made or is planned" $ do
        let copy = ScratchCopy {path = "/wt/topic/msg.txt", copy = "/c/msg.txt"}
            copies = Just ScratchCopies {dir = "/c", files = copy :| []}
            textOf outcome = renderPullFinish $ withEntries (entry7 {copies, outcome} :| []) (report7 Post)
        assertContains "  copies: /c\n" $ textOf OutcomeDone
        assertNotContains "copies:" $ textOf (OutcomeKept KeptByBranchProof)
        assertNotContains "copies:" $ textOf (OutcomeKept KeptByMergeProof)
        assertContains "  copies: /c\n" $
            textOf (OutcomeDeclined StepDeclinedData {step = StepRemoveWorktree, output = declinedOutput})
    , testCase "every outcome's first line, its worktree's and its base's words, by enumeration" $ do
        let declinedAt step = StepDeclinedData {step, output = declinedOutput}
            cases =
                [ (Post, OutcomeDone, "#7 done", "worktree: /wt/topic removed", ", moved")
                , (DryRun, OutcomePlanned, "#7 planned", "worktree: /wt/topic to remove", ", to move")
                ,
                    ( Post
                    , OutcomeKept KeptByMergeProof
                    , "#7 kept by the merge proof: nothing local written"
                    , "worktree: /wt/topic kept"
                    , ", not moved"
                    )
                ,
                    ( Post
                    , OutcomeKept KeptByBranchProof
                    , "#7 kept by the branch proof: this pull request removed none of its worktree, scratch"
                        <> " files or branch"
                    , "worktree: /wt/topic kept"
                    , ", moved"
                    )
                ,
                    ( DryRun
                    , OutcomeKept KeptByBranchProof
                    , "#7 kept by the branch proof: this pull request removed none of its worktree, scratch"
                        <> " files or branch"
                    , "worktree: /wt/topic kept"
                    , ", to move"
                    )
                ,
                    ( Post
                    , OutcomeKeptBaseDeclined declinedOutput
                    , "#7 kept by the branch proof, then git declined the base's fast-forward"
                    , "worktree: /wt/topic kept"
                    , ", not moved: git declined it"
                    )
                ,
                    ( Post
                    , OutcomeDeclined $ declinedAt StepRemoveWorktree
                    , "#7 declined: git declined the worktree's removal"
                    , "worktree: /wt/topic not removed: git declined its removal"
                    , ", not moved, an earlier write declined"
                    )
                ,
                    ( Post
                    , OutcomeDeclined $ declinedAt StepDeleteBranch
                    , "#7 declined: git declined the branch's deletion"
                    , "worktree: /wt/topic removed"
                    , ", not moved, an earlier write declined"
                    )
                ,
                    ( Post
                    , OutcomeDeclined $ declinedAt StepMoveBase
                    , "#7 declined: git declined the base's fast-forward"
                    , "worktree: /wt/topic removed"
                    , ", not moved: git declined it"
                    )
                ,
                    ( Post
                    , OutcomeMoved $
                        MovedWorktree WorktreeMovedData {head = topic, planned = Just "/wt/topic", now = Nothing}
                    , "#7 stopped: something other than this run moved the head topic (in /wt/topic at the plan,"
                        <> " now in no worktree); nothing local written"
                    , "worktree: /wt/topic not removed, stopped"
                    , ", not moved, stopped"
                    )
                ]
        forM_ cases $ \(mode, outcome, heading, worktreeLine, baseFate) -> do
            let text = renderPullFinish $ withEntries (entry7 {outcome} :| []) (report7 mode)
            assertEqual ("the block's first line of " <> show outcome) [heading] (take 1 $ drop 1 $ T.lines text)
            assertContains ("  " <> worktreeLine <> "\n") text
            assertContains ("d10000000000" <> baseFate <> "\n") text
    , testCase "the main checkout's switch by its fate, and a switch git declined" $ do
        let switched = entry7 {worktree = SwitchMain "/w", copies = Nothing, ignored = []}
            textOf outcome = renderPullFinish $ withEntries (switched {outcome} :| []) (report7 Post)
        assertContains "  worktree: the main checkout /w switched to main\n" $ textOf OutcomeDone
        assertContains "  worktree: the main checkout /w not switched: git declined the switch to main\n" $
            textOf (OutcomeDeclined StepDeclinedData {step = StepSwitch, output = declinedOutput})
        assertContains "  git exited 128:\n    fatal: no\n" $
            textOf (OutcomeDeclined StepDeclinedData {step = StepSwitch, output = declinedOutput})
    , testCase "every fate's words for the scratch file, the ignored entry, the deletion and the switch" $ do
        let copy = ScratchCopy {path = "/wt/topic/msg.txt", copy = "/c/msg.txt"}
            full = entry7 {copies = Just ScratchCopies {dir = "/c", files = copy :| []}, ignored = ["build/"]}
            declinedAt step = OutcomeDeclined StepDeclinedData {step, output = declinedOutput}
            moved = OutcomeMoved $ MovedBranch TipMovedData {branch = topic, planned = h1, now = m1}
            textOf mode entry outcome = renderPullFinish $ withEntries (entry {outcome} :| []) (report7 mode)
            removal mode = textOf mode full
            switch mode = textOf mode full {worktree = SwitchMain "/w", copies = Nothing, ignored = []}
            cases =
                [ (removal Post OutcomeDone, ["msg.txt copied and removed", "build/ (removed with the worktree,"])
                , (removal Post OutcomeDone, ["carried by the pull request, deleted"])
                , (removal DryRun OutcomePlanned, ["msg.txt to copy and remove", "build/ (to go with the worktree,"])
                , (removal DryRun OutcomePlanned, ["carried by the pull request, to delete"])
                , (switch DryRun OutcomePlanned, ["the main checkout /w to switch to main"])
                , (removal Post (OutcomeKept KeptByMergeProof), ["/c/msg.txt kept\n", "build/ (kept with the"])
                , (removal Post (OutcomeKept KeptByMergeProof), ["carried by the pull request, kept"])
                , (switch Post (OutcomeKept KeptByMergeProof), ["the main checkout /w kept, not switched to main"])
                , (removal Post (declinedAt StepRemoveWorktree), ["build/ (kept with the worktree)"])
                , (removal Post (declinedAt StepRemoveWorktree), ["not deleted, an earlier write declined"])
                , (removal Post (declinedAt StepDeleteBranch), ["not deleted: git declined its deletion"])
                , (removal Post moved, ["/c/msg.txt kept, stopped", "build/ (kept with the worktree)"])
                , (removal Post moved, ["not deleted, stopped", "/wt/topic not removed, stopped"])
                , (switch Post moved, ["the main checkout /w not switched, stopped, to main"])
                ,
                    ( removal Post moved
                    ,
                        [ "#7 stopped: something other than this run moved the branch topic"
                            <> " (c10000000000 at the plan,"
                            <> " now d10000000000)"
                        ]
                    )
                ]
        forM_ cases $ \(text, fragments) -> forM_ fragments $ \fragment -> assertContains fragment text
    , testCase "every issue's tick write in its words: replaced, unchanged, not sent with its request" $ do
        replaced <- reportOf $ fstOf $ finishOn world7 input7
        assertContains "issue #34 ticks: body replaced and read back\n" $ renderPullFinish replaced
        let present =
                world7 {issues = Map.fromList [((repository, IssueNumber 34), presentIssue)]}
            presentIssue = Issue {number = IssueNumber 34, body = ticked34}
        unchanged <- reportOf $ fstOf $ finishOn present input7
        assertContains "issue #34 ticks: every tick present, nothing sent\n" $ renderPullFinish unchanged
        dry <- reportOf $ fstOf $ finishOn world7 dryInput7
        assertContains "issue #34 ticks: not sent (dry run)\n" $ renderPullFinish dry
        assertContains "\nrequest: PATCH " $ renderPullFinish dry
    , testCase "the two proofs' and the base's words, each constructor once" $ do
        let textOf entry = renderPullFinish $ withEntries (entry :| []) (report7 Post)
        assertContains "  merge proof: FAIL d10000000000 is not on origin/main\n" $
            textOf entry7 {mergeProof = MergeNotOnBase m1}
        assertContains "  merge proof: FAIL unreadable, origin/main is not here: the remote has no such base\n" $
            textOf entry7 {mergeProof = MergeUnreadableHere $ NoRemoteBase main'}
        assertContains "  branch proof: no local branch topic\n" $ textOf entry7 {branchProof = NoLocalBranch}
        assertContains
            ( "  branch proof: FAIL topic at e10000000000 holds 1 commit the pull request's head lacks, kept\n"
                <> "    e10000000000 Local work\n"
            )
            $ textOf
                entry7
                    { branchProof =
                        BranchAhead
                            BranchAheadData {tip = l1, commits = [RangeCommit {sha = l1, subject = "Local work"}]}
                    }
        assertContains "  branch proof: FAIL unreadable, the head c10000000000 is not in this clone after the fetch\n" $
            textOf entry7 {branchProof = BranchUnreadable h1}
        assertContains "  base: main at d10000000000, unchanged\n" $ textOf entry7 {baseMove = BaseUnchanged m1}
        assertContains "  base: no local main\n" $ textOf entry7 {baseMove = NoLocalBase}
        assertContains
            "  base: FAIL main at f10000000000 has commits origin/main at d10000000000 lacks, left as it is\n"
            $ textOf entry7 {baseMove = BaseDiverged BaseDivergedData {local = s1, remote = m1}}
        assertContains "  base: FAIL main's worktree /w has a tracked change, left as it is\n" $
            textOf entry7 {baseMove = BaseHeldByChange "/w"}
        assertContains "  base: FAIL origin/main is not here: the remote has no such base\n" $
            textOf entry7 {baseMove = BaseNotOnRemote}
        assertContains "  head: origin/topic kept by GitHub (the tool never deletes a remote branch)\n" $
            textOf entry7 {remoteHead = HeadKeptOnRemote}
    , testCase "the Part of WARN line names the pull request, the issue and the item's form" $ do
        let named = PartOfWithoutTicks {pull = PullNumber 7, issue = IssueNumber 11}
            report = (report7 Post) {partOfWithoutTicks = [named]}
        assertContains
            ( "WARN: pull request #7 is part of issue #11, which no Ticks line of its body names"
                <> " (- Ticks: #11 <the box's opening words>)\n"
            )
            (renderPullFinish report)
    , testCase "every refusal's stop line and next line, by enumeration" $ do
        let modified = StatusRow Modified Unmodified "a.txt" Nothing
            body7 = Just $ NextCommand "agent-session-tools pr body 7 --current"
            cases =
                [ (PullStillOpen, "#7 is still open", Just $ NextCommand "agent-session-tools watch 7 --wait")
                , (PullClosedUnmerged, "#7 was closed without merging", Nothing)
                , (HeadInOtherRepository topic, "#7's head is in another repository", Nothing)
                , (HeadRepositoryGone topic, "#7's head repository is gone", Nothing)
                ,
                    ( LinkedTrackedChange WorktreeRowData {worktree = "/wt", row = modified}
                    , "#7's worktree has a tracked change"
                    , Nothing
                    )
                ,
                    ( UnnamedUntracked UntrackedData {worktree = "/wt", path = "n.txt", setting = PatternsInUse}
                    , "#7's worktree has an untracked file no scratch pattern names: n.txt"
                    , Nothing
                    )
                ,
                    ( ScratchNotAFile ScratchKindData {worktree = "/wt", path = "m.txt", kind = DirectoryPath}
                    , "#7's worktree has a scratch-named path that is not a file: m.txt"
                    , Nothing
                    )
                ,
                    ( SubmoduleCheckedOut WorktreePathData {worktree = "/wt", path = "lib"}
                    , "#7's worktree has the submodule lib checked out"
                    , Nothing
                    )
                , (WorktreeLocked "/wt", "#7's worktree is locked", Nothing)
                ,
                    ( MainTrackedChange WorktreeRowData {worktree = "/w", row = modified}
                    , "the main checkout, which has #7's branch, has a tracked change"
                    , Nothing
                    )
                ,
                    ( BaseInLinkedWorktree BaseInLinkedData {base = main', worktree = "/wt"}
                    , "the base main is checked out in a linked worktree"
                    , Nothing
                    )
                , (TickIssueAbsent wordsData, "#7's Ticks line names issue #34, which GitHub does not have", body7)
                , (TickMatchesNone wordsData, "#7's Ticks line for issue #34 starts no box's text", body7)
                ,
                    ( TickMatchesSeveral TickSeveralData {issue = IssueNumber 34, words = "Ship", lineNumbers = [1, 2]}
                    , "#7's Ticks line for issue #34 starts several boxes' text"
                    , body7
                    )
                ,
                    ( TickTakenElsewhere
                        TickOtherPullData {issue = IssueNumber 34, lineNumber = 2, line = "- [x] S (#3)"}
                    , "#7 names a box of issue #34 ticked already"
                    , body7
                    )
                ,
                    ( TickSharedInRun
                        TickSharedData
                            { issue = IssueNumber 34
                            , lineNumber = 2
                            , line = "- [ ] S"
                            , earlier = PullNumber 3
                            }
                    , "#7 ticks the box of issue #34 that #3 of this run ticks"
                    , body7
                    )
                ]
            wordsData = TickWordsData {issue = IssueNumber 34, words = "Ship"}
        forM_ cases $ \(refusal, what, next) -> do
            let stops =
                    pullFinishRefusalStops
                        "pr finish"
                        Nothing
                        (PullFinishRefusedPull {number = PullNumber 7, refusal} :| [])
            assertEqual ("the what of " <> show refusal) [what] (map (.what) $ toList stops)
            assertEqual ("the next of " <> show refusal) next (NE.last stops).next
            assertPlainAscii $ renderStops stops
        let clearChange = "; stash it, or move the change to another branch, then finish again"
            sitesAndWhys =
                [ ("GitHub", "a close-out follows the merge; watch it until it merges")
                , ("GitHub", "a pull request closed unmerged keeps its worktree and its branch")
                , ("GitHub", "its branch topic is a fork's, which this checkout's origin does not hold")
                ,
                    ( "GitHub"
                    , "GitHub no longer has the repository of its branch topic, so the branch is no branch of this"
                        <> " checkout's origin"
                    )
                , ("/wt", clearChange)
                ,
                    ( "/wt"
                    , "git declines to remove a worktree with an untracked file, and the tool never forces it; move it"
                        <> " out, or name it in the profile's [scratch] patterns"
                    )
                , ("/wt", "it is a directory; only a plain or an executable file is copied aside, so move it out")
                ,
                    ( "/wt"
                    , "git removes such a worktree only with --force, which the tool never gives; git submodule deinit"
                        <> " it, then finish again"
                    )
                ,
                    ( "/wt"
                    , "git refuses to remove a locked worktree; git worktree unlock it if the lock is yours, then"
                        <> " finish again"
                    )
                , ("/w", clearChange)
                ,
                    ( "/wt"
                    , "the main checkout has #7's branch and cannot switch to the base while another worktree has it;"
                        <> " switch that worktree off the base, then finish again"
                    )
                , ("GitHub", "mend the line's number in the pull request's body")
                , ("GitHub", "no box of issue #34 starts with \"Ship\"; mend the line in the pull request's body")
                , ("GitHub", "the boxes on lines 1, 2 start with \"Ship\"; name more of the box's words")
                ,
                    ( "GitHub"
                    , "line 2 reads - [x] S (#3), which does not end with (#7); drop #7's Ticks line for issue #34 or"
                        <> " name another box"
                    )
                , ("GitHub", "line 2 reads - [ ] S; one pull request ticks a box, so drop one of the two Ticks lines")
                ]
            refusedOne refusal = PullFinishRefusedPull {number = PullNumber 7, refusal} :| []
            stopOf refusal = NE.head $ pullFinishRefusalStops "pr finish" Nothing $ refusedOne refusal
        assertEqual "a site and a why for every refusal" (length cases) (length sitesAndWhys)
        forM_ (zip cases sitesAndWhys) $ \((refusal, _, _), (site, why)) -> do
            assertEqual ("the site of " <> show refusal) site (stopOf refusal).site
            assertContains why (stopOf refusal).why
        assertContains
            "the profile in use names no [scratch] pattern, so no untracked file is a scratch file; move it out, or"
            (stopOf $ UnnamedUntracked UntrackedData {worktree = "/wt", path = "n.txt", setting = NoPatternInUse}).why
    , testCase "every failure's exit and stop line, before and after a write, by enumeration" $ do
        let gitExited =
                WorktreeGitExited WorktreeExitedData {read = ReadRevision, code = exitCode 128, line = "fatal: x"}
            cases =
                [ (PullFinishGitHubUnread (NotFound $ apiPath ["repos"]), UsageError, "GitHub could not be read")
                ,
                    ( PullFinishTickWriteFailed TickWriteData {issue = IssueNumber 34, failure = tickRefusal}
                    , Refused
                    , "GitHub refused the write of issue #34's ticks; nothing of it was written"
                    )
                , (PullFinishTickReadBack (IssueNumber 34), ReadBackDiffers, "issue #34 read back without every tick")
                , (PullFinishWorktreeGitFailed gitExited, Unreachable, "git could not answer")
                ,
                    ( PullFinishFileFailed FileFailure {path = "/wt/m.txt", problem = Missing}
                    , Unreachable
                    , "a scratch file could not be read, copied or removed"
                    )
                , (PullFinishFileStayed "/wt/m.txt", ReadBackDiffers, "a scratch file is still there after its removal")
                , (PullFinishGitFailed (GitUnavailable $ ProgramNotFound "git"), Unreachable, "git could not answer")
                ,
                    ( PullFinishTickWriteFailed
                        TickWriteData {issue = IssueNumber 34, failure = NotFound $ apiPath ["repos"]}
                    , UsageError
                    , "GitHub would not take the write of issue #34's ticks; nothing of it was written"
                    )
                ,
                    ( PullFinishTickWriteFailed TickWriteData {issue = IssueNumber 34, failure = ServerError 502}
                    , Unreachable
                    , "GitHub did not answer the write of issue #34's ticks; it may have landed"
                    )
                ]
        forM_ cases $ \(failure, exit, what) -> do
            let before = PullFinishError {failure, writes = [], cd = Nothing}
                afterWrite = PullFinishError {failure, writes = [TicksWritten $ IssueNumber 34], cd = Nothing}
            assertEqual ("the exit of " <> show failure) exit (pullFinishErrorExit before)
            assertEqual ("the exit after a write of " <> show failure) ReadBackDiffers (pullFinishErrorExit afterWrite)
            assertContains what (pullFinishStop "pr finish" Nothing before).what
            assertContains ("the run wrote, then " <> what) (pullFinishStop "pr finish" Nothing afterWrite).what
            assertContains "written so far: the ticks of issue #34" (pullFinishStop "pr finish" Nothing afterWrite).why
    , testCase "every write kind's words in a stop after writes, by enumeration" $ do
        let writes =
                [ (TicksWritten $ IssueNumber 34, "the ticks of issue #34")
                , (ScratchCopied "/s/finished/7/msg.txt", "the copy /s/finished/7/msg.txt")
                , (ScratchRemoved "/wt/topic/msg.txt", "the removal of /wt/topic/msg.txt")
                , (WorktreeRemoved "/wt/topic", "the worktree /wt/topic removed")
                , (MainSwitched main', "the main checkout switched to main")
                , (BranchDeleted topic, "the branch topic deleted")
                , (BaseMoved main', "the base main moved")
                ]
            readBack = PullFinishTickReadBack (IssueNumber 35)
            stopped = PullFinishError {failure = readBack, writes = map fst writes, cd = Nothing}
            stop = pullFinishStop "pr finish" Nothing stopped
        forM_ writes $ \(write, words') ->
            assertEqual ("the words of " <> show write) True (words' `T.isInfixOf` stop.why)
    , testCase "the refusal stops: one per refusal, the next line once on the last" $ do
        let refusals =
                PullFinishRefusedPull {number = PullNumber 3, refusal = PullClosedUnmerged}
                    :| [PullFinishRefusedPull {number = PullNumber 7, refusal = PullStillOpen}]
            text = renderStops $ pullFinishRefusalStops "pr finish" Nothing refusals
        assertPlainAscii text
        assertContains "agent-session-tools: pr finish: #3 was closed without merging (GitHub)" text
        assertContains "agent-session-tools: pr finish: #7 is still open (GitHub)" text
        length (filter ("next: " `T.isPrefixOf`) $ T.lines text) @?= 1
        assertNotContains "next: agent-session-tools watch 3" text
    ]


-- | A run of the finish on the world, the issue writes' interpreter the
-- one the mode picks: what it answered, the world after it, and the calls.
finishOn :: World -> PullFinishInput -> (Answer, World, [FakeCall])
finishOn held input = case input.mode of
    Post -> runWith runIssueWritesFake
    DryRun -> runWith runIssueWritesDryRun
  where
    runWith writes =
        runPureEff $
            runFake held $
                runFilesFake $
                    runGitFake $
                        runGitWorktreeFake $
                            runPullsFake $
                                runIssuesFake $
                                    writes $
                                        finishPulls input


-- | Issue 34's write refused as a 401 or 403 would; any other call
-- answers.
refusedTick :: FakeCall -> Maybe ApiFailure
refusedTick call = if call == ReplacedIssueBody (IssueNumber 34) then Just tickRefusal else Nothing


-- | GitHub's refusal of a write as a 403 gives it, with no words.
tickRefusal :: ApiFailure
tickRefusal = Challenged Challenge {how = Forbidden, said = Nothing}


-- | What a run of the finish answers.
type Answer = Either PullFinishError (Either (NonEmpty PullFinishRefusedPull) PullFinishReport)


-- | The answer of a run.
fstOf :: (Answer, World, [FakeCall]) -> Answer
fstOf (answer, _, _) = answer


-- | The report of a run, or the case fails.
reportOf :: Answer -> IO PullFinishReport
reportOf answer = assertRight answer >>= either (assertFailure . ("expected a report, got refusals: " <>) . show) pure


-- | The refusals of a run, or the case fails.
refusalsOf :: Answer -> IO (NonEmpty PullFinishRefusedPull)
refusalsOf answer = assertRight answer >>= either pure (assertFailure . ("expected refusals, got a report: " <>) . show)


-- | The error of a run, or the case fails.
failureOf :: Answer -> IO PullFinishError
failureOf = assertLeft


-- | The run's one next line: the refusal stops put it on the last stop,
-- here with no profile named.
runNextLine :: NonEmpty PullFinishRefusedPull -> Maybe NextCommand
runNextLine refusals = lastStop.next
  where
    lastStop = NE.last $ pullFinishRefusalStops "pr finish" Nothing refusals


-- | Whether a call is a GitHub read, which the write lists leave out
-- (the fake logs no git read).
isRead :: FakeCall -> Bool
isRead = \case
    GotPullWithMerge _ -> True
    GotIssue _ -> True
    _ -> False


-- | The input of 7's close-out, run from a directory under its worktree.
input7 :: PullFinishInput
input7 = inputWith Post [scratchPattern "msg*.txt"] (PullNumber 7 :| [])


-- | 7's close-out run from the directory given, the checkout's root.
inputFrom :: FilePath -> PullFinishInput
inputFrom directory =
    PullFinishInput
        { repository
        , root = directory
        , directory
        , numbers = PullNumber 7 :| []
        , scratch = [scratchPattern "msg*.txt"]
        , stateRoot = "/s"
        , mode = Post
        }


-- | The input run from a directory under 7's worktree, in the mode, with
-- the scratch patterns and the numbers.
inputWith :: WriteMode -> [ScratchPattern] -> NonEmpty PullNumber -> PullFinishInput
inputWith mode scratch numbers =
    PullFinishInput
        { repository
        , root = "/wt/topic"
        , directory = "/wt/topic/sub"
        , numbers
        , scratch
        , stateRoot = "/s"
        , mode
        }


-- | The world of 7's close-out.
world7 :: World
world7 =
    emptyWorld
        { pullsWithMerge = Map.fromList [((repository, PullNumber 7), pullWithMerge7)]
        , issues = Map.fromList [((repository, IssueNumber 34), issue34)]
        , disk = Map.fromList [("/wt/topic/msg.txt", "draft\n"), ("/wt/topic/build/out.o", "object\n")]
        , checkout =
            Just
                (fakeCheckout "/w" "git@github.test:example-org/example-repo.git" b0)
                    { currentBranch = Just main'
                    , localBranches = Map.fromList [(main', b0), (topic, h1)]
                    , remoteBranches = Map.fromList [(main', b0), (topic, h1)]
                    , upstream = Map.fromList [(main', m1)]
                    , graph =
                        Map.fromList
                            [ (b0, FakeCommit {parents = [], subject = "First"})
                            , (h1, FakeCommit {parents = [b0], subject = "The change"})
                            ]
                    , remoteObjects =
                        Map.fromList [(m1, FakeCommit {parents = [b0, h1], subject = "Merge pull request #7"})]
                    , worktrees = [linked7]
                    }
        }


-- | 7's world with its branch one local commit past the head, which the
-- branch proof keeps.
ahead7 :: World
ahead7 =
    world7
        { checkout =
            Just
                (checkoutOf world7)
                    { localBranches = Map.fromList [(main', b0), (topic, l1)]
                    , graph = withCommit l1 [h1] "Local work"
                    , worktrees = [linkedWith "/wt/topic" l1 [untracked "msg.txt"]]
                    }
        }


-- | 7's worktree, with its scratch file and its ignored build dir.
linked7 :: FakeWorktree
linked7 = linkedWith "/wt/topic" h1 [untracked "msg.txt", StatusRow Ignored Ignored "build/" Nothing]


-- | A linked worktree on @topic@ at the path, the head and the rows.
linkedWith :: FilePath -> Sha -> [StatusRow] -> FakeWorktree
linkedWith path tip rows = FakeWorktree {path, branch = Just topic, head = tip, rows, busy = Nothing}


-- | Pull request 7 as read for its merge: merged as m1.
pullWithMerge7 :: PullWithMerge
pullWithMerge7 = mergedPull (PullNumber 7) topic main' "Part of #34\n\n- Ticks: #34 Tick the box\n"


-- | A pull request merged as m1, its head branch at h1, into the base,
-- with the body.
mergedPull :: PullNumber -> Branch -> Branch -> Text -> PullWithMerge
mergedPull number headBranch base body =
    PullWithMerge
        { number
        , merge = MergeStateMerged m1
        , head = PullHead {branch = headBranch, sha = h1}
        , headRepository = HeadInBase
        , base
        , body
        }


-- | 7's entry as planned and done, for the render cases.
entry7 :: PullFinishEntry
entry7 =
    PullFinishEntry
        { number = PullNumber 7
        , base = main'
        , head = topic
        , mergeProof = MergeOnBase m1
        , branchProof = BranchCarried h1
        , worktree = RemoveLinked "/wt/topic"
        , copies = Nothing
        , ignored = []
        , baseMove = BaseFastForward BaseFastForwardData {from = b0, to = m1, holder = Just "/w"}
        , remoteHead = HeadGone
        , outcome = OutcomeDone
        }


-- | A report of 7's entry alone, in the mode, for the render cases.
report7 :: WriteMode -> PullFinishReport
report7 mode =
    PullFinishReport
        { mode
        , mainCheckout = "/w"
        , pulls = entry7 :| []
        , issueTicks = []
        , partOfWithoutTicks = []
        , workingDirectoryRemoved = False
        }


-- | A decline's output, for the render cases.
declinedOutput :: GitDeclinedData
declinedOutput = GitDeclinedData {code = exitCode 128, stderr = "fatal: no\n", stdout = ""}


-- | A nonzero exit code.
exitCode :: Int -> NonZeroExit
exitCode code = fromMaybe (error "a decline's code is nonzero") $ parseNonZeroExit code


-- | Issue 34, its body with CRLF line ends.
issue34 :: Issue
issue34 = Issue {number = IssueNumber 34, body = issueBody34}


-- | Issue 35, one box.
issue35 :: Issue
issue35 = Issue {number = IssueNumber 35, body = "- [ ] Ship it\n"}


-- | Issue 34's body as read.
issueBody34 :: Text
issueBody34 =
    "## Acceptance\r\n\r\n- [ ] Read the merged pull request\r\n- [ ] Tick the box it finished\r\n"
        <> "- [x] Read the issue (#3)\r\n\r\n```\r\n- [ ] Tick a fenced box\r\n```\r\n"


-- | Issue 34's body with 7's tick.
ticked34 :: Text
ticked34 = T.replace "- [ ] Tick the box it finished\r" "- [x] Tick the box it finished (#7)\r" issueBody34


-- | The fetch of 7's close-out.
fetch7 :: PullFetchRefs
fetch7 = PullFetchRefs {number = PullNumber 7, base = main', headBranch = topic}


-- | An untracked row.
untracked :: FilePath -> StatusRow
untracked path = StatusRow Untracked Untracked path Nothing


-- | The world's checkout, or the case stops with an error saying so.
checkoutOf :: World -> FakeCheckout
checkoutOf world = fromMaybe (error "the world holds no checkout") world.checkout


-- | 7's read changed.
withPull :: (PullWithMerge -> PullWithMerge) -> World -> World
withPull change world = world {pullsWithMerge = Map.adjust change (repository, PullNumber 7) world.pullsWithMerge}


-- | 7 read with the merge state given.
withMerge :: PullMergeState -> World -> World
withMerge merge = withPull $ \held -> held {merge}


-- | 7's body. The record is built whole, since @body@ is a field of the
-- issue's record too and an update of it alone is ambiguous.
withBody :: Text -> World -> World
withBody body = withPull $ \held ->
    PullWithMerge
        { number = held.number
        , merge = held.merge
        , head = held.head
        , headRepository = held.headRepository
        , base = held.base
        , body
        }


-- | 7's worktree's rows.
withRows :: [StatusRow] -> World -> World
withRows rows world = world {checkout = Just (checkoutOf world) {worktrees = [linkedWith "/wt/topic" h1 rows]}}


-- | A pull request read with another head, built whole, since an update
-- of the field @head@ is ambiguous among the records that have one.
withHead :: PullHead -> PullWithMerge -> PullWithMerge
withHead newHead pull =
    PullWithMerge
        { number = pull.number
        , merge = pull.merge
        , head = newHead
        , headRepository = pull.headRepository
        , base = pull.base
        , body = pull.body
        }


-- | A report with other entries, built whole, since an update of the
-- field @pulls@ is ambiguous among the records that have one.
withEntries :: NonEmpty PullFinishEntry -> PullFinishReport -> PullFinishReport
withEntries pulls report =
    PullFinishReport
        { mode = report.mode
        , mainCheckout = report.mainCheckout
        , pulls
        , issueTicks = report.issueTicks
        , partOfWithoutTicks = report.partOfWithoutTicks
        , workingDirectoryRemoved = report.workingDirectoryRemoved
        }


-- | 7's world's commit graph with one more commit.
withCommit :: Sha -> [Sha] -> Text -> Map.Map Sha FakeCommit
withCommit sha parents subject = Map.insert sha FakeCommit {parents, subject} (checkoutOf world7).graph


-- | The dry run of 7's close-out.
dryInput7 :: PullFinishInput
dryInput7 = inputWith DryRun [scratchPattern "msg*.txt"] (PullNumber 7 :| [])


-- | The remote's branches.
withUpstream :: Map.Map Branch Sha -> World -> World
withUpstream upstream world = world {checkout = Just (checkoutOf world) {upstream}}


-- | The commits the remote holds that the clone lacks.
withCommitsOnRemote :: Map.Map Sha FakeCommit -> World -> World
withCommitsOnRemote remoteObjects world = world {checkout = Just (checkoutOf world) {remoteObjects}}


-- | The branches.
main', topic, stack, dev, child :: Branch
main' = branch "main"
topic = branch "topic"
stack = branch "stack"
dev = branch "dev"
child = branch "child"


-- | The run of 7 and 9 from the main checkout.
integrationInput :: PullFinishInput
integrationInput = (inputFrom "/w") {numbers = PullNumber 7 :| [PullNumber 9]}


-- | An integration branch's world: 7 from @child@ into @stack@, 9 from
-- @stack@ into @main@ with its head at the commit given; the remote's
-- @main@ and @stack@ at m1, the local @stack@ at b0, no linked worktree.
integrationWorld :: Sha -> World
integrationWorld stackHead =
    withUpstream (Map.fromList [(main', m1), (stack, m1)]) $
        world7
            { pullsWithMerge =
                Map.fromList
                    [ ((repository, PullNumber 7), mergedPull (PullNumber 7) child stack "")
                    ,
                        ( (repository, PullNumber 9)
                        , withHead PullHead {branch = stack, sha = stackHead} $ mergedPull (PullNumber 9) stack main' ""
                        )
                    ]
            , checkout =
                Just
                    (checkoutOf world7)
                        { localBranches = Map.fromList [(main', b0), (child, h1), (stack, b0)]
                        , worktrees = []
                        }
            }


-- | The commits, each named with its hash's first two hex digits: the
-- base's first (b0), the head (h1, @c1...@), the merge commit (m1,
-- @d1...@), local commits past the head (l1, @e1...@; l2, @e2...@, a
-- merge of l1 and the side commit s1, @f1...@), a local base apart from
-- the remote's (x1, @a1...@) and a head commit this clone never holds
-- (a9).
b0, h1, m1, l1, l2, s1, x1, a9 :: Sha
b0 = fullSha "b0"
h1 = fullSha "c1"
m1 = fullSha "d1"
l1 = fullSha "e1"
l2 = fullSha "e2"
s1 = fullSha "f1"
x1 = fullSha "a1"
a9 = fullSha "a9"
