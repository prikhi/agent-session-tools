{- | The @pr finish@ types: what a run takes ('PullFinishInput'); its
report ('PullFinishReport'), one 'PullFinishEntry' per pull request: its
two proofs ('MergeProof', 'BranchProof', the proofs and the base's move
being "AgentSessionTools.Pull.Finish.Proof"'s, re-exported here), its
worktree's step, its
scratch files' copies ('ScratchCopies'), its ignored entries, the
base's move ('BaseMove'), whether GitHub kept the head branch, and its
outcome ('PullFinishOutcome'), from which each item's fate
('itemFate') and the verdict's kind ('verdictKindOf') follow. Beside the
entries: the ticks of each issue a @Ticks:@ line names
("AgentSessionTools.Pull.Finish.Tick", re-exported here); each issue a
body names after @Part of@ that no @Ticks:@ line names; and whether the
run removed the tool's working directory. Then why it refused before any
write and why it stopped ("AgentSessionTools.Pull.Finish.Refusal",
re-exported here); the copies' dir ('copiesDirectory'); each exit
function beside its type. The run is "AgentSessionTools.Pull.Finish",
its decisions "AgentSessionTools.Pull.Internal.Finish" and
"AgentSessionTools.Pull.Internal.Ticks", the text
"AgentSessionTools.Pull.Finish.Render" and the stop lines
"AgentSessionTools.Render.Stop.PullFinish".
-}
module AgentSessionTools.Pull.Finish.Types
    ( -- * The input
      PullFinishInput (..)

      -- * The report
    , PullFinishReport (..)
    , pullFinishExit
    , PullFinishEntry (..)
    , MergeProof (..)
    , MergeUnreadable (..)
    , BranchProof (..)
    , BranchAheadData (..)
    , WorktreeStep (..)
    , ScratchCopies (..)
    , ScratchCopy (..)
    , BaseMove (..)
    , BaseFastForwardData (..)
    , BaseDivergedData (..)
    , RemoteHead (..)
    , PullFinishOutcome (..)
    , KeptBy (..)
    , PullFinishStep (..)
    , StepDeclinedData (..)
    , PullFinishItem (..)
    , ItemFate (..)
    , itemFate
    , VerdictKind (..)
    , verdictKindOf
    , baseMoveFails
    , IssueTicks (..)
    , TicksWrite (..)
    , Tick (..)
    , TickState (..)
    , tickedLine
    , PartOfWithoutTicks (..)
    , copiesDirectory
    , finishedSegment

      -- * The refusals
    , PullFinishRefusedPull (..)
    , PullFinishRefusal (..)
    , WorktreeRowData (..)
    , UntrackedData (..)
    , ScratchSetting (..)
    , ScratchKindData (..)
    , WorktreePathData (..)
    , BaseInLinkedData (..)
    , TickWordsData (..)
    , TickSeveralData (..)
    , TickOtherPullData (..)
    , TickSharedData (..)
    , pullFinishRefusalExit

      -- * The errors
    , PullFinishError (..)
    , PullFinishFailure (..)
    , TickWriteData (..)
    , PullFinishWrite (..)
    , removedIn
    , pullFinishErrorExit
    , MovedFact (..)
    , WorktreeMovedData (..)
    , TipMovedData (..)
    ) where

import Data.Aeson (ToJSON)
import Data.List.NonEmpty (NonEmpty)
import GHC.Generics (Generic)
import System.FilePath ((</>))

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Git (GitDeclinedData)
import AgentSessionTools.GitHub.Types (Branch, PullNumber (unPullNumber), Repository)
import AgentSessionTools.GitHub.Write (WriteMode (..))
import AgentSessionTools.Pull.Finish.Proof
    ( BaseDivergedData (..)
    , BaseFastForwardData (..)
    , BaseMove (..)
    , BranchAheadData (..)
    , BranchProof (..)
    , MergeProof (..)
    , MergeUnreadable (..)
    , baseMoveFails
    )
import AgentSessionTools.Pull.Finish.Refusal
    ( BaseInLinkedData (..)
    , MovedFact (..)
    , PullFinishError (..)
    , PullFinishFailure (..)
    , PullFinishRefusal (..)
    , PullFinishRefusedPull (..)
    , PullFinishWrite (..)
    , ScratchKindData (..)
    , ScratchSetting (..)
    , TickOtherPullData (..)
    , TickSeveralData (..)
    , TickSharedData (..)
    , TickWordsData (..)
    , TickWriteData (..)
    , TipMovedData (..)
    , UntrackedData (..)
    , WorktreeMovedData (..)
    , WorktreePathData (..)
    , WorktreeRowData (..)
    , pullFinishErrorExit
    , pullFinishRefusalExit
    , removedIn
    )
import AgentSessionTools.Pull.Finish.Tick
    ( IssueTicks (..)
    , PartOfWithoutTicks (..)
    , Tick (..)
    , TickState (..)
    , TicksWrite (..)
    , tickedLine
    )
import AgentSessionTools.ScratchFiles (ScratchPattern)
import AgentSessionTools.State (stateDirectoryUnder)


-- | What a run takes.
data PullFinishInput = PullFinishInput
    { repository :: Repository
    -- ^ The repository the profile in use names.
    , root :: FilePath
    -- ^ The checkout root the wiring located, from which the worktrees
    -- are listed; it may be a linked worktree the run removes, so no
    -- call after the listing names it unless the worktrees name it too.
    , directory :: FilePath
    -- ^ The tool's own working directory, which the @cd@ line reads.
    , numbers :: NonEmpty PullNumber
    -- ^ The pull requests, each closed out once in number order whatever
    -- the order or the repeats given.
    , scratch :: [ScratchPattern]
    -- ^ The profile in use's scratch patterns: the untracked or ignored
    -- files a removal may take, each copied aside first.
    , stateRoot :: FilePath
    -- ^ The profile's state root, the dir that holds each checkout's
    -- state dir by its key ('copiesDirectory').
    , mode :: WriteMode
    -- ^ Tick and close out, or, under @--dry-run@, report the plan and
    -- the requests.
    }
    deriving stock (Eq, Show)


-- | What @pr finish@ did, or under @--dry-run@ would do.
data PullFinishReport = PullFinishReport
    { mode :: WriteMode
    -- ^ Whether it wrote, or planned under @--dry-run@.
    , mainCheckout :: FilePath
    -- ^ The main checkout's root, the worktrees' first.
    , pulls :: NonEmpty PullFinishEntry
    -- ^ One entry per pull request, in number order; a run with none
    -- merged refuses, so a report has one at least.
    , issueTicks :: [IssueTicks]
    -- ^ One entry per issue a @Ticks:@ line names, in number order.
    , partOfWithoutTicks :: [PartOfWithoutTicks]
    -- ^ Each issue a body names after @Part of@ that no @Ticks:@ line of
    -- that body names.
    , workingDirectoryRemoved :: Bool
    -- ^ Whether a worktree the run removed held the tool's working
    -- directory, so the next line is the @cd@ to 'mainCheckout'.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PullFinishReport


-- | The subject failed when any pull request's verdict kind is kept,
-- declined, a base left as it is or stopped by a moved fact; else done, a @Part of@ issue's
-- warning included. Under @--dry-run@ the same, from the plan.
pullFinishExit :: PullFinishReport -> Exit
pullFinishExit report
    | any (fails . verdictKindOf) report.pulls = SubjectFailed
    | otherwise = Done
  where
    fails = \case
        VerdictDone -> False
        VerdictPlanned -> False
        VerdictKept -> True
        VerdictDeclined -> True
        VerdictBaseLeft -> True
        VerdictMoved -> True


-- | One pull request's close-out: its plan and what came of it.
data PullFinishEntry = PullFinishEntry
    { number :: PullNumber
    -- ^ Its number.
    , base :: Branch
    -- ^ Its base.
    , head :: Branch
    -- ^ Its head branch.
    , mergeProof :: MergeProof
    -- ^ Whether the commit GitHub put on the base is on @origin/\<base\>@.
    , branchProof :: BranchProof
    -- ^ Whether the local branch holds no commit the pull request's
    -- head lacks.
    , worktree :: WorktreeStep
    -- ^ The worktree holding the head: removed, switched, or none.
    , copies :: Maybe ScratchCopies
    -- ^ The scratch files of a linked worktree with their copies' dir,
    -- when there are any.
    , ignored :: [FilePath]
    -- ^ Each ignored entry the removal takes uncopied, from the
    -- worktree's root.
    , baseMove :: BaseMove
    -- ^ How the local base moves.
    , remoteHead :: RemoteHead
    -- ^ Whether @origin/\<head\>@ is still there after the prune.
    , outcome :: PullFinishOutcome
    -- ^ Planned, done, kept by a proof, a write git declined, or stopped
    -- by a fact an earlier pull request of the run moved.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PullFinishEntry


-- | What happens to the worktree that holds the head.
data WorktreeStep
    = -- | A linked worktree at the path, removed.
      RemoveLinked FilePath
    | -- | The main checkout at the path, switched to the base.
      SwitchMain FilePath
    | -- | No worktree holds the head.
      NoWorktree
    deriving stock (Eq, Show, Generic)


instance ToJSON WorktreeStep


-- | A linked worktree's scratch files copied aside, with the dir the
-- copies go to.
data ScratchCopies = ScratchCopies
    { dir :: FilePath
    -- ^ The copies' dir ('copiesDirectory').
    , files :: NonEmpty ScratchCopy
    -- ^ Each scratch file and its copy.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ScratchCopies


-- | A scratch file copied aside before its worktree's removal.
data ScratchCopy = ScratchCopy
    { path :: FilePath
    -- ^ The file, absolute.
    , copy :: FilePath
    -- ^ Where its copy lands, absolute: the copies' dir, then the file's
    -- path from the worktree's root.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ScratchCopy


-- | Whether GitHub still has the head branch after the prune.
data RemoteHead
    = -- | @origin/\<head\>@ was pruned or never fetched: GitHub deleted it.
      HeadGone
    | -- | GitHub kept the branch; the tool never deletes a remote branch.
      HeadKeptOnRemote
    deriving stock (Eq, Show, Generic)


instance ToJSON RemoteHead


-- | What came of a pull request's close-out.
data PullFinishOutcome
    = -- | Under @--dry-run@: every proof passed and nothing but the
      -- fetch's remote-tracking refs and @FETCH_HEAD@ was written.
      OutcomePlanned
    | -- | Every write made, or already made and skipped.
      OutcomeDone
    | -- | A proof failed or could not be read: for the merge proof nothing
      -- local was written; for the branch proof the worktree, the scratch
      -- files and the branch were kept and the base moved. The ticks are
      -- made either way.
      OutcomeKept KeptBy
    | -- | Every proof passed and git declined a write, which ended this
      -- pull request there.
      OutcomeDeclined StepDeclinedData
    | -- | The branch proof kept the worktree and the branch, then git
      -- declined the base's move: its exit and output.
      OutcomeKeptBaseDeclined GitDeclinedData
    | -- | An earlier pull request of the run moved a fact its local writes
      -- rest on, after the plan read it: none of its local writes made;
      -- the ticks made as for any.
      OutcomeMoved MovedFact
    deriving stock (Eq, Show, Generic)


instance ToJSON PullFinishOutcome


-- | Which proof kept a pull request's local state.
data KeptBy
    = -- | The merge proof.
      KeptByMergeProof
    | -- | The branch proof.
      KeptByBranchProof
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON KeptBy


-- | A git write of the close-out that git may decline.
data PullFinishStep
    = -- | The linked worktree's removal.
      StepRemoveWorktree
    | -- | The main checkout's switch to the base.
      StepSwitch
    | -- | The local branch's deletion.
      StepDeleteBranch
    | -- | The base's move.
      StepMoveBase
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON PullFinishStep


-- | A write git declined.
data StepDeclinedData = StepDeclinedData
    { step :: PullFinishStep
    -- ^ Which write.
    , output :: GitDeclinedData
    -- ^ git's exit and output.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON StepDeclinedData


-- | A local write of a pull request's close-out, in the order the run
-- makes them.
data PullFinishItem
    = -- | The scratch files' copies and removals.
      ItemScratch
    | -- | The linked worktree's removal, or the main checkout's switch.
      ItemWorktree
    | -- | The local branch's deletion.
      ItemBranch
    | -- | The base's move.
      ItemBase
    deriving stock (Eq, Show, Bounded, Enum)


-- | What became of a local write.
data ItemFate
    = -- | The run made it.
      FateMade
    | -- | Under @--dry-run@: the plan's, not made.
      FateToMake
    | -- | A proof kept it unmade.
      FateKept
    | -- | Git declined an earlier write, which ended the pull request
      -- before it.
      FateNotReached
    | -- | Git declined it.
      FateDeclined
    | -- | Not made: an earlier pull request of the run moved a fact it
      -- rests on.
      FateStopped
    deriving stock (Eq, Show, Bounded, Enum)


-- | What became of an item, from the mode and the outcome: under a
-- decline the items before the declined step were made, the step's own
-- declined and those after it not reached. From 'OutcomeDeclined' at
-- 'StepDeleteBranch' the worktree's removal is 'FateMade' and the base's
-- move 'FateNotReached'.
itemFate :: WriteMode -> PullFinishOutcome -> PullFinishItem -> ItemFate
itemFate mode outcome item = case outcome of
    OutcomePlanned -> FateToMake
    OutcomeDone -> FateMade
    OutcomeKept KeptByMergeProof -> FateKept
    OutcomeKept KeptByBranchProof -> case item of
        ItemBase -> case mode of
            Post -> FateMade
            DryRun -> FateToMake
        ItemScratch -> FateKept
        ItemWorktree -> FateKept
        ItemBranch -> FateKept
    OutcomeKeptBaseDeclined _ -> case item of
        ItemBase -> FateDeclined
        ItemScratch -> FateKept
        ItemWorktree -> FateKept
        ItemBranch -> FateKept
    OutcomeMoved _ -> FateStopped
    OutcomeDeclined declined -> case compare (fromEnum item) (fromEnum $ itemOf declined.step) of
        LT -> FateMade
        EQ -> FateDeclined
        GT -> FateNotReached
  where
    itemOf = \case
        StepRemoveWorktree -> ItemWorktree
        StepSwitch -> ItemWorktree
        StepDeleteBranch -> ItemBranch
        StepMoveBase -> ItemBase


-- | What a pull request counts as in the verdict, with no payload.
data VerdictKind
    = -- | Done.
      VerdictDone
    | -- | Planned, under @--dry-run@.
      VerdictPlanned
    | -- | Kept by a proof.
      VerdictKept
    | -- | A write git declined.
      VerdictDeclined
    | -- | Done or planned, its base left as it is (diverged, held by a
      -- tracked change, or not on the remote).
      VerdictBaseLeft
    | -- | Stopped before its local writes: an earlier pull request of the
      -- run moved a fact they rest on.
      VerdictMoved
    deriving stock (Eq, Show, Bounded, Enum)


-- | A pull request's verdict kind, the first that fits: a write git
-- declined; stopped by a moved fact; kept by a proof; a base that cannot
-- move; done; planned.
verdictKindOf :: PullFinishEntry -> VerdictKind
verdictKindOf entry = case entry.outcome of
    OutcomeDeclined _ -> VerdictDeclined
    OutcomeKeptBaseDeclined _ -> VerdictDeclined
    OutcomeMoved _ -> VerdictMoved
    OutcomeKept _ -> VerdictKept
    OutcomeDone
        | baseMoveFails entry.baseMove -> VerdictBaseLeft
        | otherwise -> VerdictDone
    OutcomePlanned
        | baseMoveFails entry.baseMove -> VerdictBaseLeft
        | otherwise -> VerdictPlanned


-- | Where a pull request's scratch files are copied: 'finishedSegment'
-- then the number, under the state dir of the main checkout (its key the
-- main checkout's root, 'stateDirectoryUnder'), the profile's state root
-- the first argument and the main checkout's root the second. From
-- @\/s@, @\/w@ and pull request 7 it is @\/s\/-w\/finished\/7@.
copiesDirectory :: FilePath -> FilePath -> PullNumber -> FilePath
copiesDirectory stateRoot mainRoot number =
    stateDirectoryUnder stateRoot mainRoot </> finishedSegment </> show number.unPullNumber


-- | The dir under a checkout's state dir that holds the copies:
-- @finished@.
finishedSegment :: FilePath
finishedSegment = "finished"
