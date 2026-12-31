{- | The @pr update@ types: the report ('PullUpdateReport', one
'PullUpdated' per pull request with its 'UpdateOutcome'), what the base
gained that a show prints and saves ("AgentSessionTools.Pull.Update.Gained",
re-exported here), a show before the cut ('ShowRead') and how much of
a show the text printed ('ShowPrinted'), why a run refused before any
write ("AgentSessionTools.Pull.Update.Refusal", re-exported here) and
why it stopped ('PullUpdateError': a read or a write that failed, with
the writes made before it, 'UpdateWrite', and, for a failed save, the
report with its unsaved shows, 'UnsavedReport'), each with its exit
function beside it. The stop lines
are "AgentSessionTools.Render.Stop.PullUpdate"'s, the text
"AgentSessionTools.Pull.Update.Render"'s.
-}
module AgentSessionTools.Pull.Update.Types
    ( -- * The report
      PullUpdateReport (..)
    , pullUpdateExit
    , PullUpdated (..)
    , UpdateOutcome (..)
    , UpdatedData (..)
    , ShownData (..)
    , ShowRead (..)
    , showReadOf
    , ShowPrinted (..)
    , ConflictData (..)
    , DeclinedMergeData (..)
    , MergeLeft (..)
    , PushRefusedData (..)
    , NoMergeBaseData (..)
    , WouldUpdateData (..)
    , CommitHeldData (..)
    , HeldCommit (..)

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
    , UnsavedReport (..)
    , UpdateFailure (..)
    , UpdateWrite (..)
    , usersWrite
    , MergeRanData (..)
    , pullUpdateErrorExit
    ) where

import Data.Aeson (ToJSON)
import Data.List.NonEmpty (NonEmpty)
import GHC.Generics (Generic)

import AgentSessionTools.Commit.Types (TermOnLine)
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Git (GitDeclinedData, GitFailure, gitFailureExit)
import AgentSessionTools.Git.Push (GitPushFailure, PushDeclinedData, PushRequest, gitPushFailureExit)
import AgentSessionTools.GitHub.Failure (ApiFailure, apiFailureExit)
import AgentSessionTools.GitHub.Types (Branch, MergeStateStatus, PullNumber, Sha)
import AgentSessionTools.GitHub.Write (WriteMode)
import AgentSessionTools.Pull.Update.Gained
    ( BaseGained (..)
    , ChangedSides (..)
    , DefinitionChange (..)
    , DefinitionLine (..)
    , Definitions (..)
    , GainedFile (..)
    , RuleFiles (..)
    , gainedShown
    )
import AgentSessionTools.Pull.Update.Refusal
    ( RefusedPull (..)
    , UpdateRefusal (..)
    , WorktreeBusyData (..)
    , WorktreeChangedData (..)
    , pullUpdateRefusalExit
    )
import AgentSessionTools.State (StateFailure)


-- | What @pr update@ did.
data PullUpdateReport = PullUpdateReport
    { mode :: WriteMode
    -- ^ Whether it merged and pushed, or reported under @--dry-run@.
    , pulls :: [PullUpdated]
    -- ^ One entry per pull request, in number order; none when no number
    -- was given and the logged-in user has no open pull request here.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PullUpdateReport


-- | The subject failed when any pull request's merge stopped (a
-- conflict, a merge git declined), a commit its push would send holds a
-- term, its push was refused, or it has no merge base here; else done,
-- whatever else the entries hold.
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
        WouldUpdate _ -> False
        Conflicted _ -> True
        MergeDeclined _ -> True
        CommitHeld _ -> True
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
    | -- | @HEAD@ holds both remote tips and is the remote branch's tip, as
      -- read or once the merges fast-forwarded it there: nothing to push
      -- here; GitHub's merge state, as read, has not caught up.
      UpToDate MergeStateStatus
    | -- | The merge state is neither @BEHIND@ nor @DIRTY@: left untouched,
      -- the state read.
      Skipped MergeStateStatus
    | -- | What the base gained was shown, and saved with the tips when the
      -- text printed its head part; nothing merged or pushed.
      Shown ShownData
    | -- | Under @--dry-run@: the merges and the push the run would make,
      -- none made.
      WouldUpdate WouldUpdateData
    | -- | A merge stopped on conflicts, left in progress, nothing pushed.
      Conflicted ConflictData
    | -- | git declined a merge otherwise (a hook, an untracked file it
      -- would overwrite), nothing pushed.
      MergeDeclined DeclinedMergeData
    | -- | A commit the push would send holds a private or attribution term
      -- in its message, nothing pushed.
      CommitHeld CommitHeldData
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
    -- (each @origin/\<branch\>@); none when @HEAD@ held both tips and its
    -- shown local commits alone were pushed.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON UpdatedData


-- | What a show read, and how much of it the text printed.
data ShownData = ShownData
    { base :: Branch
    -- ^ The base branch, read as @origin/\<base\>@.
    , headBranch :: Branch
    -- ^ The head branch, read as @origin/\<head\>@.
    , gained :: BaseGained
    -- ^ What the base gained, whole.
    , printed :: ShowPrinted
    -- ^ How much of it the text form prints, which decides whether it is
    -- saved.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ShownData


-- | What a show read, before the cut decides how much of it prints.
data ShowRead = ShowRead
    { base :: Branch
    -- ^ The base branch, read as @origin/\<base\>@.
    , headBranch :: Branch
    -- ^ The head branch, read as @origin/\<head\>@.
    , gained :: BaseGained
    -- ^ What the base gained, whole.
    }
    deriving stock (Eq, Show)


-- | What a show read, less how much of it printed. From a 'ShownData'
-- into @main@ from @topic@ it is the 'ShowRead' of @main@, @topic@ and
-- the same 'BaseGained'.
showReadOf :: ShownData -> ShowRead
showReadOf shownData = ShowRead {base = shownData.base, headBranch = shownData.headBranch, gained = shownData.gained}


-- | How much of a show the text form prints, within 'gainedShown' over
-- every show of the run.
data ShowPrinted
    = -- | The whole block printed.
      PrintedWhole
    | -- | The head part and part of the tail printed: the tail's lines left
      -- out.
      TailCut Int
    | -- | A later show's head part did not fit what the shows before it
      -- left: nothing of the block printed, so nothing saved, and the next
      -- call shows it again.
      HeadLeftOut
    deriving stock (Eq, Show, Generic)


instance ToJSON ShowPrinted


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
    = -- | A merge is in progress: a commit ends it, @git merge --abort@
      -- drops it.
      MergeLeftInProgress
    | -- | No merge is in progress.
      NoMergeLeft
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON MergeLeft


-- | The commits a push would send whose messages hold a term, which
-- held the push.
data CommitHeldData = CommitHeldData
    { worktree :: FilePath
    -- ^ The worktree the push would run from.
    , head :: Sha
    -- ^ Its @HEAD@ after the merges, the commit the push would send last.
    , merged :: [Branch]
    -- ^ The remote branches merged before the check, which stay local.
    , held :: NonEmpty HeldCommit
    -- ^ Each commit holding a term, newest first.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON CommitHeldData


-- | One commit whose message holds a term.
data HeldCommit = HeldCommit
    { commit :: Sha
    -- ^ The commit.
    , terms :: NonEmpty TermOnLine
    -- ^ Each term found, with its line of the message.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON HeldCommit


-- | A push git or the remote refused.
data PushRefusedData = PushRefusedData
    { branch :: Branch
    -- ^ The head branch whose push was refused.
    , merged :: [Branch]
    -- ^ The remote branches merged before it, which stay local.
    , output :: PushDeclinedData
    -- ^ git's exit and output.
    , worktree :: FilePath
    -- ^ The worktree the push ran from.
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


-- | What a merge-and-push step would make under @--dry-run@.
data WouldUpdateData = WouldUpdateData
    { merges :: [Branch]
    -- ^ The remote branches it would merge, in order: the remote head's
    -- when @HEAD@ lacks it, then the base's when neither @HEAD@ nor the
    -- remote head merged first holds it.
    , push :: Maybe PushRequest
    -- ^ The push it would make; 'Nothing' when the merges would
    -- fast-forward @HEAD@ to the remote head's tip, which origin holds.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON WouldUpdateData


-- | Why @pr update@ stopped: a read, a write or a state file that failed,
-- and every write the run made before it.
data PullUpdateError = PullUpdateError
    { failure :: UpdateFailure
    -- ^ What failed (a fetch git refused among them).
    , writes :: [UpdateWrite]
    -- ^ Every write the run made before it, the fetch first; none when it
    -- failed before any write.
    , report :: Maybe UnsavedReport
    -- ^ The report, printed before the stop, when a save failed: every
    -- show in it, the unsaved ones named.
    }
    deriving stock (Eq, Show)


-- | The report a run prints when a save failed: every show of the run,
-- and which of them were not saved.
data UnsavedReport = UnsavedReport
    { report :: PullUpdateReport
    -- ^ The run's report, every show in it.
    , failedSave :: PullNumber
    -- ^ The pull request whose state file could not be written.
    , untried :: [PullNumber]
    -- ^ The later shows whose saves were not tried, in number order.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON UnsavedReport


-- | Why a read or a write of the run failed.
data UpdateFailure
    = -- | GitHub could not be read: the listing or a pull request.
      UpdateGitHubUnread ApiFailure
    | -- | git gave no answer, or refused the fetch.
      UpdateGitFailed GitFailure
    | -- | A state file could not be read or written.
      UpdateStateUnusable StateFailure
    | -- | git could not be run for a push.
      UpdatePushFailed GitPushFailure
    deriving stock (Eq, Show)


-- | A write of the run.
data UpdateWrite
    = -- | The fetch of these branches into their remote-tracking refs.
      FetchRan (NonEmpty Branch)
    | -- | A merge git took in a pull request's worktree.
      MergeRan MergeRanData
    | -- | A push git took for a pull request.
      PushRan PullNumber
    | -- | A pull request's state file saved after its show.
      ShowSaved PullNumber
    deriving stock (Eq, Show)


-- | Whether a write is the user's to check by hand: a merge, a push or a
-- saved state file is; the fetch, which moves the remote-tracking refs
-- and @FETCH_HEAD@ alone, is not. From 'FetchRan' it is 'False'.
usersWrite :: UpdateWrite -> Bool
usersWrite = \case
    FetchRan _ -> False
    MergeRan _ -> True
    PushRan _ -> True
    ShowSaved _ -> True


-- | A merge that ran.
data MergeRanData = MergeRanData
    { number :: PullNumber
    -- ^ The pull request whose worktree it ran in.
    , branch :: Branch
    -- ^ The remote branch merged, @origin/\<branch\>@.
    }
    deriving stock (Eq, Show)


-- | A failure after a write of the user's ('usersWrite': a merge, a push
-- or a saved state file) is 'ReadBackDiffers': written, and not finished;
-- any other, the fetch alone written or nothing, exits as the read's own
-- failure does: a GitHub read through 'apiFailureExit' (a number GitHub
-- does not have is the caller's to fix), a git read or a refused fetch
-- through 'gitFailureExit', a state file unreachable, a push git could
-- not run through 'gitPushFailureExit'.
pullUpdateErrorExit :: PullUpdateError -> Exit
pullUpdateErrorExit stopped
    | any usersWrite stopped.writes = ReadBackDiffers
    | otherwise = case stopped.failure of
        UpdateGitHubUnread unread -> apiFailureExit unread
        UpdateGitFailed git -> gitFailureExit git
        UpdateStateUnusable _ -> Unreachable
        UpdatePushFailed push -> gitPushFailureExit push
