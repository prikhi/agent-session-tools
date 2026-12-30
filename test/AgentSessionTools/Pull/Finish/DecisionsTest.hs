{- | @pr finish@'s pure decisions, clause by clause and in order:
"AgentSessionTools.Pull.Internal.Ticks" (the @Ticks:@ items, the issues
named after @Part of@, the boxes, a tick's match, the ticked line and
the ticked body, every other byte kept) and
"AgentSessionTools.Pull.Internal.Finish" (the merge proof, the branch
proof, the base's move, the proof that keeps a pull request's local
state, the @cd@ line), and the report's exit by enumeration of the
outcomes and the base's moves. Inside the fence: the module sits under
@Pull.@.
-}
module AgentSessionTools.Pull.Finish.DecisionsTest
    ( tests
    ) where

import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

import AgentSessionTools.Build (branch, fullSha)
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Git (GitDeclinedData (..))
import AgentSessionTools.GitHub.Issue (IssueNumber (..))
import AgentSessionTools.GitHub.Types (Branch, PullNumber (..), Sha, parseNonZeroExit)
import AgentSessionTools.GitHub.Write (WriteMode (..))
import AgentSessionTools.Pull.Finish.Types
    ( BaseMove (..)
    , BranchProof (..)
    , ClosingOutcome (..)
    , ClosingStep (..)
    , KeptBy (..)
    , MergeProof (..)
    , MergeUnreadable (..)
    , PullClosing (..)
    , PullFinishReport (..)
    , RemoteHead (..)
    , StepDeclinedData (..)
    , Tick (..)
    , TickState (..)
    , WorktreeStep (..)
    , pullFinishExit
    , tickedLine
    )
import AgentSessionTools.Pull.Internal.Finish
    ( BaseFacts (..)
    , BaseHolder (..)
    , BranchFacts (..)
    , MergeFacts (..)
    , baseMoveOf
    , branchProofOf
    , cdAfter
    , keptBy
    , mergeProofOf
    )
import AgentSessionTools.Pull.Internal.Ticks
    ( Box (..)
    , TickName (..)
    , TickProblem (..)
    , boxesOf
    , matchTick
    , partOfIssues
    , tickNames
    , tickedBody
    )


-- | The decisions.
tests :: TestTree
tests = testGroup "Pull.Finish.Decisions" decisionTests


-- | The pure decisions, clause by clause.
decisionTests :: [TestTree]
decisionTests =
    [ testCase "tickNames: a list item naming an issue and opening words, outside fenced code" $ do
        tickNames
            ( "- Ticks: #34 Ship it\n* Ticks: #12 More words \n- Ticks: #9\n```\n- Ticks: #5 Fenced\n```\n"
                <> "Ticks: #6 Prose\n"
            )
            @?= [ TickName {issue = IssueNumber 34, words = "Ship it"}
                , TickName {issue = IssueNumber 12, words = "More words"}
                ]
    , testCase "partOfIssues: each issue once, in order, outside fenced code, the phrase as written" $
        partOfIssues "Part of #11 and part of #12.\r\nPart of #11, Part of #13\n```\nPart of #14\n```\n"
            @?= [IssueNumber 11, IssueNumber 13]
    , testCase "boxesOf: list items of each marker opening a box, a fenced one and a plain line left out" $
        map
            (\box -> (box.lineNumber, box.checked, box.text))
            (boxesOf "- [ ] A\r\n1. [x] B\n2) [X] C\n+ [ ]\n[ ] D\n-[ ] E\n```\n- [ ] F\n```\n")
            @?= [(1, False, "A"), (2, True, "B"), (3, True, "C"), (4, False, "")]
    , testCase "matchTick: in order no box, several, ticked by another, then the tick or the tick present" $ do
        let boxes = boxesOf "- [ ] Ship it\n- [ ] Ship more\n- [x] Done (#3)\n- [x] Mine (#7)\r\n"
            name opening = TickName {issue = IssueNumber 34, words = opening}
        matchTick (PullNumber 7) (name "Nothing") boxes @?= Left NoBoxMatches
        matchTick (PullNumber 7) (name "Ship") boxes @?= Left (SeveralBoxesMatch [1, 2])
        constructorOf <$> either (Left . constructorOf) Right (matchTick (PullNumber 7) (name "Done") boxes)
            @?= Left "BoxTickedElsewhere"
        (.state) <$> matchTick (PullNumber 7) (name "Ship it") boxes @?= Right ToTick
        (.state) <$> matchTick (PullNumber 7) (name "Mine") boxes @?= Right TickPresent
    , testCase "tickedLine: the box marked and the number put before a carriage return; a present tick as read" $ do
        tickedLine (tickOn 2 "- [ ] Ship it\r" ToTick) @?= "- [x] Ship it (#7)\r"
        tickedLine (tickOn 2 "  1. [ ] Ship [ ] it" ToTick) @?= "  1. [x] Ship [ ] it (#7)"
        tickedLine (tickOn 2 "- [x] Ship it (#7)" TickPresent) @?= "- [x] Ship it (#7)"
    , testCase "tickedBody: every other byte kept, CRLF line ends among them" $
        tickedBody [tickOn 2 "- [ ] B\r" ToTick] "- [ ] A\r\n- [ ] B\r\n" @?= "- [ ] A\r\n- [x] B (#7)\r\n"
    , testCase "mergeProofOf: no remote base, the commit absent, on the base, not on it, in that order" $ do
        let facts remoteBase commitHere onBase = MergeFacts {commit = m1, base = main', remoteBase, commitHere, onBase}
        mergeProofOf (facts Nothing False Nothing) @?= MergeUnreadableHere (NoRemoteBase main')
        mergeProofOf (facts (Just m1) False Nothing) @?= MergeUnreadableHere (MergeCommitAbsent m1)
        mergeProofOf (facts (Just m1) True (Just True)) @?= MergeOnBase m1
        mergeProofOf (facts (Just m1) True (Just False)) @?= MergeNotOnBase m1
    , testCase "branchProofOf: no local branch, the head absent, carried, ahead, in that order" $ do
        let facts localTip headHere carried = BranchFacts {localTip, headSha = h1, headHere, carried, ahead = []}
        branchProofOf (facts Nothing False Nothing) @?= NoLocalBranch
        branchProofOf (facts (Just h1) False Nothing) @?= BranchUnreadable h1
        branchProofOf (facts (Just h1) True (Just True)) @?= BranchCarried h1
        constructorOf (branchProofOf $ facts (Just h1) True (Just False)) @?= "BranchAhead"
    , testCase "baseMoveOf: no remote base, no local base, held, unchanged, fast-forward, diverged, in order" $ do
        let facts remoteBase localBase changed localInRemote =
                BaseFacts {remoteBase, localBase, holder = Just BaseHolder {path = "/w", changed}, localInRemote}
        baseMoveOf (facts Nothing Nothing False Nothing) @?= BaseNotOnRemote
        baseMoveOf (facts (Just m1) Nothing False Nothing) @?= NoLocalBase
        baseMoveOf (facts (Just m1) (Just m1) True Nothing) @?= BaseHeldByChange "/w"
        baseMoveOf (facts (Just m1) (Just m1) False Nothing) @?= BaseUnchanged m1
        constructorOf (baseMoveOf $ facts (Just m1) (Just b0) False (Just True)) @?= "BaseFastForward"
        constructorOf (baseMoveOf $ facts (Just m1) (Just b0) False (Just False)) @?= "BaseDiverged"
    , testCase "keptBy: by enumeration of the two proofs' outcomes" $ do
        keptBy (MergeOnBase m1) NoLocalBranch @?= Nothing
        keptBy (MergeOnBase m1) (BranchCarried h1) @?= Nothing
        keptBy (MergeOnBase m1) (BranchUnreadable h1) @?= Just KeptByBranchProof
        keptBy (MergeNotOnBase m1) (BranchCarried h1) @?= Just KeptByMergeProof
        keptBy (MergeUnreadableHere $ NoRemoteBase main') NoLocalBranch @?= Just KeptByMergeProof
    , testCase "cdAfter: the working directory at or under a removed worktree, and not a sibling with its prefix" $ do
        cdAfter "/wt/topic" "/w" ["/wt/topic"] @?= Just "/w"
        cdAfter "/wt/topic/sub" "/w" ["/wt/topic"] @?= Just "/w"
        cdAfter "/wt/topic2" "/w" ["/wt/topic"] @?= Nothing
        cdAfter "/w" "/w" [] @?= Nothing
    , testCase "every outcome and base move through pullFinishExit" $ do
        let exitOf outcome move = pullFinishExit report7 {pulls = [closing7 {outcome, baseMove = move}]}
        exitOf ClosingDone (BaseUnchanged m1) @?= Done
        exitOf ClosingPlanned NoLocalBase @?= Done
        exitOf (ClosingKept KeptByMergeProof) (BaseUnchanged m1) @?= SubjectFailed
        exitOf (ClosingDeclined StepDeclinedData {step = StepMoveBase, output = declinedOutput}) NoLocalBase
            @?= SubjectFailed
        exitOf ClosingDone BaseNotOnRemote @?= SubjectFailed
    ]


-- | 7's close-out as planned and done, for the exit's enumeration.
closing7 :: PullClosing
closing7 =
    PullClosing
        { number = PullNumber 7
        , base = main'
        , head = branch "topic"
        , mergeProof = MergeOnBase m1
        , branchProof = BranchCarried h1
        , worktree = RemoveLinked "/wt/topic"
        , copies = []
        , copiesDir = Nothing
        , ignored = []
        , baseMove = BaseUnchanged m1
        , remoteHead = HeadGone
        , outcome = ClosingDone
        }


-- | A report of 7's close-out alone.
report7 :: PullFinishReport
report7 =
    PullFinishReport {mode = Post, mainCheckout = "/w", pulls = [closing7], issueTicks = [], unnamed = [], cd = Nothing}


-- | A decline git might answer.
declinedOutput :: GitDeclinedData
declinedOutput =
    GitDeclinedData {code = fromMaybe (error "1 is nonzero") $ parseNonZeroExit 1, stderr = "no\n", stdout = ""}


-- | A tick of pull request 7 on issue 34 at the line given.
tickOn :: Int -> Text -> TickState -> Tick
tickOn lineNumber line state = Tick {issue = IssueNumber 34, pull = PullNumber 7, lineNumber, line, state}


-- | A value's constructor's name, from its 'show'.
constructorOf :: (Show a) => a -> String
constructorOf = takeWhile (/= ' ') . show


-- | The base.
main' :: Branch
main' = branch "main"


-- | The commits: the base's first, the head and the merge commit.
b0, h1, m1 :: Sha
b0 = fullSha "b0"
h1 = fullSha "c1"
m1 = fullSha "d1"
