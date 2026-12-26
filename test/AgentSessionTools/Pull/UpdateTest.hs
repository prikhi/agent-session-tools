{- | @pr update@ on the fakes through its public surface, its pure
decisions ("AgentSessionTools.Pull.Internal.Update", inside the fence:
the module sits under @Pull.@) and its stop lines. The world holds one
checkout at @\/w@ on @main@ and pull request 7 from @topic@ into @main@,
behind, its branch checked out in the linked worktree @\/wt\/topic@ at
@c1...@; the remote's @main@ moved to @d1...@ (@Main moves@) past the
merge base @b0...@, which the checkout's @origin/main@ has not fetched
yet; the base changed a rule file, a file the branch changed too, and a
file of neither, and its diff carries a hunk in a definitions file whose
body changed and an added definition. Cases: the body's four (a behind
branch shown, then merged and pushed; one up to date, untouched; a
dirty worktree refused, nothing fetched; a conflict stopped with its
paths named, nothing pushed); the show and its state file (the goldens
@pr-update-shown.json@ and @updates-state.json@) and the merge's report
(@pr-update.json@); a base that moved since the show, shown again; the
remote branch merged first; a merge declined, with and without a merge
left in progress; a push refused; a resolved conflict pushed with no
merge; no merge base; a fork, a closed pull request, no worktree and a
cherry-pick in progress refused, several at once; a skip by state with
no fetch; no number named (the search); the fetch refused, a number
GitHub lacks, and a read after a write failing (the writes named); the
request count against the fakes' calls; every outcome's and error's
exit by enumeration (the ties to the help, its exit list, its request
count and its state file, are in "AgentSessionTools.PullTest", a
top-level module the command line's fence admits); the state file's
round trip; the text forms (the order
of a show's block, the cut, the next lines, the profile riding them, an
echoed control as @?@).

Coverage gap: the wiring ("Console.AgentSessionTools.Command.Pull"'s
@runUpdate@ and "Console.AgentSessionTools.PullInput"'s @updateInput@:
the profile in use's @[repository] rule-paths@ and @definitions@ handed
to the command, the checkout root as the directory the worktrees are
listed from) is outside the suite's reach; its live run at the close:
@pr update N@ under a profile with the two keys, on a pull request
behind its base, prints a show whose rule files and definitions are
the profile's, and without the keys prints that neither check ran.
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

import AgentSessionTools.Assert (assertContains, assertLastLine, assertRight, assertVerdictAscii)
import AgentSessionTools.Build (branch, fullSha, repository, summary, utc)
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake
    ( FakeCall (..)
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
    , runLogCollect
    )
import AgentSessionTools.Git
    ( GitDeclinedData (..)
    , GitExitedData (..)
    , GitFailure (..)
    , GitRead (..)
    , GitWriteExit (..)
    , Hunk (..)
    , HunkLine (..)
    , InProgress (..)
    , RangeCommit (..)
    , StatusLetter (..)
    , StatusRow (..)
    , Worktree (..)
    , fetchBranchesRequests
    , pushBranchRequests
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
    , parseNonZeroExit
    )
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Process (ProcessFailure (..))
import AgentSessionTools.Profile (Definition (..), ProfileName (..), parsePattern)
import AgentSessionTools.Pull.Internal.Update
    ( GainedFacts (..)
    , MergeStop (..)
    , StepFacts (..)
    , UpdateCandidate (..)
    , UpdateStep (..)
    , WorktreeFacts (..)
    , baseGained
    , definitionFiles
    , fetchedBranches
    , isActedOn
    , mergeStopped
    , updateRefusals
    , updateStep
    , worktreeOf
    )
import AgentSessionTools.Pull.State (SavedShow (..), updateStateCodec, updateStateFile)
import AgentSessionTools.Pull.Update (UpdateInput (..), updatePulls)
import AgentSessionTools.Pull.Update.Types
    ( AfterWritesData (..)
    , BaseGained (..)
    , ChangedSides (..)
    , ConflictData (..)
    , DeclinedMergeData (..)
    , DefinitionChange (..)
    , DefinitionLine (..)
    , Definitions (..)
    , GainedFile (..)
    , MergeLeft (..)
    , MergeRanData (..)
    , NoMergeBaseData (..)
    , PullUpdateError (..)
    , PullUpdateReport (..)
    , PullUpdated (..)
    , PushRefusedData (..)
    , RefusedPull (..)
    , RuleFiles (..)
    , ShownData (..)
    , UpdateFailure (..)
    , UpdateOutcome (..)
    , UpdateRefusal (..)
    , UpdateWrite (..)
    , UpdatedData (..)
    , WorktreeBusyData (..)
    , WorktreeChangedData (..)
    , gainedShown
    , pullUpdateErrorExit
    , pullUpdateExit
    , pullUpdateRefusalExit
    )
import AgentSessionTools.Render (Stop (..), pullUpdateRefusalStops, pullUpdateStop, renderPullUpdate, renderStops)
import AgentSessionTools.RulePaths (RulePath, parseRulePath)
import AgentSessionTools.State (StateDir (..), decodeStateFile, encodeStateFile)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "pr update"
        [ testGroup "the command" commandTests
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
        report @?= PullUpdateReport [PullUpdated (PullNumber 7) $ Shown shown7]
        assertGolden "pr-update-shown.json" report
        saved <- savedOn after
        saved @?= SavedShow {baseTip = mainTip, headTip = topicHead, gained = gained7}
        stateFileOn after >>= assertGolden "updates-state.json"
        assertEqual "the fetch names the base, then the head, once" [main :| [topic]] (fetches calls)
        assertEqual "nothing merged or pushed" [] (merges calls <> pushes calls)
        assertEqual "the requests: the read and the fetch" 2 (length $ filter isGitHubCall calls)
        shellCode (pullUpdateExit report) @?= 0
    , testCase "a behind branch merged and pushed: the second call, the same tips fetched, merges and pushes" $ do
        let (result, after, calls) = updateOn (afterShow world7 input7) input7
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
        let updated = afterShow (afterShow world7 input7) input7
            (result, _, calls) = updateOn updated input7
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
        let conflicting = withReplies (Map.fromList [(main, MergeConflicts ["src/a.hs"])]) $ afterShow world7 input7
            (result, after, calls) = updateOn conflicting input7
        report <- reportOf result
        report @?= single (conflictOn "src/a.hs")
        shellCode (pullUpdateExit report) @?= 1
        assertEqual "nothing pushed" [] (pushes calls)
        assertEqual "the merge left in progress" (Just $ Just MergeInProgress) ((.busy) <$> topicTreeOf after)
    , testCase "a base that moved since the show is shown again, never merged unread" $ do
        let moved =
                withCheckout (\held -> held {upstream = Map.insert main mainLater held.upstream}) $
                    afterShow world7 inputUnset
            (result, after, calls) = updateOn moved inputUnset
        report <- reportOf result
        fmap (.baseCommits) (shownGained report)
            @?= Just [RangeCommit mainLater "Main moves again", RangeCommit mainTip "Main moves"]
        assertEqual "nothing merged" [] (merges calls)
        saved <- savedOn after
        saved.baseTip @?= mainLater
    , testCase "the remote branch merged first: origin/topic moved on, merged before origin/main, both named" $ do
        let remoteMoved =
                withReplies (Map.fromList [(main, MergeMakes mergedTwice)]) $
                    withCheckout
                        ( \held ->
                            held
                                { upstream = Map.insert topic remoteExtra held.upstream
                                , graph = Map.insert remoteExtra (FakeCommit [topicHead] "Someone's commit") held.graph
                                }
                        )
                        world7
            (shownResult, shownWorld, _) = updateOn remoteMoved inputUnset
        shownReport <- reportOf shownResult
        fmap (.remoteCommits) (shownGained shownReport) @?= Just [RangeCommit remoteExtra "Someone's commit"]
        let (result, _, calls) = updateOn shownWorld inputUnset
        reportOf result >>= (@?= single (Updated UpdatedData {head = mergedTwice, merged = [topic, main]}))
        assertEqual
            "origin/topic merged, then origin/main"
            [GitWriteAtData topicTree topic, GitWriteAtData topicTree main]
            (merges calls)
    , testCase "GitHub's update on origin/topic: merged first, the ancestry read again, origin/main not merged" $ do
        let updatedOnGitHub =
                withCommit githubMerge (FakeCommit [topicHead, mainTip] "Merge branch 'main' into topic") $
                    withCheckout (\held -> held {upstream = Map.insert topic githubMerge held.upstream}) world7
            (result, _, calls) = updateOn (afterShow updatedOnGitHub inputUnset) inputUnset
        reportOf result >>= (@?= single (Updated UpdatedData {head = githubMerge, merged = [topic]}))
        assertEqual "origin/topic alone merged: it holds origin/main" [GitWriteAtData topicTree topic] (merges calls)
    , testCase "a merge git declines otherwise is its own outcome with git's output, naming a merge left or none" $ do
        let declining leaves =
                withReplies (Map.fromList [(main, MergeDeclines overwritten leaves)]) $ afterShow world7 input7
            outcomeOf leaves = case updateOn (declining leaves) input7 of
                (Right (Right PullUpdateReport {pulls = [one]}), _, _) -> Just one.outcome
                _ -> Nothing
        outcomeOf False @?= Just (MergeDeclined $ declinedWith NoMergeLeft)
        outcomeOf True @?= Just (MergeDeclined $ declinedWith MergeLeftInProgress)
    , testCase "a push git refuses is the outcome PushRefused with git's output and the merges made; exit 1" $ do
        let refusing =
                withCheckout (\held -> held {pushAnswers = Map.fromList [(topic, WriteDeclined rejectedPush)]}) $
                    afterShow world7 input7
            (result, after, _) = updateOn refusing input7
        report <- reportOf result
        report @?= single (PushRefused PushRefusedData {branch = topic, merged = [main], output = rejectedPush})
        shellCode (pullUpdateExit report) @?= 1
        assertEqual "the remote's topic stays" (Just topicHead) (Map.lookup topic . (.upstream) =<< after.checkout)
    , testCase "a conflict resolved and committed (HEAD holds both tips, ahead of origin/topic): pushed, no merge" $ do
        let resolvedWorld =
                withCommit resolved (FakeCommit [topicHead, mainTip] "Resolved") $
                    withTopicTree (treeWith resolved [] Nothing) world7
            (result, _, calls) = updateOn resolvedWorld input7
        reportOf result >>= (@?= single (Updated UpdatedData {head = resolved, merged = []}))
        assertEqual "nothing merged" [] (merges calls)
    , testCase "no merge base with origin/main: the outcome names the base; exit 1; nothing merged" $ do
        let unrelated = withTopicTree (treeWith orphan [] Nothing) $ withCommit orphan (FakeCommit [] "Alone") world7
            (result, _, calls) = updateOn unrelated input7
        report <- reportOf result
        report @?= single (NoMergeBaseHere NoMergeBaseData {base = main, worktree = topicTree})
        shellCode (pullUpdateExit report) @?= 1
        assertEqual "nothing merged" [] (merges calls)
    , testCase "every refusal at once, in number order: not open, a fork's head, no worktree, a cherry-pick" $ do
        let refusing =
                withTopicTree (treeWith topicHead [] $ Just CherryPickInProgress) $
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
                , RefusedPull (PullNumber 7) $
                    WorktreeBusy WorktreeBusyData {worktree = topicTree, inProgress = CherryPickInProgress}
                ]
        assertEqual "nothing fetched" [] (fetches calls)
    , testCase "a merge state other than BEHIND or DIRTY is skipped, the state named; with none left, no fetch" $ do
        let settled state =
                world7 {pullBranches = Map.fromList [heldAs 7 $ branchesWith Open topic HeadInThisRepository state]}
        for_ [MergeClean, MergeUnknown, MergeBlocked] $ \state -> do
            let (result, _, calls) = updateOn (settled state) input7
            reportOf result >>= (@?= single (Skipped state))
            assertEqual "no fetch" [] (fetches calls)
            assertEqual "the read alone asks GitHub" 1 (length $ filter isGitHubCall calls)
        let (dirtyResult, _, _) = updateOn (settled MergeDirty) input7
        dirtyReport <- reportOf dirtyResult
        assertEqual "DIRTY is acted on: shown" True (isJust $ shownGained dirtyReport)
    , testCase "no number named: the signed-in user's open pull requests, through the search, read in number order" $ do
        let searched =
                world7
                    { mine = Map.fromList [(repository, [summary 9 "me" Open (utc 9 0), summary 7 "me" Open (utc 9 0)])]
                    , pullBranches =
                        Map.insert
                            (repository, PullNumber 9)
                            (branchesWith Open topic HeadInThisRepository MergeClean)
                            world7.pullBranches
                    }
            (result, _, calls) = updateOn searched $ inputFor []
        report <- reportOf result
        map (.number) report.pulls @?= [PullNumber 7, PullNumber 9]
        take 3 calls @?= [ListedMyOpenPulls, GotBranches (PullNumber 7), GotBranches (PullNumber 9)]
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
        failure @?= UpdateFailedBeforeWrites (UpdateGitFailed refusedFetch)
        shellCode (pullUpdateErrorExit failure) @?= 6
    , testCase "a number GitHub does not have stops the run before any write; exit 2" $ do
        let (result, _, _) = updateOn world7 $ inputFor [PullNumber 9]
        failure <- failureOf result
        failure @?= UpdateFailedBeforeWrites (UpdateGitHubUnread $ NotFound $ pullPath repository $ PullNumber 9)
        shellCode (pullUpdateErrorExit failure) @?= 2
    , testCase "a read that fails after the fetch stops the run naming every write made; exit 5" $ do
        let lost = withCheckout (\held -> held {blobs = Map.empty}) world7
            (result, _, _) = updateOn lost input7
        failure <- failureOf result
        case failure of
            UpdateFailedAfterWrites after -> do
                after.writes @?= FetchRan (main :| [topic]) :| []
                case after.failure of
                    UpdateGitFailed (GitExited exited) -> exited.read @?= ReadFileAt
                    other -> assertFailure $ "expected the file read to fail, got " <> show other
            other -> assertFailure $ "expected a failure after writes, got " <> show other
        shellCode (pullUpdateErrorExit failure) @?= 5
    , testCase "a later pull request's read failing names the writes before it, in order: the fetch, 7's state" $ do
        let fixTree = FakeWorktree {path = "/wt/fix", branch = Just fix, head = fixHead, rows = [], busy = Nothing}
            fixBranches =
                PullBranches
                    { state = Open
                    , head = PullHead fix fixHead
                    , headRepository = HeadInThisRepository
                    , base = main
                    , mergeState = MergeBehind
                    }
            withFix held =
                held {worktrees = held.worktrees <> [fixTree], upstream = Map.insert fix fixHead held.upstream}
            twoPulls =
                withCommit fixHead (FakeCommit [base0] "Fix work") $
                    withCheckout withFix world7 {pullBranches = Map.fromList [heldAs 7 branches7, heldAs 9 fixBranches]}
            (result, _, _) = updateOn twoPulls inputUnset {numbers = [PullNumber 7, PullNumber 9]}
        failure <- failureOf result
        case failure of
            UpdateFailedAfterWrites after ->
                after.writes @?= FetchRan (main :| [topic, fix]) :| [ShowSaved (PullNumber 7)]
            other -> assertFailure $ "expected a failure after writes, got " <> show other
    , testCase "every outcome's exit, by enumeration through pullUpdateExit" $
        mapM_
            (\(outcome, expected) -> assertEqual (show outcome) expected $ pullUpdateExit $ single outcome)
            [ (Updated UpdatedData {head = merged, merged = []}, Done)
            , (UpToDate MergeBehind, Done)
            , (Skipped MergeClean, Done)
            , (Shown shown7, Done)
            , (conflictOn "a", SubjectFailed)
            , (MergeDeclined $ declinedWith NoMergeLeft, SubjectFailed)
            , (PushRefused PushRefusedData {branch = topic, merged = [], output = rejectedPush}, SubjectFailed)
            , (NoMergeBaseHere NoMergeBaseData {base = main, worktree = topicTree}, SubjectFailed)
            ]
    , testCase "every error's exit, by enumeration through pullUpdateErrorExit" $
        mapM_
            (\(failure, expected) -> assertEqual (show failure) expected $ shellCode $ pullUpdateErrorExit failure)
            [ (UpdateFailedBeforeWrites $ UpdateGitHubUnread $ NotFound $ pullPath repository $ PullNumber 9, 2)
            , (UpdateFailedBeforeWrites gitLost, 6)
            , (UpdateFailedAfterWrites AfterWritesData {failure = gitLost, writes = FetchRan (main :| []) :| []}, 5)
            ]
    , testCase "the state file round-trips through its codec, version 1" $ do
        let saved = SavedShow {baseTip = mainTip, headTip = topicHead, gained = gained7}
        decodeStateFile updateStateCodec (encodeStateFile updateStateCodec saved) @?= Right saved
    ]


-- | The pure decisions, clause by clause.
decisionTests :: [TestTree]
decisionTests =
    [ testCase "the worktree holding a branch: the first git lists; none when no worktree has it" $ do
        let listed =
                [ Worktree "/w" (Just main)
                , Worktree "/wt/a" (Just topic)
                , Worktree "/wt/b" (Just topic)
                , Worktree "/wt/c" Nothing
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
            savedAt baseTip headTip = Just SavedShow {baseTip, headTip, gained = gained7}
            shownTips = savedAt mainTip topicHead
        updateStep facts @?= ShowGained base0
        updateStep facts {mergeBase = Nothing, baseInHead = True, saved = shownTips} @?= StopNoMergeBase
        updateStep facts {baseInHead = True, headNow = resolved, saved = shownTips} @?= PushMergedHead
        updateStep facts {baseInHead = True, saved = shownTips} @?= AlreadyUpToDate
        updateStep facts {saved = shownTips} @?= MergeShown
        updateStep facts {saved = savedAt base0 topicHead} @?= ShowGained base0
        updateStep facts {saved = savedAt mainTip remoteExtra} @?= ShowGained base0
        updateStep facts {headTipInHead = False, baseInHead = True, saved = shownTips} @?= MergeShown
    , testCase "a declined merge: a conflict when a row is unmerged, else declined naming the merge left or none" $ do
        let stop rows inProgress =
                MergeStop {stopped = main, merged = [], worktree = topicTree, output = overwritten, rows, inProgress}
        mergeStopped (stop [conflictRow, modifiedRow] $ Just MergeInProgress) @?= conflictOn "src/a.hs"
        mergeStopped (stop [modifiedRow] $ Just MergeInProgress) @?= MergeDeclined (declinedWith MergeLeftInProgress)
        mergeStopped (stop [] Nothing) @?= MergeDeclined (declinedWith NoMergeLeft)
    , testCase "the definitions' files: those an entry's files pattern matches, once each, in the hunks' order" $
        definitionFiles [haskellDefinitions] (hunks7 <> take 1 hunks7) @?= ["src/a.hs", "src/b.hs"]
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
    , testCase "the next line rides --profile; over several shows it names each" $ do
        let two = PullUpdateReport [PullUpdated (PullNumber number) $ Shown shown7 | number <- [7, 9]]
        assertLastLine "next: agent-session-tools --profile 'p q' pr update 7 9" $
            renderPullUpdate (Just $ ProfileName "p q") two
    , testCase "the next line, the first that fits: a show's pr update, a missing merge base's fetch, watch" $ do
        let updated = PullUpdated (PullNumber 7) $ Updated UpdatedData {head = merged, merged = [main]}
            missing = PullUpdated (PullNumber 8) $ NoMergeBaseHere NoMergeBaseData {base = main, worktree = topicTree}
            shown = PullUpdated (PullNumber 9) $ Shown shown7
            lastOf = last . T.lines . renderPullUpdate Nothing . PullUpdateReport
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
    , testCase "a conflict: FAIL, its line with the way out, the paths indented, a control as ?; no next line" $ do
        let text =
                renderPullUpdate Nothing $
                    PullUpdateReport
                        [ PullUpdated (PullNumber 7) $ conflictOn "src/a\rb.hs"
                        , PullUpdated (PullNumber 9) $ Skipped MergeUnknown
                        ]
        assertVerdictAscii text
        T.lines text
            @?= [ "FAIL: 1 skipped, 1 conflict"
                , "#7  conflict  merging origin/main stopped on 1 unmerged path in /wt/topic; resolve each path,"
                    <> " git add it and git commit to end the merge, then run pr update 7 again to push;"
                    <> " or git merge --abort"
                , "    src/a?b.hs"
                , "#9  skipped   merge state UNKNOWN: GitHub is computing it; call again later"
                ]
    , testCase "no merge base: the fetch of the base is the next line, in the worktree"
        $ assertLastLine
            "next: git -C '/wt/topic' fetch --deepen=2147483647 origin '+refs/heads/main:refs/remotes/origin/main'"
        $ renderPullUpdate Nothing
        $ single
        $ NoMergeBaseHere NoMergeBaseData {base = main, worktree = topicTree}
    , testCase "a declined merge and a refused push print git's output under their line" $ do
        let text =
                renderPullUpdate Nothing $
                    PullUpdateReport
                        [ PullUpdated (PullNumber 7) $ MergeDeclined $ declinedWith MergeLeftInProgress
                        , PullUpdated (PullNumber 9) $
                            PushRefused PushRefusedData {branch = topic, merged = [main], output = rejectedPush}
                        ]
        assertContains "a merge is left in progress: git merge --abort ends it" text
        assertContains "    error: untracked files would be overwritten" text
        assertContains "the push of topic was refused (exit 1); merged here and not pushed: origin/main" text
        assertContains "     ! [rejected] topic -> topic (fetch first)" text
    , testCase "without rule-paths or definitions the line and the block say the checks did not run" $ do
        let unset = shownWith $ gainedWith gained7.files RulePathsUnset DefinitionsUnset
            text = renderPullUpdate Nothing $ single $ Shown unset
        assertContains "rule files not checked (no rule-paths in the profile)" text
        assertContains "  definitions: not checked (no definitions in the profile)" text
    , testCase "the blocks are cut on a line boundary at the bound, the lines left out named with the state file" $ do
        let manyFiles = [GainedFile ("f" <> show n <> ".txt") BaseAlone | n <- [1 .. 3000 :: Int]]
            many = shownWith $ gainedWith manyFiles gained7.ruleFiles gained7.definitions
            text = renderPullUpdate Nothing $ single $ Shown many
            blockLines = drop 2 $ takeWhile (not . T.isPrefixOf "the ") $ T.lines text
        assertEqual "the block fits the bound" True (sum (map ((+ 1) . T.length) blockLines) <= gainedShown)
        assertContains "lines left out are in updates/7.json under the state dir, and under --json" text
        assertLastLine "next: agent-session-tools pr update 7" text
    , testCase "no pull request to update" $
        renderPullUpdate Nothing (PullUpdateReport []) @?= "OK: no pull request to update\n"
    ]


-- | The stop lines.
stopTests :: [TestTree]
stopTests =
    [ testCase "the refusals: one line each, no next line" $
        renderStops
            ( pullUpdateRefusalStops "pr update" $
                RefusedPull (PullNumber 7) changed7 :| [RefusedPull (PullNumber 9) $ PullNotOpen Merged]
            )
            @?= T.unlines
                [ "agent-session-tools: pr update: #7's worktree has tracked changes (/wt/topic); the rows:"
                    <> "  M src/a.hs; commit or stash them, then update again."
                , "agent-session-tools: pr update: #9 is not open (GitHub); it is merged; an update brings the base"
                    <> " into an open pull request's branch."
                ]
    , testCase "a fetch refused: its what, git's line, doctor next" $ do
        let stop =
                pullUpdateStop "pr update" Nothing $
                    UpdateFailedBeforeWrites $
                        UpdateGitFailed $
                            GitExited GitExitedData {read = ReadFetch, code = code128, line = "fatal: nope"}
        stop.what @?= "the fetch from origin failed"
        fmap (.unNextCommand) stop.next @?= Just "agent-session-tools doctor"
    , testCase "a failure after writes names every write made, in order, and no next command" $ do
        let stop =
                pullUpdateStop "pr update" Nothing $
                    UpdateFailedAfterWrites
                        AfterWritesData
                            { failure =
                                UpdateGitFailed $
                                    GitExited GitExitedData {read = ReadFileAt, code = code128, line = "fatal: gone"}
                            , writes =
                                FetchRan (main :| [topic])
                                    :| [ MergeRan MergeRanData {number = PullNumber 7, branch = main}
                                       , PushRan (PullNumber 7)
                                       , ShowSaved (PullNumber 9)
                                       ]
                            }
        stop.what @?= "the run wrote, then git could not answer"
        assertContains
            ( "written so far: the fetch of main, topic; the merge of origin/main in the worktree of #7; the push of"
                <> " #7; the state file of #9"
            )
            stop.why
        stop.next @?= Nothing
    ]


-- | Run the update on a world, on every fake it uses: what it answered,
-- the world after it, and the calls it made.
updateOn :: World -> UpdateInput -> (Answer, World, [FakeCall])
updateOn held input =
    let ((result, _), after, calls) =
            runPureEff $
                runFake held $
                    runFilesFake $
                        runGitFake $
                            runPullsFake $
                                runActivityFake $
                                    runLogCollect $
                                        updatePulls input
     in (result, after, calls)


-- | What a run of the update answers.
type Answer = Either PullUpdateError (Either (NonEmpty RefusedPull) PullUpdateReport)


-- | The world after a run of the update.
afterShow :: World -> UpdateInput -> World
afterShow held input = let (_, after, _) = updateOn held input in after


-- | The report of a run, or the case fails.
reportOf :: Answer -> IO PullUpdateReport
reportOf result = assertRight result >>= either (assertFailure . ("expected a report, got refusals: " <>) . show) pure


-- | The refusals of a run, or the case fails.
refusalsOf :: Answer -> IO (NonEmpty RefusedPull)
refusalsOf result = assertRight result >>= either pure (assertFailure . ("expected refusals, got a report: " <>) . show)


-- | The error of a run, or the case fails.
failureOf :: Answer -> IO PullUpdateError
failureOf = either pure (assertFailure . ("expected an error, got " <>) . show)


-- | Pull request 7's state file's path.
stateFile7 :: FilePath
stateFile7 = updateStateFile stateDir $ PullNumber 7


-- | The refusal of topic's worktree with its modified row.
changed7 :: UpdateRefusal
changed7 = WorktreeChanged WorktreeChangedData {worktree = topicTree, rows = modifiedRow :| []}


-- | A conflict on merging origin/main into topic's worktree, on the path.
conflictOn :: FilePath -> UpdateOutcome
conflictOn path = Conflicted ConflictData {stopped = main, merged = [], unmerged = path :| [], worktree = topicTree}


-- | A pull request's held branches, keyed as the world holds them.
heldAs :: Int -> PullBranches -> ((Repository, PullNumber), PullBranches)
heldAs number branches = ((repository, PullNumber number), branches)


-- | The world with a commit added to its graph.
withCommit :: Sha -> FakeCommit -> World -> World
withCommit sha commit = withCheckout $ \held -> held {graph = Map.insert sha commit held.graph}


-- | A show of main into topic, with what the base gained given.
shownWith :: BaseGained -> ShownData
shownWith gained = ShownData {base = main, headBranch = topic, gained}


-- | A report of pull request 7 alone.
single :: UpdateOutcome -> PullUpdateReport
single outcome = PullUpdateReport [PullUpdated (PullNumber 7) outcome]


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


-- | The world with its checkout changed.
withCheckout :: (FakeCheckout -> FakeCheckout) -> World -> World
withCheckout change held = held {checkout = change <$> held.checkout}


-- | The world with the merges' replies set.
withReplies :: Map Branch MergeReply -> World -> World
withReplies replies = withCheckout $ \held -> held {mergeReplies = replies}


-- | The world with topic's worktree replaced.
withTopicTree :: FakeWorktree -> World -> World
withTopicTree tree = withCheckout $ \held -> held {worktrees = [tree]}


-- | Topic's worktree at a head, with its rows and its operation in
-- progress.
treeWith :: Sha -> [StatusRow] -> Maybe InProgress -> FakeWorktree
treeWith at rows busy = FakeWorktree {path = topicTree, branch = Just topic, head = at, rows, busy}


-- | Topic's worktree as the world holds it.
topicTreeOf :: World -> Maybe FakeWorktree
topicTreeOf held = find ((== topicTree) . (.path)) . (.worktrees) =<< held.checkout


-- | The world: the checkout at @/w@ on main, pull request 7 from topic
-- into main, behind, topic checked out at @/wt/topic@; the remote's main
-- moved past the checkout's origin/main.
world7 :: World
world7 =
    emptyWorld
        { pullBranches = Map.fromList [((repository, PullNumber 7), branches7)]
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
                            [ ((base0, mainTip), ["docs/agents/cli.md", "src/a.hs", "README.md"])
                            , ((base0, topicHead), ["src/a.hs"])
                            , ((base0, mainLater), ["docs/agents/cli.md"])
                            , ((base0, remoteExtra), ["src/a.hs"])
                            ]
                    , hunksBetween = Map.fromList [((base0, mainTip), hunks7)]
                    , blobs = texts7
                    , mergeReplies = Map.fromList [(main, MergeMakes merged)]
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
-- definitions.
inputFor :: [PullNumber] -> UpdateInput
inputFor numbers =
    UpdateInput
        { repository
        , root = "/w"
        , numbers
        , rulePaths = Just [rulePath "docs/agents/"]
        , definitions = Just [haskellDefinitions]
        , stateDir
        }


-- | The input with neither profile key.
inputUnset :: UpdateInput
inputUnset =
    UpdateInput
        { repository
        , root = "/w"
        , numbers = [PullNumber 7]
        , rulePaths = Nothing
        , definitions = Nothing
        , stateDir
        }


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
        { remoteCommits = []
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
    BaseGained {remoteCommits = [], baseCommits = [RangeCommit mainTip "Main moves"], files, ruleFiles, definitions}


-- | Pull request 7's show.
shown7 :: ShownData
shown7 = ShownData {base = main, headBranch = topic, gained = gained7}


-- | The merge of origin/main declined with git's output, the merge left
-- as given.
declinedWith :: MergeLeft -> DeclinedMergeData
declinedWith left = DeclinedMergeData {stopped = main, merged = [], output = overwritten, left, worktree = topicTree}


-- | The definitions entry over Haskell files.
haskellDefinitions :: Definition
haskellDefinitions = Definition {filePattern = regex "\\.hs$", linePattern = regex "::"}
  where
    regex = either (error . T.unpack) id . parsePattern


-- | A rule path from a literal.
rulePath :: Text -> RulePath
rulePath = either (error . T.unpack) id . parseRulePath


-- | The branches.
main, topic, fix, elsewhere :: Branch
main = branch "main"
topic = branch "topic"
fix = branch "fix"
elsewhere = branch "elsewhere"


-- | The commits: the merge base, topic's head, main's tip and a later
-- one, the merge made, a merge made after the remote branch's, a
-- resolved conflict, another's commit on the remote topic, a commit
-- with no history shared, GitHub's own merge of main into topic, and
-- fix's head.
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


-- | Topic's worktree.
topicTree :: FilePath
topicTree = "/wt/topic"


-- | The state dir.
stateDir :: StateDir
stateDir = StateDir "/state"


-- | The status rows the cases use.
modifiedRow, untrackedRow, ignoredRow, conflictRow :: StatusRow
modifiedRow = StatusRow {index = Unmodified, workTree = Modified, path = "src/a.hs", renamedFrom = Nothing}
untrackedRow = StatusRow {index = Untracked, workTree = Untracked, path = "notes.txt", renamedFrom = Nothing}
ignoredRow = StatusRow {index = Ignored, workTree = Ignored, path = "dist", renamedFrom = Nothing}
conflictRow = StatusRow {index = Unmerged, workTree = Unmerged, path = "src/a.hs", renamedFrom = Nothing}


-- | git's decline of a merge that would overwrite an untracked file.
overwritten :: GitDeclinedData
overwritten = GitDeclinedData {code = code1, stderr = "error: untracked files would be overwritten\n", stdout = ""}


-- | git's refusal of a push the remote has moved past.
rejectedPush :: GitDeclinedData
rejectedPush = GitDeclinedData {code = code1, stderr = " ! [rejected] topic -> topic (fetch first)\n", stdout = ""}


-- | git that could not run, a failure the run stops on.
gitLost :: UpdateFailure
gitLost = UpdateGitFailed $ GitUnavailable $ ProgramNotFound "git"


-- | The process code an exit stands for, as the shell's @$?@ shows it.
shellCode :: Exit -> Int
shellCode exit = case exitCode exit of
    ExitSuccess -> 0
    ExitFailure code -> code


-- | Exit codes 1 and 128.
code1, code128 :: NonZeroExit
code1 = fromMaybe (error "1 is nonzero") $ parseNonZeroExit 1
code128 = fromMaybe (error "128 is nonzero") $ parseNonZeroExit 128
