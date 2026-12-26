{- | The @pr update@ stop builders: why @update@ could not read, before a
write of the run or after one ('pullUpdateStop'), and why it refused
before any write ('pullUpdateRefusalStops'), each in the one stop-line
form of "AgentSessionTools.Render.Stop". After a merge, a push or a
saved state file the stop names every write made, with no next command;
a refusal names no next command, since each fix is the agent's call.
-}
module AgentSessionTools.Render.Stop.PullUpdate
    ( pullUpdateStop
    , pullUpdateRefusalStops
    ) where

import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Git
    ( GitExitedData (..)
    , GitFailure (..)
    , GitRead (ReadFetch)
    , InProgress (..)
    , StatusRow (..)
    , describeGitFailure
    , statusLetterChar
    )
import AgentSessionTools.Git.Push (describeGitPushFailure)
import AgentSessionTools.GitHub.Pull (PullState (..))
import AgentSessionTools.GitHub.Types (Branch (unBranch), numberText)
import AgentSessionTools.Profile (ProfileName)
import AgentSessionTools.Pull.Update.Types
    ( MergeRanData (..)
    , PullUpdateError (..)
    , RefusedPull (..)
    , UpdateFailure (..)
    , UpdateRefusal (..)
    , UpdateWrite (..)
    , WorktreeBusyData (..)
    , WorktreeChangedData (..)
    , usersWrite
    )
import AgentSessionTools.Render.Stop (Stop (..), doctorNext, gitHubStop, stateStop)


-- | @update@ could not read, for the command (as the stop prints it: @pr
-- update@) under the profile: GitHub, git (a fetch git refused among
-- them, with @doctor@ next), a state file, or git that could not run the
-- push (@doctor@ next). After a write of the user's ('usersWrite': a
-- merge, a push or a saved state file) the what says so and the why ends
-- naming every write made, in order, with no next command: the run wrote
-- and could not finish, so the writes are checked by hand. After the
-- fetch alone the stop is the failure's own, as its exit is.
pullUpdateStop :: Text -> Maybe ProfileName -> PullUpdateError -> Stop
pullUpdateStop command profile stopped
    | any usersWrite stopped.writes =
        let stop = failureStop stopped.failure
         in stop
                { what = "the run wrote, then " <> stop.what
                , why = stop.why <> "; written so far: " <> T.intercalate "; " (map writeWords stopped.writes)
                , next = Nothing
                }
    | otherwise = failureStop stopped.failure
  where
    failureStop = \case
        UpdateGitHubUnread failure -> gitHubStop command "GitHub could not be read" profile failure
        UpdateGitFailed failure ->
            Stop
                { command
                , what = if fetchFailed failure then "the fetch from origin failed" else "git could not answer"
                , site = "the checkout or a pull request's worktree"
                , why = describeGitFailure failure
                , next = Just $ doctorNext profile
                }
        UpdateStateUnusable failure -> stateStop command failure
        UpdatePushFailed failure ->
            Stop
                { command
                , what = "git could not run the push"
                , site = "a pull request's worktree"
                , why = describeGitPushFailure failure
                , next = Just $ doctorNext profile
                }
    -- A fetch git refused: git exited nonzero on it; its output is not
    -- parsed, so no other failure names it.
    fetchFailed = \case
        GitExited exited -> exited.read == ReadFetch
        GitOutputUnexpected _ -> False
        GitUnavailable _ -> False
    writeWords = \case
        FetchRan branches -> "the fetch of " <> T.intercalate ", " (map (.unBranch) $ NE.toList branches)
        MergeRan ran ->
            "the merge of origin/" <> ran.branch.unBranch <> " in the worktree of #" <> numberText ran.number
        PushRan number -> "the push of #" <> numberText number
        ShowSaved number -> "the state file of #" <> numberText number


-- | @update@ refused, one line per refusal in the order found, a worktree
-- with several tracked changes one line per row, for the command (as the
-- stop prints it: @pr update@), with no next command: each fix is the
-- agent's call (commit or stash, a @git worktree add@, a merge or a
-- cherry-pick finished or aborted). A pull request not open names its
-- state; a head in another repository names its branch; no worktree
-- names the branch to check out; a worktree with a tracked change names
-- its path and the row, as git's short status prints it; a merge or a
-- cherry-pick in progress names the worktree. From pull request 7's
-- worktree @\/wt@ with the rows @ M a@ and @M  b@ it is two lines, the
-- why of the first @the row  M a; commit or stash it, then update again@.
pullUpdateRefusalStops :: Text -> NonEmpty RefusedPull -> NonEmpty Stop
pullUpdateRefusalStops command = (>>= stopsOf)
  where
    stopsOf refused =
        let pull = "#" <> numberText refused.number
         in case refused.refusal of
                PullNotOpen state ->
                    pure
                        Stop
                            { command
                            , what = pull <> " is not open"
                            , site = "GitHub"
                            , why =
                                "it is "
                                    <> stateWord state
                                    <> "; an update brings the base into an open pull request's branch"
                            , next = Nothing
                            }
                ForkHead branch ->
                    pure
                        Stop
                            { command
                            , what = pull <> "'s head is in another repository"
                            , site = "GitHub"
                            , why =
                                "its branch "
                                    <> branch.unBranch
                                    <> " is a fork's, which this checkout's origin does not hold;"
                                    <> " update it from a clone of the fork"
                            , next = Nothing
                            }
                NoWorktree branch ->
                    pure
                        Stop
                            { command
                            , what =
                                "no worktree here has " <> pull <> "'s branch " <> branch.unBranch <> " checked out"
                            , site = "the checkout"
                            , why =
                                "the update merges in the pull request's own worktree;"
                                    <> " check the branch out in one (git worktree add); a worktree whose directory"
                                    <> " is gone counts as none (git worktree prune drops it; a locked one only after"
                                    <> " git worktree unlock)"
                            , next = Nothing
                            }
                WorktreeChanged changed ->
                    fmap
                        ( \row ->
                            Stop
                                { command
                                , what = pull <> "'s worktree has a tracked change"
                                , site = T.pack changed.worktree
                                , why = "the row " <> rowWords row <> "; commit or stash it, then update again"
                                , next = Nothing
                                }
                        )
                        changed.rows
                WorktreeBusy busy ->
                    pure
                        Stop
                            { command
                            , what = busyWords busy.inProgress <> " is in progress in " <> pull <> "'s worktree"
                            , site = T.pack busy.worktree
                            , why = "finish it or abort it first, then update again"
                            , next = Nothing
                            }
    stateWord = \case
        Open -> "open"
        Closed -> "closed"
        Merged -> "merged"
    rowWords row = T.pack [statusLetterChar row.index, statusLetterChar row.workTree] <> " " <> T.pack row.path
    busyWords = \case
        MergeInProgress -> "a merge"
        CherryPickInProgress -> "a cherry-pick"
