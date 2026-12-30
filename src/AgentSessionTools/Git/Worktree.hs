{-# LANGUAGE TypeFamilies #-}

{- | Closing out a merged pull request through git: the 'GitWorktree'
effect, its reads and its writes together as a local effect holds them,
run over the 'Process' effect as "AgentSessionTools.Git.Push" is. The
reads: the worktrees, the main checkout first, each with whether it is
locked ('ListedWorktree'); the commit a 'Revision' names (a local
branch, a remote-tracking branch, a commit by id), 'Nothing' when it is
not here; a worktree's status rows with its ignored entries; the
submodules checked out in a worktree. The fetch: one pruning fetch of
each pull request's base, its head's branches and its pull ref
('ClosingFetch', its refspecs 'closingRefspecs', both in
"AgentSessionTools.Git.Internal.Arguments" and re-exported here), the run that asks
GitHub ('fetchClosingRequests'). The writes: a linked worktree removed,
the main checkout switched to a branch (one there, or one made at its
remote-tracking branch), a branch deleted, a branch fast-forwarded in
its worktree, and a branch's ref moved only from the tip read; git
declining a write is its answer ('GitWriteExit'), not a failure. Why git
gave no answer is 'GitWorktreeFailure', with its line and its exit
beside it. The parsers of what git prints are here beside the reads
they serve ('parseListedWorktrees', 'parseCheckedOutSubmodules').
-}
module AgentSessionTools.Git.Worktree
    ( GitWorktree (..)
    , listWorktrees
    , revisionCommit
    , statusWithIgnored
    , checkedOutSubmodules
    , fetchClosing
    , removeWorktree
    , switchToBranch
    , switchToNewBranch
    , deleteBranch
    , fastForwardBranch
    , moveBranchRef

      -- * What the reads take and answer
    , ListedWorktree (..)
    , WorktreeLock (..)
    , parseListedWorktrees
    , Revision (..)
    , revisionArgument
    , ClosingFetch (..)
    , closingRefspecs
    , parseCheckedOutSubmodules

      -- * Failures
    , GitWorktreeFailure (..)
    , WorktreeExitedData (..)
    , WorktreeUnexpectedData (..)
    , WorktreeRead (..)
    , describeGitWorktreeFailure
    , gitWorktreeFailureExit

      -- * The interpreter
    , runGitWorktreeProcess
    , fetchClosingRequests
    ) where

import Control.Applicative ((<|>))
import Data.Bifunctor (first)
import Data.Functor (void)
import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)

import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Git.Internal.Answer (GitWriteExit, unpromptedEnvironment, writeAnswer)
import AgentSessionTools.Git.Internal.Arguments (ClosingFetch (..), closingRefspecs)
import AgentSessionTools.Git.Internal.Status (StatusRow, parseStatusRows)
import AgentSessionTools.GitHub.Types
    ( Branch (unBranch)
    , NonZeroExit (unNonZeroExit)
    , Sha (unSha)
    , parseBranch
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
    -- | The worktrees of the repository a directory is in, the main
    -- checkout first.
    ListWorktrees :: FilePath -> GitWorktree m (Either GitWorktreeFailure [ListedWorktree])
    -- | The commit a revision names, if it is here.
    RevisionCommit :: FilePath -> Revision -> GitWorktree m (Either GitWorktreeFailure (Maybe Sha))
    -- | A worktree's status rows, each untracked file and each ignored
    -- entry listed.
    StatusWithIgnored :: FilePath -> GitWorktree m (Either GitWorktreeFailure [StatusRow])
    -- | The submodules checked out in a worktree.
    CheckedOutSubmodules :: FilePath -> GitWorktree m (Either GitWorktreeFailure [FilePath])
    -- | The pruning fetch of each pull request's base, head and pull ref.
    FetchClosing :: FilePath -> NonEmpty ClosingFetch -> GitWorktree m (Either GitWorktreeFailure ())
    -- | Remove a linked worktree.
    RemoveWorktree :: FilePath -> FilePath -> GitWorktree m (Either GitWorktreeFailure GitWriteExit)
    -- | Switch a worktree to a local branch.
    SwitchToBranch :: FilePath -> Branch -> GitWorktree m (Either GitWorktreeFailure GitWriteExit)
    -- | Switch a worktree to a new local branch at its remote-tracking
    -- branch.
    SwitchToNewBranch :: FilePath -> Branch -> GitWorktree m (Either GitWorktreeFailure GitWriteExit)
    -- | Delete a local branch.
    DeleteBranch :: FilePath -> Branch -> GitWorktree m (Either GitWorktreeFailure GitWriteExit)
    -- | Fast-forward the branch a worktree has checked out to its
    -- remote-tracking branch.
    FastForwardBranch :: FilePath -> Branch -> GitWorktree m (Either GitWorktreeFailure GitWriteExit)
    -- | Move a branch's ref to a commit from the tip read.
    MoveBranchRef :: FilePath -> Branch -> Sha -> Sha -> GitWorktree m (Either GitWorktreeFailure GitWriteExit)


type instance DispatchOf GitWorktree = Dynamic


-- | The worktrees of the repository the directory is in, as git lists
-- them, the main checkout first (git-worktree(1), LIST OUTPUT FORMAT:
-- "The main worktree is listed first"), each with its branch and its
-- lock; a worktree git marks prunable (its directory gone) is left out.
listWorktrees :: (GitWorktree :> es) => FilePath -> Eff es (Either GitWorktreeFailure [ListedWorktree])
listWorktrees = send . ListWorktrees


-- | The commit the revision names in the repository the directory is
-- in; 'Nothing' when the ref is not there or the commit is not in this
-- clone.
revisionCommit :: (GitWorktree :> es) => FilePath -> Revision -> Eff es (Either GitWorktreeFailure (Maybe Sha))
revisionCommit root revision = send $ RevisionCommit root revision


-- | The status rows of the worktree at the path: every tracked change,
-- each untracked file a row of its own, and each ignored entry
-- (@!!@) as git matches it, an ignored directory one row.
statusWithIgnored :: (GitWorktree :> es) => FilePath -> Eff es (Either GitWorktreeFailure [StatusRow])
statusWithIgnored = send . StatusWithIgnored


-- | The submodules checked out in the worktree at the path, each by its
-- path from the worktree's root: those @git submodule status@ marks with
-- a space, a @+@ or a @U@ (a submodule not checked out is marked @-@,
-- git-submodule(1), status).
checkedOutSubmodules :: (GitWorktree :> es) => FilePath -> Eff es (Either GitWorktreeFailure [FilePath])
checkedOutSubmodules = send . CheckedOutSubmodules


-- | One fetch from @origin@ for every pull request's close-out, its
-- refspecs 'closingRefspecs', with @--prune --no-tags@, git's own
-- terminal prompt off and no terminal on stdin (ssh or an askpass
-- program may still prompt): each base into its remote-tracking ref, each
-- head's branches into theirs with a deleted head's ref pruned, and each
-- pull ref's commit brought into the clone. It writes the
-- remote-tracking refs and @FETCH_HEAD@ alone; a fetch git refuses is a
-- failure with git's line.
fetchClosing :: (GitWorktree :> es) => FilePath -> NonEmpty ClosingFetch -> Eff es (Either GitWorktreeFailure ())
fetchClosing root fetches = send $ FetchClosing root fetches


-- | Remove the linked worktree at the path (@git worktree remove
-- \<path\>@, never @--force@, git-worktree(1)), run from the first
-- directory, the main checkout. git declines a worktree with a tracked
-- change, an untracked file, a checked-out submodule or a lock, and
-- removes its ignored entries with it.
removeWorktree :: (GitWorktree :> es) => FilePath -> FilePath -> Eff es (Either GitWorktreeFailure GitWriteExit)
removeWorktree root path = send $ RemoveWorktree root path


-- | Switch the worktree at the directory to the local branch (@git
-- switch \<branch\>@, git-switch(1)).
switchToBranch :: (GitWorktree :> es) => FilePath -> Branch -> Eff es (Either GitWorktreeFailure GitWriteExit)
switchToBranch root branch = send $ SwitchToBranch root branch


-- | Switch the worktree at the directory to a new local branch made at
-- its remote-tracking branch (@git switch --no-track -c \<branch\>
-- refs/remotes/origin/\<branch\>@, git-switch(1)): no tracking set up,
-- which a single-branch clone cannot take.
switchToNewBranch :: (GitWorktree :> es) => FilePath -> Branch -> Eff es (Either GitWorktreeFailure GitWriteExit)
switchToNewBranch root branch = send $ SwitchToNewBranch root branch


-- | Delete the local branch (@git branch -D \<branch\>@,
-- git-branch(1)), whatever git's own merged check says: the caller
-- holds its proof. git declines a branch a worktree has checked out.
deleteBranch :: (GitWorktree :> es) => FilePath -> Branch -> Eff es (Either GitWorktreeFailure GitWriteExit)
deleteBranch root branch = send $ DeleteBranch root branch


-- | Fast-forward the branch the worktree at the directory has checked
-- out to @origin/\<branch\>@ (@git merge --ff-only@, git-merge(1)); git
-- declines when the branch has diverged.
fastForwardBranch :: (GitWorktree :> es) => FilePath -> Branch -> Eff es (Either GitWorktreeFailure GitWriteExit)
fastForwardBranch root branch = send $ FastForwardBranch root branch


-- | Move the branch's ref to the first commit only from the second, the
-- tip read (@git update-ref refs/heads/\<branch\> \<new\> \<old\>@,
-- git-update-ref(1)): git declines when the ref no longer points at the
-- old commit.
moveBranchRef
    :: (GitWorktree :> es) => FilePath -> Branch -> Sha -> Sha -> Eff es (Either GitWorktreeFailure GitWriteExit)
moveBranchRef root branch new old = send $ MoveBranchRef root branch new old


-- | A worktree as git lists it.
data ListedWorktree = ListedWorktree
    { path :: FilePath
    -- ^ Its root, absolute.
    , branch :: Maybe Branch
    -- ^ The branch checked out there; 'Nothing' for a detached @HEAD@.
    , lock :: WorktreeLock
    -- ^ Whether it is locked.
    }
    deriving stock (Eq, Show)


-- | Whether a worktree is locked (git-worktree(1), lock), which its
-- removal refuses.
data WorktreeLock
    = -- | Not locked.
      Unlocked
    | -- | Locked.
      Locked
    deriving stock (Eq, Show, Bounded, Enum)


-- | The worktrees of @git worktree list --porcelain -z@: each record its
-- NUL-ended fields, ended by an empty field; @worktree \<path\>@ first,
-- @branch refs/heads/\<name\>@ for a branch, @locked@ (with a reason
-- or none) for a lock; a record marked @prunable@ is left out; the other
-- fields are passed over (git-worktree(1), PORCELAIN FORMAT). From
-- @worktree \/w\\0HEAD \<sha\>\\0branch refs\/heads\/main\\0locked\\0\\0@ the one
-- worktree is @\/w@ on @main@, locked.
parseListedWorktrees :: Text -> Either Text [ListedWorktree]
parseListedWorktrees raw = traverse record $ filter kept $ records $ T.splitOn "\0" raw
  where
    records fields = case break T.null fields of
        (taken, []) -> [taken]
        (taken, _ : rest) -> taken : records rest
    kept fields = not (null fields) && not (any (fieldNamed "prunable") fields)
    fieldNamed name field = field == name || (name <> " ") `T.isPrefixOf` field
    record = \case
        first' : attributes
            | Just path <- T.stripPrefix "worktree " first'
            , not (T.null path) -> do
                branch <- traverse parseBranch $ firstOf (T.stripPrefix "branch refs/heads/") attributes
                let lock = if any (fieldNamed "locked") attributes then Locked else Unlocked
                pure ListedWorktree {path = T.unpack path, branch, lock}
        other -> Left $ "not a worktree record: " <> T.intercalate " " other
    firstOf pick = foldr (\field found -> pick field <|> found) Nothing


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
        RemoteBranch branch -> "refs/remotes/origin/" <> branch.unBranch
        CommitById sha -> sha.unSha


-- | The checked-out submodules' paths from @git submodule status@: one
-- line each, its first character a space (checked out at the recorded
-- commit), @+@ (at another commit), @U@ (in conflict) or @-@ (not
-- checked out, left out), then the commit, a space and the path, and,
-- for a checked-out one, a space and the @git describe@ form in
-- parentheses (git-submodule(1), status). From @ \<sha\> lib\/dep
-- (v1.0)@ and @-\<sha\> other@ it is @[lib\/dep]@.
parseCheckedOutSubmodules :: Text -> Either Text [FilePath]
parseCheckedOutSubmodules raw = fmap concat $ traverse line $ filter (not . T.null) $ T.lines raw
  where
    line text = case T.uncons text of
        Just (mark, rest)
            | mark == '-' -> Right []
            | mark `elem` [' ', '+', 'U'] -> case T.breakOn " " rest of
                (_, afterSha)
                    | Just named <- T.stripPrefix " " afterSha, not (T.null named) -> Right [T.unpack $ pathOf named]
                _ -> Left $ "not a submodule line: " <> text
        _ -> Left $ "not a submodule line: " <> text
    pathOf named
        | ")" `T.isSuffixOf` named
        , (before, described) <- T.breakOnEnd " (" named
        , not (T.null described) =
            T.dropEnd 2 before
        | otherwise = named


-- | Why git gave no answer to a close-out's read or write: a write git
-- ran and declined is the write's own answer ('GitWriteExit'), so a
-- write fails with 'WorktreeGitUnavailable' alone.
data GitWorktreeFailure
    = -- | git could not run.
      WorktreeGitUnavailable ProcessFailure
    | -- | git exited nonzero on a read, or on the fetch.
      WorktreeGitExited WorktreeExitedData
    | -- | What git printed on a read could not be parsed.
      WorktreeOutputUnexpected WorktreeUnexpectedData
    deriving stock (Eq, Show)


-- | A read git exited nonzero on.
data WorktreeExitedData = WorktreeExitedData
    { read :: WorktreeRead
    -- ^ Which read.
    , code :: NonZeroExit
    -- ^ Its exit code.
    , line :: Text
    -- ^ The first non-empty line git wrote to stderr, echoed as it is;
    -- @(no message)@ when there is none.
    }
    deriving stock (Eq, Show)


-- | A read whose output could not be parsed.
data WorktreeUnexpectedData = WorktreeUnexpectedData
    { read :: WorktreeRead
    -- ^ Which read.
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
    | -- | The checked-out submodules.
      ReadSubmodules
    | -- | The close-out's fetch.
      ReadClosingFetch
    deriving stock (Eq, Show, Bounded, Enum)


-- | One line: the read that failed and how, or, when git could not run,
-- the process failure's own line.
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
        ReadSubmodules -> "listing the checked-out submodules"
        ReadClosingFetch -> "fetching from origin"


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
        (>>= parsed ReadListedWorktrees parseListedWorktrees)
            <$> readOf ReadListedWorktrees root ["worktree", "list", "--porcelain", "-z"]
    -- git-rev-parse(1): --verify --quiet exits 1, silently, when the
    -- revision names nothing here.
    RevisionCommit root revision ->
        (>>= commitOrNone)
            <$> run root ["rev-parse", "--verify", "--quiet", revisionArgument revision]
    -- --untracked-files=all lists each untracked file; --ignored=matching
    -- lists each ignored entry as its pattern matches it, an ignored
    -- directory one row (git-status(1)); status.renames and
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
    CheckedOutSubmodules path ->
        (>>= parsed ReadSubmodules parseCheckedOutSubmodules) <$> readOf ReadSubmodules path ["submodule", "status"]
    FetchClosing root fetches ->
        (>>= void . mustExitZero ReadClosingFetch)
            <$> runUnprompted root (["fetch", "--prune", "--no-tags", "origin"] <> closingRefspecs fetches)
    RemoveWorktree root path -> written <$> run root ["worktree", "remove", T.pack path]
    SwitchToBranch root branch -> written <$> run root ["switch", branch.unBranch]
    SwitchToNewBranch root branch ->
        written <$> run root ["switch", "--no-track", "-c", branch.unBranch, "refs/remotes/origin/" <> branch.unBranch]
    DeleteBranch root branch -> written <$> run root ["branch", "-D", branch.unBranch]
    -- The full ref names the remote-tracking branch even beside a local
    -- branch named origin/<b>.
    FastForwardBranch root branch ->
        written <$> run root ["merge", "--ff-only", "refs/remotes/origin/" <> branch.unBranch]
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


-- | The git runs that reach the remote in one 'fetchClosing', the count
-- it adds to the request count: one per call, whatever the pull requests
-- named. The transport's HTTP requests are not counted.
fetchClosingRequests :: Int
fetchClosingRequests = 1
