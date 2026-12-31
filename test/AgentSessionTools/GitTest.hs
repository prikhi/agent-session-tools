{- | The real git interpreter on a scratch repository: every read of the
effect, the status rows, the index entries, the commit records, the
added lines and the added files parsed from git's own output. The added-lines read passes
its own @-c@ value for three keys, and one case per key sets the
opposite value in the scratch checkout to show that the read's value
wins: with core.quotePath on in the checkout, a non-ASCII path is
spelled as 'trackedFiles' spells it, and so is a path with a space,
once the read drops the tab git appends to its @+++@ header; a line
after an empty context line is read
at its line with diff.suppressBlankEmpty on; and the root commit's lines
are read with log.showRoot off. A path git quotes even with
core.quotePath off (a tab in the name) keeps its quotes and escapes, and
'quotedByGit' is True for it; its accented letter prints raw inside the
quotes, which only the read's own core.quotePath off does. Also covered:
the read with no base when the base ref was never fetched, a file named
@HEAD@ at the root, beside which the added files, the commits and the
added lines are read because each of those reads ends its arguments with
@--@, every read, and every write that answers as a read, by
enumeration of 'GitRead' under the repository's own config
('readyForTheTool', so the machine's hooks reach no write) answering
without a failure beside files named @HEAD@, @MERGE_HEAD@,
@CHERRY_PICK_HEAD@, @origin/main@ (the base ref) and the base's sha, a
directory that is no repository, every failure through its one line,
the staged index letters by enumeration of 'StatusLetter', the scratch
helpers' own ignore file (their @core.excludesFile@, which keeps the
machine's ignore file out of their calls), and a worktree of the tool's
own (its add, its reset, its clean, and its add again after its
directory was removed by hand, under the repository's own config as the
commit cases run). The
reads and the writes of a commit of chosen
paths: the prefix; each untracked file a row; a staged rename one row
over @status.renames=false@; a merge in progress, and a cherry-pick; a
first commit's paths; the named paths that differ from @HEAD@ (not a
change put back, not a new file staged then deleted, not a submodule
dirty inside alone, both halves of a rename; nothing on an unborn
branch); the stage and the commit leaving a staged path the commit does
not name staged; a file named @*.txt@ taken as itself; both halves of a
rename listed; a failing pre-commit hook's decline, and git's own reason
on stdout when it finds nothing to commit; a pre-commit hook that
changes a named file and stages it, the commit holding the hook's
change and the index the content from before it; a new path where a
tracked file or tracked files were, its stage taking them out and its
commit holding their removal; a submodule set @ignore = all@ seen by
the status read, the read of the paths that differ from @HEAD@ and the
read-back. Each of
these runs in a repository whose own config sets what the tool's calls
read ('readyForTheTool'), the unborn branch's apart: it runs no write
and reads no ignore file.
-}
module AgentSessionTools.GitTest
    ( tests
    ) where

import Data.Foldable (for_)
import Data.Functor (void)
import Data.List (sort, sortOn)
import Data.List.NonEmpty (NonEmpty (..))
import Data.Maybe (fromMaybe, listToMaybe)
import Data.Text (Text)
import Effectful (Eff, IOE, runEff, runPureEff)
import Effectful.Dispatch.Dynamic (interpret_)
import Effectful.State.Static.Local (State, modify, runState)
import System.Directory
    ( canonicalizePath
    , createDirectory
    , createFileLink
    , doesDirectoryExist
    , doesFileExist
    , getPermissions
    , removeDirectory
    , removeDirectoryRecursive
    , removeFile
    , setOwnerExecutable
    , setPermissions
    , withCurrentDirectory
    )
import System.FilePath (takeDirectory, takeFileName, (</>))
import System.IO.Temp (withSystemTempDirectory)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, assertFailure, testCase, (@?=))

import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertLeft, assertPlainAscii, assertRight)
import AgentSessionTools.Build (branch, fullSha, repository)
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Git
    ( AddedLine (..)
    , BaseRef (..)
    , Commit (..)
    , Git
    , GitDeclinedData (..)
    , GitExitedData (..)
    , GitFailure (..)
    , GitOutputUnexpectedData (..)
    , GitRead (..)
    , GitWriteExit (..)
    , Hunk (..)
    , HunkLine (..)
    , InProgress (..)
    , RangeCommit (..)
    , RemoteStanding (..)
    , StatusLetter (..)
    , StatusRow (..)
    , TrackedFile (..)
    , TrackedKind (..)
    , Worktree (..)
    , addedFilesSince
    , addedLinesSince
    , branchStanding
    , changedFromHead
    , changedNames
    , checkoutRoot
    , cleanUntracked
    , commitOnly
    , commitsBeyond
    , commitsSince
    , currentBranch
    , defaultBaseRef
    , describeGitFailure
    , diffHunks
    , directoryPrefix
    , fetchBranches
    , fileAt
    , gitFailureExit
    , headSha
    , isAncestor
    , isStagedLetter
    , isUnmerged
    , mergeBase
    , mergeBaseOf
    , mergeRemote
    , messageOfCommit
    , originUrl
    , parseAddedLines
    , parseCommits
    , parseHunks
    , parseNulPaths
    , parseRangeCommits
    , parseStatusRows
    , parseTrackedFiles
    , parseTrackedKind
    , parseWorktrees
    , partialCommitBlock
    , pathsOfCommit
    , quotedByGit
    , rangeCommits
    , remoteTip
    , resetHard
    , runGitProcess
    , stagePaths
    , statusLetter
    , statusLetterChar
    , statusRows
    , statusRowsEachFile
    , subjectsBeyond
    , trackedFiles
    , withoutUserInfo
    , worktreeAddDetached
    , worktrees
    )
import AgentSessionTools.Git.Push
    ( GitPush
    , GitPushFailure
    , PushAnswer (..)
    , PushDeclinedData (..)
    , pushBranch
    , runGitPushFor
    , runGitPushProcess
    )
import AgentSessionTools.Git.Worktree
    ( GitWorktree
    , GitWorktreeFailure (..)
    , PullFetchRefs (..)
    , Revision (..)
    , WorktreeExitedData (..)
    , WorktreeList (..)
    , WorktreeLock (..)
    , WorktreeRead (..)
    , WorktreeUnexpectedData (..)
    , aheadCommits
    , deleteBranch
    , describeGitWorktreeFailure
    , fastForwardBranch
    , fetchPullRefs
    , gitWorktreeFailureExit
    , gitlinkPaths
    , listWorktrees
    , moveBranchRef
    , pullFetchRefspecs
    , removeWorktree
    , revisionCommit
    , runGitWorktreeProcess
    , statusWithIgnored
    , switchToBranch
    , switchToNewBranch
    )
import AgentSessionTools.GitHub.Types (NonZeroExit (unNonZeroExit), PullNumber (..), Sha (..), parseNonZeroExit)
import AgentSessionTools.GitHub.Write (WriteMode (..))
import AgentSessionTools.Process
    ( Argv (..)
    , EnvironmentEdit (..)
    , Finished (..)
    , Process (..)
    , ProcessFailure (..)
    , ProgramExit (..)
    , ProgramNotStartedData (..)
    , runProcessIO
    , runProgram
    )
import AgentSessionTools.Profile (originRepository)
import AgentSessionTools.Scratch (commitIn, excludesFileName, gitIn, withScratchRepo, writeIn)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Git"
        [ testCase "the root from a directory inside the checkout, the origin URL as spelled, and HEAD" $
            withScratchRepo $ \repo -> do
                writeIn repo "sub/deep.txt" "deep\n"
                first' <- commitIn repo "Add a nested file"
                root <- assertRight =<< run (checkoutRoot $ repo </> "sub")
                root @?= repo
                origin <- assertRight =<< run (originUrl repo)
                assertContains "origin.git" origin
                sha <- assertRight =<< run (headSha repo)
                sha @?= first'
        , testCase
            "an origin URL with a userinfo part (a CI runner's token spelling) is read without it, and still names the repository"
            $ withScratchRepo
            $ \repo -> do
                _ <-
                    gitIn repo ["remote", "set-url", "origin", "https://x-access-token:TOKEN123@github.com/example-org/example-repo.git"]
                origin <- assertRight =<< run (originUrl repo)
                origin @?= "https://github.com/example-org/example-repo.git"
                originRepository origin @?= Just repository
        , testCase "the userinfo rule, purely: http(s) loses it; an ssh URL's user and an scp-like spelling stay" $ do
            withoutUserInfo "https://x-access-token:TOKEN@github.com/o/r.git" @?= "https://github.com/o/r.git"
            withoutUserInfo "https://TOKEN@github.com/o/r" @?= "https://github.com/o/r"
            withoutUserInfo "https://github.com/o/r.git" @?= "https://github.com/o/r.git"
            withoutUserInfo "ssh://git@github.com/o/r.git" @?= "ssh://git@github.com/o/r.git"
            withoutUserInfo "git@github.com:o/r.git" @?= "git@github.com:o/r.git"
        , testCase "the current branch: main on the checkout; nothing once HEAD is detached at its commit" $
            withScratchRepo $ \checkout -> do
                run (currentBranch checkout) >>= (@?= Right (Just $ branch "main"))
                _ <- gitIn checkout ["checkout", "-q", "--detach"]
                run (currentBranch checkout) >>= (@?= Right Nothing)
                run (headSha checkout) >>= either (assertFailure . show) (const $ pure ())
        , testCase "a branch's standing: pushed at the commit, pushed elsewhere after a commit, never pushed" $
            withScratchRepo $ \repo -> do
                pushed <- assertRight =<< run (headSha repo)
                run (branchStanding repo (branch "main") pushed) >>= (@?= Right PushedAtCommit)
                writeIn repo "more.txt" "more\n"
                later <- commitIn repo "Add more"
                run (branchStanding repo (branch "main") later) >>= (@?= Right (PushedElsewhere pushed))
                run (branchStanding repo (branch "topic") later) >>= (@?= Right NotPushed)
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
        , testCase
            "the tracked entries, relative to the root, in git's order, each with its kind; an untracked file is not among them"
            $ withScratchRepo
            $ \repo -> do
                writeIn repo "src/a.hs" "a\n"
                writeIn repo "run.sh" "#!/bin/sh\n"
                getPermissions (repo </> "run.sh") >>= setPermissions (repo </> "run.sh") . setOwnerExecutable True
                createFileLink "README.md" (repo </> "link")
                _ <- commitIn repo "Add a file, a script and a link"
                writeIn repo "untracked.txt" "x\n"
                run (trackedFiles repo)
                    >>= ( @?=
                            Right
                                [ TrackedFile "README.md" RegularFile
                                , TrackedFile "link" SymbolicLink
                                , TrackedFile "run.sh" ExecutableFile
                                , TrackedFile "src/a.hs" RegularFile
                                ]
                        )
        , testCase
            "an index entry is the mode, the object, the stage, a tab and the path; a mode git does not document is refused"
            $ do
                parseTrackedFiles
                    ( "100644 4c7442bcf5acd0f1e2a95fe4f12b12c6b779b585 0\ta.txt\0\&"
                        <> "120000 c59d9b6344f1af00e504ba698129f07a34bbed8d 0\tlink\0"
                    )
                    @?= Right [TrackedFile "a.txt" RegularFile, TrackedFile "link" SymbolicLink]
                parseTrackedFiles "160000 8fb031322ca2b90b2c9e17e2e1315829318d824b 0\tsub\0"
                    @?= Right [TrackedFile "sub" Submodule]
                parseTrackedKind "100755" @?= Right ExecutableFile
                parseTrackedKind "040000" @?= Left "not an index mode: 040000"
                parseTrackedFiles "garbage" @?= Left "not an index entry: garbage"
        , testCase "the merge base with origin/main; none with a ref never fetched (origin/HEAD here) or not there" $
            withScratchRepo $ \repo -> do
                pushed <- assertRight =<< run (headSha repo)
                writeIn repo "x.txt" "x\n"
                _ <- commitIn repo "Add x"
                run (mergeBase repo $ defaultBaseRef $ Just $ branch "main") >>= (@?= Right (Just pushed))
                run (mergeBase repo $ defaultBaseRef Nothing) >>= (@?= Right Nothing)
                run (mergeBase repo $ BaseRef "origin/nothing") >>= (@?= Right Nothing)
        , testCase
            ( "the files the branch adds since the base: a renamed-in name counts, the base's own file does not"
                <> " count, even edited, nor one added and removed in the range; a tab and a non-ASCII name kept raw"
            )
            $ withScratchRepo
            $ \repo -> do
                writeIn repo "old.txt" "renamed later\n"
                writeIn repo "keep.patch" "the base's own\n"
                _ <- commitIn repo "Add the base's files"
                base <- assertRight =<< run (headSha repo)
                writeIn repo "msg2.txt" "a draft\n"
                writeIn repo "docs/tab\tq.patch" "q\n"
                writeIn repo "caf\x00e9.diff" "u\n"
                writeIn repo "keep.patch" "the base's own, edited\n"
                _ <- gitIn repo ["mv", "old.txt", "renamed.patch"]
                _ <- commitIn repo "Add the branch's files"
                writeIn repo "temp.patch" "t\n"
                _ <- commitIn repo "Add a temporary file"
                _ <- gitIn repo ["rm", "-q", "temp.patch"]
                _ <- commitIn repo "Remove it"
                added <- assertRight =<< run (addedFilesSince repo $ Just base)
                sort added @?= sort ["msg2.txt", "docs/tab\tq.patch", "caf\x00e9.diff", "renamed.patch"]
        , testCase "a submodule the branch adds is listed under its path even with diff.ignoreSubmodules all" $
            withScratchRepo $ \repo -> do
                base <- assertRight =<< run (headSha repo)
                -- A gitlink entry needs no network: the index records a commit id at the path.
                _ <- gitIn repo ["update-index", "--add", "--cacheinfo", "160000," <> base.unSha <> ",sub.patch"]
                _ <- gitIn repo ["commit", "-q", "-m", "Add a submodule"]
                _ <- gitIn repo ["config", "diff.ignoreSubmodules", "all"]
                added <- assertRight =<< run (addedFilesSince repo $ Just base)
                assertEqual "the gitlink is one of the paths the branch adds" ["sub.patch"] added
        , testCase
            ( "a file named HEAD at the root: the files the branch adds list it, and with no base"
                <> " the commits and the added lines are read"
            )
            $ withScratchRepo
            $ \repo -> do
                -- gitcli(7): an argument git can read as a revision or as a path is ambiguous until a --
                -- separates the two, and git exits 128 on it, the file tracked or not; git log and git diff
                -- take paths after their revisions, so these three reads end with one. The log reads are
                -- checked with no base alone: with one they name the range <base>..HEAD, which git never
                -- reads as a path (a spike, git 2.56.1, beside a file of that name).
                base <- assertRight =<< run (headSha repo)
                writeIn repo "HEAD" "a file named like the revision\n"
                headFileCommit <- commitIn repo "Add a file named HEAD"
                files <- assertRight =<< run (addedFilesSince repo $ Just base)
                assertEqual "the diff from the base lists the file named HEAD" ["HEAD"] files
                commits <- assertRight =<< run (commitsSince repo Nothing)
                assertEqual "with no base, every commit HEAD reaches is read" [headFileCommit, base] (map (.sha) commits)
                everything <- assertRight =<< run (addedLinesSince repo Nothing)
                assertEqual
                    "with no base, the line the HEAD file adds is read"
                    [AddedLine headFileCommit "HEAD" 1 "a file named like the revision"]
                    (filter ((== headFileCommit) . (.commit)) everything)
        , testCase
            ( "every read, and every write that answers as a read, by enumeration of GitRead, answers without a"
                <> " failure in a checkout that tracks files named HEAD, MERGE_HEAD, CHERRY_PICK_HEAD, origin/main"
                <> " (the base ref) and the base's sha, under the repository's own config"
            )
            $ withScratchRepo
            $ \repo -> do
                -- The check for the class of a revision argument with no --: a read added with a GitRead
                -- constructor of its own joins the match in readsOf, which -Wall keeps total, and meets
                -- these files; a read that reuses a constructor, or names another revision, does not. The
                -- writes among them (the worktree's add, reset and clean) run under the repository's
                -- own config, so the machine's hooks reach none; the hooks path read back is the receipt.
                hooks <- readyForTheTool repo
                named <- T.strip <$> gitIn repo ["config", "--local", "--get", "core.hooksPath"]
                assertEqual "the writes run under the repository's own empty hooks dir" (T.pack hooks) named
                base <- assertRight =<< run (headSha repo)
                writeIn repo "HEAD" "a file named like the revision\n"
                writeIn repo "MERGE_HEAD" "a file named like the merge's ref\n"
                writeIn repo "CHERRY_PICK_HEAD" "a file named like the cherry-pick's ref\n"
                writeIn repo "origin/main" "a file named like the base ref\n"
                writeIn repo (T.unpack base.unSha) "a file named like the base's sha\n"
                _ <- commitIn repo "Add files named like HEAD, the refs in progress, the base ref and the base"
                found <- run (mergeBase repo $ defaultBaseRef $ Just $ branch "main")
                assertEqual "the base ref origin/main is there beside the file of its name" (Right (Just base)) found
                mapM_ (answersOn repo base) [minBound .. maxBound]
        , testCase
            ( "a worktree of the tool's own: added detached at a commit, its own root read is its path; a tracked"
                <> " file edited there is reset, an untracked file cleaned, an ignored file kept; a second add at a"
                <> " path still there is refused with git's fatal: line naming the path; its directory removed by"
                <> " hand stays listed, and the add at the path succeeds again under --force, git then listing it"
                <> " once"
            )
            $ withScratchRepo
            $ \repo -> do
                writeIn repo ".gitignore" "build/\n"
                base <- commitIn repo "Ignore the build directory"
                _ <- readyForTheTool repo
                let worktree = takeDirectory repo </> "worktree"
                assertRight =<< run (worktreeAddDetached repo worktree base)
                ownRoot <- assertRight =<< run (checkoutRoot worktree)
                physical <- canonicalizePath worktree
                assertEqual "the worktree's own root read names the worktree, not the checkout" physical ownRoot
                readFile (worktree </> "README.md") >>= (@?= "A scratch repository.\n")
                writeIn worktree "README.md" "edited in the worktree\n"
                writeIn worktree "note.txt" "untracked\n"
                writeIn worktree "build/out" "ignored\n"
                assertRight =<< run (resetHard worktree base)
                readFile (worktree </> "README.md") >>= (@?= "A scratch repository.\n")
                assertRight =<< run (cleanUntracked worktree)
                doesFileExist (worktree </> "note.txt") >>= (@?= False)
                doesFileExist (worktree </> "build/out") >>= (@?= True)
                readFile (repo </> "README.md") >>= (@?= "A scratch repository.\n")
                again <- assertLeft =<< run (worktreeAddDetached repo worktree base)
                case again of
                    GitExited exited -> do
                        assertContains "fatal:" exited.line
                        assertContains (T.pack worktree) exited.line
                    other -> assertFailure $ "expected git's own refusal line for the path, got " <> show other
                -- Git keeps the removed worktree registered, marked prunable (which the tool's own list leaves
                -- out, so git's porcelain is the receipt); the add under --force takes the path again with no
                -- prune, and git then lists the one entry.
                removeDirectoryRecursive worktree
                listedStill <- gitIn repo ["worktree", "list", "--porcelain"]
                assertContains ("worktree " <> T.pack physical) listedStill
                assertContains "prunable" listedStill
                assertRight =<< run (worktreeAddDetached repo worktree base)
                assertEqual "the add again makes the worktree afresh at the registered path" (Right physical)
                    =<< run (checkoutRoot worktree)
                listedAfter <- gitIn repo ["worktree", "list", "--porcelain"]
                assertEqual "git lists the path once after the forced add" 1 $
                    length $
                        filter (== "worktree " <> T.pack physical) $
                            T.lines listedAfter
        , testCase "the scratch helpers point core.excludesFile at their own empty file, never the machine's" $
            withScratchRepo $ \repo -> do
                named <- T.strip <$> gitIn repo ["config", "--get", "core.excludesFile"]
                assertEqual "the ignore file is the helper's empty one" excludesFileName (takeFileName $ T.unpack named)
        , testCase "with no base, the files the branch adds are every file HEAD's tree holds, one in a directory too" $
            withScratchRepo $ \repo -> do
                writeIn repo "src/a.hs" "module A where\n"
                _ <- commitIn repo "Add a"
                added <- assertRight =<< run (addedFilesSince repo Nothing)
                sort added @?= ["README.md", "src/a.hs"]
        , testCase "a NUL-ended listing: each name raw, a tab kept, an empty field dropped" $ do
            parseNulPaths "a.txt\0docs/tab\tq.patch\0" @?= ["a.txt", "docs/tab\tq.patch"]
            parseNulPaths "" @?= []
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
        , testCase
            "the added lines since the base, newest commit first, each at its line in the file; with no base, the root commit's too"
            $ withScratchRepo
            $ \repo -> do
                base <- assertRight =<< run (headSha repo)
                writeIn repo "x.txt" "one\ntwo\n"
                second <- commitIn repo "Add x"
                writeIn repo "x.txt" "one\nbetween\ntwo\n"
                third <- commitIn repo "Insert a line"
                run (addedLinesSince repo $ Just base)
                    >>= ( @?=
                            Right
                                [ AddedLine third "x.txt" 2 "between"
                                , AddedLine second "x.txt" 1 "one"
                                , AddedLine second "x.txt" 2 "two"
                                ]
                        )
                everything <- assertRight =<< run (addedLinesSince repo Nothing)
                filter ((== base) . (.commit)) everything @?= [AddedLine base "README.md" 1 "A scratch repository."]
        , testCase
            "an added line's file is spelled as trackedFiles spells it: one with a space, one with a non-ASCII letter"
            $ withScratchRepo
            $ \repo -> do
                -- A +++ header quotes a non-ASCII path while core.quotePath
                -- is true (git-config(1)), and, when the path holds a space,
                -- ends the header line with a tab: the read turns the quoting
                -- off and drops the tab. The checkout sets the key to true
                -- (git's default) so the case holds whatever the machine's
                -- own git config says.
                -- "caf\233" is "cafe" with an e-acute (U+00E9), the non-ASCII letter.
                _ <- gitIn repo ["config", "core.quotePath", "true"]
                writeIn repo "pkg/my file.cabal" "spaced\n"
                writeIn repo "pkg/caf\233.cabal" "accented\n"
                added <- commitIn repo "Add two packages"
                tracked <- map (.path) <$> (assertRight =<< run (trackedFiles repo))
                everything <- assertRight =<< run (addedLinesSince repo Nothing)
                let fromAdded = [(line.file, line.text) | line <- everything, line.commit == added]
                fromAdded @?= [("pkg/caf\233.cabal", "accented"), ("pkg/my file.cabal", "spaced")]
                filter (`notElem` tracked) (map fst fromAdded) @?= []
        , testCase
            ( "a path git quotes even with core.quotePath off (a tab in the name) keeps git's quotes and"
                <> " escapes in its added line, its accented letter raw inside the quotes"
            )
            $ withScratchRepo
            $ \repo -> do
                -- git-config(1), core.quotePath: a double quote, a backslash and an ASCII control character
                -- are always escaped, whatever the key says; a byte above 0x80 is escaped only while the key
                -- is true, so only the read's own core.quotePath=false prints the e-acute raw inside the
                -- quotes. The tracked entry is the raw name (ls-files -z); the added line's file is the
                -- header's quoted text, and quotedByGit is True for it. The checkout sets the key to true
                -- (git's default) so the case holds whatever the machine's own git config says.
                -- "caf\233" is "cafe" with an e-acute (U+00E9), the non-ASCII letter.
                _ <- gitIn repo ["config", "core.quotePath", "true"]
                writeIn repo "caf\233\there.txt" "tabbed\n"
                added <- commitIn repo "Add a file with a tab and an accented letter in its name"
                tracked <- map (.path) <$> (assertRight =<< run (trackedFiles repo))
                filter (== "caf\233\there.txt") tracked @?= ["caf\233\there.txt"]
                everything <- assertRight =<< run (addedLinesSince repo Nothing)
                let fromAdded = [line.file | line <- everything, line.commit == added]
                fromAdded @?= ["\"caf\233\\there.txt\""]
                map quotedByGit fromAdded @?= [True]
        , testCase "quotedByGit: a path git printed quoted begins with a double quote; a raw path does not" $ do
            quotedByGit "\"tab\\there.txt\"" @?= True
            quotedByGit "\"q\\\"uote.cabal\"" @?= True
            quotedByGit "pkg/a.cabal" @?= False
            quotedByGit "pkg/caf\233.cabal" @?= False
            quotedByGit "pkg/my file.cabal" @?= False
        , testCase
            ( "a line added after an empty context line is read at its line in the file when the checkout sets"
                <> " diff.suppressBlankEmpty"
            )
            $ withScratchRepo
            $ \repo -> do
                -- With the setting, git prints an empty context line with no leading space: the read turns
                -- the setting back off.
                _ <- gitIn repo ["config", "diff.suppressBlankEmpty", "true"]
                writeIn repo "x.txt" "top\n\nbottom\n"
                base <- commitIn repo "Add x"
                writeIn repo "x.txt" "top\n\nbottom\nafter\n"
                after <- commitIn repo "Add a line after the blank one"
                run (addedLinesSince repo $ Just base) >>= (@?= Right [AddedLine after "x.txt" 4 "after"])
        , testCase "the root commit's added lines are read with no base even when the checkout turns log.showRoot off" $
            withScratchRepo $ \repo -> do
                -- With the setting off, git prints no patch for the root commit: the read turns it back on.
                _ <- gitIn repo ["config", "log.showRoot", "false"]
                base <- assertRight =<< run (headSha repo)
                everything <- assertRight =<< run (addedLinesSince repo Nothing)
                filter ((== base) . (.commit)) everything @?= [AddedLine base "README.md" 1 "A scratch repository."]
        , testCase "a directory that is no repository fails with git's exit 128 on the root read" $
            withScratchRepo $ \repo ->
                run (checkoutRoot $ takeDirectory repo) >>= \case
                    Left (GitExited exited) -> do
                        exited.read @?= ReadRoot
                        exited.code.unNonZeroExit @?= 128
                        assertContains "not a git repository" exited.line
                    other -> assertFailure $ "expected exit 128, got " <> show other
        , testCase "the still-staged rule by enumeration of StatusLetter: every index letter but a space, ? and !" $
            mapM_
                ( \letter ->
                    assertEqual (show letter) (letter `notElem` [Unmodified, Untracked, Ignored]) $
                        isStagedLetter letter
                )
                [minBound .. maxBound]
        , testCase "the status letters are git's; another is refused by name; a rename entry carries its old path" $ do
            mapM_
                (\(letter, value) -> statusLetter letter @?= Right value)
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
            statusLetter 'X' @?= Left "not a status letter: X"
            mapM_
                (\letter -> assertEqual (show letter) (Right letter) $ statusLetter $ statusLetterChar letter)
                [minBound .. maxBound]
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
        , testCase "a patch record: the hunk's counts place each added line; a deletion adds nothing; a bad header is refused" $ do
            let sha = fullSha "abc"
                record =
                    T.unlines
                        [ "\0" <> sha.unSha
                        , "diff --git a.txt a.txt"
                        , "--- a.txt"
                        , "+++ a.txt"
                        , "@@ -1,3 +1,4 @@"
                        , " one"
                        , "-two"
                        , "+TWO"
                        , "+two and a half"
                        , " three"
                        , "diff --git gone.txt gone.txt"
                        , "--- gone.txt"
                        , "+++ /dev/null"
                        , "@@ -1 +0,0 @@"
                        , "-bye"
                        , "\\ No newline at end of file"
                        ]
            parseAddedLines record
                @?= Right [AddedLine sha "a.txt" 2 "TWO", AddedLine sha "a.txt" 3 "two and a half"]
            parseAddedLines "" @?= Right []
            parseAddedLines ("\0" <> sha.unSha <> "\n+++ a.txt\n@@ nonsense @@\n+x\n") @?= Left "not a hunk header: @@ nonsense @@"
            parseAddedLines "garbage" @?= Left "not a patch record: garbage"
        , testCase "every failure's line is ASCII and names what git was doing: each read through each constructor" $ do
            let naming =
                    [ (ReadRoot, "checkout root")
                    , (ReadOrigin, "origin URL")
                    , (ReadHead, "HEAD")
                    , (ReadBranch, "current branch")
                    , (ReadStanding, "remote-tracking branch")
                    , (ReadStatus, "status")
                    , (ReadTracked, "tracked entries")
                    , (ReadMergeBase, "merge base")
                    , (ReadCommits, "commit messages")
                    , (ReadAddedLines, "added lines")
                    , (ReadAddedFiles, "files the branch adds")
                    , (ReadPrefix, "working directory's path in the checkout")
                    , -- The two status reads share one line (Git.Failure's describeGitFailure).
                      (ReadStatusEachFile, "reading the status")
                    , (ReadInProgress, "merge or a cherry-pick in progress")
                    , (ReadCommitPaths, "paths the commit changes")
                    , (ReadCommitMessage, "commit's message")
                    , (ReadChangedFromHead, "named paths that differ from HEAD")
                    , (ReadWorktrees, "listing the worktrees")
                    , (ReadFetch, "fetching from origin")
                    , (ReadRemoteTip, "remote-tracking branch's tip")
                    , (ReadAncestry, "ancestor of another")
                    , (ReadMergeBaseOf, "merge base of two commits")
                    , (ReadChangedNames, "paths a diff of two commits changes")
                    , (ReadRangeCommits, "commits of a range")
                    , (ReadHunks, "diff's hunks")
                    , (ReadFileAt, "file at a commit")
                    , (ReadCommitsBeyond, "reading the commits a push would send")
                    , (ReadSubjectsBeyond, "listing the commits a push would send")
                    , (ReadWorktreeAdd, "adding the worktree")
                    , (ReadResetHard, "resetting the worktree")
                    , (ReadCleanUntracked, "cleaning the worktree")
                    ]
            map fst naming @?= [minBound .. maxBound]
            mapM_
                ( \(which, fragment) -> do
                    describes (fragment <> ": fatal: no") $ exitedOn which
                    describes (fragment <> ": nope") $ unexpectedOn which
                )
                naming
            describes "not installed" notFound
            describes "could not be started: a fault" notStarted
        , testGroup "a commit of chosen paths" commitTests
        , testGroup "an update of a branch" updateTests
        , testGroup "a merged pull request's close-out" worktreeGitTests
        , testCase "every git failure exits 6, a read the tool could not make, by enumeration" $
            mapM_
                (\failure -> assertEqual (show failure) Unreachable $ gitFailureExit failure)
                [notFound, notStarted, exitedOn ReadRoot, unexpectedOn ReadRoot]
        ]
  where
    -- The read a GitRead constructor names answers without a failure, with a base and with none where it takes
    -- one; a failure names the read.
    answersOn repo base which = readsOf repo base which >>= mapM_ (either (failedOn which) pure)
    failedOn which failure =
        assertFailure $
            show which <> " failed beside files named HEAD, origin/main and the base's sha: " <> show failure
    readsOf :: FilePath -> Sha -> GitRead -> IO [Either GitFailure ()]
    readsOf repo base = \case
        ReadRoot -> once $ checkoutRoot repo
        ReadOrigin -> once $ originUrl repo
        ReadHead -> once $ headSha repo
        ReadBranch -> once $ currentBranch repo
        ReadStanding -> once $ branchStanding repo (branch "main") base
        ReadStatus -> once $ statusRows repo
        ReadTracked -> once $ trackedFiles repo
        ReadMergeBase -> once $ mergeBase repo $ defaultBaseRef $ Just $ branch "main"
        ReadCommits -> withEachBase base $ commitsSince repo
        ReadAddedLines -> withEachBase base $ addedLinesSince repo
        ReadAddedFiles -> withEachBase base $ addedFilesSince repo
        ReadPrefix -> once $ directoryPrefix repo
        ReadStatusEachFile -> once $ statusRowsEachFile repo
        ReadInProgress -> once $ partialCommitBlock repo
        ReadCommitPaths -> once $ pathsOfCommit repo base
        ReadCommitMessage -> once $ messageOfCommit repo base
        ReadChangedFromHead -> once $ changedFromHead repo ("HEAD" :| ["MERGE_HEAD"])
        ReadWorktrees -> once $ worktrees repo
        ReadFetch -> once $ fetchBranches repo (branch "main" :| [])
        ReadRemoteTip -> once $ remoteTip repo $ branch "main"
        ReadAncestry -> once $ isAncestor repo base base
        ReadMergeBaseOf -> once $ mergeBaseOf repo base base
        ReadChangedNames -> once $ changedNames repo base base
        ReadRangeCommits -> once $ rangeCommits repo base base
        ReadHunks -> once $ diffHunks repo base base
        ReadFileAt -> once $ fileAt repo base "README.md"
        ReadCommitsBeyond -> once $ commitsBeyond repo base
        ReadSubjectsBeyond -> once $ subjectsBeyond repo base
        ReadWorktreeAdd -> once $ worktreeAddDetached repo (takeDirectory repo </> "worktree-of-the-enumeration") base
        -- ReadResetHard and ReadCleanUntracked are the last constructors of GitRead, so the enumeration runs
        -- them last, after every read of the files: the reset moves the checkout back to the base.
        ReadResetHard -> once $ resetHard repo base
        ReadCleanUntracked -> once $ cleanUntracked repo
    -- One read's answer as a one-element list, its value dropped.
    once action = pure . void <$> run action
    -- A read that takes a base, with the base and with none.
    withEachBase base action = mapM (fmap void . run . action) [Just base, Nothing]
    code128 = fromMaybe (error "nonzero") $ parseNonZeroExit 128
    exitedOn which = GitExited GitExitedData {read = which, code = code128, line = "fatal: no"}
    unexpectedOn which = GitOutputUnexpected GitOutputUnexpectedData {read = which, why = "nope"}
    notFound = GitUnavailable $ ProgramNotFound "git"
    notStarted = GitUnavailable $ ProgramNotStarted ProgramNotStartedData {program = "git", why = "a fault"}
    describes :: Text -> GitFailure -> IO ()
    describes fragment failure = do
        let line = describeGitFailure failure
        assertPlainAscii line
        assertContains fragment line


-- | The real git interpreter over the real programs.
run :: Eff '[GitPush, Git, Process, IOE] a -> IO a
run = runEff . runProcessIO . runGitProcess . runGitPushProcess


-- | The real git interpreter over a process interpreter that runs
-- nothing: every program run is recorded with its environment edit, in
-- order, and answers exit 0 with no output.
asked :: Eff '[GitPush, Git, Process, State [(EnvironmentEdit, Argv)]] a -> [(EnvironmentEdit, Argv)]
asked program = reverse $ snd $ runPureEff $ runState [] $ interpret_ record $ runGitProcess $ runGitPushProcess program
  where
    record :: Process m r -> Eff '[State [(EnvironmentEdit, Argv)]] r
    record = \case
        RunProgram edit argv -> do
            modify ((edit, argv) :)
            pure $ Right Finished {exit = ExitedZero, stdout = "", stderr = ""}
        StartDetached argv _ -> pure $ Left $ ProgramNotFound argv.program
        RunLogged _ _ -> pure $ Left $ ProgramNotFound "git"
        RunBounded _ -> pure $ Left $ ProgramNotFound "git"


-- | The push of @topic@ from @\/w@ through the mode's interpreter
-- ('runGitPushFor'), over a process interpreter that records every
-- program run and answers each with the end given: the push's answer and
-- the runs, in order.
pushedWith :: Finished -> WriteMode -> (Either GitPushFailure PushAnswer, [(EnvironmentEdit, Argv)])
pushedWith finished mode = (answer, reverse ran)
  where
    (answer, ran) = runPureEff $ runState [] $ interpret_ record $ runGitPushFor mode $ pushBranch "/w" $ branch "topic"
    record :: Process m r -> Eff '[State [(EnvironmentEdit, Argv)]] r
    record = \case
        RunProgram edit argv -> do
            modify ((edit, argv) :)
            pure $ Right finished
        StartDetached argv _ -> pure $ Left $ ProgramNotFound argv.program
        RunLogged _ _ -> pure $ Left $ ProgramNotFound "git"
        RunBounded _ -> pure $ Left $ ProgramNotFound "git"


-- | The reads and the two writes a commit of chosen paths makes, against
-- real git. The tool's own calls take none of the scratch helpers'
-- settings, so each case first writes them into the repository's own
-- config ('readyForTheTool'), which wins over the machine's global and
-- system config.
commitTests :: [TestTree]
commitTests =
    [ testCase "the repository's own config holds what the tool's calls read: identity, no signing, hooks, excludes" $
        withScratchRepo $ \repo -> do
            hooks <- readyForTheTool repo
            -- --local reads the repository's own file alone (git-config(1)), never the -c values the helper's
            -- call carries, so each line is the repository's value, the one the tool's own calls read there.
            let local key = T.strip <$> gitIn repo ["config", "--local", "--get", key]
            local "user.name" >>= (@?= "Tester")
            local "user.email" >>= (@?= "tester@example.com")
            local "commit.gpgsign" >>= (@?= "false")
            local "core.hooksPath" >>= (@?= T.pack hooks)
            local "core.excludesFile" >>= (@?= T.pack (hooks </> excludesFileName))
    , testCase "the prefix: empty at the root, the path with its slash below it" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            writeIn repo "sub/deep/f.txt" "f\n"
            run (directoryPrefix repo) >>= (@?= Right "")
            run (directoryPrefix $ repo </> "sub/deep") >>= (@?= Right "sub/deep/")
    , testCase "each untracked file under a new directory is a row of its own" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            writeIn repo "new/one.txt" "1\n"
            writeIn repo "new/two.txt" "2\n"
            rows <- assertRight =<< run (statusRowsEachFile repo)
            sort (map (.path) rows) @?= ["new/one.txt", "new/two.txt"]
    , testCase "a staged rename is one R row even with status.renames=false in the checkout" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            _ <- gitIn repo ["config", "status.renames", "false"]
            _ <- gitIn repo ["mv", "README.md", "READ.md"]
            rows <- assertRight =<< run (statusRowsEachFile repo)
            rows @?= [StatusRow Renamed Unmodified "READ.md" (Just "README.md")]
    , testCase "nothing in progress, then a merge stopped on a conflict" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            run (partialCommitBlock repo) >>= (@?= Right Nothing)
            _ <- gitIn repo ["checkout", "-q", "-b", "side"]
            writeIn repo "README.md" "side\n"
            _ <- commitIn repo "Side"
            _ <- gitIn repo ["checkout", "-q", "main"]
            writeIn repo "README.md" "main\n"
            _ <- commitIn repo "Main"
            _ <- gitInMayFail repo ["merge", "-q", "side"]
            run (partialCommitBlock repo) >>= (@?= Right (Just MergeInProgress))
    , testCase "the first commit's paths, read with --root" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            first' <- assertRight =<< run (headSha repo)
            run (pathsOfCommit repo first') >>= (@?= Right ["README.md"])
    , testCase "stage and commit: the named paths alone, another session's staged path left staged, the message back" $
        withScratchRepo $ \repo -> do
            hooks <- readyForTheTool repo
            writeIn repo "README.md" "changed\n"
            writeIn repo "new.txt" "new\n"
            writeIn repo "other.txt" "another session's\n"
            _ <- gitIn repo ["add", "--", "other.txt"]
            writeIn (takeDirectory hooks) "msg.txt" "Add new\n\nWhy.\n"
            run (stagePaths repo ("new.txt" :| [])) >>= (@?= Right WriteTaken)
            run (commitOnly repo (messageFileBeside hooks) ("README.md" :| ["new.txt"])) >>= (@?= Right WriteTaken)
            sha <- assertRight =<< run (headSha repo)
            run (pathsOfCommit repo sha) >>= (@?= Right ["README.md", "new.txt"])
            run (messageOfCommit repo sha) >>= (@?= Right "Add new\n\nWhy.")
            rows <- assertRight =<< run (statusRowsEachFile repo)
            rows @?= [StatusRow Added Unmodified "other.txt" Nothing]
    , testCase "a file named *.txt beside a changed a.txt: staged and committed as itself, a.txt left out" $
        withScratchRepo $ \repo -> do
            hooks <- readyForTheTool repo
            writeIn repo "a.txt" "a\n"
            _ <- commitIn repo "Add a"
            writeIn repo "a.txt" "a changed\n"
            writeIn repo "*.txt" "star\n"
            writeIn (takeDirectory hooks) "msg.txt" "Add the star\n"
            run (stagePaths repo ("*.txt" :| [])) >>= (@?= Right WriteTaken)
            run (commitOnly repo (messageFileBeside hooks) ("*.txt" :| [])) >>= (@?= Right WriteTaken)
            sha <- assertRight =<< run (headSha repo)
            run (pathsOfCommit repo sha) >>= (@?= Right ["*.txt"])
            rows <- assertRight =<< run (statusRowsEachFile repo)
            rows @?= [StatusRow Unmodified Modified "a.txt" Nothing]
    , testCase "both halves of a staged rename committed by their two paths, the commit listing both" $
        withScratchRepo $ \repo -> do
            hooks <- readyForTheTool repo
            _ <- gitIn repo ["mv", "README.md", "READ.md"]
            writeIn (takeDirectory hooks) "msg.txt" "Rename the readme\n"
            run (commitOnly repo (messageFileBeside hooks) ("READ.md" :| ["README.md"])) >>= (@?= Right WriteTaken)
            sha <- assertRight =<< run (headSha repo)
            -- diff-tree lists the paths in git's path order, as the stage-and-commit case reads them.
            run (pathsOfCommit repo sha) >>= (@?= Right ["READ.md", "README.md"])
    , testCase "a pre-commit hook that fails: the commit declined with git's exit and the hook's output on stderr" $
        withScratchRepo $ \repo -> do
            hooks <- readyForTheTool repo
            writeIn hooks "pre-commit" "#!/bin/sh\necho hook-stdout\necho hook-says-no >&2\nexit 1\n"
            permissions <- getPermissions (hooks </> "pre-commit")
            setPermissions (hooks </> "pre-commit") $ setOwnerExecutable True permissions
            before <- assertRight =<< run (headSha repo)
            writeIn repo "README.md" "changed\n"
            writeIn (takeDirectory hooks) "msg.txt" "Change\n"
            answer <- assertRight =<< run (commitOnly repo (messageFileBeside hooks) ("README.md" :| []))
            case answer of
                WriteDeclined declined -> do
                    declined.code.unNonZeroExit @?= 1
                    assertContains "hook-says-no" declined.stderr
                    assertContains "hook-stdout" declined.stderr
                WriteTaken -> assertFailure "expected the hook to decline the commit"
            run (headSha repo) >>= (@?= Right before)
    , testCase "a commit git declines for nothing to commit carries git's reason" $
        withScratchRepo $ \repo -> do
            hooks <- readyForTheTool repo
            writeIn repo "README.md" "staged\n"
            _ <- gitIn repo ["add", "--", "README.md"]
            writeIn repo "README.md" "A scratch repository.\n"
            writeIn (takeDirectory hooks) "msg.txt" "Change\n"
            answer <- assertRight =<< run (commitOnly repo (messageFileBeside hooks) ("README.md" :| []))
            case answer of
                WriteDeclined declined -> assertContains "nothing to commit" declined.stdout
                WriteTaken -> assertFailure "expected git to find nothing to commit"
    , testCase "nothing in progress, then a cherry-pick stopped on a conflict" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            _ <- gitIn repo ["checkout", "-q", "-b", "side"]
            writeIn repo "README.md" "side\n"
            picked <- commitIn repo "Side"
            _ <- gitIn repo ["checkout", "-q", "main"]
            writeIn repo "README.md" "main\n"
            _ <- commitIn repo "Main"
            run (partialCommitBlock repo) >>= (@?= Right Nothing)
            _ <- gitInMayFail repo ["cherry-pick", picked.unSha]
            run (partialCommitBlock repo) >>= (@?= Right (Just CherryPickInProgress))
    , testCase "the named paths that differ from HEAD: not MM put back, not AD, both halves of a rename" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            writeIn repo "keep.txt" "keep\n"
            writeIn repo "moved.txt" "a file long enough for git to see its move\n"
            _ <- commitIn repo "Add keep and moved"
            writeIn repo "README.md" "staged\n"
            _ <- gitIn repo ["add", "--", "README.md"]
            writeIn repo "README.md" "A scratch repository.\n"
            writeIn repo "ad.txt" "added\n"
            _ <- gitIn repo ["add", "--", "ad.txt"]
            removeFile (repo </> "ad.txt")
            writeIn repo "keep.txt" "changed\n"
            _ <- gitIn repo ["mv", "moved.txt", "renamed.txt"]
            let named = "README.md" :| ["ad.txt", "keep.txt", "moved.txt", "renamed.txt"]
            changed <- assertRight =<< run (changedFromHead repo named)
            assertEqual
                "only the named paths whose work tree differs from HEAD"
                (Just ["keep.txt", "moved.txt", "renamed.txt"])
                changed
    , testCase "the named paths that differ from HEAD: Nothing on an unborn branch" $
        withSystemTempDirectory "unborn" $ \temp -> do
            _ <- gitIn temp ["init", "-q", "-b", "main"]
            writeIn temp "a.txt" "a\n"
            _ <- gitIn temp ["add", "--", "a.txt"]
            run (changedFromHead temp ("a.txt" :| [])) >>= (@?= Right Nothing)
    , testCase "a submodule set ignore=all: the moved pointer differs from HEAD, and its commit lists it" $
        withScratchRepo $ \repo -> do
            hooks <- readyForTheTool repo
            _ <- submoduleIgnoredAll repo
            run (changedFromHead repo ("m" :| [])) >>= (@?= Right (Just ["m"]))
            writeIn (takeDirectory hooks) "msg.txt" "Move m\n"
            run (commitOnly repo (messageFileBeside hooks) ("m" :| [])) >>= (@?= Right WriteTaken)
            sha <- assertRight =<< run (headSha repo)
            run (pathsOfCommit repo sha) >>= (@?= Right ["m"])
    , testCase "a submodule set ignore=all with a new commit in it is a row of the status read" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            _ <- submoduleIgnoredAll repo
            rows <- assertRight =<< run (statusRowsEachFile repo)
            assertEqual "the moved submodule is a row" [StatusRow Unmodified Modified "m" Nothing] rows
    , testCase "the named paths that differ from HEAD: not a submodule dirty inside alone, its pointer unmoved" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            submoduleAdded repo
            writeIn (repo </> "m") "README.md" "changed inside\n"
            writeIn (repo </> "m") "untracked.txt" "new inside\n"
            rows <- assertRight =<< run (statusRowsEachFile repo)
            assertEqual "the status read lists the dirty submodule" [StatusRow Unmodified Modified "m" Nothing] rows
            changed <- assertRight =<< run (changedFromHead repo ("m" :| []))
            assertEqual "a submodule dirty inside alone has nothing a commit by path takes" (Just []) changed
    , testCase
        ( "a pre-commit hook that changes a named file and stages it: the commit holds the hook's change, "
            <> "the index the content from before it, the row MM"
        )
        $ withScratchRepo
        $ \repo -> do
            hooks <- readyForTheTool repo
            writeIn hooks "pre-commit" "#!/bin/sh\necho hooked >> README.md\ngit add README.md\n"
            permissions <- getPermissions (hooks </> "pre-commit")
            setPermissions (hooks </> "pre-commit") $ setOwnerExecutable True permissions
            writeIn repo "README.md" "changed\n"
            writeIn (takeDirectory hooks) "msg.txt" "Change\n"
            run (commitOnly repo (messageFileBeside hooks) ("README.md" :| [])) >>= (@?= Right WriteTaken)
            sha <- assertRight =<< run (headSha repo)
            run (pathsOfCommit repo sha) >>= (@?= Right ["README.md"])
            committed <- gitIn repo ["show", "HEAD:README.md"]
            assertEqual "the commit holds the hook's change" "changed\nhooked\n" committed
            staged <- gitIn repo ["show", ":README.md"]
            assertEqual "the index holds the content from before the hook's change" "changed\n" staged
            rows <- assertRight =<< run (statusRowsEachFile repo)
            assertEqual "the committed path reads staged again" [StatusRow Modified Modified "README.md" Nothing] rows
    , testCase "a new path where a tracked entry was: its stage takes the entry out, and its commit holds both" $
        withScratchRepo $ \repo -> do
            hooks <- readyForTheTool repo
            writeIn repo "f" "one\n"
            writeIn repo "d/x" "x\n"
            _ <- commitIn repo "Add f and d/x"
            writeIn (takeDirectory hooks) "msg.txt" "Swap a file and a directory\n"
            removeFile (repo </> "f")
            writeIn repo "f/y" "y\n"
            run (stagePaths repo ("f/y" :| [])) >>= (@?= Right WriteTaken)
            run (commitOnly repo (messageFileBeside hooks) ("f/y" :| [])) >>= (@?= Right WriteTaken)
            fileToDirectory <- assertRight =<< run (headSha repo)
            assertEqual "a new file under a tracked file's path commits its removal" (Right ["f", "f/y"])
                =<< run (pathsOfCommit repo fileToDirectory)
            removeFile (repo </> "d/x")
            removeDirectory (repo </> "d")
            writeIn repo "d" "file\n"
            run (stagePaths repo ("d" :| [])) >>= (@?= Right WriteTaken)
            run (commitOnly repo (messageFileBeside hooks) ("d" :| [])) >>= (@?= Right WriteTaken)
            directoryToFile <- assertRight =<< run (headSha repo)
            assertEqual "a new file over a tracked directory commits its files' removal" (Right ["d", "d/x"])
                =<< run (pathsOfCommit repo directoryToFile)
            rows <- assertRight =<< run (statusRowsEachFile repo)
            assertEqual "nothing is left staged or changed" [] rows
    , testCase "a file moved into a directory at its old path, and an intent-to-add over a removed file: their rows" $
        withScratchRepo $ \repo -> do
            hooks <- readyForTheTool repo
            writeIn repo "f" "one\n"
            writeIn repo "g" "two\n"
            _ <- commitIn repo "Add f and g"
            writeIn (takeDirectory hooks) "msg.txt" "Move f into f/y\n"
            _ <- gitIn repo ["mv", "f", "t"]
            createDirectory (repo </> "f")
            _ <- gitIn repo ["mv", "t", "f/y"]
            moved <- assertRight =<< run (statusRowsEachFile repo)
            assertEqual
                "a staged move into its own path's directory is one R row"
                [StatusRow Renamed Unmodified "f/y" (Just "f")]
                moved
            run (commitOnly repo (messageFileBeside hooks) ("f/y" :| [])) >>= (@?= Right WriteTaken)
            movedSha <- assertRight =<< run (headSha repo)
            assertEqual "the commit of f/y alone holds f's removal" (Right ["f", "f/y"])
                =<< run (pathsOfCommit repo movedSha)
            removeFile (repo </> "g")
            createDirectory (repo </> "g")
            writeIn repo "g/z" "z\n"
            _ <- gitIn repo ["add", "-N", "--", "g/z"]
            intended <- assertRight =<< run (statusRowsEachFile repo)
            assertEqual
                "an intent-to-add over a removed file: g's removal staged, g/z added in the work tree"
                [StatusRow Deleted Unmodified "g" Nothing, StatusRow Unmodified Added "g/z" Nothing]
                intended
            run (commitOnly repo (messageFileBeside hooks) ("g/z" :| [])) >>= (@?= Right WriteTaken)
            intendedSha <- assertRight =<< run (headSha repo)
            assertEqual "the commit of g/z alone holds g's removal" (Right ["g", "g/z"])
                =<< run (pathsOfCommit repo intendedSha)
    ]


-- | The reads and the writes an update of a pull request's branch makes,
-- against real git: the worktrees, the fetch (a single-branch clone's
-- @origin/\<base\>@ made and moved by the explicit refspec), a tip, the
-- ancestry, the merge bases, the names and hunks of a diff, the
-- first-parent commits of a range, a file at a commit, the merges (a
-- fast-forward, a merge commit, a conflict) and the pushes (taken, and
-- refused as no fast-forward), and the parsers of what they print.
updateTests :: [TestTree]
updateTests =
    [ testCase "the worktrees: the main checkout on main, a linked one on its branch, a detached one with none" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            let linked = takeDirectory repo </> "linked"
                detached = takeDirectory repo </> "detached"
            _ <- gitIn repo ["worktree", "add", "-q", "-b", "topic", T.pack linked]
            _ <- gitIn repo ["worktree", "add", "-q", "--detach", T.pack detached]
            listed <- assertRight =<< run (worktrees repo)
            assertEqual
                "the main worktree first, with its branch"
                (Just (repo, Just $ branch "main"))
                (listToMaybe [(found.path, found.branch) | found <- listed])
            assertEqual
                "each linked worktree with its branch, none when detached"
                [(detached, Nothing), (linked, Just $ branch "topic")]
                (sort [(found.path, found.branch) | found <- drop 1 listed])
    , testCase "a worktree whose directory was removed (git lists it prunable) is not listed" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            let gone = takeDirectory repo </> "gone"
            _ <- gitIn repo ["worktree", "add", "-q", "-b", "topic", T.pack gone]
            removeDirectoryRecursive gone
            listed <- assertRight =<< run (worktrees repo)
            assertEqual "the main checkout alone: no worktree in a directory that is gone" [repo] (map (.path) listed)
    , testCase
        ( "the fetch writes origin/<branch> by its explicit refspec in a single-branch clone, where a plain"
            <> " fetch never names the base; a branch origin lacks fails with git's line"
        )
        $ withScratchRepo
        $ \repo -> do
            _ <- readyForTheTool repo
            _ <- gitIn repo ["checkout", "-q", "-b", "feature"]
            writeIn repo "f.txt" "f\n"
            _ <- commitIn repo "Feature"
            _ <- gitIn repo ["push", "-q", "origin", "feature"]
            let clone = takeDirectory repo </> "single"
                origin = takeDirectory repo </> "origin.git"
            _ <-
                gitIn
                    (takeDirectory repo)
                    [ "clone"
                    , "-q"
                    , "--origin"
                    , "origin"
                    , "--single-branch"
                    , "--branch"
                    , "feature"
                    , T.pack origin
                    , T.pack clone
                    ]
            _ <- readyForTheTool clone
            before <- run (remoteTip clone $ branch "main")
            assertEqual
                "the single-branch clone has no origin/main before the fetch"
                True
                (either (const True) (const False) before)
            _ <- gitIn repo ["checkout", "-q", "main"]
            writeIn repo "m.txt" "m\n"
            moved <- commitIn repo "Main moves"
            _ <- gitIn repo ["push", "-q", "origin", "main"]
            run (fetchBranches clone (branch "main" :| [branch "feature"])) >>= (@?= Right ())
            run (remoteTip clone $ branch "main") >>= (@?= Right moved)
            refused <- run $ fetchBranches clone (branch "nope" :| [])
            case refused of
                Left (GitExited exited) -> do
                    exited.read @?= ReadFetch
                    assertContains "couldn't find remote ref" exited.line
                other -> assertFailure $ "expected the fetch refused, got " <> show other
    , testCase "a remote tip read; a ref not there fails the read" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            base <- assertRight =<< run (headSha repo)
            run (remoteTip repo $ branch "main") >>= (@?= Right base)
            missing <- run $ remoteTip repo $ branch "nope"
            assertEqual "the read of origin/nope fails as ReadRemoteTip" (Just ReadRemoteTip) $ case missing of
                Left (GitExited exited) -> Just exited.read
                _ -> Nothing
    , testCase "ancestry both ways, the merge base of two commits, and none across unrelated histories" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            base <- assertRight =<< run (headSha repo)
            writeIn repo "a.txt" "a\n"
            next <- commitIn repo "Next"
            run (isAncestor repo base next) >>= (@?= Right True)
            run (isAncestor repo next base) >>= (@?= Right False)
            run (isAncestor repo base base) >>= (@?= Right True)
            run (mergeBaseOf repo next base) >>= (@?= Right (Just base))
            _ <- gitIn repo ["checkout", "-q", "--orphan", "alone"]
            _ <- gitIn repo ["rm", "-q", "-rf", "."]
            writeIn repo "x.txt" "x\n"
            alone <- commitIn repo "Alone"
            run (mergeBaseOf repo alone base) >>= (@?= Right Nothing)
    , testCase
        ( "a range's first-parent commits, newest first, one per merge; the names a diff of two commits changes;"
            <> " a file at a commit, and a path it lacks failing the read"
        )
        $ withScratchRepo
        $ \repo -> do
            _ <- readyForTheTool repo
            base <- assertRight =<< run (headSha repo)
            _ <- gitIn repo ["checkout", "-q", "-b", "side"]
            writeIn repo "s.txt" "s\n"
            _ <- commitIn repo "Side work"
            _ <- gitIn repo ["checkout", "-q", "main"]
            writeIn repo "m.txt" "m\n"
            mainWork <- commitIn repo "Main work"
            _ <- gitIn repo ["merge", "-q", "--no-ff", "--no-edit", "side"]
            merged <- assertRight =<< run (headSha repo)
            commits <- assertRight =<< run (rangeCommits repo base merged)
            assertEqual
                "the merge, then the first parent's own commit; the side's commit left out"
                [merged, mainWork]
                (map (.sha) commits)
            assertEqual "each with its subject" ["Merge branch 'side'", "Main work"] (map (.subject) commits)
            names <- assertRight =<< run (changedNames repo base merged)
            sort names @?= ["m.txt", "s.txt"]
            run (fileAt repo merged "m.txt") >>= (@?= Right "m\n")
            missing <- run $ fileAt repo base "m.txt"
            assertEqual "a path the commit lacks fails as ReadFileAt" (Just ReadFileAt) $ case missing of
                Left (GitExited exited) -> Just exited.read
                _ -> Nothing
    , testCase "a diff's hunks: each added line at its number, a removal's hunk with none, a deleted file left out" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            writeIn repo "a.hs" "one\ntwo\nthree\nfour\n"
            writeIn repo "gone.txt" "gone\n"
            before <- commitIn repo "Before"
            writeIn repo "a.hs" "one\nTWO\nthree\n"
            removeFile $ repo </> "gone.txt"
            after <- commitIn repo "After"
            hunks <- assertRight =<< run (diffHunks repo before after)
            assertEqual
                ( "a.hs: line 2 replaced, line 4 removed (a removal's hunk starts at the line before the removed one,"
                    <> " -U0); gone.txt holds no hunk kept"
                )
                [("a.hs", 2, 1, [HunkLine 2 "TWO"]), ("a.hs", 3, 0, [])]
                [(hunk.file, hunk.newStart, hunk.newCount, hunk.added) | hunk <- hunks]
    , testCase "a diff's hunks stay apart, with no context line, under the repository's diff.interHunkContext" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            _ <- gitIn repo ["config", "diff.interHunkContext", "5"]
            writeIn repo "a.hs" "1\n2\n3\n4\n5\n"
            before <- commitIn repo "Before"
            writeIn repo "a.hs" "ONE\n2\n3\n4\nFIVE\n"
            after <- commitIn repo "After"
            hunks <- assertRight =<< run (diffHunks repo before after)
            assertEqual
                "two hunks, each its changed line alone, though the config would join them"
                [("a.hs", 1, 1, [HunkLine 1 "ONE"]), ("a.hs", 5, 1, [HunkLine 5 "FIVE"])]
                [(hunk.file, hunk.newStart, hunk.newCount, hunk.added) | hunk <- hunks]
    , testCase "a merge commits over the branch's mergeOptions --no-commit, and over --squash" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            _ <- gitIn repo ["checkout", "-q", "-b", "topic"]
            writeIn repo "t.txt" "t\n"
            _ <- commitIn repo "Topic work"
            let mergeUnder option file = do
                    _ <- gitIn repo ["checkout", "-q", "main"]
                    writeIn repo file "m\n"
                    _ <- commitIn repo "Main moves"
                    _ <- gitIn repo ["push", "-q", "origin", "main"]
                    _ <- gitIn repo ["checkout", "-q", "topic"]
                    _ <- gitIn repo ["config", "branch.topic.mergeOptions", option]
                    before <- assertRight =<< run (headSha repo)
                    run (mergeRemote repo $ branch "main") >>= (@?= Right WriteTaken)
                    after <- assertRight =<< run (headSha repo)
                    assertEqual ("HEAD moved to the merge commit under " <> T.unpack option) True (after /= before)
                    inProgress <- run (partialCommitBlock repo)
                    assertEqual ("no merge left in progress under " <> T.unpack option) (Right Nothing) inProgress
            mergeUnder "--no-commit" "m.txt"
            mergeUnder "--squash" "n.txt"
    , testCase
        ( "a merge of origin/<b>: a fast-forward, a merge commit with git's message, and a conflict left in"
            <> " progress with its unmerged rows"
        )
        $ withScratchRepo
        $ \repo -> do
            _ <- readyForTheTool repo
            -- origin/main moves ahead: HEAD fast-forwards to it.
            _ <- gitIn repo ["checkout", "-q", "-b", "topic"]
            _ <- gitIn repo ["checkout", "-q", "main"]
            writeIn repo "m.txt" "m\n"
            ahead <- commitIn repo "Ahead"
            _ <- gitIn repo ["push", "-q", "origin", "main"]
            _ <- gitIn repo ["checkout", "-q", "topic"]
            run (mergeRemote repo $ branch "main") >>= (@?= Right WriteTaken)
            run (headSha repo) >>= (@?= Right ahead)
            -- Both sides move: a merge commit, its message git's own.
            writeIn repo "t.txt" "t\n"
            _ <- commitIn repo "Topic work"
            _ <- gitIn repo ["checkout", "-q", "main"]
            writeIn repo "n.txt" "n\n"
            _ <- commitIn repo "More main"
            _ <- gitIn repo ["push", "-q", "origin", "main"]
            _ <- gitIn repo ["checkout", "-q", "topic"]
            run (mergeRemote repo $ branch "main") >>= (@?= Right WriteTaken)
            mergeCommit <- assertRight =<< run (headSha repo)
            message <- assertRight =<< run (messageOfCommit repo mergeCommit)
            assertContains "origin/main" message
            -- The same line changed on both sides: a conflict, left in progress.
            writeIn repo "README.md" "topic's line\n"
            _ <- commitIn repo "Topic's readme"
            _ <- gitIn repo ["checkout", "-q", "main"]
            writeIn repo "README.md" "main's line\n"
            _ <- commitIn repo "Main's readme"
            _ <- gitIn repo ["push", "-q", "origin", "main"]
            _ <- gitIn repo ["checkout", "-q", "topic"]
            conflict <- assertRight =<< run (mergeRemote repo $ branch "main")
            case conflict of
                WriteDeclined declined -> declined.code.unNonZeroExit @?= 1
                WriteTaken -> assertFailure "expected the conflicting merge declined"
            run (partialCommitBlock repo) >>= (@?= Right (Just MergeInProgress))
            rows <- assertRight =<< run (statusRows repo)
            assertEqual "README.md is unmerged" ["README.md"] [row.path | row <- rows, isUnmerged row]
    , testCase "a push: taken, moving origin's branch; a branch behind origin's refused, never forced" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            writeIn repo "a.txt" "a\n"
            pushedHead <- commitIn repo "To push"
            run (pushBranch repo $ branch "main") >>= (@?= Right PushTaken)
            run (fetchBranches repo (branch "main" :| [])) >>= (@?= Right ())
            run (remoteTip repo $ branch "main") >>= (@?= Right pushedHead)
            let origin = takeDirectory repo </> "origin.git"
                originMain = T.strip <$> gitIn origin ["rev-parse", "refs/heads/main"]
            _ <- gitIn repo ["reset", "-q", "--hard", "HEAD~1"]
            writeIn repo "b.txt" "b\n"
            _ <- commitIn repo "Diverged"
            refused <- assertRight =<< run (pushBranch repo $ branch "main")
            case refused of
                PushDeclined declined -> do
                    assertContains "rejected" declined.stderr
                    assertContains "!\trefs/heads/main:refs/heads/main" declined.stdout
                PushTaken -> assertFailure "expected the diverged push refused"
            originMain >>= assertEqual "origin's own main still the pushed head, never forced" pushedHead.unSha
    , testCase "a push sends no tag, under a push.followTags setting that would send the annotated ones" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            _ <- gitIn repo ["config", "--local", "push.followTags", "true"]
            writeIn repo "t.txt" "t\n"
            _ <- commitIn repo "Tagged"
            _ <- gitIn repo ["tag", "-a", "-m", "Local tag", "local-only"]
            run (pushBranch repo $ branch "main") >>= (@?= Right PushTaken)
            let origin = takeDirectory repo </> "origin.git"
            tags <- gitIn origin ["tag", "--list"]
            assertEqual "origin holds no tag after the push" "" (T.strip tags)
    , testCase
        ( "the commits a push would send: the local commits, the merges and an unpushed side branch's, never a"
            <> " commit an origin branch holds"
        )
        $ withScratchRepo
        $ \repo -> do
            _ <- readyForTheTool repo
            _ <- gitIn repo ["checkout", "-q", "-b", "topic"]
            writeIn repo "t.txt" "t\n"
            local <- commitIn repo "Local work"
            _ <- gitIn repo ["checkout", "-q", "-b", "side", "main"]
            writeIn repo "s.txt" "s\n"
            sideWork <- commitIn repo "Side work"
            _ <- gitIn repo ["checkout", "-q", "main"]
            writeIn repo "m.txt" "m\n"
            mainWork <- commitIn repo "Main work"
            _ <- gitIn repo ["push", "-q", "origin", "main"]
            _ <- gitIn repo ["checkout", "-q", "-b", "other"]
            writeIn repo "o.txt" "o\n"
            otherWork <- commitIn repo "Other work"
            _ <- gitIn repo ["push", "-q", "origin", "other"]
            _ <- gitIn repo ["checkout", "-q", "topic"]
            _ <- gitIn repo ["merge", "-q", "--no-edit", "main"]
            mainMerge <- assertRight =<< run (headSha repo)
            _ <- gitIn repo ["merge", "-q", "--no-edit", "other"]
            otherMerge <- assertRight =<< run (headSha repo)
            _ <- gitIn repo ["merge", "-q", "--no-edit", "side"]
            sideMerge <- assertRight =<< run (headSha repo)
            sent <- assertRight =<< run (commitsBeyond repo sideMerge)
            let expected = sort [sideMerge, otherMerge, mainMerge, sideWork, local]
            assertEqual "the merges, the local and the side commit; not main's or other's" expected (sort $ map (.sha) sent)
            assertEqual
                "neither origin branch's commit read"
                []
                (filter (`elem` [mainWork, otherWork]) $ map (.sha) sent)
            let mergeMessage = listToMaybe [commit.message | commit <- sent, commit.sha == mainMerge]
            assertContains "Merge branch" $ fromMaybe "" mergeMessage
            listed <- assertRight =<< run (subjectsBeyond repo sideMerge)
            assertEqual "the same commits, every one, listed with subjects" expected (sort $ map (.sha) listed)
            assertEqual
                "the side branch's commit by its subject"
                [RangeCommit sideWork "Side work"]
                (filter ((== sideWork) . (.sha)) listed)
    , testCase "the push's answer, from git's exit and its porcelain line for the ref, under each mode" $ do
        let porcelain flag = "To /o.git\n" <> flag <> "\trefs/heads/topic:refs/heads/topic\ta..b\nDone\n"
            exitedWith code out = Finished {exit = code, stdout = out, stderr = ""}
            one = fromMaybe (error "1 is nonzero") $ parseNonZeroExit 1
            answers =
                [ ("a pushed fast-forward", exitedWith ExitedZero (porcelain " "), True)
                , ("a pushed new ref", exitedWith ExitedZero (porcelain "*"), True)
                , ("a ref up to date", exitedWith ExitedZero (porcelain "="), True)
                , ("a rejected ref", exitedWith (ExitedNonZero one) (porcelain "!"), False)
                , ("a forced update, never asked for", exitedWith ExitedZero (porcelain "+"), False)
                , ("exit 0 with no line for the ref", exitedWith ExitedZero "Everything up-to-date\n", False)
                , ("another ref's line", exitedWith ExitedZero " \trefs/heads/x:refs/heads/x\ta..b\n", False)
                ]
        for_ answers $ \(name, finished, taken) -> do
            let (answer, ran) = pushedWith finished Post
            assertEqual ("one push run for " <> name) 1 (length ran)
            assertEqual ("taken or not for " <> name) (Right taken) ((== PushTaken) <$> answer)
        let (declinedZero, _) = pushedWith (exitedWith ExitedZero "Everything up-to-date\n") Post
        assertEqual
            "exit 0 with no line for the ref is declined with no code"
            (Right $ PushDeclined PushDeclinedData {code = Nothing, stderr = "", stdout = "Everything up-to-date\n"})
            declinedZero
        let (rejected, _) = pushedWith (exitedWith (ExitedNonZero one) (porcelain "!")) Post
        assertEqual
            "a rejected ref is declined with git's exit code and its output"
            (Right $ PushDeclined PushDeclinedData {code = Just one, stderr = "", stdout = porcelain "!"})
            rejected
        let (dryAnswer, dryRan) = pushedWith (exitedWith (ExitedNonZero one) "") DryRun
        assertEqual "under DryRun no program runs" [] dryRan
        assertEqual "under DryRun the push answers taken" (Right PushTaken) dryAnswer
        let (_, postRan) = pushedWith (exitedWith ExitedZero (porcelain " ")) Post
        assertEqual
            "under Post the push's argv, porcelain, no tags and no submodules"
            [ Argv
                "git"
                [ "-C"
                , "/w"
                , "push"
                , "--porcelain"
                , "--no-follow-tags"
                , "--no-recurse-submodules"
                , "origin"
                , "refs/heads/topic:refs/heads/topic"
                ]
            ]
            (map snd postRan)
    , testCase
        ( "the argv and environment git is run with: the fetch and the push with git's prompt off, the fetch with"
            <> " no tag and a refspec per branch, the merge a fast-forward where one fits with git's message and a"
            <> " commit whatever mergeOptions say, the push unforced, the diff reads every submodule's"
        )
        $ do
            let noPrompt = EnvironmentEdit {removed = [], set = [("GIT_TERMINAL_PROMPT", "0")]}
                noEdit = EnvironmentEdit {removed = [], set = []}
                (from, to) = (fullSha "a", fullSha "b")
                ran =
                    asked $ do
                        _ <- fetchBranches "/w" (branch "main" :| [branch "topic"])
                        _ <- mergeRemote "/w" $ branch "main"
                        _ <- pushBranch "/w" $ branch "topic"
                        _ <- changedNames "/w" from to
                        diffHunks "/w" from to
            ran
                @?= [
                        ( noPrompt
                        , Argv
                            "git"
                            [ "-C"
                            , "/w"
                            , "fetch"
                            , "--no-tags"
                            , "origin"
                            , "+refs/heads/main:refs/remotes/origin/main"
                            , "+refs/heads/topic:refs/remotes/origin/topic"
                            ]
                        )
                    ,
                        ( noEdit
                        , Argv
                            "git"
                            [ "-C"
                            , "/w"
                            , "merge"
                            , "--ff"
                            , "--commit"
                            , "--no-squash"
                            , "--no-edit"
                            , "refs/remotes/origin/main"
                            ]
                        )
                    ,
                        ( noPrompt
                        , Argv
                            "git"
                            [ "-C"
                            , "/w"
                            , "push"
                            , "--porcelain"
                            , "--no-follow-tags"
                            , "--no-recurse-submodules"
                            , "origin"
                            , "refs/heads/topic:refs/heads/topic"
                            ]
                        )
                    ,
                        ( noEdit
                        , Argv
                            "git"
                            [ "-C"
                            , "/w"
                            , "diff"
                            , "-z"
                            , "--name-only"
                            , "--no-renames"
                            , "--ignore-submodules=none"
                            , from.unSha
                            , to.unSha
                            , "--"
                            ]
                        )
                    ,
                        ( noEdit
                        , Argv
                            "git"
                            [ "-C"
                            , "/w"
                            , "-c"
                            , "core.quotePath=false"
                            , "-c"
                            , "diff.suppressBlankEmpty=false"
                            , "diff"
                            , "-U0"
                            , "--inter-hunk-context=0"
                            , "--no-prefix"
                            , "--no-color"
                            , "--no-ext-diff"
                            , "--no-textconv"
                            , "--no-renames"
                            , "--submodule=short"
                            , "--ignore-submodules=none"
                            , from.unSha
                            , to.unSha
                            , "--"
                            ]
                        )
                    ]
    , testCase "an empty worktree listing is git's unexpected output: git listed no worktree" $ do
        let emptyRun :: Process m r -> Eff '[] r
            emptyRun = \case
                RunProgram _ _ -> pure $ Right Finished {exit = ExitedZero, stdout = "", stderr = ""}
                StartDetached argv _ -> pure $ Left $ ProgramNotFound argv.program
                RunLogged _ _ -> pure $ Left $ ProgramNotFound "git"
                RunBounded _ -> pure $ Left $ ProgramNotFound "git"
        assertEqual
            "the listing refused"
            ( Left $
                WorktreeOutputUnexpected
                    WorktreeUnexpectedData {read = ReadListedWorktrees, why = "git listed no worktree"}
            )
            (runPureEff $ interpret_ emptyRun $ runGitWorktreeProcess $ listWorktrees "/w")
    , testCase "every close-out git failure's words and exit, each read by enumeration" $ do
        let readWords =
                [ (ReadListedWorktrees, "listing the worktrees")
                , (ReadRevision, "reading a commit")
                , (ReadStatusWithIgnored, "reading the status with the ignored entries")
                , (ReadGitlinks, "listing the index's gitlinks")
                , (ReadAheadCommits, "listing the commits a branch is ahead by")
                , (ReadPullFetch, "fetching from origin")
                ]
            code128 = fromMaybe (error "128 is nonzero") $ parseNonZeroExit 128
        assertEqual "every read named once" [minBound .. maxBound] (map fst readWords)
        for_ readWords $ \(which, words') -> do
            let exited = WorktreeGitExited WorktreeExitedData {read = which, code = code128, line = "fatal: x"}
                unexpected = WorktreeOutputUnexpected WorktreeUnexpectedData {read = which, why = "odd"}
            assertEqual ("the words of git exiting " <> show which) ("git exited 128 " <> words' <> ": fatal: x") $
                describeGitWorktreeFailure exited
            assertEqual
                ("the words of odd output " <> show which)
                ("git printed something unexpected " <> words' <> ": odd")
                (describeGitWorktreeFailure unexpected)
            assertEqual ("the exit of git exiting " <> show which) Unreachable $ gitWorktreeFailureExit exited
            assertEqual ("the exit of odd output " <> show which) Unreachable $ gitWorktreeFailureExit unexpected
        assertEqual "the exit of git not running" Unreachable $
            gitWorktreeFailureExit $
                WorktreeGitUnavailable $
                    ProgramNotFound "git"
    , testCase "the worktrees' porcelain record, a range's commit line and a -U0 hunk, parsed; bad ones refused" $ do
        parseWorktrees "worktree /w\0HEAD a\0branch refs/heads/main\0\0worktree /w/t\0HEAD b\0detached\0\0"
            @?= Right [Worktree "/w" (Just $ branch "main") Unlocked, Worktree "/w/t" Nothing Unlocked]
        parseWorktrees "HEAD a\0\0" @?= Left "not a worktree record: HEAD a"
        assertEqual
            "a record git marks prunable is left out"
            (Right [Worktree "/w" (Just $ branch "main") Unlocked])
            ( parseWorktrees $
                "worktree /w\0HEAD a\0branch refs/heads/main\0\0worktree /gone\0HEAD b\0branch refs/heads/topic\0"
                    <> "prunable gitdir file points to non-existent location\0\0"
            )
        let sha = fullSha "a"
        parseRangeCommits (sha.unSha <> " Add a\0" <> sha.unSha <> " \0")
            @?= Right [RangeCommit sha "Add a", RangeCommit sha ""]
        parseRangeCommits "nonsense here\0" @?= Left "not a full commit id (40 lowercase hex digits): nonsense"
        parseHunks "diff --git a.hs a.hs\n--- a.hs\n+++ a.hs\n@@ -3 +3,2 @@ f\n-old\n+new\n+more\n@@ -9 +10,0 @@\n-x\n"
            @?= Right [Hunk "a.hs" 3 2 [HunkLine 3 "new", HunkLine 4 "more"], Hunk "a.hs" 10 0 []]
        parseHunks "+++ /dev/null\n@@ -1 +0,0 @@\n-gone\n" @?= Right []
        parseHunks "+++ a.hs\n@@ nonsense @@\n" @?= Left "not a hunk header: @@ nonsense @@"
    ]


-- | Add the bare origin beside the checkout as the submodule @m@ and
-- commit it.
submoduleAdded :: FilePath -> IO ()
submoduleAdded repo = do
    let source = takeDirectory repo </> "origin.git"
    -- The bare origin's own HEAD names no branch it holds, so the add names main.
    _ <-
        gitIn repo ["-c", "protocol.file.allow=always", "submodule", "--quiet", "add", "-b", "main", T.pack source, "m"]
    void $ commitIn repo "Add the submodule m"


-- | Add the submodule @m@ ('submoduleAdded'), set it @ignore = all@ in
-- @.gitmodules@ and commit that, then give @m@ a new commit of its own,
-- so the checkout's pointer has moved.
submoduleIgnoredAll :: FilePath -> IO ()
submoduleIgnoredAll repo = do
    submoduleAdded repo
    _ <- gitIn repo ["config", "-f", ".gitmodules", "submodule.m.ignore", "all"]
    _ <- commitIn repo "Ignore the submodule m"
    writeIn (repo </> "m") "s2.txt" "s2\n"
    _ <- commitIn (repo </> "m") "S2"
    pure ()


-- | Make the repository's own config what the tool's calls read: the
-- helpers' fixed identity, no signing, an empty hooks dir of its own
-- (beside the checkout, so a case can put a hook there) and an empty
-- excludes file in it. The hooks dir's path.
readyForTheTool :: FilePath -> IO FilePath
readyForTheTool repo = do
    let hooks = takeDirectory repo </> "tool-hooks"
    writeIn hooks excludesFileName ""
    mapM_
        (\(key, value) -> gitIn repo ["config", key, value])
        [ ("user.name", "Tester")
        , ("user.email", "tester@example.com")
        , ("commit.gpgsign", "false")
        , ("core.hooksPath", T.pack hooks)
        , ("core.excludesFile", T.pack $ hooks </> excludesFileName)
        ]
    pure hooks


-- | The message file a case writes beside the hooks dir, outside the
-- checkout: @msg.txt@ in the hooks dir's parent.
messageFileBeside :: FilePath -> FilePath
messageFileBeside hooks = takeDirectory hooks </> "msg.txt"


-- | Run git in a repository 'readyForTheTool' set up, its exit not
-- checked.
gitInMayFail :: FilePath -> [Text] -> IO ()
gitInMayFail repo arguments =
    void $ runEff $ runProcessIO $ runProgram Argv {program = "git", arguments = ["-C", T.pack repo] <> arguments}


-- | The reads and the writes a merged pull request's close-out makes
-- (what @pr finish@ does for one merged pull request), against real git
-- through 'runGitWorktreeProcess', each case what git does that the run
-- rests on: an untracked file declining the worktree's removal and an
-- ignored entry going with it; the head's pattern refspec under
-- @--prune@ in a single-branch clone (the branches whose names start with
-- the head's name tracked, no other, the deleted head's ref pruned, the
-- pull ref's commit, @refs\/pull\/\<n\>\/head@, brought in); the ref
-- move declining a tip that moved since the caller read it; the
-- fast-forward declining a diverged branch; the removal and then the
-- branch's deletion run while the process's working directory is the
-- worktree being removed, git called on the main checkout's path; every
-- operation once, each read answering and each write taken, with the
-- switch to a new branch in a single-branch clone among them; a base the
-- remote deleted, which fails no fetch; a gitlink with no @.gitmodules@
-- entry, read; every commit a branch is ahead by; a fast-forward that
-- merges into the branch checked out, not the one named; and the
-- worktree list's parse and the refspecs, a pure case. Each case with
-- real git runs under the repository's own config ('readyForTheTool').
worktreeGitTests :: [TestTree]
worktreeGitTests =
    [ testCase "a worktree with an untracked file is declined; with an ignored entry alone it is removed with it" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            writeIn repo ".gitignore" "build/\n"
            _ <- commitIn repo "Ignore the build"
            let linked = takeDirectory repo </> "linked"
            _ <- gitIn repo ["worktree", "add", "-q", "-b", "topic", T.pack linked]
            writeIn linked "notes.txt" "a draft\n"
            declined <- assertRight =<< worktreeGit (removeWorktree repo linked)
            case declined of
                WriteDeclined output -> assertContains "untracked" output.stderr
                WriteTaken -> assertFailure "git took the removal of a worktree with an untracked file"
            removeFile $ linked </> "notes.txt"
            writeIn linked "build/out.o" "object\n"
            rows <- assertRight =<< worktreeGit (statusWithIgnored linked)
            assertEqual "the ignored directory is one ignored row" [StatusRow Ignored Ignored "build/" Nothing] rows
            worktreeGit (removeWorktree repo linked) >>= (@?= Right WriteTaken)
            doesDirectoryExist linked
                >>= assertEqual "the worktree's directory, its ignored entry with it, is gone" False
    , testCase
        ( "the pruning fetch in a single-branch clone: the head's branches tracked and no other, a pull ref's commit"
            <> " brought in, and the head's ref pruned once the remote deleted the branch"
        )
        $ withScratchRepo
        $ \repo -> do
            _ <- readyForTheTool repo
            for_ ["feature", "feature-two", "other"] $ \name -> gitIn repo ["push", "-q", "origin", "main:" <> name]
            _ <- gitIn repo ["checkout", "-q", "-b", "elsewhere"]
            writeIn repo "e.txt" "e\n"
            pullHead <- commitIn repo "A commit only the pull ref holds"
            _ <- gitIn repo ["push", "-q", "origin", "elsewhere:refs/pull/1/head"]
            let clone = takeDirectory repo </> "single"
                origin = takeDirectory repo </> "origin.git"
                fetches =
                    PullFetchRefs {number = PullNumber 1, base = branch "main", headBranch = branch "feature"} :| []
            -- Over file://, so git's transport runs and the clone holds what it fetched alone (a plain
            -- local path copies the whole object store).
            _ <-
                gitIn
                    (takeDirectory repo)
                    ["clone", "-q", "--single-branch", "--branch", "main", "file://" <> T.pack origin, T.pack clone]
            _ <- readyForTheTool clone
            worktreeGit (revisionCommit clone $ CommitById pullHead) >>= (@?= Right Nothing)
            worktreeGit (fetchPullRefs clone fetches) >>= (@?= Right ())
            tracked <- T.lines <$> gitIn clone ["for-each-ref", "--format=%(refname)", "refs/remotes"]
            assertEqual
                "the base and the branches the head's name starts, no other"
                ["refs/remotes/origin/feature", "refs/remotes/origin/feature-two", "refs/remotes/origin/main"]
                (sort tracked)
            pulled <- worktreeGit (revisionCommit clone $ CommitById pullHead)
            assertEqual "the pull ref's commit is in the clone after the fetch" (Right $ Just pullHead) pulled
            _ <- gitIn repo ["push", "-q", "origin", "--delete", "feature"]
            worktreeGit (fetchPullRefs clone fetches) >>= (@?= Right ())
            worktreeGit (revisionCommit clone $ RemoteBranch $ branch "feature") >>= (@?= Right Nothing)
            kept <- worktreeGit (revisionCommit clone $ RemoteBranch $ branch "feature-two")
            assertEqual "a branch the head's name starts, still on the remote, stays" True $
                either (const False) (/= Nothing) kept
    , testCase "the ref move declines once the branch left the tip read, and moves it from the tip read" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            first' <- assertRight =<< run (headSha repo)
            writeIn repo "a.txt" "a\n"
            second <- commitIn repo "Second"
            _ <- gitIn repo ["branch", "side", second.unSha]
            moved <- assertRight =<< worktreeGit (moveBranchRef repo (branch "side") first' first')
            case moved of
                WriteDeclined _ -> pure ()
                WriteTaken -> assertFailure "git moved a ref from a tip it no longer pointed at"
            worktreeGit (moveBranchRef repo (branch "side") first' second) >>= (@?= Right WriteTaken)
            worktreeGit (revisionCommit repo $ LocalBranch $ branch "side") >>= (@?= Right (Just first'))
    , testCase "the fast-forward takes a branch behind its remote-tracking branch and declines a diverged one" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            writeIn repo "a.txt" "a\n"
            ahead <- commitIn repo "Ahead"
            _ <- gitIn repo ["push", "-q", "origin", "main"]
            _ <- gitIn repo ["reset", "-q", "--hard", "HEAD~1"]
            worktreeGit (fastForwardBranch repo $ branch "main") >>= (@?= Right WriteTaken)
            worktreeGit (revisionCommit repo $ LocalBranch $ branch "main") >>= (@?= Right (Just ahead))
            _ <- gitIn repo ["checkout", "-q", "-b", "other"]
            writeIn repo "d.txt" "d\n"
            _ <- commitIn repo "The remote's side"
            _ <- gitIn repo ["push", "-q", "-f", "origin", "other:main"]
            _ <- gitIn repo ["checkout", "-q", "main"]
            writeIn repo "c.txt" "c\n"
            _ <- commitIn repo "The local side"
            _ <- gitIn repo ["fetch", "-q", "origin"]
            diverged <- assertRight =<< worktreeGit (fastForwardBranch repo $ branch "main")
            case diverged of
                WriteDeclined _ -> pure ()
                WriteTaken ->
                    assertFailure "git fast-forwarded a branch holding a commit its remote-tracking branch lacks"
    , testCase "the removal, then the branch's deletion, from inside the removed worktree by the main checkout's path" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            let linked = takeDirectory repo </> "linked"
            _ <- gitIn repo ["worktree", "add", "-q", "-b", "topic", T.pack linked]
            (removed, deleted) <- withCurrentDirectory linked $ do
                removed <- worktreeGit (removeWorktree repo linked)
                deleted <- worktreeGit (deleteBranch repo $ branch "topic")
                pure (removed, deleted)
            assertEqual "the removal, from inside the worktree it removes" (Right WriteTaken) removed
            assertEqual "the deletion after it, from the directory now gone" (Right WriteTaken) deleted
            worktreeGit (revisionCommit repo $ LocalBranch $ branch "topic") >>= (@?= Right Nothing)
    , testCase "every operation once: each read answers, each write is taken, the new branch in a single-branch clone" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            _ <- gitIn repo ["push", "-q", "origin", "main:base", "main:refs/pull/3/head"]
            let clone = takeDirectory repo </> "single"
                origin = takeDirectory repo </> "origin.git"
                linked = takeDirectory repo </> "linked"
            _ <-
                gitIn
                    (takeDirectory repo)
                    ["clone", "-q", "--single-branch", "--branch", "main", T.pack origin, T.pack clone]
            _ <- readyForTheTool clone
            tip <- assertRight =<< run (headSha clone)
            _ <- gitIn clone ["worktree", "add", "-q", "-b", "topic", T.pack linked]
            _ <- gitIn clone ["worktree", "lock", T.pack linked]
            listed <- assertRight =<< worktreeGit (listWorktrees clone)
            assertEqual
                "the main checkout, then the linked one, locked"
                [(clone, Just $ branch "main", Unlocked), (linked, Just $ branch "topic", Locked)]
                [(found.path, found.branch, found.lock) | found <- listed.main : listed.linked]
            _ <- gitIn clone ["worktree", "unlock", T.pack linked]
            worktreeGit (revisionCommit clone $ LocalBranch $ branch "main") >>= (@?= Right (Just tip))
            worktreeGit (revisionCommit clone $ RemoteBranch $ branch "main") >>= (@?= Right (Just tip))
            worktreeGit (revisionCommit clone $ CommitById tip) >>= (@?= Right (Just tip))
            worktreeGit (statusWithIgnored linked) >>= (@?= Right [])
            worktreeGit (gitlinkPaths linked) >>= (@?= Right [])
            worktreeGit (aheadCommits clone tip tip) >>= (@?= Right [])
            let fetches = PullFetchRefs {number = PullNumber 3, base = branch "base", headBranch = branch "topic"} :| []
            worktreeGit (fetchPullRefs clone fetches) >>= (@?= Right ())
            worktreeGit (removeWorktree clone linked) >>= (@?= Right WriteTaken)
            worktreeGit (switchToNewBranch clone $ branch "base") >>= (@?= Right WriteTaken)
            worktreeGit (switchToBranch clone $ branch "main") >>= (@?= Right WriteTaken)
            worktreeGit (deleteBranch clone $ branch "topic") >>= (@?= Right WriteTaken)
            worktreeGit (fastForwardBranch clone $ branch "main") >>= (@?= Right WriteTaken)
            worktreeGit (moveBranchRef clone (branch "base") tip tip) >>= (@?= Right WriteTaken)
    , testCase "a base the remote deleted fails no fetch, and its stale remote-tracking ref is pruned" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            _ <- gitIn repo ["push", "-q", "origin", "main:stack", "main:topic", "main:refs/pull/1/head"]
            let clone = takeDirectory repo </> "single"
                origin = takeDirectory repo </> "origin.git"
                fetches =
                    PullFetchRefs {number = PullNumber 1, base = branch "stack", headBranch = branch "topic"} :| []
            _ <-
                gitIn
                    (takeDirectory repo)
                    ["clone", "-q", "--single-branch", "--branch", "main", "file://" <> T.pack origin, T.pack clone]
            _ <- readyForTheTool clone
            worktreeGit (fetchPullRefs clone fetches) >>= (@?= Right ())
            fetched <- worktreeGit (revisionCommit clone $ RemoteBranch $ branch "stack")
            assertEqual "the base fetched while the remote has it" True (either (const False) (/= Nothing) fetched)
            _ <- gitIn repo ["push", "-q", "origin", "--delete", "stack"]
            worktreeGit (fetchPullRefs clone fetches) >>= (@?= Right ())
            worktreeGit (revisionCommit clone $ RemoteBranch $ branch "stack") >>= (@?= Right Nothing)
    , testCase "a gitlink with no .gitmodules entry is read, where git submodule status fails" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            let nested = repo </> "sub"
            _ <- gitIn repo ["init", "-q", T.pack nested]
            writeIn nested "s.txt" "s\n"
            _ <- commitIn nested "The nested commit"
            _ <- gitIn repo ["add", "sub"]
            worktreeGit (gitlinkPaths repo) >>= (@?= Right ["sub"])
    , testCase "every commit a tip holds that a commit lacks, a merged side branch's among them" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            base <- assertRight =<< run (headSha repo)
            _ <- gitIn repo ["checkout", "-q", "-b", "side"]
            writeIn repo "s.txt" "s\n"
            _ <- commitIn repo "Side work"
            _ <- gitIn repo ["checkout", "-q", "main"]
            writeIn repo "l.txt" "l\n"
            _ <- commitIn repo "Local work"
            _ <- gitIn repo ["merge", "-q", "--no-ff", "-m", "Local merge", "side"]
            tip <- assertRight =<< run (headSha repo)
            ahead <- assertRight =<< worktreeGit (aheadCommits repo base tip)
            assertEqual "every commit, the side branch's among them" ["Local merge", "Local work", "Side work"] $
                sort (map (.subject) ahead)
    , testCase "git merges into the branch a worktree has checked out, whatever the fast-forward names" $
        withScratchRepo $ \repo -> do
            _ <- readyForTheTool repo
            writeIn repo "a.txt" "a\n"
            ahead <- commitIn repo "Ahead"
            _ <- gitIn repo ["push", "-q", "origin", "main"]
            _ <- gitIn repo ["reset", "-q", "--hard", "HEAD~1"]
            before <- assertRight =<< run (headSha repo)
            _ <- gitIn repo ["checkout", "-q", "-b", "topic"]
            worktreeGit (fastForwardBranch repo $ branch "main") >>= (@?= Right WriteTaken)
            worktreeGit (revisionCommit repo $ LocalBranch $ branch "topic") >>= (@?= Right (Just ahead))
            worktreeGit (revisionCommit repo $ LocalBranch $ branch "main") >>= (@?= Right (Just before))
    , testCase
        ( "the worktree list's parse and the close-out's refspecs: a locked record, a prunable one left out, a"
            <> " field that only starts with a mark's name passed over"
        )
        $ do
            parseWorktrees
                ( "worktree /w\0HEAD x\0branch refs/heads/main\0\0worktree /l\0HEAD y\0detached\0locked why\0\0"
                    <> "worktree /p\0prunable gone\0\0worktree /q\0HEAD z\0prunablex\0\0"
                )
                @?= Right
                    [ Worktree {path = "/w", branch = Just $ branch "main", lock = Unlocked}
                    , Worktree {path = "/l", branch = Nothing, lock = Locked}
                    , Worktree {path = "/q", branch = Nothing, lock = Unlocked}
                    ]
            pullFetchRefspecs
                (PullFetchRefs {number = PullNumber 7, base = branch "main", headBranch = branch "topic"} :| [])
                @?= [ "+refs/heads/main*:refs/remotes/origin/main*"
                    , "+refs/heads/topic*:refs/remotes/origin/topic*"
                    , "refs/pull/7/head"
                    ]
    ]


-- | The close-out's git interpreter and the git interpreter over the
-- real programs.
worktreeGit :: Eff '[GitWorktree, Git, GitPush, Process, IOE] a -> IO a
worktreeGit = runEff . runProcessIO . runGitPushProcess . runGitProcess . runGitWorktreeProcess
