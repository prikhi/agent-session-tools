{-# LANGUAGE TypeFamilies #-}

{- | The 'Files' effect: the local files a command reads, writes, appends
to, tests for, lists (a tree whole, a link in it one entry, or one
level, for @\/proc@), reads
the kind of ('PathKind': a link, a directory, an executable file, a
plain file or another kind, the link not followed; 'isFileKind' tells
the two file kinds), reads as a link, copies with its permissions,
resolves to its canonical path, or removes a file (ignoring a failure,
'removeFile'; or answering it, 'removeFileAnsweringFailure'). Commands reach the disk only through this effect,
so tests run them on an in-memory disk. A write is whole: the bytes land
in a file beside the target, renamed over it, so a reader never sees
half a file, and a target already there keeps its permissions. An
append lands at the file's end, after whatever other
writers put there. Why a read or write failed is 'FileFailure' (the path
and its 'FileProblem'), one line each; 'nameLengthMax' is the longest
name a file may have (@NAME_MAX@, 255); the real interpreter is
'runFilesIO'.
-}
module AgentSessionTools.Files
    ( Files (..)
    , readBytes
    , writeBytes
    , appendBytes
    , pathExists
    , listFiles
    , listEntries
    , pathKind
    , PathKind (..)
    , isFileKind
    , readLink
    , copyFile
    , canonicalPath
    , removeFile
    , removeFileAnsweringFailure
    , temporarySuffix
    , nameLengthMax
    , FileFailure (..)
    , FileProblem (..)
    , fileProblem
    , ioDescription
    , describeFileFailure
    , describeFileProblem
    , runFilesIO
    ) where

import Control.Exception (IOException, try)
import Control.Monad (when)
import Data.Aeson (ToJSON)
import Data.ByteString (ByteString)
import Data.List (sort)
import Data.Text (Text)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, liftIO, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)
import GHC.Generics (Generic)
import GHC.IO.Exception (IOErrorType (..), IOException (..))
import System.FilePath (takeDirectory, (</>))

import Data.ByteString qualified as BS
import Data.Text qualified as T
import System.Directory qualified as Directory
import System.Posix.Files qualified as Posix


-- | The file operations.
data Files :: Effect where
    -- | A file's bytes, whole.
    ReadBytes :: FilePath -> Files m (Either FileFailure ByteString)
    -- | Write a file whole; what was there is replaced.
    WriteBytes :: FilePath -> ByteString -> Files m (Either FileFailure ())
    -- | Append to a file; a file not there is made.
    AppendBytes :: FilePath -> ByteString -> Files m (Either FileFailure ())
    -- | Whether anything is at the path.
    PathExists :: FilePath -> Files m Bool
    -- | Every file under a directory, a symbolic link among them listed as
    -- one entry and never followed.
    ListFiles :: FilePath -> Files m (Either FileFailure [FilePath])
    -- | Every entry one level under a directory.
    ListEntries :: FilePath -> Files m (Either FileFailure [FilePath])
    -- | What is at a path, a symbolic link not followed.
    PathKind :: FilePath -> Files m (Either FileFailure PathKind)
    -- | Where a symbolic link points.
    ReadLink :: FilePath -> Files m (Either FileFailure FilePath)
    -- | Copy a file to a path, its bytes and its permissions.
    CopyFile :: FilePath -> FilePath -> Files m (Either FileFailure ())
    -- | A path's canonical form: absolute, every link among its parts resolved.
    CanonicalPath :: FilePath -> Files m (Either FileFailure FilePath)
    -- | Remove a file the tool made.
    RemoveFile :: FilePath -> Files m ()
    -- | Remove a file, answering its failure.
    RemoveFileAnsweringFailure :: FilePath -> Files m (Either FileFailure ())


type instance DispatchOf Files = Dynamic


-- | A file's bytes, whole.
readBytes :: (Files :> es) => FilePath -> Eff es (Either FileFailure ByteString)
readBytes = send . ReadBytes


-- | Write a file whole (its directories made as needed); what was there
-- is replaced. The bytes land in the file @\<path\>\<temporarySuffix\>@
-- beside the target, renamed over it; a target already there gives the
-- new file its permissions first (@directory@'s 'Directory.copyPermissions'),
-- so an executable written over stays executable.
writeBytes :: (Files :> es) => FilePath -> ByteString -> Eff es (Either FileFailure ())
writeBytes path bytes = send $ WriteBytes path bytes


-- | Copy the file at the first path to the second (the second's
-- directories made as needed): its bytes and its permissions
-- (@directory@'s 'Directory.copyFile', then 'Directory.copyPermissions'),
-- never its times, so the copy carries a fresh modification time and a
-- build tool that judges freshness by it rebuilds; a copied executable
-- stays executable; a target already there is replaced. A source that
-- is not a file (not there, or a directory) fails naming the source as
-- 'Missing'; any other failure names the target.
copyFile :: (Files :> es) => FilePath -> FilePath -> Eff es (Either FileFailure ())
copyFile source target = send $ CopyFile source target


-- | The path's canonical form (@directory@'s 'Directory.canonicalizePath'):
-- absolute, with every symbolic link among its parts resolved, so two
-- spellings of one place compare equal and a path reached through a
-- link reads as git spells its physical path. A path whose parts are
-- not all there is still resolved as far as they are; a path the disk
-- refuses to resolve fails naming it. From @/link-to-s/./mutate@, where
-- @/link-to-s@ points at @/s@, it is @/s/mutate@.
canonicalPath :: (Files :> es) => FilePath -> Eff es (Either FileFailure FilePath)
canonicalPath = send . CanonicalPath


-- | The suffix of the file a whole write lands in before the rename:
-- @.new@, so the file's name during a write is the target's name plus the
-- suffix's four bytes.
temporarySuffix :: FilePath
temporarySuffix = ".new"


-- | The most bytes one file name may hold: @NAME_MAX@, 255 on
-- Linux (@limits.h@; @pathconf(3)@ reads it for a directory as
-- @_PC_NAME_MAX@). A longer name fails as "File name too long".
nameLengthMax :: Int
nameLengthMax = 255


-- | Append the bytes at the file's end (its directories made as needed);
-- the file is made when it is not there. The file is opened with
-- @O_APPEND@ (@open(2)@: before each write the offset is set to the end
-- of the file, as one step with the write), so every append lands after
-- what other writers of the same file appended, and a line lands whole
-- after a child's output.
appendBytes :: (Files :> es) => FilePath -> ByteString -> Eff es (Either FileFailure ())
appendBytes path bytes = send $ AppendBytes path bytes


-- | Whether anything (a file, a directory, a link) is at the path.
pathExists :: (Files :> es) => FilePath -> Eff es Bool
pathExists = send . PathExists


-- | Every file under a directory, as paths relative to it, sorted; a
-- symbolic link at any depth is one entry, wherever it points, and a
-- link to a directory is not walked, as 'pathKind' reads a link without
-- following it.
listFiles :: (Files :> es) => FilePath -> Eff es (Either FileFailure [FilePath])
listFiles = send . ListFiles


-- | Every entry one level under a directory, by name, sorted: files,
-- directories and links alike, so a tree that is never walked (@/proc@)
-- is read one level at a time.
listEntries :: (Files :> es) => FilePath -> Eff es (Either FileFailure [FilePath])
listEntries = send . ListEntries


-- | What is at a path, a symbolic link not followed; a path with nothing
-- at it is a 'FileFailure' whose problem is 'Missing'.
pathKind :: (Files :> es) => FilePath -> Eff es (Either FileFailure PathKind)
pathKind = send . PathKind


-- | What a path is on the disk, read without following a symbolic link
-- (an @lstat@, @unix@'s 'Posix.getSymbolicLinkStatus', then for a
-- regular file one @access(2)@ check, 'Posix.fileAccess'); the first
-- constructor below that fits wins, a link before anything it points at.
data PathKind
    = -- | A symbolic link, wherever it points, even at nothing.
      LinkPath
    | -- | A directory.
      DirectoryPath
    | -- | A regular file the running user may execute (@unix@'s
      -- 'Posix.fileAccess' with the execute flag: @access(2)@, as
      -- @directory@'s 'Directory.executable' reads it).
      ExecutablePath
    | -- | A regular file the running user may not execute.
      PlainPath
    | -- | Anything else that exists: a socket, a named pipe, a device.
      OtherPath
    deriving stock (Eq, Show, Bounded, Enum)


-- | Whether a kind is a regular file's, plain or executable: the kinds
-- a reader may open. A link, a directory or another kind is not.
isFileKind :: PathKind -> Bool
isFileKind = \case
    ExecutablePath -> True
    PlainPath -> True
    LinkPath -> False
    DirectoryPath -> False
    OtherPath -> False


-- | Where a symbolic link points (@/proc/<pid>/cwd@, say), as the link
-- spells it.
readLink :: (Files :> es) => FilePath -> Eff es (Either FileFailure FilePath)
readLink = send . ReadLink


-- | Remove a file the tool made, if it is there; never a directory. A
-- failure is ignored: cleaning up must not hide the error that led to it.
removeFile :: (Files :> es) => FilePath -> Eff es ()
removeFile = send . RemoveFile


-- | Remove the file at the path, never a directory, answering why when
-- the disk refused (@directory@'s 'Directory.removeFile'); a 'Right' is
-- the disk's word that the removal ran. A path with nothing there fails
-- as 'Missing', and a directory as the disk's refusal.
removeFileAnsweringFailure :: (Files :> es) => FilePath -> Eff es (Either FileFailure ())
removeFileAnsweringFailure = send . RemoveFileAnsweringFailure


-- | A file operation that failed: the path and why.
data FileFailure = FileFailure
    { path :: FilePath
    -- ^ The path the operation was on.
    , problem :: FileProblem
    -- ^ Why it failed.
    }
    deriving stock (Eq, Show)


-- | What went wrong with a path, read from the system's IO error into a
-- closed type. The library's own wording (the call that failed, its errno
-- text) goes no further than 'OtherIO'.
data FileProblem
    = -- | Nothing is there.
      Missing
    | -- | The account may not read or write it.
      NoPermission
    | -- | A directory where a file was wanted, or the other way round.
      WrongKind
    | -- | Something is already there.
      AlreadyThere
    | -- | The disk (or a quota) is full.
      DiskFull
    | -- | Anything else: the system's short description.
      OtherIO Text
    deriving stock (Eq, Show, Generic)


instance ToJSON FileProblem


-- | The problem an IO error stands for.
fileProblem :: IOException -> FileProblem
fileProblem failure = case failure.ioe_type of
    NoSuchThing -> Missing
    PermissionDenied -> NoPermission
    InappropriateType -> WrongKind
    AlreadyExists -> AlreadyThere
    ResourceExhausted -> DiskFull
    _ -> OtherIO $ ioDescription failure


-- | An IO error's short description: the system's (@Permission denied@),
-- else the error's type when the system gave none.
ioDescription :: IOException -> Text
ioDescription failure =
    T.pack $ if null failure.ioe_description then show failure.ioe_type else failure.ioe_description


-- | One line: the path, why, and the next step.
describeFileFailure :: FileFailure -> Text
describeFileFailure failure = T.pack failure.path <> ": " <> describeFileProblem failure.problem


-- | Why, and the next step; the caller names the path.
describeFileProblem :: FileProblem -> Text
describeFileProblem = \case
    Missing -> "it does not exist; check the path"
    NoPermission -> "permission denied; check its permissions"
    WrongKind -> "it is a directory where a file was wanted, or a file where a directory was; check what is at the path"
    AlreadyThere -> "something is already there; move it away first"
    DiskFull -> "the disk is full; free some space and run again"
    OtherIO why -> why


-- | The real disk.
runFilesIO :: (IOE :> es) => Eff (Files : es) a -> Eff es a
runFilesIO = interpret_ $ \case
    ReadBytes path -> liftIO $ caught path $ BS.readFile path
    WriteBytes path bytes -> liftIO $ caught path $ do
        Directory.createDirectoryIfMissing True $ takeDirectory path
        let temporary = path <> temporarySuffix
        BS.writeFile temporary bytes
        -- The target's permissions go to the new file before the rename,
        -- so the file keeps its mode across a write.
        there <- Directory.doesFileExist path
        when there $ Directory.copyPermissions path temporary
        Directory.renameFile temporary path
    AppendBytes path bytes -> liftIO $ caught path $ do
        Directory.createDirectoryIfMissing True $ takeDirectory path
        BS.appendFile path bytes
    PathExists path -> liftIO $ Directory.doesPathExist path
    ListFiles directory -> liftIO $ caught directory $ sort <$> walk directory ""
    ListEntries directory -> liftIO $ caught directory $ sort <$> Directory.listDirectory directory
    PathKind path -> liftIO $ caught path $ kindOf path
    ReadLink path -> liftIO $ caught path $ Directory.getSymbolicLinkTarget path
    CopyFile source target -> liftIO $ do
        there <- Directory.doesFileExist source
        if there
            then caught target $ do
                Directory.createDirectoryIfMissing True $ takeDirectory target
                -- The bytes, then the permissions; never copyFileWithMetadata, which
                -- would give the copy the source's older modification time.
                Directory.copyFile source target
                Directory.copyPermissions source target
            else pure $ Left $ FileFailure source Missing
    CanonicalPath path -> liftIO $ caught path $ Directory.canonicalizePath path
    RemoveFile path -> liftIO $ do
        _ <- try @IOException $ Directory.removeFile path
        pure ()
    RemoveFileAnsweringFailure path -> liftIO $ caught path $ Directory.removeFile path
  where
    caught path action =
        either (\(failure :: IOException) -> Left $ FileFailure path $ fileProblem failure) Right <$> try action
    -- One stat of the path itself ('Posix.getSymbolicLinkStatus' throws
    -- on nothing there, which 'caught' reads as Missing), then the
    -- kinds in order: a link, a directory, a regular file (one access
    -- check asking whether the running user may execute it:
    -- 'Posix.fileAccess' takes the read, the write and the execute
    -- flags in that order, and only the execute flag is asked), else
    -- another kind.
    kindOf path = Posix.getSymbolicLinkStatus path >>= kindFrom
      where
        kindFrom status
            | Posix.isSymbolicLink status = pure LinkPath
            | Posix.isDirectory status = pure DirectoryPath
            | Posix.isRegularFile status = regularFileKind <$> Posix.fileAccess path readFlag writeFlag executeFlag
            | otherwise = pure OtherPath
        readFlag = False
        writeFlag = False
        executeFlag = True
        regularFileKind executable = if executable then ExecutablePath else PlainPath
    -- Every file under the directory, each path relative to it. A
    -- symbolic link is one entry, wherever it points, and is never
    -- walked (pathIsSymbolicLink is read before the directory check,
    -- which follows a link): a link to a directory would list another
    -- tree's files under this one, and a removal over the listing would
    -- reach them.
    walk directory relative = do
        names <- Directory.listDirectory (directory </> relative)
        concat
            <$> mapM
                ( \name -> do
                    let path = if null relative then name else relative </> name
                    isLink <- Directory.pathIsSymbolicLink (directory </> path)
                    isDirectory <- if isLink then pure False else Directory.doesDirectoryExist (directory </> path)
                    if isDirectory then walk directory path else pure [path]
                )
                names
