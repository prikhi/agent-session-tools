{- | What @census scripts@ decides: over the names, the kinds and the
texts the walk meets, and over the rows it gathers. The root: the path
a @DIR@ as typed names ('rootPath', a trailing slash or @/.@ dropped)
and what its kind read makes of it ('dirRoot'). The walk's skips: which
directories it passes over by name ('skipsByName': @.git@, and a name
matching a @skip-dirs@ pattern) and which it passes over as a checkout
('passesOverAsCheckout': below the root, a directory whose entries hold
@.git@). A script file: what counts as one by its kind and its name
('isScriptFile'), its hint ('fileHint', cut to 'hintLength') and its
run dir ('runDirOf'). A fenced block: which files are Markdown
('isMarkdown'), their fenced blocks ('fencedBlocks', under the tree's
one code-fence rule), which blocks count ('blockCounts') and a block's
hint ('blockHint'). The counts: the rows per class ('classCounts') and
per run dir ('runDirCounts'). Pure.
-}
module AgentSessionTools.Census.Internal.Scripts
    ( -- * The root
      rootPath
    , dirRoot

      -- * The walk's skips
    , skipsByName
    , passesOverAsCheckout

      -- * A script file
    , isScriptFile
    , scriptExtensions
    , neverScriptExtensions
    , fileHint
    , hintLength
    , runDirOf

      -- * A fenced block
    , isMarkdown
    , CodeBlock (..)
    , fencedBlocks
    , blockCounts
    , shellTags
    , blockHint

      -- * The counts
    , classCounts
    , runDirCounts
    ) where

import Data.List (find, isSuffixOf, sortOn)
import Data.Maybe (fromMaybe)
import Data.Ord (Down (..))
import Data.Text (Text)
import System.FilePath (dropTrailingPathSeparator, normalise, splitDirectories)

import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Census.Failure (RootSource (..), RootUnreadableData (..), ScriptsError (..))
import AgentSessionTools.Census.Internal.Classify (matchingRows)
import AgentSessionTools.Census.Internal.Table (TableRow)
import AgentSessionTools.Census.Types (ClassCount (..), RunDirCount (..), ScriptRow (..))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), PathKind (..))
import AgentSessionTools.Profile (Pattern, patternMatches)
import AgentSessionTools.Text (closesFence, fenceInfo, fenceOf, textLines)


-- | The path a @DIR@ as typed names: a trailing @/.@, a trailing slash
-- or a doubled slash dropped ('normalise', then
-- 'dropTrailingPathSeparator'), so the kind is read at the entry
-- itself (with the ending left on, the stat would follow a link named
-- as @DIR@) and a row's path never holds a double slash. From @/n/@,
-- @/n/.@ and @/n//@ it is @/n@; from @/n@, @/n@.
rootPath :: FilePath -> FilePath
rootPath = dropTrailingPathSeparator . normalise


-- | What a @DIR@'s kind read, made at its 'rootPath', makes of it, the
-- first clause that fits winning: a directory is the root, its
-- 'rootPath'; a link, a file (plain or executable) or another kind at
-- @DIR@ is 'DirNotFound' naming @DIR@ as typed, as is nothing there; a
-- kind read the disk refused is 'RootUnreadable' with the source
-- 'RootFromDir' and the 'rootPath' as the root, so a refusal at the
-- root itself names the root. From @/n/@ read as a directory it is
-- @Right "/n"@; read as a link, @Left (DirNotFound "/n/")@.
dirRoot :: FilePath -> Either FileFailure PathKind -> Either ScriptsError FilePath
dirRoot dir = \case
    Right DirectoryPath -> Right root
    Right LinkPath -> Left $ DirNotFound dir
    Right ExecutablePath -> Left $ DirNotFound dir
    Right PlainPath -> Left $ DirNotFound dir
    Right OtherPath -> Left $ DirNotFound dir
    Left failure
        | failure.problem == Missing -> Left $ DirNotFound dir
        | otherwise -> Left $ RootUnreadable RootUnreadableData {source = RootFromDir, root, failure}
  where
    root = rootPath dir


-- | Whether the walk passes over a directory by its own name: git's own
-- tree, 'gitDirectory', is never entered; a name matching one of the
-- profile's @skip-dirs@ patterns is passed over whole. From no pattern,
-- @.git@ is passed over and @run-a@ is not; from the pattern
-- @snapshot@, @notes-snapshot-1@ is.
skipsByName :: [Pattern] -> FilePath -> Bool
skipsByName patterns name = name == gitDirectory || any (`patternMatches` T.pack name) patterns


-- | Whether the walk passes over a directory whole as a checkout: one
-- below the root (its path under the root not empty) whose entries
-- hold a @.git@ entry, since a checkout inside the notes holds a
-- project's files, never a session's scripts; the root itself is
-- walked whatever it holds. From @run-a/repo@ with the entries
-- @["a.sh", ".git"]@ it is 'True'; from the root (the empty path) with
-- the same entries, 'False'.
passesOverAsCheckout :: FilePath -> [FilePath] -> Bool
passesOverAsCheckout relative entries = not (null relative) && gitDirectory `elem` entries


-- | Git's own directory, @.git@.
gitDirectory :: FilePath
gitDirectory = ".git"


-- | Whether a file is a script, by its kind and its name, the first
-- clause that fits winning: never a link, a directory or another kind
-- (a socket, a named pipe); never by a name ending in one of
-- 'neverScriptExtensions' (a source file of another language, data, an
-- object file, git's hook samples); yes by a name ending in one of
-- 'scriptExtensions'; else yes when the running user may execute it.
-- From @a.sh@ as a plain file it is 'True', and as a link 'False'; from
-- @tool@ as an executable 'True', as a plain file 'False'; from @a.hs@
-- as an executable, 'False'.
isScriptFile :: FilePath -> PathKind -> Bool
isScriptFile name = \case
    LinkPath -> False
    DirectoryPath -> False
    OtherPath -> False
    ExecutablePath -> byName True
    PlainPath -> byName False
  where
    byName executable
        | any (`isSuffixOf` name) neverScriptExtensions = False
        | any (`isSuffixOf` name) scriptExtensions = True
        | otherwise = executable


-- | The name endings that make a file a script.
scriptExtensions :: [String]
scriptExtensions = [".sh", ".bash", ".zsh", ".py", ".sql", ".awk", ".jq", ".mjs"]


-- | The name endings that never make a file a script, whatever its
-- execute bit: sources of other languages, data, Markdown, images,
-- object and interface files, git's hook samples.
neverScriptExtensions :: [String]
neverScriptExtensions = [".lhs", ".hs", ".purs", ".json", ".md", ".png", ".o", ".hi", ".sample"]


-- | A script file's hint: its first line that is none of these: blank;
-- opening (after any indent) with @#@ (a shebang or a comment), @set
-- -@, @import @, @from @, @\"\"\"@ or @cd @. The line is kept as the
-- file spells it, its line ending not in it, cut to 'hintLength'
-- characters; empty when no line is left. From @#!/bin/sh@, @set
-- -eu@, @echo top@ it is @echo top@.
fileHint :: Text -> Text
fileHint = firstLineUnless $ \line -> any (`T.isPrefixOf` line) ["#", "set -", "import ", "from ", "\"\"\"", "cd "]


-- | How many characters a hint keeps: 90.
hintLength :: Int
hintLength = 90


-- | The first line of a text, kept as written, that is not blank and
-- that the predicate does not skip (the predicate sees the line without
-- its indent); the lines are read under the tree's one line-end rule
-- ('textLines', so a carriage return ending the line is not in it);
-- cut to 'hintLength'; empty when none.
firstLineUnless :: (Text -> Bool) -> Text -> Text
firstLineUnless skipped text = T.take hintLength $ fromMaybe "" $ find kept $ textLines text
  where
    kept line = let unindented = T.dropWhile isIndent line in not (T.null unindented || skipped unindented)


-- | A space or a tab.
isIndent :: Char -> Bool
isIndent character = character == ' ' || character == '\t'


-- | A file's run dir from its path under the root: the first segment
-- when a directory lies between the root and the file; none for a file
-- directly under the root. From @run-a/x/a.sh@ it is @Just "run-a"@;
-- from @top.sh@, 'Nothing'.
runDirOf :: FilePath -> Maybe Text
runDirOf relative = case splitDirectories relative of
    directory : _ : _ -> Just $ T.pack directory
    _ -> Nothing


-- | Whether a file is Markdown, by its name ending in @.md@.
isMarkdown :: FilePath -> Bool
isMarkdown name = ".md" `isSuffixOf` name


-- | A fenced code block of a Markdown file: the lines between an opening
-- fence and its closing fence (the CommonMark spec's Fenced code
-- blocks, section 4.5).
data CodeBlock = CodeBlock
    { line :: Int
    -- ^ The opening fence's line, from 1.
    , tag :: Text
    -- ^ The info string's first word; empty when the fence has none.
    , body :: Text
    -- ^ The lines between the fences, each with its newline.
    }
    deriving stock (Eq, Show)


-- | The fenced blocks of a text, in order, under the tree's one
-- code-fence rule ('fenceOf', 'closesFence') over the lines the tree's
-- one line-end rule reads ('textLines', so a CRLF or a CR-only file's
-- fences are read): a block opens at a fence line (three or more
-- backticks or tildes after up to three spaces of indent), its tag
-- the first word of the fence's info string, and closes at the next
-- line that is a fence of the same character at least as wide with
-- nothing after it; the lines between are its body, each with a line
-- feed; a block still open at the text's end is dropped. From the
-- lines @```sh@, @echo a@ and @```@ the one block is at line 1, tagged
-- @sh@, holding @echo a\\n@; from @````@, @```@, @x@, @````@, one block
-- holding the two middle lines.
fencedBlocks :: Text -> [CodeBlock]
fencedBlocks text = outside $ zip [1 ..] $ textLines text
  where
    outside = \case
        [] -> []
        (number, line) : rest -> case fenceOf line of
            Just fence -> inside number fence [] rest
            Nothing -> outside rest
    inside number fence body = \case
        [] -> []
        (_, line) : rest
            | closesFence fence line ->
                CodeBlock {line = number, tag = tagOf fence, body = T.unlines $ reverse body} : outside rest
            | otherwise -> inside number fence (line : body) rest
    tagOf fence = T.takeWhile (\character -> character /= ' ' && character /= '\t') $ fenceInfo fence


-- | Whether a block counts as a procedure: its tag is empty or one of
-- 'shellTags', and a row of the table matches its body. A block tagged
-- for another language is example code, not a procedure; a shell block
-- no row matches is prose set in a fence.
blockCounts :: [TableRow] -> CodeBlock -> Bool
blockCounts table block =
    (T.null block.tag || block.tag `elem` shellTags) && not (null $ matchingRows table block.body)


-- | The tags under which a block may be a procedure: @sh@, @bash@,
-- @shell@, @zsh@, @console@.
shellTags :: [Text]
shellTags = ["sh", "bash", "shell", "zsh", "console"]


-- | A block's hint: its first line that is not blank and does not open
-- (after any indent) with @#@ or @//@, as spelled, cut to 'hintLength';
-- empty when none. From @# a comment@ then @$ nohup sleep 1 &@ it is
-- @$ nohup sleep 1 &@.
blockHint :: Text -> Text
blockHint = firstLineUnless $ \line -> any (`T.isPrefixOf` line) ["#", "//"]


-- | The rows per class, every class once in the sum's order, a class
-- with no row at 0. From two Project rows and one OneOff row:
-- GenericShell 0, GenericGitHub 0, Project 2, OneOff 1.
classCounts :: [ScriptRow] -> [ClassCount]
classCounts rows =
    [ ClassCount {scriptClass, count = length [() | row <- rows, row.scriptClass == scriptClass]}
    | scriptClass <- [minBound .. maxBound]
    ]


-- | The rows per run dir, most first, then by name, the rows directly
-- under the root under 'Nothing', which sorts before any name. From two
-- rows under @run-a@ and one under the root: @run-a@ 2, then 'Nothing'
-- 1; from one row under @run-a@ and one under the root, 'Nothing' 1
-- first.
runDirCounts :: [ScriptRow] -> [RunDirCount]
runDirCounts rows =
    sortOn (\runDirCount -> (Down runDirCount.count, runDirCount.runDir)) $
        [ RunDirCount {runDir, count}
        | (runDir, count) <- Map.toList $ Map.fromListWith (+) [(row.runDir, 1 :: Int) | row <- rows]
        ]
