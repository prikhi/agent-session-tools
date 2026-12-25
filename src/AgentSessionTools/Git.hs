{-# LANGUAGE TypeFamilies #-}

{- | Asking git about a checkout, and two writes to it: the checkout root,
a directory's path under it and the origin URL (less an http(s)
userinfo) from a directory, @HEAD@, the branch it is on, whether a
branch is pushed and at a commit, the rows of @git status@ (each
untracked file listed, or not), the tracked entries with their kinds,
whether a merge or a cherry-pick is in progress, which named paths
differ from @HEAD@, the merge base with a base branch, and the commit
messages, the added lines and the added files since it, one commit's
paths and its message; and the two writes a commit of chosen paths
makes, the stage of untracked paths and the commit of the named paths
alone. All through the @git@ program run as an argv over the 'Process'
effect, all local: nothing here touches the network. The remote is the
one named @origin@. What git prints is parsed by
"AgentSessionTools.Git.Internal.Output" and
"AgentSessionTools.Git.Internal.Status" and re-exported here; from the
same modules, 'isFile' says which tracked kinds are files the scan
reads, 'allowEntryMayName' which kinds an allow entry may name,
'quotedByGit' whether git quoted a path it printed, 'isStagedLetter'
which index letters are staged and 'isUnmerged' which rows are
unmerged. Why git gave no
answer is 'GitFailure', with its exit function beside it, in
"AgentSessionTools.Git.Failure", re-exported here.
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
import Data.List.NonEmpty (NonEmpty)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Git.Failure
    ( GitExitedData (..)
    , GitFailure (..)
    , GitOutputUnexpectedData (..)
    , GitRead (..)
    , describeGitFailure
    , gitFailureExit
    )
import AgentSessionTools.Git.Internal.Output
    ( AddedLine (..)
    , BaseRef (..)
    , Commit (..)
    , GitDeclinedData (..)
    , GitWriteExit (..)
    , InProgress (..)
    , RemoteStanding (..)
    , TrackedFile (..)
    , TrackedKind (..)
    , addedLinesArguments
    , allowEntryMayName
    , defaultBaseRef
    , isFile
    , logRange
    , parseAddedLines
    , parseCommits
    , parseNulPaths
    , parseTrackedFiles
    , parseTrackedKind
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
import AgentSessionTools.Process (Argv (..), Finished (..), Process, ProgramExit (..), runProgram)
import AgentSessionTools.Text (decodeLenient, firstLine)


-- | The git reads, and the two writes of a commit of chosen paths.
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
-- own (@core.quotePath@, @diff.suppressBlankEmpty@ and @log.showRoot@;
-- 'runGitProcess'), over the checkout's and the user's values.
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
-- glob, no pathspec magic). A write: 'GitUnavailable' is its one failure,
-- and git declining it is an answer, not a failure.
stagePaths :: (Git :> es) => FilePath -> NonEmpty FilePath -> Eff es (Either GitFailure GitWriteExit)
stagePaths root paths = send $ StagePaths root paths


-- | Commit the named paths alone, each from the checkout root and taken as
-- itself, with the message in the file (an absolute path), the
-- repository's hooks run; another path's staged change stays staged. A
-- write: 'GitUnavailable' is its one failure, and git declining it is an
-- answer, not a failure.
commitOnly :: (Git :> es) => FilePath -> FilePath -> NonEmpty FilePath -> Eff es (Either GitFailure GitWriteExit)
commitOnly root messageFile paths = send $ CommitOnly root messageFile paths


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
        verify ReadStanding root ("refs/remotes/origin/" <> branch.unBranch) >>= \case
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
    -- the log reads below, the added files' diff and the commit's
    -- diff-tree (git-log(1), git-diff(1), git-diff-tree(1): "[--]
    -- [<path>...]" after the revisions). Without it, a file in the work
    -- tree, tracked or not, named like a revision there (a file named
    -- HEAD at the root; one named like the base's sha) makes the
    -- argument ambiguous and git exits 128 (gitcli(7): "When an argument
    -- can be misunderstood as either a revision or a path, they can be
    -- disambiguated by placing -- between them"). A read added here that
    -- names a revision ends with -- the same way, unless a spike beside
    -- such a file shows it passes: the reads above (rev-parse,
    -- symbolic-ref, merge-base) did, and so did the added files' ls-tree,
    -- which takes its tree-ish first and paths after it (git-ls-tree(1)).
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
    -- A write's answer: git took it (exit 0), or declined it, with its
    -- exit code, its stderr and its stdout whole.
    written = fmap $ \finished -> case finished.exit of
        ExitedZero -> WriteTaken
        ExitedNonZero code ->
            WriteDeclined
                GitDeclinedData {code, stderr = decodeLenient finished.stderr, stdout = decodeLenient finished.stdout}
    -- A read that must exit zero: its stdout.
    git which root arguments =
        run root arguments >>= \case
            Left failure -> pure $ Left failure
            Right finished -> pure $ case finished.exit of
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
    run root arguments =
        first GitUnavailable <$> runProgram Argv {program = "git", arguments = "-C" : T.pack root : arguments}
    parsed which parse = first (\why -> GitOutputUnexpected GitOutputUnexpectedData {read = which, why}) . parse
    exited which code err = GitExited GitExitedData {read = which, code, line = errorLine err}
    errorLine out = case filter (not . T.null) $ T.lines $ decodeLenient out of
        line : _ -> line
        [] -> "(no message)"
