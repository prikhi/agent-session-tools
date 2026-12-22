{- | @agent-session-tools census scripts@: the script files and the
fenced shell blocks under a root, one row each, with the rows per class
and per run dir. Its only effect is 'Files'. The input ('ScriptsInput')
is the root as the call named it, with the profile's @[census]@ table
when the profile has one, or the profile's notes root with its table.
The root's kind is checked when the call named it. Then the tree is
walked ('walk'): each directory is listed one level and each entry's
kind read; a link is never followed; @.git@ is never entered; a
directory below the root holding a @.git@ entry, or whose name matches
a @skip-dirs@ pattern, is passed over whole. Each script file is read
whole, skipped when binary or gone since the listing, and classed by
its content read as lines under the tree's one line-end rule (so a
CRLF script is classed as its LF twin is); each Markdown file is read
for its counted fenced blocks.
The rules live in "AgentSessionTools.Census.Internal.Scripts" and
"AgentSessionTools.Census.Internal.Classify", the table in
"AgentSessionTools.Census.Internal.Table", the report in
"AgentSessionTools.Census.Types" and why it stops in
"AgentSessionTools.Census.Failure".
-}
module AgentSessionTools.Census.Scripts
    ( ScriptsInput (..)
    , DirNamedData (..)
    , scripts
    ) where

import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT (..), except, runExceptT, throwE)
import Data.Bifunctor (first)
import Data.Functor ((<&>))
import Effectful (Eff, (:>))
import System.FilePath ((</>))

import Data.Text qualified as T

import AgentSessionTools.Census.Failure (RootSource (..), RootUnreadableData (..), ScriptsError (..))
import AgentSessionTools.Census.Internal.Classify (classOf)
import AgentSessionTools.Census.Internal.Scripts
    ( CodeBlock (..)
    , blockCounts
    , blockHint
    , classCounts
    , dirRoot
    , fencedBlocks
    , fileHint
    , isMarkdown
    , isScriptFile
    , passesOverAsCheckout
    , rootPath
    , runDirCounts
    , runDirOf
    , skipsByName
    )
import AgentSessionTools.Census.Internal.Table (TableRow, wholeTable)
import AgentSessionTools.Census.Types
    ( ScriptKind (..)
    , ScriptRow (..)
    , ScriptsReport (..)
    , profileTableOf
    )
import AgentSessionTools.Files
    ( FileFailure (..)
    , FileProblem (..)
    , Files
    , PathKind (..)
    , isFileKind
    , listEntries
    , pathKind
    , readBytes
    )
import AgentSessionTools.Profile (CensusProfile (..), NotesRoot (..), Pattern)
import AgentSessionTools.Text (decodeLenient, isBinary, textLines)


-- | What @census scripts@ needs: where the walk starts, and the
-- profile's @[census]@ table when one is in use.
data ScriptsInput
    = -- | @DIR@ as the call typed it, checked to be a directory before
      -- the walk, with the profile's table when the profile has one.
      DirNamed DirNamedData
    | -- | The profile's @notes-root@, walked without a kind check: a
      -- root that is not a directory fails its listing, 'RootUnreadable'
      -- from the profile.
      ProfileNotesRoot CensusProfile
    deriving stock (Eq, Show)


-- | A @DIR@ the call named, and the profile's table beside it.
data DirNamedData = DirNamedData
    { dir :: FilePath
    -- ^ @DIR@ as typed.
    , census :: Maybe CensusProfile
    -- ^ The profile's @[census]@ table, when it has one: its rows and
    -- its notes-root row join the procedure table, its @skip-dirs@
    -- patterns rule the walk.
    }
    deriving stock (Eq, Show)


-- | The census of the scripts: the table built, the root resolved, the
-- tree walked, the rows counted per class and per run dir. Answers a
-- 'ScriptsError' when a profile row is named like a generic row, when
-- the @DIR@ named has nothing at it or is not a directory, or when the
-- root, a directory under it or a file under it could not be read.
scripts :: (Files :> es) => ScriptsInput -> Eff es (Either ScriptsError ScriptsReport)
scripts input = runExceptT $ do
    table <- except $ first ScriptsTableProblem $ wholeTable census
    root <- ExceptT $ rootOf input
    rows <- walk table skips (unreadable root) root atRoot
    pure
        ScriptsReport
            { root
            , profileTable = profileTableOf census
            , rows
            , byClass = classCounts rows
            , byRunDir = runDirCounts rows
            }
  where
    census = case input of
        DirNamed named -> named.census
        ProfileNotesRoot profileCensus -> Just profileCensus
    skips = maybe [] (.skipDirs) census
    unreadable root failure = RootUnreadable RootUnreadableData {source = sourceOf input, root, failure}
    -- The root's own path relative to itself: empty.
    atRoot = ""


-- | Where the input's root came from.
sourceOf :: ScriptsInput -> RootSource
sourceOf = \case
    DirNamed _ -> RootFromDir
    ProfileNotesRoot _ -> RootFromProfile


-- | The directory to walk: the profile's root as it is; for a @DIR@ the
-- call named, its kind is read at its 'rootPath' (a trailing slash or
-- @/.@ dropped, so the stat never follows a link named as @DIR@, and
-- @link/@ is refused as @link@ is) and 'dirRoot' decides: the walk
-- starts at that path, 'DirNotFound' keeps @DIR@ as typed.
rootOf :: (Files :> es) => ScriptsInput -> Eff es (Either ScriptsError FilePath)
rootOf = \case
    ProfileNotesRoot profileCensus -> pure $ Right profileCensus.notesRoot.unNotesRoot
    DirNamed named -> do
        kind <- pathKind $ rootPath named.dir
        pure $ dirRoot named.dir kind


-- | The rows under a directory of the root, named by its path relative
-- to the root (empty for the root itself): its entries by name, each
-- entry's kind read; an entry gone since the listing (its kind read
-- answers Missing) passed over; a link, or an entry of another kind (a
-- socket, a named pipe), passed over; a directory passed over when its
-- name is @.git@ or matches a @skip-dirs@ pattern, else walked in
-- turn; a directory below the root whose entries show a checkout
-- passed over whole; a Markdown file read for its blocks; a script
-- file read for its row, classed on its lines under the one line-end
-- rule, each ending in a line feed (a binary one, or one gone since
-- the listing, left out); any other file passed over. A listing, a
-- kind read or a read the disk refused becomes an error through the
-- function the caller passes (the third argument).
walk
    :: (Files :> es)
    => [TableRow]
    -> [Pattern]
    -> (FileFailure -> ScriptsError)
    -> FilePath
    -> FilePath
    -> ExceptT ScriptsError (Eff es) [ScriptRow]
walk table skips unreadable root relative = do
    entries <- ExceptT $ first unreadable <$> listEntries directory
    if passesOverAsCheckout relative entries
        then pure []
        else concat <$> traverse entry entries
  where
    directory = if null relative then root else root </> relative
    entry name = do
        let relativePath = if null relative then name else relative </> name
            path = directory </> name
        kindRead <- lift $ pathKind path
        case kindRead of
            Left failure
                | failure.problem == Missing -> pure []
                | otherwise -> throwE $ unreadable failure
            Right DirectoryPath
                | skipsByName skips name -> pure []
                | otherwise -> walk table skips unreadable root relativePath
            Right entryKind
                | isFileKind entryKind -> fileRows name entryKind path relativePath
                -- A link, or another kind: never followed, never read.
                | otherwise -> pure []
    fileRows name entryKind path relativePath
        | isMarkdown name = blockRows path relativePath
        | isScriptFile name entryKind = scriptRow path relativePath
        | otherwise = pure []
    scriptRow path relativePath =
        readText path <&> \case
            Nothing -> []
            Just text ->
                [ ScriptRow
                    { file = path
                    , runDir = runDirOf relativePath
                    , scriptClass = classOf table $ T.unlines $ textLines text
                    , hint = fileHint text
                    , kind = WholeFile
                    }
                ]
    blockRows path relativePath =
        readText path <&> \case
            Nothing -> []
            Just text ->
                [ ScriptRow
                    { file = path
                    , runDir = runDirOf relativePath
                    , scriptClass = classOf table block.body
                    , hint = blockHint block.body
                    , kind = FencedBlock block.line
                    }
                | block <- fencedBlocks text
                , blockCounts table block
                ]
    -- A file's text, leniently decoded. A binary file is no text. A
    -- file gone since the listing (its read answers Missing) is left
    -- out: the listing lagged the disk, and that is not a failure.
    readText path =
        ExceptT $
            readBytes path <&> \case
                Left failure
                    | failure.problem == Missing -> Right Nothing
                    | otherwise -> Left $ unreadable failure
                Right bytes
                    | isBinary bytes -> Right Nothing
                    | otherwise -> Right $ Just $ decodeLenient bytes
