{-# LANGUAGE TypeFamilies #-}

{- | Asking git about a checkout, through the @git@ program run as an
argv over the 'Process' effect: the checkout root and its origin URL
from a folder, @HEAD@, whether a branch is pushed and at a commit, the
rows of @git status@, the tracked files, the merge base with the default
branch and the commit messages since it. Every read is local: nothing
here touches the network or writes to the checkout. The remote is the
one named @origin@.
-}
module AgentSessionTools.Git
    ( Git (..)
    , repoRoot
    , originUrl
    , headSha
    , branchStanding
    , statusRows
    , trackedFiles
    , mergeBase
    , commitsSince

      -- * What the reads answer
    , Standing (..)
    , StatusRow (..)
    , StatusCode (..)
    , statusCode
    , parseStatusRows
    , BaseRef (..)
    , defaultBaseRef
    , Commit (..)
    , parseCommits

      -- * Failures
    , GitFailure (..)
    , GitRead (..)
    , describeGitFailure
    , runGitProcess
    ) where

import Data.Bifunctor (first)
import Data.ByteString (ByteString)
import Data.Text (Text)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)

import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Data.Text.Encoding.Error qualified as TE

import AgentSessionTools.GitHub.Types (Branch (..), NonZeroExit (unNonZeroExit), Sha (..), mkSha)
import AgentSessionTools.Process
    ( Argv (..)
    , Finished (..)
    , Process
    , ProcessFailure
    , ProgramExit (..)
    , describeProcessFailure
    , runProgram
    )


-- | The git reads.
data Git :: Effect where
    RepoRoot :: FilePath -> Git m (Either GitFailure FilePath)
    OriginUrl :: FilePath -> Git m (Either GitFailure Text)
    HeadSha :: FilePath -> Git m (Either GitFailure Sha)
    BranchStanding :: FilePath -> Branch -> Sha -> Git m (Either GitFailure Standing)
    StatusRows :: FilePath -> Git m (Either GitFailure [StatusRow])
    TrackedFiles :: FilePath -> Git m (Either GitFailure [FilePath])
    MergeBase :: FilePath -> BaseRef -> Git m (Either GitFailure (Maybe Sha))
    CommitsSince :: FilePath -> Maybe Sha -> Git m (Either GitFailure [Commit])


type instance DispatchOf Git = Dynamic


-- | The root of the checkout a folder is in, as an absolute path.
repoRoot :: (Git :> es) => FilePath -> Eff es (Either GitFailure FilePath)
repoRoot = send . RepoRoot


-- | The URL of the checkout's @origin@ remote, as the checkout spells it.
originUrl :: (Git :> es) => FilePath -> Eff es (Either GitFailure Text)
originUrl = send . OriginUrl


-- | The commit @HEAD@ is at.
headSha :: (Git :> es) => FilePath -> Eff es (Either GitFailure Sha)
headSha = send . HeadSha


-- | Whether the branch is pushed, and at the commit, as the last push or
-- fetch left the remote-tracking ref @origin/<branch>@.
branchStanding :: (Git :> es) => FilePath -> Branch -> Sha -> Eff es (Either GitFailure Standing)
branchStanding root branch sha = send $ BranchStanding root branch sha


-- | The rows of @git status@: every changed or untracked path.
statusRows :: (Git :> es) => FilePath -> Eff es (Either GitFailure [StatusRow])
statusRows = send . StatusRows


-- | Every path git tracks, relative to the root, in git's order.
trackedFiles :: (Git :> es) => FilePath -> Eff es (Either GitFailure [FilePath])
trackedFiles = send . TrackedFiles


-- | The merge base of @HEAD@ and the base ref; 'Nothing' when the ref
-- does not exist in the checkout (never fetched) or shares no history.
mergeBase :: (Git :> es) => FilePath -> BaseRef -> Eff es (Either GitFailure (Maybe Sha))
mergeBase root base = send $ MergeBase root base


-- | The commits after the base up to @HEAD@, newest first; with no base,
-- every commit @HEAD@ reaches.
commitsSince :: (Git :> es) => FilePath -> Maybe Sha -> Eff es (Either GitFailure [Commit])
commitsSince root base = send $ CommitsSince root base


-- | Where a branch stands on the remote.
data Standing
    = -- | No @origin/<branch>@: never pushed, or not fetched since.
      NotPushed
    | -- | Pushed, at another commit than the one asked about.
      PushedElsewhere Sha
    | -- | Pushed, at the commit asked about.
      PushedAtCommit
    deriving stock (Eq, Show)


-- | One row of @git status@: the two status columns and the path.
data StatusRow = StatusRow
    { index :: StatusCode
    -- ^ The first column: the index against @HEAD@.
    , workTree :: StatusCode
    -- ^ The second column: the work tree against the index.
    , path :: FilePath
    -- ^ The path, relative to the root; for a rename or a copy, the new
    -- one.
    , renamedFrom :: Maybe FilePath
    -- ^ The old path of a rename or a copy.
    }
    deriving stock (Eq, Show)


-- | A status column's value; the letter is git's (@git-status(1)@, the
-- short format).
data StatusCode
    = -- | A space.
      Unmodified
    | -- | @M@
      Modified
    | -- | @T@
      TypeChanged
    | -- | @A@
      Added
    | -- | @D@
      Deleted
    | -- | @R@
      Renamed
    | -- | @C@
      Copied
    | -- | @U@
      Unmerged
    | -- | @?@
      Untracked
    | -- | @!@
      Ignored
    deriving stock (Eq, Show, Bounded, Enum)


-- | A status column from git's letter; a letter git does not document is
-- refused by name.
statusCode :: Char -> Either Text StatusCode
statusCode = \case
    ' ' -> Right Unmodified
    'M' -> Right Modified
    'T' -> Right TypeChanged
    'A' -> Right Added
    'D' -> Right Deleted
    'R' -> Right Renamed
    'C' -> Right Copied
    'U' -> Right Unmerged
    '?' -> Right Untracked
    '!' -> Right Ignored
    other -> Left $ "not a status letter: " <> T.singleton other


-- | The rows of @git status --porcelain=v1 -z@: each entry is the two
-- letters, a space and the path, ended by NUL; a rename or copy entry is
-- followed by the old path as its own NUL-ended field (@git-status(1)@,
-- the @-z@ format). From @ M a.txt\\0R  new.txt\\0old.txt\\0?? b\\0@ the
-- rows are @a.txt@ modified in the work tree, @new.txt@ renamed from
-- @old.txt@, and @b@ untracked.
parseStatusRows :: Text -> Either Text [StatusRow]
parseStatusRows raw = go $ filter (not . T.null) $ T.splitOn "\0" raw
  where
    go [] = Right []
    go (entry : rest) = do
        (index, workTree, path) <- fields entry
        if index `elem` [Renamed, Copied] || workTree `elem` [Renamed, Copied]
            then case rest of
                old : rest' -> (StatusRow {index, workTree, path, renamedFrom = Just $ T.unpack old} :) <$> go rest'
                [] -> Left $ "a rename of " <> T.pack path <> " names no old path"
            else (StatusRow {index, workTree, path, renamedFrom = Nothing} :) <$> go rest
    fields entry = case T.unpack $ T.take 3 entry of
        [x, y, ' '] | T.length entry > 3 -> (,,T.unpack (T.drop 3 entry)) <$> statusCode x <*> statusCode y
        _ -> Left $ "not a status entry: " <> entry


-- | The ref the merge base is taken against: @origin/<branch>@ for a
-- profile's default base, @origin/HEAD@ without one.
newtype BaseRef = BaseRef {unBaseRef :: Text}
    deriving stock (Eq, Ord, Show)


-- | The base ref for a profile's default base, or @origin/HEAD@ without
-- one (the tool's own checkout, say).
defaultBaseRef :: Maybe Branch -> BaseRef
defaultBaseRef = \case
    Just branch -> BaseRef $ "origin/" <> branch.unBranch
    Nothing -> BaseRef "origin/HEAD"


-- | A commit and its message.
data Commit = Commit
    { sha :: Sha
    , message :: Text
    -- ^ The subject and the body, trailing blank lines dropped.
    }
    deriving stock (Eq, Show)


-- | The commits of @git log -z --format=%H%n%B@: each record is the
-- commit id, a newline and the raw message, ended by NUL. From
-- @<40 digits>\\nSubject\\n\\nBody\\n\\0@ the one commit's message is
-- @Subject\\n\\nBody@.
parseCommits :: Text -> Either Text [Commit]
parseCommits raw = traverse commit $ filter (not . T.null) $ T.splitOn "\0" raw
  where
    commit record = do
        let (idLine, rest) = T.breakOn "\n" record
        sha <- mkSha $ T.strip idLine
        pure Commit {sha, message = T.stripEnd $ T.drop 1 rest}


-- | Why git gave no answer.
data GitFailure
    = -- | git could not run.
      GitUnavailable ProcessFailure
    | -- | git exited nonzero on the read: its code, and the first line it
      -- wrote to stderr (its @fatal:@ line; hints follow it), echoed as it
      -- is.
      GitExited GitRead NonZeroExit Text
    | -- | What git printed on the read could not be parsed: why.
      GitOutputUnexpected GitRead Text
    deriving stock (Eq, Show)


-- | Which read failed.
data GitRead
    = ReadRoot
    | ReadOrigin
    | ReadHead
    | ReadStanding
    | ReadStatus
    | ReadTracked
    | ReadMergeBase
    | ReadCommits
    deriving stock (Eq, Show, Bounded, Enum)


-- | One line: the read, what failed, and the next step where there is
-- one.
describeGitFailure :: GitFailure -> Text
describeGitFailure = \case
    GitUnavailable failure -> describeProcessFailure failure
    GitExited which code line ->
        "git exited " <> T.pack (show code.unNonZeroExit) <> " " <> reading which <> ": " <> line
    GitOutputUnexpected which why -> "git printed something unexpected " <> reading which <> ": " <> why
  where
    reading = \case
        ReadRoot -> "finding the checkout root"
        ReadOrigin -> "reading the origin URL"
        ReadHead -> "reading HEAD"
        ReadStanding -> "reading the remote-tracking branch"
        ReadStatus -> "reading the status"
        ReadTracked -> "listing the tracked files"
        ReadMergeBase -> "finding the merge base"
        ReadCommits -> "reading the commit messages"


-- | The real git, run as @git -C <folder> ...@ through the Process
-- effect.
runGitProcess :: (Process :> es) => Eff (Git : es) a -> Eff es a
runGitProcess = interpret_ $ \case
    RepoRoot cwd -> fmap (T.unpack . firstLine) <$> git ReadRoot cwd ["rev-parse", "--show-toplevel"]
    OriginUrl root -> fmap firstLine <$> git ReadOrigin root ["remote", "get-url", "origin"]
    HeadSha root -> (>>= parsed ReadHead mkSha . firstLine) <$> git ReadHead root ["rev-parse", "HEAD"]
    BranchStanding root branch sha ->
        verify ReadStanding root ("refs/remotes/origin/" <> branch.unBranch) >>= \case
            Left failure -> pure $ Left failure
            Right Nothing -> pure $ Right NotPushed
            Right (Just remote) -> pure $ Right $ if remote == sha then PushedAtCommit else PushedElsewhere remote
    StatusRows root ->
        (>>= parsed ReadStatus parseStatusRows) <$> git ReadStatus root ["status", "--porcelain=v1", "-z"]
    TrackedFiles root ->
        fmap (map T.unpack . filter (not . T.null) . T.splitOn "\0") <$> git ReadTracked root ["ls-files", "-z"]
    MergeBase root base ->
        verify ReadMergeBase root base.unBaseRef >>= \case
            Left failure -> pure $ Left failure
            Right Nothing -> pure $ Right Nothing
            Right (Just _) -> (>>= zeroOrOne ReadMergeBase) <$> run root ["merge-base", "HEAD", base.unBaseRef]
    CommitsSince root base ->
        (>>= parsed ReadCommits parseCommits)
            <$> git ReadCommits root ["log", "-z", "--format=%H%n%B", maybe "HEAD" (\sha -> sha.unSha <> "..HEAD") base]
  where
    -- A read that must exit zero: its stdout.
    git which root arguments =
        run root arguments >>= \case
            Left failure -> pure $ Left failure
            Right finished -> pure $ case finished.exit of
                ExitedZero -> Right $ decode finished.stdout
                ExitedNonZero code -> Left $ GitExited which code $ errorLine finished.stderr
    -- @rev-parse --verify --quiet@: the object the ref names, or Nothing
    -- when the ref does not exist (exit 1, as git-rev-parse(1) documents
    -- @--quiet@).
    verify which root ref = (>>= zeroOrOne which) <$> run root ["rev-parse", "--verify", "--quiet", ref]
    -- A read whose exit 1 is an answer (nothing there) and whose exit 0
    -- prints a commit id.
    zeroOrOne which finished = case finished.exit of
        ExitedZero -> Just <$> parsed which mkSha (firstLine $ decode finished.stdout)
        ExitedNonZero code
            | code.unNonZeroExit == 1 -> Right Nothing
            | otherwise -> Left $ GitExited which code $ errorLine finished.stderr
    run root arguments =
        first GitUnavailable <$> runProgram Argv {program = "git", arguments = "-C" : T.pack root : arguments}
    parsed which parse = first (GitOutputUnexpected which) . parse
    firstLine :: Text -> Text
    firstLine = T.strip . T.takeWhile (/= '\n')
    errorLine out = case filter (not . T.null) $ T.lines $ decode out of
        line : _ -> line
        [] -> "(no message)"
    decode :: ByteString -> Text
    decode = TE.decodeUtf8With TE.lenientDecode
