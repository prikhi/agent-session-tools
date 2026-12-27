{- | Why a @mutate@ run refused or stopped: one refusal ('MutateRefusal':
a mutant failing a pre-check, or the worktree in use; the run
accumulates them as a @NonEmpty@), the error sum ('MutateError': the
mutants file, git in the checkout or in the worktree, a worktree that
is not isolated, a file, the suite's start, the unmutated run, the
leftovers' read, a restore that read back differently, a removal that
did not take), the records they carry, and the exit function beside
each ('mutateRefusalExit', 'mutateErrorExit').
-}
module AgentSessionTools.Mutate.Failure
    ( MutateRefusal (..)
    , MutantRefusal (..)
    , RefusalReason (..)
    , mutateRefusalExit
    , MutateError (..)
    , WorktreeGitFailedData (..)
    , WorktreeNotIsolatedData (..)
    , UnmutatedFailedData (..)
    , UnmutatedFailure (..)
    , RestoreDiffersData (..)
    , RestoreReadBack (..)
    , mutateErrorExit
    ) where

import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..))
import AgentSessionTools.Git (GitFailure)
import AgentSessionTools.Mutate.Types (MutantName)
import AgentSessionTools.Process (ProcessFailure)
import AgentSessionTools.Ps (PsError, RunningProcess)


-- | Why the run refused before the worktree was touched: one refusal;
-- the run accumulates them as @NonEmpty MutateRefusal@, the mutants'
-- pre-check refusals in the file's order, then the worktree in use.
data MutateRefusal
    = -- | One mutant fails a pre-check.
      MutantRefused MutantRefusal
    | -- | Processes run under the worktree: another run, or a suite a stopped
      -- run left.
      WorktreeInUse (NonEmpty RunningProcess)
    deriving stock (Eq, Show)


-- | One mutant's refusal: the mutant, its file and why.
data MutantRefusal = MutantRefusal
    { mutant :: MutantName
    -- ^ The mutant refused.
    , file :: FilePath
    -- ^ Its file, relative to the checkout root.
    , reason :: RefusalReason
    -- ^ Why.
    }
    deriving stock (Eq, Show)


-- | Why a mutant was refused.
data RefusalReason
    = -- | The text to replace is empty.
      TextEmpty
    | -- | The text to replace is not in the file.
      TextAbsent
    | -- | The text to replace occurs more than once in the file; how many
      -- times, two or more.
      TextNotUnique Int
    | -- | The replacement equals the text replaced.
      TextUnchanged
    | -- | The file is not a regular file git tracks or lists untracked.
      FileNotInTree
    | -- | The file's bytes are not UTF-8; the offset where they stop being
      -- UTF-8.
      FileNotText Int
    | -- | Another mutant of the mutants file has the same name.
      NameRepeated
    deriving stock (Eq, Show)


-- | The refusals' exit: refused, before any write.
mutateRefusalExit :: NonEmpty MutateRefusal -> Exit
mutateRefusalExit _ = Refused


-- | Why the run stopped: the mutants file, git in the checkout or in the
-- worktree, a worktree that is not isolated, a file, the suite's start,
-- the unmutated run, the leftovers' read, a restore that read back
-- differently, or a removal that did not take.
data MutateError
    = -- | The mutants file could not be read.
      MutantsFileUnread FileFailure
    | -- | The mutants file is not UTF-8 (the offset where its bytes stop
      -- being UTF-8 named), does not parse, or holds a name, a count or an
      -- empty file path that breaks its rule; the parser's message.
      MutantsFileMalformed Text
    | -- | A read of the checkout failed.
      GitFailed GitFailure
    | -- | The worktree's add, reset, clean or root read failed; the
      -- worktree's path and git's answer.
      WorktreeGitFailed WorktreeGitFailedData
    | -- | The worktree's own root read did not name the worktree.
      WorktreeNotIsolated WorktreeNotIsolatedData
    | -- | A file could not be read, resolved, copied or written: a mutant's
      -- file of the checkout, a path's canonical form (the mutants file's,
      -- the worktree's, a root read's), a file of the overlay (the
      -- checkout's changed files copied into the worktree), a log, the
      -- mutant's write or a restore.
      FileFailed FileFailure
    | -- | The suite command could not be started: why; the stop's site is
      -- read from the failure (the program it names, or the log it could
      -- not open).
      SuiteNotStarted ProcessFailure
    | -- | The suite failed in the worktree before any mutant.
      UnmutatedFailed UnmutatedFailedData
    | -- | The processes under the worktree could not be listed.
      LeftoversUnread PsError
    | -- | After a run, the worktree's file read back differently from what
      -- was restored to it, or could not be read back.
      RestoreDiffers RestoreDiffersData
    | -- | A file the run removed is still there: an overlay's removal (a
      -- path the checkout deleted or renamed away, removed in the
      -- worktree), a previous log, or the stale survivors file; its path.
      StillThere FilePath
    deriving stock (Eq, Show)


-- | A git call in the worktree that failed: the worktree and git's answer.
data WorktreeGitFailedData = WorktreeGitFailedData
    { worktree :: FilePath
    -- ^ The worktree's path.
    , failure :: GitFailure
    -- ^ What git answered.
    }
    deriving stock (Eq, Show)


-- | A worktree whose own root read named another directory: the path and
-- the root git named.
data WorktreeNotIsolatedData = WorktreeNotIsolatedData
    { worktree :: FilePath
    -- ^ The worktree's path, canonical.
    , root :: FilePath
    -- ^ The checkout root git named for the worktree's path, which is not
    -- that path.
    }
    deriving stock (Eq, Show)


-- | A failed unmutated run: how it ended and its log.
data UnmutatedFailedData = UnmutatedFailedData
    { failure :: UnmutatedFailure
    -- ^ How the suite ended.
    , logFile :: FilePath
    -- ^ Its output, relative to the gate log dir.
    , worktree :: FilePath
    -- ^ The worktree, kept.
    }
    deriving stock (Eq, Show)


-- | How an unmutated run failed.
data UnmutatedFailure
    = -- | The suite exited nonzero; the code.
      UnmutatedExited Int
    | -- | The unmutated run's own limit elapsed and the suite's group was
      -- ended.
      UnmutatedTimedOut
    deriving stock (Eq, Show)


-- | A restore that read back differently: the mutant, the file, what the
-- read-back found and the worktree, kept.
data RestoreDiffersData = RestoreDiffersData
    { mutant :: MutantName
    -- ^ The mutant after which the restore was made.
    , file :: FilePath
    -- ^ The mutant's file path, relative to the checkout root, which the
    -- worktree holds at the same path.
    , found :: RestoreReadBack
    -- ^ What the read-back found.
    , worktree :: FilePath
    -- ^ The worktree, kept.
    }
    deriving stock (Eq, Show)


-- | The read-back's difference from what a restore wrote: a failed read,
-- other bytes, or another kind.
data RestoreReadBack
    = -- | Other bytes than those written.
      OtherBytes
    | -- | Another kind than the file had: plain where it was executable, or
      -- the other way round.
      OtherKind
    | -- | The read-back itself failed.
      Unread FileFailure
    deriving stock (Eq, Show)


-- | An error's exit, by its kind: 'UsageError' for a mutants file that is
-- not there or does not parse, 'SubjectFailed' for the unmutated run,
-- 'ReadBackDiffers' for a restore or a removal, 'Unreachable' for the rest.
mutateErrorExit :: MutateError -> Exit
mutateErrorExit = \case
    MutantsFileUnread failure
        | failure.problem == Missing -> UsageError
        | otherwise -> Unreachable
    MutantsFileMalformed _ -> UsageError
    GitFailed _ -> Unreachable
    WorktreeGitFailed _ -> Unreachable
    WorktreeNotIsolated _ -> Unreachable
    FileFailed _ -> Unreachable
    SuiteNotStarted _ -> Unreachable
    UnmutatedFailed _ -> SubjectFailed
    LeftoversUnread _ -> Unreachable
    RestoreDiffers _ -> ReadBackDiffers
    StillThere _ -> ReadBackDiffers
