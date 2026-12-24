{-# LANGUAGE TypeFamilies #-}

{- | Asking git about a checkout: the checkout root and its origin URL
(less an http(s) userinfo) from a directory, @HEAD@, the branch it is
on, whether a branch is pushed and at a commit, the rows of @git
status@, the tracked entries
with their kinds, the merge base with the default branch, and the commit
messages, the added lines and the added files since it, through the @git@ program run as
an argv over the 'Process' effect. Every read is local: nothing here
touches the network or writes to the checkout. The remote is the one named
@origin@. What git prints is parsed by "AgentSessionTools.Git.Internal.Output"
and re-exported here; from the same module, 'isFile' says which tracked
kinds are files the scan reads, 'allowEntryMayName' which kinds an
allow entry may name, and 'quotedByGit' whether git quoted a path it
printed. Why git gave no answer is 'GitFailure', with its exit function
beside it.
-}
module AgentSessionTools.Git
    ( Git (..)
    , checkoutRoot
    , originUrl
    , withoutUserInfo
    , headSha
    , currentBranch
    , branchStanding
    , statusRows
    , trackedFiles
    , mergeBase
    , commitsSince
    , addedLinesSince
    , addedFilesSince

      -- * What the reads answer
    , RemoteStanding (..)
    , StatusRow (..)
    , StatusLetter (..)
    , statusLetter
    , statusLetterChar
    , parseStatusRows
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

      -- * Failures
    , GitFailure (..)
    , GitExitedData (..)
    , GitOutputUnexpectedData (..)
    , GitRead (..)
    , describeGitFailure
    , gitFailureExit
    , runGitProcess
    ) where

import Data.Aeson (ToJSON)
import Data.Bifunctor (first)
import Data.Text (Text)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)
import GHC.Generics (Generic)

import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Git.Internal.Output
    ( AddedLine (..)
    , Commit (..)
    , StatusLetter (..)
    , StatusRow (..)
    , TrackedFile (..)
    , TrackedKind (..)
    , allowEntryMayName
    , isFile
    , parseAddedLines
    , parseCommits
    , parseNulPaths
    , parseStatusRows
    , parseTrackedFiles
    , parseTrackedKind
    , quotedByGit
    , statusLetter
    , statusLetterChar
    )
import AgentSessionTools.GitHub.Types (Branch (..), NonZeroExit (unNonZeroExit), Sha (..), parseBranch, parseSha)
import AgentSessionTools.Process
    ( Argv (..)
    , Finished (..)
    , Process
    , ProcessFailure
    , ProgramExit (..)
    , describeProcessFailure
    , runProgram
    )
import AgentSessionTools.Text (decodeLenient, firstLine, showText)


-- | The git reads.
data Git :: Effect where
    -- | The checkout root of a directory.
    CheckoutRoot :: FilePath -> Git m (Either GitFailure FilePath)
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
    -- | Every entry git tracks.
    TrackedFiles :: FilePath -> Git m (Either GitFailure [TrackedFile])
    -- | The merge base of @HEAD@ and a ref.
    MergeBase :: FilePath -> BaseRef -> Git m (Either GitFailure (Maybe Sha))
    -- | The commits after a base, with their messages.
    CommitsSince :: FilePath -> Maybe Sha -> Git m (Either GitFailure [Commit])
    -- | The lines the commits after a base added.
    AddedLinesSince :: FilePath -> Maybe Sha -> Git m (Either GitFailure [AddedLine])
    -- | The paths @HEAD@ adds against a base.
    AddedFilesSince :: FilePath -> Maybe Sha -> Git m (Either GitFailure [FilePath])


type instance DispatchOf Git = Dynamic


-- | The root of the checkout a directory is in, as an absolute path.
checkoutRoot :: (Git :> es) => FilePath -> Eff es (Either GitFailure FilePath)
checkoutRoot = send . CheckoutRoot


-- | The URL of the checkout's @origin@ remote, as the checkout spells it,
-- less a userinfo part of an http(s) URL ('withoutUserInfo').
originUrl :: (Git :> es) => FilePath -> Eff es (Either GitFailure Text)
originUrl = send . OriginUrl


-- | An http(s) URL without its userinfo part: a CI runner spells its
-- origin as @https://x-access-token:TOKEN\@github.com/o/r.git@, and the
-- token must reach no output. From that spelling the URL is
-- @https://github.com/o/r.git@; an ssh URL's user (@git\@@) is part of
-- how git names the host and stays, as does an scp-like spelling.
withoutUserInfo :: Text -> Text
withoutUserInfo url = case T.breakOn "://" url of
    (scheme, rest)
        | scheme `elem` ["http", "https"]
        , (authority, path) <- T.breakOn "/" (T.drop 3 rest)
        , (_, host) <- T.breakOnEnd "@" authority
        , not (T.null host) ->
            scheme <> "://" <> host <> path
    _ -> url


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


-- | The rows of @git status@: every changed or untracked path.
statusRows :: (Git :> es) => FilePath -> Eff es (Either GitFailure [StatusRow])
statusRows = send . StatusRows


-- | Every entry git tracks, relative to the root, in git's order, each
-- with what kind of entry it is.
trackedFiles :: (Git :> es) => FilePath -> Eff es (Either GitFailure [TrackedFile])
trackedFiles = send . TrackedFiles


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


-- | Where a branch stands on the remote.
data RemoteStanding
    = -- | No @origin/<branch>@: never pushed, or not fetched since.
      NotPushed
    | -- | Pushed, at another commit than the one asked about.
      PushedElsewhere Sha
    | -- | Pushed, at the commit asked about.
      PushedAtCommit
    deriving stock (Eq, Show)


-- | The ref the merge base is taken against: @origin/<branch>@ for the
-- branch the caller compares with (the profile's default base for
-- @scan@, the open's base for @pr open@), @origin/HEAD@ without one. Its
-- JSON form is the ref's text.
newtype BaseRef = BaseRef {unBaseRef :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | The base ref for a branch to compare with (a profile's default base,
-- or the open's base), or @origin/HEAD@ without one (the tool's own
-- checkout, say).
defaultBaseRef :: Maybe Branch -> BaseRef
defaultBaseRef = \case
    Just branch -> BaseRef $ "origin/" <> branch.unBranch
    Nothing -> BaseRef "origin/HEAD"


-- | Why git gave no answer.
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
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON GitRead


-- | One line: the read, what failed, and the next step where there is
-- one.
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


-- | A git failure is a read the tool could not make, whichever way git
-- gave no answer.
gitFailureExit :: GitFailure -> Exit
gitFailureExit = \case
    GitUnavailable _ -> Unreachable
    GitExited _ -> Unreachable
    GitOutputUnexpected _ -> Unreachable


-- | The real git, run as @git -C <directory> ...@ through the Process
-- effect.
runGitProcess :: (Process :> es) => Eff (Git : es) a -> Eff es a
runGitProcess = interpret_ $ \case
    CheckoutRoot cwd -> fmap (T.unpack . firstLine) <$> git ReadRoot cwd ["rev-parse", "--show-toplevel"]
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
    TrackedFiles root ->
        (>>= parsed ReadTracked parseTrackedFiles) <$> git ReadTracked root ["ls-files", "-z", "--stage"]
    MergeBase root base ->
        verify ReadMergeBase root base.unBaseRef >>= \case
            Left failure -> pure $ Left failure
            Right Nothing -> pure $ Right Nothing
            Right (Just _) -> (>>= zeroOrOne ReadMergeBase parseSha) <$> run root ["merge-base", "HEAD", base.unBaseRef]
    -- A read whose command takes paths after its revisions ends with --:
    -- the two log reads below and the added files' diff (git-log(1),
    -- git-diff(1): "[--] [<path>...]" after the revisions). Without it, a
    -- file in the work tree, tracked or not, named like a revision there (a
    -- file named HEAD at the root; one named like the base's sha) makes the
    -- argument ambiguous and git exits 128 (gitcli(7): "When an argument can
    -- be misunderstood as either a revision or a path, they can be
    -- disambiguated by placing -- between them"). A read added here that
    -- names a revision ends with -- the same way, unless a spike beside such
    -- a file shows it passes: the reads above (rev-parse, symbolic-ref,
    -- merge-base) did, and so did the added files' ls-tree, which takes its
    -- tree-ish first and paths after it (git-ls-tree(1)).
    CommitsSince root base ->
        (>>= parsed ReadCommits parseCommits)
            <$> git ReadCommits root ["log", "-z", "--format=%H%n%B", range base, "--"]
    AddedLinesSince root base ->
        (>>= parsed ReadAddedLines parseAddedLines)
            <$> git
                ReadAddedLines
                root
                -- Each -c sets a key for this one git run and overrides the
                -- checkout's and the user's config; nothing is written
                -- (@git(1)@, @-c@).
                -- core.quotePath=false prints a non-ASCII path in a +++ header
                -- raw, as ls-files -z lists it, so the path matches its tracked
                -- entry (@git-config(1)@, @core.quotePath@).
                -- diff.suppressBlankEmpty=false is git's default, set here to
                -- override a checkout or user config that turns it on:
                -- parseAddedLines needs an empty context line's leading space
                -- (@git-config(1)@, @diff.suppressBlankEmpty@).
                -- log.showRoot=true is git's default, set here to override a
                -- config that turns it off: with it off git prints no patch for
                -- the root commit, so the read would miss a root commit's added
                -- lines: with no base, the first commit's; with a base, those
                -- of any root commit a merge brought into the range
                -- (@git-config(1)@, @log.showRoot@).
                [ "-c"
                , "core.quotePath=false"
                , "-c"
                , "diff.suppressBlankEmpty=false"
                , "-c"
                , "log.showRoot=true"
                , "log"
                , "-p"
                , "--no-prefix"
                , "--no-color"
                , "--no-ext-diff"
                , "--format=%x00%H"
                , range base
                , "--"
                ]
    -- With a base: the names the diff from it to HEAD adds (git-diff(1):
    -- -z prints each name raw and NUL-ended, --no-renames lists a name
    -- renamed into the range as added, --diff-filter=A keeps the added
    -- ones; --ignore-submodules=none lists an added submodule over a
    -- checkout's diff.ignoreSubmodules or a .gitmodules ignore setting; the
    -- closing -- as the comment above CommitsSince says).
    -- With none: every name HEAD's tree holds (git-ls-tree(1)).
    AddedFilesSince root base ->
        fmap parseNulPaths <$> git ReadAddedFiles root (addedFilesArguments base)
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
    -- The commits after the base, or every commit HEAD reaches; a read that
    -- names it ends with --, as the comment above CommitsSince says.
    range = maybe "HEAD" (\sha -> sha.unSha <> "..HEAD")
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
