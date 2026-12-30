{- | The @pr finish@ stop builders: why @finish@ could not read or write,
before a write of the run or after one ('pullFinishStop'), and why it
refused before any write ('pullFinishRefusalStops'), each in the one
stop-line form of "AgentSessionTools.Render.Stop". After a write the
stop names every write made; after a removal that took the tool's
working directory its next command is the @cd@ to the main checkout.
-}
module AgentSessionTools.Render.Stop.PullFinish
    ( pullFinishStop
    , pullFinishRefusalStops
    ) where

import Data.List.NonEmpty (NonEmpty (..))
import Data.Maybe (listToMaybe, mapMaybe)
import Data.Text (Text)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Files (FileFailure (..), PathKind (..), describeFileProblem)
import AgentSessionTools.Git (StatusRow (..), describeGitFailure, statusLetterChar)
import AgentSessionTools.Git.Worktree
    ( GitWorktreeFailure (..)
    , WorktreeExitedData (..)
    , WorktreeRead (ReadClosingFetch)
    , describeGitWorktreeFailure
    )
import AgentSessionTools.GitHub.Failure (WriteFailureClass (..), writeFailureClass)
import AgentSessionTools.GitHub.Issue (issueNumberText)
import AgentSessionTools.GitHub.Types (Branch (unBranch), NextCommand, PullNumber, numberText)
import AgentSessionTools.Profile (ProfileName)
import AgentSessionTools.Pull.Failure (pullBodyCurrentNext)
import AgentSessionTools.Pull.Finish.Render (cdNext)
import AgentSessionTools.Pull.Finish.Types
    ( BaseElsewhereData (..)
    , FinishFailure (..)
    , FinishRefusal (..)
    , FinishWrite (..)
    , PullFinishError (..)
    , RefusedFinish (..)
    , ScratchKindData (..)
    , ScratchSetting (..)
    , TickElsewhereData (..)
    , TickSeveralData (..)
    , TickWordsData (..)
    , TickWriteData (..)
    , UntrackedData (..)
    , WorktreePathData (..)
    , WorktreeRowData (..)
    )
import AgentSessionTools.Render.Stop (Stop (..), doctorNext, gitHubStop)
import AgentSessionTools.Text (plainText, showText)
import AgentSessionTools.Watch.Types (WaitSettings (..), WakeRule (DecisionsOnly), watchWaitSetNext)


-- | @finish@ could not read or write, for the command (as the stop
-- prints it: @pr finish@) under the profile: GitHub (a read, or an
-- issue's write by what GitHub did with it), an issue read back without
-- its ticks, git (a refused fetch among it, @doctor@ next), or a scratch
-- file. After a write the what says so and the why ends naming every
-- write made, in order, with no next command but the @cd@ line when a
-- removal took the tool's working directory.
pullFinishStop :: Text -> Maybe ProfileName -> PullFinishError -> Stop
pullFinishStop command profile stopped
    | null stopped.writes = withCd $ failureStop stopped.failure
    | otherwise =
        let stop = failureStop stopped.failure
         in withCd
                stop
                    { what = "the run wrote, then " <> stop.what
                    , why = stop.why <> "; written so far: " <> T.intercalate "; " (map writeWords stopped.writes)
                    , next = Nothing
                    }
  where
    withCd stop = maybe stop (\root -> stop {next = Just $ cdNext root}) stopped.cd
    failureStop = \case
        FinishGitHubUnread failure -> gitHubStop command "GitHub could not be read" profile failure
        FinishTickWriteFailed written ->
            gitHubStop command (writeWhat written) profile written.failure
        FinishTickReadBack issue ->
            Stop
                { command
                , what = "#" <> issueNumberText issue <> " read back without every tick"
                , site = "GitHub"
                , why =
                    "its body was replaced, then read back otherwise (another writer, or GitHub's own edit);"
                        <> " check its task list by hand"
                , next = Nothing
                }
        FinishGitFailed failure ->
            Stop
                { command
                , what = "git could not answer"
                , site = "the main checkout"
                , why = describeGitFailure failure
                , next = Just $ doctorNext profile
                }
        FinishWorktreeGitFailed failure ->
            Stop
                { command
                , what = if fetchFailed failure then "the fetch from origin failed" else "git could not answer"
                , site = "the main checkout or a pull request's worktree"
                , why = describeGitWorktreeFailure failure
                , next = Just $ doctorNext profile
                }
        FinishFileFailed failure ->
            Stop
                { command
                , what = "a scratch file could not be copied or removed"
                , site = T.pack failure.path
                , why = describeFileProblem failure.problem
                , next = Nothing
                }
        FinishFileStayed path ->
            Stop
                { command
                , what = "a scratch file is still there after its removal"
                , site = T.pack path
                , why = "its copy was made; remove it by hand, then finish again"
                , next = Nothing
                }
    writeWhat written = case writeFailureClass written.failure of
        WriteRefused -> "GitHub refused the write of #" <> issueNumberText written.issue
        WriteNotTaken ->
            "GitHub would not take the write of #" <> issueNumberText written.issue <> "; nothing was written"
        WriteUnanswered ->
            "GitHub did not answer the write of #" <> issueNumberText written.issue <> "; it may have landed"
    fetchFailed = \case
        WorktreeGitExited exited -> exited.read == ReadClosingFetch
        WorktreeOutputUnexpected _ -> False
        WorktreeGitUnavailable _ -> False
    writeWords = \case
        TicksWritten issue -> "the ticks of #" <> issueNumberText issue
        ScratchCopied copy -> "the copy " <> T.pack copy
        ScratchRemoved path -> "the removal of " <> T.pack path
        WorktreeRemoved path -> "the worktree " <> T.pack path <> " removed"
        MainSwitched base -> "the main checkout switched to " <> base.unBranch
        BranchDeleted branch -> "the branch " <> branch.unBranch <> " deleted"
        BaseMoved base -> "the base " <> base.unBranch <> " moved"


-- | @finish@ refused, one line per refusal in the order found, for the
-- command (as the stop prints it: @pr finish@), then one next line, the
-- first refusal's that has one: @watch N --wait@ for a pull request
-- still open, @pr body N --current@ for a @Ticks:@ line to mend, under
-- the profile. From pull request 7 still open the line's why is @a
-- close-out follows the merge; watch it until it merges@, then @next:
-- agent-session-tools watch 7 --wait@.
pullFinishRefusalStops :: Text -> Maybe ProfileName -> NonEmpty RefusedFinish -> NonEmpty Stop
pullFinishRefusalStops command profile refusals = case NE.reverse stops of
    lastStop :| earlier -> NE.fromList $ reverse earlier <> [lastStop {next = firstNext}]
  where
    stops = fmap stopOf refusals
    firstNext = listToMaybe $ mapMaybe nextOf $ NE.toList refusals
    nextOf refused = case refused.refusal of
        PullStillOpen ->
            Just $ watchWaitSetNext profile [refused.number] WaitSettings {bound = Nothing, wake = DecisionsOnly}
        TickMatchesNone _ -> Just $ bodyNext refused.number
        TickMatchesSeveral _ -> Just $ bodyNext refused.number
        TickTakenElsewhere _ -> Just $ bodyNext refused.number
        PullClosedUnmerged -> Nothing
        HeadInOtherRepository _ -> Nothing
        LinkedTrackedChange _ -> Nothing
        UnnamedUntracked _ -> Nothing
        ScratchNotAFile _ -> Nothing
        SubmoduleCheckedOut _ -> Nothing
        WorktreeLocked _ -> Nothing
        MainTrackedChange _ -> Nothing
        BaseInLinkedWorktree _ -> Nothing
    bodyNext :: PullNumber -> NextCommand
    bodyNext = pullBodyCurrentNext profile
    stopOf refused =
        let pull = "#" <> numberText refused.number
            stop what site why = Stop {command, what, site, why, next = Nothing}
         in case refused.refusal of
                PullStillOpen ->
                    stop (pull <> " is still open") "GitHub" "a close-out follows the merge; watch it until it merges"
                PullClosedUnmerged ->
                    stop
                        (pull <> " was closed without merging")
                        "GitHub"
                        "a pull request closed unmerged keeps its worktree and its branch"
                HeadInOtherRepository branch ->
                    stop
                        (pull <> "'s head is in another repository")
                        "GitHub"
                        ("its branch " <> branch.unBranch <> " is a fork's, which this checkout's origin does not hold")
                LinkedTrackedChange changed ->
                    stop
                        (pull <> "'s worktree has a tracked change")
                        (T.pack changed.worktree)
                        ("the row " <> rowWords changed.row <> "; commit or stash it, then finish again")
                UnnamedUntracked untracked ->
                    stop
                        ( pull
                            <> "'s worktree has an untracked file no scratch pattern names: "
                            <> T.pack untracked.path
                        )
                        (T.pack untracked.worktree)
                        (untrackedWhy untracked.setting)
                ScratchNotAFile named ->
                    stop
                        (pull <> "'s worktree has a scratch-named path that is not a file: " <> T.pack named.path)
                        (T.pack named.worktree)
                        ( "it is "
                            <> kindWords named.kind
                            <> "; only a plain or an executable file is copied aside, so move it out"
                        )
                SubmoduleCheckedOut checked ->
                    stop
                        (pull <> "'s worktree has the submodule " <> T.pack checked.path <> " checked out")
                        (T.pack checked.worktree)
                        ( "git removes such a worktree only with --force, which the tool never gives;"
                            <> " git submodule deinit it, then finish again"
                        )
                WorktreeLocked path ->
                    stop
                        (pull <> "'s worktree is locked")
                        (T.pack path)
                        ( "git refuses to remove a locked worktree; git worktree unlock it if the lock is yours,"
                            <> " then finish again"
                        )
                MainTrackedChange changed ->
                    stop
                        ("the main checkout, which has " <> pull <> "'s branch, has a tracked change")
                        (T.pack changed.worktree)
                        ("the row " <> rowWords changed.row <> "; commit or stash it, then finish again")
                BaseInLinkedWorktree elsewhere ->
                    stop
                        ("the base " <> elsewhere.base.unBranch <> " is checked out in a linked worktree")
                        (T.pack elsewhere.worktree)
                        ( "the main checkout has "
                            <> pull
                            <> "'s branch and cannot switch to the base while another worktree has it"
                        )
                TickMatchesNone named ->
                    stop
                        (pull <> "'s Ticks line for #" <> issueNumberText named.issue <> " opens no box")
                        "GitHub"
                        ( "no box of #"
                            <> issueNumberText named.issue
                            <> " starts with "
                            <> quotedWords named.words
                            <> "; mend the line in the body"
                        )
                TickMatchesSeveral named ->
                    stop
                        (pull <> "'s Ticks line for #" <> issueNumberText named.issue <> " opens several boxes")
                        "GitHub"
                        ( "the boxes on lines "
                            <> T.intercalate ", " (map showText named.lineNumbers)
                            <> " start with "
                            <> quotedWords named.words
                            <> "; name more of the box's words"
                        )
                TickTakenElsewhere taken ->
                    stop
                        (pull <> " names a box of #" <> issueNumberText taken.issue <> " ticked already")
                        "GitHub"
                        ( "line "
                            <> showText taken.lineNumber
                            <> " reads "
                            <> plainText (T.dropWhileEnd (== '\r') taken.line)
                            <> ", which does not end with ("
                            <> pull
                            <> "); drop its Ticks line or name another box"
                        )
    untrackedWhy = \case
        PatternsInUse ->
            "the worktree's removal would take it unread; move it out, or name it in the profile's [scratch] patterns"
        NoPatternInUse ->
            "the profile in use has no [scratch] table, so no untracked file is a scratch file;"
                <> " move it out, or add the table"
    rowWords row = T.pack [statusLetterChar row.index, statusLetterChar row.workTree] <> " " <> T.pack row.path
    quotedWords opening = "\"" <> plainText opening <> "\""
    kindWords = \case
        LinkPath -> "a symbolic link"
        DirectoryPath -> "a directory"
        OtherPath -> "a socket, a named pipe or a device"
        ExecutablePath -> "an executable file"
        PlainPath -> "a plain file"
