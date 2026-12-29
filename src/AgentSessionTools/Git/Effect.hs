{-# LANGUAGE TypeFamilies #-}

{- | The git operations: the 'Git' effect and one function per operation
that sends it. The reads of a checkout (its root, a directory's path
under it, the origin URL, @HEAD@, the branch, where a branch stands on
the remote, the status rows, the tracked entries, an operation in
progress, the named paths that differ from @HEAD@, the merge base with
a base branch, and the commits, the added lines and the added files
since it, one commit's paths and its message); the reads an update of
a pull request's branch makes (the worktrees, a remote-tracking
branch's tip, whether one commit is an ancestor of another, the merge
base of two commits, the paths a diff of two commits changes, the
first-parent commits of a range, a diff's hunks, a file at a commit,
the commits a head holds that no remote-tracking ref of @origin@ holds,
with their messages or their subjects), and
the fetch of named branches, a read of the remote that writes the
remote-tracking refs, with the number of requests it makes
('fetchBranchesRequests'); the two writes a commit of chosen paths
makes; the merge of a remote-tracking branch, an update's local
write; and the three writes of a worktree of the tool's own (a detached
worktree added, its tracked files reset to a commit, its untracked
files cleaned). The push
is "AgentSessionTools.Git.Push"'s. The
interpreter is "AgentSessionTools.Git"'s, which re-exports all of this.
-}
module AgentSessionTools.Git.Effect
    ( Git (..)
    , checkoutRoot
    , directoryPrefix
    , originUrl
    , headSha
    , currentBranch
    , branchStanding
    , statusRows
    , statusRowsEachFile
    , trackedFiles
    , partialCommitBlock
    , changedFromHead
    , mergeBase
    , commitsSince
    , addedLinesSince
    , addedFilesSince
    , pathsOfCommit
    , messageOfCommit
    , stagePaths
    , commitOnly
    , worktrees
    , fetchBranches
    , remoteTip
    , isAncestor
    , mergeBaseOf
    , changedNames
    , rangeCommits
    , diffHunks
    , fileAt
    , commitsBeyond
    , subjectsBeyond
    , mergeRemote
    , worktreeAddDetached
    , resetHard
    , cleanUntracked
    , fetchBranchesRequests
    ) where

import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, (:>))
import Effectful.Dispatch.Dynamic (send)

import AgentSessionTools.Git.Failure (GitFailure)
import AgentSessionTools.Git.Internal.Answer (GitWriteExit)
import AgentSessionTools.Git.Internal.Diff (Hunk)
import AgentSessionTools.Git.Internal.Output
    ( AddedLine
    , BaseRef
    , Commit
    , InProgress
    , RangeCommit
    , RemoteStanding
    , TrackedFile
    , Worktree
    )
import AgentSessionTools.Git.Internal.Status (StatusRow)
import AgentSessionTools.GitHub.Types (Branch, Sha)


-- | The git reads, the local writes of a commit of chosen paths and of
-- an update of a branch, and the three writes of a worktree of the
-- tool's own (its add, its reset and its clean).
data Git :: Effect where
    -- | The checkout root of a directory.
    CheckoutRoot :: FilePath -> Git m (Either GitFailure FilePath)
    -- | A directory's path under its checkout root.
    DirectoryPrefix :: FilePath -> Git m (Either GitFailure FilePath)
    -- | The origin URL of a checkout.
    OriginUrl :: FilePath -> Git m (Either GitFailure Text)
    -- | The commit @HEAD@ is at.
    HeadSha :: FilePath -> Git m (Either GitFailure Sha)
    -- | The branch @HEAD@ is on, if any.
    CurrentBranch :: FilePath -> Git m (Either GitFailure (Maybe Branch))
    -- | Where a branch stands on the remote, against a commit.
    BranchStanding :: FilePath -> Branch -> Sha -> Git m (Either GitFailure RemoteStanding)
    -- | The rows of @git status@.
    StatusRows :: FilePath -> Git m (Either GitFailure [StatusRow])
    -- | The rows of @git status@, each untracked file listed and a staged
    -- rename one row whatever @status.renames@ says.
    StatusRowsEachFile :: FilePath -> Git m (Either GitFailure [StatusRow])
    -- | Every entry git tracks.
    TrackedFiles :: FilePath -> Git m (Either GitFailure [TrackedFile])
    -- | The operation in progress that blocks a commit of chosen paths.
    PartialCommitBlock :: FilePath -> Git m (Either GitFailure (Maybe InProgress))
    -- | The named paths whose work tree differs from @HEAD@ ('changedFromHead').
    ChangedFromHead :: FilePath -> NonEmpty FilePath -> Git m (Either GitFailure (Maybe [FilePath]))
    -- | The merge base of @HEAD@ and a ref.
    MergeBase :: FilePath -> BaseRef -> Git m (Either GitFailure (Maybe Sha))
    -- | The commits after a base, with their messages.
    CommitsSince :: FilePath -> Maybe Sha -> Git m (Either GitFailure [Commit])
    -- | The lines the commits after a base added.
    AddedLinesSince :: FilePath -> Maybe Sha -> Git m (Either GitFailure [AddedLine])
    -- | The paths @HEAD@ adds against a base.
    AddedFilesSince :: FilePath -> Maybe Sha -> Git m (Either GitFailure [FilePath])
    -- | The paths one commit changes.
    PathsOfCommit :: FilePath -> Sha -> Git m (Either GitFailure [FilePath])
    -- | One commit's message.
    MessageOfCommit :: FilePath -> Sha -> Git m (Either GitFailure Text)
    -- | Stage paths.
    StagePaths :: FilePath -> NonEmpty FilePath -> Git m (Either GitFailure GitWriteExit)
    -- | Commit the named paths alone, the message from a file.
    CommitOnly :: FilePath -> FilePath -> NonEmpty FilePath -> Git m (Either GitFailure GitWriteExit)
    -- | The worktrees of the repository a directory is in.
    Worktrees :: FilePath -> Git m (Either GitFailure [Worktree])
    -- | Fetch the named branches from @origin@ into their remote-tracking
    -- refs.
    FetchBranches :: FilePath -> NonEmpty Branch -> Git m (Either GitFailure ())
    -- | The commit @origin/<branch>@ points at.
    RemoteTip :: FilePath -> Branch -> Git m (Either GitFailure Sha)
    -- | Whether the first commit is an ancestor of the second.
    IsAncestor :: FilePath -> Sha -> Sha -> Git m (Either GitFailure Bool)
    -- | The merge base of two commits.
    MergeBaseOf :: FilePath -> Sha -> Sha -> Git m (Either GitFailure (Maybe Sha))
    -- | The paths a diff from the first commit to the second changes.
    ChangedNames :: FilePath -> Sha -> Sha -> Git m (Either GitFailure [FilePath])
    -- | The first-parent commits the second commit reaches and the first
    -- does not.
    RangeCommits :: FilePath -> Sha -> Sha -> Git m (Either GitFailure [RangeCommit])
    -- | The hunks of a diff from the first commit to the second.
    DiffHunks :: FilePath -> Sha -> Sha -> Git m (Either GitFailure [Hunk])
    -- | A file's text at a commit.
    FileAt :: FilePath -> Sha -> FilePath -> Git m (Either GitFailure Text)
    -- | The commits a head holds that no remote-tracking ref of @origin@
    -- holds, with their messages.
    CommitsBeyond :: FilePath -> Sha -> Git m (Either GitFailure [Commit])
    -- | The commits a head holds that no remote-tracking ref of @origin@
    -- holds, each with its subject.
    SubjectsBeyond :: FilePath -> Sha -> Git m (Either GitFailure [RangeCommit])
    -- | Merge @origin/<branch>@ into @HEAD@.
    MergeRemote :: FilePath -> Branch -> Git m (Either GitFailure GitWriteExit)
    -- | Add a detached worktree of the repository at a path, at a commit.
    WorktreeAddDetached :: FilePath -> FilePath -> Sha -> Git m (Either GitFailure ())
    -- | Reset a worktree's index and tracked files to a commit.
    ResetHard :: FilePath -> Sha -> Git m (Either GitFailure ())
    -- | Remove a worktree's untracked files and directories.
    CleanUntracked :: FilePath -> Git m (Either GitFailure ())


type instance DispatchOf Git = Dynamic


-- | The root of the checkout a directory is in, as an absolute path.
checkoutRoot :: (Git :> es) => FilePath -> Eff es (Either GitFailure FilePath)
checkoutRoot = send . CheckoutRoot


-- | A directory's path under its checkout root, as git spells it: empty
-- at the root, @sub/deep/@ (with its closing slash) below it.
directoryPrefix :: (Git :> es) => FilePath -> Eff es (Either GitFailure FilePath)
directoryPrefix = send . DirectoryPrefix


-- | The URL of the checkout's @origin@ remote, as the checkout spells it,
-- less a userinfo part of an http(s) URL
-- ('AgentSessionTools.Git.Internal.Output.withoutUserInfo').
originUrl :: (Git :> es) => FilePath -> Eff es (Either GitFailure Text)
originUrl = send . OriginUrl


-- | The commit @HEAD@ is at.
headSha :: (Git :> es) => FilePath -> Eff es (Either GitFailure Sha)
headSha = send . HeadSha


-- | The branch @HEAD@ is on; 'Nothing' when @HEAD@ is detached.
currentBranch :: (Git :> es) => FilePath -> Eff es (Either GitFailure (Maybe Branch))
currentBranch = send . CurrentBranch


-- | Whether the branch is pushed, and at the commit, as the last push or
-- fetch left the remote-tracking ref @origin/<branch>@.
branchStanding :: (Git :> es) => FilePath -> Branch -> Sha -> Eff es (Either GitFailure RemoteStanding)
branchStanding root branch sha = send $ BranchStanding root branch sha


-- | The rows of @git status@: every changed or untracked path, an
-- untracked directory as one row.
statusRows :: (Git :> es) => FilePath -> Eff es (Either GitFailure [StatusRow])
statusRows = send . StatusRows


-- | The rows of @git status@ with each untracked file a row of its own,
-- and a staged rename one row whatever the checkout's
-- @status.renames@ says.
statusRowsEachFile :: (Git :> es) => FilePath -> Eff es (Either GitFailure [StatusRow])
statusRowsEachFile = send . StatusRowsEachFile


-- | Every entry git tracks, relative to the root, in git's order, each
-- with what kind of entry it is.
trackedFiles :: (Git :> es) => FilePath -> Eff es (Either GitFailure [TrackedFile])
trackedFiles = send . TrackedFiles


-- | The operation in progress during which git makes no commit of
-- chosen paths: a merge, else a cherry-pick; 'Nothing' when neither is.
partialCommitBlock :: (Git :> es) => FilePath -> Eff es (Either GitFailure (Maybe InProgress))
partialCommitBlock = send . PartialCommitBlock


-- | The named paths (each from the checkout root) whose work tree differs
-- from @HEAD@, raw; 'Nothing' when @HEAD@ is unborn, so no path has a
-- @HEAD@ version. A path staged, then put back, is not among them, nor
-- a submodule whose only change is uncommitted content inside it.
changedFromHead :: (Git :> es) => FilePath -> NonEmpty FilePath -> Eff es (Either GitFailure (Maybe [FilePath]))
changedFromHead root paths = send $ ChangedFromHead root paths


-- | The merge base of @HEAD@ and the base ref; 'Nothing' when the ref
-- does not exist in the checkout (never fetched) or shares no history.
mergeBase :: (Git :> es) => FilePath -> BaseRef -> Eff es (Either GitFailure (Maybe Sha))
mergeBase root base = send $ MergeBase root base


-- | The commits after the base up to @HEAD@, newest first; with no base,
-- every commit @HEAD@ reaches.
commitsSince :: (Git :> es) => FilePath -> Maybe Sha -> Eff es (Either GitFailure [Commit])
commitsSince root base = send $ CommitsSince root base


-- | The lines the commits after the base up to @HEAD@ added, newest
-- commit first; with no base, every commit @HEAD@ reaches, the root
-- commit's whole tree among them. The read sets three git keys of its
-- own (@core.quotePath@, @diff.suppressBlankEmpty@ and @log.showRoot@,
-- each with its reason in
-- 'AgentSessionTools.Git.Internal.Output.addedLinesArguments'), over the
-- checkout's and the user's values.
addedLinesSince :: (Git :> es) => FilePath -> Maybe Sha -> Eff es (Either GitFailure [AddedLine])
addedLinesSince root base = send $ AddedLinesSince root base


-- | The paths @HEAD@'s tree holds that the base's did not (files,
-- symbolic links and submodules alike), each relative to the root as git
-- names it, raw (unquoted): a file the range renamed counts as added
-- under its new name; a file the base had does not count, even when
-- modified; one added and removed inside the range is in neither tree.
-- A submodule counts whatever the checkout's @diff.ignoreSubmodules@
-- says. With no base, every path @HEAD@'s tree holds.
addedFilesSince :: (Git :> es) => FilePath -> Maybe Sha -> Eff es (Either GitFailure [FilePath])
addedFilesSince root base = send $ AddedFilesSince root base


-- | The paths the commit changes against its first parent (every path of
-- its tree for a first commit; none for a merge commit, which diff-tree
-- lists only under @-m@), raw, each half of a rename listed apart.
pathsOfCommit :: (Git :> es) => FilePath -> Sha -> Eff es (Either GitFailure [FilePath])
pathsOfCommit root sha = send $ PathsOfCommit root sha


-- | The commit's message as git stored it, its closing newlines dropped.
messageOfCommit :: (Git :> es) => FilePath -> Sha -> Eff es (Either GitFailure Text)
messageOfCommit root sha = send $ MessageOfCommit root sha


-- | Stage the paths, each from the checkout root and taken as itself (no
-- glob, no pathspec magic). A write: 'AgentSessionTools.Git.Failure.GitUnavailable'
-- is its one failure, and git declining it is an answer, not a failure.
stagePaths :: (Git :> es) => FilePath -> NonEmpty FilePath -> Eff es (Either GitFailure GitWriteExit)
stagePaths root paths = send $ StagePaths root paths


-- | Commit the named paths alone, each from the checkout root and taken as
-- itself, with the message in the file (an absolute path), the
-- repository's hooks run; another path's staged change stays staged. A
-- write: 'AgentSessionTools.Git.Failure.GitUnavailable' is its one
-- failure, and git declining it is an answer, not a failure.
commitOnly :: (Git :> es) => FilePath -> FilePath -> NonEmpty FilePath -> Eff es (Either GitFailure GitWriteExit)
commitOnly root messageFile paths = send $ CommitOnly root messageFile paths


-- | The worktrees of the repository the directory is in, the main
-- checkout first, as git lists them, each with the branch checked out
-- there.
worktrees :: (Git :> es) => FilePath -> Eff es (Either GitFailure [Worktree])
worktrees = send . Worktrees


-- | Fetch each named branch from @origin@ into @origin/<branch>@,
-- whatever fetch refspec the clone has, with no tag, git's own terminal
-- prompt off and no terminal on stdin (ssh or an askpass program may
-- still prompt): the one read here that reaches the network. It writes the remote-tracking
-- refs and @FETCH_HEAD@ alone, never a branch, an index or a tree; a
-- fetch git refuses is a failure with git's line.
fetchBranches :: (Git :> es) => FilePath -> NonEmpty Branch -> Eff es (Either GitFailure ())
fetchBranches root branches = send $ FetchBranches root branches


-- | The commit the remote-tracking ref @origin/<branch>@ points at; a ref
-- that is not there fails the read.
remoteTip :: (Git :> es) => FilePath -> Branch -> Eff es (Either GitFailure Sha)
remoteTip root branch = send $ RemoteTip root branch


-- | Whether the first commit is an ancestor of the second (a commit is
-- its own ancestor).
isAncestor :: (Git :> es) => FilePath -> Sha -> Sha -> Eff es (Either GitFailure Bool)
isAncestor root ancestor descendant = send $ IsAncestor root ancestor descendant


-- | The merge base of two commits; 'Nothing' when they share no history
-- here (a shallow clone's boundary, or unrelated histories).
mergeBaseOf :: (Git :> es) => FilePath -> Sha -> Sha -> Eff es (Either GitFailure (Maybe Sha))
mergeBaseOf root one other = send $ MergeBaseOf root one other


-- | The paths a diff from the first commit to the second changes, raw,
-- each half of a rename listed apart, a submodule's moved pointer
-- among them.
changedNames :: (Git :> es) => FilePath -> Sha -> Sha -> Eff es (Either GitFailure [FilePath])
changedNames root from to = send $ ChangedNames root from to


-- | The commits on the second commit's first-parent line that the first
-- does not reach, newest first, each with its subject, a merge standing
-- for every commit it brought in.
rangeCommits :: (Git :> es) => FilePath -> Sha -> Sha -> Eff es (Either GitFailure [RangeCommit])
rangeCommits root from to = send $ RangeCommits root from to


-- | The hunks of a diff from the first commit to the second, with no
-- context line and each change its own hunk whatever the checkout's
-- @diff.interHunkContext@ says, each with the lines it adds.
diffHunks :: (Git :> es) => FilePath -> Sha -> Sha -> Eff es (Either GitFailure [Hunk])
diffHunks root from to = send $ DiffHunks root from to


-- | A file's text at a commit (a path from the root), decoded leniently;
-- a path the commit does not hold fails the read.
fileAt :: (Git :> es) => FilePath -> Sha -> FilePath -> Eff es (Either GitFailure Text)
fileAt root sha path = send $ FileAt root sha path


-- | The commits the head reaches that no @refs/remotes/origin/*@ ref
-- reaches, every one and not the first parents alone, newest first, each
-- with its message as git stored it. They are the commits a push of the
-- head sends, judged by the remote-tracking refs, which show GitHub's
-- branches as this checkout last fetched or pushed them.
commitsBeyond :: (Git :> es) => FilePath -> Sha -> Eff es (Either GitFailure [Commit])
commitsBeyond root head' = send $ CommitsBeyond root head'


-- | The commits the head reaches that no @refs/remotes/origin/*@ ref
-- reaches, every one and not the first parents alone (a side branch a
-- local merge brought in among them), newest first, each with its
-- subject: the commits a push of the head sends, as @pr update@'s show
-- lists them.
subjectsBeyond :: (Git :> es) => FilePath -> Sha -> Eff es (Either GitFailure [RangeCommit])
subjectsBeyond root head' = send $ SubjectsBeyond root head'


-- | Merge @origin/<branch>@ into @HEAD@ in the directory's worktree, a
-- fast-forward where one fits, else a merge commit with git's own
-- message, whatever the branch's @mergeOptions@ say, the hooks run. A
-- write: 'AgentSessionTools.Git.Failure.GitUnavailable' is its one
-- failure, and git declining it (a conflict, a hook, an untracked file it
-- would overwrite) is an answer, not a failure.
mergeRemote :: (Git :> es) => FilePath -> Branch -> Eff es (Either GitFailure GitWriteExit)
mergeRemote root branch = send $ MergeRemote root branch


-- | Add a worktree of the repository the root is in at the path, its
-- @HEAD@ detached at the commit (@git worktree add --quiet --detach
-- --force <path> <sha>@, git-worktree(1)): a second checkout with a
-- @.git@ file of its own, so git commands run in it reach the worktree,
-- never the root. @--force@ overrides one refusal on a detached add, a
-- path registered but missing (a worktree directory removed by hand
-- stays registered), and no other: a path already there, a locked path
-- (which needs @--force@ twice, never given) or a worktree git refuses
-- otherwise fails with git's @fatal:@ line, which names the reason
-- (@--quiet@ keeps git's progress line off stderr, so that line is the
-- first).
worktreeAddDetached :: (Git :> es) => FilePath -> FilePath -> Sha -> Eff es (Either GitFailure ())
worktreeAddDetached root path sha = send $ WorktreeAddDetached root path sha


-- | Reset the worktree at the path to the commit: its index and its
-- tracked files, every local change to them dropped (@git reset --hard
-- <sha>@, git-reset(1)); untracked and ignored files stay. A reset git
-- refuses fails with git's line.
resetHard :: (Git :> es) => FilePath -> Sha -> Eff es (Either GitFailure ())
resetHard path sha = send $ ResetHard path sha


-- | Remove the untracked files and directories of the worktree at the
-- path (@git clean -fd@, git-clean(1)); ignored files stay, so a build
-- tree under an ignored directory survives. A clean git refuses fails
-- with git's line.
cleanUntracked :: (Git :> es) => FilePath -> Eff es (Either GitFailure ())
cleanUntracked = send . CleanUntracked


-- | The git runs that reach the remote in one 'fetchBranches', the count
-- it adds to the request count: one per call, whatever the branches
-- named. The transport's HTTP requests are not counted.
fetchBranchesRequests :: Int
fetchBranchesRequests = 1
