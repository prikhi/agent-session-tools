{- | The Files effect: the real disk and the fake answer the same program,
a write lands whole and keeps an executable's bit, an append lands at
the end and makes the file, a copy keeps the bytes and the bit and
writes a fresh modification time, a tree listing names a link as one
entry and never walks a link to a directory, a one-level listing names
a directory's entries, a path's kind is read without following a link
(one of each kind under a temporary directory, a named pipe and a
socket among them, a link named with a trailing slash, and a missing
path), a link's target is read, a path resolves to its canonical form
through a linked directory, and a missing path is named with its
problem.
-}
module AgentSessionTools.FilesTest
    ( tests
    ) where

import Data.ByteString (ByteString)
import Data.Time (UTCTime (..), fromGregorian)
import Effectful (Eff, runEff, runPureEff, (:>))
import Network.Socket (Family (..), SockAddr (..), SocketType (..), bind, close, defaultProtocol, socket)
import System.Directory
    ( canonicalizePath
    , createDirectory
    , createDirectoryLink
    , createFileLink
    , getModificationTime
    , getPermissions
    , setModificationTime
    , setOwnerExecutable
    , setPermissions
    )
import System.FilePath ((</>))
import System.IO.Temp (withSystemTempDirectory)
import System.Posix.Files (createNamedPipe, ownerModes)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.Map.Strict qualified as Map

import AgentSessionTools.Assert (assertContains, assertPlainAscii)
import AgentSessionTools.Fake (World (..), emptyWorld, runFake, runFilesFake)
import AgentSessionTools.Files
    ( FileFailure (..)
    , FileProblem (..)
    , Files
    , PathKind (..)
    , appendBytes
    , canonicalPath
    , copyFile
    , describeFileFailure
    , describeFileProblem
    , isFileKind
    , listEntries
    , listFiles
    , pathExists
    , pathKind
    , readBytes
    , readLink
    , removeFile
    , removeFileAnsweringFailure
    , runFilesIO
    , writeBytes
    )


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Files"
        [ testCase
            "the real disk and the fake answer the same program: write whole, read back, exists, list, remove, then a missing file"
            $ withSystemTempDirectory "files"
            $ \dir -> do
                let file = dir </> "a" </> "b.txt"
                    program
                        :: (Files :> es)
                        => Eff
                            es
                            ( Either FileFailure ()
                            , Either FileFailure ByteString
                            , Bool
                            , Either FileFailure [FilePath]
                            , Bool
                            , Either FileFailure ByteString
                            )
                    program = do
                        written <- writeBytes file "hello"
                        back <- readBytes file
                        there <- pathExists file
                        listed <- listFiles dir
                        removeFile file
                        gone <- pathExists file
                        missing <- readBytes file
                        pure (written, back, there, listed, gone, missing)
                real <- runEff $ runFilesIO program
                let (onFake, _, _) = runPureEff $ runFake emptyWorld $ runFilesFake program
                real @?= onFake
                real @?= (Right (), Right "hello", True, Right ["a/b.txt"], False, Left (FileFailure file Missing))
        , testCase
            ( "removeFileAnsweringFailure: a file removed and a path with nothing there failing as Missing, the same"
                <> " through both interpreters; a directory refused by the disk"
            )
            $ withSystemTempDirectory "files"
            $ \dir -> do
                let file = dir </> "a.txt"
                    program :: (Files :> es) => Eff es (Either FileFailure (), Bool, Either FileFailure ())
                    program = do
                        _ <- writeBytes file "hello"
                        removed <- removeFileAnsweringFailure file
                        there <- pathExists file
                        again <- removeFileAnsweringFailure file
                        pure (removed, there, again)
                real <- runEff $ runFilesIO program
                let (onFake, _, _) = runPureEff $ runFake emptyWorld $ runFilesFake program
                real @?= onFake
                real @?= (Right (), False, Left (FileFailure file Missing))
                createDirectory (dir </> "d")
                refused <- runEff $ runFilesIO $ removeFileAnsweringFailure (dir </> "d")
                assertEqual "a directory is the disk's refusal" True (either (const True) (const False) refused)
        , testCase "a write lands whole: nothing half-written stays beside the file, and a second write replaces the first" $
            withSystemTempDirectory "files" $ \dir -> do
                let file = dir </> "state.json"
                (listed, back) <- runEff $ runFilesIO $ do
                    _ <- writeBytes file "{}"
                    _ <- writeBytes file "{\"v\":2}"
                    (,) <$> listFiles dir <*> readBytes file
                listed @?= Right ["state.json"]
                back @?= Right "{\"v\":2}"
        , testCase
            ( "a write over an executable keeps its bit, and a copy keeps the bytes and the bit, never the source's"
                <> " time; the fake agrees"
            )
            $ withSystemTempDirectory "files"
            $ \dir -> do
                let executable = dir </> "run.sh"
                    copied = dir </> "deep" </> "copy.sh"
                    none = dir </> "none"
                    program :: (Files :> es) => Eff es Copied
                    program = do
                        written <- writeBytes executable "#!/bin/sh\necho two\n"
                        kindAfterWrite <- pathKind executable
                        copy <- copyFile executable copied
                        copiedBytes <- readBytes copied
                        copiedKind <- pathKind copied
                        missing <- copyFile none copied
                        pure Copied {written, kindAfterWrite, copy, copiedBytes, copiedKind, missing}
                _ <- runEff $ runFilesIO $ writeBytes executable "#!/bin/sh\n"
                setPermissions executable . setOwnerExecutable True =<< getPermissions executable
                real <- runEff $ runFilesIO program
                -- The source's time set into the past after the write (a write makes a fresh file): the copy's
                -- time is the copy's own, not the source's, as copyFileWithMetadata would have given it.
                setModificationTime executable $ UTCTime (fromGregorian 2020 1 1) 0
                sourceTime <- getModificationTime executable
                _ <- runEff $ runFilesIO $ copyFile executable copied
                copiedTime <- getModificationTime copied
                (copiedTime > sourceTime) @?= True
                let world = emptyWorld {disk = Map.fromList [(executable, "#!/bin/sh\n")], executables = [executable]}
                    (onFake, _, _) = runPureEff $ runFake world $ runFilesFake program
                real @?= onFake
                real
                    @?= Copied
                        { written = Right ()
                        , kindAfterWrite = Right ExecutablePath
                        , copy = Right ()
                        , copiedBytes = Right "#!/bin/sh\necho two\n"
                        , copiedKind = Right ExecutablePath
                        , missing = Left (FileFailure none Missing)
                        }
        , testCase
            ( "a path through a linked directory resolves to its canonical form, a missing last part kept; real disk"
                <> " and fake agree"
            )
            $ withSystemTempDirectory "files"
            $ \dir -> do
                physical <- canonicalizePath dir
                createDirectory $ physical </> "real"
                createDirectoryLink (physical </> "real") (physical </> "linked")
                let program :: (Files :> es) => Eff es (Either FileFailure FilePath, Either FileFailure FilePath)
                    program =
                        (,)
                            <$> canonicalPath (physical </> "linked" </> "x")
                            <*> canonicalPath (physical </> "real" </> "x")
                real <- runEff $ runFilesIO program
                let world =
                        emptyWorld
                            { links = Map.fromList [(physical </> "linked", physical </> "real")]
                            , directories = [physical </> "real"]
                            }
                    (onFake, _, _) = runPureEff $ runFake world $ runFilesFake program
                real @?= onFake
                real @?= (Right $ physical </> "real" </> "x", Right $ physical </> "real" </> "x")
        , testCase "an append makes the file and its directories, then lands at the end; real disk and fake agree" $
            withSystemTempDirectory "files" $ \dir -> do
                let file = dir </> "logs" </> "gate.log"
                    program :: (Files :> es) => Eff es Appended
                    program = do
                        first' <- appendBytes file "one\n"
                        second <- appendBytes file "two\n"
                        back <- readBytes file
                        pure Appended {first = first', second, back}
                real <- runEff $ runFilesIO program
                let (onFake, _, _) = runPureEff $ runFake emptyWorld $ runFilesFake program
                real @?= onFake
                real @?= Appended {first = Right (), second = Right (), back = Right "one\ntwo\n"}
        , testCase "a tree listing of a missing directory is Missing, of an empty one no files; the fake agrees" $
            withSystemTempDirectory "files" $ \dir -> do
                let empty = dir </> "empty"
                    none = dir </> "none"
                    program :: (Files :> es) => Eff es (Either FileFailure [FilePath], Either FileFailure [FilePath])
                    program = (,) <$> listFiles none <*> listFiles empty
                createDirectory empty
                real <- runEff $ runFilesIO program
                let (onFake, _, _) = runPureEff $ runFake emptyWorld {directories = [empty]} $ runFilesFake program
                real @?= onFake
                real @?= (Left (FileFailure none Missing), Right [])
        , testCase
            ( "a tree listing names a link as one entry, wherever it points, and never walks a link to a directory;"
                <> " the fake agrees"
            )
            $ withSystemTempDirectory "files"
            $ \dir -> do
                let link = dir </> "link"
                    fileLink = dir </> "file-link"
                    program :: (Files :> es) => Eff es (Either FileFailure [FilePath])
                    program = do
                        _ <- writeBytes (dir </> "b" </> "deep.txt") "x"
                        _ <- writeBytes (dir </> "a.txt") "y"
                        listFiles dir
                createDirectoryLink (dir </> "b") link
                createFileLink (dir </> "a.txt") fileLink
                real <- runEff $ runFilesIO program
                let world = emptyWorld {links = Map.fromList [(link, dir </> "b"), (fileLink, dir </> "a.txt")]}
                    (onFake, _, _) = runPureEff $ runFake world $ runFilesFake program
                real @?= onFake
                assertEqual
                    "the links are entries, and nothing under the directory link's target is listed under the link"
                    (Right ["a.txt", "b/deep.txt", "file-link", "link"])
                    real
        , testCase
            ( "a one-level listing names the entries of every kind (a file, a directory, a link, a named pipe), "
                <> "sorted, and follows a link to a directory; a missing one is Missing; the fake agrees"
            )
            $ withSystemTempDirectory "files"
            $ \dir -> do
                let pipe = dir </> "pipe"
                    link = dir </> "link"
                    program :: (Files :> es) => Eff es [Either FileFailure [FilePath]]
                    program = do
                        _ <- writeBytes (dir </> "b" </> "deep.txt") "x"
                        _ <- writeBytes (dir </> "a.txt") "y"
                        mapM listEntries [dir, link, dir </> "none"]
                createNamedPipe pipe ownerModes
                createFileLink (dir </> "b") link
                real <- runEff $ runFilesIO program
                let world = emptyWorld {links = Map.fromList [(link, dir </> "b")], otherPaths = [pipe]}
                    (onFake, _, _) = runPureEff $ runFake world $ runFilesFake program
                real @?= onFake
                real
                    @?= [ Right ["a.txt", "b", "link", "pipe"]
                        , Right ["deep.txt"]
                        , Left (FileFailure (dir </> "none") Missing)
                        ]
        , testCase "a read and a kind read reach through a link among a path's directories; the fake agrees" $
            withSystemTempDirectory "files" $ \dir -> do
                let link = dir </> "link"
                    deep = link </> "deep.txt"
                    program :: (Files :> es) => Eff es (Either FileFailure ByteString, Either FileFailure PathKind)
                    program = do
                        _ <- writeBytes (dir </> "b" </> "deep.txt") "x"
                        (,) <$> readBytes deep <*> pathKind deep
                createFileLink (dir </> "b") link
                real <- runEff $ runFilesIO program
                let world = emptyWorld {links = Map.fromList [(link, dir </> "b")]}
                    (onFake, _, _) = runPureEff $ runFake world $ runFilesFake program
                real @?= onFake
                real @?= (Right "x", Right PlainPath)
        , testCase
            ( "a path's kind: a plain file, an executable, a directory, a link (not followed; followed with a "
                <> "trailing slash or a trailing /.), a named pipe, a socket, a missing path, and a file or a pipe "
                <> "where a directory of the path should be (under it, or the file with a trailing slash): the "
                <> "wrong kind; the fake agrees"
            )
            $ withSystemTempDirectory "files"
            $ \dir -> do
                let plain = dir </> "plain.txt"
                    executable = dir </> "run.sh"
                    directory = dir </> "sub"
                    link = dir </> "link"
                    pipe = dir </> "pipe.sh"
                    socketPath = dir </> "sock"
                    none = dir </> "none"
                    underFile = plain </> "under"
                    fileSlashed = plain <> "/"
                    underPipe = pipe </> "under"
                    program :: (Files :> es) => Eff es [Either FileFailure PathKind]
                    program =
                        mapM
                            pathKind
                            [ plain
                            , executable
                            , directory
                            , link
                            , link <> "/"
                            , link <> "/."
                            , pipe
                            , socketPath
                            , none
                            , underFile
                            , fileSlashed
                            , underPipe
                            ]
                _ <- runEff $ runFilesIO $ writeBytes plain "x" >> writeBytes executable "#!/bin/sh\n"
                setPermissions executable . setOwnerExecutable True =<< getPermissions executable
                createDirectory directory
                -- A link to the directory: the kind is the link's, not the directory's, unless a slash or a /.
                -- follows the link's name, which makes the stat follow it.
                createFileLink directory link
                -- A named pipe with the execute bit, named like a script: another kind, never a file.
                createNamedPipe pipe ownerModes
                listening <- socket AF_UNIX Stream defaultProtocol
                bind listening $ SockAddrUnix socketPath
                real <- runEff $ runFilesIO program
                close listening
                let world =
                        emptyWorld
                            { disk = Map.fromList [(plain, "x"), (executable, "#!/bin/sh\n")]
                            , executables = [executable]
                            , links = Map.fromList [(link, directory)]
                            , directories = [directory]
                            , otherPaths = [pipe, socketPath]
                            }
                    (onFake, _, _) = runPureEff $ runFake world $ runFilesFake program
                real @?= onFake
                real
                    @?= [ Right PlainPath
                        , Right ExecutablePath
                        , Right DirectoryPath
                        , Right LinkPath
                        , Right DirectoryPath
                        , Right DirectoryPath
                        , Right OtherPath
                        , Right OtherPath
                        , Left (FileFailure none Missing)
                        , Left (FileFailure underFile WrongKind)
                        , Left (FileFailure fileSlashed WrongKind)
                        , Left (FileFailure underPipe WrongKind)
                        ]
        , testCase "a file's kind is a plain or an executable file's, by enumeration of PathKind; no other kind is" $
            map isFileKind [minBound .. maxBound] @?= [False, False, True, True, False]
        , testCase "a link's target is read as the link spells it; the fake's links answer the same; a missing link is Missing" $
            withSystemTempDirectory "files" $ \dir -> do
                let link = dir </> "cwd"
                    none = dir </> "none"
                createFileLink "/some/where" link
                real <- runEff $ runFilesIO $ (,) <$> readLink link <*> readLink none
                let world = emptyWorld {links = Map.fromList [(link, "/some/where")]}
                    (onFake, _, _) = runPureEff $ runFake world $ runFilesFake $ (,) <$> readLink link <*> readLink none
                real @?= onFake
                real @?= (Right "/some/where", Left (FileFailure none Missing))
        , testCase "a directory that is not there cannot be listed; each problem's line is ASCII, the named ones with a next step" $
            withSystemTempDirectory "files" $ \dir -> do
                listed <- runEff $ runFilesIO $ listFiles (dir </> "none")
                listed @?= Left (FileFailure (dir </> "none") Missing)
                mapM_
                    (assertPlainAscii . describeFileProblem)
                    [Missing, NoPermission, WrongKind, AlreadyThere, DiskFull, OtherIO "x"]
                -- The step follows the "; " of a named problem's line; an
                -- unnamed IO error carries the disk's text alone.
                mapM_
                    (assertContains "; " . describeFileProblem)
                    [Missing, NoPermission, WrongKind, AlreadyThere, DiskFull]
                assertContains "check the path" $ describeFileFailure $ FileFailure "f" Missing
                assertContains "f: " $ describeFileFailure $ FileFailure "f" Missing
        ]


-- | What the copy case reads back: the write over the executable and
-- its kind after, the copy, the copy's bytes and kind, and a copy of a
-- missing source.
data Copied = Copied
    { written :: Either FileFailure ()
    -- ^ The write over the executable.
    , kindAfterWrite :: Either FileFailure PathKind
    -- ^ The executable's kind after the write.
    , copy :: Either FileFailure ()
    -- ^ The copy's answer.
    , copiedBytes :: Either FileFailure ByteString
    -- ^ The copy's bytes.
    , copiedKind :: Either FileFailure PathKind
    -- ^ The copy's kind.
    , missing :: Either FileFailure ()
    -- ^ A copy of a source that is not there.
    }
    deriving stock (Eq, Show)


-- | What the append case reads back: the two appends' answers and the
-- file after them.
data Appended = Appended
    { first :: Either FileFailure ()
    -- ^ The first append's answer.
    , second :: Either FileFailure ()
    -- ^ The second append's answer.
    , back :: Either FileFailure ByteString
    -- ^ The file read back after both.
    }
    deriving stock (Eq, Show)
