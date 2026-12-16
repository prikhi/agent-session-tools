{- | Scratch git repositories for the tests that need a real one: made
under a temporary folder that is removed after, with a bare @origin@
beside the checkout, one commit on @main@ pushed to it. The commands run
through the tool's own 'Process' effect, so the suite needs no second
way to start a program; the identity and the hooks come from the
arguments, never from the machine's git config.
-}
module AgentSessionTools.Scratch
    ( withScratchRepo
    , gitIn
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

import AgentSessionTools.GitHub.Types (Sha, mkSha)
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


-- | Run git in the folder with a fixed identity and no signing; the test
-- fails on a nonzero exit, with git's stderr.
gitIn :: FilePath -> [Text] -> IO Text
gitIn dir arguments = do
    finished <-
        runEff $
            runProcessIO $
                runProgram
                    Argv
                        { program = "git"
                        , arguments =
                            ["-C", T.pack dir] <> identity <> arguments
                        }
    case finished of
        Right f | ExitedZero <- f.exit -> pure $ TE.decodeUtf8 f.stdout
        Right f -> assertFailure $ "git " <> unwords (map T.unpack arguments) <> " failed: " <> stderrOf f
        Left failure -> assertFailure $ "git could not run: " <> show failure
  where
    identity = ["-c", "user.name=Tester", "-c", "user.email=tester@example.com", "-c", "commit.gpgsign=false"]
    stderrOf f = T.unpack $ TE.decodeUtf8 f.stderr


-- | Write a file under the folder, its folders made as needed.
writeIn :: FilePath -> FilePath -> Text -> IO ()
writeIn dir relative text = do
    createDirectoryIfMissing True $ takeDirectory $ dir </> relative
    T.writeFile (dir </> relative) text


-- | Stage everything and commit with the message; the new commit's id.
commitIn :: FilePath -> Text -> IO Sha
commitIn dir message = do
    _ <- gitIn dir ["add", "-A"]
    _ <- gitIn dir ["commit", "-q", "-m", message]
    out <- gitIn dir ["rev-parse", "HEAD"]
    either (assertFailure . T.unpack) pure $ mkSha $ T.strip out
