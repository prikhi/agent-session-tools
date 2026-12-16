{- | The real git interpreter on a scratch repository: every read of the
effect, the status rows and the commit records parsed from git's own
output, the no-base path when the base ref was never fetched, and a
folder that is no repository.
-}
module AgentSessionTools.GitTest
    ( tests
    ) where

import Data.List (sortOn)
import Effectful (runEff)
import System.FilePath (takeDirectory, (</>))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertPlainAscii, assertRight)
import AgentSessionTools.Build (fullSha)
import AgentSessionTools.Git
    ( BaseRef (..)
    , Commit (..)
    , GitFailure (..)
    , GitRead (..)
    , Standing (..)
    , StatusCode (..)
    , StatusRow (..)
    , branchStanding
    , commitsSince
    , defaultBaseRef
    , describeGitFailure
    , headSha
    , mergeBase
    , originUrl
    , parseCommits
    , parseStatusRows
    , repoRoot
    , runGitProcess
    , statusCode
    , statusRows
    , trackedFiles
    )
import AgentSessionTools.GitHub.Types (Branch (..), NonZeroExit (unNonZeroExit), Sha (..), mkNonZeroExit)
import AgentSessionTools.Process (ProcessFailure (..), runProcessIO)
import AgentSessionTools.Scratch (commitIn, gitIn, withScratchRepo, writeIn)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Git"
        [ testCase "the root from a folder inside the checkout, the origin URL as spelled, and HEAD" $
            withScratchRepo $ \repo -> do
                writeIn repo "sub/deep.txt" "deep\n"
                first <- commitIn repo "Add a nested file"
                root <- assertRight =<< run (repoRoot $ repo </> "sub")
                root @?= repo
                origin <- assertRight =<< run (originUrl repo)
                assertContains "origin.git" origin
                sha <- assertRight =<< run (headSha repo)
                sha @?= first
        , testCase "a branch's standing: pushed at the commit, pushed elsewhere after a commit, never pushed" $
            withScratchRepo $ \repo -> do
                pushed <- assertRight =<< run (headSha repo)
                run (branchStanding repo (Branch "main") pushed) >>= (@?= Right PushedAtCommit)
                writeIn repo "more.txt" "more\n"
                later <- commitIn repo "Add more"
                run (branchStanding repo (Branch "main") later) >>= (@?= Right (PushedElsewhere pushed))
                run (branchStanding repo (Branch "topic") later) >>= (@?= Right NotPushed)
        , testCase "the status rows: a modified file, a staged rename with its old path, an untracked file; else none" $
            withScratchRepo $ \repo -> do
                run (statusRows repo) >>= (@?= Right [])
                writeIn repo "c.txt" "c\n"
                _ <- commitIn repo "Add c"
                writeIn repo "README.md" "Changed.\n"
                _ <- gitIn repo ["mv", "c.txt", "d.txt"]
                writeIn repo "new.txt" "new\n"
                rows <- assertRight =<< run (statusRows repo)
                sortOn (.path) rows
                    @?= [ StatusRow {index = Unmodified, workTree = Modified, path = "README.md", renamedFrom = Nothing}
                        , StatusRow {index = Renamed, workTree = Unmodified, path = "d.txt", renamedFrom = Just "c.txt"}
                        , StatusRow {index = Untracked, workTree = Untracked, path = "new.txt", renamedFrom = Nothing}
                        ]
        , testCase "the tracked files, relative to the root, in git's order; an untracked file is not among them" $
            withScratchRepo $ \repo -> do
                writeIn repo "src/a.hs" "a\n"
                _ <- commitIn repo "Add a"
                writeIn repo "untracked.txt" "x\n"
                run (trackedFiles repo) >>= (@?= Right ["README.md", "src/a.hs"])
        , testCase "the merge base with origin/main; none with a ref never fetched (origin/HEAD here) or not there" $
            withScratchRepo $ \repo -> do
                pushed <- assertRight =<< run (headSha repo)
                writeIn repo "x.txt" "x\n"
                _ <- commitIn repo "Add x"
                run (mergeBase repo $ defaultBaseRef $ Just $ Branch "main") >>= (@?= Right (Just pushed))
                run (mergeBase repo $ defaultBaseRef Nothing) >>= (@?= Right Nothing)
                run (mergeBase repo $ BaseRef "origin/nothing") >>= (@?= Right Nothing)
        , testCase "the commits since the base, newest first, subject and body kept; with no base, every commit" $
            withScratchRepo $ \repo -> do
                base <- assertRight =<< run (headSha repo)
                writeIn repo "x.txt" "x\n"
                second <- commitIn repo "Add x\n\nWith a body line."
                writeIn repo "y.txt" "y\n"
                third <- commitIn repo "Add y"
                run (commitsSince repo $ Just base)
                    >>= (@?= Right [Commit third "Add y", Commit second "Add x\n\nWith a body line."])
                everything <- assertRight =<< run (commitsSince repo Nothing)
                map (.sha) everything @?= [third, second, base]
                map (.message) (drop 2 everything) @?= ["First commit"]
        , testCase "a folder that is no repository fails with git's exit 128 on the root read" $
            withScratchRepo $ \repo ->
                run (repoRoot $ takeDirectory repo) >>= \case
                    Left (GitExited ReadRoot code line) -> do
                        code.unNonZeroExit @?= 128
                        assertContains "not a git repository" line
                    other -> assertFailure $ "expected exit 128, got " <> show other
        , testCase "the status letters are git's; another is refused by name; a rename entry carries its old path" $ do
            mapM_
                (\(c, code) -> statusCode c @?= Right code)
                [ (' ', Unmodified)
                , ('M', Modified)
                , ('T', TypeChanged)
                , ('A', Added)
                , ('D', Deleted)
                , ('R', Renamed)
                , ('C', Copied)
                , ('U', Unmerged)
                , ('?', Untracked)
                , ('!', Ignored)
                ]
            statusCode 'X' @?= Left "not a status letter: X"
            parseStatusRows " M a.txt\0R  new.txt\0old.txt\0?? b\0"
                @?= Right
                    [ StatusRow Unmodified Modified "a.txt" Nothing
                    , StatusRow Renamed Unmodified "new.txt" (Just "old.txt")
                    , StatusRow Untracked Untracked "b" Nothing
                    ]
            parseStatusRows "R  new.txt\0" @?= Left "a rename of new.txt names no old path"
            parseStatusRows "garbage" @?= Left "not a status entry: garbage"
        , testCase "a commit record is the id, a newline and the message; a bad id is refused" $ do
            let sha = fullSha "abc"
            parseCommits (sha.unSha <> "\nSubject\n\nBody\n\0") @?= Right [Commit sha "Subject\n\nBody"]
            parseCommits "" @?= Right []
            case parseCommits "nope\nSubject\0" of
                Left why -> assertContains "not a full commit id" why
                Right got -> assertFailure $ "expected a refusal, got " <> show got
        , testCase "each failure's line is ASCII and names what git was doing" $
            mapM_
                ( \failure -> do
                    let line = describeGitFailure failure
                    assertPlainAscii line
                    assertContains "git" line
                )
                [ GitUnavailable (ProgramMissing "git")
                , GitExited ReadOrigin (either (error . T.unpack) id $ mkNonZeroExit 128) "fatal: no such remote"
                , GitOutputUnexpected ReadCommits "nope"
                ]
        ]
  where
    run = runEff . runProcessIO . runGitProcess
