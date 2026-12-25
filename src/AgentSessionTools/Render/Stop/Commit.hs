{- | The @commit@ command's stop builders: one stop line per refusal
('commitRefusalStops', in the plan's order, none with a next command,
since each fix is the session's own edit), and the stop line of an
error ('commitStop'): a read git could not make, a message file or a
named path the disk would not give, with @doctor@ or no next command,
and a commit git made that could not be read back, with @git show
--stat HEAD@ in the checkout root as its next command. Each in the one
stop-line form of "AgentSessionTools.Render.Stop", whose 'renderStop'
folds the @what@, the @site@ and the @why@ as it folds any echoed text.
-}
module AgentSessionTools.Render.Stop.Commit
    ( commitRefusalStops
    , commitStop
    ) where

import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Commit.Types (CommitError (..), CommitRefusal (..), RenameHalfData (..), TermOnLine (..))
import AgentSessionTools.Files (FileFailure (..), describeFileProblem)
import AgentSessionTools.Git (InProgress (..), describeGitFailure)
import AgentSessionTools.GitNextCommand (gitNextCommand)
import AgentSessionTools.Private (renderTerm)
import AgentSessionTools.Profile (ProfileName)
import AgentSessionTools.Render.Stop (Stop (..), doctorNext)
import AgentSessionTools.Text (showText)


-- | One stop per refusal, for the command's text, the message file as
-- given and the checkout root. @commit@ refusing @notes.txt@, which git
-- does not track, in @/w@ prints @agent-session-tools: commit: nothing to
-- commit at notes.txt (/w); git does not track it and shows no change for
-- it: ignored, or not there; a removed directory's files are named one by
-- one, and a file of a nested repository or a submodule is committed
-- inside that repository.@
commitRefusalStops :: Text -> FilePath -> FilePath -> NonEmpty CommitRefusal -> NonEmpty Stop
commitRefusalStops command messageFile root = fmap $ \case
    MessageNotUtf8 offset ->
        stop "the message file is not UTF-8" file $ "its bytes stop being UTF-8 at offset " <> showText offset
    MessageEmpty -> stop "the message is empty" file "write the message first"
    MessageTermFound found ->
        stop "a private term in the message" (file <> ", line " <> showText found.line) $
            "the term " <> renderTerm found.term <> "; remove it"
    CommitBlocked MergeInProgress ->
        stop
            "a merge is in progress"
            checkout
            "git makes no commit of chosen paths during a merge; finish or abort it first"
    CommitBlocked CherryPickInProgress ->
        stop
            "a cherry-pick is in progress"
            checkout
            "git makes no commit of chosen paths during a cherry-pick; finish or abort it first"
    PathNotUnder given ->
        stop
            (path given <> " is absolute or climbs out of the checkout")
            checkout
            "name it from the working directory, as a path inside the checkout"
    PathGivenAsDirectory given ->
        stop
            (path given <> " names a directory")
            checkout
            ( "a closing / or /. names a directory to git: name a file without it, and a directory's files "
                <> "one by one"
            )
    PathIsDirectory directory ->
        stop
            (path directory <> " is a directory")
            checkout
            ( "name each file in it to commit, never the directory; a nested repository's files are committed "
                <> "inside it"
            )
    PathUnknown unknown ->
        stop
            ("nothing to commit at " <> path unknown)
            checkout
            ( "git does not track it and shows no change for it: ignored, or not there; a removed directory's "
                <> "files are named one by one, and a file of a nested repository or a submodule is committed "
                <> "inside that repository"
            )
    PathUnmerged unmerged -> stop (path unmerged <> " is unmerged") checkout "resolve it and stage it first"
    RemovalStagedPathOccupied removed ->
        stop
            (path removed <> "'s removal is staged and something is at its path")
            checkout
            "a commit by path reads the disk, so move it aside, commit, and move it back"
    RenameHalf half ->
        stop (path half.named <> " is one half of a rename") checkout $
            "name " <> path half.otherFromDirectory <> " too"
  where
    stop what site why = Stop {command, what, site, why, next = Nothing}
    file = T.pack messageFile
    checkout = T.pack root
    path = T.pack


-- | An error's stop line, for the command's text, the profile named on
-- the command line (which the @doctor@ next command carries) and the
-- checkout root. A commit git made that could not be read back reads
-- @agent-session-tools: commit: git made the commit, and it could not be
-- read back (/w); git exited 128 reading HEAD: ...; check it by hand.@,
-- then @next: git -C '/w' show --stat HEAD@.
commitStop :: Text -> Maybe ProfileName -> FilePath -> CommitError -> Stop
commitStop command profile root = \case
    CommitGitFailed failure ->
        Stop
            { command
            , what = "git could not answer"
            , site = T.pack root
            , why = describeGitFailure failure
            , next = Just $ doctorNext profile
            }
    MessageFileUnread failure ->
        Stop
            { command
            , what = "the message file could not be read"
            , site = T.pack failure.path
            , why = describeFileProblem failure.problem
            , next = Nothing
            }
    PathUnread failure ->
        Stop
            { command
            , what = "a named path could not be read"
            , site = T.pack failure.path
            , why = describeFileProblem failure.problem
            , next = Nothing
            }
    CommitUnreadBack failure ->
        Stop
            { command
            , what = "git made the commit, and it could not be read back"
            , site = T.pack root
            , why = describeGitFailure failure <> "; check it by hand"
            , next = Just $ gitNextCommand root ["show", "--stat", "HEAD"] []
            }
