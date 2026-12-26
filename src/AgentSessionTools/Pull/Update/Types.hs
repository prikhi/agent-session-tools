{- | The @pr update@ types: the report ('PullUpdateReport', one
'PullUpdated' per pull request with its 'UpdateOutcome'), what the base
gained that a show prints and saves ('BaseGained': the commits @HEAD@
lacks, the files the base changed, the rule files and the definitions
among them), why a run refused before any write ('UpdateRefusal', one
'RefusedPull' per refusal) and why it stopped ('PullUpdateError': a
read before any write, or a read after one, which names the writes
made, 'UpdateWrite'), each with its exit function beside it, and the
bound the text form of what the base gained is cut at ('gainedShown').
The stop lines are "AgentSessionTools.Render.Stop.Pull"'s, the text
"AgentSessionTools.Pull.Render"'s.
-}
module AgentSessionTools.Pull.Update.Types
    ( -- * The report
      PullUpdateReport (..)
    , pullUpdateExit
    , PullUpdated (..)
    , UpdateOutcome (..)
    , UpdatedData (..)
    , ShownData (..)
    , ConflictData (..)
    , DeclinedMergeData (..)
    , MergeLeft (..)
    , PushRefusedData (..)
    , NoMergeBaseData (..)

      -- * What the base gained
    , BaseGained (..)
    , GainedFile (..)
    , ChangedSides (..)
    , RuleFiles (..)
    , Definitions (..)
    , DefinitionLine (..)
    , DefinitionChange (..)
    , gainedShown

      -- * The refusals
    , RefusedPull (..)
    , UpdateRefusal (..)
    , WorktreeChangedData (..)
    , WorktreeBusyData (..)
    , pullUpdateRefusalExit

      -- * The errors
    , PullUpdateError (..)
    , UpdateFailure (..)
    , AfterWritesData (..)
    , UpdateWrite (..)
    , MergeRanData (..)
    , pullUpdateErrorExit
    ) where

import Data.Aeson (FromJSON, ToJSON)
import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)
import GHC.Generics (Generic)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Git (GitDeclinedData, GitFailure, InProgress, RangeCommit, StatusRow, gitFailureExit)
import AgentSessionTools.GitHub.Failure (ApiFailure, apiFailureExit)
import AgentSessionTools.GitHub.Pull (PullState)
import AgentSessionTools.GitHub.Types (Branch, MergeStateStatus, PullNumber, Sha)
import AgentSessionTools.Pull.Types (currentBodyShown)
import AgentSessionTools.State (StateFailure)


-- | What @pr update@ did: one entry per pull request, in number order;
-- none when no number was given and the signed-in user has no open pull
-- request here.
newtype PullUpdateReport = PullUpdateReport {pulls :: [PullUpdated]}
    deriving stock (Eq, Show, Generic)


instance ToJSON PullUpdateReport


-- | The subject failed when any pull request's merge stopped (a
-- conflict, a merge git declined), its push was refused, or it has no
-- merge base here; else done, whatever else the entries hold.
pullUpdateExit :: PullUpdateReport -> Exit
pullUpdateExit report
    | any (failed . (.outcome)) report.pulls = SubjectFailed
    | otherwise = Done
  where
    failed = \case
        Updated _ -> False
        UpToDate _ -> False
        Skipped _ -> False
        Shown _ -> False
        Conflicted _ -> True
        MergeDeclined _ -> True
        PushRefused _ -> True
        NoMergeBaseHere _ -> True


-- | One pull request's outcome.
data PullUpdated = PullUpdated
    { number :: PullNumber
    -- ^ The pull request's number.
    , outcome :: UpdateOutcome
    -- ^ What the run did with it.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PullUpdated


-- | What the run did with one pull request.
data UpdateOutcome
    = -- | The branch was pushed: the new head and the merges made before
      -- the push.
      Updated UpdatedData
    | -- | @HEAD@ holds both remote tips and is the remote branch's tip:
      -- nothing to merge or push here; GitHub's merge state, as read, has
      -- not caught up.
      UpToDate MergeStateStatus
    | -- | The merge state is neither @BEHIND@ nor @DIRTY@: left untouched,
      -- the state read.
      Skipped MergeStateStatus
    | -- | What the base gained was shown and saved with the two tips;
      -- nothing merged.
      Shown ShownData
    | -- | A merge stopped on conflicts, left in progress, nothing pushed.
      Conflicted ConflictData
    | -- | git declined a merge otherwise (a hook, an untracked file it
      -- would overwrite), nothing pushed.
      MergeDeclined DeclinedMergeData
    | -- | git or the remote refused the push; the merges stay local.
      PushRefused PushRefusedData
    | -- | @HEAD@ shares no history with the base's tip here.
      NoMergeBaseHere NoMergeBaseData
    deriving stock (Eq, Show, Generic)


instance ToJSON UpdateOutcome


-- | A branch pushed after its merges.
data UpdatedData = UpdatedData
    { head :: Sha
    -- ^ The head pushed, @HEAD@ after the merges.
    , merged :: [Branch]
    -- ^ The remote branches merged into @HEAD@ before the push, in order
    -- (each @origin/\<branch\>@); none when a merge made before is pushed.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON UpdatedData


-- | What a show printed.
data ShownData = ShownData
    { base :: Branch
    -- ^ The base branch, read as @origin/\<base\>@.
    , headBranch :: Branch
    -- ^ The head branch, read as @origin/\<head\>@.
    , gained :: BaseGained
    -- ^ What the base gained, whole.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ShownData


-- | A merge that stopped on conflicts.
data ConflictData = ConflictData
    { stopped :: Branch
    -- ^ The remote branch whose merge stopped.
    , merged :: [Branch]
    -- ^ The remote branches merged before it.
    , unmerged :: NonEmpty FilePath
    -- ^ The paths the status rows mark unmerged, from the worktree's root.
    , worktree :: FilePath
    -- ^ The worktree the merge is in progress in.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ConflictData


-- | A merge git declined, with no unmerged path.
data DeclinedMergeData = DeclinedMergeData
    { stopped :: Branch
    -- ^ The remote branch whose merge git declined.
    , merged :: [Branch]
    -- ^ The remote branches merged before it.
    , output :: GitDeclinedData
    -- ^ git's exit and output.
    , left :: MergeLeft
    -- ^ Whether git left the merge in progress.
    , worktree :: FilePath
    -- ^ The worktree the merge ran in.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON DeclinedMergeData


-- | Whether a declined merge left @MERGE_HEAD@ behind.
data MergeLeft
    = -- | A merge is in progress: @git merge --abort@ ends it.
      MergeLeftInProgress
    | -- | No merge is in progress.
      NoMergeLeft
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON MergeLeft


-- | A push git or the remote refused.
data PushRefusedData = PushRefusedData
    { branch :: Branch
    -- ^ The head branch whose push was refused.
    , merged :: [Branch]
    -- ^ The remote branches merged before it, which stay local.
    , output :: GitDeclinedData
    -- ^ git's exit and output.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PushRefusedData


-- | A worktree whose @HEAD@ shares no history with the base's tip.
data NoMergeBaseData = NoMergeBaseData
    { base :: Branch
    -- ^ The base branch, read as @origin/\<base\>@.
    , worktree :: FilePath
    -- ^ The worktree, where the fetch that mends a shallow clone runs.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON NoMergeBaseData


-- | What the base gained since the merge base, as a show prints it and
-- the state file keeps it.
data BaseGained = BaseGained
    { remoteCommits :: [RangeCommit]
    -- ^ The remote head branch's commits @HEAD@ lacks, newest first
    -- (first parent), which merge first.
    , baseCommits :: [RangeCommit]
    -- ^ The base's commits @HEAD@ lacks, newest first (first parent).
    , files :: [GainedFile]
    -- ^ Every file the base changed since the merge base, in git's order.
    , ruleFiles :: RuleFiles
    -- ^ Which of those files a rule path names.
    , definitions :: Definitions
    -- ^ The definitions the base added or changed.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON BaseGained


instance FromJSON BaseGained


-- | A file the base changed.
data GainedFile = GainedFile
    { path :: FilePath
    -- ^ From the checkout root, raw.
    , sides :: ChangedSides
    -- ^ Whether the branch changed it too.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON GainedFile


instance FromJSON GainedFile


-- | Which sides changed a file since the merge base.
data ChangedSides
    = -- | The base alone.
      BaseAlone
    | -- | The base and the branch both.
      BothSides
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON ChangedSides


instance FromJSON ChangedSides


-- | The rule files among the files the base changed.
data RuleFiles
    = -- | The profile has no @rule-paths@: the check did not run.
      RulePathsUnset
    | -- | The files a rule path names, in the files' order.
      RuleFilesNamed [FilePath]
    deriving stock (Eq, Show, Generic)


instance ToJSON RuleFiles


instance FromJSON RuleFiles


-- | The definitions the base added or changed.
data Definitions
    = -- | The profile has no @definitions@: the check did not run.
      DefinitionsUnset
    | -- | The definition lines found, by path, then line.
      DefinitionsFound [DefinitionLine]
    deriving stock (Eq, Show, Generic)


instance ToJSON Definitions


instance FromJSON Definitions


-- | A line of the base's tip that a definition pattern matches.
data DefinitionLine = DefinitionLine
    { path :: FilePath
    -- ^ The file, from the checkout root.
    , lineNumber :: Int
    -- ^ The line's number in the base's tip, counted from 1.
    , text :: Text
    -- ^ The line.
    , change :: DefinitionChange
    -- ^ How the base changed it.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON DefinitionLine


instance FromJSON DefinitionLine


-- | How the base changed a definition.
data DefinitionChange
    = -- | The base added the line.
      DefinitionAdded
    | -- | The line is the nearest one at or above a hunk the base
      -- changed: a definition whose body changed.
      DefinitionBodyChanged
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON DefinitionChange


instance FromJSON DefinitionChange


-- | The most characters of the shows' blocks the text form prints,
-- counted over the lines as printed: 'currentBodyShown', for the same
-- bound (the harness keeps an output past about 30 KB in a file and
-- hands the agent a short preview in its place); the whole is in each
-- state file and under @--json@.
gainedShown :: Int
gainedShown = currentBodyShown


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


-- | Why @pr update@ stopped: a read that failed before any write of the
-- run, or one that failed after one, the writes made named.
data PullUpdateError
    = -- | A read failed, nothing written (a fetch git refused among them).
      UpdateFailedBeforeWrites UpdateFailure
    | -- | A read or a state file failed after a write of the run.
      UpdateFailedAfterWrites AfterWritesData
    deriving stock (Eq, Show)


-- | Why a read of the run failed.
data UpdateFailure
    = -- | GitHub could not be read: the listing or a pull request.
      UpdateGitHubUnread ApiFailure
    | -- | git gave no answer, or refused the fetch.
      UpdateGitFailed GitFailure
    | -- | A state file could not be read or written.
      UpdateStateUnusable StateFailure
    deriving stock (Eq, Show)


-- | A failure after writes, and the writes made so far, in order.
data AfterWritesData = AfterWritesData
    { failure :: UpdateFailure
    -- ^ What failed.
    , writes :: NonEmpty UpdateWrite
    -- ^ Every write the run made before it, the fetch first.
    }
    deriving stock (Eq, Show)


-- | A write of the run.
data UpdateWrite
    = -- | The fetch of these branches into their remote-tracking refs.
      FetchRan (NonEmpty Branch)
    | -- | A merge git ran in a pull request's worktree, taken or not.
      MergeRan MergeRanData
    | -- | A push git ran for a pull request, taken or refused.
      PushRan PullNumber
    | -- | A pull request's state file saved after its show.
      ShowSaved PullNumber
    deriving stock (Eq, Show)


-- | A merge that ran.
data MergeRanData = MergeRanData
    { number :: PullNumber
    -- ^ The pull request whose worktree it ran in.
    , branch :: Branch
    -- ^ The remote branch merged, @origin/\<branch\>@.
    }
    deriving stock (Eq, Show)


-- | A read before any write exits as the read's own failure does: a
-- GitHub read through 'apiFailureExit' (a number GitHub does not have is
-- the caller's to fix), a git read or a refused fetch through
-- 'gitFailureExit', a state file unreachable; any failure after a write
-- is 'ReadBackDiffers': written, and not read back.
pullUpdateErrorExit :: PullUpdateError -> Exit
pullUpdateErrorExit = \case
    UpdateFailedBeforeWrites failure -> case failure of
        UpdateGitHubUnread unread -> apiFailureExit unread
        UpdateGitFailed git -> gitFailureExit git
        UpdateStateUnusable _ -> Unreachable
    UpdateFailedAfterWrites _ -> ReadBackDiffers
