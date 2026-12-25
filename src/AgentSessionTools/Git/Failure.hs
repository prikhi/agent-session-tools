{- | Why git gave no answer: 'GitFailure', a read or a write it could
not make, with the read it failed on ('GitRead'), its one line
('describeGitFailure') and its exit ('gitFailureExit').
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


-- | Why git gave no answer. A write answers 'GitUnavailable' alone: git
-- declining a write it ran is the write's own answer, not a failure.
data GitFailure
    = -- | git could not run.
      GitUnavailable ProcessFailure
    | -- | git exited nonzero on a read.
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
    -- ^ The first line it wrote to stderr (its @fatal:@ line; hints follow
    -- it), echoed as it is.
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


-- | Which read failed.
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


-- | A git failure is a read or a write the tool could not make, whichever way git
-- gave no answer.
gitFailureExit :: GitFailure -> Exit
gitFailureExit = \case
    GitUnavailable _ -> Unreachable
    GitExited _ -> Unreachable
    GitOutputUnexpected _ -> Unreachable
