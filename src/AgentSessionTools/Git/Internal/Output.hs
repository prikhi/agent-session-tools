{- | What git prints, parsed: the entries of @git ls-files --stage@, the
records of @git log@ and the added lines of @git log -p@ (with that
read's arguments, 'addedLinesArguments', and the commits a log read
covers, 'logRange'), the worktrees of @git worktree list@ and the
commits of a range with their subjects, each with the type it reads
into beside it, and a NUL-ended listing of paths, read
into plain paths (the rows of @git status@ are
"AgentSessionTools.Git.Internal.Status", and a diff's hunks
"AgentSessionTools.Git.Internal.Diff"); and what a write answered
('GitWriteExit', read by 'writeAnswer'), the environment of a run that
reaches the remote ('unpromptedEnvironment'), which operation in progress blocks a commit of chosen paths
('InProgress'), where a branch stands on the remote ('RemoteStanding'),
the origin URL git printed less an http(s) userinfo ('withoutUserInfo')
and the ref a merge base is taken against ('BaseRef',
'defaultBaseRef'). Beside the types: 'isFile', which tracked kinds are
files the scan reads; 'allowEntryMayName', which kinds an allow entry
may name; and 'quotedByGit', whether git quoted a path it printed. Pure.
-}
module AgentSessionTools.Git.Internal.Output
    ( TrackedFile (..)
    , TrackedKind (..)
    , parseTrackedKind
    , isFile
    , allowEntryMayName
    , parseTrackedFiles
    , Commit (..)
    , parseCommits
    , AddedLine (..)
    , quotedByGit
    , addedLinesArguments
    , logRange
    , parseAddedLines
    , parseNulPaths
    , Worktree (..)
    , parseWorktrees
    , RangeCommit (..)
    , parseRangeCommits
    , GitWriteExit (..)
    , GitDeclinedData (..)
    , writeAnswer
    , unpromptedEnvironment
    , InProgress (..)
    , RemoteStanding (..)
    , withoutUserInfo
    , BaseRef (..)
    , defaultBaseRef
    ) where

import Control.Applicative ((<|>))
import Data.Aeson (FromJSON, ToJSON)
import Data.List (isPrefixOf)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import GHC.Generics (Generic)

import Data.Text qualified as T

import AgentSessionTools.Git.Internal.Diff (HunkHeader (..), hunkHeader)
import AgentSessionTools.GitHub.Types (Branch (..), NonZeroExit, Sha (..), parseBranch, parseSha)
import AgentSessionTools.Process (EnvironmentEdit (..), Finished (..), ProgramExit (..))
import AgentSessionTools.Text (decodeLenient)


-- | One entry of git's index: its path and what kind of entry it is.
data TrackedFile = TrackedFile
    { path :: FilePath
    -- ^ Relative to the root.
    , kind :: TrackedKind
    -- ^ From the entry's mode.
    }
    deriving stock (Eq, Show)


-- | What an index entry is, by its mode (@gitformat-index(5)@: the mode's
-- object type is a regular file, a symbolic link or a gitlink, and a
-- regular file's permission is 0644 or 0755).
data TrackedKind
    = -- | @100644@
      RegularFile
    | -- | @100755@
      ExecutableFile
    | -- | @120000@: the entry is the link itself, not what it points at.
      SymbolicLink
    | -- | @160000@: a gitlink, which a submodule is.
      Submodule
    deriving stock (Eq, Ord, Show, Bounded, Enum)


-- | A kind from git's mode; a mode git does not document is refused by
-- name.
parseTrackedKind :: Text -> Either Text TrackedKind
parseTrackedKind = \case
    "100644" -> Right RegularFile
    "100755" -> Right ExecutableFile
    "120000" -> Right SymbolicLink
    "160000" -> Right Submodule
    other -> Left $ "not an index mode: " <> other


-- | Whether an entry of this kind is a file whose content is on disk,
-- which the scan reads: a regular or an executable file. A symbolic
-- link (the entry is the link itself) and a gitlink (a commit) are not.
isFile :: TrackedKind -> Bool
isFile = \case
    RegularFile -> True
    ExecutableFile -> True
    SymbolicLink -> False
    Submodule -> False


-- | Whether an allow entry (a profile's @[[private.allow]]@ table) may
-- name a tracked path of this kind: a regular or an executable file, or
-- a symbolic link. A commit that adds a link puts the link's target in
-- an added line under the link's path, and an entry naming the link
-- allows a hit there; the link's content on disk is not scanned. A
-- gitlink (a submodule) is not: its only added line is git's
-- @Subproject commit <sha>@, and the scan reads no file in it, so an
-- entry naming one could allow nothing.
allowEntryMayName :: TrackedKind -> Bool
allowEntryMayName = \case
    RegularFile -> True
    ExecutableFile -> True
    SymbolicLink -> True
    Submodule -> False


-- | The entries of @git ls-files -z --stage@: each is the mode, the
-- object id and the stage, a tab and the path, ended by NUL
-- (@git-ls-files(1)@, @--stage@). From @100644 <id> 0\\ta.txt\\0120000 <id>
-- 0\\tlink\\0@ the entries are @a.txt@, a regular file, and @link@, a
-- symbolic link.
parseTrackedFiles :: Text -> Either Text [TrackedFile]
parseTrackedFiles raw = traverse entry $ filter (not . T.null) $ T.splitOn "\0" raw
  where
    entry record = case T.breakOn "\t" record of
        (fields, tabbed)
            | mode : _ <- T.words fields
            , Just path <- T.stripPrefix "\t" tabbed
            , not (T.null path) ->
                (\kind -> TrackedFile {path = T.unpack path, kind}) <$> parseTrackedKind mode
        _ -> Left $ "not an index entry: " <> record


-- | A commit and its message.
data Commit = Commit
    { sha :: Sha
    -- ^ The commit's id.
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
        sha <- parseSha $ T.strip idLine
        pure Commit {sha, message = T.stripEnd $ T.drop 1 rest}


-- | A line a commit added.
data AddedLine = AddedLine
    { commit :: Sha
    -- ^ The commit that added it.
    , file :: FilePath
    -- ^ The file it was added to, relative to the root, as the commit's
    -- @+++@ header spells it ('parseAddedLines').
    , lineNumber :: Int
    -- ^ The line's number in the file as the commit left it, counted
    -- from 1.
    , text :: Text
    -- ^ The line, without its @+@.
    }
    deriving stock (Eq, Show)


-- | Whether git quoted this path when it printed it: a quoted path
-- begins with a double quote. Even with @core.quotePath=false@, git
-- quotes a path holding a double quote, a backslash or an ASCII control
-- character (@git-config(1)@, @core.quotePath@), and such a path is kept
-- as printed, quotes and escapes included ('AddedLine'). From
-- @\"tab\\there.txt\"@ it is True; from @pkg/a.cabal@, False.
quotedByGit :: FilePath -> Bool
quotedByGit = ("\"" `isPrefixOf`)


-- | The arguments of the added-lines read, after @git -C <root>@: the
-- patch log of the commits in 'logRange', as 'parseAddedLines' reads it.
-- From no base, the arguments end @HEAD --@.
addedLinesArguments :: Maybe Sha -> [Text]
addedLinesArguments base =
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
    -- The closing -- is the rule of the comment above CommitsSince in
    -- "AgentSessionTools.Git".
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
    , logRange base
    , "--"
    ]


-- | The commits a log read covers: those after the base up to @HEAD@, or
-- every commit @HEAD@ reaches with no base. From no base it is @HEAD@;
-- from the base @a0b1...@, @a0b1.....HEAD@.
logRange :: Maybe Sha -> Text
logRange = maybe "HEAD" (\sha -> sha.unSha <> "..HEAD")


-- | The added lines of @git -c core.quotePath=false
-- -c diff.suppressBlankEmpty=false -c log.showRoot=true log -p
-- --no-prefix --no-color --no-ext-diff --format=%x00%H@: each commit's
-- record starts with NUL, its id and a newline, then its patch
-- (@git-diff(1)@, "Generating patch text with -p"): a @diff --git@ line
-- per file, its header lines, then hunks. A hunk's
-- @\@\@ -<start>[,<count>] +<start>[,<count>] \@\@@ line says where its
-- lines start on each side and how many there are. Each line after it
-- is context (a space), added (@+@) or removed (@-@), counted against
-- the two counts; a @\\ No newline at end of file@ line counts for
-- neither. Any other line, an empty one included, ends the hunk early:
-- the hunk's remaining lines are read as if between hunks, so its added
-- lines from there on are lost with no error. The command's
-- @diff.suppressBlankEmpty=false@ keeps an empty context line's space
-- (@git-config(1)@), so no hunk in its output holds an empty line. The
-- command's @log.showRoot=true@, git's default, keeps the root commit's
-- patch when a checkout or user config turns it off (@git-config(1)@,
-- @log.showRoot@).
-- The file is the @+++@ header's path, without the tab git ends it with
-- when the path holds a space. No git page documents that tab; the
-- @pkg/my file.cabal@ case in test/AgentSessionTools/GitTest.hs shows it.
-- A @+++ /dev/null@ header (a deletion) adds nothing. A path git quotes
-- even with @core.quotePath=false@ is kept as printed, quotes and escapes
-- included ('quotedByGit'). From a record with @+++ a.txt@ and
-- @\@\@ -0,0 +1,2 \@\@@ followed by @+one@ and @+two@, the added lines are
-- @a.txt@ 1 @one@ and @a.txt@ 2 @two@.
parseAddedLines :: Text -> Either Text [AddedLine]
parseAddedLines raw = case T.splitOn "\0" raw of
    "" : records -> concat <$> traverse record records
    other : _ -> Left $ "not a patch record: " <> T.take 80 other
    [] -> Right []
  where
    record text = do
        let (idLine, rest) = T.breakOn "\n" text
        sha <- parseSha $ T.strip idLine
        patchLines sha $ T.lines $ T.drop 1 rest


-- | The added lines of one commit's patch, as 'parseAddedLines' reads it.
patchLines :: Sha -> [Text] -> Either Text [AddedLine]
patchLines sha = outside Nothing
  where
    -- Between hunks: a +++ header names the file; a @@ line opens a hunk.
    outside file = \case
        [] -> Right []
        line : rest
            | Just header <- T.stripPrefix "+++ " line -> outside (fileOf header) rest
            | "@@ " `T.isPrefixOf` line -> do
                hunk <- hunkHeader line
                inHunk file hunk.oldCount hunk.newCount hunk.newStart rest
            | otherwise -> outside file rest
    -- A +++ header's path, less the tab git ends a spaced path with;
    -- Nothing for /dev/null.
    -- TODO: a path git quotes keeps its quotes and escapes here, and
    -- matchableFile in "AgentSessionTools.Scan.Types" lets no profile's
    -- [[private.allow]] entry match a line under such a header. When a
    -- profile first needs an allow entry for a quoted path, C-unquote the
    -- header here and remove matchableFile's quotedByGit clause in the
    -- same change (the Doubts of the allow entries' decision in
    -- docs/agents/decisions.md).
    fileOf header =
        let path = fromMaybe header $ T.stripSuffix "\t" header
         in if path == "/dev/null" then Nothing else Just $ T.unpack path
    -- Inside a hunk: the old and new counts left, and the next new line.
    inHunk file old new next lines'
        | old <= 0 && new <= 0 = outside file lines'
        | otherwise = case lines' of
            [] -> Right []
            line : rest -> case T.uncons line of
                Just (' ', _) -> inHunk file (old - 1) (new - 1) (next + 1) rest
                Just ('-', _) -> inHunk file (old - 1) new next rest
                Just ('+', added) ->
                    (addedIn file next added <>) <$> inHunk file old (new - 1) (next + 1) rest
                Just ('\\', _) -> inHunk file old new next rest
                _ -> outside file (line : rest)
    addedIn file lineNumber text = maybe [] (\found -> [AddedLine {commit = sha, file = found, lineNumber, text}]) file


-- | A worktree of the repository, as @git worktree list@ names it.
data Worktree = Worktree
    { path :: FilePath
    -- ^ Its root, absolute.
    , branch :: Maybe Branch
    -- ^ The branch checked out there; 'Nothing' when its @HEAD@ is
    -- detached, or the entry is a bare repository's.
    }
    deriving stock (Eq, Show)


-- | The worktrees of @git worktree list --porcelain -z@: each record is
-- its attribute fields, each NUL-ended, the record ended by an empty
-- field; the first field is @worktree <path>@, a branch checked out is
-- @branch refs/heads/<name>@, and the other fields (@HEAD@, @bare@,
-- @detached@, @locked@ and any git adds later) are passed over
-- (@git-worktree(1)@, PORCELAIN FORMAT). A record git marks @prunable@
-- (its directory gone) is left out, since no git command runs there.
-- From @worktree \/w\\0HEAD \<sha\>\\0branch refs\/heads\/main\\0\\0@ the
-- one worktree is @\/w@ on @main@.
parseWorktrees :: Text -> Either Text [Worktree]
parseWorktrees raw = traverse record $ filter kept $ records $ T.splitOn "\0" raw
  where
    records fields = case break T.null fields of
        (taken, []) -> [taken]
        (taken, _ : rest) -> taken : records rest
    kept fields = not (null fields) && not (any ("prunable" `T.isPrefixOf`) fields)
    record = \case
        first' : attributes
            | Just path <- T.stripPrefix "worktree " first'
            , not (T.null path) -> do
                branch <- traverse parseBranch $ firstJust (T.stripPrefix "branch refs/heads/") attributes
                pure Worktree {path = T.unpack path, branch}
        other -> Left $ "not a worktree record: " <> T.intercalate " " other
    firstJust pick = foldr (\field found -> pick field <|> found) Nothing


-- | A commit of a range, by its id and its subject.
data RangeCommit = RangeCommit
    { sha :: Sha
    -- ^ The commit's id.
    , subject :: Text
    -- ^ The message's first paragraph, its lines joined by spaces, as
    -- git's @%s@ prints it.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON RangeCommit


instance FromJSON RangeCommit


-- | The commits of @git log -z --first-parent --format=%H %s@: each
-- record is the commit id, a space and the subject, ended by NUL. From
-- @\<40 digits\> Add a\\0@ the one commit's subject is @Add a@.
parseRangeCommits :: Text -> Either Text [RangeCommit]
parseRangeCommits raw = traverse commit $ filter (not . T.null) $ T.splitOn "\0" raw
  where
    commit record = do
        let (idPart, rest) = T.breakOn " " record
        sha <- parseSha idPart
        pure RangeCommit {sha, subject = T.drop 1 rest}


-- | The paths of a listing whose names git ends each with NUL and prints
-- raw (@-z@, as @git diff --name-only -z@ and @git ls-tree --name-only
-- -z@ print them), an empty field dropped. From @a.txt\\0docs/tab\\tq.patch\\0@
-- the paths are @a.txt@ and @docs/tab\\tq.patch@, the tab kept.
parseNulPaths :: Text -> [FilePath]
parseNulPaths = map T.unpack . filter (not . T.null) . T.splitOn "\0"


-- | What git answered a write it ran: it took the write, or it declined
-- it (it exited nonzero: a hook failed, or git refused).
data GitWriteExit
    = -- | git exited zero: the write landed.
      WriteTaken
    | -- | git exited nonzero. A declined stage may have staged some of its
      -- paths and a declined commit made no commit; a declined merge may
      -- leave the merge in progress (@MERGE_HEAD@); a declined push left
      -- the remote as it was.
      WriteDeclined GitDeclinedData
    deriving stock (Eq, Show, Generic)


instance ToJSON GitWriteExit


-- | A write git declined.
data GitDeclinedData = GitDeclinedData
    { code :: NonZeroExit
    -- ^ git's exit code.
    , stderr :: Text
    -- ^ What git wrote to stderr, whole, decoded leniently: its own
    -- lines, and those of the hooks a commit or a merge ran, whose stdout
    -- git sends there too.
    , stdout :: Text
    -- ^ What git wrote to stdout, whole, decoded leniently: its reason
    -- when it finds nothing to commit, and a pre-push hook's output
    -- (git's refusal of the push is on stderr); a reader reads both.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON GitDeclinedData


-- | git's answer to a write from how it exited: taken at exit 0, else
-- declined with its exit code and its output. From exit 1 it is
-- 'WriteDeclined' with code 1.
writeAnswer :: Finished -> GitWriteExit
writeAnswer finished = case finished.exit of
    ExitedZero -> WriteTaken
    ExitedNonZero code ->
        WriteDeclined
            GitDeclinedData {code, stderr = decodeLenient finished.stderr, stdout = decodeLenient finished.stdout}


-- | A git run that reaches the remote: git's own prompt off (@GIT_TERMINAL_PROMPT=0@,
-- @git(1)@, ENVIRONMENT); ssh, or an askpass program git runs, may still prompt.
unpromptedEnvironment :: EnvironmentEdit
unpromptedEnvironment = EnvironmentEdit {removed = [], set = [("GIT_TERMINAL_PROMPT", "0")]}


-- | An operation in progress during which git makes no commit of chosen
-- paths (@git commit --only@ dies with @cannot do a partial commit
-- during a merge.@, or @... during a cherry-pick.@).
data InProgress
    = -- | A merge: @MERGE_HEAD@ exists.
      MergeInProgress
    | -- | A cherry-pick: @CHERRY_PICK_HEAD@ exists.
      CherryPickInProgress
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON InProgress


-- | Where a branch stands on the remote.
data RemoteStanding
    = -- | No @origin/<branch>@: never pushed, or not fetched since.
      NotPushed
    | -- | Pushed, at another commit than the one asked about.
      PushedElsewhere Sha
    | -- | Pushed, at the commit asked about.
      PushedAtCommit
    deriving stock (Eq, Show)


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
