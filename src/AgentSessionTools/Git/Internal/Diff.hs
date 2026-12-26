{- | What a diff of two commits prints, parsed: the hunks of @git diff
-U0@ ('Hunk', each with the lines it adds, 'parseHunks', the read's
arguments 'hunksArguments' beside it), and a hunk header's counts
('HunkHeader', 'hunkHeader') and a @+++@ header's path ('headerPath'),
which the added-lines parser of @git log -p@
("AgentSessionTools.Git.Internal.Output") reads its headers with too.
Pure.
-}
module AgentSessionTools.Git.Internal.Diff
    ( Hunk (..)
    , HunkLine (..)
    , hunksArguments
    , parseHunks
    , HunkHeader (..)
    , hunkHeader
    , headerPath
    ) where

import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Text.Read (readMaybe)

import Data.Text qualified as T

import AgentSessionTools.GitHub.Types (Sha (..))


-- | The arguments of the hunks read of a diff from the first commit to
-- the second, after @git -C <root>@, as 'parseHunks' reads it
-- (@git-diff(1)@): @-U0@ and @--inter-hunk-context=0@ print no context
-- line and keep each change its own hunk, over a @diff.interHunkContext@
-- that would join them; @diff.suppressBlankEmpty@ set to git's default,
-- as the added lines' read sets it; @--no-prefix@, @--no-color@,
-- @--no-ext-diff@ and @--no-textconv@ keep the patch git's own over a
-- config that changes it; @--submodule=short@ keeps a submodule's
-- default form; @core.quotePath=false@ prints a non-ASCII path raw; the
-- closing @--@ is the rule of the comment above @CommitsSince@ in
-- "AgentSessionTools.Git". From the commits @a...@ and @b...@ they end
-- @a... b... --@.
hunksArguments :: Sha -> Sha -> [Text]
hunksArguments from to =
    [ "-c"
    , "core.quotePath=false"
    , "-c"
    , "diff.suppressBlankEmpty=false"
    , "diff"
    , "-U0"
    , "--inter-hunk-context=0"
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


-- | One hunk of a diff of two commits: where it sits in the second
-- commit's file, and the lines it adds there.
data Hunk = Hunk
    { file :: FilePath
    -- ^ The file, relative to the root, as the hunk's @+++@ header spells
    -- it ('parseHunks').
    , newStart :: Int
    -- ^ The hunk's first line in the second commit's file, counted from
    -- 1; for a hunk that adds no line, the line before the lines it
    -- removed (0 at the file's start), as git prints it.
    , newCount :: Int
    -- ^ How many lines the hunk holds in the second commit's file.
    , added :: [HunkLine]
    -- ^ The lines the hunk adds, in order.
    }
    deriving stock (Eq, Show)


-- | A line of a file, with its number.
data HunkLine = HunkLine
    { lineNumber :: Int
    -- ^ Its number in the file, counted from 1.
    , text :: Text
    -- ^ The line, without its line end.
    }
    deriving stock (Eq, Show)


-- | The hunks of the diff 'hunksArguments' runs between two commits: a
-- @diff --git@ line per file, its header lines, then its hunks, each a
-- @\@\@ -<start>[,<count>]
-- +<start>[,<count>] \@\@@ line followed by the lines it removes (@-@)
-- and adds (@+@), counted against the two counts, with no context line
-- (@-U0@ and @--inter-hunk-context=0@); a @\\ No newline at end of file@
-- line counts for neither. A line outside the four prefixes, or the
-- text's end, ends a hunk with no error, so a hunk's count and its added
-- lines can disagree with the patch. The file is the @+++@ header's path, less the tab git
-- ends a spaced path with; a @+++ /dev/null@ header (a deletion) holds
-- no hunk this keeps. A binary file prints no hunk. From @+++ a.hs@,
-- @\@\@ -3 +3,2 \@\@@, @-old@, @+new@ and @+more@ the one hunk is at line
-- 3 of @a.hs@, two lines long, adding @new@ at 3 and @more@ at 4.
parseHunks :: Text -> Either Text [Hunk]
parseHunks = outside Nothing . T.lines
  where
    -- Between hunks: a +++ header names the file; a @@ line opens a hunk.
    outside file = \case
        [] -> Right []
        line : rest
            | Just header <- T.stripPrefix "+++ " line -> outside (headerPath header) rest
            | "@@ " `T.isPrefixOf` line -> do
                header <- hunkHeader line
                let (body, after) = hunkBody header.oldCount header.newCount header.newStart rest
                maybe id (\found -> (hunkOf found header body :)) file <$> outside file after
            | otherwise -> outside file rest
    hunkOf found header body =
        Hunk {file = found, newStart = header.newStart, newCount = header.newCount, added = body}
    -- A hunk's lines, the old and new counts left and the next new line's
    -- number: its added lines, and the lines after it.
    hunkBody old new next lines'
        | old <= 0 && new <= 0 = ([], lines')
        | otherwise = case lines' of
            [] -> ([], [])
            line : rest -> case T.uncons line of
                Just ('-', _) -> hunkBody (old - 1) new next rest
                Just ('+', addedText) ->
                    let (more, after) = hunkBody old (new - 1) (next + 1) rest
                     in (HunkLine {lineNumber = next, text = addedText} : more, after)
                Just ('\\', _) -> hunkBody old new next rest
                Just (' ', _) -> hunkBody (old - 1) (new - 1) (next + 1) rest
                _ -> ([], lines')


-- | A hunk header's counts: where its lines start on the new side, and
-- how many lines each side holds.
data HunkHeader = HunkHeader
    { oldCount :: Int
    -- ^ Lines on the old side.
    , newStart :: Int
    -- ^ The first line's number on the new side.
    , newCount :: Int
    -- ^ Lines on the new side.
    }


-- | A hunk header read; one that does not parse is refused by name. From
-- @\@\@ -3 +3,2 \@\@ f@ the old side holds 1 line and the new side 2 from
-- line 3.
hunkHeader :: Text -> Either Text HunkHeader
hunkHeader line = maybe (Left $ "not a hunk header: " <> line) Right $ do
    afterMinus <- T.stripPrefix "@@ -" line
    let (oldPart, afterOld) = T.breakOn " +" afterMinus
    afterPlus <- T.stripPrefix " +" afterOld
    let (newPart, _) = T.breakOn " @@" afterPlus
    (_, oldCount) <- range oldPart
    (newStart, newCount) <- range newPart
    pure HunkHeader {oldCount, newStart, newCount}
  where
    range part = case T.splitOn "," part of
        [start] -> (,1) <$> number start
        [start, count] -> (,) <$> number start <*> number count
        _ -> Nothing
    number = readMaybe . T.unpack


-- | A @+++@ header's path (what follows @+++ @), less the tab git ends a
-- spaced path with; 'Nothing' for @/dev/null@ (a deletion's new side).
-- From @a.hs@ it is @Just "a.hs"@, from @my file.hs@ followed by a tab
-- @Just "my file.hs"@, and from @/dev/null@ 'Nothing'.
-- TODO: a path git quotes keeps its quotes and escapes here, and
-- matchableFile in "AgentSessionTools.Scan.Types" lets no profile's
-- [[private.allow]] entry match a line under such a header. When a
-- profile first needs an allow entry for a quoted path, C-unquote the
-- header here and remove matchableFile's quotedByGit clause in the
-- same change (the Doubts of the allow entries' decision in
-- docs/agents/decisions.md).
headerPath :: Text -> Maybe FilePath
headerPath header =
    let path = fromMaybe header $ T.stripSuffix "\t" header
     in if path == "/dev/null" then Nothing else Just $ T.unpack path
