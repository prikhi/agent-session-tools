{- | Scratch git repositories for the tests that need a real one: made
under a temporary directory that is removed after, with a bare @origin@
beside the checkout, one commit on @main@ pushed to it. The commands run
through the tool's own 'Process' effect, so the suite needs no second
way to start a program; the identity, the hooks and the ignore file
come from the arguments, never from the machine's git config: every
call points @core.hooksPath@ at an empty directory of its own and
@core.excludesFile@ at an empty file in it, so a machine whose own
ignore file names @*.patch@ cannot keep such a file out of a commit.
-}
module AgentSessionTools.Scratch
    ( withScratchRepo
    , gitIn
    , excludesFileName
    , writeIn
    , commitIn
    ) where

import Data.Text (Text)
import Effectful (runEff)
import System.Directory (createDirectoryIfMissing)
import System.FilePath (takeDirectory, (</>))
import System.IO.Temp (withSystemTempDirectory)
import Test.Tasty.HUnit (assertFailure)

import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Data.Text.IO qualified as T

import AgentSessionTools.GitHub.Types (Sha, parseSha)
import AgentSessionTools.Process (Argv (..), Finished (..), ProgramExit (..), runProcessIO, runProgram)


-- | A checkout at @<temp>/repo@ on branch @main@ with one commit (a
-- @README.md@), pushed to the bare @<temp>/origin.git@ its @origin@
-- remote names.
withScratchRepo :: (FilePath -> IO a) -> IO a
withScratchRepo action = withSystemTempDirectory "scratch" $ \temp -> do
    let repo = temp </> "repo"
        origin = temp </> "origin.git"
    createDirectoryIfMissing True repo
    _ <- gitIn temp ["init", "-q", "--bare", T.pack origin]
    _ <- gitIn repo ["init", "-q", "-b", "main"]
    _ <- gitIn repo ["remote", "add", "origin", T.pack origin]
    writeIn repo "README.md" "A scratch repository.\n"
    _ <- commitIn repo "First commit"
    _ <- gitIn repo ["push", "-q", "origin", "main"]
    action repo


-- | Run git in the directory with a fixed identity, no signing, no hooks
-- (an empty hooks directory made for the call) and no ignore file of the
-- machine's (@core.excludesFile@ set to an empty file made for the
-- call, 'excludesFileName'); the test fails on a nonzero exit, with git's
-- stderr.
gitIn :: FilePath -> [Text] -> IO Text
gitIn directory arguments = withSystemTempDirectory "no-hooks" $ \hooks -> do
    let excludes = hooks </> excludesFileName
    T.writeFile excludes ""
    finished <-
        runEff $
            runProcessIO $
                runProgram
                    Argv
                        { program = "git"
                        , arguments =
                            ["-C", T.pack directory]
                                <> identity
                                <> ["-c", "core.hooksPath=" <> T.pack hooks]
                                <> ["-c", "core.excludesFile=" <> T.pack excludes]
                                <> arguments
                        }
    case finished of
        Right ran | ExitedZero <- ran.exit -> pure $ TE.decodeUtf8 ran.stdout
        Right ran -> assertFailure $ "git " <> unwords (map T.unpack arguments) <> " failed: " <> stderrOf ran
        Left failure -> assertFailure $ "git could not run: " <> show failure
  where
    identity = ["-c", "user.name=Tester", "-c", "user.email=tester@example.com", "-c", "commit.gpgsign=false"]
    stderrOf ran = T.unpack $ TE.decodeUtf8 ran.stderr


-- | The name of the empty file each call's @core.excludesFile@ names,
-- in the call's own hooks directory.
excludesFileName :: FilePath
excludesFileName = "empty-excludes"


-- | Write a file under the directory, its directories made as needed.
writeIn :: FilePath -> FilePath -> Text -> IO ()
writeIn directory relative text = do
    createDirectoryIfMissing True $ takeDirectory $ directory </> relative
    T.writeFile (directory </> relative) text


-- | Stage everything and commit with the message; the new commit's id.
commitIn :: FilePath -> Text -> IO Sha
commitIn directory message = do
    _ <- gitIn directory ["add", "-A"]
    _ <- gitIn directory ["commit", "-q", "-m", message]
    out <- gitIn directory ["rev-parse", "HEAD"]
    either (assertFailure . T.unpack) pure $ parseSha $ T.strip out
