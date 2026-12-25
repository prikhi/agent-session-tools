{- | The @commit@ command on the fakes, through its public surface alone
(the pure decisions are "AgentSessionTools.Commit.DecisionsTest", inside
the fence). The world holds one checkout at the builders' root: @a.txt@
modified in the work tree, @b.txt@ staged, which the run does not name,
@new.txt@ untracked, and the message file @msg.txt@ at the root; the
commit it reads back is @c@, holding @a.txt@ and @new.txt@ with a clean
message, @b.txt@ still staged after it. Cases: committed (its golden),
the stage and the commit asked for with the message file's absolute
path and the paths from the root; from a subdirectory, @../@ included;
nothing to commit (its golden), an unchanged path beside a changed one,
and a path with a status row whose file on disk is the same as in
@HEAD@ (@MM@, @AD@), listed still staged; both halves of a rename; each
refusal beside the case that passes, and several at once, with no write
made (a named tracked file that is now a directory, a path with a
closing slash printed as typed, a path under a file, and half a rename
named by its old path or beside a removal or an unchanged path, exit 3,
among them); a submodule committed though it is a directory; a tracked
directory replaced by a file, a tracked file replaced by a directory, a
file moved into a directory at its old path (@R  f -> f/y@), a
directory's one file moved to its name (@R  d/x -> d@), a rename beside
a new file under its old path (@R  a -> b@, @?? a/y@), a rename's new
path and an intent-to-add path over a removed file, the displaced
entries' removal read back as planned; the read-back differing (its
golden), a committed path staged again and a path a hook staged into
the commit among it; git declining the commit (its
golden) and the stage (its golden); the errors, git that could not run
at either write and a named path's kind unread among them; the request
count; the exit lists tied both ways; the fake's read of the paths that
differ from @HEAD@, which lists no untracked and no unchanged path; the
text forms, the nothing-to-commit WARN line among them. The fake's
@HEAD@ is never unborn, so the unborn-@HEAD@ clauses are the decisions
test's alone.

Coverage gaps: the wiring ("Console.AgentSessionTools.Command.Commit")
is outside the suite's reach, and four of its lines feed the command:
the terms, every profile's through @scanTerms profiles@ (@scanTerms@ is
tested in "AgentSessionTools.ScanTest"); the checkout root (@root@, from
@checkoutRoot@ alone, no origin read) and the working directory (@cwd@)
handed in 'CommitInput', which these cases pass themselves; the run with
no profile in use, since @everyProfile@ reads every profile and requires
none, while a @--profile NAME@ naming no profile file stops the run
(exit 2); and the stops' printing (@orStop@ and @orStops@ calling
@commitStop@ and @commitRefusalStops@, whose lines are
"AgentSessionTools.RenderTest"'s). Their live runs at the close: a
message holding a term of a profile not in use refused; a path named
from a subdirectory committed under its path from the root; a run in a
checkout no profile names, and in one with no @origin@ remote,
committing; @commit --profile nope ...@ stopping with @no profile named
nope@, exit 2; two refusals printing two stop lines.
-}
module AgentSessionTools.CommitTest
    ( tests
    ) where

import Data.List (nub, sort)
import Data.List.NonEmpty (NonEmpty (..))
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Effectful (Eff, runPureEff)
import Effectful.State.Static.Local (State)
import System.FilePath ((</>))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, assertFailure, testCase, (@?=))

import Data.ByteString qualified as BS
import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertLeft, assertNotContains, assertRight, assertVerdictAscii)
import AgentSessionTools.Build (bodyOnDisk, fullSha, root, term)
import AgentSessionTools.Cli.Commit (commitExitHelp, commitRequests)
import AgentSessionTools.Commit (CommitInput (..), commitPaths)
import AgentSessionTools.Commit.Types
    ( CommitDeclinedData (..)
    , CommitDifference (..)
    , CommitDiffersData (..)
    , CommitError (..)
    , CommitRefusal (..)
    , CommitReport (..)
    , CommittedData (..)
    , Decline (..)
    , DeclinedWrite (..)
    , NothingToCommitData (NothingToCommitData)
    , RenameHalfData (..)
    , TermOnLine (..)
    , commitErrorExit
    , commitExit
    , commitRefusalExit
    )
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake
    ( CommittedOnlyData (..)
    , FakeCall (..)
    , FakeCheckout (..)
    , World (..)
    , emptyWorld
    , fakeCheckout
    , isGitHubCall
    , runFake
    , runFilesFake
    , runGitFake
    )
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files)
import AgentSessionTools.Git
    ( Git
    , GitDeclinedData (..)
    , GitExitedData (..)
    , GitFailure (..)
    , GitRead (..)
    , GitWriteExit (..)
    , InProgress (..)
    , StatusLetter (..)
    , StatusRow (..)
    , TrackedFile (..)
    , TrackedKind (..)
    , changedFromHead
    , statusRowsEachFile
    )
import AgentSessionTools.GitHub.Types (NonZeroExit, Sha (..), parseNonZeroExit)
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Private (Term, attributionTrailer, everyTerm)
import AgentSessionTools.Process (ProcessFailure (..))
import AgentSessionTools.Render (renderCommit)


-- | The commit group.
tests :: TestTree
tests =
    testGroup
        "commit"
        [ testGroup "the commit" commitTests
        , testGroup "the refusals" refusalTests
        , testGroup "the read-back and git's declines" declineTests
        , testGroup "the errors" errorTests
        , testGroup "the laws" lawTests
        , testGroup "the text form" textTests
        ]


-- | The runs that commit or find nothing to commit: the writes asked
-- for, the paths placed from the working directory, and the paths with
-- no change against @HEAD@.
commitTests :: [TestTree]
commitTests =
    [ testCase "the named paths committed: the untracked one staged first, the message file absolute, read back" $ do
        let (result, _, calls) = commitOn world anInput
        report <- assertRight result >>= assertRight
        report @?= Committed landed
        assertGolden "commit.json" report
        calls
            @?= [ StagedPaths ("new.txt" :| [])
                , CommittedOnly CommittedOnlyData {messageFile = root </> "msg.txt", paths = "a.txt" :| ["new.txt"]}
                ]
        exitCode (commitExit report) @?= exitCode Done
    , testCase "a tracked path alone stages nothing: the commit is the one write" $ do
        let (result, _, calls) = commitOn (world `withCommitPaths` ["a.txt"]) $ withPaths ("a.txt" :| [])
        report <- assertRight result >>= assertRight
        assertEqual "the paths the commit holds" ["a.txt"] $ committedPaths report
        calls @?= [CommittedOnly CommittedOnlyData {messageFile = root </> "msg.txt", paths = "a.txt" :| []}]
    , testCase "from a subdirectory: the paths and the message file read from it, the paths committed from root" $ do
        let inSub = root </> "sub"
            held =
                (rowsBefore [row Unmodified Modified "sub/x.hs"] `withCommitPaths` ["sub/x.hs"])
                    { disk = Map.fromList [(inSub </> "msg.txt", bodyOnDisk "Edit x\n")]
                    }
            (result, _, calls) = commitOn held anInput {directory = inSub, paths = "./x.hs" :| []}
        report <- assertRight result >>= assertRight
        assertEqual "the paths the commit holds" ["sub/x.hs"] $ committedPaths report
        calls @?= [CommittedOnly CommittedOnlyData {messageFile = inSub </> "msg.txt", paths = "sub/x.hs" :| []}]
    , testCase "from a subdirectory, ../a.txt commits the checkout's a.txt" $ do
        let inSub = root </> "sub"
            held =
                (world `withCommitPaths` ["a.txt"]) {disk = Map.fromList [(inSub </> "msg.txt", bodyOnDisk "Edit a\n")]}
            (result, _, calls) = commitOn held anInput {directory = inSub, paths = "../a.txt" :| []}
        report <- assertRight result >>= assertRight
        assertEqual "the paths the commit holds" ["a.txt"] $ committedPaths report
        calls @?= [CommittedOnly CommittedOnlyData {messageFile = inSub </> "msg.txt", paths = "a.txt" :| []}]
    , testCase "every named path unchanged: nothing to commit, nothing written" $ do
        let (result, _, calls) = commitOn world $ withPaths ("tracked.txt" :| [])
        report <- assertRight result >>= assertRight
        report @?= nothingToCommit ("tracked.txt" :| []) []
        assertGolden "commit-nothing.json" report
        filter isWrite calls @?= []
        exitCode (commitExit report) @?= exitCode Done
    , testCase "an unchanged path beside a changed one: listed as unchanged, the changed one committed" $ do
        let (result, _, calls) = commitOn (world `withCommitPaths` ["a.txt"]) $ withPaths ("a.txt" :| ["tracked.txt"])
        report <- assertRight result >>= assertRight
        case report of
            Committed committed -> assertEqual "the unchanged paths" ["tracked.txt"] committed.unchanged
            other -> assertFailure $ "expected Committed, got " <> show other
        calls @?= [CommittedOnly CommittedOnlyData {messageFile = root </> "msg.txt", paths = "a.txt" :| []}]
    , testCase "a change staged then put back (MM) alone: nothing to commit, nothing written, a.txt still staged" $ do
        let held = rowsBeforeAsHead [row Modified Modified "a.txt"] ["a.txt"]
            (result, _, calls) = commitOn held $ withPaths ("a.txt" :| [])
        report <- assertRight result >>= assertRight
        report @?= nothingToCommit ("a.txt" :| []) ["a.txt"]
        assertEqual "no write is made for a path whose work tree equals HEAD" [] $ filter isWrite calls
    , testCase "MM beside a changed path: the MM path unchanged, the changed one committed" $ do
        let held =
                rowsBeforeAsHead [row Modified Modified "a.txt", row Unmodified Modified "tracked.txt"] ["a.txt"]
                    `withCommitPaths` ["tracked.txt"]
            (result, _, calls) = commitOn held $ withPaths ("a.txt" :| ["tracked.txt"])
        report <- assertRight result >>= assertRight
        case report of
            Committed committed -> assertEqual "the MM path is unchanged" ["a.txt"] committed.unchanged
            other -> assertFailure $ "expected Committed, got " <> show other
        calls @?= [CommittedOnly CommittedOnlyData {messageFile = root </> "msg.txt", paths = "tracked.txt" :| []}]
    , testCase "a new file staged then deleted (AD): unchanged, nothing written" $ do
        let held = rowsBeforeAsHead [row Added Deleted "a.txt"] ["a.txt"]
            (result, _, calls) = commitOn held $ withPaths ("a.txt" :| [])
        report <- assertRight result >>= assertRight
        report @?= nothingToCommit ("a.txt" :| []) ["a.txt"]
        assertEqual "no write is made for an AD path" [] $ filter isWrite calls
    , testCase "both halves of a staged rename named: committed together, in one call" $ do
        let held = rowsAround [renamed "new.hs" "old.hs"] [] `withCommitPaths` ["new.hs", "old.hs"]
            (result, _, calls) = commitOn held $ withPaths ("new.hs" :| ["old.hs"])
        report <- assertRight result >>= assertRight
        assertEqual "the paths the commit holds" ["new.hs", "old.hs"] $ committedPaths report
        calls @?= [CommittedOnly CommittedOnlyData {messageFile = root </> "msg.txt", paths = "new.hs" :| ["old.hs"]}]
    , testCase "a submodule git tracks is committed, though it is a directory on disk" $ do
        let held =
                ( heldWith $ \checkout ->
                    checkout
                        { statusReads = [row Unmodified Modified "m"] :| [[]]
                        , tracked = [TrackedFile {path = "m", kind = Submodule}]
                        , pathsByCommit = Map.fromList [(commitC, ["m"])]
                        }
                )
                    { disk = Map.fromList [(root </> "msg.txt", bodyOnDisk "Move m\n"), (root </> "m/x", "x\n")]
                    }
            (result, _, calls) = commitOn held $ withPaths ("m" :| [])
        report <- assertRight result >>= assertRight
        assertEqual "the paths the commit holds" ["m"] $ committedPaths report
        calls @?= [CommittedOnly CommittedOnlyData {messageFile = root </> "msg.txt", paths = "m" :| []}]
    , testCase "a tracked directory replaced by a file: the file staged, it and the removed file in it committed" $ do
        let held = directoryNowFile `withCommitPaths` ["d", "d/x"]
            (result, _, calls) = commitOn held $ withPaths ("d" :| ["d/x"])
        report <- assertRight result >>= assertRight
        assertEqual "the file and the removed file under it are committed" ["d", "d/x"] $ committedPaths report
        calls
            @?= [ StagedPaths ("d" :| [])
                , CommittedOnly CommittedOnlyData {messageFile = root </> "msg.txt", paths = "d" :| ["d/x"]}
                ]
    , testCase "a tracked directory replaced by a file, the file alone named: the removed file reads back planned" $ do
        let held = directoryNowFile `withCommitPaths` ["d", "d/x"]
            (result, _, _) = commitOn held $ withPaths ("d" :| [])
        report <- assertRight result >>= assertRight
        assertEqual "the file's stage takes the tracked file under it out, and the commit holds both" ["d", "d/x"] $
            committedPaths report
    , testCase "a tracked file replaced by a directory: the file in it committed, the old file's removal with it" $ do
        let swapped checkout =
                checkout
                    { statusReads = [row Unmodified Deleted "f", row Untracked Untracked "f/y"] :| [[]]
                    , tracked = [TrackedFile {path = "f", kind = RegularFile}]
                    , pathsByCommit = Map.fromList [(commitC, ["f", "f/y"])]
                    }
            held = heldWith swapped `withDisk` [("f/y", "y\n")]
            (result, _, calls) = commitOn held $ withPaths ("f/y" :| [])
        report <- assertRight result >>= assertRight
        assertEqual
            "the commit holds the new file and the removal it displaced, as planned"
            ( Committed
                CommittedData {sha = commitC, subject = "Add a", paths = ["f", "f/y"], unchanged = [], stillStaged = []}
            )
            report
        calls
            @?= [ StagedPaths ("f/y" :| [])
                , CommittedOnly CommittedOnlyData {messageFile = root </> "msg.txt", paths = "f/y" :| []}
                ]
    , testCase "a file moved into a directory at its old path, staged (R f -> f/y): f/y alone commits, clean" $ do
        let moved = swappedBy [renamed "f/y" "f"]
            (result, _, calls) = commitOn moved $ withPaths ("f/y" :| [])
        report <- assertRight result >>= assertRight
        assertEqual "the commit holds the moved file and its old path's removal, as planned" swapLanded report
        calls @?= [CommittedOnly CommittedOnlyData {messageFile = root </> "msg.txt", paths = "f/y" :| []}]
    , testCase "a directory's one file moved to its name, staged (R d/x -> d): d alone commits, clean" $ do
        let collapsed =
                heldWith
                    ( \checkout ->
                        checkout {statusReads = [renamed "d" "d/x"] :| [[]], tracked = [TrackedFile "d" RegularFile]}
                    )
                    `withDisk` [("d", "x\n")]
                    `withCommitPaths` ["d", "d/x"]
            (result, _, calls) = commitOn collapsed $ withPaths ("d" :| [])
        report <- assertRight result >>= assertRight
        assertEqual
            "the commit holds d and the removal of d/x, as git commits it, read back clean"
            (cleanlyHolding ["d", "d/x"])
            report
        calls @?= [CommittedOnly CommittedOnlyData {messageFile = root </> "msg.txt", paths = "d" :| []}]
    , testCase "a renamed to b, a new a/y named with b (R a -> b, ?? a/y): both commit, a displaced, clean" $ do
        let besideNew =
                heldWith
                    ( \checkout ->
                        checkout
                            { statusReads = [renamed "b" "a", row Untracked Untracked "a/y"] :| [[]]
                            , tracked = [TrackedFile "b" RegularFile]
                            }
                    )
                    `withDisk` [("b", "a\n"), ("a/y", "y\n")]
                    `withCommitPaths` ["a", "a/y", "b"]
            (result, _, calls) = commitOn besideNew $ withPaths ("b" :| ["a/y"])
        report <- assertRight result >>= assertRight
        assertEqual
            "the commit holds b, a/y and the removal of a, as planned"
            (cleanlyHolding ["a", "a/y", "b"])
            report
        calls
            @?= [ StagedPaths ("a/y" :| [])
                , CommittedOnly CommittedOnlyData {messageFile = root </> "msg.txt", paths = "b" :| ["a/y"]}
                ]
    , testCase "a rename's new path over a removed file (R a -> f/y beside D f): committed, read back clean" $ do
        let renamedOver = swappedBy [row Deleted Unmodified "f", renamed "f/y" "a"] `withCommitPaths` ["a", "f", "f/y"]
            (result, _, _) = commitOn renamedOver $ withPaths ("a" :| ["f/y"])
        report <- assertRight result >>= assertRight
        assertEqual "the removal of f is planned, no difference" ["a", "f", "f/y"] $ committedPaths report
    , testCase "an intent-to-add path over a removed file ( A f/y beside D f): committed, read back clean" $ do
        let intended = swappedBy [row Deleted Unmodified "f", row Unmodified Added "f/y"]
            (result, _, calls) = commitOn intended $ withPaths ("f/y" :| [])
        report <- assertRight result >>= assertRight
        assertEqual "the commit holds the new file and the removal of f, as planned" swapLanded report
        calls @?= [CommittedOnly CommittedOnlyData {messageFile = root </> "msg.txt", paths = "f/y" :| []}]
    ]
  where
    -- The main world with the rows before the commit, nothing staged after
    -- it, f/y the one tracked entry and on disk, and the commit holding f
    -- and f/y.
    swappedBy rows =
        heldWith (\checkout -> checkout {statusReads = rows :| [[]], tracked = [TrackedFile "f/y" RegularFile]})
            `withDisk` [("f/y", "y\n")]
            `withCommitPaths` ["f", "f/y"]
    swapLanded = cleanlyHolding ["f", "f/y"]
    -- The commit c holding the paths, read back as planned, nothing
    -- unchanged and nothing still staged.
    cleanlyHolding paths =
        Committed CommittedData {sha = commitC, subject = "Add a", paths, unchanged = [], stillStaged = []}


-- | Each refusal beside the case that passes, and several at once, with
-- no write made.
refusalTests :: [TestTree]
refusalTests =
    [ testCase "the message: not UTF-8 alone; else empty, and each private term hit" $ do
        refusalsOn world {disk = Map.fromList [(root </> "msg.txt", BS.pack [0x41, 0xff])]} anInput
            >>= (@?= [MessageNotUtf8 1])
        refusalsOn (messageOf " \n\t\n") anInput >>= (@?= [MessageEmpty])
        refusalsOn (messageOf "Add a\n\nSee secret-host.") anInput
            >>= (@?= [MessageTermFound TermOnLine {line = 3, term = term "secret-host"}])
        refusalsOn (messageOf attribution) anInput
            >>= (@?= [MessageTermFound TermOnLine {line = 3, term = attributionTrailer}])
    , testCase "a merge or a cherry-pick in progress" $ do
        refusalsOn (heldWith $ \held -> held {inProgress = Just MergeInProgress}) anInput
            >>= (@?= [CommitBlocked MergeInProgress])
        refusalsOn (heldWith $ \held -> held {inProgress = Just CherryPickInProgress}) anInput
            >>= (@?= [CommitBlocked CherryPickInProgress])
    , testCase "a path absolute or climbing out of the checkout, as given" $
        refusalsOn world (withPaths ("/srv/elsewhere" :| ["../a.txt"]))
            >>= (@?= [PathNotUnder "/srv/elsewhere", PathNotUnder "../a.txt"])
    , testCase "a path git does not track with no change: unknown" $
        refusalsOn world (withPaths ("missing.txt" :| [])) >>= (@?= [PathUnknown "missing.txt"])
    , testCase "an untracked nested repository named as n/: refused as a directory, nothing written" $ do
        let held = rowsBefore [row Untracked Untracked "n/"] `withDisk` [("n/x", "x\n")]
        refusals <- refusalsOn held (withPaths ("n/" :| []))
        assertEqual "the directory is refused, named as given with its slash" [PathGivenAsDirectory "n/"] refusals
    , testCase "a tracked directory named: refused as a directory" $ do
        let withDocs checkout = checkout {tracked = [TrackedFile {path = "docs/a.txt", kind = RegularFile}]}
            held = heldWith withDocs `withDisk` [("docs/a.txt", "a\n")]
        refusalsOn held (withPaths ("docs" :| [])) >>= (@?= [PathIsDirectory "docs"])
    , testCase "a tracked file replaced by a directory, named: refused as a directory, which git cannot commit" $ do
        let tracksF checkout =
                checkout
                    { statusReads = [row Unmodified Deleted "f", row Untracked Untracked "f/y"] :| []
                    , tracked = [TrackedFile {path = "f", kind = RegularFile}]
                    }
            held = heldWith tracksF `withDisk` [("f/y", "y\n")]
        refusals <- refusalsOn held (withPaths ("f" :| ["f/y"]))
        assertEqual "the old file's path, a directory now, is refused" [PathIsDirectory "f"] refusals
    , testCase "a path under a file, which git does not track: unknown, not a path the disk would not read" $ do
        refusals <- refusalsOn (world `withDisk` [("a.txt", "a\n")]) (withPaths ("a.txt/b" :| []))
        assertEqual "a path under a file is nothing on disk" [PathUnknown "a.txt/b"] refusals
    , testCase "an unmerged path" $
        refusalsOn (rowsBefore [row Unmerged Unmerged "a.txt"]) (withPaths ("a.txt" :| []))
            >>= (@?= [PathUnmerged "a.txt"])
    , testCase "a removal staged with its file on disk and untracked, after git rm --cached" $
        refusalsOn
            (rowsBefore [row Deleted Unmodified "a.txt", row Untracked Untracked "a.txt"] `withDisk` [("a.txt", "a\n")])
            (withPaths ("a.txt" :| []))
            >>= (@?= [RemovalStagedPathOccupied "a.txt"])
    , testCase "a removal staged after git rm --cached, the file ignored (no row) and on disk: refused" $ do
        let held = rowsBefore [row Deleted Unmodified "secret.env"] `withDisk` [("secret.env", "two\n")]
        refusals <- refusalsOn held (withPaths ("secret.env" :| []))
        assertEqual "the removal with a file at its path is refused" [RemovalStagedPathOccupied "secret.env"] refusals
    , testCase "a removal staged with nothing at its path: committed" $ do
        let held = rowsAround [row Deleted Unmodified "gone.txt"] [] `withCommitPaths` ["gone.txt"]
            (result, _, calls) = commitOn held $ withPaths ("gone.txt" :| [])
        report <- assertRight result >>= assertRight
        assertEqual "the paths the commit holds" ["gone.txt"] $ committedPaths report
        calls @?= [CommittedOnly CommittedOnlyData {messageFile = root </> "msg.txt", paths = "gone.txt" :| []}]
    , testCase "one half of a staged rename, either half named" $ do
        refusalsOn (rowsBefore [renamed "new.hs" "old.hs"]) (withPaths ("new.hs" :| []))
            >>= (@?= [RenameHalf RenameHalfData {named = "new.hs", otherFromDirectory = "old.hs"}])
        refusalsOn (rowsBefore [renamed "new.hs" "old.hs"]) (withPaths ("old.hs" :| []))
            >>= (@?= [RenameHalf RenameHalfData {named = "old.hs", otherFromDirectory = "new.hs"}])
    , testCase "git rm d/x, git mv a d (R a -> d, D d/x), a and d/x named: refused naming d, exit 3" $ do
        let removedBeside =
                renaming [row Deleted Unmodified "d/x", renamed "d" "a"] [TrackedFile "d" RegularFile] [] [("d", "a\n")]
        refusals <- refusedWithExit removedBeside ("a" :| ["d/x"])
        assertEqual
            "the removed d/x displaces nothing, so the old path a is half a rename"
            [RenameHalf RenameHalfData {named = "a", otherFromDirectory = "d"}]
            refusals
    , testCase "a directory's one file moved to its name (R d/x -> d), d/x alone named: refused naming d, exit 3" $ do
        let collapsed = renaming [renamed "d" "d/x"] [TrackedFile "d" RegularFile] [] [("d", "x\n")]
        refusals <- refusedWithExit collapsed ("d/x" :| [])
        assertEqual
            "the old path alone is half a rename"
            [RenameHalf RenameHalfData {named = "d/x", otherFromDirectory = "d"}]
            refusals
    , testCase "a renamed to b, a/y added then removed (AD), b and a/y named: refused naming a, exit 3" $ do
        let besideUnchanged =
                renaming
                    [row Added Deleted "a/y", renamed "b" "a"]
                    [TrackedFile "a/y" RegularFile, TrackedFile "b" RegularFile]
                    ["a/y"]
                    [("b", "a\n")]
        refusals <- refusedWithExit besideUnchanged ("b" :| ["a/y"])
        assertEqual
            "an unchanged a/y with nothing on disk displaces nothing, so b is half a rename"
            [RenameHalf RenameHalfData {named = "b", otherFromDirectory = "a"}]
            refusals
    , testCase "a work-tree rename (mv, then git add -N) named by its new half: refused naming the old" $
        refusalsOn
            (rowsBefore [(renamed "c.txt" "a.txt") {index = Unmodified, workTree = Renamed}])
            (withPaths ("c.txt" :| []))
            >>= (@?= [RenameHalf RenameHalfData {named = "c.txt", otherFromDirectory = "a.txt"}])
    , testCase "from a subdirectory, the rename stop names the other half as typed there" $ do
        let inDocs = root </> "docs"
            held =
                (rowsBefore [renamed "docs/new.txt" "old/old.txt"])
                    { disk = Map.fromList [(inDocs </> "msg.txt", bodyOnDisk "Move\n")]
                    }
        refusalsOn held anInput {directory = inDocs, paths = "new.txt" :| []}
            >>= (@?= [RenameHalf RenameHalfData {named = "docs/new.txt", otherFromDirectory = "../old/old.txt"}])
    , testCase "every refusal at once: the message's, then the block, then the paths in order; nothing written" $ do
        let blocked checkout = checkout {inProgress = Just MergeInProgress}
            held = (messageOf "") {checkout = blocked <$> world.checkout}
            (result, _, calls) = commitOn held $ withPaths ("missing.txt" :| ["../x"])
        refusals <- assertRight result >>= assertLeft
        NE.toList refusals
            @?= [MessageEmpty, CommitBlocked MergeInProgress, PathUnknown "missing.txt", PathNotUnder "../x"]
        filter isWrite calls @?= []
        exitCode (commitRefusalExit refusals) @?= exitCode Refused
    ]


-- | The read-back that differs, and git declining either write.
declineTests :: [TestTree]
declineTests =
    [ testCase "a read-back that differs: a path missing, one not named, a term in the committed message" $ do
        let held =
                heldWith $ \checkout ->
                    checkout
                        { pathsByCommit = Map.fromList [(commitC, ["a.txt", "hook.txt"])]
                        , messagesByCommit = Map.fromList [(commitC, "Add a\n\nsecret-host")]
                        }
            (result, _, _) = commitOn held anInput
        report <- assertRight result >>= assertRight
        case report of
            CommitDiffers differs ->
                NE.toList differs.differences
                    @?= [ MissingPath "new.txt"
                        , NotNamedPath "hook.txt"
                        , TermInCommittedMessage TermOnLine {line = 3, term = term "secret-host"}
                        ]
            other -> assertFailure $ "expected CommitDiffers, got " <> show other
        assertGolden "commit-differs.json" report
        exitCode (commitExit report) @?= exitCode ReadBackDiffers
    , testCase "a hook that changes a committed file and stages it: the read-back differs" $ do
        let after = [row Modified Modified "a.txt", row Modified Unmodified "b.txt"]
            held = heldWith $ \checkout -> checkout {statusReads = worldRows :| [after]}
            (result, _, _) = commitOn held anInput
        report <- assertRight result >>= assertRight
        case report of
            CommitDiffers differs -> do
                assertEqual
                    "the committed path staged again is a difference"
                    [StagedAfterCommit "a.txt"]
                    (NE.toList differs.differences)
                assertEqual "the still-staged list leaves the committed path out" ["b.txt"] $
                    differs.committed.stillStaged
            other -> assertFailure $ "expected CommitDiffers for a committed path staged again, got " <> show other
    , testCase "a path a hook staged into the commit: a difference, never listed as still staged" $ do
        let after = [row Modified Unmodified "b.txt", row Deleted Unmodified "extra"]
            held =
                heldWith $ \checkout ->
                    checkout
                        { statusReads = worldRows :| [after]
                        , pathsByCommit = Map.fromList [(commitC, ["a.txt", "extra", "new.txt"])]
                        }
            (result, _, _) = commitOn held anInput
        report <- assertRight result >>= assertRight
        case report of
            CommitDiffers differs -> do
                assertEqual "the path not named is the difference" [NotNamedPath "extra"] $
                    NE.toList differs.differences
                assertEqual "the still-staged list leaves out the path the commit holds" ["b.txt"] $
                    differs.committed.stillStaged
            other -> assertFailure $ "expected CommitDiffers for a path a hook committed, got " <> show other
    , testCase "git declining the commit: its output reported, the staged path listed, no read-back" $ do
        let held = heldWith $ \checkout -> checkout {commitAnswer = Right declined}
            (result, _, calls) = commitOn held anInput
        report <- assertRight result >>= assertRight
        report @?= NotCommitted (commitDeclined ["new.txt"] hookFailed)
        assertGolden "commit-not-committed.json" report
        length (filter isWrite calls) @?= 2
        exitCode (commitExit report) @?= exitCode SubjectFailed
    , testCase "git declining the stage: no commit asked for" $ do
        let held = heldWith $ \checkout -> checkout {stageAnswer = Right declined}
            (result, _, calls) = commitOn held anInput
        report <- assertRight result >>= assertRight
        report @?= NotCommitted (stageDeclined hookFailed)
        assertGolden "commit-stage-declined.json" report
        filter isWrite calls @?= [StagedPaths ("new.txt" :| [])]
        exitCode (commitExit report) @?= exitCode SubjectFailed
    ]


-- | The errors, and every 'CommitError' through 'commitErrorExit'.
errorTests :: [TestTree]
errorTests =
    [ testCase "a message file not there: the call's to fix, exit 2" $ do
        let (result, _, calls) = commitOn world {disk = Map.empty} anInput
        failure <- assertLeft result
        failure @?= MessageFileUnread (FileFailure (root </> "msg.txt") Missing)
        exitCode (commitErrorExit failure) @?= exitCode UsageError
        filter isWrite calls @?= []
    , testCase "a directory outside the checkout: git's read failed, exit 6" $ do
        let outside = world {disk = Map.fromList [("/elsewhere/msg.txt", bodyOnDisk "Add a\n")]}
            (result, _, _) = commitOn outside anInput {root = "/elsewhere", directory = "/elsewhere"}
        failure <- assertLeft result
        case failure of
            CommitGitFailed (GitExited exited) -> exited.read @?= ReadPrefix
            other -> assertFailure $ "expected CommitGitFailed, got " <> show other
        exitCode (commitErrorExit failure) @?= exitCode Unreachable
    , testCase "a named path whose kind the disk will not give: PathUnread, exit 6, nothing written" $ do
        let held = world {kindRefused = \path -> if path == root </> "a.txt" then Just NoPermission else Nothing}
            (result, _, calls) = commitOn held anInput
        failure <- assertLeft result
        failure @?= PathUnread (FileFailure (root </> "a.txt") NoPermission)
        exitCode (commitErrorExit failure) @?= exitCode Unreachable
        filter isWrite calls @?= []
    , testCase "git that could not run at the stage, or at the commit: CommitGitFailed, exit 6, no read-back" $ do
        let missing = Left $ ProgramNotFound "git"
            (atStage, _, stageCalls) = commitOn (heldWith $ \checkout -> checkout {stageAnswer = missing}) anInput
            (atCommit, _, commitCalls) = commitOn (heldWith $ \checkout -> checkout {commitAnswer = missing}) anInput
        stageFailure <- assertLeft atStage
        stageFailure @?= CommitGitFailed (GitUnavailable $ ProgramNotFound "git")
        assertEqual "the stage is the one write asked for" 1 (length $ filter isWrite stageCalls)
        commitFailure <- assertLeft atCommit
        commitFailure @?= CommitGitFailed (GitUnavailable $ ProgramNotFound "git")
        assertEqual "the stage and the commit were asked for" 2 (length $ filter isWrite commitCalls)
        exitCode (commitErrorExit commitFailure) @?= exitCode Unreachable
    , testCase "a read-back failing after the commit landed: CommitUnreadBack, exit 5" $ do
        let held = heldWith $ \checkout -> checkout {pathsByCommit = Map.empty}
            (result, _, calls) = commitOn held anInput
        failure <- assertLeft result
        case failure of
            CommitUnreadBack (GitExited exited) -> exited.read @?= ReadCommitPaths
            other -> assertFailure $ "expected CommitUnreadBack, got " <> show other
        exitCode (commitErrorExit failure) @?= exitCode ReadBackDiffers
        length (filter isWrite calls) @?= 2
    , testCase "every CommitError through commitErrorExit" $
        mapM_
            ( \(failure, expected) ->
                assertEqual (show failure) (exitCode expected) $ exitCode $ commitErrorExit failure
            )
            everyCommitError
    ]


-- | The exit list tied both ways, and the request count.
lawTests :: [TestTree]
lawTests =
    [ testCase "the exits the reports, the refusals and the errors produce are exactly the help's list" $ do
        let reportExits =
                map
                    commitExit
                    [ Committed landed
                    , nothingToCommit ("a.txt" :| []) []
                    , CommitDiffers CommitDiffersData {committed = landed, differences = MissingPath "a.txt" :| []}
                    , NotCommitted (stageDeclined hookFailed)
                    ]
            -- 2 and 6 are every command's, so the help's list leaves them out.
            errorExits = filter (`notElem` [UsageError, Unreachable]) $ map (commitErrorExit . fst) everyCommitError
            produced = reportExits <> [commitRefusalExit $ MessageEmpty :| []] <> errorExits
        sort (nub $ map exitCode produced) @?= sort (map (exitCode . fst) commitExitHelp)
    , testCase "the request count is 0, and a run makes no GitHub call" $ do
        commitRequests @?= 0
        let (_, _, calls) = commitOn world anInput
        length (filter isGitHubCall calls) @?= commitRequests
    , testCase "the fake lists the named paths that differ from HEAD as git does: no untracked, no unchanged one" $ do
        let program = statusRowsEachFile root >> changedFromHead root ("a.txt" :| ["new.txt", "tracked.txt"])
            (answer, _, _) = onFakes world program
        assertEqual "the changed tracked path alone, from the rows the status read gave" (Right (Just ["a.txt"])) answer
    ]


-- | The text form of each report.
textTests :: [TestTree]
textTests =
    [ testCase "committed: the verdict with the short sha, the count and the subject, the paths, the staged WARN" $ do
        let text = renderCommit $ Committed landed
        assertVerdictAscii text
        assertContains ("OK: committed " <> T.take 7 commitShaText <> " with 2 paths: Add a\n") text
        assertContains "    a.txt\n    new.txt\n" text
        assertContains "WARN: 1 path still staged, left out of this commit\n    b.txt\n" text
    , testCase "eleven still staged: ten listed, then a line counting the rest" $ do
        let staged = ["s" <> show n <> ".txt" | n <- [1 :: Int .. 11]]
            text = renderCommit $ Committed landed {stillStaged = staged}
        assertContains "    s10.txt\n    and 1 more (--json lists every one)\n" text
        assertNotContains "s11.txt" text
    , testCase "an unchanged path, and nothing to commit" $ do
        assertContains "unchanged: t.txt\n" $ renderCommit $ Committed landed {unchanged = ["t.txt"]}
        let nothing = renderCommit $ nothingToCommit ("t.txt" :| []) []
        assertContains "OK: nothing to commit; every named path is unchanged\n" nothing
        assertContains "    t.txt\n" nothing
        assertNotContains "WARN" nothing
    , testCase "nothing to commit with a named path still staged: the WARN line names it" $ do
        let nothing = renderCommit $ nothingToCommit ("a.txt" :| ["t.txt"]) ["a.txt"]
        assertVerdictAscii nothing
        assertContains
            "    a.txt\n    t.txt\nWARN: 1 path still staged, with no change on disk to commit\n    a.txt\n"
            nothing
        assertContains "WARN: 2 paths still staged, with no change on disk to commit\n    a.txt\n    t.txt\n" $
            renderCommit $
                nothingToCommit ("a.txt" :| ["t.txt"]) ["a.txt", "t.txt"]
    , testCase "differs: the FAIL verdict and one line per difference" $ do
        let text =
                renderCommit $
                    CommitDiffers
                        CommitDiffersData
                            { committed = landed
                            , differences =
                                MissingPath "new.txt"
                                    :| [ NotNamedPath "hook.txt"
                                       , StagedAfterCommit "a.txt"
                                       , TermInCommittedMessage TermOnLine {line = 3, term = term "x"}
                                       ]
                            }
        assertContains ("FAIL: committed " <> T.take 7 commitShaText <> ", but the read-back differs\n") text
        assertContains
            ( "missing new.txt\nalso committed, not named: hook.txt\nstaged again after the commit: a.txt\n"
                <> "term x on line 3\n"
            )
            text
        assertContains "term x on line 3\ncommitted:\n    a.txt\n    new.txt\n" text
    , testCase "declined: git's output indented, a control in it shown as ? and a CR ending a line dropped" $ do
        let failed = GitDeclinedData {code = exit1, stderr = "lint failed\r\nbad\x1b[0m line\n", stdout = ""}
            text = renderCommit $ NotCommitted $ commitDeclined ["new.txt"] failed
        assertVerdictAscii text
        assertContains "FAIL: git did not commit (git commit exited 1)\n" text
        assertContains "\n    lint failed\n    bad?[0m line\n" text
        assertContains "\nstaged by this run: new.txt\n" text
        assertNotContains "\r" text
    , testCase "declined: git's stderr's lines, then its stdout's" $ do
        let failed = GitDeclinedData {code = exit1, stderr = "from stderr\n", stdout = "nothing to commit\n"}
            text = renderCommit $ NotCommitted $ commitDeclined [] failed
        assertContains "\n    from stderr\n    nothing to commit\n" text
    , testCase "a declined stage: git add in the verdict, git's output, no staged line" $ do
        let text = renderCommit $ NotCommitted $ stageDeclined hookFailed
        assertContains "FAIL: git did not commit (git add exited 1)\n    lint failed\n" text
        assertNotContains "staged by this run" text
    ]


-- | A run on the fakes: the result, the world after and the calls.
type Ran a = (a, World, [FakeCall])


-- | The command on the fakes, from the world.
commitOn :: World -> CommitInput -> Ran (Either CommitError (Either (NonEmpty CommitRefusal) CommitReport))
commitOn held input = onFakes held $ commitPaths input


-- | A program on the fakes the command uses.
onFakes :: World -> Eff '[Git, Files, State World, State [FakeCall]] a -> Ran a
onFakes held program = runPureEff $ runFake held $ runFilesFake $ runGitFake program


-- | The refusals of a run, in order; a run that does not refuse fails.
refusalsOn :: World -> CommitInput -> IO [CommitRefusal]
refusalsOn held input = do
    let (result, _, calls) = commitOn held input
    refusals <- assertRight result >>= assertLeft
    assertEqual "no write is made on a refusal" [] $ filter isWrite calls
    pure $ NE.toList refusals


-- | The refusals of a run, which make no write, its exit checked as 3.
refusedWithExit :: World -> NonEmpty FilePath -> IO [CommitRefusal]
refusedWithExit held given = do
    refusals <- refusalsOn held $ withPaths given
    assertEqual "the refusals exit 3" (Just $ exitCode Refused) $ exitCode . commitRefusalExit <$> NE.nonEmpty refusals
    pure refusals


-- | The main world with the status rows before the commit, none after
-- it, the tracked entries, the named paths whose work tree equals
-- @HEAD@, and the files on disk.
renaming :: [StatusRow] -> [TrackedFile] -> [FilePath] -> [(FilePath, Text)] -> World
renaming rows tracked asHead files =
    heldWith (\checkout -> checkout {statusReads = rows :| [[]], tracked, workTreeAsHead = asHead}) `withDisk` files


-- | Whether a call is one of the two writes.
isWrite :: FakeCall -> Bool
isWrite = \case
    StagedPaths _ -> True
    CommittedOnly _ -> True
    _ -> False


-- | The nothing-to-commit report: the unchanged named paths, then those
-- of them still staged. Built by position, since a record construction
-- here would bring the fields @unchanged@ and @stillStaged@ into scope
-- beside 'CommittedData''s and make its record updates ambiguous.
nothingToCommit :: NonEmpty FilePath -> [FilePath] -> CommitReport
nothingToCommit unchanged stillStaged = NothingToCommit $ NothingToCommitData unchanged stillStaged


-- | The paths a committed report holds; none for another report.
committedPaths :: CommitReport -> [FilePath]
committedPaths = \case
    Committed committed -> committed.paths
    _ -> []


-- | Every CommitError constructor with the exit it stands for.
everyCommitError :: [(CommitError, Exit)]
everyCommitError =
    [ (CommitGitFailed $ GitUnavailable $ ProgramNotFound "git", Unreachable)
    , (MessageFileUnread $ FileFailure "/f" Missing, UsageError)
    , (MessageFileUnread $ FileFailure "/f" NoPermission, Unreachable)
    , (PathUnread $ FileFailure "/f" NoPermission, Unreachable)
    , (CommitUnreadBack $ GitUnavailable $ ProgramNotFound "git", ReadBackDiffers)
    ]


-- | The main world: the checkout with @a.txt@ modified, @b.txt@ staged,
-- which the run does not name, and @new.txt@ untracked, then @b.txt@ alone staged
-- after the commit; @tracked.txt@ tracked with no change; the commit @c@
-- holding @a.txt@ and @new.txt@ with the message @Add a@; the message
-- file at the root. The fake moves no ref, so HEAD is set to the commit
-- the run reads back.
world :: World
world =
    emptyWorld
        { checkout =
            Just
                (fakeCheckout root "git@github.test:example-org/example-repo.git" commitC)
                    { statusReads = worldRows :| [[row Modified Unmodified "b.txt"]]
                    , tracked = [TrackedFile {path, kind = RegularFile} | path <- ["a.txt", "b.txt", "tracked.txt"]]
                    , pathsByCommit = Map.fromList [(commitC, ["a.txt", "new.txt"])]
                    , messagesByCommit = Map.fromList [(commitC, "Add a\n\nWhy.")]
                    }
        , disk = Map.fromList [(root </> "msg.txt", bodyOnDisk "Add a\n\nWhy.\n")]
        }


-- | The main world's rows before the commit.
worldRows :: [StatusRow]
worldRows = [row Unmodified Modified "a.txt", row Modified Unmodified "b.txt", row Untracked Untracked "new.txt"]


-- | The main world with its checkout changed.
heldWith :: (FakeCheckout -> FakeCheckout) -> World
heldWith change = world {checkout = change <$> world.checkout}


-- | The main world with the status rows before the commit, and after it,
-- replaced.
rowsAround :: [StatusRow] -> [StatusRow] -> World
rowsAround rows after = heldWith $ \held -> held {statusReads = rows :| [after]}


-- | The main world with the status rows replaced, before the commit and
-- after it.
rowsBefore :: [StatusRow] -> World
rowsBefore rows = heldWith $ \held -> held {statusReads = rows :| []}


-- | The main world with the status rows replaced, and the named paths
-- whose work tree equals @HEAD@ though a row names them.
rowsBeforeAsHead :: [StatusRow] -> [FilePath] -> World
rowsBeforeAsHead rows asHead = heldWith $ \held -> held {statusReads = rows :| [], workTreeAsHead = asHead}


-- | The main world with the tracked @d/x@ removed and a file @d@ in its
-- directory's place: the rows @ D d/x@ and @?? d@ before the commit, none
-- after it.
directoryNowFile :: World
directoryNowFile = heldWith inPlace `withDisk` [("d", "file\n")]
  where
    inPlace checkout =
        checkout
            { statusReads = [row Unmodified Deleted "d/x", row Untracked Untracked "d"] :| [[]]
            , tracked = [TrackedFile {path = "d/x", kind = RegularFile}]
            }


-- | A world whose commit @c@ reads back holding the paths.
withCommitPaths :: World -> [FilePath] -> World
withCommitPaths held paths =
    held {checkout = (\checkout -> checkout {pathsByCommit = Map.fromList [(commitC, paths)]}) <$> held.checkout}


-- | A world with files on disk beside the message file, each from the
-- root.
withDisk :: World -> [(FilePath, Text)] -> World
withDisk held files =
    held {disk = Map.union held.disk $ Map.fromList [(root </> path, bodyOnDisk text) | (path, text) <- files]}


-- | The main world with the message file holding the text.
messageOf :: Text -> World
messageOf text = world {disk = Map.fromList [(root </> "msg.txt", bodyOnDisk text)]}


-- | The main input: @a.txt@ and @new.txt@ from the root, the message
-- file @msg.txt@, one profile's term.
anInput :: CommitInput
anInput = CommitInput {root, directory = root, messageFile = "msg.txt", paths = "a.txt" :| ["new.txt"], terms}


-- | The main input with the paths given.
withPaths :: NonEmpty FilePath -> CommitInput
withPaths given = CommitInput {root, directory = root, messageFile = "msg.txt", paths = given, terms}


-- | The commit read back in the main world.
landed :: CommittedData
landed =
    CommittedData
        { sha = commitC
        , subject = "Add a"
        , paths = ["a.txt", "new.txt"]
        , unchanged = []
        , stillStaged = ["b.txt"]
        }


-- | The commit the main world reads back.
commitC :: Sha
commitC = fullSha "c"


-- | Its text.
commitShaText :: Text
commitShaText = commitC.unSha


-- | A status row.
row :: StatusLetter -> StatusLetter -> FilePath -> StatusRow
row index workTree path = StatusRow {index, workTree, path, renamedFrom = Nothing}


-- | A staged rename's row: the new path from the old one.
renamed :: FilePath -> FilePath -> StatusRow
renamed path from = StatusRow {index = Renamed, workTree = Unmodified, path, renamedFrom = Just from}


-- | Every term of the one profile, and the built-in ones.
terms :: [Term]
terms = everyTerm [[term "secret-host"]]


-- | A commit message holding the attribution trailer, spelled in pieces
-- so the scan over this tree does not find it here.
attribution :: Text
attribution = "Add a\n\n" <> T.intercalate "-" ["Co", "Authored", "By"] <> ": x"


-- | git declining the stage, with its answer.
stageDeclined :: GitDeclinedData -> Decline
stageDeclined answer = Decline {write = StageDeclined, declined = answer}


-- | git declining the commit after the run staged the paths, with its
-- answer.
commitDeclined :: [FilePath] -> GitDeclinedData -> Decline
commitDeclined stagedByRun answer = Decline {write = CommitDeclined CommitDeclinedData {stagedByRun}, declined = answer}


-- | The decline the hook makes.
declined :: GitWriteExit
declined = WriteDeclined hookFailed


-- | A pre-commit hook's failure.
hookFailed :: GitDeclinedData
hookFailed = GitDeclinedData {code = exit1, stderr = "lint failed\n", stdout = ""}


-- | Exit code 1.
exit1 :: NonZeroExit
exit1 = fromMaybe (error "1 is nonzero") $ parseNonZeroExit 1
