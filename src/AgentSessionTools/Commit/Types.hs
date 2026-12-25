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
    , CommittedData (..)
    , CommitDiffersData (..)
    , CommitDifference (..)
    , TermOnLine (..)
    , NotCommittedData (..)
    , GitWrite (..)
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
    | -- | git declined a write: nothing of that write landed.
      NotCommitted NotCommittedData
    | -- | Every named path is unchanged: nothing was written. The paths,
      -- each from the checkout root.
      NothingToCommit (NonEmpty FilePath)
    deriving stock (Eq, Show, Generic)


instance ToJSON CommitReport


-- | A commit as it reads back.
data CommittedData = CommittedData
    { sha :: Sha
    -- ^ The commit @HEAD@ is at after the commit.
    , subject :: Text
    -- ^ The first line of the commit's message as git stored it.
    , paths :: [FilePath]
    -- ^ The paths the commit holds, from the checkout root, in git's
    -- order.
    , unchanged :: [FilePath]
    -- ^ The named paths that had no change, so no write, from the
    -- checkout root.
    , stillStaged :: [FilePath]
    -- ^ The paths staged after the commit: another hand's work, left out
    -- of it (a staged rename's two paths each).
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


-- | A write git declined.
data NotCommittedData = NotCommittedData
    { write :: GitWrite
    -- ^ Which write.
    , declined :: GitDeclinedData
    -- ^ git's exit code and its stderr.
    , stagedByRun :: [FilePath]
    -- ^ The untracked named paths this run staged before git declined
    -- the commit; they stay staged. Empty when the stage was declined.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON NotCommittedData


-- | The two writes of a @commit@ run.
data GitWrite
    = -- | The stage of the untracked named paths (@git add@).
      StageWrite
    | -- | The commit of the named paths (@git commit --only@).
      CommitWrite
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON GitWrite


-- | A run that landed as planned, or wrote nothing, is done; one whose
-- read-back differs is 'ReadBackDiffers'; one git declined failed on its
-- subject, the content a hook refused.
commitExit :: CommitReport -> Exit
commitExit = \case
    Committed _ -> Done
    NothingToCommit _ -> Done
    CommitDiffers _ -> ReadBackDiffers
    NotCommitted _ -> SubjectFailed


-- | Why @commit@ refused before any write. A path is the one given on
-- the command line where it cannot be placed in the checkout, else the
-- one from the checkout root.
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
    | -- | The path, as given, is absolute or climbs out with @..@.
      PathNotUnder FilePath
    | -- | git does not track the path and it has no change: ignored, a
      -- directory, or not there.
      PathUnknown FilePath
    | -- | The path is unmerged: its conflict is not resolved.
      PathUnmerged FilePath
    | -- | The path's deletion is staged while a file of its name is on
      -- disk, untracked: a commit by path reads the disk, so it cannot
      -- commit the removal.
      RemovalStagedFileOnDisk FilePath
    | -- | The path is one half of a staged rename whose other half is not
      -- named: committed alone, the rename's other half stays staged.
      RenameHalf RenameHalfData
    deriving stock (Eq, Show)


-- | A staged rename named by one half.
data RenameHalfData = RenameHalfData
    { named :: FilePath
    -- ^ The half named.
    , other :: FilePath
    -- ^ The half not named.
    }
    deriving stock (Eq, Show)


-- | Every refusal comes before any write.
commitRefusalExit :: NonEmpty CommitRefusal -> Exit
commitRefusalExit _ = Refused


-- | Why @commit@ could not run, or could not read its commit back.
data CommitError
    = -- | A read before the writes failed, or git could not run at all.
      CommitGitFailed GitFailure
    | -- | The message file could not be read.
      MessageFileUnread FileFailure
    | -- | A read after the commit landed failed: the commit may be there,
      -- unchecked.
      CommitUnreadBack GitFailure
    deriving stock (Eq, Show)


-- | A message file that is not there is the call's to fix; one the disk
-- would not read, and a read git could not make, are 'Unreachable'; a
-- commit that landed and could not be read back is 'ReadBackDiffers',
-- to be checked by hand.
commitErrorExit :: CommitError -> Exit
commitErrorExit = \case
    CommitGitFailed failure -> gitFailureExit failure
    MessageFileUnread failure
        | failure.problem == Missing -> UsageError
        | otherwise -> Unreachable
    CommitUnreadBack _ -> ReadBackDiffers
