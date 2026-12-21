{- | The Files effect: the real disk and the fake answer the same program,
a write lands whole, an append lands at the end and makes the file, a
one-level listing names a directory's entries, a link's target is read,
and a missing path is named with its problem.
-}
module AgentSessionTools.FilesTest
    ( tests
    ) where

import Data.ByteString (ByteString)
import Effectful (Eff, runEff, runPureEff, (:>))
import System.Directory (createDirectory, createFileLink)
import System.FilePath ((</>))
import System.IO.Temp (withSystemTempDirectory)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

import Data.Map.Strict qualified as Map

import AgentSessionTools.Assert (assertContains, assertPlainAscii)
import AgentSessionTools.Fake (World (..), emptyWorld, runFake, runFilesFake)
import AgentSessionTools.Files
    ( FileFailure (..)
    , FileProblem (..)
    , Files
    , appendBytes
    , describeFileFailure
    , describeFileProblem
    , listEntries
    , listFiles
    , pathExists
    , readBytes
    , readLink
    , removeFile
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
        , testCase "a write lands whole: nothing half-written stays beside the file, and a second write replaces the first" $
            withSystemTempDirectory "files" $ \dir -> do
                let file = dir </> "state.json"
                (listed, back) <- runEff $ runFilesIO $ do
                    _ <- writeBytes file "{}"
                    _ <- writeBytes file "{\"v\":2}"
                    (,) <$> listFiles dir <*> readBytes file
                listed @?= Right ["state.json"]
                back @?= Right "{\"v\":2}"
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
        , testCase "a one-level listing names the entries, files and directories alike, sorted; a missing one is Missing" $
            withSystemTempDirectory "files" $ \dir -> do
                let program :: (Files :> es) => Eff es (Either FileFailure [FilePath], Either FileFailure [FilePath])
                    program = do
                        _ <- writeBytes (dir </> "b" </> "deep.txt") "x"
                        _ <- writeBytes (dir </> "a.txt") "y"
                        (,) <$> listEntries dir <*> listEntries (dir </> "none")
                real <- runEff $ runFilesIO program
                let (onFake, _, _) = runPureEff $ runFake emptyWorld $ runFilesFake program
                real @?= onFake
                real @?= (Right ["a.txt", "b"], Left (FileFailure (dir </> "none") Missing))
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
