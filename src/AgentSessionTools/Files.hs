{-# LANGUAGE TypeFamilies #-}

{- | The local files a command reads, writes, lists or removes. Commands
reach the disk only through this effect, so tests run them on an
in-memory disk. A write is whole: the bytes land in a file beside the
target, renamed over it, so a reader never sees half a file.
-}
module AgentSessionTools.Files
    ( Files (..)
    , readBytes
    , writeBytes
    , pathExists
    , listFiles
    , readLink
    , removeFile
    , FileFailure (..)
    , FileProblem (..)
    , fileProblem
    , describeFileFailure
    , describeFileProblem
    , runFilesIO
    ) where

import Control.Exception (IOException, try)
import Data.ByteString (ByteString)
import Data.List (sort)
import Data.Text (Text)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, liftIO, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)
import GHC.IO.Exception (IOErrorType (..), IOException (..))
import System.FilePath (takeDirectory, (</>))

import Data.ByteString qualified as BS
import Data.Text qualified as T
import System.Directory qualified as Directory


-- | The file operations.
data Files :: Effect where
    ReadBytes :: FilePath -> Files m (Either FileFailure ByteString)
    WriteBytes :: FilePath -> ByteString -> Files m (Either FileFailure ())
    PathExists :: FilePath -> Files m Bool
    ListFiles :: FilePath -> Files m (Either FileFailure [FilePath])
    ReadLink :: FilePath -> Files m (Either FileFailure FilePath)
    RemoveFile :: FilePath -> Files m ()


type instance DispatchOf Files = Dynamic


-- | A file's bytes, whole.
readBytes :: (Files :> es) => FilePath -> Eff es (Either FileFailure ByteString)
readBytes = send . ReadBytes


-- | Write a file whole (its folders made as needed); what was there is
-- replaced.
writeBytes :: (Files :> es) => FilePath -> ByteString -> Eff es (Either FileFailure ())
writeBytes path bytes = send $ WriteBytes path bytes


-- | Whether anything (a file, a folder, a link) is at the path.
pathExists :: (Files :> es) => FilePath -> Eff es Bool
pathExists = send . PathExists


-- | Every file under a folder, as paths relative to it, sorted.
listFiles :: (Files :> es) => FilePath -> Eff es (Either FileFailure [FilePath])
listFiles = send . ListFiles


-- | Where a symbolic link points (@/proc/<pid>/cwd@, say), as the link
-- spells it.
readLink :: (Files :> es) => FilePath -> Eff es (Either FileFailure FilePath)
readLink = send . ReadLink


-- | Remove a file the tool made, if it is there; never a folder. A
-- failure is ignored: cleaning up must not hide the error that led to it.
removeFile :: (Files :> es) => FilePath -> Eff es ()
removeFile = send . RemoveFile


-- | A file operation that failed: the path and why.
data FileFailure = FileFailure
    { path :: FilePath
    , problem :: FileProblem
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
    | -- | A folder where a file was wanted, or the other way round.
      WrongKind
    | -- | Something is already there.
      AlreadyThere
    | -- | The disk (or a quota) is full.
      DiskFull
    | -- | Anything else: the system's short description.
      OtherIO Text
    deriving stock (Eq, Show)


-- | The problem an IO error stands for.
fileProblem :: IOException -> FileProblem
fileProblem e = case e.ioe_type of
    NoSuchThing -> Missing
    PermissionDenied -> NoPermission
    InappropriateType -> WrongKind
    AlreadyExists -> AlreadyThere
    ResourceExhausted -> DiskFull
    other -> OtherIO $ T.pack $ if null e.ioe_description then show other else e.ioe_description


-- | One line: the path, why, and the next step.
describeFileFailure :: FileFailure -> Text
describeFileFailure failure = T.pack failure.path <> ": " <> describeFileProblem failure.problem


-- | Why, and the next step; the caller names the path.
describeFileProblem :: FileProblem -> Text
describeFileProblem = \case
    Missing -> "it does not exist; check the path"
    NoPermission -> "permission denied; check its permissions"
    WrongKind -> "it is a folder where a file was wanted, or a file where a folder was"
    AlreadyThere -> "something is already there; move it away first"
    DiskFull -> "the disk is full; free some space and run again"
    OtherIO why -> why


-- | The real disk.
runFilesIO :: (IOE :> es) => Eff (Files : es) a -> Eff es a
runFilesIO = interpret_ $ \case
    ReadBytes path -> liftIO $ caught path $ BS.readFile path
    WriteBytes path bytes -> liftIO $ caught path $ do
        Directory.createDirectoryIfMissing True $ takeDirectory path
        let temporary = path <> ".new"
        BS.writeFile temporary bytes
        Directory.renameFile temporary path
    PathExists path -> liftIO $ Directory.doesPathExist path
    ListFiles dir -> liftIO $ caught dir $ sort <$> walk dir ""
    ReadLink path -> liftIO $ caught path $ Directory.getSymbolicLinkTarget path
    RemoveFile path -> liftIO $ do
        _ <- try @IOException $ Directory.removeFile path
        pure ()
  where
    caught path action = either (\(e :: IOException) -> Left $ FileFailure path $ fileProblem e) Right <$> try action
    walk dir rel = do
        names <- Directory.listDirectory (dir </> rel)
        concat
            <$> mapM
                ( \name -> do
                    let path = if null rel then name else rel </> name
                    isDir <- Directory.doesDirectoryExist (dir </> path)
                    if isDir then walk dir path else pure [path]
                )
                names
