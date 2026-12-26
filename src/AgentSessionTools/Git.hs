{- | Asking git about a checkout, and the writes made to it and to its
remote: the git interpreter ('runGitProcess') of the operations of
"AgentSessionTools.Git.Effect" (the checkout's reads, a commit of chosen
paths, and an update of a pull request's branch: the worktrees, the
tips, the ancestry, the merge bases, the diffs, a file at a commit, the
fetch, the merge and the push), all re-exported here. All through the
@git@ program run as an argv over the 'Process' effect; the fetch and
the push alone touch the network, with no prompt (@GIT_TERMINAL_PROMPT=0@,
@git(1)@, ENVIRONMENT, and no terminal on stdin), and every other
operation is local. The remote is the one named @origin@. What git
prints is parsed by "AgentSessionTools.Git.Internal.Output",
"AgentSessionTools.Git.Internal.Status" and
"AgentSessionTools.Git.Internal.Diff" and re-exported here; from the
same modules, 'isFile' says which tracked kinds are files the scan
reads, 'allowEntryMayName' which kinds an allow entry may name,
'quotedByGit' whether git quoted a path it printed, 'isStagedLetter'
which index letters are staged and 'isUnmerged' which rows are
unmerged. Why git gave no answer is 'GitFailure', with its exit
function beside it, in "AgentSessionTools.Git.Failure", re-exported
here.
-}
module AgentSessionTools.Git
    ( Git (..)
    , checkoutRoot
    , directoryPrefix
    , originUrl
    , withoutUserInfo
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
    , mergeRemote
    , pushBranch
    , fetchBranchesRequests
    , pushBranchRequests

      -- * What the reads and the writes answer
    , RemoteStanding (..)
    , StatusRow (..)
    , StatusLetter (..)
    , statusLetter
    , statusLetterChar
    , parseStatusRows
    , isStagedLetter
    , isUnmerged
    , TrackedFile (..)
    , TrackedKind (..)
    , parseTrackedKind
    , isFile
    , allowEntryMayName
    , parseTrackedFiles
    , BaseRef (..)
    , defaultBaseRef
    , Commit (..)
    , parseCommits
    , AddedLine (..)
    , quotedByGit
    , parseAddedLines
    , parseNulPaths
    , Worktree (..)
    , parseWorktrees
    , RangeCommit (..)
    , parseRangeCommits
    , Hunk (..)
    , HunkLine (..)
    , parseHunks
    , GitWriteExit (..)
    , GitDeclinedData (..)
    , InProgress (..)

      -- * Failures
    , GitFailure (..)
    , GitExitedData (..)
    , GitOutputUnexpectedData (..)
    , GitRead (..)
    , describeGitFailure
    , gitFailureExit
    , runGitProcess
    ) where

import Data.Bifunctor (first)
import Data.Functor (void)
import Data.Maybe (fromMaybe)
import Effectful (Eff, (:>))
import Effectful.Dispatch.Dynamic (interpret_)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Git.Effect
    ( Git (..)
    , addedFilesSince
    , addedLinesSince
    , branchStanding
    , changedFromHead
    , changedNames
    , checkoutRoot
    , commitOnly
    , commitsSince
    , currentBranch
    , diffHunks
    , directoryPrefix
    , fetchBranches
    , fetchBranchesRequests
    , fileAt
    , headSha
    , isAncestor
    , mergeBase
    , mergeBaseOf
    , mergeRemote
    , messageOfCommit
    , originUrl
    , partialCommitBlock
    , pathsOfCommit
    , pushBranch
    , pushBranchRequests
    , rangeCommits
    , remoteTip
    , stagePaths
    , statusRows
    , statusRowsEachFile
    , trackedFiles
    , worktrees
    )
import AgentSessionTools.Git.Failure
    ( GitExitedData (..)
    , GitFailure (..)
    , GitOutputUnexpectedData (..)
    , GitRead (..)
    , describeGitFailure
    , gitFailureExit
    )
import AgentSessionTools.Git.Internal.Diff (Hunk (..), HunkLine (..), parseHunks)
import AgentSessionTools.Git.Internal.Output
    ( AddedLine (..)
    , BaseRef (..)
    , Commit (..)
    , GitDeclinedData (..)
    , GitWriteExit (..)
    , InProgress (..)
    , RangeCommit (..)
    , RemoteStanding (..)
    , TrackedFile (..)
    , TrackedKind (..)
    , Worktree (..)
    , addedLinesArguments
    , allowEntryMayName
    , defaultBaseRef
    , isFile
    , logRange
    , parseAddedLines
    , parseCommits
    , parseNulPaths
    , parseRangeCommits
    , parseTrackedFiles
    , parseTrackedKind
    , parseWorktrees
    , quotedByGit
    , withoutUserInfo
    )
import AgentSessionTools.Git.Internal.Status
    ( StatusLetter (..)
    , StatusRow (..)
    , isStagedLetter
    , isUnmerged
    , parseStatusRows
    , statusLetter
    , statusLetterChar
    )
import AgentSessionTools.GitHub.Types (Branch (..), NonZeroExit (unNonZeroExit), Sha (..), parseBranch, parseSha)
import AgentSessionTools.Process
    ( Argv (..)
    , EnvironmentEdit (..)
    , Finished (..)
    , Process
    , ProgramExit (..)
    , runProgram
    , runProgramIn
    )
import AgentSessionTools.Text (decodeLenient, firstLine)


-- | The real git, run as @git -C <directory> ...@ through the Process
-- effect.
runGitProcess :: (Process :> es) => Eff (Git : es) a -> Eff es a
runGitProcess = interpret_ $ \case
    CheckoutRoot cwd -> fmap (T.unpack . firstLine) <$> git ReadRoot cwd ["rev-parse", "--show-toplevel"]
    -- The prefix is printed whole, then a newline: only that newline goes.
    DirectoryPrefix cwd ->
        fmap (\out -> T.unpack $ fromMaybe out $ T.stripSuffix "\n" out)
            <$> git ReadPrefix cwd ["rev-parse", "--show-prefix"]
    OriginUrl root -> fmap (withoutUserInfo . firstLine) <$> git ReadOrigin root ["remote", "get-url", "origin"]
    HeadSha root -> (>>= parsed ReadHead parseSha . firstLine) <$> git ReadHead root ["rev-parse", "HEAD"]
    -- git-symbolic-ref's OPTIONS, --quiet: "exit with non-zero status
    -- silently"; the 1 is a probe's (a detached HEAD exits 1 with
    -- --quiet, 128 without; git 2.49.0), re-run by GitTest's detached
    -- case.
    CurrentBranch root ->
        (>>= zeroOrOne ReadBranch parseBranch) <$> run root ["symbolic-ref", "--short", "--quiet", "HEAD"]
    BranchStanding root branch sha ->
        verify ReadStanding root (remoteRef branch) >>= \case
            Left failure -> pure $ Left failure
            Right Nothing -> pure $ Right NotPushed
            Right (Just remote) -> pure $ Right $ if remote == sha then PushedAtCommit else PushedElsewhere remote
    StatusRows root ->
        (>>= parsed ReadStatus parseStatusRows) <$> git ReadStatus root ["status", "--porcelain=v1", "-z"]
    -- --untracked-files=all lists each file of an untracked directory
    -- (git-status(1)); status.renames=true keeps a staged rename one R
    -- row over a config that turns it off, where git would print an A
    -- row and a D row (git-config(1), status.renames);
    -- --ignore-submodules=none lists a moved submodule that a .gitmodules
    -- ignore = all would hide (git-status(1)).
    StatusRowsEachFile root ->
        (>>= parsed ReadStatusEachFile parseStatusRows)
            <$> git
                ReadStatusEachFile
                root
                [ "-c"
                , "status.renames=true"
                , "status"
                , "--porcelain=v1"
                , "-z"
                , "--untracked-files=all"
                , "--ignore-submodules=none"
                ]
    TrackedFiles root ->
        (>>= parsed ReadTracked parseTrackedFiles) <$> git ReadTracked root ["ls-files", "-z", "--stage"]
    PartialCommitBlock root ->
        verify ReadInProgress root "MERGE_HEAD" >>= \case
            Left failure -> pure $ Left failure
            Right (Just _) -> pure $ Right $ Just MergeInProgress
            Right Nothing -> fmap (CherryPickInProgress <$) <$> verify ReadInProgress root "CHERRY_PICK_HEAD"
    -- git-diff(1): a commit and no --cached compares the work tree with
    -- it; -z prints each name raw, --no-renames lists both halves of a
    -- rename, --ignore-submodules=dirty lists a moved submodule even under
    -- a .gitmodules ignore = all, and never one dirty only inside, which no
    -- commit by path takes; the closing -- is the comment's below
    -- CommitsSince. HEAD is verified first: an unborn one fails a diff, 128.
    ChangedFromHead root paths ->
        verify ReadChangedFromHead root "HEAD" >>= \case
            Left failure -> pure $ Left failure
            Right Nothing -> pure $ Right Nothing
            Right (Just _) ->
                fmap (Just . parseNulPaths)
                    <$> git ReadChangedFromHead root (changedArguments <> literal paths)
    MergeBase root base ->
        verify ReadMergeBase root base.unBaseRef >>= \case
            Left failure -> pure $ Left failure
            Right Nothing -> pure $ Right Nothing
            Right (Just _) -> (>>= zeroOrOne ReadMergeBase parseSha) <$> run root ["merge-base", "HEAD", base.unBaseRef]
    -- A read whose command takes paths after its revisions ends with --:
    -- the log reads below, the diffs and the commit's diff-tree
    -- (git-log(1), git-diff(1), git-diff-tree(1): "[--] [<path>...]"
    -- after the revisions). Without it, a file in the work tree, tracked
    -- or not, named like a revision there (a file named HEAD at the
    -- root; one named like the base's sha) makes the argument ambiguous
    -- and git exits 128 (gitcli(7): "When an argument can be
    -- misunderstood as either a revision or a path, they can be
    -- disambiguated by placing -- between them"). A read added here that
    -- names a revision ends with -- the same way, unless a case beside
    -- such a file shows it passes: the reads above (rev-parse,
    -- symbolic-ref, merge-base) did, and so did the added files'
    -- ls-tree, which takes its tree-ish first and paths after it
    -- (git-ls-tree(1)); the update's reads that take no path (worktree,
    -- rev-parse --verify, merge-base, cat-file) are GitTest's
    -- enumeration case's beside those files.
    CommitsSince root base ->
        (>>= parsed ReadCommits parseCommits)
            <$> git ReadCommits root ["log", "-z", "--format=%H%n%B", logRange base, "--"]
    -- The arguments, each -c among them with its reason, are
    -- addedLinesArguments, beside the parser of what they print.
    AddedLinesSince root base ->
        (>>= parsed ReadAddedLines parseAddedLines) <$> git ReadAddedLines root (addedLinesArguments base)
    -- With a base: the names the diff from it to HEAD adds (git-diff(1):
    -- -z prints each name raw and NUL-ended, --no-renames lists a name
    -- renamed into the range as added, --diff-filter=A keeps the added
    -- ones; --ignore-submodules=none lists an added submodule over a
    -- checkout's diff.ignoreSubmodules or a .gitmodules ignore setting; the
    -- closing -- as the comment above CommitsSince says).
    -- With none: every name HEAD's tree holds (git-ls-tree(1)).
    AddedFilesSince root base ->
        fmap parseNulPaths <$> git ReadAddedFiles root (addedFilesArguments base)
    -- git-diff-tree(1): -r recurses, -z prints each name raw, --no-commit-id
    -- drops the commit's own line, --root lists a first commit's paths
    -- against the empty tree. Both halves of a rename are listed: diff-tree
    -- finds a rename only under -M, whatever diff.renames says (a spike, git
    -- 2.56.1: a rename commit listed both names by default and with
    -- diff.renames=true, the new name alone with -M);
    -- --ignore-submodules=none lists a submodule's moved pointer that a
    -- .gitmodules ignore = all would hide.
    PathsOfCommit root sha ->
        fmap parseNulPaths
            <$> git
                ReadCommitPaths
                root
                [ "diff-tree"
                , "-r"
                , "-z"
                , "--name-only"
                , "--no-commit-id"
                , "--root"
                , "--ignore-submodules=none"
                , sha.unSha
                , "--"
                ]
    -- %B is the raw body, subject and body as stored (git-log(1), PRETTY
    -- FORMATS); log.showSignature=false keeps a signature's lines out
    -- over a config that turns them on (git-config(1)).
    MessageOfCommit root sha ->
        fmap (T.dropWhileEnd (== '\n'))
            <$> git
                ReadCommitMessage
                root
                ["-c", "log.showSignature=false", "log", "-1", "--format=%B", sha.unSha, "--"]
    -- Each path as :(literal)<path> (gitglossary(7), pathspec magic): no
    -- glob and no other magic, without --literal-pathspecs, which git
    -- passes to the hooks it runs as GIT_LITERAL_PATHSPECS=1 (git(1)).
    StagePaths root paths -> written <$> run root ("add" : "--" : literal paths)
    -- git-commit(1), --only: "Make a commit by taking the updated working
    -- tree contents of the paths specified on the command line,
    -- disregarding any contents that have been staged for other paths".
    CommitOnly root messageFile paths ->
        written <$> run root (["commit", "--only", "-F", T.pack messageFile, "--"] <> literal paths)
    -- git-worktree(1), PORCELAIN FORMAT: -z ends each field with NUL, so
    -- a path holding a newline stays whole.
    Worktrees root ->
        (>>= parsed ReadWorktrees parseWorktrees) <$> git ReadWorktrees root ["worktree", "list", "--porcelain", "-z"]
    -- git-fetch(1): an explicit refspec per branch writes origin/<branch>
    -- whatever fetch refspec the clone has (CONFIGURED REMOTE-TRACKING
    -- BRANCHES), a single-branch clone's included; the branch reaches git
    -- only inside its refspec, after the +, so a name beginning with - is
    -- never an option; --no-tags fetches no tag.
    FetchBranches root branches ->
        void <$> gitQuiet ReadFetch root (["fetch", "--no-tags", "origin"] <> map refspec (NE.toList branches))
    -- The ref with ^{commit} after it names the commit it points at;
    -- --verify fails, exit 128, on a ref that is not there
    -- (git-rev-parse(1)).
    RemoteTip root branch ->
        (>>= parsed ReadRemoteTip parseSha . firstLine)
            <$> git ReadRemoteTip root ["rev-parse", "--verify", remoteRef branch <> "^{commit}"]
    -- git-merge-base(1), --is-ancestor: exit 0 when it is, 1 when it is
    -- not, any other on an error.
    IsAncestor root ancestor descendant ->
        (>>= yesOrNo ReadAncestry) <$> run root ["merge-base", "--is-ancestor", ancestor.unSha, descendant.unSha]
    MergeBaseOf root one other ->
        (>>= zeroOrOne ReadMergeBaseOf parseSha) <$> run root ["merge-base", one.unSha, other.unSha]
    -- As the added files' diff above, every changed name kept.
    ChangedNames root from to ->
        fmap parseNulPaths
            <$> git
                ReadChangedNames
                root
                ["diff", "-z", "--name-only", "--no-renames", "--ignore-submodules=none", from.unSha, to.unSha, "--"]
    -- git-log(1): --first-parent follows the first parent of each merge,
    -- so a branch that merges with merge commits shows one commit per
    -- merge; %s is the subject; log.showSignature=false as in
    -- MessageOfCommit.
    RangeCommits root from to ->
        (>>= parsed ReadRangeCommits parseRangeCommits)
            <$> git
                ReadRangeCommits
                root
                [ "-c"
                , "log.showSignature=false"
                , "log"
                , "-z"
                , "--first-parent"
                , "--format=%H %s"
                , from.unSha <> ".." <> to.unSha
                , "--"
                ]
    -- git-diff(1): -U0 prints no context line; --no-prefix, --no-color,
    -- --no-ext-diff and --no-textconv keep the patch git's own over a
    -- config that changes it; --submodule=short keeps a submodule's
    -- default form; core.quotePath=false prints a non-ASCII path raw, as
    -- the added lines' read does.
    DiffHunks root from to ->
        (>>= parsed ReadHunks parseHunks)
            <$> git
                ReadHunks
                root
                [ "-c"
                , "core.quotePath=false"
                , "diff"
                , "-U0"
                , "--no-prefix"
                , "--no-color"
                , "--no-ext-diff"
                , "--no-textconv"
                , "--no-renames"
                , "--submodule=short"
                , "--ignore-submodules=none"
                , from.unSha
                , to.unSha
                , "--"
                ]
    -- git-cat-file(1): blob prints the object as stored, no textconv; the
    -- path after the colon is taken as it is.
    FileAt root sha path -> git ReadFileAt root ["cat-file", "blob", sha.unSha <> ":" <> T.pack path]
    -- git-merge(1): --ff fast-forwards where one fits and makes a merge
    -- commit otherwise, over a merge.ff setting that would refuse one;
    -- --no-edit takes git's own message. The full ref names the
    -- remote-tracking branch even beside a local branch named origin/<b>.
    MergeRemote root branch -> written <$> run root ["merge", "--ff", "--no-edit", remoteRef branch]
    -- No + and no --force: a push the remote would take only by force is
    -- refused (git-push(1)).
    PushBranch root branch ->
        written <$> runQuiet root ["push", "origin", localRef branch <> ":" <> localRef branch]
  where
    addedFilesArguments = \case
        Just sha ->
            [ "diff"
            , "-z"
            , "--name-only"
            , "--no-renames"
            , "--diff-filter=A"
            , "--ignore-submodules=none"
            , sha.unSha
            , "HEAD"
            , "--"
            ]
        Nothing -> ["ls-tree", "-r", "-z", "--name-only", "--full-tree", "HEAD"]
    changedArguments = ["diff", "-z", "--name-only", "--no-renames", "--ignore-submodules=dirty", "HEAD", "--"]
    literal = map (\path -> ":(literal)" <> T.pack path) . NE.toList
    remoteRef branch = "refs/remotes/origin/" <> branch.unBranch
    localRef branch = "refs/heads/" <> branch.unBranch
    refspec branch = "+" <> localRef branch <> ":" <> remoteRef branch
    -- A write's answer: git took it (exit 0), or declined it, with its
    -- exit code, its stderr and its stdout whole.
    written = fmap $ \finished -> case finished.exit of
        ExitedZero -> WriteTaken
        ExitedNonZero code ->
            WriteDeclined
                GitDeclinedData {code, stderr = decodeLenient finished.stderr, stdout = decodeLenient finished.stdout}
    -- A read that must exit zero: its stdout.
    git which root arguments = mustExitZero which <$> run root arguments
    -- 'git' with no prompt: for the reads that reach the remote.
    gitQuiet which root arguments = mustExitZero which <$> runQuiet root arguments
    mustExitZero which = \case
        Left failure -> Left failure
        Right finished -> case finished.exit of
            ExitedZero -> Right $ decodeLenient finished.stdout
            ExitedNonZero code -> Left $ exited which code finished.stderr
    -- @rev-parse --verify --quiet@: the object the ref names, or Nothing
    -- when the ref does not exist (exit 1, as git-rev-parse(1) documents
    -- @--quiet@).
    verify which root ref = (>>= zeroOrOne which parseSha) <$> run root ["rev-parse", "--verify", "--quiet", ref]
    -- A read whose exit 1 is an answer (nothing there) and whose exit 0
    -- prints a value the parser reads.
    zeroOrOne which parse finished = case finished.exit of
        ExitedZero -> Just <$> parsed which parse (firstLine $ decodeLenient finished.stdout)
        ExitedNonZero code
            | code.unNonZeroExit == 1 -> Right Nothing
            | otherwise -> Left $ exited which code finished.stderr
    -- A read whose exit 0 is yes and whose exit 1 is no.
    yesOrNo which finished = case finished.exit of
        ExitedZero -> Right True
        ExitedNonZero code
            | code.unNonZeroExit == 1 -> Right False
            | otherwise -> Left $ exited which code finished.stderr
    run root arguments =
        first GitUnavailable <$> runProgram Argv {program = "git", arguments = "-C" : T.pack root : arguments}
    -- A run that reaches the remote: git never prompts for a credential
    -- (git(1), ENVIRONMENT, GIT_TERMINAL_PROMPT), and stdin is no terminal.
    runQuiet root arguments =
        first GitUnavailable
            <$> runProgramIn
                EnvironmentEdit {removed = [], set = [("GIT_TERMINAL_PROMPT", "0")]}
                Argv {program = "git", arguments = "-C" : T.pack root : arguments}
    parsed which parse = first (\why -> GitOutputUnexpected GitOutputUnexpectedData {read = which, why}) . parse
    exited which code err = GitExited GitExitedData {read = which, code, line = errorLine err}
    errorLine out = case filter (not . T.null) $ T.lines $ decodeLenient out of
        line : _ -> line
        [] -> "(no message)"
