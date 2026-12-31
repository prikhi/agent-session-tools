{- | The @pr@ group's counts: each command's request count per run
('openRequests', 'readyRequests', 'bodyRequests',
'bodyCurrentRequests', 'filesRequests', 'updateRequests',
'finishRequests') and its exit list with what each exit means there
('openExitHelp', 'readyExitHelp', 'bodyExitHelp', 'filesExitHelp',
'updateExitHelp', 'finishExitHelp'), which the specs print (those of
"AgentSessionTools.Cli.Pull", and @finish@'s in
"AgentSessionTools.Cli.Internal.PullFinish"), which
"AgentSessionTools.Cli.Pull" re-exports, and which the suite ties
to the fakes' call counts and to the reports' exits. A name ending in
@Requests@ is a request count, the effects' convention.
-}
module AgentSessionTools.Cli.Internal.PullCounts
    ( openRequests
    , readyRequests
    , bodyRequests
    , bodyCurrentRequests
    , filesRequests
    , updateRequests
    , finishRequests
    , openExitHelp
    , readyExitHelp
    , bodyExitHelp
    , filesExitHelp
    , updateExitHelp
    , finishExitHelp
    ) where

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Git (fetchBranchesRequests)
import AgentSessionTools.Git.Push (pushBranchRequests)
import AgentSessionTools.Git.Worktree (fetchPullRefsRequests)
import AgentSessionTools.GitHub.Effect.Activity (getBranchesRequests)
import AgentSessionTools.GitHub.Effect.IssueWrites (replaceIssueBodyRequests)
import AgentSessionTools.GitHub.Effect.Issues (getIssueRequests)
import AgentSessionTools.GitHub.Effect.PullWrites (createPullRequests, markReadyRequests, replaceBodyRequests)
import AgentSessionTools.GitHub.Effect.Pulls
    ( getFilesRequests
    , getPullRequests
    , getPullWithMergeRequests
    , listMyOpenPullsRequests
    , listOpenPullsFromHeadRequests
    )


-- | The requests one @open@ run makes: the listing of open pull
-- requests from the branch (one request, never paged: one at most is
-- open from a head into a base), the post and the read-back.
openRequests :: Int
openRequests = listOpenPullsFromHeadRequests + createPullRequests + getPullRequests


-- | The requests one @ready@ run makes: the search (its argument is a
-- match count: one match, so one page, which holds up to 100 of the
-- user's open pull requests), the mutation and the read-back.
readyRequests :: Int
readyRequests = listMyOpenPullsRequests 1 + markReadyRequests + getPullRequests


-- | The requests one @body N FILE@ run makes when it posts: the read,
-- the replace and the read-back; the read alone when the body is
-- unchanged.
bodyRequests :: Int
bodyRequests = getPullRequests + replaceBodyRequests + getPullRequests


-- | The requests one @body N --current@ run makes: the read.
bodyCurrentRequests :: Int
bodyCurrentRequests = getPullRequests


-- | The requests one @files@ run makes on a pull request of up to 100
-- files: one page (its argument is a file count: one file, so one
-- page); each further 100 adds one.
filesRequests :: Int
filesRequests = getFilesRequests 1


-- | The requests one @update@ run makes with one pull request named,
-- merged and pushed: its read, the fetch and the push (the two git
-- calls that ask GitHub). A pull request skipped costs its read alone,
-- one shown its read and the fetch; each further one adds its read and,
-- when pushed, its push; under @--dry-run@ the push makes none; none
-- named adds the search, one request per 100 open pull requests.
updateRequests :: Int
updateRequests = getBranchesRequests + fetchBranchesRequests + pushBranchRequests


-- | The requests one @finish@ run makes with one pull request ticking
-- one issue: the pull request's read, the fetch (the git call that asks
-- GitHub), the issue's read, its write and its read-back. Each further
-- pull request adds its read; each further issue ticked adds its read,
-- its write and its read-back, an issue whose ticks are all present its
-- read alone; under @--dry-run@ an issue's write and read-back make
-- none; an issue a body names after @Part of@ is not read, so it adds
-- no request.
finishRequests :: Int
finishRequests =
    getPullWithMergeRequests + fetchPullRefsRequests + getIssueRequests + replaceIssueBodyRequests + getIssueRequests


-- | @open@'s exits with what each means here: every exit
-- 'AgentSessionTools.Pull.Types.pullOpenExit',
-- 'AgentSessionTools.Pull.Types.pullOpenRefusalExit' and, for a write
-- GitHub refused or a read-back that differs,
-- 'AgentSessionTools.Pull.Failure.pullErrorExit' produce is in this
-- list.
openExitHelp :: [(Exit, String)]
openExitHelp =
    writeExitHelp "the pull request opened and read back as planned, or a dry run reported the request" ""


-- | @ready@'s exits with what each means here: every exit
-- 'AgentSessionTools.Pull.Types.pullReadyExit',
-- 'AgentSessionTools.Pull.Types.pullReadyRefusalExit' and
-- 'AgentSessionTools.Pull.Failure.pullErrorExit' produce is in this
-- list.
readyExitHelp :: [(Exit, String)]
readyExitHelp =
    writeExitHelp "the draft marked ready and read back as ready, or a dry run reported the request" $
        ": not ours, not open, or no such pull request (the one search cannot tell a missing number from "
            <> "another's; no read of the number asks GitHub)"


-- | @body@'s exits with what each means here: every exit
-- 'AgentSessionTools.Pull.Types.pullBodyExit',
-- 'AgentSessionTools.Pull.Types.pullBodyCurrentExit',
-- 'AgentSessionTools.Pull.Types.pullBodyRefusalExit' and
-- 'AgentSessionTools.Pull.Failure.pullErrorExit' produce is in this
-- list.
bodyExitHelp :: [(Exit, String)]
bodyExitHelp =
    writeExitHelp
        ( "the body replaced and read back as planned, unchanged with nothing sent, read under --current, or a dry "
            <> "run reported the request"
        )
        ""


-- | @files@'s exits with what each means here: the one exit
-- 'AgentSessionTools.Pull.Types.pullFilesExit' produces is in this list.
filesExitHelp :: [(Exit, String)]
filesExitHelp = [(Done, "the files printed")]


-- | @update@'s exits with what each means here: every exit
-- 'AgentSessionTools.Pull.Update.Types.pullUpdateExit',
-- 'AgentSessionTools.Pull.Update.Types.pullUpdateRefusalExit' and, for
-- a failure after a merge, a push or a saved state file,
-- 'AgentSessionTools.Pull.Update.Types.pullUpdateErrorExit' produce is in
-- this list.
updateExitHelp :: [(Exit, String)]
updateExitHelp =
    [
        ( Done
        , "every pull request updated (pushed), up to date, skipped, or shown (what the base gained printed and "
            <> "saved, the next command merging and pushing it; a later show whose head part did not fit is "
            <> "neither, and the next call shows it again), or under --dry-run reported"
        )
    ,
        ( SubjectFailed
        , "a pull request's merge stopped on a conflict, git declined a merge, a commit the push would send holds "
            <> "a term, a push was refused, or HEAD has no merge base with the base here: its line says what to do"
        )
    ,
        ( Refused
        , "a pre-check refused before any write: a pull request not open, its head in another repository, no "
            <> "worktree holding its branch, or its worktree with a tracked change or a merge or a cherry-pick in "
            <> "progress (the stop lines name each)"
        )
    ,
        ( ReadBackDiffers
        , "a merge, a push or a state file saved, then a read, a write or a state file failed (a failed save "
            <> "prints the report first, FAIL naming the save; a failure after the fetch alone exits as that "
            <> "failure does): the stop line names every write made; check by hand the worktree's HEAD against "
            <> "origin/<head> and the state file; the next call fetches again and shows again when a tip or HEAD "
            <> "moved, else it merges or pushes on the show already saved"
        )
    ]


-- | @finish@'s exits with what each means here: every exit
-- 'AgentSessionTools.Pull.Finish.Types.pullFinishExit',
-- 'AgentSessionTools.Pull.Finish.Types.pullFinishRefusalExit' and
-- 'AgentSessionTools.Pull.Finish.Types.pullFinishErrorExit' produce,
-- beyond the usage and unreachable exits every command shares, is in
-- this list.
finishExitHelp :: [(Exit, String)]
finishExitHelp =
    [ (Done, "every pull request closed out, or, under --dry-run, its plan printed with no failed proof or held base")
    ,
        ( SubjectFailed
        , "a proof failed or could not be read, the base could not move, an earlier pull request of the run moved"
            <> " its head, or git exited nonzero on a write, the earlier writes standing: the pull request's line of"
            <> " the report says which"
        )
    ,
        ( Refused
        , "a pre-check refused, nothing written; or GitHub refused the first issue write, nothing written but the"
            <> " fetch's remote-tracking refs and FETCH_HEAD"
        )
    ,
        ( ReadBackDiffers
        , "a write made, then a read or a write that could not be made or read back: the stop line names every"
            <> " write made; a dry run never exits so"
        )
    ]


-- | The exits a writing command shares, with what done means for it and
-- the clause its refusal adds (empty for none).
writeExitHelp :: String -> String -> [(Exit, String)]
writeExitHelp done refused =
    [ (Done, done)
    ,
        ( Refused
        , "a pre-check refused before any write (the stop line names each"
            <> refused
            <> "), or GitHub refused the write; the stop line names the next command when one exists"
        )
    ,
        ( ReadBackDiffers
        , "written, but the read-back differs from the plan in the fields named: check the pull request by hand"
        )
    ]
