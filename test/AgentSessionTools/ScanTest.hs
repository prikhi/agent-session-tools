{- | @scan@: hits in files and in commit messages, on the fake checkout
and on a scratch repository; a binary file skipped; a tracked file gone
from the disk left out; the trailer term always among the terms; the
union of every profile's terms; the no-base path; the golden of the
@--json@ form.
-}
module AgentSessionTools.ScanTest
    ( tests
    ) where

import Effectful (runEff, runPureEff)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

import Data.ByteString qualified as BS
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertPlainAscii, assertRight)
import AgentSessionTools.Build (fullSha)
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake
    ( FakeCheckout (..)
    , World (..)
    , emptyWorld
    , fakeCheckout
    , runFake
    , runFilesFake
    , runGitFake
    )
import AgentSessionTools.Files (runFilesIO)
import AgentSessionTools.Git (BaseRef (..), Commit (..), GitFailure (..), GitRead (..), defaultBaseRef, runGitProcess)
import AgentSessionTools.GitHub.Types (Branch (..))
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Private (Term, attributionTrailer, mkTerm, renderTerm)
import AgentSessionTools.Process (runProcessIO)
import AgentSessionTools.Profile (ProfileEntry (..), ProfileName (..), parseProfile)
import AgentSessionTools.Render (renderScan)
import AgentSessionTools.Scan
    ( HitSite (..)
    , InCommitData (..)
    , InFileData (..)
    , PrivateTermHit (..)
    , ScanError (..)
    , ScanInput (..)
    , ScanReport (..)
    , isBinary
    , scan
    , scanErrorExit
    , scanExit
    , scanExits
    , scanTerms
    )
import AgentSessionTools.Scratch (commitIn, withScratchRepo, writeIn)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Scan"
        [ testCase "on the fake checkout: hits in the files, then in the commits since the base; a binary skipped" $ do
            terms <- unionTerms
            report <- assertRight $ scanWith mainBase terms
            report.filesScanned @?= 1
            report.binariesSkipped @?= 1
            report.commitsScanned @?= 1
            report.hits
                @?= [ PrivateTermHit (InFile $ InFileData "a.txt" 2) private
                    , PrivateTermHit (InFile $ InFileData "a.txt" 3) secretHost
                    , PrivateTermHit (InFile $ InFileData "a.txt" 3) private
                    , PrivateTermHit (InCommit $ InCommitData newest 3) secretHost
                    ]
            exitCode (scanExit report) @?= exitCode SubjectFailed
            map exitCode scanExits @?= map exitCode [Done, SubjectFailed]
            assertGolden "scan.json" report
        , testCase "the attribution trailer is found in a commit message by the term held in code, with no profile" $ do
            report <- assertRight $ scanWith (BaseRef "origin/HEAD") (scanTerms [])
            report.commitsScanned @?= 2
            report.hits @?= [PrivateTermHit (InCommit $ InCommitData oldest 3) attributionTrailer]
        , testCase "with no base (a ref never fetched), every commit HEAD reaches is scanned" $ do
            terms <- unionTerms
            report <- assertRight $ scanWith headBase terms
            report.commitsScanned @?= 2
            length [() | PrivateTermHit (InCommit _) _ <- report.hits] @?= 2
        , testCase "the terms are the union of every profile's, each once, plus the trailer; no [private], none" $ do
            terms <- unionTerms
            map renderTerm terms @?= [renderTerm attributionTrailer, "secret-host", "Private/", "other"]
        , testCase "a clean checkout: no hit, exit 0; the verdict line is first and ASCII" $ do
            let clean =
                    fakeWorld
                        { disk = Map.fromList [(root <> "/a.txt", "fine\n"), (root <> "/blob.bin", "\0binary")]
                        , checkout = fmap (\c -> c {history = [Commit newest "Clean"]}) fakeWorld.checkout
                        }
            report <- assertRight $ runScan clean ScanInput {root, base = headBase, terms = scanTerms []}
            report.hits @?= []
            exitCode (scanExit report) @?= exitCode Done
            T.takeWhile (/= '\n') (renderScan report)
                @?= "OK: no private term in 1 file and 1 commit (1 binary file skipped)"
        , testCase "a folder that is no checkout is a scan error the tool could not read; its exit is 6" $ do
            failure <-
                either pure (\r -> fail $ "expected an error, got " <> show r) $
                    runScan fakeWorld ScanInput {root = "/elsewhere", base = headBase, terms = []}
            case failure of
                ScanGitFailed (GitExited ReadTracked _ _) -> pure ()
                other -> fail $ "expected the tracked-files read to fail, got " <> show other
            exitCode (scanErrorExit failure) @?= exitCode Unreachable
        , testCase "on a scratch repository: a hit in a file and one in a commit message, real line numbers and id" $
            withScratchRepo $ \repo -> do
                writeIn repo "notes.txt" "line one\nsee secret-host today\n"
                writeIn repo "blob.bin" "\0\1\2binary"
                sha <- commitIn repo "Add notes\n\nThe body names secret-host too."
                terms <- unionTerms
                report <-
                    assertRight
                        =<< runEff
                            ( runFilesIO $
                                runProcessIO $
                                    runGitProcess $
                                        scan ScanInput {root = repo, base = mainBase, terms}
                            )
                report.filesScanned @?= 2
                report.binariesSkipped @?= 1
                report.commitsScanned @?= 1
                report.hits
                    @?= [ PrivateTermHit (InFile $ InFileData "notes.txt" 2) secretHost
                        , PrivateTermHit (InCommit $ InCommitData sha 3) secretHost
                        ]
                assertPlainAscii $ renderScan report
        , testCase "a file is binary when a NUL byte is in its first 8000 bytes" $ do
            isBinary "plain text\n" @?= False
            isBinary "a\0b" @?= True
            isBinary (BS.replicate 8000 65 <> "\0") @?= False
            isBinary (BS.replicate 7999 65 <> "\0") @?= True
        ]
  where
    root = "/srv/example-repo"
    newest = fullSha "2"
    oldest = fullSha "1"
    mainBase = defaultBaseRef $ Just $ Branch "main"
    headBase = BaseRef "origin/HEAD"
    scanWith base terms = runScan fakeWorld ScanInput {root, base, terms}
    unionTerms = do
        a <- entry "a" "[private]\nterms = [\"secret-host\", \"Private/\"]\n"
        b <- entry "b" "[private]\nterms = [\"Private/\", \"other\"]\n"
        c <- entry "c" ""
        pure $ scanTerms [a, b, c]
    entry name privateTable =
        ProfileEntry (ProfileName name)
            <$> assertRight (parseProfile $ "[repo]\norigin = \"example-org/example-repo\"\n" <> privateTable)
    secretHost = term "secret-host"
    private = term "Private/"
    fakeWorld =
        emptyWorld
            { disk =
                Map.fromList
                    [ (root <> "/a.txt", "fine\nPRIVATE/x\nsecret-host and private/y\n")
                    , (root <> "/blob.bin", "\0binary")
                    ]
            , checkout =
                Just
                    (fakeCheckout root "git@github.com:example-org/example-repo.git" newest)
                        { tracked = ["a.txt", "blob.bin", "gone.txt"]
                        , bases = Map.fromList [(defaultBaseRef $ Just $ Branch "main", oldest)]
                        , history =
                            [ Commit newest "Add thing\n\nMentions secret-host here."
                            , Commit oldest $ "First\n\n" <> renderTerm attributionTrailer <> " Someone <s@example.com>"
                            ]
                        }
            }
    runScan world input = let (got, _, _) = runPureEff $ runFake world $ runFilesFake $ runGitFake $ scan input in got


-- | A term from its spelling.
term :: T.Text -> Term
term = either (error . T.unpack) id . mkTerm
