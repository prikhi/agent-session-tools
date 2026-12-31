{- | @pr update@ on the fakes through its public surface, its pure
decisions ("AgentSessionTools.Pull.Internal.Update" and
"AgentSessionTools.Pull.Internal.Shown", inside the fence: the module
sits under @Pull.@) and its stop lines. The world holds one checkout at
@\/w@ on @main@ and pull request 7 from @topic@ into @main@, behind, its
branch checked out in the linked worktree @\/wt\/topic@ at @c1...@; the
remote's @main@ moved to @d1...@ (@Main moves@) past the merge base
@b0...@, which the checkout's @origin/main@ has not fetched yet; the base
changed a rule file, a file the branch changed too, and a file of
neither, and its diff carries a hunk in a definitions file whose body
changed and an added definition. Cases: the four the issue asks for (a
behind branch shown, then merged and pushed; one up to date, untouched;
a dirty worktree refused, nothing fetched; a conflict stopped with its
paths named, nothing pushed); the show and its state file (the goldens
@pr-update-shown.json@ and @updates-state.json@), the merge's report
(@pr-update.json@) and the dry run's (@pr-update-dry-run.json@); a base
or a @HEAD@ that moved since the show, shown again; the remote branch
merged first, its files counted on both sides, a base file GitHub's
update merge brought in never both sides; a remote head with no merge
base with the base, its files read from HEAD's merge base; a side
branch merged into HEAD, its commit among the local commits; a
fast-forward to the remote head alone, up to date with no push, and its
dry run; a dry run of a diverged branch; a merge declined, with and
without a merge left in progress; a conflict after the remote head's
merge; a commit to push holding a term (a merge commit, a merge commit
of the remote head's, a local commit, two at once, one not at HEAD, and
under @--dry-run@), the call after a hold that merged showing again and
the next holding again; a commit holding a term that an @origin/*@
branch holds (the base's, @origin/topic@'s, another's), which holds
nothing; a push refused; a resolved conflict shown, then pushed; no merge base; the
refusals at once, the not-open one before the skip and the rest after
it, a worktree whose directory is gone counting as none; a skip by
state with no fetch; no number named (the search); the saves last,
every one for a lone show whose head part passes the bound, none for a
later show whose head part did not print, and a failed save answering
with the report, its verdict FAIL naming the save; the fetch refused, a
number GitHub lacks, a state file that does not decode, a read after
the fetch alone failing by its own exit, and a read after a merge
failing (the writes named, a declined merge not among them); the
pure decisions (the dry run's plan, the commits holding a term); the
request count
against the fakes' calls;
every outcome's and error's exit by enumeration (the ties to the help,
its exit list, its request count and its state file, are in
"AgentSessionTools.PullTest", a top-level module the command line's
fence admits); the state file's round trip; the text forms (the order
of a show's head part and tail, the cut over several shows, each
outcome's line, the next lines, the profile riding them, an echoed
control as @?@).

Coverage gap: the wiring ("Console.AgentSessionTools.Command.Pull"'s
@runUpdate@ and "Console.AgentSessionTools.PullInput"'s @updateInput@:
the profile in use's @[repository] rule-paths@ and @definitions@ and
every profile's terms handed to the command, the checkout root as the
directory the worktrees are listed from, the mode handed to
@runGitHubFor@, which installs @runGitPushFor@'s interpreter (that
function itself is "AgentSessionTools.GitTest"'s case), @--profile@
handed to the renderer and to the stops, and the stops' printing, the
report of a failed save before them (@reportOfError@), @orStop@ with
@pullUpdateStop@ and @orStops@ with @pullUpdateRefusalStops@) is outside
the suite's reach; its live runs at the close: @pr update N@ under a
profile with the two keys, on a pull request behind its base, prints a
show whose rule files and definitions are the profile's, and without the
keys prints that neither check ran; @pr update N --dry-run@ after a show
reports the merge and the push and leaves the remote branch where it
was; a run refused on two pre-checks prints two stop lines; a show under
@--profile P@ names @--profile P@ in its next line.
-}
module AgentSessionTools.Pull.UpdateTest
    ( tests
    ) where

import Data.Aeson (Value)
import Data.Foldable (for_)
import Data.List (find)
import Data.List.NonEmpty (NonEmpty (..))
import Data.Map.Strict (Map)
import Data.Maybe (fromMaybe, isJust)
import Data.Text (Text)
import Effectful (runPureEff)
import System.Exit (ExitCode (..))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, assertFailure, testCase, (@?=))

import Data.Aeson qualified as Aeson
import Data.ByteString.Lazy qualified as LBS
import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertLastLine, assertNotContains, assertRight, assertVerdictAscii)
import AgentSessionTools.Build (branch, fullSha, repository, summary, utc)
import AgentSessionTools.Commit.Types (TermOnLine (..))
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake
    ( CommitPair (..)
    , DeclinesData (..)
    , FakeCall (..)
    , FakeCheckout (..)
    , FakeCommit (..)
    , FakeWorktree (..)
    , GitWriteAtData (..)
    , MergeReply (..)
    , World (..)
    , emptyWorld
    , fakeCheckout
    , isGitHubCall
    , runFake
    , runFilesFake
    , runGitFake
    , runGitPushFake
    , runLogCollect
    )
import AgentSessionTools.Files (FileProblem (..))
import AgentSessionTools.Git
    ( Commit (..)
    , GitDeclinedData (..)
    , GitExitedData (..)
    , GitFailure (..)
    , GitRead (..)
    , Hunk (..)
    , HunkLine (..)
    , InProgress (..)
    , RangeCommit (..)
    , StatusLetter (..)
    , StatusRow (..)
    , Worktree (..)
    , WorktreeLock (..)
    , fetchBranchesRequests
    )
import AgentSessionTools.Git.Push
    ( GitPushFailure (..)
    , PushAnswer (..)
    , PushDeclinedData (..)
    , PushRequest (..)
    , pushBranchRequests
    , runGitPushDryRun
    )
import AgentSessionTools.GitHub.Activity (HeadRepository (..), PullBranches (..))
import AgentSessionTools.GitHub.Effect.Activity (getBranchesRequests)
import AgentSessionTools.GitHub.Effect.Pulls (pullPath)
import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Fake (runActivityFake, runPullsFake)
import AgentSessionTools.GitHub.Pull (PullHead (..), PullState (..))
import AgentSessionTools.GitHub.Types
    ( Branch
    , MergeStateStatus (..)
    , NextCommand (..)
    , NonZeroExit
    , PullNumber (..)
    , Repository
    , Sha (..)
    , isActedOn
    , parseNonZeroExit
    )
import AgentSessionTools.GitHub.Write (WriteMode (..))
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Private (Term, attributionTrailer, everyTerm)
import AgentSessionTools.Process (ProcessFailure (..))
import AgentSessionTools.Profile (Definition (..), Pattern, ProfileName (..), parsePattern)
import AgentSessionTools.Pull.Internal.Shown (cutShows, showHead, showTail)
import AgentSessionTools.Pull.Internal.Update
    ( DryRunFacts (..)
    , DryRunPlan (..)
    , GainedFacts (..)
    , MergeStop (..)
    , RemoteHeadFacts (..)
    , StepFacts (..)
    , UpdateCandidate (..)
    , UpdateStep (..)
    , WorktreeFacts (..)
    , baseGained
    , definitionFiles
    , dryRunPlan
    , fetchedBranches
    , heldCommits
    , mergeStopped
    , updateRefusals
    , updateStep
    , worktreeOf
    )
import AgentSessionTools.Pull.State (SavedShow (..), updateStateCodec, updateStateFile)
import AgentSessionTools.Pull.Update (UpdateInput (..), updatePulls)
import AgentSessionTools.Pull.Update.Types
    ( BaseGained (..)
    , ChangedSides (..)
    , CommitHeldData (..)
    , ConflictData (..)
    , DeclinedMergeData (..)
    , DefinitionChange (..)
    , DefinitionLine (..)
    , Definitions (..)
    , GainedFile (..)
    , HeldCommit (..)
    , MergeLeft (..)
    , MergeRanData (..)
    , NoMergeBaseData (..)
    , PullUpdateError (..)
    , PullUpdateReport (..)
    , PullUpdated (..)
    , PushRefusedData (..)
    , RefusedPull (..)
    , RuleFiles (..)
    , ShowPrinted (..)
    , ShownData (..)
    , UnsavedReport (..)
    , UpdateFailure (..)
    , UpdateOutcome (..)
    , UpdateRefusal (..)
    , UpdateWrite (..)
    , UpdatedData (..)
    , WorktreeBusyData (..)
    , WorktreeChangedData (..)
    , WouldUpdateData (..)
    , gainedShown
    , pullUpdateErrorExit
    , pullUpdateExit
    , pullUpdateRefusalExit
    , showReadOf
    )
import AgentSessionTools.Render
    ( Stop (..)
    , pullUpdateRefusalStops
    , pullUpdateStop
    , renderPullUpdate
    , renderPullUpdateUnsaved
    , renderStops
    )
import AgentSessionTools.RulePaths (RulePath, parseRulePath, ruleFilesAmong)
import AgentSessionTools.State (StateDir (..), StateFailure (..), StateProblem (..), decodeStateFile, encodeStateFile)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "pr update"
        [ testGroup "the command" commandTests
        , testGroup "the command's order and saves" orderTests
        , testGroup "the command's failures and counts" failureTests
        , testGroup "the decisions" decisionTests
        , testGroup "the text" textTests
        , testGroup "the stop lines" stopTests
        ]


-- | The command on the fakes.
commandTests :: [TestTree]
commandTests =
    [ testCase "a behind branch: the first call shows what the base gained, saved with the tips; nothing merged" $ do
        let (result, after, calls) = updateOn world7 input7
        report <- reportOf result
        report @?= single (Shown shown7)
        assertGolden "pr-update-shown.json" report
        saved <- savedOn after
        saved @?= SavedShow {baseTip = mainTip, headTip = topicHead, localHead = topicHead, gained = gained7}
        stateFileOn after >>= assertGolden "updates-state.json"
        assertEqual "the fetch names the base, then the head, once" [main :| [topic]] (fetches calls)
        assertEqual "nothing merged or pushed" [] (merges calls <> pushes calls)
        assertEqual "the requests: the read and the fetch" 2 (length $ filter isGitHubCall calls)
        shellCode (pullUpdateExit report) @?= 0
    , testCase "a behind branch merged and pushed: the second call, the same tips fetched, merges and pushes" $ do
        let (result, after, calls) = updateOn shownWorld7 input7
        report <- reportOf result
        report @?= single (Updated UpdatedData {head = merged, merged = [main]})
        assertGolden "pr-update.json" report
        assertEqual "origin/main merged in topic's worktree" [GitWriteAtData topicTree main] (merges calls)
        assertEqual "topic pushed from its worktree" [GitWriteAtData topicTree topic] (pushes calls)
        assertEqual "the remote's topic is the merge" (Just merged) (Map.lookup topic . (.upstream) =<< after.checkout)
        assertEqual
            "the requests: the read, the fetch, the push (the sum the help's count is, PullTest's tie)"
            (getBranchesRequests + fetchBranchesRequests + pushBranchRequests)
            (length $ filter isGitHubCall calls)
    , testCase "an up-to-date one is untouched: HEAD holds both tips and is origin/topic; nothing merged or pushed" $ do
        -- The world after the merge and the push: GitHub's merge state is
        -- the fake's scripted one, never read again, so it still says BEHIND.
        let mergedWorld = afterRun shownWorld7 input7
            (result, _, calls) = updateOn mergedWorld input7
        reportOf result >>= (@?= single (UpToDate MergeBehind))
        assertEqual "nothing merged or pushed" [] (merges calls <> pushes calls)
    , testCase "a dirty worktree is refused before any write: the tracked rows named, nothing fetched; exit 3" $ do
        let dirty = withTopicTree (treeWith topicHead [modifiedRow, untrackedRow] Nothing) world7
            (result, _, calls) = updateOn dirty input7
        refusals <- refusalsOf result
        refusals @?= RefusedPull (PullNumber 7) changed7 :| []
        shellCode (pullUpdateRefusalExit refusals) @?= 3
        assertEqual "nothing fetched" [] (fetches calls)
    , testCase "a conflict stops that pull request, its paths named, the merge left in progress, nothing pushed" $ do
        let conflicting = withReplies (Map.fromList [(main, MergeConflicts ["src/a.hs"])]) shownWorld7
            (result, after, calls) = updateOn conflicting input7
        report <- reportOf result
        report @?= single (conflictOn "src/a.hs")
        shellCode (pullUpdateExit report) @?= 1
        assertEqual "nothing pushed" [] (pushes calls)
        assertEqual "the merge left in progress" (Just $ Just MergeInProgress) ((.busy) <$> topicTreeOf after)
    , testCase "a base that moved since the show is shown again, never merged unread" $ do
        let moved =
                withCheckout (\held -> held {upstream = Map.insert main mainLater held.upstream}) $
                    afterRun world7 inputUnset
            (result, after, calls) = updateOn moved inputUnset
        report <- reportOf result
        fmap (.baseCommits) (shownGained report)
            @?= Just [RangeCommit mainLater "Main moves again", RangeCommit mainTip "Main moves"]
        assertEqual "nothing merged" [] (merges calls)
        saved <- savedOn after
        saved.baseTip @?= mainLater
    , testCase "a HEAD that moved since the show (a commit made there) is shown again, its local commit named" $ do
        let moved =
                withTopicTree (treeWith localWork [] Nothing) $
                    withCommit localWork (FakeCommit [topicHead] "Local work") shownWorld7Unset
            (result, _, calls) = updateOn moved inputUnset
        report <- reportOf result
        fmap (.localCommits) (shownGained report) @?= Just [RangeCommit localWork "Local work"]
        assertEqual "nothing merged or pushed" [] (merges calls <> pushes calls)
    , testCase "a side branch merged into HEAD: the show lists its commit among the local commits, the merge too" $ do
        let sided =
                withNames [(CommitPair base0 sideMerge, ["src/a.hs", "src/s.hs"])] $
                    withTopicTree (treeWith sideMerge [] Nothing) $
                        withCommit sideMerge (FakeCommit [topicHead, sideWork] "Merge branch 'side' into topic") $
                            withCommit sideWork (FakeCommit [base0] "Side work") world7
            (result, _, _) = updateOn sided inputUnset
        report <- reportOf result
        assertEqual
            "the merge and the side branch's commit, which the push sends"
            (Just [RangeCommit sideMerge "Merge branch 'side' into topic", RangeCommit sideWork "Side work"])
            (fmap (.localCommits) (shownGained report))
    , testCase "a term in a commit another origin branch holds holds nothing: the branch is pushed" $ do
        -- HEAD merged origin/another's commit, which holds the term; GitHub
        -- holds it already, so no push of topic sends it.
        let withOther held = held {remoteBranches = Map.insert another otherWork held.remoteBranches}
            otherHeld =
                withMessage otherWork attributed $
                    withNames [(CommitPair mainTip mainTip, []), (CommitPair mainTip otherMerge, [])] $
                        withTopicTree (treeWith otherMerge [] Nothing) $
                            withCommit otherMerge (FakeCommit [topicHead, mainTip, otherWork] "Merges") $
                                withCommit otherWork (FakeCommit [base0] "Other work") $
                                    withCheckout withOther world7
            (result, _, calls) = updateOn (afterRun otherHeld inputUnset) inputUnset
        reportOf result >>= (@?= single (Updated UpdatedData {head = otherMerge, merged = []}))
        assertEqual "topic pushed" [GitWriteAtData topicTree topic] (pushes calls)
    , testCase "the remote branch merged first: origin/topic moved on, merged before origin/main, both named" $ do
        -- The merge of origin/topic fast-forwards to remoteExtra and takes
        -- no reply; the merge of origin/main then makes mergedTwice.
        let remoteMoved = withReplies (Map.fromList [(main, MergeMakes mergedTwice)]) $ withRemoteExtra world7
            (shownResult, shownWorld, _) = updateOn remoteMoved inputUnset
        shownReport <- reportOf shownResult
        fmap (.remoteCommits) (shownGained shownReport) @?= Just [RangeCommit remoteExtra "Someone's commit"]
        let (result, _, calls) = updateOn shownWorld inputUnset
        reportOf result >>= (@?= single (Updated UpdatedData {head = mergedTwice, merged = [topic, main]}))
        assertEqual
            "origin/topic merged, then origin/main"
            [GitWriteAtData topicTree topic, GitWriteAtData topicTree main]
            (merges calls)
    , testCase "a file the remote branch's new commits changed and the base changed too is marked both sides" $ do
        let (result, _, _) = updateOn (withRemoteExtra world7) inputUnset
        report <- reportOf result
        assertEqual
            "README.md changed by origin/topic's commit and by the base: both sides"
            ( Just
                [ GainedFile "docs/agents/cli.md" BaseAlone
                , GainedFile "src/a.hs" BothSides
                , GainedFile "README.md" BothSides
                ]
            )
            (fmap (.files) (shownGained report))
    , testCase "GitHub's update on origin/topic: a file only the base changed is never marked both sides" $ do
        -- origin/topic's own changes since its merge base with origin/main
        -- (main's tip, which GitHub's merge holds) are src/a.hs alone.
        let (result, _, _) = updateOn updatedOnGitHub inputUnset
        report <- reportOf result
        assertEqual
            "the base's files from GitHub's merge are the base's alone; src/a.hs, the branch's, both sides"
            ( Just
                [ GainedFile "docs/agents/cli.md" BaseAlone
                , GainedFile "src/a.hs" BothSides
                , GainedFile "README.md" BaseAlone
                ]
            )
            (fmap (.files) (shownGained report))
    , testCase "GitHub's update on origin/topic: merged first, a fast-forward to it alone, up to date, no push" $ do
        let (result, _, calls) = updateOn (afterRun updatedOnGitHub inputUnset) inputUnset
        reportOf result >>= (@?= single (UpToDate MergeBehind))
        assertEqual "origin/topic alone merged: it holds origin/main" [GitWriteAtData topicTree topic] (merges calls)
        assertEqual "nothing pushed: origin's topic is the result" [] (pushes calls)
    , testCase "the dry run of a fast-forward to origin/topic alone names the merge and no push" $ do
        let (result, _, calls) = updateOn (afterRun updatedOnGitHub inputUnset) dryUnset7
        reportOf result >>= (@?= PullUpdateReport DryRun [PullUpdated (PullNumber 7) $ WouldUpdate wouldFastForward7])
        assertEqual "nothing merged or pushed" [] (merges calls <> pushes calls)
    , testCase "a dry run with origin/topic moved on since the show names both merges, the remote head's first" $ do
        let moved = withReplies (Map.fromList [(main, MergeMakes mergedTwice)]) $ withRemoteExtra world7
            (result, _, _) = updateOn (afterRun moved inputUnset) dryUnset7
        report <- reportOf result
        report
            @?= PullUpdateReport
                DryRun
                [ PullUpdated (PullNumber 7) $
                    WouldUpdate WouldUpdateData {merges = [topic, main], push = Just topicPush}
                ]
    , testCase "a conflict on origin/main after origin/topic's merge names the merge made before it" $ do
        let conflicting = withReplies (Map.fromList [(main, MergeConflicts ["src/a.hs"])]) $ withRemoteExtra world7
            (result, _, calls) = updateOn (afterRun conflicting inputUnset) inputUnset
        reportOf result
            >>= ( @?=
                    single
                        ( Conflicted
                            ConflictData
                                { stopped = main
                                , merged = [topic]
                                , unmerged = "src/a.hs" :| []
                                , worktree = topicTree
                                }
                        )
                )
        assertEqual "nothing pushed" [] (pushes calls)
    , testCase "a merge commit of origin/topic's holding a term stops before the push" $ do
        -- A local commit and a new commit on origin/topic: the merge of
        -- origin/topic makes a merge commit, whose message holds the term.
        let diverged =
                withMessage mergedTwice attributed $
                    withReplies (Map.fromList [(topic, MergeMakes mergedTwice), (main, MergeMakes merged)]) $
                        withNames [(CommitPair base0 localWork, ["src/l.hs"])] $
                            withTopicTree (treeWith localWork [] Nothing) $
                                withCommit localWork (FakeCommit [topicHead] "Local work") $
                                    withRemoteExtra world7
            (result, _, calls) = updateOn (afterRun diverged inputUnset) inputUnset
        report <- reportOf result
        case outcomeOf 7 report of
            Just (CommitHeld held) ->
                assertEqual "the remote head's merge commit, held" [mergedTwice] (map (.commit) $ NE.toList held.held)
            other -> assertFailure $ "expected the merge commit held, got " <> show other
        assertEqual "nothing pushed" [] (pushes calls)
    , testCase "a term in a commit of the base's own, which origin holds, holds nothing: the branch is pushed" $ do
        let (result, _, calls) = updateOn (withMessage mainTip attributed shownWorld7) input7
        reportOf result >>= (@?= single (Updated UpdatedData {head = merged, merged = [main]}))
        assertEqual "topic pushed" [GitWriteAtData topicTree topic] (pushes calls)
    , testCase "a local commit holding a term, with nothing to merge, is held before its push; exit 1" $ do
        let localHeld =
                withMessage resolved attributed $
                    withNames [(CommitPair mainTip mainTip, []), (CommitPair mainTip resolved, [])] $
                        withCommit resolved (FakeCommit [topicHead, mainTip] "Resolved") $
                            withTopicTree (treeWith resolved [] Nothing) world7
            (result, _, calls) = updateOn (afterRun localHeld inputUnset) inputUnset
        report <- reportOf result
        report
            @?= single
                ( CommitHeld
                    CommitHeldData
                        { worktree = topicTree
                        , head = resolved
                        , merged = []
                        , held = HeldCommit {commit = resolved, terms = trailerOnLine3} :| []
                        }
                )
        shellCode (pullUpdateExit report) @?= 1
        assertEqual "nothing pushed" [] (pushes calls)
        let (dryResult, _, _) = updateOn (afterRun localHeld inputUnset) dryUnset7
        dryReport <- reportOf dryResult
        assertEqual
            "under --dry-run the same commit held, nothing pushed"
            (Just True)
            (isHeld <$> outcomeOf 7 dryReport)
    , testCase "a merge git declines otherwise is its own outcome with git's output, naming a merge left or none" $ do
        let declining left =
                withReplies (Map.fromList [(main, MergeDeclines DeclinesData {output = overwritten, left})]) shownWorld7
            declinedOutcome left = case updateOn (declining left) input7 of
                (Right (Right PullUpdateReport {pulls = [one]}), _, _) -> Just one.outcome
                _ -> Nothing
        declinedOutcome NoMergeLeft @?= Just (MergeDeclined $ declinedWith NoMergeLeft)
        declinedOutcome MergeLeftInProgress @?= Just (MergeDeclined $ declinedWith MergeLeftInProgress)
    , testCase "two commits to push each holding a term: both held, newest first" $ do
        let twoHeld =
                withMessage localWork attributed $
                    withMessage resolved attributed $
                        withNames [(CommitPair mainTip mainTip, []), (CommitPair mainTip resolved, [])] $
                            withCommit resolved (FakeCommit [localWork, mainTip] "Resolved") $
                                withCommit localWork (FakeCommit [topicHead] "Local work") $
                                    withTopicTree (treeWith resolved [] Nothing) world7
            (result, _, calls) = updateOn (afterRun twoHeld inputUnset) inputUnset
        report <- reportOf result
        case outcomeOf 7 report of
            Just (CommitHeld held) ->
                assertEqual "the resolved merge and the local commit, held" [resolved, localWork] $
                    map (.commit) (NE.toList held.held)
            unexpected -> assertFailure $ "expected two commits held, got " <> show unexpected
        assertEqual "nothing pushed" [] (pushes calls)
    , testCase "a term in a commit origin/topic holds holds nothing: the branch is pushed" $ do
        let remoteHeld =
                withMessage remoteExtra attributed $
                    withReplies (Map.fromList [(main, MergeMakes mergedTwice)]) $
                        withRemoteExtra world7
            (result, _, calls) = updateOn (afterRun remoteHeld inputUnset) inputUnset
        reportOf result >>= (@?= single (Updated UpdatedData {head = mergedTwice, merged = [topic, main]}))
        assertEqual "topic pushed" [GitWriteAtData topicTree topic] (pushes calls)
    , testCase "the call after a hold that merged shows again, and the call after it holds the commit again" $ do
        let heldMerge = withMessage merged attributed shownWorld7Unset
            afterHold =
                withNames [(CommitPair mainTip mainTip, []), (CommitPair mainTip merged, [])] $
                    afterRun heldMerge inputUnset
            (shownResult, shownAgain, shownCalls) = updateOn afterHold inputUnset
        shownReport <- reportOf shownResult
        assertEqual "the next call shows, HEAD having moved" (Just True) (isShown <$> outcomeOf 7 shownReport)
        assertEqual "the show exits 0" 0 (shellCode $ pullUpdateExit shownReport)
        assertEqual "nothing pushed on the show" [] (pushes shownCalls)
        let (heldResult, _, heldCalls) = updateOn shownAgain inputUnset
        heldReport <- reportOf heldResult
        assertEqual "the call after holds it again" (Just True) (isHeld <$> outcomeOf 7 heldReport)
        assertEqual "nothing pushed" [] (pushes heldCalls)
    , testCase "a dry run of a diverged branch: a local commit, GitHub's merge on origin/topic; one merge, a push" $ do
        let diverged =
                withTopicTree (treeWith localWork [] Nothing) $
                    withCommit localWork (FakeCommit [topicHead] "Local work") updatedOnGitHub
            (result, _, calls) = updateOn (afterRun diverged inputUnset) dryUnset7
        report <- reportOf result
        report
            @?= PullUpdateReport
                DryRun
                [PullUpdated (PullNumber 7) $ WouldUpdate WouldUpdateData {merges = [topic], push = Just topicPush}]
        assertEqual "nothing merged or pushed" [] (merges calls <> pushes calls)
    , testCase "a remote head with no merge base with the base: its files read from HEAD's merge base" $ do
        let unrelatedRemote =
                withNames [(CommitPair base0 orphan, ["README.md"])] $
                    withCommit orphan (FakeCommit [] "Alone") $
                        withCheckout (\held -> held {upstream = Map.insert topic orphan held.upstream}) world7
            (result, _, _) = updateOn unrelatedRemote inputUnset
        report <- reportOf result
        assertEqual
            "README.md, which the remote head changed since HEAD's merge base, on both sides"
            (Just (GainedFile "README.md" BothSides))
            (find ((== "README.md") . (.path)) . (.files) =<< shownGained report)
    , testCase "a merge commit whose message holds an attribution term stops before the push; exit 1" $ do
        let messages = Map.fromList [(merged, attributed)]
            held = withCheckout (\checkout -> checkout {messagesByCommit = messages}) shownWorld7
            (result, _, calls) = updateOn held input7
        report <- reportOf result
        report @?= single (CommitHeld heldMerge7)
        shellCode (pullUpdateExit report) @?= 1
        assertEqual "nothing pushed" [] (pushes calls)
    , testCase "a push git refuses is the outcome PushRefused with git's output and the merges made; exit 1" $ do
        let answers = Map.fromList [(topic, PushDeclined rejectedPush)]
            refusing = withCheckout (\held -> held {pushAnswers = answers}) shownWorld7
            (result, after, _) = updateOn refusing input7
        report <- reportOf result
        report @?= single (PushRefused pushRefused7)
        shellCode (pullUpdateExit report) @?= 1
        assertEqual "the remote's topic stays" (Just topicHead) (Map.lookup topic . (.upstream) =<< after.checkout)
    , testCase "a resolved conflict committed (HEAD has both tips, ahead of origin/topic): shown, then pushed" $ do
        let resolvedWorld =
                withNames [(CommitPair mainTip mainTip, []), (CommitPair mainTip resolved, [])] $
                    withCommit resolved (FakeCommit [topicHead, mainTip] "Resolved") $
                        withTopicTree (treeWith resolved [] Nothing) world7
            (firstResult, shownResolved, firstCalls) = updateOn resolvedWorld inputUnset
        firstReport <- reportOf firstResult
        fmap (.localCommits) (shownGained firstReport) @?= Just [RangeCommit resolved "Resolved"]
        assertEqual "the first call pushes nothing" [] (pushes firstCalls)
        let (result, _, calls) = updateOn shownResolved inputUnset
        reportOf result >>= (@?= single (Updated UpdatedData {head = resolved, merged = []}))
        assertEqual "nothing merged" [] (merges calls)
        assertEqual "topic pushed from its worktree on the second call" [GitWriteAtData topicTree topic] (pushes calls)
    , testCase "no merge base with origin/main: the outcome names the base; exit 1; nothing merged" $ do
        let unrelated = withTopicTree (treeWith orphan [] Nothing) $ withCommit orphan (FakeCommit [] "Alone") world7
            (result, _, calls) = updateOn unrelated input7
        report <- reportOf result
        report @?= single (NoMergeBaseHere NoMergeBaseData {base = main, worktree = topicTree})
        shellCode (pullUpdateExit report) @?= 1
        assertEqual "nothing merged" [] (merges calls)
    , testCase "the refusals at once, in number order: not open, a fork's head, no worktree, a change and a pick" $ do
        let refusing =
                withTopicTree (treeWith topicHead [modifiedRow] $ Just CherryPickInProgress) $
                    world7
                        { pullBranches =
                            Map.fromList
                                [ heldAs 7 branches7
                                , heldAs 3 $ branchesWith Closed topic HeadInThisRepository MergeBehind
                                , heldAs 4 $ branchesWith Open topic HeadInAnotherRepository MergeBehind
                                , heldAs 5 $ branchesWith Open elsewhere HeadInThisRepository MergeBehind
                                ]
                        }
            (result, _, calls) = updateOn refusing $ inputFor $ map PullNumber [7, 5, 4, 3]
        refusals <- refusalsOf result
        NE.toList refusals
            @?= [ RefusedPull (PullNumber 3) $ PullNotOpen Closed
                , RefusedPull (PullNumber 4) $ ForkHead topic
                , RefusedPull (PullNumber 5) $ NoWorktree elsewhere
                , RefusedPull (PullNumber 7) changed7
                , RefusedPull (PullNumber 7) $
                    WorktreeBusy WorktreeBusyData {worktree = topicTree, inProgress = CherryPickInProgress}
                ]
        assertEqual "nothing fetched" [] (fetches calls)
    , testCase "every merge state but BEHIND and DIRTY is skipped, the state named; with none left, no fetch" $ do
        let settled state =
                world7 {pullBranches = Map.fromList [heldAs 7 $ branchesWith Open topic HeadInThisRepository state]}
            skippedStates = filter (not . isActedOn) [minBound .. maxBound]
        assertEqual "the six states skipped" 6 (length skippedStates)
        for_ skippedStates $ \state -> do
            let (result, _, calls) = updateOn (settled state) input7
            reportOf result >>= (@?= single (Skipped state))
            assertEqual "no fetch" [] (fetches calls)
            assertEqual "the read alone asks GitHub" 1 (length $ filter isGitHubCall calls)
        let (dirtyResult, _, _) = updateOn (settled MergeDirty) input7
        dirtyReport <- reportOf dirtyResult
        assertEqual "DIRTY is acted on: shown" True (isJust $ shownGained dirtyReport)
    , testCase "no number named: the logged-in user's open pull requests, through the search, read in number order" $ do
        let searched =
                world7
                    { mine = Map.fromList [(repository, [summary 9 "me" Open (utc 9 0), summary 7 "me" Open (utc 9 0)])]
                    , pullBranches =
                        Map.insert
                            (repository, PullNumber 9)
                            (branchesWith Open elsewhere HeadInThisRepository MergeClean)
                            world7.pullBranches
                    }
            (result, _, calls) = updateOn searched $ inputFor []
        report <- reportOf result
        map (.number) report.pulls @?= [PullNumber 7, PullNumber 9]
        take 3 calls @?= [ListedMyOpenPulls, GotBranches (PullNumber 7), GotBranches (PullNumber 9)]
    , testCase "under --dry-run the merge-and-push step merges, pushes and saves nothing: the report names both" $ do
        let (result, after, calls) = updateOn shownWorld7 dryInput7
        report <- reportOf result
        report
            @?= PullUpdateReport
                { mode = DryRun
                , pulls =
                    [PullUpdated (PullNumber 7) $ WouldUpdate wouldUpdate7]
                }
        assertGolden "pr-update-dry-run.json" report
        shellCode (pullUpdateExit report) @?= 0
        assertEqual "the fetch ran" [main :| [topic]] (fetches calls)
        assertEqual "nothing merged or pushed" [] (merges calls <> pushes calls)
        assertEqual "the remote's topic stays" (Just topicHead) (Map.lookup topic . (.upstream) =<< after.checkout)
        assertEqual "the requests: the read and the fetch" 2 (length $ filter isGitHubCall calls)
    , testCase "under --dry-run a show prints and saves nothing" $ do
        let (result, after, _) = updateOn world7 dryInput7
        report <- reportOf result
        report @?= PullUpdateReport {mode = DryRun, pulls = [PullUpdated (PullNumber 7) $ Shown shown7]}
        assertEqual "no state file" Nothing (Map.lookup stateFile7 after.disk)
    ]


-- | The command's order of refusals and skips, and of its saves.
orderTests :: [TestTree]
orderTests =
    [ testCase "a skipped pull request with no worktree, or a dirty one, refuses nothing: its line says skipped" $ do
        let fixTree =
                FakeWorktree {path = "/wt/fix", branch = Just fix, head = fixHead, rows = [modifiedRow], busy = Nothing}
            mixed =
                withCheckout (\held -> held {worktrees = held.worktrees <> [fixTree]}) $
                    world7
                        { pullBranches =
                            Map.fromList
                                [ heldAs 7 branches7
                                , heldAs 8 $ branchesWith Open fix HeadInThisRepository MergeUnstable
                                , heldAs 9 $ branchesWith Open elsewhere HeadInThisRepository MergeClean
                                ]
                        }
            (result, _, _) = updateOn mixed $ inputFor $ map PullNumber [7, 8, 9]
        report <- reportOf result
        assertEqual
            "7 shown, 8 and 9 skipped"
            [PullUpdated (PullNumber 7) $ Shown shown7, skippedAs 8 MergeUnstable, skippedAs 9 MergeClean]
            report.pulls
    , testCase "a merged pull request reading UNKNOWN is refused as not open, never skipped" $ do
        let mergedUnknown = branchesWith Merged topic HeadInThisRepository MergeUnknown
            mergedOne = world7 {pullBranches = Map.fromList [heldAs 7 mergedUnknown]}
            (result, _, _) = updateOn mergedOne input7
        refusals <- refusalsOf result
        refusals @?= RefusedPull (PullNumber 7) (PullNotOpen Merged) :| []
    , testCase "a later pull request's read failing saves no show: the fetch alone written; a rerun shows 7 again" $ do
        -- The world holds no diff names from the merge base to fix's head,
        -- so pull request 9's read of its branch's files fails.
        let failing = withFix world7
            (result, after, _) = updateOn failing unset79
        failure <- failureOf result
        failure.writes @?= [FetchRan (main :| [topic, fix])]
        case failure.failure of
            UpdateGitFailed (GitExited exited) -> exited.read @?= ReadChangedNames
            other -> assertFailure $ "expected the names read to fail, got " <> show other
        assertEqual "no state file of 7" Nothing (Map.lookup stateFile7 after.disk)
        let mended = withNames [(CommitPair base0 fixHead, ["src/f.hs"])] after
            (rerun, _, calls) = updateOn mended unset79
        rerunReport <- reportOf rerun
        assertEqual "7 shown again, nothing merged" (Just True) (isShown <$> outcomeOf 7 rerunReport)
        assertEqual "nothing merged" [] (merges calls)
    , testCase "a declined merge is no write: a later read failing names the fetch alone" $ do
        let declining =
                withReplies (Map.fromList [(main, MergeDeclines declinesNone)]) $ withFix shownWorld7Unset
            declinesNone = DeclinesData {output = overwritten, left = NoMergeLeft}
            (result, _, _) = updateOn declining unset79
        failure <- failureOf result
        failure.writes @?= [FetchRan (main :| [topic, fix])]
    , testCase "a refused push is no write: a later read failing names the fetch and the merge alone" $ do
        let answers = Map.fromList [(topic, PushDeclined rejectedPush)]
            refusing = withCheckout (\held -> held {pushAnswers = answers}) $ withFix shownWorld7Unset
            (result, _, _) = updateOn refusing unset79
        failure <- failureOf result
        failure.writes
            @?= [FetchRan (main :| [topic, fix]), MergeRan MergeRanData {number = PullNumber 7, branch = main}]
    , testCase "a lone show whose head part passes the bound prints it whole and is saved; the next call pushes" $ do
        let manyRules = ["docs/agents/r" <> show n <> ".md" | n <- [1 .. 3000 :: Int]]
            ruled = withNames [(CommitPair base0 mainTip, manyRules)] world7
            (result, after, _) = updateOn ruled inputRules
        report <- reportOf result
        assertEqual "the head part printed, the tail cut whole" (Just $ TailCut 3) (printedOf7 report)
        _ <- savedOn after
        let (next, _, calls) = updateOn after inputRules
        reportOf next >>= (@?= single (Updated UpdatedData {head = merged, merged = [main]}))
        assertEqual "topic pushed on the next call" [GitWriteAtData topicTree topic] (pushes calls)
    , testCase "a later show whose head part does not fit is not saved, and its line says it shows again" $ do
        -- 7 and 9 share main as their base, so both shows list main's 3000
        -- rule files: 7's head part, the first, prints, and 9's cannot fit.
        let manyRules = ["docs/agents/r" <> show n <> ".md" | n <- [1 .. 3000 :: Int]]
            crowded =
                withNames [(CommitPair base0 mainTip, manyRules), (CommitPair base0 fixHead, ["src/f.hs"])] $
                    withFix world7
            rules79 = inputWith (Just [rulePath "docs/agents/"]) Nothing Post [PullNumber 7, PullNumber 9]
            (result, after, _) = updateOn crowded rules79
        report <- reportOf result
        assertEqual "7's head part, the first, printed" True (printedOf7 report /= Just HeadLeftOut)
        case outcomeOf 9 report of
            Just (Shown shownData) -> shownData.printed @?= HeadLeftOut
            other -> assertFailure $ "expected 9 shown, got " <> show other
        assertEqual "no state file of 9" Nothing (Map.lookup stateFile9 after.disk)
        assertContains "so it was not saved and the next call shows it again" $ renderPullUpdate Nothing report
    , testCase "a save that fails answers with the report, every show in it, exit 5 naming the saves made" $ do
        let refusing =
                (withNames [(CommitPair base0 fixHead, ["src/f.hs"])] $ withFix world7)
                    { writeRefused = \path -> if path == stateFile9 then Just NoPermission else Nothing
                    }
            (result, after, _) = updateOn refusing unset79
        failure <- failureOf result
        failure.writes @?= [FetchRan (main :| [topic, fix]), ShowSaved (PullNumber 7)]
        case failure.failure of
            UpdateStateUnusable unusable -> unusable.path @?= stateFile9
            other -> assertFailure $ "expected 9's state file unusable, got " <> show other
        assertEqual
            "the report carries both shows"
            (Just [True, True])
            (map (isShown . (.outcome)) . (.report.pulls) <$> failure.report)
        assertEqual
            "9's save failed, none after it untried"
            (Just (PullNumber 9, []))
            ((\unsaved -> (unsaved.failedSave, unsaved.untried)) <$> failure.report)
        _ <- savedOn after
        shellCode (pullUpdateErrorExit failure) @?= 5
        printedReport <- maybe (assertFailure "expected the report carried") pure failure.report
        assertEqual
            "the verdict FAIL, naming the save that failed"
            "FAIL: #9's show could not be saved; 2 shown"
            (T.takeWhile (/= '\n') $ renderPullUpdateUnsaved Nothing printedReport)
        assertGolden "pr-update-unsaved.json" printedReport
    , testCase "a worktree git lists whose directory is gone is no worktree: refused before any write; exit 3" $ do
        let gone = world7 {directories = []}
            (result, _, calls) = updateOn gone input7
        refusals <- refusalsOf result
        refusals @?= RefusedPull (PullNumber 7) (NoWorktree topic) :| []
        assertEqual "nothing fetched" [] (fetches calls)
    ]


-- | The command's failures, its exits and its counts.
failureTests :: [TestTree]
failureTests =
    [ testCase "a fetch git refuses stops the run before any write: git's line, exit 6" $ do
        let line = "fatal: unable to access origin"
            refused = withCheckout (\held -> held {fetchRefused = Just line}) world7
            (result, _, _) = updateOn refused input7
        failure <- failureOf result
        let refusedFetch = GitExited GitExitedData {read = ReadFetch, code = code128, line}
        failure @?= beforeWrites (UpdateGitFailed refusedFetch)
        shellCode (pullUpdateErrorExit failure) @?= 6
    , testCase "a number GitHub does not have stops the run before any write; exit 2" $ do
        let (result, _, _) = updateOn world7 $ inputFor [PullNumber 9]
        failure <- failureOf result
        failure @?= beforeWrites (UpdateGitHubUnread $ NotFound $ pullPath repository $ PullNumber 9)
        shellCode (pullUpdateErrorExit failure) @?= 2
    , testCase "a read that fails after the fetch alone exits as its failure does: git's, exit 6, doctor next" $ do
        let lost = withCheckout (\held -> held {blobs = Map.empty}) world7
            (result, _, _) = updateOn lost input7
        failure <- failureOf result
        failure.writes @?= [FetchRan (main :| [topic])]
        case failure.failure of
            UpdateGitFailed (GitExited exited) -> exited.read @?= ReadFileAt
            other -> assertFailure $ "expected the file read to fail, got " <> show other
        shellCode (pullUpdateErrorExit failure) @?= 6
        let stop = pullUpdateStop "pr update" Nothing failure
        assertEqual "the failure's own what, no write named" "git could not answer" stop.what
        assertEqual "doctor next" (Just "agent-session-tools doctor") (fmap (.unNextCommand) stop.next)
    , testCase "a state file that does not decode after the fetch alone exits as its failure does; exit 6" $ do
        let garbled = world7 {disk = Map.insert stateFile7 "not json" world7.disk}
            (result, _, _) = updateOn garbled input7
        failure <- failureOf result
        failure.writes @?= [FetchRan (main :| [topic])]
        case failure.failure of
            UpdateStateUnusable unusable -> unusable.path @?= stateFile7
            other -> assertFailure $ "expected the state file unusable, got " <> show other
        shellCode (pullUpdateErrorExit failure) @?= 6
    , testCase "a read that fails after a merge stops the run naming every write made; exit 5" $ do
        let failing = withFix shownWorld7Unset
            (result, _, _) = updateOn failing unset79
        failure <- failureOf result
        failure.writes
            @?= [ FetchRan (main :| [topic, fix])
                , MergeRan MergeRanData {number = PullNumber 7, branch = main}
                , PushRan (PullNumber 7)
                ]
        shellCode (pullUpdateErrorExit failure) @?= 5
    , testCase "every outcome's exit, by enumeration through pullUpdateExit" $
        mapM_
            (\(outcome, expected) -> assertEqual (show outcome) expected $ pullUpdateExit $ single outcome)
            [ (Updated UpdatedData {head = merged, merged = []}, Done)
            , (UpToDate MergeBehind, Done)
            , (Skipped MergeClean, Done)
            , (Shown shown7, Done)
            , (WouldUpdate wouldUpdate7, Done)
            , (WouldUpdate wouldFastForward7, Done)
            , (conflictOn "a", SubjectFailed)
            , (MergeDeclined $ declinedWith NoMergeLeft, SubjectFailed)
            , (CommitHeld heldMerge7, SubjectFailed)
            , (PushRefused pushRefused7, SubjectFailed)
            , (NoMergeBaseHere NoMergeBaseData {base = main, worktree = topicTree}, SubjectFailed)
            ]
    , testCase "every error's exit, by enumeration through pullUpdateErrorExit" $
        mapM_
            (\(failure, expected) -> assertEqual (show failure) expected $ shellCode $ pullUpdateErrorExit failure)
            [ (beforeWrites $ UpdateGitHubUnread $ NotFound $ pullPath repository $ PullNumber 9, 2)
            , (beforeWrites gitLost, 6)
            , (beforeWrites stateLost, 6)
            , (beforeWrites pushLost, 6)
            , (afterFetch gitLost, 6)
            , (afterFetch stateLost, 6)
            , (afterFetch pushLost, 6)
            , (afterMerge gitLost, 5)
            , (afterMerge stateLost, 5)
            , (afterMerge pushLost, 5)
            , (afterWrite (PushRan $ PullNumber 7) gitLost, 5)
            , (afterWrite (ShowSaved $ PullNumber 7) stateLost, 5)
            ]
    , testCase "the state file round-trips through its codec, version 1" $ do
        let saved = SavedShow {baseTip = mainTip, headTip = topicHead, localHead = topicHead, gained = gained7}
        decodeStateFile updateStateCodec (encodeStateFile updateStateCodec saved) @?= Right saved
    ]


-- | The pure decisions, clause by clause.
decisionTests :: [TestTree]
decisionTests =
    [ testCase "the worktree holding a branch: the first git lists; none when no worktree has it" $ do
        let listed =
                [ Worktree "/w" (Just main) Unlocked
                , Worktree "/wt/a" (Just topic) Unlocked
                , Worktree "/wt/b" (Just topic) Locked
                , Worktree "/wt/c" Nothing Unlocked
                ]
        worktreeOf topic listed @?= Just "/wt/a"
        worktreeOf elsewhere listed @?= Nothing
    , testCase "the refusals: the first clause per pull request; changed and in progress both; untracked rows none" $ do
        let candidate branches worktree = UpdateCandidate {number = PullNumber 7, branches, worktree}
            clean = Just WorktreeFacts {path = topicTree, rows = [untrackedRow, ignoredRow], inProgress = Nothing}
            both = Just WorktreeFacts {path = topicTree, rows = [conflictRow], inProgress = Just MergeInProgress}
            refusalsFor one = map (.refusal) . NE.toList <$> updateRefusals [one]
        refusalsFor (candidate branches7 clean) @?= Nothing
        refusalsFor (candidate (branchesWith Merged topic HeadInAnotherRepository MergeBehind) Nothing)
            @?= Just [PullNotOpen Merged]
        refusalsFor (candidate (branchesWith Open topic HeadInAnotherRepository MergeBehind) Nothing)
            @?= Just [ForkHead topic]
        refusalsFor (candidate branches7 Nothing) @?= Just [NoWorktree topic]
        refusalsFor (candidate branches7 both)
            @?= Just
                [ WorktreeChanged WorktreeChangedData {worktree = topicTree, rows = conflictRow :| []}
                , WorktreeBusy WorktreeBusyData {worktree = topicTree, inProgress = MergeInProgress}
                ]
    , testCase "the merge states acted on, by enumeration: BEHIND and DIRTY alone" $
        filter isActedOn [minBound .. maxBound] @?= [MergeBehind, MergeDirty]
    , testCase "the fetch names each base, then each head, once, in the pull requests' order" $
        fetchedBranches (branches7 :| [branchesWith Open fix HeadInThisRepository MergeBehind])
            @?= main :| [topic, fix]
    , testCase "the step, clause by clause, the first that fits winning" $ do
        let facts =
                StepFacts
                    { baseTip = mainTip
                    , headTip = topicHead
                    , headNow = topicHead
                    , baseInHead = False
                    , headTipInHead = True
                    , mergeBase = Just base0
                    , saved = Nothing
                    }
            savedAt baseTip headTip localHead = Just SavedShow {baseTip, headTip, localHead, gained = gained7}
            shownTips = savedAt mainTip topicHead topicHead
        updateStep facts @?= ShowGained base0
        updateStep facts {mergeBase = Nothing, baseInHead = True, saved = shownTips} @?= StopNoMergeBase
        updateStep facts {baseInHead = True, saved = shownTips} @?= AlreadyUpToDate
        updateStep facts {baseInHead = True, headNow = resolved} @?= ShowGained base0
        updateStep facts {baseInHead = True, headNow = resolved, saved = savedAt mainTip topicHead resolved}
            @?= MergeShown
        updateStep facts {saved = shownTips} @?= MergeShown
        updateStep facts {saved = savedAt base0 topicHead topicHead} @?= ShowGained base0
        updateStep facts {saved = savedAt mainTip remoteExtra topicHead} @?= ShowGained base0
        updateStep facts {saved = savedAt mainTip topicHead localWork} @?= ShowGained base0
        updateStep facts {headTipInHead = False, baseInHead = True, saved = shownTips} @?= MergeShown
    , testCase "the dry run's plan, clause by clause: the remote head's merge, the base's, the push" $ do
        let factsOf baseInHead remoteHead = DryRunFacts {headBranch = topic, base = main, baseInHead, remoteHead}
            remote headBehind baseInRemote = Just RemoteHeadFacts {headBehind, baseInRemote}
            planned claim expectedMerges expectedPush given =
                assertEqual claim DryRunPlan {merges = expectedMerges, pushes = expectedPush} (dryRunPlan given)
        planned "HEAD holds the remote tip: the base's merge alone, a push" [main] True $ factsOf False Nothing
        planned "HEAD holds both tips: no merge, a push" [] True $ factsOf True Nothing
        planned "the remote head holds neither: both merges, the remote head's first, a push" [topic, main] True $
            factsOf False (remote False False)
        planned "diverged, the remote head holding the base's tip: its merge alone, a push" [topic] True $
            factsOf False (remote False True)
        planned "HEAD behind a remote head holding the base's tip: a fast-forward, no push" [topic] False $
            factsOf False (remote True True)
        planned "HEAD behind a remote head lacking the base's tip: both merges, a push" [topic, main] True $
            factsOf False (remote True False)
    , testCase "the commits holding a term: each, in the order given, with its terms; none when none holds one" $ do
        let commitOf sha message = Commit {sha, message}
        assertEqual
            "the two holding the trailer, in order, the clean one left out"
            (Just $ HeldCommit resolved trailerOnLine3 :| [HeldCommit localWork trailerOnLine3])
            (heldCommits terms [commitOf resolved attributed, commitOf merged "Clean", commitOf localWork attributed])
        assertEqual "none held" Nothing (heldCommits terms [commitOf merged "Clean"])
    , testCase "a declined merge: a conflict when a row is unmerged, else declined naming the merge left or none" $ do
        let stop rows inProgress =
                MergeStop {stopped = main, merged = [], worktree = topicTree, output = overwritten, rows, inProgress}
        mergeStopped (stop [conflictRow, modifiedRow] $ Just MergeInProgress) @?= conflictOn "src/a.hs"
        mergeStopped (stop [modifiedRow] $ Just MergeInProgress) @?= MergeDeclined (declinedWith MergeLeftInProgress)
        mergeStopped (stop [] Nothing) @?= MergeDeclined (declinedWith NoMergeLeft)
        let afterTopic =
                MergeStop
                    { stopped = main
                    , merged = [topic]
                    , worktree = topicTree
                    , output = overwritten
                    , rows = []
                    , inProgress = Nothing
                    }
        assertEqual
            "a declined merge after origin/topic's names it merged before"
            (Just [topic])
            (case mergeStopped afterTopic of MergeDeclined declined -> Just declined.merged; _ -> Nothing)
    , testCase "the definitions' files: those an entry's files pattern matches, once each, in the hunks' order" $
        definitionFiles [haskellDefinitions] (hunks7 <> take 1 hunks7) @?= ["src/a.hs", "src/b.hs"]
    , testCase "the definitions' files pass over a path git quoted, whose text no read could name" $ do
        let unanchored = Definition {filePattern = regexOf "\\.hs", linePattern = regexOf "::"}
            quotedPath = "\"src/q\\ta.hs\""
        assertEqual
            "the quoted path left out, the plain one kept"
            ["src/b.hs"]
            (definitionFiles [unanchored] [Hunk quotedPath 1 1 [HunkLine 1 "x :: y"], Hunk "src/b.hs" 1 1 []])
    , testCase "the rule paths: an exact path names itself alone; a directory every path under it, not its twin" $ do
        let named = ruleFilesAmong [rulePath "AGENTS.md", rulePath "docs/agents/"]
        assertEqual
            "AGENTS.md and docs/agents/x.md named; docs/agentsx and AGENTS.md.bak not"
            ["AGENTS.md", "docs/agents/x.md"]
            (named ["AGENTS.md", "AGENTS.md.bak", "docs/agents/x.md", "docs/agentsx/y.md", "src/a.hs"])
    , testCase "what the base gained: both sides marked, the rule files named, an added and a changed definition" $
        baseGained (factsWith input7.rulePaths input7.definitions hunks7 texts7Read) @?= gained7
    , testCase "without rule-paths or definitions, each check did not run" $ do
        let unset = baseGained $ factsWith Nothing Nothing hunks7 texts7Read
        (unset.ruleFiles, unset.definitions) @?= (RulePathsUnset, DefinitionsUnset)
    , testCase "a body-changed definition is the nearest match at or above the hunk; none above line 1; added wins" $ do
        let text = "f :: Int\nf = 1\ng :: Int\ng =\n  2\n"
            texts = Map.fromList [("src/a.hs", text)]
            found hunk = (.definitions) $ baseGained $ factsWith Nothing (Just [haskellDefinitions]) [hunk] texts
        found (Hunk "src/a.hs" 5 1 [])
            @?= DefinitionsFound [DefinitionLine "src/a.hs" 3 "g :: Int" DefinitionBodyChanged]
        found (Hunk "src/a.hs" 3 1 [HunkLine 3 "g :: Int"])
            @?= DefinitionsFound [DefinitionLine "src/a.hs" 3 "g :: Int" DefinitionAdded]
        found (Hunk "src/a.hs" 0 0 []) @?= DefinitionsFound []
        found (Hunk "README.md" 2 1 [HunkLine 2 "x :: y"]) @?= DefinitionsFound []
    , testCase "the cut over several shows: every head part first, then the tails in number order" $ do
        let printed = cutShows gainedShown [(PullNumber 7, showReadOf manyShown), (PullNumber 9, showReadOf shown7)]
        -- After both head parts (30 and 105 characters with their
        -- newlines), 19865 remain: 7's tail keeps its three heading and
        -- commit lines (70), files f1 to f1493 (12879 for the first 999,
        -- then 494 lines of 14), exactly 19865; 1510 of its 3006 lines are
        -- left out, and 9's tail of 7 lines gets none.
        printed @?= [TailCut 1510, TailCut 7]
        let cost = sum . map ((+ 1) . T.length)
            headCost =
                cost $ showHead (PullNumber 7) (showReadOf manyShown) <> showHead (PullNumber 9) (showReadOf shown7)
            tailCost = cost $ take (length (showTail $ showReadOf manyShown) - 1510) (showTail $ showReadOf manyShown)
        assertEqual "the kept lines fill the bound exactly" gainedShown (headCost + tailCost)
        assertEqual "one more line would pass it" True (headCost + tailCost + 14 > gainedShown)
    , testCase "the cut places the first head part whatever its size, then leaves out a later one too big" $ do
        let rules = ["docs/r" <> show n <> ".md" | n <- [1 .. 3000 :: Int]]
            manyRules = gainedWith [GainedFile rule BaseAlone | rule <- rules] (RuleFilesNamed rules) DefinitionsUnset
        -- The first's tail: main's commit under its heading and the
        -- definitions' line, cut whole once its head took the bound.
        cutShows gainedShown [(PullNumber 7, showReadOf $ shownWith manyRules), (PullNumber 9, showReadOf shown7)]
            @?= [TailCut 3, HeadLeftOut]
        cutShows gainedShown [(PullNumber 9, showReadOf shown7), (PullNumber 7, showReadOf $ shownWith manyRules)]
            @?= [PrintedWhole, HeadLeftOut]
    ]


-- | The text forms.
textTests :: [TestTree]
textTests =
    [ testCase "a show: the verdict, the line with the counts, then the block in order, the next line last" $ do
        let text = renderPullUpdate Nothing $ single $ Shown shown7
        assertVerdictAscii text
        T.lines text
            @?= [ "OK: 1 shown"
                , "#7  shown  what origin/main gained: 1 commit, 3 files, 1 changed on both sides, 1 rule file,"
                    <> " 2 definitions"
                , "== #7 what origin/main gained"
                , "  rule files:"
                , "    docs/agents/cli.md"
                , "  changed on both sides:"
                , "    src/a.hs"
                , "  commits on origin/main:"
                , "    " <> T.take 12 mainTip.unSha <> "  Main moves"
                , "  other files:"
                , "    README.md"
                , "  definitions:"
                , "    src/a.hs:2  body changed  f :: Int"
                , "    src/b.hs:1  added  g :: Int"
                , "next: agent-session-tools pr update 7"
                ]
    , testCase "a head part: a rule file changed on both sides keeps the mark; the commits to push and merge" $ do
        let both =
                gained7
                    { files = [GainedFile "docs/agents/cli.md" BothSides]
                    , localCommits = [RangeCommit localWork "Local work"]
                    , remoteCommits = [RangeCommit remoteExtra "Someone's commit"]
                    }
        showHead (PullNumber 7) (showReadOf $ shownWith both)
            @?= [ "== #7 what origin/main gained"
                , "  rule files:"
                , "    docs/agents/cli.md  (changed on both sides)"
                , "  commits on HEAD to push (origin/topic lacks them):"
                , "    " <> T.take 12 localWork.unSha <> "  Local work"
                , "  commits on origin/topic to merge first:"
                , "    " <> T.take 12 remoteExtra.unSha <> "  Someone's commit"
                ]
        assertContains
            "what origin/main gained: 1 local commit to push, 1 commit on origin/topic to merge first, 1 commit,"
            (renderPullUpdate Nothing $ single $ Shown $ shownWith both)
    , testCase "the next line rides --profile; over several shows it names each" $ do
        let two = PullUpdateReport Post [PullUpdated (PullNumber number) $ Shown shown7 | number <- [7, 9]]
        assertLastLine "next: agent-session-tools --profile 'p q' pr update 7 9" $
            renderPullUpdate (Just $ ProfileName "p q") two
    , testCase "the next line, the first that fits: a show's pr update, a missing merge base's fetch, watch" $ do
        let updated = PullUpdated (PullNumber 7) $ Updated UpdatedData {head = merged, merged = [main]}
            missing = PullUpdated (PullNumber 8) $ NoMergeBaseHere NoMergeBaseData {base = main, worktree = topicTree}
            shown = PullUpdated (PullNumber 9) $ Shown shown7
            lastOf = last . T.lines . renderPullUpdate Nothing . PullUpdateReport Post
        lastOf [updated, missing, shown] @?= "next: agent-session-tools pr update 9"
        lastOf [updated, missing]
            @?= "next: git -C '/wt/topic' fetch --deepen=2147483647 origin '+refs/heads/main:refs/remotes/origin/main'"
        lastOf [updated] @?= "next: agent-session-tools watch 7 --wait"
    , testCase "an update: the pushed head and the merges, then watch --wait over the ones updated" $
        T.lines (renderPullUpdate Nothing $ single $ Updated UpdatedData {head = merged, merged = [main]})
            @?= [ "OK: 1 updated"
                , "#7  updated  pushed " <> merged.unSha <> ", merged origin/main"
                , "next: agent-session-tools watch 7 --wait"
                ]
    , testCase "an update with no merge: the shown local commits pushed" $
        assertContains
            ("#7  updated  pushed " <> resolved.unSha <> ", the shown local commits; nothing merged")
            (renderPullUpdate Nothing $ single $ Updated UpdatedData {head = resolved, merged = []})
    , testCase "up to date: HEAD holds the base's tip and is the remote branch's tip; GitHub has not caught up" $
        assertContains
            ( "#7  up to date  HEAD holds the base's tip and is the remote branch's tip; GitHub's merge state BEHIND"
                <> " has not caught up"
            )
            (renderPullUpdate Nothing $ single $ UpToDate MergeBehind)
    , testCase "a conflict: FAIL, each command of its line whole in the worktree, the paths indented; no next" $ do
        let text =
                renderPullUpdate (Just $ ProfileName "p q") $
                    PullUpdateReport
                        Post
                        [ PullUpdated (PullNumber 7) $ conflictOn "src/a\rb.hs"
                        , PullUpdated (PullNumber 9) $ Skipped MergeUnknown
                        ]
        assertVerdictAscii text
        T.lines text
            @?= [ "FAIL: 1 skipped, 1 conflict"
                , "#7  conflict  merging origin/main stopped on 1 unmerged path in /wt/topic; resolve each path, then"
                    <> " git -C '/wt/topic' add -- 'src/a\rb.hs' and git -C '/wt/topic' commit --no-edit end the merge;"
                    <> " agent-session-tools --profile 'p q' pr update 7 then shows what is left to merge and"
                    <> " the commits to push; or git -C '/wt/topic' merge --abort"
                , "    src/a?b.hs"
                , "#9  skipped   merge state UNKNOWN: GitHub cannot determine it yet; call again later"
                ]
    , testCase "no merge base: the line names the fetch, the shallow check and the merge, each in the worktree" $ do
        let text = renderPullUpdate Nothing $ single $ NoMergeBaseHere missingBase7
        assertContains
            ( "#7  no merge base  HEAD in /wt/topic has no merge base with origin/main: git -C '/wt/topic' fetch"
                <> " --deepen=2147483647 origin '+refs/heads/main:refs/remotes/origin/main' deepens a shallow clone;"
                <> " while git -C '/wt/topic' rev-parse --is-shallow-repository prints true, fetch the history whole"
                <> " from the remote it came from and never merge; once it prints false, the branch shares no history"
                <> " with its base and git -C '/wt/topic' merge --allow-unrelated-histories 'origin/main' gives it one;"
                <> " then agent-session-tools pr update 7"
            )
            text
        assertLastLine
            "next: git -C '/wt/topic' fetch --deepen=2147483647 origin '+refs/heads/main:refs/remotes/origin/main'"
            text
    , testCase "a declined merge and a refused push print git's output under their line and their way out" $ do
        let text =
                renderPullUpdate Nothing $
                    PullUpdateReport
                        Post
                        [ PullUpdated (PullNumber 7) $ MergeDeclined $ declinedWith MergeLeftInProgress
                        , PullUpdated (PullNumber 8) $ MergeDeclined $ declinedWith NoMergeLeft
                        , PullUpdated (PullNumber 9) $ PushRefused pushRefused7
                        ]
        assertContains
            ( "a merge is left in progress: mend what git's output names, then git -C '/wt/topic' commit --no-edit"
                <> " ends it and agent-session-tools pr update 7 shows what is left; or git -C '/wt/topic' merge"
                <> " --abort"
            )
            text
        assertContains
            "no merge is in progress: mend what git's output names in /wt/topic, then agent-session-tools pr update 8"
            text
        assertContains "    error: untracked files would be overwritten" text
        assertContains
            ( "the push of topic from /wt/topic was refused (exit 1); merged here and not pushed: origin/main; read"
                <> " git's output below and mend what it names, then agent-session-tools pr update 9 fetches again:"
                <> " it shows again when a tip or HEAD moved, else it pushes on the show already saved"
            )
            text
        assertContains "     ! [rejected] topic -> topic (fetch first)" text
    , testCase "a term in the commit at HEAD: the commit, the term and its line, the reword by hand, no amend" $ do
        let text = renderPullUpdate Nothing $ single $ CommitHeld heldMerge7
        assertContains
            ( "#7  term in commit  the commit "
                <> T.take 12 merged.unSha
                <> " holds term "
                <> trailerSpelling
                <> " on line 3 in /wt/topic; merged here and not pushed: origin/main; nothing pushed; a message may"
                <> " be git's own merge message, whose branch names can hold a term, or a hook's, which puts its term"
                <> " back on every rewrite until the hook is mended; only commits no origin/* ref holds are named, so"
                <> " rewording them rewrites nothing pushed: reword it by hand, then agent-session-tools pr update 7"
                <> " shows it again"
            )
            text
        assertNotContains "--amend" text
    , testCase "two commits holding a term, HEAD among them: both named, each to reword by hand" $ do
        let two =
                heldMerge7
                    { held = HeldCommit merged trailerOnLine3 :| [HeldCommit localWork trailerOnLine3]
                    }
            text = renderPullUpdate Nothing $ single $ CommitHeld two
        assertContains ("the commit " <> T.take 12 merged.unSha <> " holds term") text
        assertContains ("; the commit " <> T.take 12 localWork.unSha <> " holds term") text
        assertContains "reword each by hand, then agent-session-tools pr update 7 shows them again" text
    , testCase "a failed save's report: FAIL naming the save and the saves not tried; an unsaved cut names no file" $ do
        let cut =
                PullUpdateReport
                    Post
                    [PullUpdated (PullNumber number) $ Shown shown7 {printed = TailCut 2} | number <- [7, 9]]
            unsaved = UnsavedReport {report = cut, failedSave = PullNumber 7, untried = [PullNumber 9]}
            text = renderPullUpdateUnsaved Nothing unsaved
        assertEqual
            "the verdict"
            "FAIL: #7's show could not be saved and the saves after it (#9) were not tried; 2 shown"
            (T.takeWhile (/= '\n') text)
        assertContains
            ( "the 2 lines left out of #7's block are in no state file, since the show was not saved; the next call"
                <> " shows it again"
            )
            text
        assertNotContains "updates/" text
    , testCase "a term in a commit below HEAD: each commit held named, the reword by hand" $ do
        let below = CommitHeldData {worktree = topicTree, head = mergedTwice, merged = [], held = heldMerge7.held}
        assertContains
            ( "on line 3 in /wt/topic; nothing pushed; a message may be git's own merge message, whose branch"
                <> " names can hold a term, or a hook's, which puts its term back on every rewrite until the hook is"
                <> " mended; only commits no origin/* ref holds are named, so rewording them rewrites nothing pushed:"
                <> " reword it by hand, then agent-session-tools pr update 7 shows it again"
            )
            (renderPullUpdate Nothing $ single $ CommitHeld below)
    , testCase "a dry run: its verdict, the merge and the push it would make, the next call without the flag" $
        T.lines
            ( renderPullUpdate
                Nothing
                PullUpdateReport {mode = DryRun, pulls = [PullUpdated (PullNumber 7) $ WouldUpdate wouldUpdate7]}
            )
            @?= [ "OK: dry run, nothing merged, pushed or saved; 1 would update"
                , "#7  would update  merge origin/main, then push: git -C '/wt/topic' push --no-follow-tags"
                    <> " --no-recurse-submodules origin 'refs/heads/topic:refs/heads/topic'"
                , "next: agent-session-tools pr update 7"
                ]
    , testCase "a dry run of a fast-forward alone: the merge, and no push" $
        assertContains
            "#7  would update  merge origin/topic (a fast-forward to its tip); no push: origin holds the result"
            ( renderPullUpdate Nothing $
                PullUpdateReport DryRun [PullUpdated (PullNumber 7) $ WouldUpdate wouldFastForward7]
            )
    , testCase "under --dry-run a cut line names the dry run's JSON, never the state file a dry run does not save" $ do
        let cut = PullUpdateReport DryRun [PullUpdated (PullNumber 7) $ Shown shown7 {printed = TailCut 2}]
            leftOut = PullUpdateReport DryRun [PullUpdated (PullNumber 7) $ Shown shown7 {printed = HeadLeftOut}]
        assertContains
            ( "the 2 lines left out of #7's block are in the JSON of agent-session-tools pr update 7 --dry-run"
                <> " --json, which merges, pushes and saves nothing"
            )
            (renderPullUpdate Nothing cut)
        assertContains
            ( "; its block did not fit the 20000 characters printed; agent-session-tools pr update 7 --dry-run"
                <> " --json holds it whole"
            )
            (renderPullUpdate Nothing leftOut)
    , testCase "a declined merge after a first merge names the merge made before it" $
        assertContains
            "git declined merging origin/main in /wt/topic (exit 1) (merged before it: origin/topic);"
            ( renderPullUpdate Nothing $
                single $
                    MergeDeclined
                        DeclinedMergeData
                            { stopped = main
                            , merged = [topic]
                            , output = overwritten
                            , left = NoMergeLeft
                            , worktree = topicTree
                            }
            )
    , testCase "a push declined with exit 0 and no line for the ref says so" $
        assertContains
            "the push of topic from /wt/topic was refused (exit 0, no line for the ref read as pushed);"
            ( renderPullUpdate Nothing $
                single $
                    PushRefused
                        PushRefusedData
                            { branch = topic
                            , merged = []
                            , output =
                                PushDeclinedData {code = Nothing, stderr = "", stdout = "Everything up-to-date\n"}
                            , worktree = topicTree
                            }
            )
    , testCase "without rule-paths or definitions the line and the block say the checks did not run" $ do
        let unset = shownWith $ gainedWith gained7.files RulePathsUnset DefinitionsUnset
            text = renderPullUpdate Nothing $ single $ Shown unset
        assertContains "rule files not checked (no rule-paths in the profile)" text
        assertContains "  definitions: not checked (no definitions in the profile)" text
    , testCase "the cut over two shows: each head part whole, the tails cut, each cut line naming its state file" $ do
        let printed = cutShows gainedShown [(PullNumber 7, showReadOf manyShown), (PullNumber 9, showReadOf shown7)]
            report =
                PullUpdateReport
                    Post
                    [ PullUpdated (PullNumber number) $ Shown shownData {printed = cut}
                    | (number, shownData, cut) <- zip3 [7, 9] [manyShown, shown7] printed
                    ]
            printedLines = T.lines $ renderPullUpdate Nothing report
            -- The verdict and the two pull request lines come first.
            blockLines = drop 3 printedLines
        assertEqual
            "7's head, 7's kept tail and cut line, then 9's head and its cut line, then the next line"
            ( showHead (PullNumber 7) (showReadOf manyShown)
                <> take (length (showTail $ showReadOf manyShown) - 1510) (showTail $ showReadOf manyShown)
                <> ["the 1510 lines left out of #7's block are in updates/7.json under the state dir"]
                <> showHead (PullNumber 9) (showReadOf shown7)
                <> ["the 7 lines left out of #9's block are in updates/9.json under the state dir"]
                <> ["next: agent-session-tools pr update 7 9"]
            )
            blockLines
    , testCase "no pull request to update" $
        renderPullUpdate Nothing (PullUpdateReport Post []) @?= "OK: no pull request to update\n"
    ]


-- | The stop lines.
stopTests :: [TestTree]
stopTests =
    [ testCase "the refusals: one line each, no next line, by enumeration of the refusals" $
        renderStops
            ( pullUpdateRefusalStops "pr update" $
                RefusedPull (PullNumber 7) changed7
                    :| [ RefusedPull (PullNumber 9) $ PullNotOpen Merged
                       , RefusedPull (PullNumber 3) $ PullNotOpen Closed
                       , RefusedPull (PullNumber 4) $ ForkHead topic
                       , RefusedPull (PullNumber 5) $ NoWorktree elsewhere
                       , RefusedPull (PullNumber 6) $ busyWith MergeInProgress
                       , RefusedPull (PullNumber 8) $ busyWith CherryPickInProgress
                       ]
            )
            @?= T.unlines
                [ "agent-session-tools: pr update: #7's worktree has a tracked change (/wt/topic); the row  M src/a.hs;"
                    <> " commit or stash it, then update again."
                , "agent-session-tools: pr update: #9 is not open (GitHub); it is merged; an update brings the base"
                    <> " into an open pull request's branch."
                , "agent-session-tools: pr update: #3 is not open (GitHub); it is closed; an update brings the base"
                    <> " into an open pull request's branch."
                , "agent-session-tools: pr update: #4's head is in another repository (GitHub); its branch topic is a"
                    <> " fork's, which this checkout's origin does not hold; update it from a clone of the fork."
                , "agent-session-tools: pr update: no worktree here has #5's branch elsewhere checked out (the"
                    <> " checkout); the update merges in the pull request's own worktree; check the branch out in one"
                    <> " (git worktree add); a worktree whose directory is gone counts as none (git worktree"
                    <> " prune drops it; a locked one only after git worktree unlock)."
                , "agent-session-tools: pr update: a merge is in progress in #6's worktree (/wt/topic); finish it or"
                    <> " abort it first, then update again."
                , "agent-session-tools: pr update: a cherry-pick is in progress in #8's worktree (/wt/topic); finish it"
                    <> " or abort it first, then update again."
                ]
    , testCase "a worktree with several tracked changes: one stop line per row, the worktree in each" $
        renderStops
            ( pullUpdateRefusalStops "pr update" $
                RefusedPull
                    (PullNumber 7)
                    (WorktreeChanged WorktreeChangedData {worktree = topicTree, rows = modifiedRow :| [stagedRow]})
                    :| []
            )
            @?= T.unlines
                [ "agent-session-tools: pr update: #7's worktree has a tracked change (/wt/topic); the row  M src/a.hs;"
                    <> " commit or stash it, then update again."
                , "agent-session-tools: pr update: #7's worktree has a tracked change (/wt/topic); the row M  src/b.hs;"
                    <> " commit or stash it, then update again."
                ]
    , testCase "a fetch refused: its what, git's line, doctor next" $ do
        let stop =
                pullUpdateStop "pr update" Nothing $
                    beforeWrites $
                        UpdateGitFailed $
                            GitExited GitExitedData {read = ReadFetch, code = code128, line = "fatal: nope"}
        stop.what @?= "the fetch from origin failed"
        fmap (.unNextCommand) stop.next @?= Just "agent-session-tools doctor"
    , testCase "GitHub unread: GitHub's stop, its site GitHub" $ do
        let notFound = NotFound $ pullPath repository $ PullNumber 9
            stop = pullUpdateStop "pr update" Nothing $ beforeWrites $ UpdateGitHubUnread notFound
        (stop.what, stop.site, stop.next) @?= ("GitHub could not be read", "GitHub", Nothing)
    , testCase "a push git could not run after the fetch alone: its own what, the process's line, doctor next" $ do
        let stop = pullUpdateStop "pr update" Nothing $ afterFetch pushLost
        stop.what @?= "git could not run the push"
        assertContains "not installed" stop.why
        fmap (.unNextCommand) stop.next @?= Just "agent-session-tools doctor"
    , testCase "a push git could not run after a merge: the run wrote, the writes named, no next" $ do
        let stop = pullUpdateStop "pr update" Nothing $ afterMerge pushLost
        stop.what @?= "the run wrote, then git could not run the push"
        stop.next @?= Nothing
    , testCase "a state file that does not decode: the file named, its removal next" $ do
        let stop = pullUpdateStop "pr update" Nothing $ beforeWrites stateLost
        (stop.what, stop.site) @?= ("the state file could not be used", T.pack stateFile7)
        fmap (.unNextCommand) stop.next @?= Just ("rm -f '" <> T.pack stateFile7 <> "'")
    , testCase "a failure after writes names every write made, in order, and no next command" $ do
        let stop =
                pullUpdateStop
                    "pr update"
                    Nothing
                    PullUpdateError
                        { failure =
                            UpdateGitFailed $
                                GitExited GitExitedData {read = ReadFileAt, code = code128, line = "fatal: gone"}
                        , writes =
                            [ FetchRan (main :| [topic])
                            , MergeRan MergeRanData {number = PullNumber 7, branch = main}
                            , PushRan (PullNumber 7)
                            , ShowSaved (PullNumber 9)
                            ]
                        , report = Nothing
                        }
        stop.what @?= "the run wrote, then git could not answer"
        assertContains
            ( "written so far: the fetch of main, topic; the merge of origin/main in the worktree of #7; the push of"
                <> " #7; the state file of #9"
            )
            stop.why
        stop.next @?= Nothing
    ]


-- | Run the update on a world, on every fake it uses, the push through
-- the fake git under 'Post' and through 'runGitPushDryRun' under
-- 'DryRun', as the stack picks them: what it answered, the world after
-- it, and the calls it made.
updateOn :: World -> UpdateInput -> (Answer, World, [FakeCall])
updateOn held input = case input.mode of
    Post -> runWith runGitPushFake
    DryRun -> runWith runGitPushDryRun
  where
    runWith pushWith =
        let ((result, _), after, calls) =
                runPureEff $
                    runFake held $
                        runFilesFake $
                            runGitFake $
                                pushWith $
                                    runPullsFake $
                                        runActivityFake $
                                            runLogCollect $
                                                updatePulls input
         in (result, after, calls)


-- | What a run of the update answers.
type Answer = Either PullUpdateError (Either (NonEmpty RefusedPull) PullUpdateReport)


-- | The world after a run of the update.
afterRun :: World -> UpdateInput -> World
afterRun held input = let (_, after, _) = updateOn held input in after


-- | The world after 7's show with the profile's two keys: the next run
-- merges and pushes.
shownWorld7 :: World
shownWorld7 = afterRun world7 input7


-- | The world after 7's show with neither key.
shownWorld7Unset :: World
shownWorld7Unset = afterRun world7 inputUnset


-- | The report of a run, or the case fails.
reportOf :: Answer -> IO PullUpdateReport
reportOf result = assertRight result >>= either (assertFailure . ("expected a report, got refusals: " <>) . show) pure


-- | The refusals of a run, or the case fails.
refusalsOf :: Answer -> IO (NonEmpty RefusedPull)
refusalsOf result = assertRight result >>= either pure (assertFailure . ("expected refusals, got a report: " <>) . show)


-- | The error of a run, or the case fails.
failureOf :: Answer -> IO PullUpdateError
failureOf = either pure (assertFailure . ("expected an error, got " <>) . show)


-- | A failure before any write.
beforeWrites :: UpdateFailure -> PullUpdateError
beforeWrites failure = PullUpdateError {failure, writes = [], report = Nothing}


-- | A failure after the fetch of main, its one write.
afterFetch :: UpdateFailure -> PullUpdateError
afterFetch failure = PullUpdateError {failure, writes = [FetchRan (main :| [])], report = Nothing}


-- | A failure after the fetch of main and the merge of origin/main in
-- 7's worktree.
afterMerge :: UpdateFailure -> PullUpdateError
afterMerge = afterWrite $ MergeRan MergeRanData {number = PullNumber 7, branch = main}


-- | A failure after the fetch of main and the write given.
afterWrite :: UpdateWrite -> UpdateFailure -> PullUpdateError
afterWrite write failure = PullUpdateError {failure, writes = [FetchRan (main :| []), write], report = Nothing}


-- | Pull request 7's state file's path.
stateFile7 :: FilePath
stateFile7 = updateStateFile stateDir $ PullNumber 7


-- | Pull request 9's state file's path.
stateFile9 :: FilePath
stateFile9 = updateStateFile stateDir $ PullNumber 9


-- | The world where GitHub's update merged main's tip into origin/topic
-- (@githubMerge@), which HEAD lacks.
updatedOnGitHub :: World
updatedOnGitHub =
    withCommit githubMerge (FakeCommit [topicHead, mainTip] "Merge branch 'main' into topic") $
        withCheckout (\held -> held {upstream = Map.insert topic githubMerge held.upstream}) world7


-- | The refusal of topic's worktree with its modified row.
changed7 :: UpdateRefusal
changed7 = WorktreeChanged WorktreeChangedData {worktree = topicTree, rows = modifiedRow :| []}


-- | A conflict on merging origin/main into topic's worktree, on the path.
conflictOn :: FilePath -> UpdateOutcome
conflictOn path = Conflicted ConflictData {stopped = main, merged = [], unmerged = path :| [], worktree = topicTree}


-- | A pull request's held branches, keyed as the world holds them.
heldAs :: Int -> PullBranches -> ((Repository, PullNumber), PullBranches)
heldAs number branches = ((repository, PullNumber number), branches)


-- | A pull request skipped at a merge state.
skippedAs :: Int -> MergeStateStatus -> PullUpdated
skippedAs number state = PullUpdated (PullNumber number) $ Skipped state


-- | The world with a commit added to its graph.
withCommit :: Sha -> FakeCommit -> World -> World
withCommit sha commit = withCheckout $ \held -> held {graph = Map.insert sha commit held.graph}


-- | The world with a commit's message set.
withMessage :: Sha -> Text -> World -> World
withMessage sha message = withCheckout $ \held -> held {messagesByCommit = Map.insert sha message held.messagesByCommit}


-- | The world with more diff names scripted.
withNames :: [(CommitPair, [FilePath])] -> World -> World
withNames names = withCheckout $ \held -> held {namesBetween = Map.union (Map.fromList names) held.namesBetween}


-- | The world where origin/topic moved on to remoteExtra, another's
-- commit on topic's head that changed @src/a.hs@ and @README.md@.
withRemoteExtra :: World -> World
withRemoteExtra =
    withCheckout $ \held ->
        held
            { upstream = Map.insert topic remoteExtra held.upstream
            , graph = Map.insert remoteExtra (FakeCommit [topicHead] "Someone's commit") held.graph
            }


-- | The world with pull request 9 from fix into main, behind, in the
-- worktree @\/wt\/fix@ at fix's head; no diff names from the merge base
-- to fix's head are scripted.
withFix :: World -> World
withFix held =
    withCommit fixHead (FakeCommit [base0] "Fix work") $
        withCheckout withFixTree held {pullBranches = withPull9 held.pullBranches}
  where
    withPull9 = Map.insert (repository, PullNumber 9) fixBranches
    withFixTree checkout =
        checkout {worktrees = checkout.worktrees <> [fixTree], upstream = Map.insert fix fixHead checkout.upstream}
    fixTree = FakeWorktree {path = "/wt/fix", branch = Just fix, head = fixHead, rows = [], busy = Nothing}
    fixBranches =
        PullBranches
            { state = Open
            , head = PullHead fix fixHead
            , headRepository = HeadInThisRepository
            , base = main
            , mergeState = MergeBehind
            }


-- | A show of main into topic, with what the base gained given.
shownWith :: BaseGained -> ShownData
shownWith gained = ShownData {base = main, headBranch = topic, gained, printed = PrintedWhole}


-- | A report of pull request 7 alone.
single :: UpdateOutcome -> PullUpdateReport
single outcome = PullUpdateReport Post [PullUpdated (PullNumber 7) outcome]


-- | The branches each fetch named.
fetches :: [FakeCall] -> [NonEmpty Branch]
fetches calls = [fetched | FetchedBranches fetched <- calls]


-- | The merges among the calls.
merges :: [FakeCall] -> [GitWriteAtData]
merges calls = [ran | MergedRemote ran <- calls]


-- | The pushes among the calls.
pushes :: [FakeCall] -> [GitWriteAtData]
pushes calls = [ran | PushedBranch ran <- calls]


-- | Pull request 7's state file as the world holds it, decoded.
savedOn :: World -> IO SavedShow
savedOn held = do
    bytes <- maybe (assertFailure "no state file written") pure $ Map.lookup stateFile7 held.disk
    assertRight $ decodeStateFile updateStateCodec $ LBS.fromStrict bytes


-- | Pull request 7's state file as the world holds it, as JSON.
stateFileOn :: World -> IO Value
stateFileOn held = do
    bytes <- maybe (assertFailure "no state file written") pure $ Map.lookup stateFile7 held.disk
    assertRight $ Aeson.eitherDecode $ LBS.fromStrict bytes


-- | What the first entry's show gained, if it is a show.
shownGained :: PullUpdateReport -> Maybe BaseGained
shownGained report = case report.pulls of
    PullUpdated {outcome = Shown shownData} : _ -> Just shownData.gained
    _ -> Nothing


-- | How much of 7's show the text prints, if 7 was shown.
printedOf7 :: PullUpdateReport -> Maybe ShowPrinted
printedOf7 report = case outcomeOf 7 report of
    Just (Shown shownData) -> Just shownData.printed
    _ -> Nothing


-- | A pull request's outcome in the report.
outcomeOf :: Int -> PullUpdateReport -> Maybe UpdateOutcome
outcomeOf number report = (.outcome) <$> find ((== PullNumber number) . (.number)) report.pulls


-- | Whether the outcome is a show.
isShown :: UpdateOutcome -> Bool
isShown = \case
    Shown _ -> True
    _ -> False


-- | Whether the outcome is a commit held for a term.
isHeld :: UpdateOutcome -> Bool
isHeld = \case
    CommitHeld _ -> True
    _ -> False


-- | The world with its checkout changed.
withCheckout :: (FakeCheckout -> FakeCheckout) -> World -> World
withCheckout change held = held {checkout = change <$> held.checkout}


-- | The world with the merges' replies set.
withReplies :: Map Branch MergeReply -> World -> World
withReplies replies = withCheckout $ \held -> held {mergeReplies = replies}


-- | The world with topic's worktree replaced.
withTopicTree :: FakeWorktree -> World -> World
withTopicTree tree = withCheckout $ \held -> held {worktrees = tree : drop 1 held.worktrees}


-- | Topic's worktree at a head, with its rows and its operation in
-- progress.
treeWith :: Sha -> [StatusRow] -> Maybe InProgress -> FakeWorktree
treeWith at rows busy = FakeWorktree {path = topicTree, branch = Just topic, head = at, rows, busy}


-- | Topic's worktree as the world holds it.
topicTreeOf :: World -> Maybe FakeWorktree
topicTreeOf held = find ((== topicTree) . (.path)) . (.worktrees) =<< held.checkout


-- | The world: the checkout at @/w@ on main, pull request 7 from topic
-- into main, behind, topic checked out at @/wt/topic@; the remote's main
-- moved past the checkout's origin/main. The diff names held are each
-- pair's whole change over the graph: from the merge base to main's tip
-- the three files main's commit changed, to mainLater those and the file
-- its own commit added.
world7 :: World
world7 =
    emptyWorld
        { pullBranches = Map.fromList [((repository, PullNumber 7), branches7)]
        , directories = [topicTree, "/wt/fix"]
        , checkout =
            Just
                (fakeCheckout "/w" "https://github.test/example-org/example-repo.git" base0)
                    { currentBranch = Just main
                    , remoteBranches = Map.fromList [(main, base0), (topic, topicHead)]
                    , upstream = Map.fromList [(main, mainTip), (topic, topicHead)]
                    , worktrees = [treeWith topicHead [] Nothing]
                    , graph = commits
                    , namesBetween =
                        Map.fromList
                            [ (CommitPair base0 mainTip, ["docs/agents/cli.md", "src/a.hs", "README.md"])
                            , (CommitPair base0 topicHead, ["src/a.hs"])
                            , (CommitPair base0 mainLater, ["docs/agents/cli.md", "src/a.hs", "README.md", "src/c.hs"])
                            , (CommitPair base0 remoteExtra, ["src/a.hs", "README.md"])
                            , (CommitPair base0 localWork, ["src/a.hs", "src/l.hs"])
                            , (CommitPair base0 githubMerge, ["docs/agents/cli.md", "src/a.hs", "README.md"])
                            , (CommitPair mainTip githubMerge, ["src/a.hs"])
                            ]
                    , hunksBetween = Map.fromList [(CommitPair base0 mainTip, hunks7)]
                    , blobs = texts7
                    , mergeReplies = Map.fromList [(main, MergeMakes merged)]
                    , messagesByCommit =
                        Map.fromList
                            [ (merged, "Merge remote-tracking branch 'origin/main' into topic")
                            , (mergedTwice, "Merge remote-tracking branch 'origin/main' into topic")
                            ]
                    }
        }


-- | The commits of the world.
commits :: Map Sha FakeCommit
commits =
    Map.fromList
        [ (base0, FakeCommit [] "Start")
        , (topicHead, FakeCommit [base0] "Topic work")
        , (mainTip, FakeCommit [base0] "Main moves")
        , (mainLater, FakeCommit [mainTip] "Main moves again")
        ]


-- | Pull request 7's branches: open, from topic into main, behind.
branches7 :: PullBranches
branches7 = branchesWith Open topic HeadInThisRepository MergeBehind


-- | A pull request's branches at a state, from a head branch at topic's
-- head, in a repository, into main, at a merge state.
branchesWith :: PullState -> Branch -> HeadRepository -> MergeStateStatus -> PullBranches
branchesWith state headBranch headRepository mergeState =
    PullBranches {state, head = PullHead headBranch topicHead, headRepository, base = main, mergeState}


-- | The run's input: pull request 7, the rule paths and the definitions.
input7 :: UpdateInput
input7 = inputFor [PullNumber 7]


-- | The run's input for the numbers, with the rule paths and the
-- definitions, merging and pushing.
inputFor :: [PullNumber] -> UpdateInput
inputFor = inputWith (Just [rulePath "docs/agents/"]) (Just [haskellDefinitions]) Post


-- | The input with neither profile key: the world scripts no hunks for
-- the tips those cases fetch, which the definitions would read.
inputUnset :: UpdateInput
inputUnset = inputWith Nothing Nothing Post [PullNumber 7]


-- | 'inputUnset' over pull requests 7 and 9.
unset79 :: UpdateInput
unset79 = inputWith Nothing Nothing Post [PullNumber 7, PullNumber 9]


-- | The input with the rule paths alone.
inputRules :: UpdateInput
inputRules = inputWith (Just [rulePath "docs/agents/"]) Nothing Post [PullNumber 7]


-- | 'input7' under @--dry-run@.
dryInput7 :: UpdateInput
dryInput7 = inputWith (Just [rulePath "docs/agents/"]) (Just [haskellDefinitions]) DryRun [PullNumber 7]


-- | 'inputUnset' under @--dry-run@.
dryUnset7 :: UpdateInput
dryUnset7 = inputWith Nothing Nothing DryRun [PullNumber 7]


-- | The run's input from the profile's two keys, the mode and the
-- numbers, with every built-in term.
inputWith :: Maybe [RulePath] -> Maybe [Definition] -> WriteMode -> [PullNumber] -> UpdateInput
inputWith rulePaths definitions mode numbers =
    UpdateInput {repository, root = "/w", numbers, rulePaths, definitions, terms, mode, stateDir}


-- | The terms the runs check merge messages with: the built-in ones.
terms :: [Term]
terms = everyTerm []


-- | A merge message holding the attribution trailer on its third line,
-- spelled in pieces so the scan over this tree does not find it here.
attributed :: Text
attributed = "Merge remote-tracking branch 'origin/main' into topic\n\n" <> trailerSpelling <> " x"


-- | The attribution trailer's key as the tool spells it.
trailerSpelling :: Text
trailerSpelling = T.intercalate "-" ["Co", "Authored", "By"] <> ":"


-- | The diff's hunks from the merge base to main's tip.
hunks7 :: [Hunk]
hunks7 =
    [ Hunk "src/a.hs" 5 1 [HunkLine 5 "  y = 2"]
    , Hunk "src/b.hs" 1 1 [HunkLine 1 "g :: Int"]
    , Hunk "README.md" 1 1 [HunkLine 1 "f :: x"]
    ]


-- | The texts at main's tip of the definitions' files.
texts7 :: Map (Sha, FilePath) Text
texts7 =
    Map.fromList
        [ ((mainTip, "src/a.hs"), "module A where\nf :: Int\nf =\n  x\n  y = 2\n")
        , ((mainTip, "src/b.hs"), "g :: Int\n")
        ]


-- | The texts as a show reads them, by path.
texts7Read :: Map FilePath Text
texts7Read = Map.fromList [(path, text) | ((_, path), text) <- Map.toList texts7]


-- | What pull request 7's show reads, with the profile's keys, the hunks
-- and the texts given.
factsWith :: Maybe [RulePath] -> Maybe [Definition] -> [Hunk] -> Map FilePath Text -> GainedFacts
factsWith rulePaths definitions hunks texts =
    GainedFacts
        { localCommits = []
        , remoteCommits = []
        , baseCommits = [RangeCommit mainTip "Main moves"]
        , baseFiles = ["docs/agents/cli.md", "src/a.hs", "README.md"]
        , branchFiles = ["src/a.hs"]
        , rulePaths
        , definitions
        , hunks
        , texts
        }


-- | What pull request 7's base gained.
gained7 :: BaseGained
gained7 =
    gainedWith
        [GainedFile "docs/agents/cli.md" BaseAlone, GainedFile "src/a.hs" BothSides, GainedFile "README.md" BaseAlone]
        (RuleFilesNamed ["docs/agents/cli.md"])
        ( DefinitionsFound
            [ DefinitionLine "src/a.hs" 2 "f :: Int" DefinitionBodyChanged
            , DefinitionLine "src/b.hs" 1 "g :: Int" DefinitionAdded
            ]
        )


-- | What the base gained with main's one commit, the files, the rule
-- files and the definitions given.
gainedWith :: [GainedFile] -> RuleFiles -> Definitions -> BaseGained
gainedWith files ruleFiles definitions =
    BaseGained
        { localCommits = []
        , remoteCommits = []
        , baseCommits = [RangeCommit mainTip "Main moves"]
        , files
        , ruleFiles
        , definitions
        }


-- | Pull request 7's show.
shown7 :: ShownData
shown7 = shownWith gained7


-- | A show of 3000 files the base alone changed, gained7's rule files
-- and definitions kept.
manyShown :: ShownData
manyShown =
    shownWith $
        gainedWith
            [GainedFile ("f" <> show n <> ".txt") BaseAlone | n <- [1 .. 3000 :: Int]]
            gained7.ruleFiles
            gained7.definitions


-- | A merge or a cherry-pick in progress in topic's worktree.
busyWith :: InProgress -> UpdateRefusal
busyWith inProgress = WorktreeBusy WorktreeBusyData {worktree = topicTree, inProgress}


-- | 7's worktree with no merge base with origin/main.
missingBase7 :: NoMergeBaseData
missingBase7 = NoMergeBaseData {base = main, worktree = topicTree}


-- | 7's merge and push under @--dry-run@.
wouldUpdate7 :: WouldUpdateData
wouldUpdate7 = WouldUpdateData {merges = [main], push = Just topicPush}


-- | 7's merge of origin/topic under @--dry-run@, a fast-forward to it
-- that leaves nothing to push.
wouldFastForward7 :: WouldUpdateData
wouldFastForward7 = WouldUpdateData {merges = [topic], push = Nothing}


-- | The push of topic from its worktree.
topicPush :: PushRequest
topicPush = PushRequest {worktree = topicTree, branch = topic}


-- | 7's merge commit, at HEAD after the merge of origin/main, holding the
-- attribution trailer on line 3.
heldMerge7 :: CommitHeldData
heldMerge7 =
    CommitHeldData
        { worktree = topicTree
        , head = merged
        , merged = [main]
        , held = HeldCommit {commit = merged, terms = trailerOnLine3} :| []
        }


-- | The attribution trailer found on a message's third line.
trailerOnLine3 :: NonEmpty TermOnLine
trailerOnLine3 = TermOnLine {line = 3, term = attributionTrailer} :| []


-- | 7's push refused after the merge of origin/main.
pushRefused7 :: PushRefusedData
pushRefused7 = PushRefusedData {branch = topic, merged = [main], output = rejectedPush, worktree = topicTree}


-- | The merge of origin/main declined with git's output, the merge left
-- as given.
declinedWith :: MergeLeft -> DeclinedMergeData
declinedWith left = DeclinedMergeData {stopped = main, merged = [], output = overwritten, left, worktree = topicTree}


-- | The definitions entry over Haskell files.
haskellDefinitions :: Definition
haskellDefinitions = Definition {filePattern = regexOf "\\.hs$", linePattern = regexOf "::"}


-- | A pattern from a literal.
regexOf :: Text -> Pattern
regexOf = either (error . T.unpack) id . parsePattern


-- | A rule path from a literal.
rulePath :: Text -> RulePath
rulePath = either (error . T.unpack) id . parseRulePath


-- | The branches.
main, topic, fix, elsewhere, another :: Branch
main = branch "main"
topic = branch "topic"
fix = branch "fix"
elsewhere = branch "elsewhere"
another = branch "another"


-- | The commits: the merge base, topic's head, main's tip and a later
-- one, the merge made, a merge made after the remote branch's, a
-- resolved conflict, another's commit on the remote topic, a commit
-- with no history shared, GitHub's own merge of main into topic, fix's
-- head, and a commit made in topic's worktree after a show.
base0, topicHead, mainTip, mainLater, merged, mergedTwice, resolved, remoteExtra, orphan, githubMerge, fixHead :: Sha
base0 = fullSha "b0"
topicHead = fullSha "c1"
mainTip = fullSha "d1"
mainLater = fullSha "d2"
merged = fullSha "e1"
mergedTwice = fullSha "e2"
resolved = fullSha "e3"
remoteExtra = fullSha "c2"
orphan = fullSha "a9"
githubMerge = fullSha "f1"
fixHead = fullSha "c3"


-- | A commit made in topic's worktree after a show.
localWork :: Sha
localWork = fullSha "c4"


-- | A side branch's commit, its merge into topic's HEAD, a commit
-- origin/another holds, and topic's merge of it with main's tip.
sideWork, sideMerge, otherWork, otherMerge :: Sha
sideWork = fullSha "c5"
sideMerge = fullSha "e4"
otherWork = fullSha "c6"
otherMerge = fullSha "e5"


-- | Topic's worktree.
topicTree :: FilePath
topicTree = "/wt/topic"


-- | The state dir.
stateDir :: StateDir
stateDir = StateDir "/state"


-- | The status rows the cases use.
modifiedRow, stagedRow, untrackedRow, ignoredRow, conflictRow :: StatusRow
modifiedRow = StatusRow {index = Unmodified, workTree = Modified, path = "src/a.hs", renamedFrom = Nothing}
stagedRow = StatusRow {index = Modified, workTree = Unmodified, path = "src/b.hs", renamedFrom = Nothing}
untrackedRow = StatusRow {index = Untracked, workTree = Untracked, path = "notes.txt", renamedFrom = Nothing}
ignoredRow = StatusRow {index = Ignored, workTree = Ignored, path = "dist", renamedFrom = Nothing}
conflictRow = StatusRow {index = Unmerged, workTree = Unmerged, path = "src/a.hs", renamedFrom = Nothing}


-- | git's decline of a merge that would overwrite an untracked file.
overwritten :: GitDeclinedData
overwritten = GitDeclinedData {code = code1, stderr = "error: untracked files would be overwritten\n", stdout = ""}


-- | git's refusal of a push the remote has moved past.
rejectedPush :: PushDeclinedData
rejectedPush =
    PushDeclinedData {code = Just code1, stderr = " ! [rejected] topic -> topic (fetch first)\n", stdout = ""}


-- | git that could not run, a failure the run stops on.
gitLost :: UpdateFailure
gitLost = UpdateGitFailed $ GitUnavailable $ ProgramNotFound "git"


-- | git that could not run for a push.
pushLost :: UpdateFailure
pushLost = UpdatePushFailed $ PushUnavailable $ ProgramNotFound "git"


-- | 7's state file not decoding.
stateLost :: UpdateFailure
stateLost = UpdateStateUnusable StateFailure {path = stateFile7, problem = StateUndecodable "not json"}


-- | The process code an exit stands for, as the shell's @$?@ shows it.
shellCode :: Exit -> Int
shellCode exit = case exitCode exit of
    ExitSuccess -> 0
    ExitFailure code -> code


-- | Exit codes 1 and 128.
code1, code128 :: NonZeroExit
code1 = fromMaybe (error "1 is nonzero") $ parseNonZeroExit 1
code128 = fromMaybe (error "128 is nonzero") $ parseNonZeroExit 128
