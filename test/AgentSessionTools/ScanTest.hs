{- | @scan@: hits in files, in commit messages and in the lines commits
added, on the fake checkout and on scratch repositories; a binary file,
a symbolic link and a submodule skipped and counted; a tracked file gone
from the disk left out; the two terms built into the tool always among
the terms, pinned by independent spellings; the union of every profile's
terms; the scan with no merge base (the commits @HEAD@ reaches read, the
verdict's clause naming the ref under OK and FAIL, with scratch patterns
and without, the report's last line the fetch of a branch base and none
for @origin/HEAD@, the goldens of both; on a @--depth 1@ clone of a
branch, the base's own file a scratch line until the printed fetch, run
through @sh -c@, gives the clone its merge base); the allow entries (a term allowed at
the named paths and a hit everywhere else; the counts; terms equal up to
letter case; a term ending in @\\b@ kept apart from the same term without
it; an allow path git does not track as a file or a symbolic link (an
untracked path, a directory or a submodule) stopping the scan before any
file is read; an entry naming a tracked symbolic link allowing the hit
in the link's added line; every tracked kind through that rule; no
entry allowing a term built into the tool, or a line under a header git
quoted); the scratch files the branch adds since the base (on the fake,
with and without a merge base; on a scratch repository where a
@.gitignore@ naming @msg.txt@ leaves a second draft, @msg2.txt@, to
@git add -A@), failing the scan alone, and no
added-files read with no scratch pattern; no GitHub call; the golden of
the @--json@ form.

Coverage gaps: the wiring's six lines in
"Console.AgentSessionTools.Command.Doctor" (@runScan@) are outside the
suite's reach, as every wiring module is. They are: the checkout root
(@root = checkout.root@), which the fetch next line's @-C@ names; the
base from the profile in use (its @default-base@); the terms
('scanTerms'); the allow entries of the profile in use alone
(@profileInUse@); the scratch patterns of the profile in use alone
(@scratchPatterns@ over @profileInUse@); the stops' printing
(@scanStops@, @orStops@). Seven runs by hand against real checkouts
check them. The first checks that the tree itself is clean; the second
and third check the terms and the allow entries, since each needs the
term found; the fourth checks the stops' printing; the fifth checks the
base; the sixth checks the scratch-patterns wiring line; the seventh
checks the root:

- @scan@ over the tool's own tree with the profile in use: a verdict
  beginning @OK: no private term@, exit 0.
- A scratch checkout under a profile whose @[[private.allow]]@ entry (a
  @term@ and its @paths@, as @profiles/example.toml@ shows) allows a
  term at a path: one @allowed@ line, and a verdict counting that hit as
  allowed (@OK: 1 private term hit, all allowed, in ...@).
- The same checkout under a profile with no entry, while another profile
  on the machine allows that term at a path the checkout does not track:
  the term is a hit, exit 1, and no stop line prints. Had the scan used
  every profile's entries, the untracked path would stop it with exit 2.
- A profile whose allow entries name two paths git does not track: two
  stop lines and exit 2.
- A scratch checkout under a profile whose @default-base@ names a branch
  other than origin's @HEAD@: the verdict's commit count is the commits
  since that branch.
- A scratch checkout whose branch adds @msg2.txt@: under a profile in
  use whose @[scratch]@ table names @msg*.txt@ the scan fails with one
  @scratch@ line, and it passes when only another profile on the
  machine names the pattern.
- From a subdirectory of a clone with no merge base, under a profile
  with a @default-base@: the next line's @-C@ names the checkout root,
  not the subdirectory.
-}
module AgentSessionTools.ScanTest
    ( tests
    ) where

import Data.Foldable (for_)
import Data.List (nub, sortOn)
import Data.List.NonEmpty (NonEmpty (..))
import Effectful (runEff, runPureEff)
import System.Directory (createDirectoryIfMissing, createDirectoryLink, createFileLink)
import System.FilePath (takeDirectory, (</>))
import System.IO.Temp (withSystemTempDirectory)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, assertFailure, testCase, (@?=))

import Data.ByteString qualified as BS
import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Data.Text.IO qualified as T

import AgentSessionTools.Assert
    ( assertContains
    , assertLastLine
    , assertNotContains
    , assertPlainAscii
    , assertRight
    , assertVerdictAscii
    )
import AgentSessionTools.Build (branch, fullSha, scratchPattern)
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
import AgentSessionTools.GitHub.Types (NextCommand (..))
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Private (Term, attributionLine, attributionTrailer, heldTerms, parseTerm, renderTerm)
import AgentSessionTools.Process
    ( Argv (..)
    , EnvironmentEdit (..)
    , Finished (..)
    , ProgramExit (..)
    , runProcessIO
    , runProgramIn
    )
import AgentSessionTools.Profile
    ( AllowEntry (..)
    , PrivateProfile (..)
    , Profile (..)
    , ProfileEntry (..)
    , ProfileName (..)
    , parseProfile
    )
import AgentSessionTools.Render (renderScan)
import AgentSessionTools.Scan
    ( AllowPathNotAFile (..)
    , AllowedHits (..)
    , HitSite (..)
    , InAddedLineData (..)
    , InCommitData (..)
    , InFileData (..)
    , MergeBaseLookup (..)
    , MergeBaseMissingData (..)
    , PrivateTermHit (..)
    , ScanError (..)
    , ScanInput (..)
    , ScanReport (..)
    , ScratchCheck (..)
    , scan
    , scanErrorExit
    , scanExit
    , scanTerms
    )
import AgentSessionTools.Scratch (commitIn, excludesFileName, gitIn, isolationSettings, withScratchRepo, writeIn)
import AgentSessionTools.ScratchFiles (ScratchFile (..))
import AgentSessionTools.Text (binaryWindow, isBinary, showText)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Scan"
        [ testCase
            ( "on the fake checkout: hits in the files, then in the commits since the base; a binary skipped;"
                <> " the scratch file the branch adds since that base"
            )
            $ do
                terms <- unionTerms
                report <-
                    assertRight $
                        runScan scratchWorld $
                            ScanInput {root, base = mainBase, terms, allow = [], scratch = scratchPatterns}
                report.scratchFiles @?= [ScratchFile {path = "msg2.txt", matchedBy = scratchPattern "msg*.txt"}]
                assertEqual "the merge base found with origin/main" (MergeBaseFound oldest) report.mergeBase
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
        , testCase "a scratch file alone fails the scan, exit 1; the same branch passes with no pattern (control)" $ do
            let clean = scratchWorld {disk = Map.fromList [(root <> "/a.txt", "fine\n")]}
                input patterns = ScanInput {root, base = mainBase, terms = [], allow = [], scratch = patterns}
            failing <- assertRight $ runScan clean $ input scratchPatterns
            (failing.hits, map (.path) failing.scratchFiles) @?= ([], ["msg2.txt"])
            exitCode (scanExit failing) @?= exitCode SubjectFailed
            passing <- assertRight $ runScan clean $ input []
            passing.scratchFiles @?= []
            exitCode (scanExit passing) @?= exitCode Done
        , testCase "with no scratch pattern the added files are not read: a world that would fail the read scans" $ do
            -- fakeWorld holds no added files, so a read of them fails.
            let input patterns = ScanInput {root, base = mainBase, terms = [], allow = [], scratch = patterns}
            _ <- assertRight $ runScan fakeWorld $ input []
            -- The control: with patterns, the same world fails the read.
            case runScan fakeWorld $ input scratchPatterns of
                Left (ScanGitFailed (GitExited exited)) ->
                    assertEqual "the read is made when there are patterns" ReadAddedFiles exited.read
                other ->
                    assertFailure $ "the read is made when there are patterns: expected it to fail, got " <> show other
        , testCase "with no merge base the added files are every file of HEAD, read with no base" $ do
            let noBase =
                    scratchWorld
                        { checkout =
                            fmap
                                (\held -> held {addedFiles = Map.fromList [(Nothing, ["x.patch"])]})
                                scratchWorld.checkout
                        }
            report <-
                assertRight $
                    runScan noBase ScanInput {root, base = headBase, terms = [], allow = [], scratch = scratchPatterns}
            report.scratchFiles @?= [ScratchFile {path = "x.patch", matchedBy = scratchPattern "*.patch"}]
        , testCase
            ( "with no merge base the verdict ends with the clause naming the ref, under OK and under FAIL, with"
                <> " scratch patterns and without; the marker decided by the hits and the scratch files, as with a"
                <> " merge base"
            )
            $ do
                let clause = noMergeBaseWithHead
                    addingAll paths held = held {addedFiles = Map.fromList [(Nothing, paths)]}
                    clean =
                        fakeWorld
                            { disk = Map.fromList [(root <> "/a.txt", "fine\n")]
                            , checkout =
                                fmap
                                    (\held -> (addingAll ["src/new.hs"] held) {history = [Commit newest "Clean"]})
                                    fakeWorld.checkout
                            }
                    dirty = fakeWorld {checkout = fmap (addingAll ["x.patch"]) fakeWorld.checkout}
                    verdictOf world patterns = do
                        let input =
                                ScanInput {root, base = headBase, terms = [secretHost], allow = [], scratch = patterns}
                        report <- assertRight $ runScan world input
                        assertVerdictAscii $ renderScan report
                        pure $ T.takeWhile (/= '\n') $ renderScan report
                okBare <- verdictOf clean []
                assertEqual "OK, no scratch pattern" ("OK: no private term in 1 file and 1 commit" <> clause) okBare
                okPatterns <- verdictOf clean scratchPatterns
                assertEqual
                    "OK, scratch patterns: every file counted"
                    ("OK: no private term in 1 file and 1 commit" <> clause <> everyFileCounted)
                    okPatterns
                failBare <- verdictOf dirty []
                assertEqual
                    "FAIL by the hits, no scratch pattern"
                    ("FAIL: 2 private term hits in 1 file and 2 commits (1 binary file skipped)" <> clause)
                    failBare
                failPatterns <- verdictOf dirty scratchPatterns
                assertEqual
                    "FAIL by a scratch file and the hits: every file counted"
                    ( "FAIL: 1 scratch file added by the branch; 2 private term hits in 1 file and 2 commits"
                        <> " (1 binary file skipped)"
                        <> clause
                        <> everyFileCounted
                    )
                    failPatterns
        , testCase
            ( "a branch base with no merge base: the report's last line is the fetch next line, after the hit,"
                <> " scratch and allowed lines; with origin/HEAD there is no next line"
            )
            $ do
                let world =
                        fakeWorld
                            { checkout =
                                fmap
                                    (\held -> held {addedFiles = Map.fromList [(Nothing, ["x.patch"])]})
                                    fakeWorld.checkout
                            }
                    inputWith patterns base =
                        ScanInput
                            { root
                            , base
                            , terms = [secretHost]
                            , allow = [AllowEntry {term = secretHost, paths = "a.txt" :| []}]
                            , scratch = patterns
                            }
                    input = inputWith scratchPatterns
                onBranch <- assertRight $ runScan world $ input developBase
                let fetch =
                        "git -C '/srv/example-repo' fetch --deepen=2147483647 origin"
                            <> " '+refs/heads/develop:refs/remotes/origin/develop'"
                    developRef = BaseRef "origin/develop"
                assertEqual
                    "the report names the ref and carries the branch's fetch"
                    ( MergeBaseMissing
                        MergeBaseMissingData
                            { ref = developRef
                            , scratchCheck = ScratchCheckRan
                            , fetch = Just $ NextCommand fetch
                            }
                    )
                    onBranch.mergeBase
                assertGolden "scan-no-merge-base.json" onBranch
                let text = renderScan onBranch
                assertContains (noMergeBaseWith "origin/develop" <> everyFileCounted <> "\n") text
                map (T.takeWhile (/= ' ')) (drop 1 $ T.lines text) @?= ["commit", "scratch", "allowed", "next:"]
                assertEqual "with scratch patterns: the fetch is the last line" ["next: " <> fetch] $ lastLine text
                -- With no scratch pattern the fact and its fetch are the same.
                bare <- assertRight $ runScan world $ inputWith [] developBase
                -- With no scratch pattern no file was counted, so the clause says the commits alone.
                assertContains (noMergeBaseWith "origin/develop" <> "\n") $ renderScan bare
                assertEqual "with no scratch pattern: the fetch is the last line" ["next: " <> fetch] $
                    lastLine $
                        renderScan bare
                onHead <- assertRight $ runScan world $ input headBase
                assertEqual
                    "origin/HEAD names no branch to fetch"
                    ( MergeBaseMissing
                        MergeBaseMissingData
                            { ref = BaseRef "origin/HEAD"
                            , scratchCheck = ScratchCheckRan
                            , fetch = Nothing
                            }
                    )
                    onHead.mergeBase
                assertGolden "scan-no-merge-base-head.json" onHead
                assertContains (noMergeBaseWithHead <> everyFileCounted <> "\n") $ renderScan onHead
                assertNotContains "next:" $ renderScan onHead
        , testCase
            ( "on a --depth 1 clone of a branch, no merge base with origin/main: the base's own keep.patch is a"
                <> " scratch line, the verdict names the missing base and the fetch is the last line; once that"
                <> " fetch runs, no scratch file, no clause and no next line"
            )
            $ withScratchRepo
            $ \repo -> do
                writeIn repo "keep.patch" "the base's own\n"
                _ <- commitIn repo "Add the base's own patch"
                _ <- gitIn repo ["push", "-q", "origin", "main"]
                _ <- gitIn repo ["checkout", "-q", "-b", "feature"]
                writeIn repo "f.txt" "the branch's own\n"
                _ <- commitIn repo "Add the branch's file"
                _ <- gitIn repo ["push", "-q", "origin", "feature"]
                -- The clone's directory holds a space and a single quote, so the printed line runs in sh only
                -- with its root quoted and the quote escaped.
                let temp = takeDirectory repo
                    shallow = temp </> "shallow it's"
                    originUrl = "file://" <> T.pack (temp </> "origin.git")
                -- A --depth 1 clone of one branch fetches that branch alone, so origin/main is never fetched; the
                -- remote is named origin on the clone, whatever the machine's clone.defaultRemoteName says.
                let cloneWords = ["clone", "-q", "--origin", "origin", "--depth", "1", "--branch", "feature"]
                _ <- gitIn temp $ cloneWords <> [originUrl, T.pack shallow]
                let scanShallow =
                        assertRight
                            =<< runEff
                                ( runFilesIO $
                                    runProcessIO $
                                        runGitProcess $
                                            scan
                                                ScanInput
                                                    { root = shallow
                                                    , base = mainBase
                                                    , terms = []
                                                    , allow = []
                                                    , scratch = [scratchPattern "*.patch"]
                                                    }
                                )
                before <- scanShallow
                let text = renderScan before
                take 1 (drop 1 $ T.lines text) @?= ["scratch keep.patch  *.patch"]
                assertContains (noMergeBaseWith "origin/main" <> everyFileCounted <> "\n") text
                assertLastLine
                    ( "next: git -C '"
                        <> T.pack temp
                        <> "/shallow it'\\''s' fetch --deepen=2147483647 origin"
                        <> " '+refs/heads/main:refs/remotes/origin/main'"
                    )
                    text
                -- The printed fetch, run as printed through sh -c with the suite's isolation settings, gives the
                -- clone its merge base.
                runPrinted $ T.drop (T.length "next: ") $ T.concat $ lastLine text
                after <- scanShallow
                after.scratchFiles @?= []
                assertNotContains "no merge base" $ renderScan after
                assertNotContains "next:" $ renderScan after
        , testCase
            ( "on a scratch repository, a .gitignore naming msg.txt leaves msg2.txt to git add -A, and the scan"
                <> " names msg2.txt by msg*.txt; the base's own *.patch is not the branch's"
            )
            $ withScratchRepo
            $ \repo -> do
                writeIn repo ".gitignore" "msg.txt\n"
                writeIn repo "keep.patch" "the base's own\n"
                _ <- commitIn repo "Ignore the draft"
                _ <- gitIn repo ["push", "-q", "origin", "main"]
                writeIn repo "msg.txt" "Subject\n"
                writeIn repo "msg2.txt" "Follow-up subject\n"
                writeIn repo "keep.patch" "the base's own, edited\n"
                writeIn repo "src/a.hs" "module A where\n"
                _ <- commitIn repo "Follow up"
                report <-
                    assertRight
                        =<< runEff
                            ( runFilesIO $
                                runProcessIO $
                                    runGitProcess $
                                        scan
                                            ScanInput
                                                { root = repo
                                                , base = mainBase
                                                , terms = []
                                                , allow = []
                                                , scratch = scratchPatterns
                                                }
                            )
                report.scratchFiles @?= [ScratchFile {path = "msg2.txt", matchedBy = scratchPattern "msg*.txt"}]
                exitCode (scanExit report) @?= exitCode SubjectFailed
                assertPlainAscii $ renderScan report
                T.lines (renderScan report) !! 1 @?= "scratch msg2.txt  msg*.txt"
        , testCase "the attribution trailer, spelled independently in a commit body, is found by the built-in term" $ do
            report <- assertRight $ scanWith headBase (scanTerms [])
            report.commitsScanned @?= 2
            report.hits @?= [PrivateTermHit (InCommit $ InCommitData oldest 3) attributionTrailer]
        , testCase "the attribution line, spelled independently in a commit body, is found by the built-in term" $ do
            let body = "Add\n\n" <> T.replace "_" " " "Generated_with_Cl" <> "aude Code"
                world = fakeWorld {checkout = fmap (\held -> held {history = [Commit newest body]}) fakeWorld.checkout}
            report <-
                assertRight $
                    runScan world ScanInput {root, base = headBase, terms = scanTerms [], allow = [], scratch = []}
            report.hits @?= [PrivateTermHit (InCommit $ InCommitData newest 3) attributionLine]
        , testCase "with no base (a ref never fetched), every commit HEAD reaches is scanned" $ do
            terms <- unionTerms
            report <- assertRight $ scanWith headBase terms
            report.commitsScanned @?= 2
            length [() | PrivateTermHit (InCommit _) _ <- report.hits] @?= 2
        , testCase
            ( "the terms are every profile's, each spelling once, plus the two built into the tool; a profile"
                <> " with no [private] table adds none"
            )
            $ do
                terms <- unionTerms
                map renderTerm terms
                    @?= [renderTerm attributionTrailer, renderTerm attributionLine, "secret-host", "Private/", "other"]
        , testCase
            ( "a clean checkout with no merge base: no hit, exit 0; the verdict line is first and ASCII, its"
                <> " clause after the counts"
            )
            $ do
                let clean =
                        fakeWorld
                            { disk = Map.fromList [(root <> "/a.txt", "fine\n"), (root <> "/blob.bin", "\0binary")]
                            , checkout = fmap (\held -> held {history = [Commit newest "Clean"]}) fakeWorld.checkout
                            }
                report <-
                    assertRight $
                        runScan clean ScanInput {root, base = headBase, terms = scanTerms [], allow = [], scratch = []}
                report.hits @?= []
                exitCode (scanExit report) @?= exitCode Done
                -- origin/HEAD is not in the fake checkout, so the verdict names the missing merge base after
                -- the counts.
                T.takeWhile (/= '\n') (renderScan report)
                    @?= "OK: no private term in 1 file and 1 commit (1 binary file skipped)" <> noMergeBaseWithHead
        , testCase "a scan makes no GitHub call: the fake's GitHub log is empty, as scanRequests says" $ do
            terms <- unionTerms
            let (_, _, calls) =
                    runPureEff $
                        runFake fakeWorld $
                            runPullsFake $
                                runActivityFake $
                                    runFilesFake $
                                        runGitFake $
                                            scan ScanInput {root, base = mainBase, terms, allow = [], scratch = []}
            length (filter isGitHubCall calls) @?= scanRequests
        , testCase "a directory that is no checkout is a scan error the tool could not read; its exit is 6" $ do
            failure <-
                expectError $
                    runScan fakeWorld $
                        ScanInput {root = "/elsewhere", base = headBase, terms = [], allow = [], scratch = []}
            case failure of
                ScanGitFailed (GitExited exited) -> exited.read @?= ReadTracked
                other -> assertFailure $ "expected the tracked-files read to fail, got " <> show other
            exitCode (scanErrorExit failure) @?= exitCode Unreachable
        , testCase "the exits the reports of this file produce are exactly the help's list, both ways" $ do
            terms <- unionTerms
            withHits <- assertRight $ scanWith mainBase terms
            let bare = ScanInput {root, base = headBase, terms = [], allow = [], scratch = []}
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
        , testCase
            ( "on a scratch repository: a symbolic link's target is the link's one added line, and an entry naming"
                <> " the link allows the hit in it"
            )
            $ withScratchRepo
            $ \repo -> do
                -- git stores a symbolic link as its target text, so the commit that adds the link adds that
                -- text as the link's one line, and the scan reads the link's content from no file.
                createFileLink "Private/notes.txt" (repo </> "notes")
                sha <- commitIn repo "Add a link"
                let link = AllowEntry {term = private, paths = "notes" :| []}
                unallowed <- assertRight =<< scanAllowing repo [private] []
                unallowed.hits @?= [PrivateTermHit (InAddedLine $ InAddedLineData sha "notes" 1) private]
                (unallowed.filesScanned, unallowed.symlinksSkipped) @?= (1, 1)
                report <- assertRight =<< scanAllowing repo [private] [link]
                report.hits @?= []
                report.allowed @?= [AllowedHits {term = private, paths = "notes" :| [], hitsAllowed = 1}]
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
        , testCase "two tracked symbolic links and a submodule are skipped and counted by kind; the files are scanned" $
            withScratchRepo $ \repo -> do
                -- Two links and one submodule, so a count read under the other kind's name fails here.
                let sub = takeDirectory repo </> "sub"
                createDirectoryIfMissing True sub
                _ <- gitIn sub ["init", "-q", "-b", "main"]
                writeIn sub "s.txt" "in the submodule\n"
                _ <- commitIn sub "Sub first"
                writeIn repo "d/f.txt" "a file in a directory\n"
                createDirectoryLink "d" (repo </> "link")
                createFileLink "d/f.txt" (repo </> "link-to-file")
                _ <- gitIn repo ["-c", "protocol.file.allow=always", "submodule", "add", "-q", T.pack sub, "sub"]
                _ <- commitIn repo "Add two links and a submodule"
                report <- assertRight =<< scanReal repo []
                (report.filesScanned, report.binariesSkipped) @?= (3, 0)
                (report.symlinksSkipped, report.submodulesSkipped) @?= (2, 1)
                report.hits @?= []
                T.takeWhile (/= '\n') (renderScan report)
                    @?= "OK: no private term in 3 files and 1 commit (2 symbolic links, 1 submodule skipped)"
        , testCase
            ( "a term is allowed at its entry's path, in the file and in its added lines; at another path and"
                <> " in a message, a hit"
            )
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
        , testCase "with every hit in an allowed path the scan passes, and the report counts what the entry allowed" $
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
                        [ "OK: 2 private term hits, all allowed, in 2 files and 1 commit"
                        , "allowed pkg/a.cabal  maintainer@example.org  2 hits"
                        ]
        , testCase
            ( "an entry covers every term equal to its own up to letter case, no other term; a line counts once"
                <> " per spelling the scan runs with; a hit two entries allow counts for the first"
            )
            $ do
                -- The profile in use, d, lists both PRIVATE/ and Private/ (its second entry names Private/, and
                -- the parser accepts an entry only for a listed term), and the other profiles list Private/,
                -- so the scan runs with both spellings ('scanTerms'
                -- over every profile): each of a.txt's two lines holding the term gives two hits, four in
                -- all, and the first entry allows all four. The entries are the profile in use's, parsed
                -- from it.
                inUse <-
                    entry "d" $
                        T.unlines
                            [ "[private]"
                            , "terms = [\"PRIVATE/\", \"Private/\", \"secret-host\"]"
                            , "[[private.allow]]"
                            , "term = \"PRIVATE/\""
                            , "paths = [\"a.txt\"]"
                            , "[[private.allow]]"
                            , "term = \"Private/\""
                            , "paths = [\"a.txt\", \"blob.bin\"]"
                            , "[[private.allow]]"
                            , "term = \"secret-host\""
                            , "paths = [\"blob.bin\"]"
                            ]
                others <- unionEntries
                let allow = maybe [] (.allow) inUse.profile.private
                    input =
                        ScanInput {root, base = mainBase, terms = scanTerms $ others <> [inUse], allow, scratch = []}
                report <- assertRight $ runScan fakeWorld input
                report.hits
                    @?= [ PrivateTermHit (InFile $ InFileData "a.txt" 3) secretHost
                        , PrivateTermHit (InCommit $ InCommitData newest 3) secretHost
                        ]
                map (.hitsAllowed) report.allowed @?= [4, 0, 0]
                assertGolden "scan-allowed.json" report
        , testCase "an allow entry naming a path git does not track stops the scan, each such path named; exit 2" $ do
            -- a.txt and gone.txt are tracked (fakeWorld) but absent from the empty disk, and neither is
            -- in the stop: the stop reads git's tracked list, never the disk.
            let stale = AllowEntry {term = private, paths = "a.txt" :| ["nope.txt", "gone.txt"]}
                other = AllowEntry {term = secretHost, paths = "missing/b.txt" :| []}
                staleInput = ScanInput {root, base = mainBase, terms = [], allow = [stale, other], scratch = []}
            failure <- expectError $ runScan fakeWorld {disk = Map.empty} staleInput
            failure
                @?= AllowPathsNotFiles
                    ( AllowPathNotAFile {term = private, path = "nope.txt", kind = Nothing}
                        :| [AllowPathNotAFile {term = secretHost, path = "missing/b.txt", kind = Nothing}]
                    )
            exitCode (scanErrorExit failure) @?= exitCode UsageError
        , testCase
            ( "an entry at a/b.cabal allows nothing at a/b.cabal.bak, never a prefix; an entry naming the"
                <> " directory `a` stops the scan"
            )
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
                    -- git tracks no directory as such, so an entry naming one is untracked.
                    directory = AllowEntry {term = private, paths = "a" :| []}
                    inputWith allow = ScanInput {root, base = headBase, terms = [private], allow, scratch = []}
                report <- assertRight $ runScan world $ inputWith [allowEntry]
                report.hits @?= [PrivateTermHit (InFile $ InFileData "a/b.cabal.bak" 1) private]
                map (.hitsAllowed) report.allowed @?= [1]
                stopped <- expectError $ runScan world $ inputWith [directory]
                stopped @?= AllowPathsNotFiles (AllowPathNotAFile {term = private, path = "a", kind = Nothing} :| [])
        , testCase
            "an entry naming a submodule's path stops the scan as an untracked path does: the scan reads no file in it"
            $ do
                -- git tracks a submodule at its directory path (a gitlink entry, gitsubmodules(7)), and the
                -- scan reads no file in it, so an entry naming that path could allow nothing; the scan
                -- refuses it with the stop for a path that is not a tracked file it reads.
                let submodule = AllowEntry {term = private, paths = "vendor/lib" :| []}
                    gitlink = TrackedFile {path = "vendor/lib", kind = Submodule}
                    world =
                        fakeWorld
                            { checkout =
                                fmap (\held -> held {tracked = held.tracked <> [gitlink]}) fakeWorld.checkout
                            }
                    input = ScanInput {root, base = mainBase, terms = [], allow = [submodule], scratch = []}
                stopped <- expectError $ runScan world input
                stopped
                    @?= AllowPathsNotFiles
                        (AllowPathNotAFile {term = private, path = "vendor/lib", kind = Just Submodule} :| [])
        , testCase
            ( "an entry naming a tracked symbolic link allows the hit in the link's added line; the link's"
                <> " content on disk is skipped"
            )
            $ do
                -- A commit that adds a link puts the link's target in an added line under the link's path
                -- (git log -p prints the target as the link's one line), and the scan reports that hit.
                -- git tracks the link as the link itself, so its content on disk is skipped (counted, no
                -- file read there): the disk's text under the link gives no hit, with or without the entry.
                let link = AllowEntry {term = private, paths = "docs/latest" :| []}
                    linkEntry = TrackedFile {path = "docs/latest", kind = SymbolicLink}
                    target = AddedLine newest "docs/latest" 1 "../Private/notes"
                    world =
                        fakeWorld
                            { disk = Map.fromList [(root <> "/docs/latest", "Private/ on disk\n")]
                            , checkout =
                                fmap
                                    ( \held ->
                                        held
                                            { tracked = [linkEntry]
                                            , history = [Commit newest "Add a link"]
                                            , added = [target]
                                            }
                                    )
                                    fakeWorld.checkout
                            }
                    inputWith allow = ScanInput {root, base = headBase, terms = [private], allow, scratch = []}
                unallowed <- assertRight $ runScan world $ inputWith []
                unallowed.hits @?= [PrivateTermHit (InAddedLine $ InAddedLineData newest "docs/latest" 1) private]
                unallowed.symlinksSkipped @?= 1
                report <- assertRight $ runScan world $ inputWith [link]
                report.hits @?= []
                report.allowed @?= [AllowedHits {term = private, paths = "docs/latest" :| [], hitsAllowed = 1}]
                exitCode (scanExit report) @?= exitCode Done
        , testCase
            ( "every tracked kind through the scan as an allow path: an entry naming a regular file, an"
                <> " executable file or a symbolic link is allowed its hit there, and the other hits stay; one"
                <> " naming a submodule stops the scan"
            )
            $ do
                -- The closed sum TrackedKind by enumeration through the scan's path rule
                -- ('allowEntryMayName'): the fake tracks one path per kind, the term is on disk at the two
                -- files and in a line a commit added at the link, and an entry names each path in turn. The
                -- named path's hit is allowed and the other two stay, pinned by site, in the report's order
                -- (the files in git's order, then the added line).
                let pathOf = \case
                        RegularFile -> "pkg/a.cabal"
                        ExecutableFile -> "bin/run.sh"
                        SymbolicLink -> "docs/latest"
                        Submodule -> "vendor/lib"
                    hitAt = \case
                        RegularFile -> Just $ PrivateTermHit (InFile $ InFileData (pathOf RegularFile) 1) private
                        ExecutableFile -> Just $ PrivateTermHit (InFile $ InFileData (pathOf ExecutableFile) 1) private
                        SymbolicLink -> Just linkHit
                        Submodule -> Nothing
                    linkHit = PrivateTermHit (InAddedLine $ InAddedLineData newest (pathOf SymbolicLink) 1) private
                    everyKind = [minBound .. maxBound]
                    files = [RegularFile, ExecutableFile]
                    world =
                        fakeWorld
                            { disk = Map.fromList [(root <> "/" <> pathOf kind, "Private/\n") | kind <- files]
                            , checkout =
                                fmap
                                    ( \held ->
                                        held
                                            { tracked = [TrackedFile {path = pathOf kind, kind} | kind <- everyKind]
                                            , history = [Commit newest "Add the link"]
                                            , added = [AddedLine newest (pathOf SymbolicLink) 1 "../Private/notes"]
                                            }
                                    )
                                    fakeWorld.checkout
                            }
                    inputFor kind =
                        ScanInput
                            { root
                            , base = headBase
                            , terms = [private]
                            , allow = [AllowEntry {term = private, paths = pathOf kind :| []}]
                            , scratch = []
                            }
                    allowedAt kind outcome = do
                        report <- assertRight outcome
                        map (.hitsAllowed) report.allowed @?= [1]
                        report.hits @?= [hit | other <- everyKind, other /= kind, Just hit <- [hitAt other]]
                    stoppedAt kind outcome = do
                        stopped <- expectError outcome
                        stopped
                            @?= AllowPathsNotFiles
                                (AllowPathNotAFile {term = private, path = pathOf kind, kind = Just kind} :| [])
                for_ everyKind $ \kind ->
                    let outcome = runScan world $ inputFor kind
                     in case kind of
                            RegularFile -> allowedAt kind outcome
                            ExecutableFile -> allowedAt kind outcome
                            SymbolicLink -> allowedAt kind outcome
                            Submodule -> stoppedAt kind outcome
        , testCase "an untracked allow path stops the scan before any file read: an unreadable file is not reached" $ do
            let refusing path = if path == root <> "/a.txt" then Just NoPermission else Nothing
                unreadable = fakeWorld {readRefused = refusing}
                stale = AllowEntry {term = private, paths = "nope.txt" :| []}
            -- Without the entry the read is reached, and it is the error.
            unread <-
                expectError $ runScan unreadable ScanInput {root, base = mainBase, terms = [], allow = [], scratch = []}
            case unread of
                ScanFileUnreadable failure -> failure.problem @?= NoPermission
                other -> assertFailure $ "expected the file read to fail, got " <> show other
            exitCode (scanErrorExit unread) @?= exitCode Unreachable
            stopped <-
                expectError $
                    runScan unreadable ScanInput {root, base = mainBase, terms = [], allow = [stale], scratch = []}
            stopped @?= AllowPathsNotFiles (AllowPathNotAFile {term = private, path = "nope.txt", kind = Nothing} :| [])
        , testCase "a term and its word-end spelling differ: an entry allowing one leaves the other a hit" $ do
            let hostEnd = term "secret-host\\b"
                allowEntry = AllowEntry {term = hostEnd, paths = "a.txt" :| []}
                input =
                    ScanInput {root, base = mainBase, terms = [secretHost, hostEnd], allow = [allowEntry], scratch = []}
            report <- assertRight $ runScan fakeWorld input
            report.hits
                @?= [ PrivateTermHit (InFile $ InFileData "a.txt" 3) secretHost
                    , PrivateTermHit (InCommit $ InCommitData newest 3) secretHost
                    , PrivateTermHit (InCommit $ InCommitData newest 3) hostEnd
                    ]
            report.allowed @?= [AllowedHits {term = hostEnd, paths = "a.txt" :| [], hitsAllowed = 1}]
        , testCase
            ( "an entry naming a term built into the tool allows nothing, in the tool's spelling or in upper"
                <> " case, for both such terms; the verdict line names no allowed count when it is 0"
            )
            $ do
                -- parseProfile refuses such an entry; one built by hand reaches the scan, which allows
                -- nothing under it. The scan runs with the built-in term and, in the upper-case half, the
                -- entry's spelling too, so a line holding the term gives one hit per spelling.
                map fst heldTexts @?= heldTerms
                for_ heldTexts $ \(heldTerm, text) -> do
                    let upper = term $ T.toUpper $ renderTerm heldTerm
                        spellings = [(heldTerm, "1 private term hit"), (upper, "2 private term hits")]
                    for_ spellings $ \(spelled, counted) -> do
                        let heldEntry = AllowEntry {term = spelled, paths = "a.txt" :| []}
                            world =
                                fakeWorld
                                    { disk = Map.fromList [(root <> "/a.txt", TE.encodeUtf8 $ text <> "\n")]
                                    , checkout =
                                        fmap (\held -> held {history = [Commit newest "Clean"]}) fakeWorld.checkout
                                    }
                            terms = nub $ scanTerms [] <> [spelled]
                            input = ScanInput {root, base = headBase, terms, allow = [heldEntry], scratch = []}
                            found = nub [heldTerm, spelled]
                        report <- assertRight $ runScan world input
                        report.hits @?= [PrivateTermHit (InFile $ InFileData "a.txt" 1) hitTerm | hitTerm <- found]
                        report.allowed @?= [AllowedHits {term = spelled, paths = "a.txt" :| [], hitsAllowed = 0}]
                        exitCode (scanExit report) @?= exitCode SubjectFailed
                        T.takeWhile (/= '\n') (renderScan report)
                            @?= "FAIL: " <> counted <> " in 1 file and 1 commit" <> noMergeBaseWithHead
        , testCase
            ( "an added line whose file git quoted in the +++ header stays a hit, even under an entry naming"
                <> " the quoted text; a hit in the tracked file whose name is that quoted text is allowed"
            )
            $ do
                -- git prints the +++ header of the file tab<TAB>here.txt as "tab\there.txt", quotes and all.
                -- A tracked file named with those very characters is another file: its entry allows the hit
                -- in that file on disk, never the added lines of tab<TAB>here.txt. Every added line under a
                -- quoted header stays a hit, whatever path an entry names: the parser keeps git's quoted
                -- spelling (the TODO in "AgentSessionTools.Git.Internal.Output").
                let quoted = "\"tab\\there.txt\""
                    allowEntry = AllowEntry {term = private, paths = quoted :| []}
                    line = AddedLine {commit = newest, file = quoted, lineNumber = 1, text = "Private/ x"}
                    world =
                        fakeWorld
                            { disk = Map.fromList [(root <> "/" <> quoted, "Private/ on disk\n")]
                            , checkout =
                                fmap
                                    ( \held ->
                                        held
                                            { tracked = [TrackedFile {path = quoted, kind = RegularFile}]
                                            , history = [Commit newest "Add a line"]
                                            , added = [line]
                                            }
                                    )
                                    fakeWorld.checkout
                            }
                    input = ScanInput {root, base = headBase, terms = [private], allow = [allowEntry], scratch = []}
                report <- assertRight $ runScan world input
                report.hits @?= [PrivateTermHit (InAddedLine $ InAddedLineData newest quoted 1) private]
                map (.hitsAllowed) report.allowed @?= [1]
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
    mainBase = Just $ branch "main"
    -- No base branch: the merge base is sought with origin/HEAD, which the fake checkout lacks.
    headBase = Nothing
    -- A branch the fake checkout has no merge base with.
    developBase = Just $ branch "develop"
    -- The verdict's clause after the counts when the ref gives no merge base.
    noMergeBaseWith ref =
        "; no merge base with " <> ref <> " here, so the commits HEAD reaches in this clone were scanned"
    noMergeBaseWithHead = noMergeBaseWith "origin/HEAD"
    -- The clause's tail when the scratch check ran (the profile in use has scratch patterns).
    everyFileCounted = " and every file of HEAD counted as added"
    -- The text's last line, or none for an empty text.
    lastLine = take 1 . reverse . T.lines
    -- Run a printed next line through sh -c as it is printed, with the suite's isolation settings
    -- ('isolationSettings', the list gitIn passes as -c) in the environment, as git's command-line
    -- configuration (GIT_CONFIG_COUNT, git-config(1)), for a hooks directory and an empty excludes file made
    -- for the run. The case fails on a nonzero exit.
    runPrinted line = withSystemTempDirectory "no-hooks" $ \hooks -> do
        let settings = isolationSettings hooks
            numbered = zip [0 :: Int ..] settings
            isolated =
                EnvironmentEdit
                    { removed = []
                    , set =
                        ("GIT_CONFIG_COUNT", showText $ length settings)
                            : concat
                                [ [("GIT_CONFIG_KEY_" <> showText n, key), ("GIT_CONFIG_VALUE_" <> showText n, value)]
                                | (n, (key, value)) <- numbered
                                ]
                    }
        T.writeFile (hooks </> excludesFileName) ""
        finished <- runEff $ runProcessIO $ runProgramIn isolated Argv {program = "sh", arguments = ["-c", line]}
        case finished of
            Right ran | ExitedZero <- ran.exit -> pure ()
            other -> assertFailure $ "the printed line " <> show line <> " did not exit 0: " <> show other
    scanWith base terms = runScan fakeWorld ScanInput {root, base, terms, allow = [], scratch = []}
    unionTerms = scanTerms <$> unionEntries
    -- Three parsed profiles: two listing terms, one spelling shared, and one with no [private] table.
    unionEntries = do
        first' <- entry "a" "[private]\nterms = [\"secret-host\", \"Private/\"]\n"
        second <- entry "b" "[private]\nterms = [\"Private/\", \"other\"]\n"
        third <- entry "c" ""
        pure [first', second, third]
    entry name privateTable =
        ProfileEntry (ProfileName name)
            <$> assertRight (parseProfile $ "[repository]\norigin = \"example-org/example-repo\"\n" <> privateTable)
    secretHost = term "secret-host"
    private = term "Private/"
    maintainer = term "maintainer@example.org"
    -- The trailer's key spelled so the tree's own scan cannot match it.
    trailerKey = T.replace "_" "-" "Co_Authored_By:"
    -- Each term built into the tool with a line holding it, spelled so the
    -- tree's own scan cannot match either.
    heldTexts =
        [ (attributionTrailer, trailerKey <> " Someone")
        , (attributionLine, T.replace "_" " " "Generated_with_Cl" <> "aude here")
        ]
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
    scratchPatterns = [scratchPattern "msg*.txt", scratchPattern "*.patch"]
    -- The fake checkout whose branch adds src/new.hs and msg2.txt against main's merge base.
    scratchWorld =
        fakeWorld
            { checkout =
                fmap
                    (\held -> held {addedFiles = Map.fromList [(Just oldest, ["src/new.hs", "msg2.txt"])]})
                    fakeWorld.checkout
            }
    -- The scan's error, or the test fails on a report.
    expectError = either pure (\report -> assertFailure $ "expected an error, got " <> show report)
    scanReal repo terms = scanAllowing repo terms []
    scanAllowing repo terms allow =
        runEff $
            runFilesIO $
                runProcessIO $
                    runGitProcess $
                        scan ScanInput {root = repo, base = mainBase, terms, allow, scratch = []}


-- | A term from its spelling: it matches in any letter case, and a
-- trailing @\\b@ makes it match only at a word end
-- ("AgentSessionTools.Private").
term :: T.Text -> Term
term = either (error . T.unpack) id . parseTerm
