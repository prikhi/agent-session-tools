{- | The @commit@ command on the fakes, through its public surface alone
(the pure decisions are "AgentSessionTools.Commit.DecisionsTest", inside
the fence). The world holds one checkout at the builders' root: @a.txt@
modified in the work tree, @b.txt@ staged by another hand, @new.txt@
untracked, and the message file @msg.txt@ at the root; the commit it
reads back is @c@, holding @a.txt@ and @new.txt@ with a clean message,
@b.txt@ still staged after it. Cases: committed (its golden), the stage
and the commit asked for with the message file's absolute path and the
paths from the root; from a subdirectory; nothing to commit (its
golden) and an unchanged path beside a changed one; each refusal beside
the case that passes, and several at once, with no write made; the
read-back differing (its golden); git declining the commit (its golden)
and the stage; the errors; the request count; the exit lists tied both
ways; the text forms.

Coverage gaps: the wiring ("Console.AgentSessionTools.Command.Commit")
is outside the suite's reach, and four of its lines feed the command:
the terms, every profile's through @scanTerms setting.profiles@
(@scanTerms@ is tested in "AgentSessionTools.ScanTest"); the checkout
root (@checkout.root@) and the working directory (@cwd@) handed in
'CommitInput', which these cases pass themselves; the run with no
profile in use, since @locate@ is called with no profile required; and
the stops' printing (@orStop@ and @orStops@ calling @commitStop@ and
@commitRefusalStops@, whose lines are "AgentSessionTools.RenderTest"'s).
Their live runs at the close: a message holding a term of a profile not
in use refused; a path named from a subdirectory committed under its
path from the root; a run in a checkout no profile names committing;
two refusals printing two stop lines.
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
    ( CommitDifference (..)
    , CommitDiffersData (..)
    , CommitError (..)
    , CommitRefusal (..)
    , CommitReport (..)
    , CommittedData (..)
    , GitWrite (..)
    , NotCommittedData (..)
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
        let (result, _, calls) =
                commitOn (heldWith $ \held -> held {commitPaths = Map.fromList [(commitC, ["a.txt"])]}) $
                    withPaths ("a.txt" :| [])
        report <- assertRight result >>= assertRight
        assertEqual "the paths the commit holds" ["a.txt"] $ committedPaths report
        calls @?= [CommittedOnly CommittedOnlyData {messageFile = root </> "msg.txt", paths = "a.txt" :| []}]
    , testCase "from a subdirectory: the paths and the message file read from it, the paths committed from root" $ do
        let inSub = root </> "sub"
            held =
                ( heldWith $ \checkout ->
                    checkout
                        { status = [row Unmodified Modified "sub/x.hs"]
                        , statusReads = []
                        , commitPaths = Map.fromList [(commitC, ["sub/x.hs"])]
                        }
                )
                    { disk = Map.fromList [(inSub </> "msg.txt", bodyOnDisk "Edit x\n")]
                    }
            (result, _, calls) = commitOn held anInput {directory = inSub, paths = "./x.hs" :| []}
        report <- assertRight result >>= assertRight
        assertEqual "the paths the commit holds" ["sub/x.hs"] $ committedPaths report
        calls @?= [CommittedOnly CommittedOnlyData {messageFile = inSub </> "msg.txt", paths = "sub/x.hs" :| []}]
    , testCase "every named path unchanged: nothing to commit, nothing written" $ do
        let (result, _, calls) = commitOn world $ withPaths ("tracked.txt" :| [])
        report <- assertRight result >>= assertRight
        report @?= NothingToCommit ("tracked.txt" :| [])
        assertGolden "commit-nothing.json" report
        filter isWrite calls @?= []
        exitCode (commitExit report) @?= exitCode Done
    , testCase "an unchanged path beside a changed one: listed as unchanged, the changed one committed" $ do
        let held = heldWith $ \checkout -> checkout {commitPaths = Map.fromList [(commitC, ["a.txt"])]}
            (result, _, calls) = commitOn held $ withPaths ("a.txt" :| ["tracked.txt"])
        report <- assertRight result >>= assertRight
        case report of
            Committed committed -> assertEqual "the unchanged paths" ["tracked.txt"] committed.unchanged
            other -> assertFailure $ "expected Committed, got " <> show other
        calls @?= [CommittedOnly CommittedOnlyData {messageFile = root </> "msg.txt", paths = "a.txt" :| []}]
    , testCase "both halves of a staged rename named: committed together" $ do
        let held =
                heldWith $ \checkout ->
                    checkout
                        { statusReads = [[renamed "new.hs" "old.hs"], []]
                        , commitPaths = Map.fromList [(commitC, ["new.hs", "old.hs"])]
                        }
            (result, _, _) = commitOn held $ withPaths ("new.hs" :| ["old.hs"])
        report <- assertRight result >>= assertRight
        assertEqual "the paths the commit holds" ["new.hs", "old.hs"] $ committedPaths report
    ]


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
    , testCase "a path absolute or climbing out with .., as given" $
        refusalsOn world (withPaths ("/srv/elsewhere" :| ["../a.txt"]))
            >>= (@?= [PathNotUnder "/srv/elsewhere", PathNotUnder "../a.txt"])
    , testCase "a path git does not track with no change: unknown" $
        refusalsOn world (withPaths ("missing.txt" :| [])) >>= (@?= [PathUnknown "missing.txt"])
    , testCase "an unmerged path" $
        refusalsOn (rowsBefore [row Unmerged Unmerged "a.txt"]) (withPaths ("a.txt" :| []))
            >>= (@?= [PathUnmerged "a.txt"])
    , testCase "a removal staged with its file on disk, after git rm --cached" $
        refusalsOn
            (rowsBefore [row Deleted Unmodified "a.txt", row Untracked Untracked "a.txt"])
            (withPaths ("a.txt" :| []))
            >>= (@?= [RemovalStagedFileOnDisk "a.txt"])
    , testCase "one half of a staged rename, either half named" $ do
        refusalsOn (rowsBefore [renamed "new.hs" "old.hs"]) (withPaths ("new.hs" :| []))
            >>= (@?= [RenameHalf RenameHalfData {named = "new.hs", other = "old.hs"}])
        refusalsOn (rowsBefore [renamed "new.hs" "old.hs"]) (withPaths ("old.hs" :| []))
            >>= (@?= [RenameHalf RenameHalfData {named = "old.hs", other = "new.hs"}])
    , testCase "every refusal at once: the message's, then the block, then the paths in order; nothing written" $ do
        let held = (messageOf "") {checkout = (\c -> c {inProgress = Just MergeInProgress}) <$> world.checkout}
            (result, _, calls) = commitOn held $ withPaths ("missing.txt" :| ["../x"])
        refusals <- assertRight result >>= assertLeft
        NE.toList refusals
            @?= [MessageEmpty, CommitBlocked MergeInProgress, PathUnknown "missing.txt", PathNotUnder "../x"]
        filter isWrite calls @?= []
        exitCode (commitRefusalExit refusals) @?= exitCode Refused
    ]


declineTests :: [TestTree]
declineTests =
    [ testCase "a read-back that differs: a path missing, one not named, a term in the committed message" $ do
        let held =
                heldWith $ \checkout ->
                    checkout
                        { commitPaths = Map.fromList [(commitC, ["a.txt", "hook.txt"])]
                        , commitMessages = Map.fromList [(commitC, "Add a\n\nsecret-host")]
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
    , testCase "git declining the commit: its stderr reported, the staged path listed, no read-back" $ do
        let held = heldWith $ \checkout -> checkout {commitAnswer = declined}
            (result, _, calls) = commitOn held anInput
        report <- assertRight result >>= assertRight
        report @?= NotCommitted NotCommittedData {write = CommitWrite, declined = hookFailed, stagedByRun = ["new.txt"]}
        assertGolden "commit-not-committed.json" report
        length (filter isWrite calls) @?= 2
        exitCode (commitExit report) @?= exitCode SubjectFailed
    , testCase "git declining the stage: no commit asked for, nothing staged by the run" $ do
        let held = heldWith $ \checkout -> checkout {stageAnswer = declined}
            (result, _, calls) = commitOn held anInput
        report <- assertRight result >>= assertRight
        report @?= NotCommitted NotCommittedData {write = StageWrite, declined = hookFailed, stagedByRun = []}
        filter isWrite calls @?= [StagedPaths ("new.txt" :| [])]
    ]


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
    , testCase "a read-back failing after the commit landed: CommitUnreadBack, exit 5" $ do
        let held = heldWith $ \checkout -> checkout {commitPaths = Map.empty}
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


lawTests :: [TestTree]
lawTests =
    [ testCase "the exits the reports, the refusals and the errors produce are exactly the help's list" $ do
        let reportExits =
                map
                    commitExit
                    [ Committed landed
                    , NothingToCommit ("a.txt" :| [])
                    , CommitDiffers CommitDiffersData {committed = landed, differences = MissingPath "a.txt" :| []}
                    , NotCommitted NotCommittedData {write = CommitWrite, declined = hookFailed, stagedByRun = []}
                    ]
            errorExits = filter (`notElem` [UsageError, Unreachable]) $ map (commitErrorExit . fst) everyCommitError
            produced = reportExits <> [commitRefusalExit $ MessageEmpty :| []] <> errorExits
        sort (nub $ map exitCode produced) @?= sort (map (exitCode . fst) commitExitHelp)
    , testCase "the request count is 0, and a run makes no GitHub call" $ do
        commitRequests @?= 0
        let (_, _, calls) = commitOn world anInput
        length (filter isGitHubCall calls) @?= commitRequests
    ]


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
        let nothing = renderCommit (NothingToCommit ("t.txt" :| []))
        assertContains "OK: nothing to commit; every named path is unchanged\n" nothing
        assertContains "    t.txt\n" nothing
    , testCase "differs: the FAIL verdict and one line per difference" $ do
        let text =
                renderCommit $
                    CommitDiffers
                        CommitDiffersData
                            { committed = landed
                            , differences =
                                MissingPath "new.txt"
                                    :| [ NotNamedPath "hook.txt"
                                       , TermInCommittedMessage TermOnLine {line = 3, term = term "x"}
                                       ]
                            }
        assertContains ("FAIL: committed " <> T.take 7 commitShaText <> ", but the read-back differs\n") text
        assertContains "missing new.txt\nnot named hook.txt\nterm x on line 3\n" text
    , testCase "declined: git's stderr indented, a control in it folded, the staged paths after" $ do
        let failed = GitDeclinedData {code = exit1, stderr = "lint failed\r\nbad\x1b[0m line\n"}
            text =
                renderCommit $
                    NotCommitted NotCommittedData {write = CommitWrite, declined = failed, stagedByRun = ["new.txt"]}
        assertVerdictAscii text
        assertContains "FAIL: git did not commit (git commit exited 1)\n" text
        assertContains "\n    lint failed\n    bad?[0m line\n" text
        assertContains "\nstaged by this run: new.txt\n" text
        assertNotContains "\r" text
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


-- | Whether a call is one of the two writes.
isWrite :: FakeCall -> Bool
isWrite = \case
    StagedPaths _ -> True
    CommittedOnly _ -> True
    _ -> False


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
    , (CommitUnreadBack $ GitUnavailable $ ProgramNotFound "git", ReadBackDiffers)
    ]


-- | The main world: the checkout with @a.txt@ modified, @b.txt@ staged
-- by another hand and @new.txt@ untracked, then @b.txt@ alone staged
-- after the commit; @tracked.txt@ tracked with no change; the commit @c@
-- holding @a.txt@ and @new.txt@ with the message @Add a@; the message
-- file at the root.
world :: World
world =
    emptyWorld
        { checkout =
            Just
                (fakeCheckout root "git@github.test:example-org/example-repo.git" commitC)
                    { status = before
                    , statusReads = [before, [row Modified Unmodified "b.txt"]]
                    , tracked = [TrackedFile {path, kind = RegularFile} | path <- ["a.txt", "b.txt", "tracked.txt"]]
                    , commitPaths = Map.fromList [(commitC, ["a.txt", "new.txt"])]
                    , commitMessages = Map.fromList [(commitC, "Add a\n\nWhy.")]
                    }
        , disk = Map.fromList [(root </> "msg.txt", bodyOnDisk "Add a\n\nWhy.\n")]
        }
  where
    before = [row Unmodified Modified "a.txt", row Modified Unmodified "b.txt", row Untracked Untracked "new.txt"]


-- | The main world with its checkout changed.
heldWith :: (FakeCheckout -> FakeCheckout) -> World
heldWith change = world {checkout = change <$> world.checkout}


-- | The main world with the status rows before the commit replaced.
rowsBefore :: [StatusRow] -> World
rowsBefore rows = heldWith $ \held -> held {status = rows, statusReads = []}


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


-- | The decline the hook makes.
declined :: GitWriteExit
declined = WriteDeclined hookFailed


-- | A pre-commit hook's failure.
hookFailed :: GitDeclinedData
hookFailed = GitDeclinedData {code = exit1, stderr = "lint failed\n"}


-- | Exit code 1.
exit1 :: NonZeroExit
exit1 = fromMaybe (error "1 is nonzero") $ parseNonZeroExit 1
