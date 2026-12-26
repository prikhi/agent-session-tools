{- | Why @pr update@ refused before any write: one 'RefusedPull' per
refusal, its 'UpdateRefusal', and the exit every refusal takes
('pullUpdateRefusalExit'). Re-exported by
"AgentSessionTools.Pull.Update.Types"; the stop lines are
"AgentSessionTools.Render.Stop.PullUpdate"'s.
-}
module AgentSessionTools.Pull.Update.Refusal
    ( RefusedPull (..)
    , UpdateRefusal (..)
    , WorktreeChangedData (..)
    , WorktreeBusyData (..)
    , pullUpdateRefusalExit
    ) where

import Data.List.NonEmpty (NonEmpty)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Git (InProgress, StatusRow)
import AgentSessionTools.GitHub.Pull (PullState)
import AgentSessionTools.GitHub.Types (Branch, PullNumber)


-- | One refusal, for one pull request.
data RefusedPull = RefusedPull
    { number :: PullNumber
    -- ^ The pull request's number.
    , refusal :: UpdateRefusal
    -- ^ Why it was refused.
    }
    deriving stock (Eq, Show)


-- | Why @pr update@ refused a pull request before any write; every
-- refusal of a run is returned at once, by pull request in number order,
-- in this order within one.
data UpdateRefusal
    = -- | It is not open: closed or merged, the state read.
      PullNotOpen PullState
    | -- | Its head is in another repository (a fork's branch), which this
      -- checkout's @origin@ does not hold: the branch.
      ForkHead Branch
    | -- | No worktree of this repository has its head branch checked out:
      -- the branch.
      NoWorktree Branch
    | -- | Its worktree has a tracked change: the worktree and the rows.
      WorktreeChanged WorktreeChangedData
    | -- | A merge or a cherry-pick is in progress in its worktree.
      WorktreeBusy WorktreeBusyData
    deriving stock (Eq, Show)


-- | A worktree with tracked changes.
data WorktreeChangedData = WorktreeChangedData
    { worktree :: FilePath
    -- ^ The worktree's root.
    , rows :: NonEmpty StatusRow
    -- ^ Its status rows that are not untracked or ignored.
    }
    deriving stock (Eq, Show)


-- | A worktree with an operation in progress.
data WorktreeBusyData = WorktreeBusyData
    { worktree :: FilePath
    -- ^ The worktree's root.
    , inProgress :: InProgress
    -- ^ The merge or the cherry-pick.
    }
    deriving stock (Eq, Show)


-- | Every refusal exits 'Refused'.
pullUpdateRefusalExit :: NonEmpty RefusedPull -> Exit
pullUpdateRefusalExit _ = Refused
