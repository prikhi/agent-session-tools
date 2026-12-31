{-# LANGUAGE TypeFamilies #-}

{- | Closing out a merged pull request through git (the close-out: what
@pr finish@ does in this checkout for a merged pull request): the
'GitWorktree' effect, the close-out's git work, its reads and its writes
together as a local effect holds them, run over the 'Process' effect as
"AgentSessionTools.Git.Push" is. Its name is the worktrees', the subject
of most of its operations; it also holds the fetch, the ref reads, the
switches, the branch's deletion and the base's moves. The reads: the
worktrees, as the main checkout and the linked ones, each with whether
it is locked ('WorktreeList'); the commit a 'Revision' names (a local
branch, a remote-tracking branch, a commit by id), 'Nothing' when it is
not here; a worktree's status rows with its ignored entries; the
gitlinks of a worktree's index; and the commits a branch's tip holds
that another commit lacks. The fetch: one pruning fetch for every pull
request of the run, its refspecs 'pullFetchRefspecs' over each pull
request's 'PullFetchRefs', both in
"AgentSessionTools.Git.Internal.Arguments" and re-exported here; its
count toward the request count is 'fetchPullRefsRequests'. The writes:
a linked worktree removed, a worktree switched to a branch (one there,
or one made at its remote-tracking branch), a branch deleted, the branch
a worktree has checked out fast-forwarded, and the ref of a branch no
worktree has checked out moved to a new commit only while it still
points at the old one. git exiting nonzero on a write is the write's
answer ('GitWriteExit', imported from "AgentSessionTools.Git"), not a
failure: git declines it. Why git gave no answer is
'GitWorktreeFailure', its line 'describeGitWorktreeFailure' and its exit
'gitWorktreeFailureExit'. The parsers are
"AgentSessionTools.Git.Internal.Output"'s.
-}
module AgentSessionTools.Git.Worktree
    ( GitWorktree (..)
    , listWorktrees
    , revisionCommit
    , statusWithIgnored
    , gitlinkPaths
    , aheadCommits
    , fetchPullRefs
    , removeWorktree
    , switchToBranch
    , switchToNewBranch
    , deleteBranch
    , fastForwardBranch
    , moveBranchRef

      -- * What the reads take and answer
    , WorktreeList (..)
    , Worktree (..)
    , WorktreeLock (..)
    , Revision (..)
    , revisionArgument
    , PullFetchRefs (..)
    , pullFetchRefspecs

      -- * Failures
    , GitWorktreeFailure (..)
    , WorktreeExitedData (..)
    , WorktreeUnexpectedData (..)
    , WorktreeRead (..)
    , describeGitWorktreeFailure
    , gitWorktreeFailureExit

      -- * The interpreter
    , runGitWorktreeProcess

      -- * The request count
    , fetchPullRefsRequests
    ) where

import Data.Bifunctor (first)
import Data.Functor (void)
import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)

import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Git.Internal.Answer (GitWriteExit, unpromptedEnvironment, writeAnswer)
import AgentSessionTools.Git.Internal.Arguments (PullFetchRefs (..), pullFetchRefspecs, remoteRef)
import AgentSessionTools.Git.Internal.Output
    ( RangeCommit
    , Worktree (..)
    , WorktreeList (..)
    , WorktreeLock (..)
    , parseGitlinks
    , parseRangeCommits
    , parseWorktreeList
    )
import AgentSessionTools.Git.Internal.Status (StatusRow, parseStatusRows)
import AgentSessionTools.GitHub.Types
    ( Branch (unBranch)
    , NonZeroExit (unNonZeroExit)
    , Sha (unSha)
    , parseSha
    )
import AgentSessionTools.Process
    ( Argv (..)
    , Finished (..)
    , Process
    , ProcessFailure
    , ProgramExit (..)
    , describeProcessFailure
    , runProgram
    , runProgramIn
    )
import AgentSessionTools.Text (decodeLenient, firstLine, showText)


-- | The git reads and writes of a merged pull request's close-out.
data GitWorktree :: Effect where
    -- | The worktrees of the repository a directory is in: the main
    -- checkout and the linked ones.
    ListWorktrees :: FilePath -> GitWorktree m (Either GitWorktreeFailure WorktreeList)
    -- | The commit a revision names, if it is here.
    RevisionCommit :: FilePath -> Revision -> GitWorktree m (Either GitWorktreeFailure (Maybe Sha))
    -- | A worktree's status rows, each untracked file and each ignored
    -- entry listed.
    StatusWithIgnored :: FilePath -> GitWorktree m (Either GitWorktreeFailure [StatusRow])
    -- | The gitlinks of a worktree's index, by their paths from its root.
    GitlinkPaths :: FilePath -> GitWorktree m (Either GitWorktreeFailure [FilePath])
    -- | The commits the second commit holds that the first lacks, run in
    -- the directory's repository.
    AheadCommits :: FilePath -> Sha -> Sha -> GitWorktree m (Either GitWorktreeFailure [RangeCommit])
    -- | The one pruning fetch of every pull request's base, head and pull
    -- ref, run in the directory's repository.
    FetchPullRefs :: FilePath -> NonEmpty PullFetchRefs -> GitWorktree m (Either GitWorktreeFailure ())
    -- | Remove the linked worktree at the second path, run from the first,
    -- the main checkout.
    RemoveWorktree :: FilePath -> FilePath -> GitWorktree m (Either GitWorktreeFailure GitWriteExit)
    -- | Switch the worktree at the directory to a local branch.
    SwitchToBranch :: FilePath -> Branch -> GitWorktree m (Either GitWorktreeFailure GitWriteExit)
    -- | Switch the worktree at the directory to a new local branch at its
    -- remote-tracking branch.
    SwitchToNewBranch :: FilePath -> Branch -> GitWorktree m (Either GitWorktreeFailure GitWriteExit)
    -- | Delete a local branch.
    DeleteBranch :: FilePath -> Branch -> GitWorktree m (Either GitWorktreeFailure GitWriteExit)
    -- | Fast-forward the branch the worktree at the directory has checked
    -- out, the branch named, to its remote-tracking branch.
    FastForwardBranch :: FilePath -> Branch -> GitWorktree m (Either GitWorktreeFailure GitWriteExit)
    -- | Move the ref of a branch no worktree has checked out to the new
    -- commit (the first 'Sha') while it still points at the old one (the
    -- second).
    MoveBranchRef :: FilePath -> Branch -> Sha -> Sha -> GitWorktree m (Either GitWorktreeFailure GitWriteExit)


type instance DispatchOf GitWorktree = Dynamic


-- | The worktrees of the repository the directory is in, as git lists
-- them: the main checkout, the first git lists (git-worktree(1), LIST
-- OUTPUT FORMAT: "The main worktree is listed first"), and the linked
-- ones, each with its branch and its lock; a worktree git marks prunable
-- (its directory gone) is left out, and a listing with no worktree is a
-- failure.
listWorktrees :: (GitWorktree :> es) => FilePath -> Eff es (Either GitWorktreeFailure WorktreeList)
listWorktrees = send . ListWorktrees


-- | The commit the revision names in the repository the directory is
-- in; 'Nothing' when the ref is not there or the commit is not in this
-- clone.
revisionCommit :: (GitWorktree :> es) => FilePath -> Revision -> Eff es (Either GitWorktreeFailure (Maybe Sha))
revisionCommit root revision = send $ RevisionCommit root revision


-- | The status rows of the worktree at the path: every tracked change,
-- each untracked file a row of its own, and each ignored entry
-- (@!!@) as git's matching listing names it: a directory a pattern names
-- one row, each file a pattern names a row of its own.
statusWithIgnored :: (GitWorktree :> es) => FilePath -> Eff es (Either GitWorktreeFailure [StatusRow])
statusWithIgnored = send . StatusWithIgnored


-- | The gitlinks of the index of the worktree at the path, each by its
-- path from the worktree's root, read from @git ls-files --stage@ (mode
-- 160000, git-ls-files(1)): a submodule's entry, whether or not
-- @.gitmodules@ names it, where @git submodule status@ fails on a
-- gitlink with no such entry. Whether one is checked out is the caller's
-- read of a @.git@ entry at its path.
gitlinkPaths :: (GitWorktree :> es) => FilePath -> Eff es (Either GitWorktreeFailure [FilePath])
gitlinkPaths = send . GitlinkPaths


-- | Every commit the tip (the second 'Sha') holds that the first commit
-- lacks, newest first, by @git log \<from\>..\<tip\>@ (git-log(1), every
-- parent followed), run in the directory's repository.
aheadCommits :: (GitWorktree :> es) => FilePath -> Sha -> Sha -> Eff es (Either GitWorktreeFailure [RangeCommit])
aheadCommits root from tip = send $ AheadCommits root from tip


-- | One fetch from @origin@ for all the pull requests of the run, its
-- refspecs 'pullFetchRefspecs', with @--prune --no-tags@, git's own
-- terminal prompt off and no terminal on stdin (ssh or an askpass
-- program may still prompt): each base's and each head's branches, every
-- branch whose name begins with that name, fetched into their
-- remote-tracking refs, each such ref the remote no longer has pruned,
-- and each pull ref's commit brought into the clone. It writes the
-- remote-tracking refs and @FETCH_HEAD@ alone, and answers as a read
-- does: nothing, or, when git exits nonzero, a failure with git's line.
fetchPullRefs :: (GitWorktree :> es) => FilePath -> NonEmpty PullFetchRefs -> Eff es (Either GitWorktreeFailure ())
fetchPullRefs root fetches = send $ FetchPullRefs root fetches


-- | Remove the linked worktree at the second path (@git worktree remove
-- \<path\>@, never @--force@, git-worktree(1)), run from the first, the
-- main checkout. git declines a worktree with a tracked change, an
-- untracked file, a checked-out submodule or a lock. A removal git makes
-- takes the worktree's ignored entries with it.
removeWorktree :: (GitWorktree :> es) => FilePath -> FilePath -> Eff es (Either GitWorktreeFailure GitWriteExit)
removeWorktree root path = send $ RemoveWorktree root path


-- | Switch the worktree at the directory to the local branch (@git
-- switch \<branch\>@, git-switch(1)).
switchToBranch :: (GitWorktree :> es) => FilePath -> Branch -> Eff es (Either GitWorktreeFailure GitWriteExit)
switchToBranch root branch = send $ SwitchToBranch root branch


-- | Switch the worktree at the directory to a new local branch made at
-- its remote-tracking branch (@git switch --no-track -c \<branch\>
-- refs/remotes/origin/\<branch\>@, git-switch(1)). @--no-track@ sets up
-- no upstream, where a full clone's default (git-config(1),
-- @branch.autoSetupMerge@) would set one, so a single-branch clone and a
-- full clone end alike.
switchToNewBranch :: (GitWorktree :> es) => FilePath -> Branch -> Eff es (Either GitWorktreeFailure GitWriteExit)
switchToNewBranch root branch = send $ SwitchToNewBranch root branch


-- | Delete the local branch (@git branch -D \<branch\>@,
-- git-branch(1)), whatever git's own merged check says: the caller has
-- shown the branch's commits are on the base. git declines a branch a
-- worktree has checked out, and one that is not there.
deleteBranch :: (GitWorktree :> es) => FilePath -> Branch -> Eff es (Either GitWorktreeFailure GitWriteExit)
deleteBranch root branch = send $ DeleteBranch root branch


-- | Fast-forward the branch the worktree at the directory has checked
-- out to @refs/remotes/origin/\<branch\>@ (@git merge --ff-only@,
-- git-merge(1)); git declines when the branch has diverged. git merges
-- into whatever the worktree has checked out, so the caller names the
-- branch that worktree has; the argument names only the remote-tracking
-- ref merged.
fastForwardBranch :: (GitWorktree :> es) => FilePath -> Branch -> Eff es (Either GitWorktreeFailure GitWriteExit)
fastForwardBranch root branch = send $ FastForwardBranch root branch


-- | Move the ref of a branch no worktree has checked out to the new
-- commit, the first 'Sha', only while it still points at the old one,
-- the second, the tip the caller read before (@git update-ref
-- refs/heads/\<branch\> \<new\> \<old\>@, git-update-ref(1)): git
-- declines when the ref points elsewhere, the old commit being the one
-- check made, so the caller has shown the new commit to be ahead of the
-- old.
moveBranchRef
    :: (GitWorktree :> es) => FilePath -> Branch -> Sha -> Sha -> Eff es (Either GitWorktreeFailure GitWriteExit)
moveBranchRef root branch new old = send $ MoveBranchRef root branch new old


-- | What a revision read names.
data Revision
    = -- | A local branch, @refs/heads/\<branch\>@.
      LocalBranch Branch
    | -- | A remote-tracking branch, @refs/remotes/origin/\<branch\>@.
      RemoteBranch Branch
    | -- | A commit by its id.
      CommitById Sha
    deriving stock (Eq, Show)


-- | The revision as @rev-parse@ reads it, peeled to a commit
-- (git-rev-parse(1), @\<rev\>^{commit}@), the full ref name so a branch
-- named like a sha or like another ref reads as the branch. From
-- @RemoteBranch main@ it is @refs/remotes/origin/main^{commit}@.
revisionArgument :: Revision -> Text
revisionArgument =
    (<> "^{commit}") . \case
        LocalBranch branch -> "refs/heads/" <> branch.unBranch
        RemoteBranch branch -> remoteRef branch
        CommitById sha -> sha.unSha


-- | Why git gave no answer to a close-out's read, its fetch or a write:
-- a write git ran and declined is the write's own answer
-- ('GitWriteExit'), so a write fails with 'WorktreeGitUnavailable' alone.
data GitWorktreeFailure
    = -- | git could not run.
      WorktreeGitUnavailable ProcessFailure
    | -- | git exited nonzero on a read, or on the fetch.
      WorktreeGitExited WorktreeExitedData
    | -- | What git printed on a read, or on the fetch, could not be parsed.
      WorktreeOutputUnexpected WorktreeUnexpectedData
    deriving stock (Eq, Show)


-- | A read, or the fetch, git exited nonzero on.
data WorktreeExitedData = WorktreeExitedData
    { read :: WorktreeRead
    -- ^ Which read, or the fetch.
    , code :: NonZeroExit
    -- ^ Its exit code.
    , line :: Text
    -- ^ The first non-empty line git wrote to stderr, echoed as it is;
    -- @(no message)@ when there is none.
    }
    deriving stock (Eq, Show)


-- | A read, or the fetch, whose output could not be parsed.
data WorktreeUnexpectedData = WorktreeUnexpectedData
    { read :: WorktreeRead
    -- ^ Which read, or the fetch.
    , why :: Text
    -- ^ What the parser refused.
    }
    deriving stock (Eq, Show)


-- | Which read failed; the fetch is among them, since it answers as a
-- read does: nothing, or git's line on a nonzero exit.
data WorktreeRead
    = -- | The worktrees.
      ReadListedWorktrees
    | -- | A revision's commit.
      ReadRevision
    | -- | The status rows with the ignored entries.
      ReadStatusWithIgnored
    | -- | The gitlinks of a worktree's index.
      ReadGitlinks
    | -- | The commits a branch is ahead by.
      ReadAheadCommits
    | -- | The close-out's fetch.
      ReadPullFetch
    deriving stock (Eq, Show, Bounded, Enum)


-- | One line: the read that failed and how, or, when git could not run,
-- the process failure's own line. From the fetch's exit 128 with
-- @fatal: x@ it is @git exited 128 fetching from origin: fatal: x@.
describeGitWorktreeFailure :: GitWorktreeFailure -> Text
describeGitWorktreeFailure = \case
    WorktreeGitUnavailable failure -> describeProcessFailure failure
    WorktreeGitExited exited ->
        "git exited " <> showText exited.code.unNonZeroExit <> " " <> reading exited.read <> ": " <> exited.line
    WorktreeOutputUnexpected unexpected ->
        "git printed something unexpected " <> reading unexpected.read <> ": " <> unexpected.why
  where
    reading = \case
        ReadListedWorktrees -> "listing the worktrees"
        ReadRevision -> "reading a commit"
        ReadStatusWithIgnored -> "reading the status with the ignored entries"
        ReadGitlinks -> "listing the index's gitlinks"
        ReadAheadCommits -> "listing the commits a branch is ahead by"
        ReadPullFetch -> "fetching from origin"


-- | Every failure exits 'Unreachable': a read or a write the tool could
-- not make.
gitWorktreeFailureExit :: GitWorktreeFailure -> Exit
gitWorktreeFailureExit = \case
    WorktreeGitUnavailable _ -> Unreachable
    WorktreeGitExited _ -> Unreachable
    WorktreeOutputUnexpected _ -> Unreachable


-- | The real git, @git -C \<directory\> ...@ through the Process effect;
-- the fetch in 'unpromptedEnvironment'.
runGitWorktreeProcess :: (Process :> es) => Eff (GitWorktree : es) a -> Eff es a
runGitWorktreeProcess = interpret_ $ \case
    -- git-worktree(1), PORCELAIN FORMAT: -z ends each field with NUL.
    ListWorktrees root ->
        (>>= parsed ReadListedWorktrees parseWorktreeList)
            <$> readOf ReadListedWorktrees root ["worktree", "list", "--porcelain", "-z"]
    -- git-rev-parse(1): --verify --quiet exits 1, silently, when the
    -- revision names nothing here.
    RevisionCommit root revision ->
        (>>= commitOrNone)
            <$> run root ["rev-parse", "--verify", "--quiet", revisionArgument revision]
    -- --untracked-files=all lists each untracked file; --ignored=matching
    -- lists each ignored entry as a pattern matches it, a directory a
    -- pattern names one row (git-status(1)); status.renames and
    -- --ignore-submodules=none as the Git interpreter's status read.
    StatusWithIgnored path ->
        (>>= parsed ReadStatusWithIgnored parseStatusRows)
            <$> readOf
                ReadStatusWithIgnored
                path
                [ "-c"
                , "status.renames=true"
                , "status"
                , "--porcelain=v1"
                , "-z"
                , "--untracked-files=all"
                , "--ignored=matching"
                , "--ignore-submodules=none"
                ]
    GitlinkPaths path ->
        (>>= parsed ReadGitlinks parseGitlinks) <$> readOf ReadGitlinks path ["ls-files", "-z", "--stage"]
    AheadCommits root from tip ->
        (>>= parsed ReadAheadCommits parseRangeCommits)
            <$> readOf
                ReadAheadCommits
                root
                ["-c", "log.showSignature=false", "log", "-z", "--format=%H %s", from.unSha <> ".." <> tip.unSha, "--"]
    FetchPullRefs root fetches ->
        (>>= void . mustExitZero ReadPullFetch)
            <$> runUnprompted root (["fetch", "--prune", "--no-tags", "origin"] <> pullFetchRefspecs fetches)
    RemoveWorktree root path -> written <$> run root ["worktree", "remove", T.pack path]
    SwitchToBranch root branch -> written <$> run root ["switch", branch.unBranch]
    SwitchToNewBranch root branch ->
        written <$> run root ["switch", "--no-track", "-c", branch.unBranch, remoteRef branch]
    DeleteBranch root branch -> written <$> run root ["branch", "-D", branch.unBranch]
    FastForwardBranch root branch -> written <$> run root ["merge", "--ff-only", remoteRef branch]
    MoveBranchRef root branch new old ->
        written <$> run root ["update-ref", "refs/heads/" <> branch.unBranch, new.unSha, old.unSha]
  where
    written = fmap writeAnswer
    readOf which root arguments = (>>= mustExitZero which) <$> run root arguments
    mustExitZero which finished = case finished.exit of
        ExitedZero -> Right $ decodeLenient finished.stdout
        ExitedNonZero code -> Left $ exited which code finished.stderr
    commitOrNone finished = case finished.exit of
        ExitedZero -> Just <$> parsed ReadRevision parseSha (firstLine $ decodeLenient finished.stdout)
        ExitedNonZero code
            | code.unNonZeroExit == 1 -> Right Nothing
            | otherwise -> Left $ exited ReadRevision code finished.stderr
    run root arguments =
        first WorktreeGitUnavailable <$> runProgram Argv {program = "git", arguments = "-C" : T.pack root : arguments}
    runUnprompted root arguments =
        first WorktreeGitUnavailable
            <$> runProgramIn unpromptedEnvironment Argv {program = "git", arguments = "-C" : T.pack root : arguments}
    parsed which parse = first (\why -> WorktreeOutputUnexpected WorktreeUnexpectedData {read = which, why}) . parse
    exited which code err = WorktreeGitExited WorktreeExitedData {read = which, code, line = errorLine err}
    errorLine out = case filter (not . T.null) $ T.lines $ decodeLenient out of
        line : _ -> line
        [] -> "(no message)"


-- | The git runs that reach the remote in one 'fetchPullRefs', the count
-- it adds to the request count: one per call, whatever the pull requests
-- named. The transport's HTTP requests are not counted.
fetchPullRefsRequests :: Int
fetchPullRefsRequests = 1
