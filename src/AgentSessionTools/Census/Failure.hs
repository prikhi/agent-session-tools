{- | Why a @census@ command stops: @scripts@ ('ScriptsError') on a
@DIR@ the call names that is not a directory, on a root or a path
under it the disk would not read, or on a profile row named like a
generic row or @notes-root@; @commands@ ('CommandsError', the
transcript's own error wrapped) on a session not found, on a
transcript file the tool could not list, read or decode, or on such a
profile row ('TableProblem', the type both sums wrap, with its own
exit function). Each sum has its
exit function and the function giving its stop line's reason beside
it. Neither stop line names a command of this tool to run next: the
step it names is outside the tool, and the tool leaves nothing behind
to clean up and nothing to rerun.
-}
module AgentSessionTools.Census.Failure
    ( ScriptsError (..)
    , RootUnreadableData (..)
    , RootSource (..)
    , TableProblem (..)
    , tableProblemExit
    , describeTableProblem
    , scriptsErrorExit
    , describeScriptsError
    , CommandsError (..)
    , commandsErrorExit
    ) where

import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure (..), describeFileProblem)
import AgentSessionTools.Profile.Types (ProcedureName)
import AgentSessionTools.Transcript.Failure (TranscriptError, transcriptErrorExit)


-- | Why @census scripts@ failed.
data ScriptsError
    = -- | The @DIR@ the call names has nothing at it, or is not a
      -- directory: a file, or a link (never followed) named as @DIR@
      -- is not found as a directory.
      DirNotFound FilePath
    | -- | The root, a directory under it or a file under it could not
      -- be read: the root's source, the root and the disk's failure.
      RootUnreadable RootUnreadableData
    | -- | The profile's rows could not join the table.
      ScriptsTableProblem TableProblem
    deriving stock (Eq, Show)


-- | A read under the root the disk refused, with where the root came
-- from.
data RootUnreadableData = RootUnreadableData
    { source :: RootSource
    -- ^ Where the root came from.
    , root :: FilePath
    -- ^ The root walked.
    , failure :: FileFailure
    -- ^ The path that could not be listed, read for its kind or read,
    -- the root itself included, and the disk's problem. A file gone
    -- since the listing is left out instead, never a failure.
    }
    deriving stock (Eq, Show)


-- | Where the root of a scripts census came from.
data RootSource
    = -- | The profile's @[census] notes-root@.
      RootFromProfile
    | -- | The @DIR@ the call named.
      RootFromDir
    deriving stock (Eq, Show, Bounded, Enum)


-- | Why the procedure table could not be built from the profile: the
-- profile is what to fix. One or more @[census.procedures]@ rows are
-- named like a generic row, or like the derived @notes-root@ row; two
-- rows of one name would merge their counts. The field holds every
-- such name, in name order.
newtype TableProblem = ProcedureNamesTaken {unProcedureNamesTaken :: NonEmpty ProcedureName}
    deriving stock (Eq, Show)


-- | A profile row named like a generic row or @notes-root@ is the
-- profile's to fix, exit 2.
tableProblemExit :: TableProblem -> Exit
tableProblemExit = \case
    ProcedureNamesTaken _ -> UsageError


-- | Why, and the next step; the caller names the row and the profile's
-- file. From a name taken it is @the generic rows' names, and
-- notes-root, are taken; rename the row@.
describeTableProblem :: TableProblem -> Text
describeTableProblem = \case
    ProcedureNamesTaken _ -> "the generic rows' names, and notes-root, are taken; rename the row"


-- | A @DIR@ that is not a directory is the call's to fix (exit 2); a
-- path the disk would not read is a read the tool could not make (exit
-- 6); a table problem has its own exit ('tableProblemExit').
scriptsErrorExit :: ScriptsError -> Exit
scriptsErrorExit = \case
    DirNotFound _ -> UsageError
    RootUnreadable _ -> Unreachable
    ScriptsTableProblem problem -> tableProblemExit problem


-- | Why, and the next step; the caller names the path or the row. From
-- a @DIR@ not found it is @nothing is there, or it is not a directory
-- (a symbolic link is not followed); give a directory's path@; from a
-- path the disk refused, the disk's own line; from a row named like a
-- generic row, 'describeTableProblem''s line.
describeScriptsError :: ScriptsError -> Text
describeScriptsError = \case
    DirNotFound _ ->
        "nothing is there, or it is not a directory (a symbolic link is not followed); give a directory's path"
    RootUnreadable unreadable -> describeFileProblem unreadable.failure.problem
    ScriptsTableProblem problem -> describeTableProblem problem


-- | Why @census commands@ failed.
data CommandsError
    = -- | The transcript read's own error: a session not found, a dir
      -- unlisted, or a file unread or undecodable.
      TranscriptsUnread TranscriptError
    | -- | The profile's rows could not join the table.
      CommandsTableProblem TableProblem
    deriving stock (Eq, Show)


-- | The transcript error's own exit (a session not found is the call's
-- to fix, exit 2; a dir unlisted, a file unread or undecodable, exit
-- 6); a table problem has its own exit ('tableProblemExit', exit 2).
commandsErrorExit :: CommandsError -> Exit
commandsErrorExit = \case
    TranscriptsUnread transcriptError -> transcriptErrorExit transcriptError
    CommandsTableProblem problem -> tableProblemExit problem
