{- | @pr finish@'s pure decisions, one case per function, its rows in the
order the function tries its alternatives:
"AgentSessionTools.Pull.Internal.Ticks" (the @Ticks:@ items, the issues
named after @Part of@, the boxes, a tick's match, the ticks two pull
requests share, the ticked body), the ticked line
("AgentSessionTools.Pull.Finish.Tick"'s 'tickedLine', beside its type),
"AgentSessionTools.Pull.Internal.Finish" (the merge proof, the branch
proof, the base's move and where its holder is found, the proof that
keeps a pull request's local state, each worktree's step, the scratch
copies, the switch, the issue's write and its read-back, whether the
base's move is due, the @cd@ line, the @Part of@ issues with no
@Ticks:@ line), each item's fate by enumeration of the outcomes, and the
report's exit by enumeration of the outcomes and the base's moves.
Inside the fence: the module sits under @Pull.@.
-}
module AgentSessionTools.Pull.Finish.DecisionsTest
    ( tests
    ) where

import Data.List.NonEmpty (NonEmpty (..))
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.Map.Strict qualified as Map

import AgentSessionTools.Build (branch, fullSha, scratchPattern)
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (PathKind (..))
import AgentSessionTools.Git (GitDeclinedData (..), RangeCommit (..), StatusLetter (..), StatusRow (..))
import AgentSessionTools.Git.Worktree (Worktree (..), WorktreeList (..), WorktreeLock (..))
import AgentSessionTools.GitHub.Issue (IssueNumber (..))
import AgentSessionTools.GitHub.Types (Branch, PullNumber (..), Sha, parseNonZeroExit)
import AgentSessionTools.GitHub.Write (WriteMode (..))
import AgentSessionTools.Pull.Finish.Types
    ( BaseDivergedData (..)
    , BaseFastForwardData (..)
    , BaseMove (..)
    , BranchAheadData (..)
    , BranchProof (..)
    , ItemFate (..)
    , KeptBy (..)
    , MergeProof (..)
    , MergeUnreadable (..)
    , MovedFact (..)
    , PartOfWithoutTicks (..)
    , PullFinishEntry (..)
    , PullFinishItem (..)
    , PullFinishOutcome (..)
    , PullFinishReport (..)
    , PullFinishStep (..)
    , PullFinishWrite (..)
    , RemoteHead (..)
    , ScratchCopy (..)
    , StepDeclinedData (..)
    , Tick (..)
    , TickSharedData (..)
    , TickState (..)
    , TipMovedData (..)
    , WorktreeMovedData (..)
    , WorktreeStep (..)
    , itemFate
    , pullFinishExit
    , tickedLine
    )
import AgentSessionTools.Pull.Internal.Finish
    ( Ancestry (..)
    , BaseFacts (..)
    , BaseHolder (..)
    , BaseHolderSource (..)
    , BaseRead (..)
    , BranchFacts (..)
    , CarriedRead (..)
    , CommitRead (..)
    , FreshFacts (..)
    , HeadRead (..)
    , LocalBaseRead (..)
    , LocalBranchRead (..)
    , LocalWrites (..)
    , MergeFacts (..)
    , RemoteBaseRead (..)
    , SwitchKind (..)
    , WriteNow (..)
    , baseHolderSourceOf
    , baseMoveOf
    , branchProofOf
    , cdAfter
    , issueWriteOf
    , keptBy
    , localWritesOf
    , mergeProofOf
    , partOfIssuesWithoutTicks
    , readBackHolds
    , scratchCopiesOf
    , stepNowOf
    , switchOf
    , tipToProveAgain
    , worktreeStepOf
    )
import AgentSessionTools.Pull.Internal.FinishRefusals (HolderFacts (..), LinkedFacts (..), MainFacts (..))
import AgentSessionTools.Pull.Internal.Ticks
    ( Box (..)
    , TickName (..)
    , TickProblem (..)
    , boxesOf
    , matchTick
    , partOfIssues
    , sharedTicks
    , tickNames
    , tickedBody
    )


-- | The decisions.
tests :: TestTree
tests = testGroup "Pull.Finish.Decisions" decisionTests


-- | The pure decisions, one case per function.
decisionTests :: [TestTree]
decisionTests =
    [ testCase
        ( "tickNames: a bulleted list item naming an issue and opening words, outside fenced code; a number"
            <> " glued to its words names none"
        )
        $ do
            tickNames
                ( "- Ticks: #34 Ship it\n* Ticks: #12 More words \n- Ticks: #9\n```\n- Ticks: #5 Fenced\n```\n"
                    <> "Ticks: #6 Prose\n1. Ticks: #7 Numbered\n- Ticks: #8x Glued\n"
                )
                @?= [ TickName {issue = IssueNumber 34, words = "Ship it"}
                    , TickName {issue = IssueNumber 12, words = "More words"}
                    ]
    , testCase "partOfIssues: each issue once, in order, outside fenced code, a lower-case part of left out" $
        partOfIssues "Part of #11 and part of #12.\r\nPart of #11, Part of #13\n```\nPart of #14\n```\n"
            @?= [IssueNumber 11, IssueNumber 13]
    , testCase
        ( "boxesOf: list items of each marker beginning with a box, an empty box a box, a marker with no space"
            <> " after it no item, a fenced one and a plain line left out"
        )
        $ map
            (\box -> (box.lineNumber, box.ticked, box.text))
            (boxesOf "- [ ] A\r\n1. [x] B\n2) [X] C\n+ [ ]\n* [ ] G\n[ ] D\n-[ ] E\n```\n- [ ] F\n```\n")
            @?= [(1, False, "A"), (2, True, "B"), (3, True, "C"), (4, False, ""), (5, False, "G")]
    , testCase "matchTick: no box, the one box not ticked, ticked by this pull request, ticked by another; several" $ do
        let boxes = boxesOf "- [ ] Ship it\n- [ ] Ship more\n- [x] Done (#3)\n- [x] Mine (#7)\r\n"
            name opening = TickName {issue = IssueNumber 34, words = opening}
        matchTick (PullNumber 7) (name "Nothing") boxes @?= Left NoBoxMatches
        matchTick (PullNumber 7) (name "Ship it") boxes @?= Right (tickOn 1 "- [ ] Ship it" BoxWasOpen)
        matchTick (PullNumber 7) (name "Mine") boxes @?= Right (tickOn 4 "- [x] Mine (#7)\r" BoxTickedByThisPull)
        matchTick (PullNumber 7) (name "Done") boxes
            @?= Left
                ( BoxTickedElsewhere
                    Box {lineNumber = 3, line = "- [x] Done (#3)", ticked = True, text = "Done (#3)"}
                )
        matchTick (PullNumber 7) (name "Ship") boxes @?= Left (SeveralBoxesMatch [1, 2])
    , testCase "sharedTicks: a box not ticked that two pull requests tick, the later with the earlier's number" $ do
        let open lineNumber pull = Tick {pull, lineNumber, line = "- [ ] B", state = BoxWasOpen}
        sharedTicks [(IssueNumber 34, open 2 (PullNumber 9)), (IssueNumber 34, open 2 (PullNumber 7))]
            @?= [
                    ( PullNumber 9
                    , TickSharedData {issue = IssueNumber 34, lineNumber = 2, line = "- [ ] B", earlier = PullNumber 7}
                    )
                ]
        sharedTicks [(IssueNumber 34, open 2 (PullNumber 7)), (IssueNumber 34, open 3 (PullNumber 9))] @?= []
        sharedTicks [(IssueNumber 34, open 2 (PullNumber 7)), (IssueNumber 35, open 2 (PullNumber 9))] @?= []
        sharedTicks [(IssueNumber 34, open 2 (PullNumber 7)), (IssueNumber 34, open 2 (PullNumber 7))] @?= []
    , testCase "tickedLine: the box marked and the number put before a carriage return; a present tick as read" $ do
        tickedLine (tickOn 2 "- [ ] Ship it\r" BoxWasOpen) @?= "- [x] Ship it (#7)\r"
        tickedLine (tickOn 2 "  1. [ ] Ship [ ] it" BoxWasOpen) @?= "  1. [x] Ship [ ] it (#7)"
        tickedLine (tickOn 2 "- [x] Ship it (#7)" BoxTickedByThisPull) @?= "- [x] Ship it (#7)"
    , testCase "tickedBody: every other byte kept, CRLF line ends among them" $
        tickedBody [tickOn 2 "- [ ] B\r" BoxWasOpen] "- [ ] A\r\n- [ ] B\r\n" @?= "- [ ] A\r\n- [x] B (#7)\r\n"
    , testCase "mergeProofOf: no remote base, the commit absent, on the base, not on it" $ do
        let facts remote = MergeFacts {commit = m1, base = main', remote}
        mergeProofOf (facts RemoteBaseMissing) @?= MergeUnreadableHere (NoRemoteBase main')
        mergeProofOf (facts $ RemoteBaseAt CommitMissing) @?= MergeUnreadableHere (MergeCommitAbsent m1)
        mergeProofOf (facts $ RemoteBaseAt $ CommitPresent IsAncestor) @?= MergeOnBase m1
        mergeProofOf (facts $ RemoteBaseAt $ CommitPresent NotAncestor) @?= MergeNotOnBase m1
    , testCase "branchProofOf: no local branch, the head absent, carried, ahead" $ do
        let facts local = BranchFacts {headSha = h1, local}
            commits = [RangeCommit {sha = b0, subject = "Local"}]
        branchProofOf (facts LocalBranchMissing) @?= NoLocalBranch
        branchProofOf (facts $ LocalBranchAt h1 HeadCommitMissing) @?= BranchUnreadable h1
        branchProofOf (facts $ LocalBranchAt h1 $ HeadCommitPresent TipCarried) @?= BranchCarried h1
        branchProofOf (facts $ LocalBranchAt b0 $ HeadCommitPresent $ TipAhead commits)
            @?= BranchAhead BranchAheadData {tip = b0, commits}
    , testCase
        ( "baseMoveOf: no remote base, no local base, at the tip whatever its worktree holds, held, fast-forward,"
            <> " diverged"
        )
        $ do
            let facts base changed = BaseFacts {base, holder = Just BaseHolder {path = "/w", changed}}
            baseMoveOf (facts BaseRemoteMissing False) @?= BaseNotOnRemote
            baseMoveOf (facts (BaseRemoteAt m1 LocalBaseMissing) False) @?= NoLocalBase
            baseMoveOf (facts (BaseRemoteAt m1 $ LocalBaseAt m1 IsAncestor) True) @?= BaseUnchanged m1
            baseMoveOf (facts (BaseRemoteAt m1 $ LocalBaseAt b0 IsAncestor) True) @?= BaseHeldByChange "/w"
            baseMoveOf (facts (BaseRemoteAt m1 $ LocalBaseAt b0 IsAncestor) False)
                @?= BaseFastForward BaseFastForwardData {from = b0, to = m1, holder = Just "/w"}
            baseMoveOf (facts (BaseRemoteAt m1 $ LocalBaseAt b0 NotAncestor) False)
                @?= BaseDiverged BaseDivergedData {local = b0, remote = m1}
    , testCase "baseHolderSourceOf: the main checkout after its switch when no proof keeps it, else as listed" $ do
        baseHolderSourceOf (SwitchMain "/w") Nothing @?= MainAfterSwitch "/w"
        baseHolderSourceOf (SwitchMain "/w") (Just KeptByBranchProof) @?= HolderAsListed
        baseHolderSourceOf (RemoveLinked "/wt") Nothing @?= HolderAsListed
        baseHolderSourceOf NoWorktree Nothing @?= HolderAsListed
    , testCase "keptBy: by enumeration of the two proofs' outcomes" $ do
        let branches =
                [ NoLocalBranch
                , BranchCarried h1
                , BranchAhead BranchAheadData {tip = h1, commits = []}
                , BranchUnreadable h1
                ]
        map (keptBy $ MergeOnBase m1) branches @?= [Nothing, Nothing, Just KeptByBranchProof, Just KeptByBranchProof]
        map (keptBy $ MergeNotOnBase m1) branches @?= replicate 4 (Just KeptByMergeProof)
        map (keptBy $ MergeUnreadableHere $ NoRemoteBase main') branches @?= replicate 4 (Just KeptByMergeProof)
        map (keptBy $ MergeUnreadableHere $ MergeCommitAbsent m1) branches @?= replicate 4 (Just KeptByMergeProof)
    , testCase "worktreeStepOf: a linked worktree removed, the main checkout switched, none" $ do
        worktreeStepOf (HeldByLinked linkedFacts) @?= RemoveLinked "/wt"
        worktreeStepOf (HeldByMain MainFacts {path = "/w", rows = [], baseInLinked = Nothing}) @?= SwitchMain "/w"
        worktreeStepOf HeldByNone @?= NoWorktree
    , testCase
        ( "scratchCopiesOf: every untracked file and each ignored plain file a pattern names copied, the other"
            <> " ignored entries uncopied; nothing for the main checkout"
        )
        $ do
            scratchCopiesOf [scratchPattern "msg*.txt"] "/c" (HeldByLinked linkedFacts)
                @?= (
                        [ ScratchCopy {path = "/wt/msg.txt", copy = "/c/msg.txt"}
                        , ScratchCopy {path = "/wt/msg-old.txt", copy = "/c/msg-old.txt"}
                        ]
                    , ["msg-dir.txt", "build/"]
                    )
            let onMain = HeldByMain MainFacts {path = "/w", rows = [], baseInLinked = Nothing}
            scratchCopiesOf [scratchPattern "msg*.txt"] "/c" onMain
                @?= ([], [])
            scratchCopiesOf [] "/c" HeldByNone @?= ([], [])
    , testCase "switchOf: a new base for no local one, the local base for every other move" $
        map
            switchOf
            [ NoLocalBase
            , BaseFastForward BaseFastForwardData {from = b0, to = m1, holder = Nothing}
            , BaseUnchanged m1
            , BaseDiverged BaseDivergedData {local = b0, remote = m1}
            , BaseHeldByChange "/w"
            , BaseNotOnRemote
            ]
            @?= SwitchToNewBase : replicate 5 SwitchToLocalBase
    , testCase "issueWriteOf: nothing when every tick is present, else the body with the ticks applied" $ do
        issueWriteOf [tickOn 1 "- [x] A (#7)" BoxTickedByThisPull] "- [x] A (#7)" @?= Nothing
        issueWriteOf [tickOn 1 "- [ ] A" BoxWasOpen] "- [ ] A" @?= Just "- [x] A (#7)"
    , testCase "readBackHolds: each tick's ticked line at its line number, and not otherwise" $ do
        readBackHolds [tickOn 2 "- [ ] B\r" BoxWasOpen] "- [ ] A\r\n- [x] B (#7)\r\n" @?= True
        readBackHolds [tickOn 2 "- [ ] B\r" BoxWasOpen] "- [ ] A\r\n- [ ] B\r\n" @?= False
    , testCase
        ( "localWritesOf: the worktree's step due where the head still is, made where it is gone and its"
            <> " worktree gone or switched to the base, else moved"
        )
        $ do
            let removal = entry7 {worktree = RemoveLinked "/wt/topic"}
                switch = entry7 {worktree = SwitchMain "/w"}
                none = entry7 {worktree = NoWorktree}
                on mainBranch linked =
                    FreshFacts {worktrees = treesWith mainBranch linked, headTip = Just h1, made = []}
                movedFrom planned now = Left $ MovedWorktree WorktreeMovedData {head = topic, planned, now}
            assertEqual "the linked worktree still on the head: due" (Right due) $
                localWritesOf removal (on main' [("/wt/topic", topic)])
            assertEqual "the linked worktree gone, the head nowhere: made" (Right madeTree) $
                localWritesOf removal (on main' [])
            assertEqual "the linked worktree on another branch: moved" (movedFrom (Just "/wt/topic") Nothing) $
                localWritesOf removal (on main' [("/wt/topic", branch "other")])
            assertEqual "the head moved to another worktree: moved" (movedFrom (Just "/wt/topic") (Just "/wt/b")) $
                localWritesOf removal (on main' [("/wt/b", topic)])
            assertEqual "the main checkout still on the head: due" (Right due) $ localWritesOf switch (on topic [])
            assertEqual "the main checkout on the base: made" (Right madeTree) $ localWritesOf switch (on main' [])
            assertEqual "the main checkout on another branch: moved" (movedFrom (Just "/w") Nothing) $
                localWritesOf switch (on (branch "other") [])
            assertEqual "no worktree, the head nowhere: due" (Right due) $ localWritesOf none (on main' [])
            assertEqual "no worktree, the head checked out now: moved" (movedFrom Nothing (Just "/wt/b")) $
                localWritesOf none (on main' [("/wt/b", topic)])
    , testCase "localWritesOf: a carried branch's deletion due at its tip, made when gone, moved at another tip" $ do
        let fresh headTip = FreshFacts {worktrees = treesWith main' [("/wt/topic", topic)], headTip, made = []}
        assertEqual "at the planned tip: due" (Right due) $ localWritesOf entry7 (fresh $ Just h1)
        assertEqual "gone: made" (Right LocalWrites {worktreeStep = WriteDue, deletion = WriteMadeAlready}) $
            localWritesOf entry7 (fresh Nothing)
        assertEqual
            "at another tip: moved"
            (Left $ MovedBranch TipMovedData {branch = topic, planned = h1, now = m1})
            (localWritesOf entry7 $ fresh $ Just m1)
        assertEqual
            "no local branch at the plan: no deletion, due"
            (Right due)
            (localWritesOf entry7 {branchProof = NoLocalBranch} $ fresh Nothing)
    , testCase
        ( "stepNowOf: the plan's step, but none for a head the run's own switch left in no worktree, and the"
            <> " main checkout's switch for a head the run's own switch put there"
        )
        $ do
            let fresh mainBranch made = FreshFacts {worktrees = treesWith mainBranch [], headTip = Just h1, made}
                switch = entry7 {worktree = SwitchMain "/w"}
                none = entry7 {worktree = NoWorktree}
                dev = branch "dev"
            assertEqual "the head nowhere after the run's switch to another base: none" NoWorktree $
                stepNowOf switch (fresh dev [MainSwitched dev])
            assertEqual "the head nowhere, no switch by the run: the plan's" (SwitchMain "/w") $
                stepNowOf switch (fresh dev [])
            assertEqual "the main checkout on this base: the plan's, made already" (SwitchMain "/w") $
                stepNowOf switch (fresh main' [MainSwitched main'])
            assertEqual "the head in the main checkout the run switched to it: the switch" (SwitchMain "/w") $
                stepNowOf none (fresh topic [MainSwitched topic])
            assertEqual "the head in the main checkout, no switch to it by the run: the plan's" NoWorktree $
                stepNowOf none (fresh topic [])
            assertEqual "a linked worktree's removal: the plan's" (RemoveLinked "/wt/topic") $
                stepNowOf entry7 (fresh main' [MainSwitched main'])
    , testCase "tipToProveAgain: a carried tip the run's own base move set, and no other" $ do
        let fresh headTip made = FreshFacts {worktrees = treesWith main' [], headTip, made}
        assertEqual "moved by the run's base move: the tip now" (Just m1) $
            tipToProveAgain entry7 (fresh (Just m1) [BaseMoved topic])
        assertEqual "moved, by no base move of the run: none" Nothing $
            tipToProveAgain entry7 (fresh (Just m1) [BaseMoved main'])
        assertEqual "at the planned tip: none" Nothing $ tipToProveAgain entry7 (fresh (Just h1) [BaseMoved topic])
        assertEqual "gone: none" Nothing $ tipToProveAgain entry7 (fresh Nothing [BaseMoved topic])
        assertEqual "not carried at the plan: none" Nothing $
            tipToProveAgain entry7 {branchProof = NoLocalBranch} (fresh (Just m1) [BaseMoved topic])
    , testCase "cdAfter: the working directory at or under a removed worktree, and not a sibling with its prefix" $ do
        cdAfter "/wt/topic" "/w" ["/wt/topic"] @?= Just "/w"
        cdAfter "/wt/topic/sub" "/w" ["/wt/topic"] @?= Just "/w"
        cdAfter "/wt/topic2" "/w" ["/wt/topic"] @?= Nothing
        cdAfter "/w" "/w" [] @?= Nothing
    , testCase "partOfIssuesWithoutTicks: an issue named after Part of that no Ticks line names" $
        partOfIssuesWithoutTicks (PullNumber 7) "Part of #11 and Part of #12\n- Ticks: #12 Ship\n"
            @?= [PartOfWithoutTicks {pull = PullNumber 7, issue = IssueNumber 11}]
    , testCase "itemFate: each outcome's items by enumeration, in write order" $ do
        let items = [minBound .. maxBound :: PullFinishItem]
            declined step = OutcomeDeclined StepDeclinedData {step, output = declinedOutput}
            fates mode outcome = map (itemFate mode outcome) items
        fates DryRun OutcomePlanned @?= replicate 4 FateToMake
        fates Post OutcomeDone @?= replicate 4 FateMade
        fates Post (OutcomeKept KeptByMergeProof) @?= replicate 4 FateKept
        fates Post (OutcomeKept KeptByBranchProof) @?= [FateKept, FateKept, FateKept, FateMade]
        fates DryRun (OutcomeKept KeptByBranchProof) @?= [FateKept, FateKept, FateKept, FateToMake]
        fates Post (OutcomeKeptBaseDeclined declinedOutput) @?= [FateKept, FateKept, FateKept, FateDeclined]
        fates Post (declined StepRemoveWorktree) @?= [FateMade, FateDeclined, FateNotReached, FateNotReached]
        fates Post (declined StepSwitch) @?= [FateMade, FateDeclined, FateNotReached, FateNotReached]
        fates Post (declined StepDeleteBranch) @?= [FateMade, FateMade, FateDeclined, FateNotReached]
        fates Post (declined StepMoveBase) @?= [FateMade, FateMade, FateMade, FateDeclined]
    , testCase "pullFinishExit: every outcome and every base move, by enumeration" $ do
        let exitOf outcome move = pullFinishExit report7 {pulls = entry7 {outcome, baseMove = move} :| []}
            moves =
                [ BaseFastForward BaseFastForwardData {from = b0, to = m1, holder = Nothing}
                , BaseUnchanged m1
                , NoLocalBase
                , BaseDiverged BaseDivergedData {local = b0, remote = m1}
                , BaseHeldByChange "/w"
                , BaseNotOnRemote
                ]
            moveExits = [Done, Done, Done, SubjectFailed, SubjectFailed, SubjectFailed]
        assertEqual "done, by move" moveExits (map (exitOf OutcomeDone) moves)
        assertEqual "planned, by move" moveExits (map (exitOf OutcomePlanned) moves)
        forM_' moves $ \move -> do
            assertEqual "kept by the merge proof" SubjectFailed (exitOf (OutcomeKept KeptByMergeProof) move)
            assertEqual "kept by the branch proof" SubjectFailed (exitOf (OutcomeKept KeptByBranchProof) move)
            assertEqual "kept, the base declined" SubjectFailed (exitOf (OutcomeKeptBaseDeclined declinedOutput) move)
            assertEqual
                "declined"
                SubjectFailed
                (exitOf (OutcomeDeclined StepDeclinedData {step = StepMoveBase, output = declinedOutput}) move)
    ]
  where
    forM_' list action = mapM_ action list


-- | A linked worktree's facts at @\/wt@: an untracked scratch file, an
-- ignored scratch-named plain file, an ignored scratch-named directory
-- and an ignored build dir.
linkedFacts :: LinkedFacts
linkedFacts =
    LinkedFacts
        { path = "/wt"
        , lock = Unlocked
        , rows =
            [ StatusRow Untracked Untracked "msg.txt" Nothing
            , StatusRow Ignored Ignored "msg-old.txt" Nothing
            , StatusRow Ignored Ignored "msg-dir.txt" Nothing
            , StatusRow Ignored Ignored "build/" Nothing
            ]
        , submodules = []
        , kinds = Map.fromList [("msg.txt", PlainPath), ("msg-old.txt", PlainPath), ("msg-dir.txt", DirectoryPath)]
        }


-- | 7's entry as planned and done, for the exit's enumeration.
entry7 :: PullFinishEntry
entry7 =
    PullFinishEntry
        { number = PullNumber 7
        , base = main'
        , head = branch "topic"
        , mergeProof = MergeOnBase m1
        , branchProof = BranchCarried h1
        , worktree = RemoveLinked "/wt/topic"
        , copies = Nothing
        , ignored = []
        , baseMove = BaseUnchanged m1
        , remoteHead = HeadGone
        , outcome = OutcomeDone
        }


-- | Both local writes due.
due :: LocalWrites
due = LocalWrites {worktreeStep = WriteDue, deletion = WriteDue}


-- | The worktree's step made already, the deletion due.
madeTree :: LocalWrites
madeTree = LocalWrites {worktreeStep = WriteMadeAlready, deletion = WriteDue}


-- | The worktrees as listed: the main checkout at @\/w@ on the branch,
-- then each linked one at its path on its branch.
treesWith :: Branch -> [(FilePath, Branch)] -> WorktreeList
treesWith mainBranch linked =
    WorktreeList
        { main = Worktree {path = "/w", branch = Just mainBranch, lock = Unlocked}
        , linked = [Worktree {path, branch = Just named, lock = Unlocked} | (path, named) <- linked]
        }


-- | The head branch.
topic :: Branch
topic = branch "topic"


-- | A report of 7's entry alone.
report7 :: PullFinishReport
report7 =
    PullFinishReport
        { mode = Post
        , mainCheckout = "/w"
        , pulls = entry7 :| []
        , issueTicks = []
        , partOfWithoutTicks = []
        , workingDirectoryRemoved = False
        }


-- | A decline git might answer.
declinedOutput :: GitDeclinedData
declinedOutput =
    GitDeclinedData {code = fromMaybe (error "1 is nonzero") $ parseNonZeroExit 1, stderr = "no\n", stdout = ""}


-- | A tick of pull request 7 at the line given.
tickOn :: Int -> Text -> TickState -> Tick
tickOn lineNumber line state = Tick {pull = PullNumber 7, lineNumber, line, state}


-- | The base.
main' :: Branch
main' = branch "main"


-- | The commits: the base's first, the head and the merge commit.
b0, h1, m1 :: Sha
b0 = fullSha "b0"
h1 = fullSha "c1"
m1 = fullSha "d1"
