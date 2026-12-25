{- | The @commit@ types: what the command takes ('CommitOptions'), what
it reports ('CommitReport': committed and read back as planned, read
back differing, declined by git, or nothing to commit), why it refused
before any write ('CommitRefusal') and why it could not run or read
back ('CommitError'), each with its exit function beside it
('commitExit', 'commitRefusalExit', 'commitErrorExit').
-}
module AgentSessionTools.Commit.Types
    ( CommitOptions (..)

      -- * The report
    , CommitReport (..)
    , NothingToCommitData (..)
    , CommittedData (..)
    , CommitDiffersData (..)
    , CommitDifference (..)
    , TermOnLine (..)
    , Decline (..)
    , DeclinedWrite (..)
    , CommitDeclinedData (..)
    , commitExit

      -- * Refusals
    , CommitRefusal (..)
    , RenameHalfData (..)
    , commitRefusalExit

      -- * Errors
    , CommitError (..)
    , commitErrorExit
    ) where

import Data.Aeson (ToJSON)
import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)
import GHC.Generics (Generic)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..))
import AgentSessionTools.Git (GitDeclinedData, GitFailure, InProgress, gitFailureExit)
import AgentSessionTools.GitHub.Types (Sha)
import AgentSessionTools.Private (Term)


-- | What @commit@ takes.
data CommitOptions = CommitOptions
    { messageFile :: FilePath
    -- ^ @--message-file FILE@: the file holding the commit message, as
    -- given (relative to the working directory, or absolute).
    , paths :: NonEmpty FilePath
    -- ^ @PATH...@: the paths to commit, as given, relative to the
    -- working directory.
    }
    deriving stock (Eq, Show)


-- | How a @commit@ run ended, past its refusals.
data CommitReport
    = -- | The commit landed and reads back holding exactly the changed
      -- named paths, its message free of every term.
      Committed CommittedData
    | -- | The commit landed, and its read-back differs from the plan.
      CommitDiffers CommitDiffersData
    | -- | git declined a write: no commit was made.
      NotCommitted Decline
    | -- | Every named path is unchanged: nothing was written.
      NothingToCommit NothingToCommitData
    deriving stock (Eq, Show, Generic)


instance ToJSON CommitReport


-- | A run that wrote nothing: every named path is unchanged.
data NothingToCommitData = NothingToCommitData
    { unchanged :: NonEmpty FilePath
    -- ^ The named paths, each from the checkout root.
    , stillStaged :: [FilePath]
    -- ^ Of them, the ones staged, in the order named: a change staged,
    -- then put back on disk, which a commit by path does not take.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON NothingToCommitData


-- | A commit as it reads back.
data CommittedData = CommittedData
    { sha :: Sha
    -- ^ The commit @HEAD@ is at after the commit.
    , subject :: Text
    -- ^ The first line of the commit's message as git stored it.
    , paths :: [FilePath]
    -- ^ The paths the commit changes, from the checkout root, in git's
    -- order.
    , unchanged :: [FilePath]
    -- ^ The named paths that had no change, so no write, from the
    -- checkout root.
    , stillStaged :: [FilePath]
    -- ^ The staged paths the commit left out, read after it: every one
    -- but the committed ones, a named unchanged path among them (a
    -- rename's two paths each).
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON CommittedData


-- | A commit whose read-back differs from the plan.
data CommitDiffersData = CommitDiffersData
    { committed :: CommittedData
    -- ^ The commit as it reads back.
    , differences :: NonEmpty CommitDifference
    -- ^ How it differs, in the order 'AgentSessionTools.Commit.Internal.Plan.readBackDifferences' gives.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON CommitDiffersData


-- | One way a commit reads back otherwise than planned.
data CommitDifference
    = -- | A changed named path the commit does not hold.
      MissingPath FilePath
    | -- | A path the commit holds that was not named (a hook staged it).
      NotNamedPath FilePath
    | -- | A committed path is staged again after the commit: the index
      -- holds it as it was before a hook changed it, so the staged entry
      -- would undo the hook's change.
      StagedAfterCommit FilePath
    | -- | A term in the message as committed (a hook wrote it there).
      TermInCommittedMessage TermOnLine
    deriving stock (Eq, Show, Generic)


instance ToJSON CommitDifference


-- | A private term found on a line of a message.
data TermOnLine = TermOnLine
    { line :: Int
    -- ^ The line's number, counted from 1.
    , term :: Term
    -- ^ The term, as configured.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON TermOnLine


-- | A write git declined: no commit was made.
data Decline = Decline
    { write :: DeclinedWrite
    -- ^ Which write git declined.
    , declined :: GitDeclinedData
    -- ^ git's exit code and its output.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON Decline


-- | Which write git declined.
data DeclinedWrite
    = -- | The stage: git may have staged some of the paths before it
      -- stopped (its output says).
      StageDeclined
    | -- | The commit, after the stage.
      CommitDeclined CommitDeclinedData
    deriving stock (Eq, Show, Generic)


instance ToJSON DeclinedWrite


-- | A commit git declined after the stage: the untracked named paths
-- this run staged before the commit, which stay staged.
newtype CommitDeclinedData = CommitDeclinedData {stagedByRun :: [FilePath]}
    deriving stock (Eq, Show, Generic)


instance ToJSON CommitDeclinedData


-- | A run that landed as planned, or wrote nothing, is done; one whose
-- read-back differs is 'ReadBackDiffers'; one git declined failed on its
-- content or its checkout: a hook failed, or git refused.
commitExit :: CommitReport -> Exit
commitExit = \case
    Committed _ -> Done
    NothingToCommit _ -> Done
    CommitDiffers _ -> ReadBackDiffers
    NotCommitted _ -> SubjectFailed


-- | Why @commit@ refused before any write. A path is the one given on
-- the command line where it cannot be placed in the checkout or is
-- refused for its ending, else the one from the checkout root.
data CommitRefusal
    = -- | The message file is not UTF-8: the offset in bytes where its
      -- valid prefix ends.
      MessageNotUtf8 Int
    | -- | The message is empty once its blank characters are dropped:
      -- git aborts such a commit.
      MessageEmpty
    | -- | The message holds a private term.
      MessageTermFound TermOnLine
    | -- | git makes no commit of chosen paths while this is in progress.
      CommitBlocked InProgress
    | -- | The path, as given, is absolute or climbs above the checkout
      -- root.
      PathNotUnder FilePath
    | -- | The path, as given, ends in @/@ or @/.@, which names a directory
      -- to git, whatever is on disk.
      PathGivenAsDirectory FilePath
    | -- | A directory is on disk at the path, and git does not track it as
      -- a submodule; a path names a file, a link or a submodule.
      PathIsDirectory FilePath
    | -- | git does not track the path and shows no change for it: it is
      -- ignored, or not there.
      PathUnknown FilePath
    | -- | The path is unmerged: its conflict is not resolved.
      PathUnmerged FilePath
    | -- | The path's deletion is staged while something (a file, a link
      -- or a directory) is at its path on disk: a commit by path reads the
      -- disk, so it cannot commit the removal.
      RemovalStagedPathOccupied FilePath
    | -- | The path is one half of a rename (staged, or in the work tree)
      -- whose other half is not named: committed alone, the rename's
      -- other half stays behind.
      RenameHalf RenameHalfData
    deriving stock (Eq, Show)


-- | A rename named by one half.
data RenameHalfData = RenameHalfData
    { named :: FilePath
    -- ^ The half named, from the checkout root.
    , otherFromDirectory :: FilePath
    -- ^ The half not named, as it is typed from the working directory.
    }
    deriving stock (Eq, Show)


-- | Every refusal comes before any write.
commitRefusalExit :: NonEmpty CommitRefusal -> Exit
commitRefusalExit _ = Refused


-- | Why @commit@ could not run, or could not read its commit back.
data CommitError
    = -- | A read before the writes failed, or git could not run for a
      -- read or a write.
      CommitGitFailed GitFailure
    | -- | The message file could not be read.
      MessageFileUnread FileFailure
    | -- | What is at a named path on disk could not be read.
      PathUnread FileFailure
    | -- | A read after git took the commit failed: the commit is there,
      -- unchecked.
      CommitUnreadBack GitFailure
    deriving stock (Eq, Show)


-- | A message file that is not there is the call's to fix; one the disk
-- would not read, a named path whose kind the disk would not give, and a
-- read git could not make, are 'Unreachable'; a commit that landed and
-- could not be read back is 'ReadBackDiffers', to be checked by hand.
commitErrorExit :: CommitError -> Exit
commitErrorExit = \case
    CommitGitFailed failure -> gitFailureExit failure
    MessageFileUnread failure
        | failure.problem == Missing -> UsageError
        | otherwise -> Unreachable
    PathUnread _ -> Unreachable
    CommitUnreadBack _ -> ReadBackDiffers
