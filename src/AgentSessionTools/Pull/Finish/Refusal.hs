{- | Why @pr finish@ refused before any write ('RefusedFinish', one per
refusal, its 'FinishRefusal') and why it stopped ('PullFinishError': the
failure, every write made before it and the @cd@ line), each with its
exit function beside it. Re-exported by
"AgentSessionTools.Pull.Finish.Types"; the stop lines are
"AgentSessionTools.Render.Stop.PullFinish"'s.
-}
module AgentSessionTools.Pull.Finish.Refusal
    ( RefusedFinish (..)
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
    , PullFinishError (..)
    , FinishFailure (..)
    , TickWriteData (..)
    , FinishWrite (..)
    , removedIn
    , pullFinishErrorExit
    ) where

import Data.List.NonEmpty (NonEmpty)
import Data.Maybe (mapMaybe)
import Data.Text (Text)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure, PathKind)
import AgentSessionTools.Git (GitFailure, StatusRow, gitFailureExit)
import AgentSessionTools.Git.Worktree (GitWorktreeFailure, gitWorktreeFailureExit)
import AgentSessionTools.GitHub.Failure (ApiFailure, WriteFailureClass (..), apiFailureExit, writeFailureClass)
import AgentSessionTools.GitHub.Issue (IssueNumber)
import AgentSessionTools.GitHub.Types (Branch, PullNumber)


-- | One refusal, for one pull request.
data RefusedFinish = RefusedFinish
    { number :: PullNumber
    -- ^ The pull request's number.
    , refusal :: FinishRefusal
    -- ^ Why it was refused.
    }
    deriving stock (Eq, Show)


-- | Why @pr finish@ refused a pull request before any write; every
-- refusal of a run is returned at once, by pull request in number order,
-- in this order within one.
data FinishRefusal
    = -- | It is still open.
      PullStillOpen
    | -- | It was closed without merging.
      PullClosedUnmerged
    | -- | Its head is in another repository: the branch.
      HeadInOtherRepository Branch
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
      BaseInLinkedWorktree BaseElsewhereData
    | -- | A @Ticks:@ line's words open no box of the issue.
      TickMatchesNone TickWordsData
    | -- | A @Ticks:@ line's words open several boxes of the issue.
      TickMatchesSeveral TickSeveralData
    | -- | The box is ticked already, and its line does not end with this
      -- pull request's number.
      TickTakenElsewhere TickElsewhereData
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
    -- ^ Whether the profile in use has scratch patterns at all.
    }
    deriving stock (Eq, Show)


-- | Whether the profile in use names scratch files.
data ScratchSetting
    = -- | It has scratch patterns, none of which names the file.
      PatternsInUse
    | -- | It has no @[scratch]@ pattern, so no file is a scratch file.
      NoPatternInUse
    deriving stock (Eq, Show, Bounded, Enum)


-- | A scratch-named path of another kind.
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
data BaseElsewhereData = BaseElsewhereData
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


-- | A @Ticks:@ line whose words open several boxes.
data TickSeveralData = TickSeveralData
    { issue :: IssueNumber
    -- ^ The issue named.
    , words :: Text
    -- ^ The opening words, as written.
    , lineNumbers :: [Int]
    -- ^ The boxes' lines, from 1.
    }
    deriving stock (Eq, Show)


-- | A box ticked already, by another.
data TickElsewhereData = TickElsewhereData
    { issue :: IssueNumber
    -- ^ The issue.
    , lineNumber :: Int
    -- ^ The box's line, from 1.
    , line :: Text
    -- ^ The line as read.
    }
    deriving stock (Eq, Show)


-- | Every refusal exits 'Refused'.
pullFinishRefusalExit :: NonEmpty RefusedFinish -> Exit
pullFinishRefusalExit _ = Refused


-- | Why @pr finish@ stopped: what failed, every write made before it,
-- and the @cd@ line when a removal took the tool's working directory.
data PullFinishError = PullFinishError
    { failure :: FinishFailure
    -- ^ What failed.
    , writes :: [FinishWrite]
    -- ^ Every write made before it, in order; none when it failed before
    -- any write.
    , cd :: Maybe FilePath
    -- ^ The main checkout's root when a removal made took the tool's
    -- working directory.
    }
    deriving stock (Eq, Show)


-- | Why a read or a write of the run failed.
data FinishFailure
    = -- | GitHub could not be read: a pull request or an issue.
      FinishGitHubUnread ApiFailure
    | -- | An issue's body could not be replaced.
      FinishTickWriteFailed TickWriteData
    | -- | An issue read back after its replace lacks a tick.
      FinishTickReadBack IssueNumber
    | -- | git gave no answer to a read.
      FinishGitFailed GitFailure
    | -- | git gave no answer to a close-out's read or write, or refused
      -- the fetch.
      FinishWorktreeGitFailed GitWorktreeFailure
    | -- | A scratch file could not be copied or removed.
      FinishFileFailed FileFailure
    | -- | A scratch file is still there after its removal: its path.
      FinishFileStayed FilePath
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
data FinishWrite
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
removedIn :: [FinishWrite] -> [FilePath]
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
-- 'apiFailureExit'; the first issue write by its 'writeFailureClass', one
-- GitHub refused 'Refused' as a pre-check's refusal is, since nothing was
-- written, else through 'apiFailureExit'; a read-back that differs
-- 'ReadBackDiffers'; git through its failure's exit; a file 'Unreachable',
-- and a file still there 'ReadBackDiffers'.
pullFinishErrorExit :: PullFinishError -> Exit
pullFinishErrorExit stopped
    | not (null stopped.writes) = ReadBackDiffers
    | otherwise = case stopped.failure of
        FinishGitHubUnread failure -> apiFailureExit failure
        FinishTickWriteFailed written -> case writeFailureClass written.failure of
            WriteRefused -> Refused
            WriteNotTaken -> apiFailureExit written.failure
            WriteUnanswered -> apiFailureExit written.failure
        FinishTickReadBack _ -> ReadBackDiffers
        FinishGitFailed failure -> gitFailureExit failure
        FinishWorktreeGitFailed failure -> gitWorktreeFailureExit failure
        FinishFileFailed _ -> Unreachable
        FinishFileStayed _ -> ReadBackDiffers
