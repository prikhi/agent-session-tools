{- | Why git gave no answer: 'GitFailure', a read or a write it could
not make, with the read it failed on ('GitRead', the fetch and the three
writes of a worktree of the tool's own among them: each answers as a
read does, nothing or git's line), its one line ('describeGitFailure')
and its exit ('gitFailureExit').
-}
module AgentSessionTools.Git.Failure
    ( GitFailure (..)
    , GitExitedData (..)
    , GitOutputUnexpectedData (..)
    , GitRead (..)
    , describeGitFailure
    , gitFailureExit
    ) where

import Data.Aeson (ToJSON)
import Data.Text (Text)
import GHC.Generics (Generic)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Types (NonZeroExit (unNonZeroExit))
import AgentSessionTools.Process (ProcessFailure, describeProcessFailure)
import AgentSessionTools.Text (showText)


-- | Why git gave no answer. A write to the checkout (a stage, a commit,
-- a merge) answers 'GitUnavailable' alone (the push's own failure is
-- "AgentSessionTools.Git.Push"'s @GitPushFailure@): git
-- declining a write it ran is the write's own answer, not a failure. The
-- fetch and the worktree's add, reset and clean answer as reads do
-- ('ReadFetch', 'ReadWorktreeAdd', 'ReadResetHard', 'ReadCleanUntracked'),
-- since each brings or makes what the run reads next and git's line is
-- its whole answer.
data GitFailure
    = -- | git could not run.
      GitUnavailable ProcessFailure
    | -- | git exited nonzero on a read, or on a write that answers as one.
      GitExited GitExitedData
    | -- | What git printed on a read could not be parsed.
      GitOutputUnexpected GitOutputUnexpectedData
    deriving stock (Eq, Show, Generic)


instance ToJSON GitFailure


-- | A read git exited nonzero on.
data GitExitedData = GitExitedData
    { read :: GitRead
    -- ^ Which read.
    , code :: NonZeroExit
    -- ^ Its exit code.
    , line :: Text
    -- ^ The first non-empty line git wrote to stderr (its @fatal:@ line;
    -- hints follow it), echoed as it is; @(no message)@ when there is
    -- none.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON GitExitedData


-- | A read whose output could not be parsed.
data GitOutputUnexpectedData = GitOutputUnexpectedData
    { read :: GitRead
    -- ^ Which read.
    , why :: Text
    -- ^ What the parser refused.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON GitOutputUnexpectedData


-- | Which read failed; the three writes of a worktree of the tool's own
-- (its add, its reset and its clean) are among them, since each answers
-- as a read does: nothing, or git's line on a nonzero exit.
data GitRead
    = -- | The checkout root.
      ReadRoot
    | -- | The origin URL.
      ReadOrigin
    | -- | @HEAD@.
      ReadHead
    | -- | The current branch.
      ReadBranch
    | -- | The remote-tracking branch.
      ReadStanding
    | -- | The status rows.
      ReadStatus
    | -- | The tracked entries.
      ReadTracked
    | -- | The merge base.
      ReadMergeBase
    | -- | The commit messages.
      ReadCommits
    | -- | The added lines.
      ReadAddedLines
    | -- | The added files.
      ReadAddedFiles
    | -- | The working directory's path under the checkout root.
      ReadPrefix
    | -- | The status rows with each untracked file listed.
      ReadStatusEachFile
    | -- | Whether a merge or a cherry-pick is in progress.
      ReadInProgress
    | -- | The paths one commit changes.
      ReadCommitPaths
    | -- | One commit's message.
      ReadCommitMessage
    | -- | The named paths that differ from @HEAD@.
      ReadChangedFromHead
    | -- | The worktrees of the repository.
      ReadWorktrees
    | -- | The fetch of the remote's branches: a read of the remote that
      -- writes the remote-tracking refs and @FETCH_HEAD@ alone.
      ReadFetch
    | -- | A remote-tracking branch's tip.
      ReadRemoteTip
    | -- | Whether one commit is an ancestor of another.
      ReadAncestry
    | -- | The merge base of two commits.
      ReadMergeBaseOf
    | -- | The paths a diff of two commits changes.
      ReadChangedNames
    | -- | The first-parent commits of a range.
      ReadRangeCommits
    | -- | A diff of two commits, its hunks.
      ReadHunks
    | -- | A file's text at a commit.
      ReadFileAt
    | -- | The commits and messages a head holds that no remote-tracking
      -- ref of @origin@ holds.
      ReadCommitsBeyond
    | -- | The commits and subjects a head holds that no remote-tracking ref
      -- of @origin@ holds.
      ReadSubjectsBeyond
    | -- | The add of a detached worktree.
      ReadWorktreeAdd
    | -- | The reset of a worktree's tracked files to a commit.
      ReadResetHard
    | -- | The clean of a worktree's untracked files.
      ReadCleanUntracked
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON GitRead


-- | One line: the read that failed and how, or, when git could not run
-- (for a read or a write), the process failure's own line; the next
-- step where there is one.
describeGitFailure :: GitFailure -> Text
describeGitFailure = \case
    GitUnavailable failure -> describeProcessFailure failure
    GitExited exited ->
        "git exited " <> showText exited.code.unNonZeroExit <> " " <> reading exited.read <> ": " <> exited.line
    GitOutputUnexpected unexpected ->
        "git printed something unexpected " <> reading unexpected.read <> ": " <> unexpected.why
  where
    reading = \case
        ReadRoot -> "finding the checkout root"
        ReadOrigin -> "reading the origin URL"
        ReadHead -> "reading HEAD"
        ReadBranch -> "reading the current branch"
        ReadStanding -> "reading the remote-tracking branch"
        ReadStatus -> "reading the status"
        ReadTracked -> "listing the tracked entries"
        ReadMergeBase -> "finding the merge base"
        ReadCommits -> "reading the commit messages"
        ReadAddedLines -> "reading the commits' added lines"
        ReadAddedFiles -> "listing the files the branch adds"
        ReadPrefix -> "reading the working directory's path in the checkout"
        ReadStatusEachFile -> "reading the status"
        ReadInProgress -> "checking for a merge or a cherry-pick in progress"
        ReadCommitPaths -> "listing the paths the commit changes"
        ReadCommitMessage -> "reading the commit's message"
        ReadChangedFromHead -> "listing the named paths that differ from HEAD"
        ReadWorktrees -> "listing the worktrees"
        ReadFetch -> "fetching from origin"
        ReadRemoteTip -> "reading a remote-tracking branch's tip"
        ReadAncestry -> "checking whether a commit is an ancestor of another"
        ReadMergeBaseOf -> "finding the merge base of two commits"
        ReadChangedNames -> "listing the paths a diff of two commits changes"
        ReadRangeCommits -> "listing the commits of a range"
        ReadHunks -> "reading a diff's hunks"
        ReadFileAt -> "reading a file at a commit"
        ReadCommitsBeyond -> "reading the commits a push would send"
        ReadSubjectsBeyond -> "listing the commits a push would send"
        ReadWorktreeAdd -> "adding the worktree"
        ReadResetHard -> "resetting the worktree"
        ReadCleanUntracked -> "cleaning the worktree"


-- | Every git failure exits 'Unreachable': a read or a write the tool
-- could not make, whichever way git gave no answer.
gitFailureExit :: GitFailure -> Exit
gitFailureExit = \case
    GitUnavailable _ -> Unreachable
    GitExited _ -> Unreachable
    GitOutputUnexpected _ -> Unreachable
