{- | Why @pr finish@ refused before any write, and why it stopped.
Each refusal for its pull request ('PullFinishRefusedPull', its
'PullFinishRefusal'), the run's error ('PullFinishError': the
failure, every write made before it and the @cd@ line), each with its
exit function beside it, and the fact an earlier pull request of the run
moved that stopped a later one before its local writes ('MovedFact'). Re-exported by
"AgentSessionTools.Pull.Finish.Types"; the stop lines are
"AgentSessionTools.Render.Stop.PullFinish"'s.
-}
module AgentSessionTools.Pull.Finish.Refusal
    ( PullFinishRefusedPull (..)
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
import Data.Maybe (mapMaybe)
import Data.Text (Text)
import GHC.Generics (Generic)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure, PathKind)
import AgentSessionTools.Git (GitFailure, StatusRow, gitFailureExit)
import AgentSessionTools.Git.Worktree (GitWorktreeFailure, gitWorktreeFailureExit)
import AgentSessionTools.GitHub.Failure (ApiFailure, WriteFailureClass (..), apiFailureExit, writeFailureClass)
import AgentSessionTools.GitHub.Issue (IssueNumber)
import AgentSessionTools.GitHub.Types (Branch, PullNumber, Sha)


-- | A pull request with one of its refusals.
data PullFinishRefusedPull = PullFinishRefusedPull
    { number :: PullNumber
    -- ^ The pull request's number.
    , refusal :: PullFinishRefusal
    -- ^ Why it was refused.
    }
    deriving stock (Eq, Show)


-- | Why @pr finish@ refused a pull request before any write; every
-- refusal of a run is returned at once, by pull request in number order,
-- in this order within one.
data PullFinishRefusal
    = -- | It is still open.
      PullStillOpen
    | -- | It was closed without merging.
      PullClosedUnmerged
    | -- | Its head branch, named, is in a fork, another repository than
      -- its base's.
      HeadInOtherRepository Branch
    | -- | Its head's repository is gone from GitHub: the head branch.
      HeadRepositoryGone Branch
    | -- | The linked worktree holding it has a tracked change: one row.
      LinkedTrackedChange WorktreeRowData
    | -- | The linked worktree holding it has an untracked file no scratch
      -- pattern names.
      UnnamedUntracked UntrackedData
    | -- | A scratch pattern names a path there that is not a plain or an
      -- executable file.
      ScratchNotAFile ScratchKindData
    | -- | A submodule is checked out in the linked worktree.
      SubmoduleCheckedOut WorktreePathData
    | -- | The linked worktree is locked: its path.
      WorktreeLocked FilePath
    | -- | The main checkout holding it has a tracked change: one row.
      MainTrackedChange WorktreeRowData
    | -- | The main checkout holds it while a linked worktree has the base.
      BaseInLinkedWorktree BaseInLinkedData
    | -- | A @Ticks:@ line names an issue GitHub does not have.
      TickIssueAbsent TickWordsData
    | -- | No box's text of the issue starts with a @Ticks:@ line's words.
      TickMatchesNone TickWordsData
    | -- | Several boxes' text of the issue starts with a @Ticks:@ line's
      -- words.
      TickMatchesSeveral TickSeveralData
    | -- | The box is ticked already, and its line does not end with this
      -- pull request's number.
      TickTakenElsewhere TickOtherPullData
    | -- | An earlier pull request of the run ticks the same box.
      TickSharedInRun TickSharedData
    deriving stock (Eq, Show)


-- | A worktree's status row.
data WorktreeRowData = WorktreeRowData
    { worktree :: FilePath
    -- ^ The worktree's root.
    , row :: StatusRow
    -- ^ The row.
    }
    deriving stock (Eq, Show)


-- | An untracked file no scratch pattern names.
data UntrackedData = UntrackedData
    { worktree :: FilePath
    -- ^ The worktree's root.
    , path :: FilePath
    -- ^ The file, from the worktree's root.
    , setting :: ScratchSetting
    -- ^ Whether the profile in use names any scratch pattern.
    }
    deriving stock (Eq, Show)


-- | Whether the profile in use names scratch files.
data ScratchSetting
    = -- | It has scratch patterns, none of which names the file.
      PatternsInUse
    | -- | It names no scratch pattern (no @[scratch]@ table, or an empty
      -- list), so no file is a scratch file.
      NoPatternInUse
    deriving stock (Eq, Show, Bounded, Enum)


-- | A scratch-named path that is not a plain or an executable file.
data ScratchKindData = ScratchKindData
    { worktree :: FilePath
    -- ^ The worktree's root.
    , path :: FilePath
    -- ^ The path, from the worktree's root.
    , kind :: PathKind
    -- ^ What is there.
    }
    deriving stock (Eq, Show)


-- | A path in a worktree.
data WorktreePathData = WorktreePathData
    { worktree :: FilePath
    -- ^ The worktree's root.
    , path :: FilePath
    -- ^ The path, from the worktree's root.
    }
    deriving stock (Eq, Show)


-- | The base checked out in a linked worktree.
data BaseInLinkedData = BaseInLinkedData
    { base :: Branch
    -- ^ The base.
    , worktree :: FilePath
    -- ^ The linked worktree that has it.
    }
    deriving stock (Eq, Show)


-- | A @Ticks:@ line's issue and words.
data TickWordsData = TickWordsData
    { issue :: IssueNumber
    -- ^ The issue named.
    , words :: Text
    -- ^ The opening words, as written.
    }
    deriving stock (Eq, Show)


-- | A @Ticks:@ line whose words start several boxes' text.
data TickSeveralData = TickSeveralData
    { issue :: IssueNumber
    -- ^ The issue named.
    , words :: Text
    -- ^ The opening words, as written.
    , lineNumbers :: [Int]
    -- ^ The boxes' lines, from 1.
    }
    deriving stock (Eq, Show)


-- | A box ticked already, not by this pull request.
data TickOtherPullData = TickOtherPullData
    { issue :: IssueNumber
    -- ^ The issue.
    , lineNumber :: Int
    -- ^ The box's line, from 1.
    , line :: Text
    -- ^ The line as read.
    }
    deriving stock (Eq, Show)


-- | A box an earlier pull request of the run ticks too.
data TickSharedData = TickSharedData
    { issue :: IssueNumber
    -- ^ The issue.
    , lineNumber :: Int
    -- ^ The box's line, from 1.
    , line :: Text
    -- ^ The line as read.
    , earlier :: PullNumber
    -- ^ The earlier pull request of the run that ticks it.
    }
    deriving stock (Eq, Show)


-- | Every refusal exits 'Refused'.
pullFinishRefusalExit :: NonEmpty PullFinishRefusedPull -> Exit
pullFinishRefusalExit _ = Refused


-- | Why @pr finish@ stopped: what failed, every write made before it,
-- and the @cd@ line when a removal took the tool's working directory.
data PullFinishError = PullFinishError
    { failure :: PullFinishFailure
    -- ^ What failed.
    , writes :: [PullFinishWrite]
    -- ^ Every write made before it, in order; none when it failed before
    -- any write.
    , cd :: Maybe FilePath
    -- ^ The main checkout's root when a removal the run made took the
    -- tool's working directory.
    }
    deriving stock (Eq, Show)


-- | Why a read or a write of the run failed.
data PullFinishFailure
    = -- | GitHub could not be read: a pull request or an issue.
      PullFinishGitHubUnread ApiFailure
    | -- | An issue's body could not be replaced.
      PullFinishTickWriteFailed TickWriteData
    | -- | An issue read back after its replace lacks a tick; it always
      -- follows a write.
      PullFinishTickReadBack IssueNumber
    | -- | git gave no answer to a read of the @Git@ effect: whether one
      -- commit is an ancestor of another.
      PullFinishGitFailed GitFailure
    | -- | git gave no answer to a read of the close-out's git (the
      -- worktrees, a revision, a status, the gitlinks, the commits a
      -- branch is ahead by), to the fetch, or to a write.
      PullFinishWorktreeGitFailed GitWorktreeFailure
    | -- | A scratch file could not be read, copied or removed.
      PullFinishFileFailed FileFailure
    | -- | A scratch file is still there after its removal: its path; it
      -- always follows a write.
      PullFinishFileStayed FilePath
    deriving stock (Eq, Show)


-- | An issue write that failed.
data TickWriteData = TickWriteData
    { issue :: IssueNumber
    -- ^ The issue.
    , failure :: ApiFailure
    -- ^ How it failed.
    }
    deriving stock (Eq, Show)


-- | A write of the run.
data PullFinishWrite
    = -- | An issue's body replaced with its ticks.
      TicksWritten IssueNumber
    | -- | A scratch file copied: its copy.
      ScratchCopied FilePath
    | -- | A scratch file removed: its path.
      ScratchRemoved FilePath
    | -- | A linked worktree removed: its path.
      WorktreeRemoved FilePath
    | -- | The main checkout switched to the base.
      MainSwitched Branch
    | -- | A local branch deleted.
      BranchDeleted Branch
    | -- | The base moved to @origin/\<base\>@.
      BaseMoved Branch
    deriving stock (Eq, Show)


-- | The linked worktrees the writes removed, in order. From a removal of
-- @\/wt@ among other writes it is @[\/wt]@.
removedIn :: [PullFinishWrite] -> [FilePath]
removedIn = mapMaybe $ \case
    WorktreeRemoved path -> Just path
    TicksWritten _ -> Nothing
    ScratchCopied _ -> Nothing
    ScratchRemoved _ -> Nothing
    MainSwitched _ -> Nothing
    BranchDeleted _ -> Nothing
    BaseMoved _ -> Nothing


-- | A failure after a write is 'ReadBackDiffers': written, and not
-- finished, every write named. Before any write: a GitHub read through
-- 'apiFailureExit'; the first issue write by its 'writeFailureClass': one
-- GitHub refused is 'Refused', as a pre-check's refusal is, since nothing
-- was written; one not taken or not answered goes through
-- 'apiFailureExit'; git through its failure's exit; a file 'Unreachable'.
-- A read-back that differs and a file still there always follow a write,
-- and are listed for the sum's completeness.
pullFinishErrorExit :: PullFinishError -> Exit
pullFinishErrorExit stopped
    | not (null stopped.writes) = ReadBackDiffers
    | otherwise = case stopped.failure of
        PullFinishGitHubUnread failure -> apiFailureExit failure
        PullFinishTickWriteFailed written -> case writeFailureClass written.failure of
            WriteRefused -> Refused
            WriteNotTaken -> apiFailureExit written.failure
            WriteUnanswered -> apiFailureExit written.failure
        PullFinishTickReadBack _ -> ReadBackDiffers
        PullFinishGitFailed failure -> gitFailureExit failure
        PullFinishWorktreeGitFailed failure -> gitWorktreeFailureExit failure
        PullFinishFileFailed _ -> Unreachable
        PullFinishFileStayed _ -> ReadBackDiffers


-- | What an earlier pull request of the run moved after the plan read it,
-- which a pull request's local writes rest on and the read before them
-- cannot derive again.
data MovedFact
    = -- | The head branch is checked out somewhere the plan did not find
      -- it, or has left the worktree the plan found it in.
      MovedWorktree WorktreeMovedData
    | -- | The local branch named like the head is at another tip.
      MovedBranch TipMovedData
    deriving stock (Eq, Show, Generic)


instance ToJSON MovedFact


-- | Where the head branch was checked out at the plan, and where now.
data WorktreeMovedData = WorktreeMovedData
    { head :: Branch
    -- ^ The head branch.
    , planned :: Maybe FilePath
    -- ^ The worktree that had it checked out at the plan, if any.
    , now :: Maybe FilePath
    -- ^ The worktree that has it checked out now, if any.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON WorktreeMovedData


-- | A local branch's tip at the plan and now.
data TipMovedData = TipMovedData
    { branch :: Branch
    -- ^ The branch.
    , planned :: Sha
    -- ^ Its tip at the plan.
    , now :: Sha
    -- ^ Its tip now.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON TipMovedData
