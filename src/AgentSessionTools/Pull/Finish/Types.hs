{- | The @pr finish@ types: what a run takes ('PullFinishInput'); its
report ('PullFinishReport': one 'PullClosing' per pull request, with its
two proofs ('MergeProof', 'BranchProof'), its worktree's step, its
scratch files' copies, its ignored entries, the base's move
('BaseMove'), whether GitHub kept the head branch and its outcome
('ClosingOutcome'); the ticks of each issue a @Ticks:@ line names
("AgentSessionTools.Pull.Finish.Tick", re-exported here); each issue a
body names after @Part of@ that no @Ticks:@ line names; and the @cd@
line); why it refused before any write and why it stopped
("AgentSessionTools.Pull.Finish.Refusal", re-exported here); the
copies' dir ('copiesDirectory'); each exit function beside its type. The run is
"AgentSessionTools.Pull.Finish", its decisions
"AgentSessionTools.Pull.Internal.Finish" and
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
    , PullClosing (..)
    , MergeProof (..)
    , MergeUnreadable (..)
    , BranchProof (..)
    , BranchAheadData (..)
    , WorktreeStep (..)
    , ScratchCopy (..)
    , BaseMove (..)
    , BaseFastForwardData (..)
    , BaseDivergedData (..)
    , RemoteHead (..)
    , ClosingOutcome (..)
    , KeptBy (..)
    , ClosingStep (..)
    , StepDeclinedData (..)
    , IssueTicks (..)
    , TicksWrite (..)
    , Tick (..)
    , TickState (..)
    , tickedLine
    , UnnamedIssue (..)
    , copiesDirectory

      -- * The refusals
    , RefusedFinish (..)
    , FinishRefusal (..)
    , WorktreeRowData (..)
    , UntrackedData (..)
    , ScratchSetting (..)
    , ScratchKindData (..)
    , WorktreePathData (..)
    , BaseElsewhereData (..)
    , TickWordsData (..)
    , TickSeveralData (..)
    , TickElsewhereData (..)
    , pullFinishRefusalExit

      -- * The errors
    , PullFinishError (..)
    , FinishFailure (..)
    , TickWriteData (..)
    , FinishWrite (..)
    , removedIn
    , pullFinishErrorExit
    ) where

import Data.Aeson (ToJSON)
import Data.List.NonEmpty (NonEmpty)
import GHC.Generics (Generic)
import System.FilePath ((</>))

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Git (GitDeclinedData, RangeCommit)
import AgentSessionTools.GitHub.Types (Branch, PullNumber (unPullNumber), Repository, Sha)
import AgentSessionTools.GitHub.Write (WriteMode)
import AgentSessionTools.Pull.Finish.Refusal
    ( BaseElsewhereData (..)
    , FinishFailure (..)
    , FinishRefusal (..)
    , FinishWrite (..)
    , PullFinishError (..)
    , RefusedFinish (..)
    , ScratchKindData (..)
    , ScratchSetting (..)
    , TickElsewhereData (..)
    , TickSeveralData (..)
    , TickWordsData (..)
    , TickWriteData (..)
    , UntrackedData (..)
    , WorktreePathData (..)
    , WorktreeRowData (..)
    , pullFinishErrorExit
    , pullFinishRefusalExit
    , removedIn
    )
import AgentSessionTools.Pull.Finish.Tick
    ( IssueTicks (..)
    , Tick (..)
    , TickState (..)
    , TicksWrite (..)
    , UnnamedIssue (..)
    , tickedLine
    )
import AgentSessionTools.ScratchFiles (ScratchPattern)
import AgentSessionTools.State (checkoutKey)


-- | What @pr finish@ reads, writes and keeps.
data PullFinishInput = PullFinishInput
    { repository :: Repository
    -- ^ The repository the profile in use names.
    , root :: FilePath
    -- ^ The checkout root the wiring located, from which the worktrees
    -- are listed; every git call after the list runs in the main
    -- checkout it names.
    , directory :: FilePath
    -- ^ The tool's own working directory, which the @cd@ line reads.
    , numbers :: NonEmpty PullNumber
    -- ^ The pull requests, each closed out once in number order whatever
    -- the order or the repeats given.
    , scratch :: [ScratchPattern]
    -- ^ The profile in use's scratch patterns: the untracked files a
    -- removal may take, each copied aside first.
    , stateRoot :: FilePath
    -- ^ The profile's state root, under which each checkout's state dir
    -- lies by its key ('copiesDirectory').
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
    -- ^ The main checkout's root, where every git call after the list ran.
    , pulls :: [PullClosing]
    -- ^ One entry per pull request, in number order.
    , issueTicks :: [IssueTicks]
    -- ^ One entry per issue a @Ticks:@ line names, in number order.
    , unnamed :: [UnnamedIssue]
    -- ^ Each issue a body names after @Part of@ that no @Ticks:@ line of
    -- that body names.
    , cd :: Maybe FilePath
    -- ^ The main checkout's root when the tool's working directory was in
    -- a worktree the run removed: the directory to change to.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PullFinishReport


-- | The subject failed when any pull request was kept by a proof or had
-- a write git declined, or its base's move is diverged, held by a
-- tracked change or has no remote base; else done, an unnamed issue's
-- warning among it. Under @--dry-run@ the same, from the plan.
pullFinishExit :: PullFinishReport -> Exit
pullFinishExit report
    | any failed report.pulls = SubjectFailed
    | otherwise = Done
  where
    failed closing = outcomeFails closing.outcome || moveFails closing.baseMove
    outcomeFails = \case
        ClosingPlanned -> False
        ClosingDone -> False
        ClosingKept _ -> True
        ClosingDeclined _ -> True
    moveFails = \case
        BaseFastForward _ -> False
        BaseUnchanged _ -> False
        NoLocalBase -> False
        BaseDiverged _ -> True
        BaseHeldByChange _ -> True
        BaseNotOnRemote -> True


-- | One pull request's close-out: its plan and what came of it.
data PullClosing = PullClosing
    { number :: PullNumber
    -- ^ Its number.
    , base :: Branch
    -- ^ Its base.
    , head :: Branch
    -- ^ Its head branch.
    , mergeProof :: MergeProof
    -- ^ Whether the commit GitHub put on the base is on @origin/\<base\>@.
    , branchProof :: BranchProof
    -- ^ Whether the local branch holds nothing the pull request did not
    -- carry.
    , worktree :: WorktreeStep
    -- ^ The worktree holding the head: removed, switched, or none.
    , copies :: [ScratchCopy]
    -- ^ Each scratch file of a linked worktree and where it is copied.
    , copiesDir :: Maybe FilePath
    -- ^ The dir the copies go to, when there are any.
    , ignored :: [FilePath]
    -- ^ Each ignored entry the removal takes, from the worktree's root.
    , baseMove :: BaseMove
    -- ^ How the local base moves.
    , remoteHead :: RemoteHead
    -- ^ Whether @origin/\<head\>@ is still there after the prune.
    , outcome :: ClosingOutcome
    -- ^ Planned, done, kept by a proof, or a write git declined.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PullClosing


-- | The merge proof: the commit GitHub put on the base (@merge_commit_sha@)
-- read against @origin/\<base\>@ after the fetch.
data MergeProof
    = -- | The commit is @origin/\<base\>@'s tip or one of its ancestors.
      MergeOnBase Sha
    | -- | The commit is here and not on @origin/\<base\>@.
      MergeNotOnBase Sha
    | -- | The proof could not be read here.
      MergeUnreadableHere MergeUnreadable
    deriving stock (Eq, Show, Generic)


instance ToJSON MergeProof


-- | Why the merge proof could not be read.
data MergeUnreadable
    = -- | The commit is not in this clone after the fetch.
      MergeCommitAbsent Sha
    | -- | @origin/\<base\>@ is not there: the remote has no such base.
      NoRemoteBase Branch
    deriving stock (Eq, Show, Generic)


instance ToJSON MergeUnreadable


-- | The branch proof: the local branch named like the head read against
-- the head commit the pull request carried.
data BranchProof
    = -- | No local branch has the head's name.
      NoLocalBranch
    | -- | Its tip, the head commit or one of its ancestors.
      BranchCarried Sha
    | -- | It holds commits the pull request did not carry.
      BranchAhead BranchAheadData
    | -- | The head commit is not in this clone after the fetch, so the
      -- proof could not be read.
      BranchUnreadable Sha
    deriving stock (Eq, Show, Generic)


instance ToJSON BranchProof


-- | A local branch ahead of what the pull request carried.
data BranchAheadData = BranchAheadData
    { tip :: Sha
    -- ^ The branch's tip.
    , commits :: [RangeCommit]
    -- ^ The commits on its first-parent line the head commit lacks,
    -- newest first.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON BranchAheadData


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


-- | A scratch file copied aside before its worktree's removal.
data ScratchCopy = ScratchCopy
    { path :: FilePath
    -- ^ The file, absolute.
    , copy :: FilePath
    -- ^ Where its copy lands, absolute ('copiesDirectory').
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ScratchCopy


-- | How the local base moves to @origin/\<base\>@.
data BaseMove
    = -- | Fast-forward.
      BaseFastForward BaseFastForwardData
    | -- | Already at @origin/\<base\>@'s tip.
      BaseUnchanged Sha
    | -- | No local base (the main checkout's switch makes one at
      -- @origin/\<base\>@).
      NoLocalBase
    | -- | It has commits @origin/\<base\>@ lacks; left as it is.
      BaseDiverged BaseDivergedData
    | -- | The worktree holding it, at the path, has a tracked change;
      -- left as it is.
      BaseHeldByChange FilePath
    | -- | @origin/\<base\>@ is not there: the remote has no such base.
      BaseNotOnRemote
    deriving stock (Eq, Show, Generic)


instance ToJSON BaseMove


-- | A fast-forward of the base.
data BaseFastForwardData = BaseFastForwardData
    { from :: Sha
    -- ^ The base's tip read.
    , to :: Sha
    -- ^ @origin/\<base\>@'s tip.
    , holder :: Maybe FilePath
    -- ^ The worktree that has the base checked out when it moves, where
    -- @git merge --ff-only@ runs; 'Nothing' moves the ref from the tip
    -- read.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON BaseFastForwardData


-- | A base with commits @origin/\<base\>@ lacks.
data BaseDivergedData = BaseDivergedData
    { local :: Sha
    -- ^ The base's tip.
    , remote :: Sha
    -- ^ @origin/\<base\>@'s tip.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON BaseDivergedData


-- | Whether GitHub still has the head branch after the prune.
data RemoteHead
    = -- | @origin/\<head\>@ was pruned or never fetched: GitHub deleted it.
      HeadGone
    | -- | GitHub kept the branch; the tool never deletes it.
      HeadKeptOnRemote
    deriving stock (Eq, Show, Generic)


instance ToJSON RemoteHead


-- | What came of a pull request's close-out.
data ClosingOutcome
    = -- | Under @--dry-run@: every proof passed and nothing was written.
      ClosingPlanned
    | -- | Every write made, or already made and skipped.
      ClosingDone
    | -- | A proof failed or could not be read: for the merge proof
      -- nothing local was written; for the branch proof the worktree and
      -- the branch were kept, the base moved and the ticks made.
      ClosingKept KeptBy
    | -- | git declined a write, which ended this pull request there.
      ClosingDeclined StepDeclinedData
    deriving stock (Eq, Show, Generic)


instance ToJSON ClosingOutcome


-- | Which proof kept a pull request's local state.
data KeptBy
    = -- | The merge proof.
      KeptByMergeProof
    | -- | The branch proof.
      KeptByBranchProof
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON KeptBy


-- | A local write of the close-out.
data ClosingStep
    = -- | The linked worktree's removal.
      StepRemoveWorktree
    | -- | The main checkout's switch to the base.
      StepSwitch
    | -- | The local branch's deletion.
      StepDeleteBranch
    | -- | The base's move.
      StepMoveBase
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON ClosingStep


-- | A write git declined.
data StepDeclinedData = StepDeclinedData
    { step :: ClosingStep
    -- ^ Which write.
    , output :: GitDeclinedData
    -- ^ git's exit and output.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON StepDeclinedData


-- | Where a pull request's scratch files are copied: @finished/\<pr\>@
-- under the state dir of the main checkout (its key the main checkout's
-- root), the profile's state root first. From @\/s@, @\/w@ and pull
-- request 7 it is @\/s\/-w\/finished\/7@.
copiesDirectory :: FilePath -> FilePath -> PullNumber -> FilePath
copiesDirectory stateRoot mainRoot number =
    stateRoot </> checkoutKey mainRoot </> "finished" </> show number.unPullNumber
