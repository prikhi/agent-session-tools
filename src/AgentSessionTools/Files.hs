{-# LANGUAGE TypeFamilies #-}

{- | The 'Files' effect: the local files a command reads, writes, appends
to, tests for, lists (a tree whole, or one level, for @\/proc@), reads
the kind of ('PathKind': a link, a directory, an executable file, a
plain file or another kind, the link not followed; 'isFileKind' tells
the two file kinds), reads as a link, or
removes. Commands reach the disk only through this effect,
so tests run them on an in-memory disk. A write is whole: the bytes land
in a file beside the target, renamed over it, so a reader never sees
half a file. An append lands at the file's end, after whatever other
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
    , removeFile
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
    -- | Every file under a directory.
    ListFiles :: FilePath -> Files m (Either FileFailure [FilePath])
    -- | Every entry one level under a directory.
    ListEntries :: FilePath -> Files m (Either FileFailure [FilePath])
    -- | What is at a path, a symbolic link not followed.
    PathKind :: FilePath -> Files m (Either FileFailure PathKind)
    -- | Where a symbolic link points.
    ReadLink :: FilePath -> Files m (Either FileFailure FilePath)
    -- | Remove a file the tool made.
    RemoveFile :: FilePath -> Files m ()


type instance DispatchOf Files = Dynamic


-- | A file's bytes, whole.
readBytes :: (Files :> es) => FilePath -> Eff es (Either FileFailure ByteString)
readBytes = send . ReadBytes


-- | Write a file whole (its directories made as needed); what was there
-- is replaced. The bytes land in the file @\<path\>\<temporarySuffix\>@
-- beside the target, renamed over it.
writeBytes :: (Files :> es) => FilePath -> ByteString -> Eff es (Either FileFailure ())
writeBytes path bytes = send $ WriteBytes path bytes


-- | The suffix of the file a whole write lands in before the rename:
-- @.new@, so a path's longest name on the disk is the path's plus it.
temporarySuffix :: FilePath
temporarySuffix = ".new"


-- | The most characters one file name may hold: @NAME_MAX@, 255 on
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


-- | Every file under a directory, as paths relative to it, sorted.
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
        Directory.renameFile temporary path
    AppendBytes path bytes -> liftIO $ caught path $ do
        Directory.createDirectoryIfMissing True $ takeDirectory path
        BS.appendFile path bytes
    PathExists path -> liftIO $ Directory.doesPathExist path
    ListFiles directory -> liftIO $ caught directory $ sort <$> walk directory ""
    ListEntries directory -> liftIO $ caught directory $ sort <$> Directory.listDirectory directory
    PathKind path -> liftIO $ caught path $ kindOf path
    ReadLink path -> liftIO $ caught path $ Directory.getSymbolicLinkTarget path
    RemoveFile path -> liftIO $ do
        _ <- try @IOException $ Directory.removeFile path
        pure ()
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
    walk directory relative = do
        names <- Directory.listDirectory (directory </> relative)
        concat
            <$> mapM
                ( \name -> do
                    let path = if null relative then name else relative </> name
                    isDirectory <- Directory.doesDirectoryExist (directory </> path)
                    if isDirectory then walk directory path else pure [path]
                )
                names
