{- | @scan@: hits in files, in commit messages and in the lines commits
added, on the fake checkout and on scratch repositories; a binary file,
a symbolic link and a submodule skipped and counted; a tracked file gone
from the disk left out; the two terms held in code always among the
terms, pinned by independent spellings; the union of every profile's
terms; the no-base path; the allow entries (a term standing in the
named paths and a hit everywhere else, the counts, a path git does not
track); no GitHub call; the golden of the @--json@ form.

Coverage gaps: the wiring's four lines
("Console.AgentSessionTools.Command.Doctor", @runScan@: the base from
the profile in use through @defaultBaseRef@, the terms through
'scanTerms', the allow entries of the profile in use through
@profileInUse@, and the stops' printing through @scanStops@ and
@orStops@) are outside the suite's reach, as every wiring module is; the
close's four live runs are their receipt (@scan@ over the tool's own
tree with the profile in use, OK with no hit; a scratch checkout under a
profile allowing a term at a path, one @allowed@ line; the same checkout
under a profile with no entry while another profile on the machine
allows that term at a path the checkout does not track, the scan running
with no stop; a profile whose allow entries name two paths git does not
track, two stop lines and exit 2).
-}
module AgentSessionTools.ScanTest
    ( tests
    ) where

import Data.List (nub, sortOn)
import Data.List.NonEmpty (NonEmpty (..))
import Effectful (runEff, runPureEff)
import System.Directory (createDirectoryIfMissing, createDirectoryLink)
import System.FilePath (takeDirectory, (</>))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

import Data.ByteString qualified as BS
import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Assert (assertPlainAscii, assertRight)
import AgentSessionTools.Build (branch, fullSha)
import AgentSessionTools.Cli.Doctor (scanExitHelp, scanRequests)
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake
    ( FakeCheckout (..)
    , World (..)
    , emptyWorld
    , fakeCheckout
    , isGitHubCall
    , runFake
    , runFilesFake
    , runGitFake
    )
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), runFilesIO)
import AgentSessionTools.Git
    ( AddedLine (..)
    , BaseRef (..)
    , Commit (..)
    , GitExitedData (..)
    , GitFailure (..)
    , GitRead (..)
    , TrackedFile (..)
    , TrackedKind (..)
    , defaultBaseRef
    , runGitProcess
    )
import AgentSessionTools.GitHub.Fake (runActivityFake, runPullsFake)
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Private (Term, attributionLine, attributionTrailer, parseTerm, renderTerm)
import AgentSessionTools.Process (runProcessIO)
import AgentSessionTools.Profile (AllowEntry (..), ProfileEntry (..), ProfileName (..), parseProfile)
import AgentSessionTools.Render (renderScan)
import AgentSessionTools.Scan
    ( AllowedHits (..)
    , HitSite (..)
    , InAddedLineData (..)
    , InCommitData (..)
    , InFileData (..)
    , PrivateTermHit (..)
    , ScanError (..)
    , ScanInput (..)
    , ScanReport (..)
    , UntrackedAllowPath (..)
    , binaryWindow
    , isBinary
    , scan
    , scanErrorExit
    , scanExit
    , scanTerms
    )
import AgentSessionTools.Scratch (commitIn, gitIn, withScratchRepo, writeIn)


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
            assertGolden "scan.json" report
        , testCase "the attribution trailer, spelled independently in a commit body, is found by the term held in code" $ do
            report <- assertRight $ scanWith (BaseRef "origin/HEAD") (scanTerms [])
            report.commitsScanned @?= 2
            report.hits @?= [PrivateTermHit (InCommit $ InCommitData oldest 3) attributionTrailer]
        , testCase "the attribution line, spelled independently in a commit body, is found by the term held in code" $ do
            let body = "Add\n\n" <> T.replace "_" " " "Generated_with_Cl" <> "aude Code"
                world = fakeWorld {checkout = fmap (\held -> held {history = [Commit newest body]}) fakeWorld.checkout}
            report <- assertRight $ runScan world ScanInput {root, base = headBase, terms = scanTerms [], allow = []}
            report.hits @?= [PrivateTermHit (InCommit $ InCommitData newest 3) attributionLine]
        , testCase "with no base (a ref never fetched), every commit HEAD reaches is scanned" $ do
            terms <- unionTerms
            report <- assertRight $ scanWith headBase terms
            report.commitsScanned @?= 2
            length [() | PrivateTermHit (InCommit _) _ <- report.hits] @?= 2
        , testCase
            "the terms are every profile's, each spelling once, plus the two held in code; no [private], none"
            $ do
                terms <- unionTerms
                map renderTerm terms
                    @?= [renderTerm attributionTrailer, renderTerm attributionLine, "secret-host", "Private/", "other"]
        , testCase "a clean checkout: no hit, exit 0; the verdict line is first and ASCII" $ do
            let clean =
                    fakeWorld
                        { disk = Map.fromList [(root <> "/a.txt", "fine\n"), (root <> "/blob.bin", "\0binary")]
                        , checkout = fmap (\held -> held {history = [Commit newest "Clean"]}) fakeWorld.checkout
                        }
            report <- assertRight $ runScan clean ScanInput {root, base = headBase, terms = scanTerms [], allow = []}
            report.hits @?= []
            exitCode (scanExit report) @?= exitCode Done
            T.takeWhile (/= '\n') (renderScan report)
                @?= "OK: no private term in 1 file and 1 commit (1 binary file skipped)"
        , testCase "a scan makes no GitHub call: the fake's GitHub log is empty, as scanRequests says" $ do
            terms <- unionTerms
            let (_, _, calls) =
                    runPureEff $
                        runFake fakeWorld $
                            runPullsFake $
                                runActivityFake $
                                    runFilesFake $
                                        runGitFake $
                                            scan ScanInput {root, base = mainBase, terms, allow = []}
            length (filter isGitHubCall calls) @?= scanRequests
        , testCase "a directory that is no checkout is a scan error the tool could not read; its exit is 6" $ do
            failure <-
                expectError $
                    runScan fakeWorld ScanInput {root = "/elsewhere", base = headBase, terms = [], allow = []}
            case failure of
                ScanGitFailed (GitExited exited) -> exited.read @?= ReadTracked
                other -> assertFailure $ "expected the tracked-files read to fail, got " <> show other
            exitCode (scanErrorExit failure) @?= exitCode Unreachable
        , testCase "the exits the reports of this file produce are exactly the help's list, both ways" $ do
            terms <- unionTerms
            withHits <- assertRight $ scanWith mainBase terms
            let bare = ScanInput {root, base = headBase, terms = [], allow = []}
            clean <- assertRight $ runScan fakeWorld {disk = Map.empty} bare
            sortOn fromEnum (nub $ map scanExit [withHits, clean]) @?= sortOn fromEnum (map fst scanExitHelp)
        , testCase "on a scratch repository: a hit in a file and one in a commit message, real line numbers and id" $
            withScratchRepo $ \repo -> do
                writeIn repo "notes.txt" "line one\nsee secret-host today\n"
                writeIn repo "blob.bin" "\0\1\2binary"
                sha <- commitIn repo "Add notes\n\nThe body names secret-host too."
                terms <- unionTerms
                report <- assertRight =<< scanReal repo terms
                report.filesScanned @?= 2
                report.binariesSkipped @?= 1
                report.commitsScanned @?= 1
                report.hits
                    @?= [ PrivateTermHit (InFile $ InFileData "notes.txt" 2) secretHost
                        , PrivateTermHit (InCommit $ InCommitData sha 3) secretHost
                        , PrivateTermHit (InAddedLine $ InAddedLineData sha "notes.txt" 2) secretHost
                        ]
                assertPlainAscii $ renderScan report
        , testCase "a term that entered and left history inside the unpushed range is a hit in the commit's added lines" $
            withScratchRepo $ \repo -> do
                writeIn repo "notes.txt" "line one\nsee secret-host today\nline three\n"
                added <- commitIn repo "Add notes"
                writeIn repo "notes.txt" "line one\nline three\n"
                _ <- commitIn repo "Drop the line"
                terms <- unionTerms
                report <- assertRight =<< scanReal repo terms
                report.commitsScanned @?= 2
                report.hits @?= [PrivateTermHit (InAddedLine $ InAddedLineData added "notes.txt" 2) secretHost]
        , testCase "a tracked symbolic link to a directory and a submodule are skipped and counted; the files are scanned" $
            withScratchRepo $ \repo -> do
                let sub = takeDirectory repo </> "sub"
                createDirectoryIfMissing True sub
                _ <- gitIn sub ["init", "-q", "-b", "main"]
                writeIn sub "s.txt" "in the submodule\n"
                _ <- commitIn sub "Sub first"
                writeIn repo "d/f.txt" "a file in a directory\n"
                createDirectoryLink "d" (repo </> "link")
                _ <- gitIn repo ["-c", "protocol.file.allow=always", "submodule", "add", "-q", T.pack sub, "sub"]
                _ <- commitIn repo "Add a link and a submodule"
                report <- assertRight =<< scanReal repo []
                (report.filesScanned, report.binariesSkipped) @?= (3, 0)
                (report.symlinksSkipped, report.submodulesSkipped) @?= (1, 1)
                report.hits @?= []
                T.takeWhile (/= '\n') (renderScan report)
                    @?= "OK: no private term in 3 files and 1 commit (1 symbolic link, 1 submodule skipped)"
        , testCase
            "an allowed term stands at its path, in the file and in its added lines; elsewhere and in a message, a hit"
            $ withScratchRepo
            $ \repo -> do
                writeIn repo "pkg/a.cabal" "name: a\nmaintainer: maintainer@example.org\n"
                writeIn repo "other.txt" "mail maintainer@example.org\n"
                sha <- commitIn repo "Add the package\n\nAsk maintainer@example.org."
                let allowEntry = AllowEntry {term = maintainer, paths = "pkg/a.cabal" :| []}
                report <- assertRight =<< scanAllowing repo [maintainer] [allowEntry]
                report.hits
                    @?= [ PrivateTermHit (InFile $ InFileData "other.txt" 1) maintainer
                        , PrivateTermHit (InCommit $ InCommitData sha 3) maintainer
                        , PrivateTermHit (InAddedLine $ InAddedLineData sha "other.txt" 1) maintainer
                        ]
                report.allowed @?= [AllowedHits {term = maintainer, paths = "pkg/a.cabal" :| [], hitsAllowed = 2}]
                exitCode (scanExit report) @?= exitCode SubjectFailed
        , testCase "with every hit in an allowed path the scan passes, and the report counts what the entry let stand" $
            withScratchRepo $ \repo -> do
                writeIn repo "pkg/a.cabal" "name: a\nmaintainer: maintainer@example.org\n"
                _ <- commitIn repo "Add the package"
                let allowEntry = AllowEntry {term = maintainer, paths = "pkg/a.cabal" :| []}
                report <- assertRight =<< scanAllowing repo [maintainer] [allowEntry]
                report.hits @?= []
                map (.hitsAllowed) report.allowed @?= [2]
                exitCode (scanExit report) @?= exitCode Done
                renderScan report
                    @?= T.unlines
                        [ "OK: no private term in 2 files and 1 commit, 2 hits let stand"
                        , "allowed pkg/a.cabal  maintainer@example.org  2 hits let stand"
                        ]
        , testCase
            "an entry allows its term in any letter case, no other term; a hit two entries allow counts for the first"
            $ do
                union <- unionTerms
                -- The profile in use lists the term in another case than the profile whose list spells
                -- it Private/; the scan runs with both spellings, so a line holding the term counts twice.
                let upper = term "PRIVATE/"
                    first' = AllowEntry {term = upper, paths = "a.txt" :| []}
                    again = AllowEntry {term = private, paths = "a.txt" :| ["blob.bin"]}
                    host = AllowEntry {term = secretHost, paths = "blob.bin" :| []}
                    input = ScanInput {root, base = mainBase, terms = union <> [upper], allow = [first', again, host]}
                report <- assertRight $ runScan fakeWorld input
                report.hits
                    @?= [ PrivateTermHit (InFile $ InFileData "a.txt" 3) secretHost
                        , PrivateTermHit (InCommit $ InCommitData newest 3) secretHost
                        ]
                map (.hitsAllowed) report.allowed @?= [4, 0, 0]
                assertGolden "scan-allowed.json" report
        , testCase "an allow entry naming a path git does not track stops the scan, each such path named; exit 2" $ do
            -- gone.txt is tracked though no file is on the disk, so it is not named: the stop asks git,
            -- never the disk, which the empty disk shows.
            let stale = AllowEntry {term = private, paths = "a.txt" :| ["nope.txt", "gone.txt"]}
                other = AllowEntry {term = secretHost, paths = "missing/b.txt" :| []}
                staleInput = ScanInput {root, base = mainBase, terms = [], allow = [stale, other]}
            failure <- expectError $ runScan fakeWorld {disk = Map.empty} staleInput
            failure
                @?= AllowPathsUntracked
                    ( UntrackedAllowPath {term = private, path = "nope.txt"}
                        :| [UntrackedAllowPath {term = secretHost, path = "missing/b.txt"}]
                    )
            exitCode (scanErrorExit failure) @?= exitCode UsageError
        , testCase
            "an entry at a/b.cabal lets nothing stand at a/b.cabal.bak, never a prefix; one at the directory a stops"
            $ do
                let paths = ["a/b.cabal", "a/b.cabal.bak"]
                    world =
                        fakeWorld
                            { disk = Map.fromList [(root <> "/" <> path, "Private/\n") | path <- paths]
                            , checkout =
                                fmap
                                    ( \held ->
                                        held
                                            { tracked = [TrackedFile {path, kind = RegularFile} | path <- paths]
                                            , history = [Commit newest "Clean"]
                                            }
                                    )
                                    fakeWorld.checkout
                            }
                    allowEntry = AllowEntry {term = private, paths = "a/b.cabal" :| []}
                    -- git tracks files, never a directory, so an entry naming one is untracked.
                    directory = AllowEntry {term = private, paths = "a" :| []}
                    inputWith allow = ScanInput {root, base = headBase, terms = [private], allow}
                report <- assertRight $ runScan world $ inputWith [allowEntry]
                report.hits @?= [PrivateTermHit (InFile $ InFileData "a/b.cabal.bak" 1) private]
                map (.hitsAllowed) report.allowed @?= [1]
                stopped <- expectError $ runScan world $ inputWith [directory]
                stopped @?= AllowPathsUntracked (UntrackedAllowPath {term = private, path = "a"} :| [])
        , testCase "an untracked allow path stops the scan before any file read: an unreadable file is not reached" $ do
            let refusing path = if path == root <> "/a.txt" then Just NoPermission else Nothing
                unreadable = fakeWorld {readRefused = refusing}
                stale = AllowEntry {term = private, paths = "nope.txt" :| []}
            -- Without the entry the read is reached, and it is the error.
            unread <- expectError $ runScan unreadable ScanInput {root, base = mainBase, terms = [], allow = []}
            case unread of
                ScanFileUnreadable failure -> failure.problem @?= NoPermission
                other -> assertFailure $ "expected the file read to fail, got " <> show other
            exitCode (scanErrorExit unread) @?= exitCode Unreachable
            stopped <- expectError $ runScan unreadable ScanInput {root, base = mainBase, terms = [], allow = [stale]}
            stopped @?= AllowPathsUntracked (UntrackedAllowPath {term = private, path = "nope.txt"} :| [])
        , testCase "a term and its word-end spelling differ: an entry allowing one leaves the other a hit" $ do
            let hostEnd = term "secret-host\\b"
                allowEntry = AllowEntry {term = hostEnd, paths = "a.txt" :| []}
                input = ScanInput {root, base = mainBase, terms = [secretHost, hostEnd], allow = [allowEntry]}
            report <- assertRight $ runScan fakeWorld input
            report.hits
                @?= [ PrivateTermHit (InFile $ InFileData "a.txt" 3) secretHost
                    , PrivateTermHit (InCommit $ InCommitData newest 3) secretHost
                    , PrivateTermHit (InCommit $ InCommitData newest 3) hostEnd
                    ]
            report.allowed @?= [AllowedHits {term = hostEnd, paths = "a.txt" :| [], hitsAllowed = 1}]
        , testCase "an entry built with a term held in code lets nothing stand, however the entry was made" $ do
            -- The parser refuses such an entry; a caller that builds one by hand gets the same answer.
            let held = AllowEntry {term = attributionTrailer, paths = "a.txt" :| []}
                world =
                    fakeWorld
                        { disk = Map.fromList [(root <> "/a.txt", TE.encodeUtf8 $ trailerKey <> " Someone\n")]
                        , checkout = fmap (\checkout -> checkout {history = [Commit newest "Clean"]}) fakeWorld.checkout
                        }
                input = ScanInput {root, base = headBase, terms = scanTerms [], allow = [held]}
            report <- assertRight $ runScan world input
            report.hits @?= [PrivateTermHit (InFile $ InFileData "a.txt" 1) attributionTrailer]
            report.allowed @?= [AllowedHits {term = attributionTrailer, paths = "a.txt" :| [], hitsAllowed = 0}]
            exitCode (scanExit report) @?= exitCode SubjectFailed
        , testCase "an added line under a +++ header git quoted stays a hit, even for an entry naming that text" $ do
            -- git prints the header of tab<TAB>here.txt as "tab\there.txt", quotes and all; a tracked file
            -- named with those very characters is another file, and its entry must not cover the first.
            let quoted = "\"tab\\there.txt\""
                allowEntry = AllowEntry {term = private, paths = quoted :| []}
                line = AddedLine {commit = newest, file = quoted, lineNumber = 1, text = "Private/ x"}
                world =
                    fakeWorld
                        { disk = Map.empty
                        , checkout =
                            fmap
                                ( \checkout ->
                                    checkout
                                        { tracked = [TrackedFile {path = quoted, kind = RegularFile}]
                                        , history = [Commit newest "Add a line"]
                                        , added = [line]
                                        }
                                )
                                fakeWorld.checkout
                        }
                input = ScanInput {root, base = headBase, terms = [private], allow = [allowEntry]}
            report <- assertRight $ runScan world input
            report.hits @?= [PrivateTermHit (InAddedLine $ InAddedLineData newest quoted 1) private]
            map (.hitsAllowed) report.allowed @?= [0]
        , testCase "a file is binary when a NUL byte is in its first 8000 bytes, git's own window" $ do
            binaryWindow @?= 8000
            isBinary "plain text\n" @?= False
            isBinary "a\0b" @?= True
            isBinary (BS.replicate 8000 65 <> "\0") @?= False
            isBinary (BS.replicate 7999 65 <> "\0") @?= True
        ]
  where
    root = "/srv/example-repo"
    newest = fullSha "2"
    oldest = fullSha "1"
    mainBase = defaultBaseRef $ Just $ branch "main"
    headBase = BaseRef "origin/HEAD"
    scanWith base terms = runScan fakeWorld ScanInput {root, base, terms, allow = []}
    unionTerms = do
        first' <- entry "a" "[private]\nterms = [\"secret-host\", \"Private/\"]\n"
        second <- entry "b" "[private]\nterms = [\"Private/\", \"other\"]\n"
        third <- entry "c" ""
        pure $ scanTerms [first', second, third]
    entry name privateTable =
        ProfileEntry (ProfileName name)
            <$> assertRight (parseProfile $ "[repository]\norigin = \"example-org/example-repo\"\n" <> privateTable)
    secretHost = term "secret-host"
    private = term "Private/"
    maintainer = term "maintainer@example.org"
    -- The trailer's key spelled so the tree's own scan cannot match it.
    trailerKey = T.replace "_" "-" "Co_Authored_By:"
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
                        { tracked = [TrackedFile {path, kind = RegularFile} | path <- ["a.txt", "blob.bin", "gone.txt"]]
                        , bases = Map.fromList [(defaultBaseRef $ Just $ branch "main", oldest)]
                        , history =
                            [ Commit newest "Add thing\n\nMentions secret-host here."
                            , Commit oldest $ "First\n\n" <> trailerKey <> " Someone <s@example.com>"
                            ]
                        }
            }
    runScan world input = let (got, _, _) = runPureEff $ runFake world $ runFilesFake $ runGitFake $ scan input in got
    -- The scan's error, or the test fails on a report.
    expectError = either pure (\report -> assertFailure $ "expected an error, got " <> show report)
    scanReal repo terms = scanAllowing repo terms []
    scanAllowing repo terms allow =
        runEff $ runFilesIO $ runProcessIO $ runGitProcess $ scan ScanInput {root = repo, base = mainBase, terms, allow}


-- | A term from its spelling: it matches in any letter case, and a
-- trailing @\\b@ makes it match only at a word end
-- ("AgentSessionTools.Private").
term :: T.Text -> Term
term = either (error . T.unpack) id . parseTerm
