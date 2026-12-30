{- | @pr finish@ on the fakes through its public surface, its text and
its stop lines; its pure decisions are
"AgentSessionTools.Pull.Finish.DecisionsTest"'s. The world holds one
checkout at @\/w@ on @main@ at @b0...@ and pull request 7 from @topic@
into @main@, merged as @m1...@ (a merge commit of @b0...@ and the head
@h1...@, which the remote holds and the clone lacks until the fetch),
its branch @topic@ at @h1...@ in the linked worktree @\/wt\/topic@ with
the scratch file @msg.txt@ (the profile's pattern @msg*.txt@) and the
ignored @build\/@; the remote deleted @topic@; its body's @Ticks:@ item
names a box of issue 34, whose body has CRLF line ends. Cases: the whole
run (its golden @pr-finish.json@: the tick first, the copy, the
removal, the deletion, the fast-forward, the @cd@ line), its request
count, the dry run (@pr-finish-dry-run.json@: the tick's request, no
local write); every refusal at once and each alone with its next line;
each proof failing and the base held or diverged; the main checkout
holding the head, switched to the base; git declining the deletion;
the failures before and after a write; the text and the stops.
Coverage gap: the wiring lines that feed the command (the in-use
profile's scratch patterns, the working directory and the state root in
@Console.AgentSessionTools.PullInput@'s @finishInput@) are outside the
suite's reach; their live runs at the close, with the built binary on a
scratch repository: an untracked file only another profile's patterns
name refusing, the @cd@ line printed when the tool runs inside the
worktree it removes, and this run's own pull request finished after its
merge.
-}
module AgentSessionTools.Pull.FinishTest
    ( tests
    ) where

import Control.Monad (forM_)
import Data.Function ((&))
import Data.List.NonEmpty (NonEmpty (..))
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Effectful (runPureEff)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, assertFailure, testCase, (@?=))

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertLeft, assertPlainAscii, assertRight)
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
import AgentSessionTools.Git (StatusLetter (..), StatusRow (..))
import AgentSessionTools.Git.Worktree (ClosingFetch (..))
import AgentSessionTools.GitHub.Effect.IssueWrites (runIssueWritesDryRun)
import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Fake (runIssueWritesFake, runIssuesFake, runPullsFake)
import AgentSessionTools.GitHub.Issue (Issue (..), IssueNumber (..))
import AgentSessionTools.GitHub.Pull (CloseOutStanding (..), PullCloseOut (..), PullHead (..))
import AgentSessionTools.GitHub.Types (Branch, NextCommand (..), PullNumber (..), Sha, apiPath, parseRepository)
import AgentSessionTools.GitHub.Write (WriteMode (..), writeRequestLine)
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Pull.Finish (finishPulls)
import AgentSessionTools.Pull.Finish.Render (renderPullFinish)
import AgentSessionTools.Pull.Finish.Types
    ( BaseMove (..)
    , ClosingOutcome (..)
    , ClosingStep (..)
    , FinishFailure (..)
    , FinishRefusal (..)
    , FinishWrite (..)
    , IssueTicks (..)
    , KeptBy (..)
    , MergeProof (..)
    , MergeUnreadable (..)
    , PullClosing (..)
    , PullFinishError (..)
    , PullFinishInput (..)
    , PullFinishReport (..)
    , RefusedFinish (..)
    , ScratchSetting (..)
    , StepDeclinedData (..)
    , TicksWrite (..)
    , UnnamedIssue (..)
    , UntrackedData (..)
    , WorktreeStep (..)
    , pullFinishErrorExit
    , pullFinishExit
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


-- | The run whole, its request count and its dry run.
commandTests :: [TestTree]
commandTests =
    [ testCase "the whole run: the tick, the copy, the removal, the deletion, the fast-forward, the cd line" $ do
        let (answer, after, calls) = finishOn world7 input7
        report <- reportOf answer
        assertGolden "pr-finish.json" report
        pullFinishExit report @?= Done
        report.cd @?= Just "/w"
        filter (not . isRead) calls
            @?= [ FetchedClosing $ pure fetch7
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
        length (filter isGitHubCall calls) @?= 5
    , testCase "the dry run: every read, the fetch and the tick's request not sent; no local write" $ do
        let (answer, after, calls) = finishOn world7 (inputWith DryRun [scratchPattern "msg*.txt"] (PullNumber 7 :| []))
        report <- reportOf answer
        assertGolden "pr-finish-dry-run.json" report
        pullFinishExit report @?= Done
        report.cd @?= Nothing
        [request | IssueTicks {write = TicksNotSent request} <- report.issueTicks]
            & map writeRequestLine
            & (@?= ["PATCH /repos/example-org/example-repo/issues/34"])
        filter (not . isRead) calls @?= [FetchedClosing $ pure fetch7]
        assertEqual "the scratch file is where it was" (Just "draft\n") $ Map.lookup "/wt/topic/msg.txt" after.disk
        length (filter isGitHubCall calls) @?= 3
    , testCase "a tick already present is unchanged: nothing sent, the read alone" $ do
        let ticked = Issue {number = IssueNumber 34, body = ticked34}
            present = world7 {issues = Map.fromList [((repository, IssueNumber 34), ticked)]}
            (answer, _, calls) = finishOn present input7
        report <- reportOf answer
        map (.write) report.issueTicks @?= [TicksUnchanged]
        [() | ReplacedIssueBody _ <- calls] @?= []
    , testCase "an issue named after Part of with no Ticks line is a WARN, and the run still exits 0" $ do
        let warned = withBody "Part of #34 and Part of #40.\n\n- Ticks: #34 Tick the box\n" world7
        report <- reportOf $ fstOf $ finishOn warned input7
        report.unnamed @?= [UnnamedIssue {pull = PullNumber 7, issue = IssueNumber 40}]
        pullFinishExit report @?= Done
        assertContains "WARN: " $ renderPullFinish report
    ]


-- | The refusals, each beside the run that passes.
refusalTests :: [TestTree]
refusalTests =
    [ testCase "an open pull request is refused, with watch N --wait next" $ do
        refusals <- refusalsOf $ fstOf $ finishOn (withStanding StandingOpen world7) input7
        refusals @?= RefusedFinish {number = PullNumber 7, refusal = PullStillOpen} :| []
        (.next) (NE.last $ pullFinishRefusalStops "pr finish" Nothing refusals)
            @?= Just (NextCommand "agent-session-tools watch 7 --wait")
    , testCase "a pull request closed unmerged is refused, with no next line" $ do
        refusals <- refusalsOf $ fstOf $ finishOn (withStanding StandingClosed world7) input7
        fmap (.refusal) refusals @?= PullClosedUnmerged :| []
        (.next) (NE.last $ pullFinishRefusalStops "pr finish" Nothing refusals) @?= Nothing
    , testCase "a head in another repository is refused" $ do
        let forked = either (error . T.unpack) id $ parseRepository "example-user/example-repo"
        let fromFork = withCloseOut (\held -> held {headRepository = Just forked}) world7
        refusals <- refusalsOf $ fstOf $ finishOn fromFork input7
        fmap (.refusal) refusals @?= HeadInOtherRepository topic :| []
    , testCase "an untracked file no pattern names is refused, saying whether the profile has patterns" $ do
        let stray = withRows [untracked "msg.txt", untracked "notes.txt"] world7
        refusals <- refusalsOf $ fstOf $ finishOn stray input7
        fmap (.refusal) refusals
            @?= UnnamedUntracked UntrackedData {worktree = "/wt/topic", path = "notes.txt", setting = PatternsInUse}
                :| []
        none <- refusalsOf $ fstOf $ finishOn world7 (inputWith Post [] (PullNumber 7 :| []))
        fmap (.refusal) none
            @?= UnnamedUntracked UntrackedData {worktree = "/wt/topic", path = "msg.txt", setting = NoPatternInUse}
                :| []
    , testCase "a tracked change, a scratch-named link, a submodule and a lock refuse at once, in that order" $ do
        let busy =
                world7
                    { links = Map.fromList [("/wt/topic/msg2.txt", "/elsewhere")]
                    , checkout =
                        Just
                            (checkoutOf world7)
                                { lockedWorktrees = ["/wt/topic"]
                                , submodulesIn = Map.fromList [("/wt/topic", ["lib/dep"])]
                                , worktrees =
                                    [ linkedWith
                                        "/wt/topic"
                                        h1
                                        [StatusRow Modified Unmodified "a.txt" Nothing, untracked "msg2.txt"]
                                    ]
                                }
                    }
        refusals <- refusalsOf $ fstOf $ finishOn busy input7
        map (constructorOf . (.refusal)) (NE.toList refusals)
            @?= ["LinkedTrackedChange", "ScratchNotAFile", "SubmoduleCheckedOut", "WorktreeLocked"]
    , testCase "the main checkout holding the head: a tracked change, then the base in a linked worktree, refused" $ do
        let held =
                world7
                    { checkout =
                        Just
                            (checkoutOf world7)
                                { currentBranch = Just topic
                                , status = [StatusRow Modified Unmodified "a.txt" Nothing]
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
        map (constructorOf . (.refusal)) (NE.toList refusals) @?= ["MainTrackedChange", "BaseInLinkedWorktree"]
    , testCase "a Ticks line opening no box, several, or one ticked by another, refused; pr body N --current next" $ do
        let cases = [("- Ticks: #34 No such box\n", "TickMatchesNone"), ("- Ticks: #34 Read\n", "TickMatchesSeveral")]
        forM_ cases $ \(body, expected) -> do
            refusals <- refusalsOf $ fstOf $ finishOn (withBody body world7) input7
            map (constructorOf . (.refusal)) (NE.toList refusals) @?= [expected]
            (.next) (NE.last $ pullFinishRefusalStops "pr finish" Nothing refusals)
                @?= Just (NextCommand "agent-session-tools pr body 7 --current")
        elsewhere <- refusalsOf $ fstOf $ finishOn (withBody "- Ticks: #34 Read the issue\n" world7) input7
        map (constructorOf . (.refusal)) (NE.toList elsewhere) @?= ["TickTakenElsewhere"]
    , testCase "refusals by pull request in number order, the first next line the run's one" $ do
        let two =
                world7
                    { closeOuts =
                        Map.insert
                            (repository, PullNumber 3)
                            (closeOut7 {number = PullNumber 3, standing = StandingClosed})
                            $ Map.insert
                                (repository, PullNumber 7)
                                (closeOut7 {standing = StandingOpen})
                                world7.closeOuts
                    }
        refusals <-
            refusalsOf $
                fstOf $
                    finishOn two $
                        inputWith Post [scratchPattern "msg*.txt"] (PullNumber 7 :| [PullNumber 3, PullNumber 7])
        fmap (.number) refusals @?= PullNumber 3 :| [PullNumber 7]
        (.next) (NE.last $ pullFinishRefusalStops "pr finish" Nothing refusals)
            @?= Just (NextCommand "agent-session-tools watch 7 --wait")
    ]


-- | The proofs failing, the base held or diverged, the main checkout's
-- switch and git's decline.
proofTests :: [TestTree]
proofTests =
    [ testCase "a merge commit not on the base keeps everything local; the tick is still made; exit 1" $ do
        let off =
                withCommitsOnRemote (Map.fromList [(m1, FakeCommit {parents = [h1], subject = "Elsewhere"})]) $
                    withUpstream (Map.fromList [(main', b0)]) world7
            (answer, after, calls) = finishOn off input7
        report <- reportOf answer
        map (.outcome) report.pulls @?= [ClosingKept KeptByMergeProof]
        map (.mergeProof) report.pulls @?= [MergeNotOnBase m1]
        pullFinishExit report @?= SubjectFailed
        [() | RemovedWorktree _ <- calls] @?= []
        assertEqual "the scratch file stays" (Just "draft\n") $ Map.lookup "/wt/topic/msg.txt" after.disk
    , testCase "a merge commit absent after the fetch reads unreadable here, and keeps everything" $ do
        let absent = world7 {checkout = Just (checkoutOf world7) {remoteObjects = Map.empty}}
        report <- reportOf $ fstOf $ finishOn absent input7
        map (.mergeProof) report.pulls @?= [MergeUnreadableHere $ MergeCommitAbsent m1]
    , testCase "a branch ahead of the head keeps the worktree and the branch; the base still moves; exit 1" $ do
        let ahead =
                world7
                    { checkout =
                        Just
                            (checkoutOf world7)
                                { localBranches = Map.fromList [(main', b0), (topic, l1)]
                                , graph =
                                    Map.insert
                                        l1
                                        FakeCommit {parents = [h1], subject = "Local work"}
                                        (checkoutOf world7).graph
                                , worktrees = [linkedWith "/wt/topic" l1 [untracked "msg.txt"]]
                                }
                    }
            (answer, _, calls) = finishOn ahead input7
        report <- reportOf answer
        map (.outcome) report.pulls @?= [ClosingKept KeptByBranchProof]
        [constructorOf proof | proof <- map (.branchProof) report.pulls] @?= ["BranchAhead"]
        [() | RemovedWorktree _ <- calls] @?= []
        [() | DeletedBranch _ <- calls] @?= []
        [() | FastForwarded _ <- calls] @?= [()]
        pullFinishExit report @?= SubjectFailed
    , testCase "the main checkout holding the head is switched to the base, then the branch deleted" $ do
        let onMain =
                world7 {checkout = Just (checkoutOf world7) {currentBranch = Just topic, headSha = h1, worktrees = []}}
            (answer, after, calls) = finishOn onMain $ inputFrom "/w"
        report <- reportOf answer
        map (.worktree) report.pulls @?= [SwitchMain "/w"]
        map (.outcome) report.pulls @?= [ClosingDone]
        [() | SwitchedBranch _ <- calls] @?= [()]
        let switched = checkoutOf after
        switched.currentBranch @?= Just main'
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
        map (.baseMove) report.pulls @?= [NoLocalBase]
        [() | SwitchedNewBranch _ <- calls] @?= [()]
        Map.lookup main' (checkoutOf after).localBranches @?= Just m1
    , testCase "a base whose own worktree has a tracked change is left as it is; exit 1" $ do
        let held =
                world7 {checkout = Just (checkoutOf world7) {status = [StatusRow Modified Unmodified "a.txt" Nothing]}}
        report <- reportOf $ fstOf $ finishOn held input7
        map (.baseMove) report.pulls @?= [BaseHeldByChange "/w"]
        pullFinishExit report @?= SubjectFailed
    , testCase
        ( "a second pull request into the same base, with no worktree and no local branch: nothing removed or"
            <> " deleted for it, and the base, moved by the first, not moved again"
        )
        $ do
            let closeOut9 =
                    PullCloseOut
                        { number = PullNumber 9
                        , standing = StandingMerged m1
                        , head = PullHead {branch = branch "other", sha = h1}
                        , headRepository = Just repository
                        , base = main'
                        , body = ""
                        }
                both = world7 {closeOuts = Map.insert (repository, PullNumber 9) closeOut9 world7.closeOuts}
                (answer, _, calls) =
                    finishOn both $ inputWith Post [scratchPattern "msg*.txt"] (PullNumber 7 :| [PullNumber 9])
            report <- reportOf answer
            map (.outcome) report.pulls @?= [ClosingDone, ClosingDone]
            [named | DeletedBranch named <- calls] @?= [topic]
            [() | FastForwarded _ <- calls] @?= [()]
    , testCase "git declining the branch's deletion ends that pull request, the base unmoved; exit 1" $ do
        let twice = world7 {checkout = Just (checkoutOf world7) {worktrees = [linked7, linkedWith "/wt/again" h1 []]}}
            (answer, _, calls) = finishOn twice input7
        report <- reportOf answer
        map (fmap (.step) . declinedOf . (.outcome)) report.pulls @?= [Just StepDeleteBranch]
        [() | FastForwarded _ <- calls] @?= []
        pullFinishExit report @?= SubjectFailed
    ]


-- | The failures before and after a write.
failureTests :: [TestTree]
failureTests =
    [ testCase "GitHub refusing the first write, a tick, exits 3 with nothing written" $ do
        let refusing =
                world7 {failOn = refusedTick}
        stopped <- failureOf $ fstOf $ finishOn refusing input7
        stopped.writes @?= []
        pullFinishErrorExit stopped @?= Refused
    , testCase "an issue read back without its tick exits 5, the write named" $ do
        let other = world7 {issueReads = Map.fromList [((repository, IssueNumber 34), [issue34, issue34])]}
        stopped <- failureOf $ fstOf $ finishOn other input7
        stopped.failure @?= FinishTickReadBack (IssueNumber 34)
        stopped.writes @?= [TicksWritten $ IssueNumber 34]
        pullFinishErrorExit stopped @?= ReadBackDiffers
    , testCase "a scratch file still there after its removal exits 5, the cd line not yet due" $ do
        let staying = world7 {removeRefused = (== "/wt/topic/msg.txt")}
        stopped <- failureOf $ fstOf $ finishOn staying input7
        stopped.failure @?= FinishFileStayed "/wt/topic/msg.txt"
        stopped.cd @?= Nothing
        pullFinishErrorExit stopped @?= ReadBackDiffers
    , testCase "a failure after the removal names the cd line in its stop, the writes in its why" $ do
        let stopped =
                PullFinishError
                    { failure = FinishFileStayed "/x"
                    , writes = [WorktreeRemoved "/wt/topic"]
                    , cd = Just "/w"
                    }
            stop = pullFinishStop "pr finish" Nothing stopped
        stop.next @?= Just (NextCommand "cd '/w'")
        assertContains "the worktree /wt/topic removed" stop.why
    , testCase "a pull request GitHub does not have exits 2" $ do
        stopped <- failureOf $ fstOf $ finishOn world7 (inputWith Post [scratchPattern "msg*.txt"] (PullNumber 8 :| []))
        stopped.failure
            @?= FinishGitHubUnread (NotFound $ apiPath ["repos", "example-org", "example-repo", "pulls", "8"])
        pullFinishErrorExit stopped @?= UsageError
    ]


-- | The text and the stop lines.
textTests :: [TestTree]
textTests =
    [ testCase "the text: the verdict, the items, the tick's line and the cd line last, in plain ASCII" $ do
        report <- reportOf $ fstOf $ finishOn world7 input7
        let text = renderPullFinish report
        assertPlainAscii text
        T.lines text & take 2 & (@?= ["OK: 1 done", "#7 done"])
        assertContains "  worktree: /wt/topic removed" text
        assertContains "  scratch: /wt/topic/msg.txt -> /s/-w/finished/7/msg.txt" text
        assertContains "  line 4: - [x] Tick the box it finished (#7)?" text
        T.lines text & last & (@?= "next: cd '/w'")
    , testCase "the refusal stops: one per refusal, the next line once on the last" $ do
        refusals <- refusalsOf $ fstOf $ finishOn (withStanding StandingOpen world7) input7
        let text = renderStops $ pullFinishRefusalStops "pr finish" Nothing refusals
        assertPlainAscii text
        assertContains "agent-session-tools: pr finish: #7 is still open (GitHub)" text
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
refusedTick call = if call == ReplacedIssueBody (IssueNumber 34) then Just Challenged else Nothing


-- | What a run of the finish answers.
type Answer = Either PullFinishError (Either (NonEmpty RefusedFinish) PullFinishReport)


-- | The answer of a run.
fstOf :: (Answer, World, [FakeCall]) -> Answer
fstOf (answer, _, _) = answer


-- | The report of a run, or the case fails.
reportOf :: Answer -> IO PullFinishReport
reportOf answer = assertRight answer >>= either (assertFailure . ("expected a report, got refusals: " <>) . show) pure


-- | The refusals of a run, or the case fails.
refusalsOf :: Answer -> IO (NonEmpty RefusedFinish)
refusalsOf answer = assertRight answer >>= either pure (assertFailure . ("expected refusals, got a report: " <>) . show)


-- | The error of a run, or the case fails.
failureOf :: Answer -> IO PullFinishError
failureOf = assertLeft


-- | Whether a call is a read (of GitHub or of git), which the write lists
-- leave out.
isRead :: FakeCall -> Bool
isRead = \case
    GotPullCloseOut _ -> True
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
        { closeOuts = Map.fromList [((repository, PullNumber 7), closeOut7)]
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


-- | 7's worktree, with its scratch file and its ignored build dir.
linked7 :: FakeWorktree
linked7 = linkedWith "/wt/topic" h1 [untracked "msg.txt", StatusRow Ignored Ignored "build/" Nothing]


-- | A linked worktree on @topic@ at the path, the head and the rows.
linkedWith :: FilePath -> Sha -> [StatusRow] -> FakeWorktree
linkedWith path tip rows = FakeWorktree {path, branch = Just topic, head = tip, rows, busy = Nothing}


-- | Pull request 7 as its close-out reads it: merged as m1.
closeOut7 :: PullCloseOut
closeOut7 =
    PullCloseOut
        { number = PullNumber 7
        , standing = StandingMerged m1
        , head = PullHead {branch = topic, sha = h1}
        , headRepository = Just repository
        , base = main'
        , body = "Part of #34\n\n- Ticks: #34 Tick the box\n"
        }


-- | Issue 34, its body with CRLF line ends.
issue34 :: Issue
issue34 = Issue {number = IssueNumber 34, body = issueBody34}


-- | Issue 34's body as read.
issueBody34 :: Text
issueBody34 =
    "## Acceptance\r\n\r\n- [ ] Read the merged pull request\r\n- [ ] Tick the box it finished\r\n"
        <> "- [x] Read the issue (#3)\r\n\r\n```\r\n- [ ] Tick a fenced box\r\n```\r\n"


-- | Issue 34's body with 7's tick.
ticked34 :: Text
ticked34 = T.replace "- [ ] Tick the box it finished\r" "- [x] Tick the box it finished (#7)\r" issueBody34


-- | The fetch of 7's close-out.
fetch7 :: ClosingFetch
fetch7 = ClosingFetch {number = PullNumber 7, base = main', headBranch = topic}


-- | An untracked row.
untracked :: FilePath -> StatusRow
untracked path = StatusRow Untracked Untracked path Nothing


-- | The world's checkout, or the case fails by name.
checkoutOf :: World -> FakeCheckout
checkoutOf world = fromMaybe (error "the world holds no checkout") world.checkout


-- | 7's close-out changed.
withCloseOut :: (PullCloseOut -> PullCloseOut) -> World -> World
withCloseOut change world = world {closeOuts = Map.adjust change (repository, PullNumber 7) world.closeOuts}


-- | 7 read as standing so.
withStanding :: CloseOutStanding -> World -> World
withStanding standing = withCloseOut $ \held -> held {standing}


-- | 7's body.
withBody :: Text -> World -> World
withBody body = withCloseOut $ \held ->
    PullCloseOut
        { number = held.number
        , standing = held.standing
        , head = held.head
        , headRepository = held.headRepository
        , base = held.base
        , body
        }


-- | 7's worktree's rows.
withRows :: [StatusRow] -> World -> World
withRows rows world = world {checkout = Just (checkoutOf world) {worktrees = [linkedWith "/wt/topic" h1 rows]}}


-- | The remote's branches.
withUpstream :: Map.Map Branch Sha -> World -> World
withUpstream upstream world = world {checkout = Just (checkoutOf world) {upstream}}


-- | The commits the remote holds that the clone lacks.
withCommitsOnRemote :: Map.Map Sha FakeCommit -> World -> World
withCommitsOnRemote remoteObjects world = world {checkout = Just (checkoutOf world) {remoteObjects}}


-- | The decline an outcome carries, if any.
declinedOf :: ClosingOutcome -> Maybe StepDeclinedData
declinedOf = \case
    ClosingDeclined declined -> Just declined
    ClosingPlanned -> Nothing
    ClosingDone -> Nothing
    ClosingKept _ -> Nothing


-- | A value's constructor's name, from its 'show'.
constructorOf :: (Show a) => a -> String
constructorOf = takeWhile (/= ' ') . show


-- | The branches.
main', topic :: Branch
main' = branch "main"
topic = branch "topic"


-- | The commits: the base's first, the head, the merge commit and a local
-- commit past the head.
b0, h1, m1, l1 :: Sha
b0 = fullSha "b0"
h1 = fullSha "c1"
m1 = fullSha "d1"
l1 = fullSha "e1"
