{- | The @pr finish@ proofs and the base's move: the merge proof
('MergeProof', why it could not be read 'MergeUnreadable'), the branch
proof ('BranchProof', a branch ahead 'BranchAheadData'), the base's move
('BaseMove', with its fast-forward 'BaseFastForwardData' and its
divergence 'BaseDivergedData') and whether a move fails the run
('baseMoveFails'). Split by topic from
"AgentSessionTools.Pull.Finish.Types", which re-exports it; the
decisions that make them are "AgentSessionTools.Pull.Internal.Finish"'s.
-}
module AgentSessionTools.Pull.Finish.Proof
    ( MergeProof (..)
    , MergeUnreadable (..)
    , BranchProof (..)
    , BranchAheadData (..)
    , BaseMove (..)
    , BaseFastForwardData (..)
    , BaseDivergedData (..)
    , baseMoveFails
    ) where

import Data.Aeson (ToJSON)
import GHC.Generics (Generic)

import AgentSessionTools.Git (RangeCommit)
import AgentSessionTools.GitHub.Types (Branch, Sha)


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
-- the pull request's head commit. A branch the pull request carried is
-- one whose tip is that head commit or an ancestor of it.
data BranchProof
    = -- | No local branch has the head's name.
      NoLocalBranch
    | -- | Carried: its tip, which is the head commit or an ancestor of it.
      BranchCarried Sha
    | -- | It holds commits the pull request's head lacks.
      BranchAhead BranchAheadData
    | -- | The head commit is not in this clone after the fetch, so the
      -- proof could not be read.
      BranchUnreadable Sha
    deriving stock (Eq, Show, Generic)


instance ToJSON BranchProof


-- | A local branch ahead of the pull request's head.
data BranchAheadData = BranchAheadData
    { tip :: Sha
    -- ^ The branch's tip.
    , commits :: [RangeCommit]
    -- ^ Every commit of its tip the head commit lacks, newest first.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON BranchAheadData


-- | How the local base moves to @origin/\<base\>@.
data BaseMove
    = -- | Fast-forward.
      BaseFastForward BaseFastForwardData
    | -- | Already at @origin/\<base\>@'s tip.
      BaseUnchanged Sha
    | -- | No local base; when the main checkout holds the head, its switch
      -- makes one at @origin/\<base\>@, else none is made.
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
    -- @git merge --ff-only@ runs: the main checkout only once its switch
    -- is made; 'Nothing' when no worktree has it then, so its ref moves
    -- while it still points at the tip read.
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


-- | Whether a base's move leaves the base as it is for a reason that
-- fails the run: diverged, held by a tracked change, or not on the
-- remote.
baseMoveFails :: BaseMove -> Bool
baseMoveFails = \case
    BaseFastForward _ -> False
    BaseUnchanged _ -> False
    NoLocalBase -> False
    BaseDiverged _ -> True
    BaseHeldByChange _ -> True
    BaseNotOnRemote -> True
