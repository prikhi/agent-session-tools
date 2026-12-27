{- | The @mutate@ command on the fakes, through its public surface alone
(the pure decisions are "AgentSessionTools.Mutate.DecisionsTest", inside
the fence). The world holds one checkout at the builders' root, whose
status rows are @src/a.hs@ modified, @new.txt@ untracked, @gone.txt@
deleted, @link@ (a symbolic link) and @sub@ (a submodule) modified,
@docs/note.md@ modified (no mutant targets it), @bin/tool@ (an
executable) modified, @old.txt@ renamed to @moved.txt@,
@staged-gone.txt@ with its deletion staged, @sub-gone@ (a submodule)
with its removal staged and a directory still at its path in the
worktree, and @vanished.txt@ untracked but gone from the disk since the
status read; a linked worktree at
@/s/mutate/worktree@ holding @HEAD@'s files; a process table with the
running tool's own line alone; and the mutants file @mutants.toml@ at
the root, four mutants: @guard-dropped@ over @src/a.hs@, which two tests
catch; @limit-halved@ over the same file with a test filter, which
survives; @typo@ over the untracked @new.txt@, whose run is untested;
and @loop-forever@ over the executable @bin/run@, which times out and
leaves a process. The bounded runs are scripted per argv in run order,
the suite's argv first for the unmutated run. The clock steps 10 s at
every read, so every run is 10 s, and the limit three times the
unmutated 10 s, 30 s. The groups: the run (the golden, every bounded run
with its directory and limit, nothing under the checkout root changed,
the overlay's copies with their bits, its removals and its skips with
their reasons, the restore, the logs emptied, the survivors file
written and rerun through the command, no write under the checkout
root from the fake's write log, the worktree added where none is and
reset where one is, a worktree directory gone from the disk while git
still lists it added again with no prune, the state dir reached
through a link, the
isolation receipt both ways, the stale survivors file removed, a rerun
that stops keeping its input, a mutants file under the logs dir spared,
the request count); the refusals (the worktree in use, through a link
to the state dir too, every pre-check reason at once, both kinds at
once, the overlapping text); the errors (the mutants file, a file that
is not TOML, the unmutated run, the restore's three read-backs, a
removal that did not take, the suite that cannot start, a stop between
a mutant's write and its restore, git failing in the checkout and in
the worktree, each with its exit); the verdicts by
enumeration through each consumer (the exit, a WARN report's exit by a
leftover and by a skipped path, the markers and words, the verdict
line's word and counts, the survivors file, the several-runs count and
its leftovers once each with the last run's unreadable count), the
repeats, the leftovers and the unreadable count; the laws (the exit
list tied both ways, the example profile's @failed-test@ value with its
four pins, the executable's @-threaded@ read from the @.cabal@ file's
stanza; the help's paths are
"AgentSessionTools.CliTest"'s tie); the text form (the verdict line,
the lines, WARN and OK, the fold, a fractional clock step); and the
stop lines.

Coverage gaps: the wiring ("Console.AgentSessionTools.Command.Mutate")
is outside the suite's reach: four of its lines feed the command, and
one line beside it, in "Console.AgentSessionTools.Finish": the
@[mutate]@ and @[gate]@ tables' requirement (@tableRequired@ over
@mutateKeys@ and @gateKeys@); the gate log dir (@logDirectory@, tested
in "AgentSessionTools.GateTest") and the state dir handed in
'MutateInput', which these cases pass themselves; the checkout root
(@here.root@ from @located@); the stops' printing (@orStop@ and
@orStops@ with @mutateStop@ and @mutateRefusalStops@, whose lines are
this module's); and the catch of a signal stop around the dispatch
(@dyingBySignalStop@ in "Console.AgentSessionTools.Finish", with
@dieBySignal@: the default disposition restored, the signal raised, its
bug trap after the raise), which no case reaches, since the raise ends
the process that makes it; the built binary's signal run below is its
receipt. The isolation receipt's failure after a fresh add
(@receipt@ after @worktreeAddDetached@ in 'mutate') is reached by no
case: the fake's add joins a linked worktree at the path, whose root
read then answers that path, as real git's does
("AgentSessionTools.GitTest"'s worktree case), so no fresh add has a
root read naming elsewhere; the failure is reached for an existing path
alone. Their live runs at the close: a profile without @[mutate]@
stopping with the table and its keys; a run from a subdirectory of the
checkout; a run of this repository's own suite under one mutant, whose
unmutated time the close records; and two runs the suite cannot make,
through the built binary: a mutant whose suite outlives its limit and
ignores TERM (a leader of @trap '' TERM; sleep 40@ under a limit of 3
s), ended by KILL at the grace's end under the threaded runtime, timed
out near 8 s (the law case reads the option, not the runtime's
behaviour), and a stop of the tool by a signal while
a mutant's suite runs, the group ended and the tool dead by the signal.
-}
module AgentSessionTools.MutateTest
    ( tests
    ) where

import Data.ByteString (ByteString)
import Data.List (isPrefixOf, nub)
import Data.List.NonEmpty (NonEmpty (..))
import Data.Map.Strict (Map)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (NominalDiffTime)
import Effectful (Eff, runPureEff)
import Effectful.State.Static.Local (State)
import System.FilePath ((</>))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, assertFailure, testCase, (@?=))

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Data.Text.IO qualified as T

import AgentSessionTools.Assert (assertContains, assertLeft, assertNotContains, assertRight, assertVerdictAscii)
import AgentSessionTools.Build (fullSha, root, statLine, utc)
import AgentSessionTools.Cli.Mutate (mutateExitHelp, mutateRequests)
import AgentSessionTools.Clock (Clock)
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake
    ( BoundedReply (..)
    , FakeCall (..)
    , FakeCheckout (..)
    , FakeWorktree (..)
    , World (..)
    , boundedReply
    , emptyWorld
    , fakeCheckout
    , isGitHubCall
    , runClockFakeStepping
    , runFake
    , runFilesFake
    , runGitFake
    , runProcessFake
    )
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files)
import AgentSessionTools.Git
    ( Git
    , GitFailure (..)
    , StatusLetter (..)
    , StatusRow (..)
    , TrackedFile (..)
    , TrackedKind (..)
    )
import AgentSessionTools.GitHub.Types (NonZeroExit, Seconds (..), Sha, parseNonZeroExit)
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Mutate (logsDirectory, mutate, unmutatedLimit, worktreePath)
import AgentSessionTools.Mutate.Failure
    ( MutantRefusal (..)
    , MutateError (..)
    , MutateRefusal (..)
    , RefusalReason (..)
    , RestoreDiffersData (..)
    , RestoreReadBack (..)
    , UnmutatedFailedData (..)
    , UnmutatedFailure (..)
    , WorktreeGitFailedData (..)
    , WorktreeNotIsolatedData (..)
    , mutateErrorExit
    , mutateRefusalExit
    )
import AgentSessionTools.Mutate.Types
    ( Mutant (..)
    , MutantName (..)
    , MutantRun (..)
    , MutateInput (..)
    , MutateReport (..)
    , MutateVerdict (..)
    , OverlaySkipReason (..)
    , SkippedPath (..)
    , SuiteOutcome (..)
    , SuiteRun (..)
    , UnmutatedRun (..)
    , mutateExit
    , mutateVerdict
    , repeatsOnce
    )
import AgentSessionTools.Process
    ( Argv (..)
    , BoundedOutcome (..)
    , BoundedRun (..)
    , LogFileUnopenedData (..)
    , Pid (..)
    , Process
    , ProcessFailure (..)
    , ProcessIdentity (..)
    , ProgramExit (..)
    , ProgramNotStartedData (..)
    , StartTicks (..)
    )
import AgentSessionTools.Process.Identity (ownProcStatPath, procStatPath)
import AgentSessionTools.Profile
    ( MutateProfile (..)
    , Profile (..)
    , groupedPattern
    , parseGroupedPattern
    , parseProfile
    , patternGroup
    , patternSource
    )
import AgentSessionTools.Ps (PsError (..), RunningProcess (..))
import AgentSessionTools.Render (mutateRefusalStops, mutateStop, renderMutate, renderStop, renderStops)
import AgentSessionTools.State (StateDir (..))


-- | The mutate group.
tests :: TestTree
tests =
    testGroup
        "mutate"
        [ testGroup "the run" runTests
        , testGroup "the refusals" refusalTests
        , testGroup "the errors" errorTests
        , testGroup "the verdicts" verdictTests
        , testGroup "the laws" lawTests
        , testGroup "the text form" textTests
        , testGroup "the stop lines" stopTests
        ]


-- | The run whole, the worktree's making, the logs and the survivors file.
runTests :: [TestTree]
runTests =
    [ testCase "four mutants: caught by two tests, survived, untested, timed out with a leftover; the golden" $ do
        (result, world', calls) <- mutateOn mainWorld anInput
        report <- assertRight result >>= assertRight
        report.worktree @?= worktree
        report.unmutated @?= UnmutatedRun {elapsed = Seconds 10, logFile = "mutate/unmutated.log"}
        map (.mutant.name) (NE.toList report.mutants)
            @?= map MutantName ["guard-dropped", "limit-halved", "typo", "loop-forever"]
        map outcomes (NE.toList report.mutants)
            @?= [[Caught $ caughtLeaf :| ["the record names the supervisor"]], [Survived], [Untested], [TimedOut]]
        map (map (.logFile) . NE.toList . (.runs)) (NE.toList report.mutants)
            @?= map (\name -> ["mutate/" <> name <> "-1.log"]) ["guard-dropped", "limit-halved", "typo", "loop-forever"]
        map (map (.leftovers) . NE.toList . (.runs)) (NE.toList report.mutants) @?= [[[]], [[]], [[]], [[leftover]]]
        report.survivorsFile @?= Just "mutate/survivors.toml"
        exitCode (mutateExit report) @?= exitCode SubjectFailed
        assertGolden "mutate.json" report
        filter isGitHubCall calls @?= []
        filter isWorktreeOrRun calls
            @?= [ ResetWorktree worktree
                , CleanedWorktree worktree
                , ranBounded suite "unmutated.log" unmutatedLimit
                , ranBounded suite "guard-dropped-1.log" limit
                , ranBounded filtered "limit-halved-1.log" limit
                , ranBounded suite "typo-1.log" limit
                , ranBounded suite "loop-forever-1.log" limit
                ]
        assertEqual "the worktree's file is restored to the checkout's bytes" (Just aText) $
            Map.lookup (worktree </> "src/a.hs") world'.disk
        assertEqual "the untracked file is copied over the worktree" (Just "new\n") $
            Map.lookup (worktree </> "new.txt") world'.disk
        assertEqual "a changed file no mutant targets is copied over the worktree" (Just "note\n") $
            Map.lookup (worktree </> "docs/note.md") world'.disk
        assertEqual "a changed executable is copied over the worktree" (Just toolText) $
            Map.lookup (worktree </> "bin/tool") world'.disk
        assertEqual "the copied executable carries its bit" True $ (worktree </> "bin/tool") `elem` world'.executables
        assertEqual "a rename's old path is removed from the worktree" Nothing $
            Map.lookup (worktree </> "old.txt") world'.disk
        assertEqual "a rename's new path is copied over the worktree" (Just "moved\n") $
            Map.lookup (worktree </> "moved.txt") world'.disk
        assertEqual "the deleted path is removed from the worktree" Nothing $
            Map.lookup (worktree </> "gone.txt") world'.disk
        assertEqual "a staged deletion's path is removed from the worktree" Nothing $
            Map.lookup (worktree </> "staged-gone.txt") world'.disk
        assertEqual "the previous run's log is removed" Nothing $ Map.lookup (logs </> "old.log") world'.disk
        assertEqual "the executable keeps its bit through the restore" True $
            (worktree </> "bin/run") `elem` world'.executables
        assertEqual "a staged submodule removal with a directory at the path leaves the directory" True $
            (worktree </> "sub-gone") `elem` world'.directories
        survivors <-
            maybe (assertFailure "no survivors file written") pure $ Map.lookup (logs </> "survivors.toml") world'.disk
        assertContains "name = \"limit-halved\"" $ TE.decodeUtf8 survivors
        assertNotContains "guard-dropped" $ TE.decodeUtf8 survivors
        -- Nothing under the checkout root changed: every file, bit and link under it is as the world held it.
        let underRoot = filter (isPrefixOf (root <> "/"))
            filesUnder = Map.filterWithKey (\path _ -> (root <> "/") `isPrefixOf` path)
        assertEqual "every file under the checkout root is as it was" (filesUnder mainWorld.disk) $
            filesUnder world'.disk
        assertEqual "every execute bit under the checkout root is as it was" (underRoot mainWorld.executables) $
            underRoot world'.executables
        assertEqual "every link under the checkout root is as it was" (filesUnder mainWorld.links) $
            filesUnder world'.links
        assertEqual "no write landed under the checkout root at any time" [] $ underRoot world'.writes
    , testCase
        ( "the overlay skips a link and a submodule's path as another kind, a path gone since the status read as"
            <> " gone, and a removed path with a directory at it in the worktree as such, in rows' order"
        )
        $ do
            (result, _, _) <- mutateOn mainWorld anInput
            report <- assertRight result >>= assertRight
            report.skipped
                @?= [ SkippedPath "link" SkipAnotherKind
                    , SkippedPath "sub" SkipAnotherKind
                    , SkippedPath "sub-gone" SkipDirectoryAtRemovedPath
                    , SkippedPath "vanished.txt" SkipGoneSinceStatusRead
                    ]
    , testCase "the survivors file reruns through the command: its one mutant alone runs, parsed back from it" $ do
        survivors <- survivorsOfMainRun
        -- The main world again (the main run's leftover process would hold the worktree), its logs holding
        -- the survivors file the main run wrote.
        let rerun =
                mainWorld
                    { disk = Map.insert (logs </> "survivors.toml") survivors mainWorld.disk
                    , boundedRuns = Map.fromList [(suite, [survivedReply]), (filtered, [survivedReply])]
                    }
        (result, _, _) <- mutateOn rerun anInput {mutantsFile = logs </> "survivors.toml"}
        report <- assertRight result >>= assertRight
        map (.mutant.name) (NE.toList report.mutants) @?= [MutantName "limit-halved"]
        map (.mutant.arguments) (NE.toList report.mutants) @?= [["--test-options=-p Limit"]]
    , testCase "a rerun from the survivors file whose unmutated run fails keeps the file: exit 1, the input intact" $ do
        survivors <- survivorsOfMainRun
        let rerun =
                mainWorld
                    { disk = Map.insert (logs </> "survivors.toml") survivors mainWorld.disk
                    , boundedRuns = Map.fromList [(suite, [boundedReply "build failed\n" exited3])]
                    }
            exited3 = ExitedWithin $ ExitedNonZero exit3
        (result, world', _) <- mutateOn rerun anInput {mutantsFile = logs </> "survivors.toml"}
        failure <- assertLeft result
        exitCode (mutateErrorExit failure) @?= exitCode SubjectFailed
        assertEqual "the survivors file given as the mutants file is still there" (Just survivors) $
            Map.lookup (logs </> "survivors.toml") world'.disk
    , testCase "a mutants file under the logs dir under another name is spared by the logs' emptying: still there" $ do
        let mine = logs </> "mine.toml"
            held =
                mainWorld
                    { disk = Map.insert mine (TE.encodeUtf8 fourMutants) mainWorld.disk
                    , boundedRuns = Map.fromList [(suite, [boundedReply "build failed\n" exited3])]
                    }
            exited3 = ExitedWithin $ ExitedNonZero exit3
        (result, world', _) <- mutateOn held anInput {mutantsFile = mine}
        _ <- assertLeft result
        assertEqual "the mutants file under the logs dir is still there after the run stopped" True $
            Map.member mine world'.disk
        assertEqual "the previous run's log beside it is removed" Nothing $ Map.lookup (logs </> "old.log") world'.disk
    , testCase "a run with no survivor removes the previous run's survivors file and names none" $ do
        let alone = withMutants mainWorld guardDropped
            held = alone {disk = Map.insert (logs </> "survivors.toml") "stale\n" alone.disk}
        (result, world', _) <- mutateOn held anInput
        report <- assertRight result >>= assertRight
        report.survivorsFile @?= Nothing
        assertEqual "the stale survivors file is gone" Nothing $ Map.lookup (logs </> "survivors.toml") world'.disk
    , testCase
        ( "with no worktree yet, one is added detached (no prune), then its root read answers its path (the"
            <> " fake's add gives it one)"
        )
        $ do
            let fresh = StateDir "/fresh"
                freshWorktree = worktreePath fresh
                held = withMutants (heldWith $ \checkout -> checkout {worktrees = []}) guardDropped
            (result, _, calls) <- mutateOn held anInput {stateDir = fresh}
            report <- assertRight result >>= assertRight
            report.worktree @?= freshWorktree
            take 2 (filter isWorktreeOrRun calls)
                @?= [AddedWorktree freshWorktree, ranBoundedIn freshWorktree suite "unmutated.log" unmutatedLimit]
    , testCase
        "a worktree directory gone from the disk while git still lists it is added again, with no prune, then run"
        $ do
            -- The main world's worktree stays registered (linked) but nothing is on the disk under its path.
            let alone = withMutants mainWorld guardDropped
                held =
                    alone
                        { disk = Map.filterWithKey (\path _ -> not $ (worktree <> "/") `isPrefixOf` path) alone.disk
                        , executables = filter (not . isPrefixOf (worktree <> "/")) alone.executables
                        , directories = filter (not . isPrefixOf (worktree <> "/")) alone.directories
                        }
            (result, _, calls) <- mutateOn held anInput
            report <- assertRight result >>= assertRight
            report.worktree @?= worktree
            take 2 (filter isWorktreeOrRun calls)
                @?= [AddedWorktree worktree, ranBounded suite "unmutated.log" unmutatedLimit]
    , testCase "a state dir reached through a link resolves to the worktree git names: the receipt passes" $ do
        let held = mainWorld {links = Map.insert "/link-s" "/s" mainWorld.links}
        (result, _, calls) <- mutateOn held anInput {stateDir = StateDir "/link-s"}
        report <- assertRight result >>= assertRight
        report.worktree @?= worktree
        take 2 (filter isWorktreeOrRun calls) @?= [ResetWorktree worktree, CleanedWorktree worktree]
    , testCase "a worktree whose own root read names another directory is not isolated: 6, nothing reset or run" $ do
        -- A state dir under the checkout: the worktree's directory is there, but the fake git knows no linked
        -- worktree at it, so its root read answers the checkout's root, as git's would for any directory of it.
        let inside = StateDir $ root </> ".state"
            insideWorktree = worktreePath inside
            held =
                (heldWith $ \checkout -> checkout {worktrees = []})
                    { disk = Map.union (worktreeDisk insideWorktree) mainWorld.disk
                    }
        (result, world', calls) <- mutateOn held anInput {stateDir = inside}
        failure <- assertLeft result
        failure @?= WorktreeNotIsolated WorktreeNotIsolatedData {worktree = insideWorktree, root}
        exitCode (mutateErrorExit failure) @?= exitCode Unreachable
        assertEqual "no reset, no clean and no run happened before the receipt" [] $ filter isWorktreeOrRun calls
        assertEqual "the checkout's untracked file is untouched" (Just "new\n") $
            Map.lookup (root </> "new.txt") world'.disk
    , testCase "a worktree already there has its root read, then is reset to HEAD and cleaned, never added" $ do
        (_, _, calls) <- mutateOn mainWorld anInput
        take 2 (filter isWorktreeOrRun calls) @?= [ResetWorktree worktree, CleanedWorktree worktree]
    , testCase "the request count is 0: no call reaches GitHub" $ do
        (_, _, calls) <- mutateOn mainWorld anInput
        length (filter isGitHubCall calls) @?= mutateRequests
    ]
  where
    limit = Seconds 30


-- | The refusals, each beside the run that passes, and all at once.
refusalTests :: [TestTree]
refusalTests =
    [ testCase "processes under the worktree refuse the run, nothing reset or run: exit 3" $ do
        (result, _, calls) <- mutateOn busyWorld anInput
        refusal <- assertRight result >>= assertLeft
        refusal @?= WorktreeInUse (leftover :| []) :| []
        exitCode (mutateRefusalExit refusal) @?= exitCode Refused
        filter isWorktreeOrRun calls @?= []
    , testCase
        ( "a busy worktree reached through a link to the state dir still refuses: the read of the processes running"
            <> " under the worktree is canonical"
        )
        $ do
            let held = busyWorld {links = Map.insert "/link-s" "/s" busyWorld.links}
            (result, _, calls) <- mutateOn held anInput {stateDir = StateDir "/link-s"}
            refusal <- assertRight result >>= assertLeft
            refusal @?= WorktreeInUse (leftover :| []) :| []
            assertEqual "nothing reset, cleaned or run through the link" [] $ filter isWorktreeOrRun calls
    , testCase "every refusal reason at once, in the file's order, and the worktree untouched: exit 3" $ do
        let held = withMutants mainWorld refusing
        (result, _, calls) <- mutateOn held anInput
        refusal <- assertRight result >>= assertLeft
        NE.toList refusal
            @?= map
                MutantRefused
                [ MutantRefusal (MutantName "empty") "src/a.hs" TextEmpty
                , MutantRefusal (MutantName "absent") "src/a.hs" TextAbsent
                , MutantRefusal (MutantName "twice") "src/a.hs" $ TextNotUnique 2
                , MutantRefusal (MutantName "same") "src/a.hs" TextUnchanged
                , MutantRefusal (MutantName "linked") "link" FileNotInTree
                , MutantRefusal (MutantName "nowhere") "nope.hs" FileNotInTree
                , MutantRefusal (MutantName "binary") "blob.bin" $ FileNotText 1
                , MutantRefusal (MutantName "dup") "src/a.hs" NameRepeated
                , MutantRefusal (MutantName "dup") "new.txt" NameRepeated
                ]
        exitCode (mutateRefusalExit refusal) @?= exitCode Refused
        filter isWorktreeOrRun calls @?= []
    , testCase "a stale text and a busy worktree refuse together, the mutant's refusal first, the worktree's last" $ do
        let held = withMutants busyWorld $ oneMutant "absent" "src/a.hs" "nowhere" "x"
        (result, _, _) <- mutateOn held anInput
        refusal <- assertRight result >>= assertLeft
        NE.toList refusal
            @?= [ MutantRefused $ MutantRefusal (MutantName "absent") "src/a.hs" TextAbsent
                , WorktreeInUse $ leftover :| []
                ]
    , testCase "an overlapping text counts every place it starts: aa in aaa is twice, refused" $ do
        let held =
                withMutants mainWorld {disk = Map.insert (root </> "src/a.hs") "aaa\n" mainWorld.disk} $
                    oneMutant "overlap" "src/a.hs" "aa" "b"
        (result, _, _) <- mutateOn held anInput
        refusal <- assertRight result >>= assertLeft
        refusal @?= MutantRefused (MutantRefusal (MutantName "overlap") "src/a.hs" (TextNotUnique 2)) :| []
    ]


-- | The errors: the mutants file, the unmutated run, the restore, a
-- removal, the suite's start and git, each with its exit.
errorTests :: [TestTree]
errorTests =
    [ testCase
        ( "a mutants file not there exits 2; one the disk refuses, 6; one that does not parse exits 2 naming its"
            <> " key; one not UTF-8 exits 2 naming the offset"
        )
        $ do
            (missing, _, _) <- mutateOn mainWorld anInput {mutantsFile = root </> "none.toml"}
            missing @?= Left (MutantsFileUnread $ FileFailure (root </> "none.toml") Missing)
            exitOf missing @?= Just (exitCode UsageError)
            (refused, _, _) <- mutateOn mainWorld {readRefused = refuse $ root </> "mutants.toml"} anInput
            refused @?= Left (MutantsFileUnread $ FileFailure (root </> "mutants.toml") NoPermission)
            exitOf refused @?= Just (exitCode Unreachable)
            (malformed, _, _) <- mutateOn (withMutants mainWorld $ oneMutant "a/b" "f" "x" "y") anInput
            why <- assertLeft malformed
            assertContains "name" $ case why of
                MutantsFileMalformed message -> message
                other -> T.pack $ show other
            exitOf malformed @?= Just (exitCode UsageError)
            let notUtf8 = mainWorld {disk = Map.insert (root </> "mutants.toml") "\xff" mainWorld.disk}
            (notText, _, _) <- mutateOn notUtf8 anInput
            notText @?= Left (MutantsFileMalformed "the file is not UTF-8: its bytes stop being UTF-8 at offset 0")
            exitOf notText @?= Just (exitCode UsageError)
    , testCase "a mutants file that is not TOML exits 2, and its stop names the path as the site" $ do
        (result, _, _) <- mutateOn (withMutants mainWorld "[[mutant") anInput
        failure <- assertLeft result
        case failure of
            MutantsFileMalformed _ -> pure ()
            other -> assertFailure $ "expected the malformed file, got " <> show other
        exitCode (mutateErrorExit failure) @?= exitCode UsageError
        assertContains "the mutants file does not parse (/w/mutants.toml);" $
            renderStop $
                mutateStop "mutate" Nothing "/w" "/w/mutants.toml" "/tmp/l" failure
    , testCase "the unmutated run exiting nonzero fails the run before any mutant: exit 1, the log and worktree" $ do
        let held = mainWorld {boundedRuns = Map.fromList [(suite, [boundedReply "build failed\n" exited3])]}
            exited3 = ExitedWithin $ ExitedNonZero exit3
        (result, _, calls) <- mutateOn held anInput
        result
            @?= Left
                ( UnmutatedFailed
                    UnmutatedFailedData {failure = UnmutatedExited 3, logFile = "mutate/unmutated.log", worktree}
                )
        exitOf result @?= Just (exitCode SubjectFailed)
        length (filter isRun calls) @?= 1
    , testCase "the unmutated run ending at its own limit fails the run: timed out, exit 1" $ do
        let held = mainWorld {boundedRuns = Map.fromList [(suite, [boundedReply "" Killed])]}
        (result, _, _) <- mutateOn held anInput
        result
            @?= Left
                ( UnmutatedFailed
                    UnmutatedFailedData {failure = UnmutatedTimedOut, logFile = "mutate/unmutated.log", worktree}
                )
        exitOf result @?= Just (exitCode SubjectFailed)
    , testCase "a restore that reads back other bytes stops the run: exit 5, the mutant, the file, the worktree" $ do
        let held = mainWorld {readOnce = Map.fromList [(worktree </> "src/a.hs", ["drifted\n"])]}
        (result, _, _) <- mutateOn held anInput
        result @?= Left (RestoreDiffers $ restoreOf "guard-dropped" "src/a.hs" OtherBytes)
        exitOf result @?= Just (exitCode ReadBackDiffers)
    , testCase "a restore whose kind reads back otherwise (the executable's bit gone) stops the run too: exit 5" $ do
        -- The worktree's bin/run lacks the bit the checkout's has, and no status row copies it over.
        let held = mainWorld {executables = [root </> "bin/run", root </> "bin/tool"]}
        (result, _, _) <- mutateOn held anInput
        result @?= Left (RestoreDiffers $ restoreOf "loop-forever" "bin/run" OtherKind)
        exitOf result @?= Just (exitCode ReadBackDiffers)
    , testCase "a restore whose read-back fails stops the run with the failure: exit 5" $ do
        let held = mainWorld {readRefused = refuse $ worktree </> "src/a.hs"}
        (result, _, _) <- mutateOn held anInput
        result
            @?= Left
                ( RestoreDiffers $
                    restoreOf "guard-dropped" "src/a.hs" $
                        Unread $
                            FileFailure (worktree </> "src/a.hs") NoPermission
                )
        exitOf result @?= Just (exitCode ReadBackDiffers)
    , testCase "a previous log still there after its removal stops the run: exit 5, the path" $ do
        let held = mainWorld {removeRefused = (== (logs </> "old.log"))}
        (result, _, _) <- mutateOn held anInput
        result @?= Left (StillThere $ logs </> "old.log")
        exitOf result @?= Just (exitCode ReadBackDiffers)
    , testCase "a suite command that cannot start is its own error, naming the program: exit 6" $ do
        (result, _, _) <- mutateOn mainWorld {boundedRuns = Map.empty} anInput
        result @?= Left (SuiteNotStarted $ ProgramNotFound "cabal")
        exitOf result @?= Just (exitCode Unreachable)
    , testCase
        ( "a run that stops between a mutant's write and its restore (the mutant's suite cannot start) wrote"
            <> " nothing under the checkout root"
        )
        $ do
            -- The suite's argv alone is scripted, so the unmutated run answers and the mutant's filtered run
            -- cannot start, after the mutant was written into the worktree.
            let held =
                    (withMutants mainWorld limitHalved)
                        { boundedRuns = Map.fromList [(suite, [boundedReply "all good\n" exit0])]
                        }
            (result, world', _) <- mutateOn held anInput
            result @?= Left (SuiteNotStarted $ ProgramNotFound "cabal")
            assertEqual "no write landed under the checkout root" [] $ filter (isPrefixOf (root <> "/")) world'.writes
            assertEqual
                "the worktree's file holds the mutant, written before the stop"
                (Just "ok = count == 1\nmultiple = 1\n-- edited\n")
                (Map.lookup (worktree </> "src/a.hs") world'.disk)
    , testCase "git failing a read of the checkout is the run's error with doctor next: exit 6" $ do
        (result, _, _) <- mutateOn mainWorld {checkout = Nothing} anInput
        failure <- assertLeft result
        case failure of
            GitFailed (GitExited _) -> pure ()
            other -> assertFailure $ "expected a git failure, got " <> show other
        exitCode (mutateErrorExit failure) @?= exitCode Unreachable
        T.lines (renderStop $ mutateStop "mutate" Nothing "/w" "mutants.toml" "/tmp/l" failure) !! 1
            @?= "next: agent-session-tools doctor"
    , testCase
        "git failing in the worktree (its root read, at a path git knows no repository at) is its error: exit 6"
        $ do
            -- The worktree's directory is there, outside the checkout, and the fake git knows no linked worktree at it.
            let held = heldWith $ \checkout -> checkout {worktrees = []}
            (result, _, calls) <- mutateOn held anInput
            failure <- assertLeft result
            case failure of
                WorktreeGitFailed failed -> do
                    failed.worktree @?= worktree
                    case failed.failure of
                        GitExited _ -> pure ()
                        other -> assertFailure $ "expected git's exit, got " <> show other
                other -> assertFailure $ "expected the worktree's git failure, got " <> show other
            exitCode (mutateErrorExit failure) @?= exitCode Unreachable
            filter isWorktreeOrRun calls @?= []
    ]
  where
    exitOf = either (Just . exitCode . mutateErrorExit) (const Nothing)
    restoreOf name file found = RestoreDiffersData {mutant = MutantName name, file, found, worktree}


-- | The verdicts by enumeration through each consumer, and the repeats.
verdictTests :: [TestTree]
verdictTests =
    [ testCase
        ( "every verdict through mutateExit: caught and timed out are done, the rest the subject failed; a WARN"
            <> " report exits 0, by a leftover and by a skipped path"
        )
        $ do
            map (exitCode . mutateExit . reportOf) everyVerdictRuns
                @?= map exitCode [Done, Done, SubjectFailed, SubjectFailed, SubjectFailed]
            exitCode (mutateExit $ reportOf $ runLeaving caughtOutcome [leftover] 0 :| []) @?= exitCode Done
            exitCode (mutateExit (reportOf $ caughtRun :| []) {skipped = [SkippedPath "link" SkipAnotherKind]})
                @?= exitCode Done
    , testCase "every verdict's marker and word on its line, and the verdict line's marker" $ do
        let linesOf runs = T.lines $ renderMutate $ reportOf runs
            mutantLine = T.concat . take 1 . drop 1 . linesOf
            verdictLine = T.concat . take 1 . linesOf
        map (take 2 . T.words . mutantLine) everyVerdictRuns
            @?= [["OK", "m"], ["OK", "m"], ["FAIL", "m"], ["FAIL", "m"], ["FAIL", "m"]]
        map (T.unwords . drop 2 . T.words . mutantLine) everyVerdictRuns
            @?= [ "caught 10s mutate/m-1.log"
                , "timed out 10s mutate/m-1.log"
                , "survived 10s mutate/m-1.log"
                , "flaky, 1 of 2 caught 20s mutate/m-1.log mutate/m-2.log"
                , "untested 10s mutate/m-1.log"
                ]
        map (T.takeWhile (/= ':') . verdictLine) everyVerdictRuns @?= ["OK", "OK", "FAIL", "FAIL", "FAIL"]
    , testCase "every verdict through the verdict line's counts: its own counter, timed out counted as caught too" $ do
        let countsOf runs =
                T.takeWhile (/= ';') $
                    T.drop 1 $
                        T.dropWhile (/= ':') $
                            T.drop 1 $
                                T.dropWhile (/= ':') $
                                    renderMutate $
                                        reportOf runs
        map countsOf everyVerdictRuns
            @?= [ " 1 caught, 0 survived, 0 flaky, 0 untested (0 timed out)"
                , " 1 caught, 0 survived, 0 flaky, 0 untested (1 timed out)"
                , " 0 caught, 1 survived, 0 flaky, 0 untested (0 timed out)"
                , " 0 caught, 0 survived, 1 flaky, 0 untested (0 timed out)"
                , " 0 caught, 0 survived, 0 flaky, 1 untested (0 timed out)"
                ]
    , testCase
        ( "every verdict through mutateVerdict: fail for survived, flaky and untested; else warn with a leftover"
            <> " or a skipped path; else ok, whatever ps could not read"
        )
        $ do
            map (mutateVerdict . reportOf) everyVerdictRuns
                @?= [VerdictOk, VerdictOk, VerdictFail, VerdictFail, VerdictFail]
            mutateVerdict (reportOf $ runLeaving caughtOutcome [leftover] 0 :| []) @?= VerdictWarn
            mutateVerdict (reportOf (caughtRun :| [])) {skipped = [SkippedPath "link" SkipAnotherKind]} @?= VerdictWarn
            mutateVerdict (reportOf $ runLeaving caughtOutcome [] 2 :| []) @?= VerdictOk
            [minBound .. maxBound] @?= [VerdictFail, VerdictWarn, VerdictOk]
    , testCase "every verdict through the survivors file: survived and flaky are written, the other three not" $ do
        let writtenFor replies = do
                let held =
                        (withMutants mainWorld $ oneMutantRepeating (length replies) "m" "src/a.hs" "count == 1" "c")
                            { boundedRuns = Map.fromList [(suite, boundedReply "ok\n" exit0 : replies)]
                            }
                (result, world', _) <- mutateOn held anInput
                report <- assertRight result >>= assertRight
                pure (report.survivorsFile, Map.member (logs </> "survivors.toml") world'.disk)
        caught <- writtenFor [caughtReply]
        caught @?= (Nothing, False)
        timedOut <- writtenFor [boundedReply "" Killed]
        timedOut @?= (Nothing, False)
        survived <- writtenFor [survivedReply]
        survived @?= (Just "mutate/survivors.toml", True)
        flaky <- writtenFor [caughtReply, survivedReply]
        flaky @?= (Just "mutate/survivors.toml", True)
        untested <- writtenFor [boundedReply "build failed\n" $ ExitedWithin $ ExitedNonZero exit1]
        untested @?= (Nothing, False)
    , testCase
        ( "three scripted runs: caught, survived, caught read as flaky; all caught read as caught; all survived read"
            <> " as survived; the line's count of runs that caught"
        )
        $ do
            let outcomesFor replies = do
                    let held =
                            (withMutants mainWorld $ oneMutantRepeating 3 "thrice" "src/a.hs" "count == 1" "count >= 1")
                                { boundedRuns = Map.fromList [(suite, boundedReply "ok\n" exit0 : replies)]
                                }
                    (result, _, _) <- mutateOn held anInput
                    report <- assertRight result >>= assertRight
                    pure $ map outcomes $ NE.toList report.mutants
            flaky <- outcomesFor [caughtReply, survivedReply, caughtReply]
            flaky @?= [[Caught twoLeaves, Survived, Caught twoLeaves]]
            caught <- outcomesFor [caughtReply, caughtReply, caughtReply]
            caught @?= [[Caught twoLeaves, Caught twoLeaves, Caught twoLeaves]]
            survived <- outcomesFor [survivedReply]
            survived @?= [[Survived, Survived, Survived]]
            let textOf runs = renderMutate $ reportOf runs
            assertContains "FAIL  m  flaky, 1 of 2 caught" $ textOf flakyRuns
            assertContains "OK    m  caught, 2 of 2 caught" $ textOf $ caughtRun :| [caughtRun]
            assertContains "FAIL  m  survived, 0 of 2 caught" $ textOf $ survivedRun :| [survivedRun]
    , testCase
        ( "every outcome beside a caught run in a several-runs line: timed out counts as caught, survived does not,"
            <> " untested makes the mutant untested"
        )
        $ do
            let wordOf runs =
                    T.unwords $
                        take 2 $
                            drop 2 $
                                T.words $
                                    T.concat $
                                        take 1 $
                                            drop 1 $
                                                T.lines $
                                                    renderMutate $
                                                        reportOf runs
            wordOf (caughtRun :| [runWith TimedOut]) @?= "caught, 2"
            wordOf (caughtRun :| [survivedRun]) @?= "flaky, 1"
            wordOf (caughtRun :| [runWith Untested]) @?= "untested, 1"
            wordOf (caughtRun :| [caughtRun]) @?= "caught, 2"
    , testCase "the leftovers after a run and the count of the machine's processes ps could not read, on its line" $ do
        let unreadable =
                mainWorld
                    { disk = Map.union (processUnder 300 "sleep 3") mainWorld.disk
                    , links = Map.union (processLinks 300 "/elsewhere") mainWorld.links
                    , readRefused = refuse "/proc/300/cwd"
                    }
        (result, _, _) <- mutateOn unreadable anInput
        report <- assertRight result >>= assertRight
        map (map (.unreadable) . NE.toList . (.runs)) (NE.toList report.mutants) @?= [[1], [1], [1], [1]]
        assertContains
            "mutate/loop-forever-1.log; 1 process left: 100 sleep 30; 1 process of the machine could not be read"
            (renderMutate report)
        assertContains "mutate/guard-dropped-1.log; 1 process of the machine could not be read\n" $
            renderMutate report
        assertContains "; 2 processes of the machine could not be read\n" $
            renderMutate $
                reportOf $
                    runLeaving caughtOutcome [] 2 :| []
        assertContains "; 2 processes left: 100 sleep 30, 101 sleep 31" $
            renderMutate $
                reportOf $
                    runLeaving caughtOutcome [leftover, otherLeftover] 0 :| []
    , testCase "a several-runs line lists a process two runs left once and prints the last run's unreadable count" $ do
        -- The larger count first, so the last run's count is told from the largest and from the sum.
        let twoRuns = runLeaving caughtOutcome [leftover] 5 :| [runLeaving caughtOutcome [leftover] 3]
        assertContains "; 1 process left: 100 sleep 30; 3 processes of the machine could not be read" $
            renderMutate $
                reportOf twoRuns
        assertNotContains "5 processes" $ renderMutate $ reportOf twoRuns
        assertNotContains "8 processes" $ renderMutate $ reportOf twoRuns
    ]
  where
    twoLeaves = caughtLeaf :| ["the record names the supervisor"]


-- | The laws: the exit list tied both ways, the example profile's
-- failed-test value, the executable's -threaded.
lawTests :: [TestTree]
lawTests =
    [ testCase "the exits the reports, refusals and errors produce are exactly the help's list, both ways" $ do
        let reports = map (mutateExit . reportOf) everyVerdictRuns
            refusals = map mutateRefusalExit [MutantRefused absent :| [], WorktreeInUse (leftover :| []) :| []]
            absent = MutantRefusal (MutantName "m") "f" TextAbsent
            errors = map (mutateErrorExit . fst) everyError
            produced = nub $ reports <> refusals <> errors
            listed = nub $ map fst mutateExitHelp <> [UsageError, Unreachable]
        assertEqual "every exit produced is listed in the help, or is 2 or 6" [] $ filter (`notElem` listed) produced
        assertEqual "every exit the help lists is produced" [] $ filter (`notElem` produced) listed
        mapM_ (\(failure, exit) -> assertEqual (show failure) exit $ mutateErrorExit failure) everyError
    , testCase
        ( "the example profile's failed-test value is the one these cases run with: a neutralised tasty leaf line"
            <> " matches with its name as the group; cabal's summary line, a passing line and a passing line whose"
            <> " name holds ': FAIL' do not"
        )
        $ do
            profile <- exampleProfile
            patternSource (groupedPattern profile.failedTest)
                @?= patternSource (groupedPattern exampleMutate.failedTest)
            patternGroup profile.failedTest leafLine @?= Just caughtLeaf
            patternGroup profile.failedTest "      the record names the supervisor:   FAIL (0.01s)"
                @?= Just "the record names the supervisor"
            patternGroup profile.failedTest "Test suite agent-session-tools-test: FAIL" @?= Nothing
            patternGroup profile.failedTest "      the record names the supervisor:          OK (0.01s)" @?= Nothing
            patternGroup
                profile.failedTest
                "      a failed save's report: FAIL naming the save and the saves not tried:   OK (0.02s)"
                @?= Nothing
    , testCase
        ( "the executable is built -threaded (the .cabal file's executable stanza, hpack's output, names it among"
            <> " its ghc-options), since the bounded run's limit fires only under the threaded runtime"
        )
        $ do
            -- The .cabal file and not package.yaml: the flake's file set carries the first and checks it fresh
            -- against the second, which it leaves out, so the sandboxed suite sees the .cabal file alone.
            text <- T.readFile "agent-session-tools.cabal"
            let fromExecutable = dropWhile (not . T.isPrefixOf "executable agent-session-tools") $ T.lines text
                stanza = takeWhile (not . T.isPrefixOf "test-suite") fromExecutable
                options = concatMap (T.words . T.strip) $ filter (T.isPrefixOf "ghc-options:" . T.strip) stanza
            assertEqual "the executable stanza's ghc-options name -threaded" True $ "-threaded" `elem` options
    ]


-- | The text form.
textTests :: [TestTree]
textTests =
    [ testCase
        ( "the verdict line: the counts, the unmutated run's time, the limit, the worktree; FAIL, since a mutant"
            <> " survived and one was untested"
        )
        $ do
            (result, _, _) <- mutateOn mainWorld anInput
            report <- assertRight result >>= assertRight
            let text = renderMutate report
            assertVerdictAscii text
            assertContains
                ( "FAIL: 4 mutants: 2 caught, 1 survived, 0 flaky, 1 untested (1 timed out); the unmutated run 10s, the"
                    <> " limit 30s; the worktree /s/mutate/worktree\n"
                )
                text
    , testCase "one line per mutant in the file's order, the failed tests under a caught one, the leftover clause" $ do
        (result, _, _) <- mutateOn mainWorld anInput
        report <- assertRight result >>= assertRight
        drop 1 (T.lines $ renderMutate report)
            @?= [ "OK    guard-dropped  caught     10s  mutate/guard-dropped-1.log"
                , "        " <> caughtLeaf
                , "        the record names the supervisor"
                , "FAIL  limit-halved   survived   10s  mutate/limit-halved-1.log"
                , "FAIL  typo           untested   10s  mutate/typo-1.log"
                , "OK    loop-forever   timed out  10s  mutate/loop-forever-1.log; 1 process left: 100 sleep 30"
                , "SKIP  link          not a regular file; left as the worktree's checkout of HEAD has it"
                , "SKIP  sub           not a regular file; left as the worktree's checkout of HEAD has it"
                , "SKIP  sub-gone      a directory at its path in the worktree, not removed; left as the worktree's"
                    <> " checkout of HEAD has it"
                , "SKIP  vanished.txt  gone from the checkout since the status read; left as the worktree's checkout"
                    <> " of HEAD has it"
                , "survivors: mutate/survivors.toml under the gate log dir, the survived and flaky mutants as a mutants"
                    <> " file; mutate on it reruns them"
                ]
    , testCase
        ( "WARN when every mutant is caught but a path was skipped or a process left; OK with neither, whatever the"
            <> " count of processes ps could not read"
        )
        $ do
            let caughtReport = reportOf $ caughtRun :| []
            assertContains "OK: 1 mutant: 1 caught" $ renderMutate caughtReport
            assertContains "WARN: 1 mutant: 1 caught" $
                renderMutate caughtReport {skipped = [SkippedPath "link" SkipAnotherKind]}
            assertContains "WARN: 1 mutant: 1 caught" $ renderMutate $ reportOf $ leaving [leftover] 0 :| []
            assertContains "OK: 1 mutant: 1 caught" $ renderMutate $ reportOf $ leaving [] 2 :| []
    , testCase "a test's name is echoed with a control folded to ?, its tab kept" $ do
        let folded = reportOf $ runWith (Caught $ "a\tb\rc" :| []) :| []
        assertContains "        a\tb?c\n" $ renderMutate folded
    , testCase "a run's wall time is rounded up to whole seconds: a half-second clock step reads as 1 s" $ do
        let held = withMutants mainWorld guardDropped
            (result, _, _) = onFakesStepping 0.5 held $ mutate anInput
        report <- assertRight result >>= assertRight
        report.unmutated.elapsed @?= Seconds 1
        map (map (.elapsed) . NE.toList . (.runs)) (NE.toList report.mutants) @?= [[Seconds 1]]
    ]
  where
    leaving = runLeaving caughtOutcome


-- | The stop lines: every refusal reason and every error constructor.
stopTests :: [TestTree]
stopTests =
    [ testCase "one line per refused mutant, in order, the file under the root as the site, no next line" $
        T.lines
            ( renderStops $
                mutateRefusalStops "mutate" "/w" "/s/mutate/worktree" $
                    fmap
                        MutantRefused
                        ( MutantRefusal (MutantName "a") "src/a.hs" TextEmpty
                            :| [ MutantRefusal (MutantName "b") "src/a.hs" TextAbsent
                               , MutantRefusal (MutantName "c") "src/a.hs" $ TextNotUnique 2
                               , MutantRefusal (MutantName "d") "src/a.hs" TextUnchanged
                               , MutantRefusal (MutantName "e") "link" FileNotInTree
                               , MutantRefusal (MutantName "f") "blob.bin" $ FileNotText 1
                               , MutantRefusal (MutantName "g") "new.txt" NameRepeated
                               ]
                        )
            )
            @?= [ "agent-session-tools: mutate: mutant a has an empty text to replace (/w/src/a.hs); give from a text"
                    <> " the file holds once."
                , "agent-session-tools: mutate: mutant b's text to replace is not in the file (/w/src/a.hs); the text"
                    <> " to replace is no longer in the file, or the mutant names the wrong file: fix from or file in"
                    <> " the mutants file."
                , "agent-session-tools: mutate: mutant c's text to replace occurs 2 times in the file (/w/src/a.hs);"
                    <> " give from a text the file holds once: widen it."
                , "agent-session-tools: mutate: mutant d's replacement equals its text to replace (/w/src/a.hs); a"
                    <> " mutant that changes nothing would read as a survivor: give to another text."
                , "agent-session-tools: mutate: mutant e's file is not a regular file git tracks or lists untracked"
                    <> " (/w/link); name a file of the checkout as git spells it from the root; a link, a submodule, a"
                    <> " directory or an ignored file is not one."
                , "agent-session-tools: mutate: mutant f's file is not UTF-8 (/w/blob.bin); its bytes stop being UTF-8"
                    <> " at offset 1; a mutant edits text."
                , "agent-session-tools: mutate: mutant g's name is repeated in the mutants file (/w/new.txt); give each"
                    <> " mutant a name of its own, since the report has one line per name."
                ]
    , testCase "the in-use refusal names the processes and the worktree, after a mutant's refusal, no next line" $ do
        T.lines (renderStops $ mutateRefusalStops "mutate" "/w" aWorktree $ WorktreeInUse (leftover :| []) :| [])
            @?= [ "agent-session-tools: mutate: the worktree is in use (/s/mutate/worktree); 1 process runs under it"
                    <> " (100 sleep 30): another run, or a suite a stopped run left; wait for them or end them, then"
                    <> " run again."
                ]
        T.lines
            ( renderStops $
                mutateRefusalStops "mutate" "/w" aWorktree $
                    MutantRefused (MutantRefusal (MutantName "a") "src/a.hs" TextEmpty)
                        :| [WorktreeInUse $ leftover :| [leftover]]
            )
            @?= [ "agent-session-tools: mutate: mutant a has an empty text to replace (/w/src/a.hs); give from a text"
                    <> " the file holds once."
                , "agent-session-tools: mutate: the worktree is in use (/s/mutate/worktree); 2 processes run under it"
                    <> " (100 sleep 30, 100 sleep 30): another run, or a suite a stopped run left; wait for them or"
                    <> " end them, then run again."
                ]
    , testCase
        ( "every error's stop line: its site and words; doctor next after the checkout's git failure, no next line"
            <> " after a worktree that is not isolated, rm -f next after a file still there"
        )
        $ do
            let stopOf = mutateStop "mutate" Nothing "/w" "mutants.toml" "/tmp/l"
                failedUnmutated failure =
                    UnmutatedFailed
                        UnmutatedFailedData {failure, logFile = "mutate/unmutated.log", worktree = aWorktree}
                differsWith found =
                    RestoreDiffers
                        RestoreDiffersData {mutant = MutantName "m", file = "src/a.hs", found, worktree = aWorktree}
            T.lines (renderStop $ stopOf $ MutantsFileUnread $ FileFailure "mutants.toml" Missing)
                @?= [ "agent-session-tools: mutate: the mutants file could not be read (mutants.toml); it does not"
                        <> " exist; check the path."
                    ]
            T.lines (renderStop $ stopOf $ MutantsFileMalformed "name: give a name")
                @?= ["agent-session-tools: mutate: the mutants file does not parse (mutants.toml); name: give a name."]
            T.lines (renderStop $ stopOf $ GitFailed $ GitUnavailable $ ProgramNotFound "git")
                @?= [ "agent-session-tools: mutate: git could not answer (/w); git is not installed or not on the PATH;"
                        <> " install it."
                    , "next: agent-session-tools doctor"
                    ]
            T.lines
                ( renderStop $
                    stopOf $
                        WorktreeGitFailed
                            WorktreeGitFailedData
                                { worktree = aWorktree
                                , failure = GitUnavailable $ ProgramNotFound "git"
                                }
                )
                @?= [ "agent-session-tools: mutate: git could not answer in the worktree (/s/mutate/worktree); git is"
                        <> " not installed or not on the PATH; install it; clear the path by hand (a worktree git lists"
                        <> " as locked, which its line names: git worktree unlock on it, after which the next run's"
                        <> " forced add takes the path again; a worktree git lists: git worktree remove --force;"
                        <> " anything else at the path: rm -r), then run again, which makes it afresh."
                    ]
            T.lines (renderStop $ stopOf $ WorktreeNotIsolated notIsolated)
                @?= [ "agent-session-tools: mutate: the worktree's path is not a worktree of this checkout"
                        <> " (/s/mutate/worktree); its own root read names /w, so the suite's git calls would reach"
                        <> " that checkout; clear the path by hand (a worktree git lists as locked, which its line"
                        <> " names: git worktree unlock on it, after which the next run's forced add takes the path"
                        <> " again; a worktree git lists: git worktree remove --force; anything else at the path:"
                        <> " rm -r), then run again, which makes it afresh."
                    ]
            T.lines (renderStop $ stopOf $ FileFailed $ FileFailure "/w/src/a.hs" NoPermission)
                @?= [ "agent-session-tools: mutate: a file could not be read, copied or written (/w/src/a.hs);"
                        <> " permission denied; check its permissions."
                    ]
            -- The suite's start: the four process failures, each with its site, read from the failure, and a why
            -- that leaves the site out (the program, the log it could not open, or the suite command itself for
            -- a child's process-table line unread, which a bounded run never answers, since it reads no such
            -- line: pinned so each constructor has its site).
            T.lines (renderStop $ stopOf $ SuiteNotStarted $ ProgramNotFound "cabal")
                @?= [ "agent-session-tools: mutate: the suite command could not be started (cabal); it is not"
                        <> " installed or not on the PATH; install it."
                    ]
            T.lines
                ( renderStop $
                    stopOf $
                        SuiteNotStarted $
                            ProgramNotStarted ProgramNotStartedData {program = "cabal", why = "resource exhausted"}
                )
                @?= [ "agent-session-tools: mutate: the suite command could not be started (cabal); it could not be"
                        <> " started: resource exhausted."
                    ]
            T.lines
                ( renderStop $
                    stopOf $
                        SuiteNotStarted $
                            LogFileUnopened
                                LogFileUnopenedData {path = "/tmp/l/mutate/unmutated.log", problem = refused}
                )
                @?= [ "agent-session-tools: mutate: the suite command could not be started"
                        <> " (/tmp/l/mutate/unmutated.log); the log file could not be opened: permission denied; check"
                        <> " its permissions."
                    ]
            T.lines (renderStop $ stopOf $ SuiteNotStarted $ ChildIdentityUnread "the line is gone")
                @?= [ "agent-session-tools: mutate: the suite command could not be started (the suite command); its"
                        <> " process-table line could not be read: the line is gone."
                    ]
            T.lines (renderStop $ stopOf $ failedUnmutated $ UnmutatedExited 3)
                @?= [ "agent-session-tools: mutate: the unmutated run failed (/tmp/l/mutate/unmutated.log); the suite"
                        <> " exited 3 with no mutant applied, so no mutant can be judged: read the log, and fix the"
                        <> " suite or the checkout's changed files, which were copied into the worktree; the worktree"
                        <> " /s/mutate/worktree is kept."
                    ]
            assertContains "ran past the unmutated run's own limit of 3600 s" $
                renderStop $
                    stopOf $
                        failedUnmutated UnmutatedTimedOut
            T.lines (renderStop $ stopOf $ LeftoversUnread $ OwnPidUnparsed "no pid in field 1 of: x")
                @?= [ "agent-session-tools: mutate: the processes under the worktree could not be listed"
                        <> " (/proc/self/stat); no pid in field 1 of: x."
                    ]
            T.lines (renderStop $ stopOf $ LeftoversUnread $ ProcessTableUnlisted $ FileFailure "/proc" NoPermission)
                @?= [ "agent-session-tools: mutate: the processes under the worktree could not be listed (/proc);"
                        <> " permission denied; check its permissions."
                    ]
            T.lines (renderStop $ stopOf $ LeftoversUnread $ SocketTableUnread $ FileFailure "/proc/net/tcp" refused)
                @?= [ "agent-session-tools: mutate: the processes under the worktree could not be listed"
                        <> " (/proc/net/tcp); permission denied; check its permissions."
                    ]
            T.lines (renderStop $ stopOf $ LeftoversUnread $ OwnPidUnread $ FileFailure "/proc/self/stat" Missing)
                @?= [ "agent-session-tools: mutate: the processes under the worktree could not be listed"
                        <> " (/proc/self/stat); it does not exist; check the path."
                    ]
            T.lines (renderStop $ stopOf $ differsWith OtherBytes)
                @?= [ "agent-session-tools: mutate: the restore read back differently (/s/mutate/worktree/src/a.hs);"
                        <> " after the mutant m the file's bytes are not what was restored; the worktree is kept: check"
                        <> " the file by hand, then run again, which resets the worktree."
                    ]
            assertContains "the file's kind (plain or executable) is not what it had" $
                renderStop $
                    stopOf $
                        differsWith OtherKind
            assertContains "the file could not be read back (permission denied; check its permissions)" $
                renderStop $
                    stopOf $
                        differsWith $
                            Unread $
                                FileFailure "/s/mutate/worktree/src/a.hs" NoPermission
            T.lines (renderStop $ stopOf $ StillThere "/tmp/l/mutate/old.log")
                @?= [ "agent-session-tools: mutate: a file is still there after its removal (/tmp/l/mutate/old.log);"
                        <> " the run removed it and read it back still there; run again after the removal."
                    , "next: rm -f '/tmp/l/mutate/old.log'"
                    ]
    ]
  where
    aWorktree = "/s/mutate/worktree"
    notIsolated = WorktreeNotIsolatedData {worktree = aWorktree, root = "/w"}
    refused = NoPermission


-- | A run on the fakes: the result, the world after and the calls.
type Ran a = (a, World, [FakeCall])


-- | The command on the fakes, from the world, on a clock that steps 10 s
-- at every read.
mutateOn :: World -> MutateInput -> IO (Ran (Either MutateError (Either (NonEmpty MutateRefusal) MutateReport)))
mutateOn held input = pure $ onFakes held $ mutate input


-- | A program on the fakes the command uses, on the 10 s clock.
onFakes :: World -> Eff '[Git, Process, Files, Clock, State World, State [FakeCall]] a -> Ran a
onFakes = onFakesStepping 10


-- | A program on the fakes the command uses, on a clock that steps the
-- given time at every read.
onFakesStepping
    :: NominalDiffTime -> World -> Eff '[Git, Process, Files, Clock, State World, State [FakeCall]] a -> Ran a
onFakesStepping step held program =
    let ((result, _), world', calls) = runPureEff $ runFake held $ onClock $ onDisk program
     in (result, world', calls)
  where
    onClock = runClockFakeStepping step (utc 8 0)
    onDisk = runFilesFake . runProcessFake . runGitFake


-- | Whether a call is a worktree write or a bounded run.
isWorktreeOrRun :: FakeCall -> Bool
isWorktreeOrRun = \case
    AddedWorktree _ -> True
    ResetWorktree _ -> True
    CleanedWorktree _ -> True
    RanBounded _ -> True
    _ -> False


-- | Whether a call is a bounded run.
isRun :: FakeCall -> Bool
isRun = \case
    RanBounded _ -> True
    _ -> False


-- | The outcomes of a mutant's runs.
outcomes :: MutantRun -> [SuiteOutcome]
outcomes held = map (.outcome) $ NE.toList held.runs


-- | The survivors file the main world's run writes, as bytes.
survivorsOfMainRun :: IO ByteString
survivorsOfMainRun = do
    (_, after, _) <- mutateOn mainWorld anInput
    maybe (assertFailure "the main run wrote no survivors file") pure $
        Map.lookup (logs </> "survivors.toml") after.disk


-- | A bounded run as the fake logs it: the argv in the worktree, its log
-- under the logs, under the limit.
ranBounded :: Argv -> FilePath -> Seconds -> FakeCall
ranBounded = ranBoundedIn worktree


-- | 'ranBounded' in the directory given.
ranBoundedIn :: FilePath -> Argv -> FilePath -> Seconds -> FakeCall
ranBoundedIn directory argv name limit = RanBounded BoundedRun {argv, directory, logFile = logs </> name, limit}


-- | The main world: the checkout at 'root' with its rows and tracked
-- entries, the linked worktree holding HEAD's files, the files on disk,
-- the process table with the running tool's own line, the mutants file
-- and the scripted runs.
mainWorld :: World
mainWorld =
    emptyWorld
        { checkout =
            Just
                (fakeCheckout root "git@github.test:example-org/example-repo.git" headCommit)
                    { statusReads =
                        [ row Unmodified Modified "src/a.hs"
                        , row Untracked Untracked "new.txt"
                        , row Unmodified Deleted "gone.txt"
                        , row Unmodified Modified "link"
                        , row Unmodified Modified "sub"
                        , row Unmodified Modified "docs/note.md"
                        , row Unmodified Modified "bin/tool"
                        , (row Renamed Unmodified "moved.txt") {renamedFrom = Just "old.txt"}
                        , row Deleted Unmodified "staged-gone.txt"
                        , row Deleted Unmodified "sub-gone"
                        , row Untracked Untracked "vanished.txt"
                        ]
                            :| []
                    , tracked =
                        [ TrackedFile "src/a.hs" RegularFile
                        , TrackedFile "bin/run" ExecutableFile
                        , TrackedFile "bin/tool" ExecutableFile
                        , TrackedFile "gone.txt" RegularFile
                        , TrackedFile "staged-gone.txt" RegularFile
                        , TrackedFile "old.txt" RegularFile
                        , TrackedFile "docs/note.md" RegularFile
                        , TrackedFile "link" SymbolicLink
                        , TrackedFile "sub" Submodule
                        , TrackedFile "sub-gone" Submodule
                        , TrackedFile "blob.bin" RegularFile
                        ]
                    , worktrees = [linked]
                    }
        , disk =
            Map.unions
                [ Map.fromList
                    [ (root </> "src/a.hs", aText)
                    , (root </> "new.txt", "new\n")
                    , (root </> "bin/run", runText)
                    , (root </> "bin/tool", toolText)
                    , (root </> "docs/note.md", "note\n")
                    , (root </> "moved.txt", "moved\n")
                    , (root </> "blob.bin", "a\xff")
                    , (root </> "mutants.toml", TE.encodeUtf8 fourMutants)
                    , (ownProcStatPath, statLine 999 9)
                    , (logs </> "old.log", "stale\n")
                    ]
                , worktreeDisk worktree
                ]
        , executables = [root </> "bin/run", root </> "bin/tool", worktree </> "bin/run"]
        , links = Map.fromList [(root </> "link", "src/a.hs")]
        , directories = [root </> "sub", worktree </> "sub-gone"]
        , boundedRuns =
            Map.fromList [(suite, [unmutatedReply, caughtReply, untestedReply, loopReply]), (filtered, [survivedReply])]
        }
  where
    linked = FakeWorktree {path = worktree, branch = Nothing, head = headCommit, rows = [], busy = Nothing}
    unmutatedReply = boundedReply "all good\n" exit0
    untestedReply = boundedReply "build failed\n" $ ExitedWithin $ ExitedNonZero exit1


-- | The main world with a process, pid 100 running @sleep 30@, under the
-- worktree before the run.
busyWorld :: World
busyWorld =
    mainWorld
        { disk = Map.union (processUnder 100 "sleep 30") mainWorld.disk
        , links = Map.union (processLinks 100 $ worktree </> "dist") mainWorld.links
        }


-- | The worktree's files as HEAD holds them, under the path given.
worktreeDisk :: FilePath -> Map FilePath ByteString
worktreeDisk path =
    Map.fromList
        [ (path </> "src/a.hs", "ok = count == 1\nmultiple = 3\n")
        , (path </> "bin/run", runText)
        , (path </> "bin/tool", "#!/bin/sh\nexit 1\n")
        , (path </> "gone.txt", "gone\n")
        , (path </> "staged-gone.txt", "staged\n")
        , (path </> "old.txt", "old\n")
        , (path </> "docs/note.md", "old note\n")
        ]


-- | The main world with its checkout changed.
heldWith :: (FakeCheckout -> FakeCheckout) -> World
heldWith change = mainWorld {checkout = change <$> mainWorld.checkout}


-- | The world with the mutants file holding the text.
withMutants :: World -> Text -> World
withMutants held text = held {disk = Map.insert (root </> "mutants.toml") (TE.encodeUtf8 text) held.disk}


-- | The main input: the root, the mutants file at it, the example
-- profile's suite and pattern, the logs under @/tmp/l@ and the state dir
-- @/s@.
anInput :: MutateInput
anInput =
    MutateInput
        { root
        , mutantsFile = root </> "mutants.toml"
        , profile = exampleMutate
        , logDir = "/tmp/l"
        , stateDir = StateDir "/s"
        }


-- | The @[mutate]@ table these cases run with: @cabal test@ and the
-- example profile's @failed-test@ value, spelled here as the example
-- spells it (the law case reads the example file and checks the two
-- agree).
exampleMutate :: MutateProfile
exampleMutate = MutateProfile {suite, failedTest = either (error . T.unpack) id $ parseGroupedPattern source}
  where
    source = "^[[:space:]]+(.*[^[:space:]]):[[:space:]]+FAIL( \\([0-9.]+s\\))?$"


-- | The example profile, read from @profiles/example.toml@.
exampleProfile :: IO MutateProfile
exampleProfile = do
    profile <- assertRight . parseProfile =<< T.readFile "profiles/example.toml"
    maybe (assertFailure "the example profile has no [mutate] table") pure profile.mutate


-- | The worktree under the state dir @/s@.
worktree :: FilePath
worktree = worktreePath $ StateDir "/s"


-- | The logs under the gate log dir @/tmp/l@.
logs :: FilePath
logs = logsDirectory "/tmp/l"


-- | The suite's argv, @cabal test@.
suite :: Argv
suite = Argv "cabal" ["test"]


-- | The suite's argv with @limit-halved@'s filter appended.
filtered :: Argv
filtered = Argv "cabal" ["test", "--test-options=-p Limit"]


-- | @src/a.hs@ as the checkout holds it: HEAD's text with a line added.
aText :: ByteString
aText = "ok = count == 1\nmultiple = 3\n-- edited\n"


-- | @bin/run@: a script that exits 0.
runText :: ByteString
runText = "#!/bin/sh\nexit 0\n"


-- | @bin/tool@ as the checkout holds it: a script that exits 0, where
-- HEAD's exits 1.
toolText :: ByteString
toolText = "#!/bin/sh\nexit 0\n"


-- | The commit HEAD is at.
headCommit :: Sha
headCommit = fullSha "a"


-- | The four mutants of the main world's file.
fourMutants :: Text
fourMutants =
    T.unlines
        [ "[[mutant]]"
        , "name = \"guard-dropped\""
        , "file = \"src/a.hs\""
        , "from = \"count == 1\""
        , "to = \"count >= 1\""
        , ""
        , "[[mutant]]"
        , "name = \"limit-halved\""
        , "file = \"src/a.hs\""
        , "from = '''"
        , "multiple = 3"
        , "'''"
        , "to = '''"
        , "multiple = 1"
        , "'''"
        , "arguments = [\"--test-options=-p Limit\"]"
        , ""
        , "[[mutant]]"
        , "name = \"typo\""
        , "file = \"new.txt\""
        , "from = \"new\""
        , "to = \"nwe\""
        , ""
        , "[[mutant]]"
        , "name = \"loop-forever\""
        , "file = \"bin/run\""
        , "from = \"exit 0\""
        , "to = \"while :; do :; done\""
        ]


-- | A mutants file of one mutant.
oneMutant :: Text -> Text -> Text -> Text -> Text
oneMutant = oneMutantRepeating 1


-- | A mutants file of @guard-dropped@ alone.
guardDropped :: Text
guardDropped = oneMutant "guard-dropped" "src/a.hs" "count == 1" "count >= 1"


-- | A mutants file of @limit-halved@ alone, with its test filter.
limitHalved :: Text
limitHalved =
    T.unlines
        [ "[[mutant]]"
        , "name = \"limit-halved\""
        , "file = \"src/a.hs\""
        , "from = \"multiple = 3\""
        , "to = \"multiple = 1\""
        , "arguments = [\"--test-options=-p Limit\"]"
        ]


-- | A mutants file of one mutant that runs this many times.
oneMutantRepeating :: Int -> Text -> Text -> Text -> Text -> Text
oneMutantRepeating repeats name file from to =
    T.unlines
        [ "[[mutant]]"
        , "name = \"" <> name <> "\""
        , "file = \"" <> file <> "\""
        , "from = \"" <> from <> "\""
        , "to = \"" <> to <> "\""
        , "repeats = " <> T.pack (show repeats)
        ]


-- | A mutants file whose every mutant fails a pre-check: the text empty,
-- absent, twice, unchanged; the file a link, not there, not UTF-8; a
-- name repeated.
refusing :: Text
refusing =
    T.concat
        [ oneMutant "empty" "src/a.hs" "" "x"
        , oneMutant "absent" "src/a.hs" "nowhere" "x"
        , oneMutant "twice" "src/a.hs" " = " "x"
        , oneMutant "same" "src/a.hs" "count" "count"
        , oneMutant "linked" "link" "count" "x"
        , oneMutant "nowhere" "nope.hs" "count" "x"
        , oneMutant "binary" "blob.bin" "a" "b"
        , oneMutant "dup" "src/a.hs" "count" "x"
        , oneMutant "dup" "new.txt" "new" "x"
        ]


-- | A status row.
row :: StatusLetter -> StatusLetter -> FilePath -> StatusRow
row index workTree path = StatusRow {index, workTree, path, renamedFrom = Nothing}


-- | A bounded run that caught the mutant: exit 1 with two failed leaf
-- lines, the first the neutralised line of a real failed run, beside a
-- passing line and cabal's summary line.
caughtReply :: BoundedReply
caughtReply =
    boundedReply
        ( TE.encodeUtf8 $
            T.unlines
                [ "  agent-session-tools"
                , "    gate"
                , leafLine
                , "      the record names the supervisor:   FAIL (0.01s)"
                , "      the paths: gates/ under the state dir:    OK"
                , "Test suite agent-session-tools-test: FAIL"
                ]
        )
        $ ExitedWithin
        $ ExitedNonZero exit1


-- | A real failed leaf line of this repository's suite, neutralised: the
-- name as tasty printed it, its timing cut, @FAIL@ at the end.
leafLine :: Text
leafLine = "      " <> caughtLeaf <> ":        FAIL"


-- | The test the leaf line names.
caughtLeaf :: Text
caughtLeaf = "the help's state file is the path rule's: gates/<name>.json under the state dir"


-- | A bounded run the mutant survived: exit 0.
survivedReply :: BoundedReply
survivedReply = boundedReply "all good\n" exit0


-- | A bounded run killed at the limit that leaves a process, pid 100
-- running @sleep 30@ under the worktree.
loopReply :: BoundedReply
loopReply =
    (boundedReply "" Killed)
        { leaves = processUnder 100 "sleep 30"
        , leavesLinks = processLinks 100 $ worktree </> "dist"
        }


-- | A process's table entries: its stat line (the start ticks ten times
-- its pid) and its cmdline.
processUnder :: Int -> Text -> Map FilePath ByteString
processUnder pid command =
    Map.fromList
        [ (procStatPath $ Pid pid, statLine pid (pid * 10))
        , ("/proc/" <> show pid <> "/cmdline", TE.encodeUtf8 $ T.concat $ map (<> "\0") $ T.words command)
        ]


-- | A process's links: its @cwd@ at the directory, and one fd.
processLinks :: Int -> FilePath -> Map FilePath FilePath
processLinks pid directory =
    Map.fromList [("/proc/" <> show pid <> "/cwd", directory), ("/proc/" <> show pid <> "/fd/0", "/dev/null")]


-- | The process @loopReply@ leaves, as @ps@ lists it.
leftover :: RunningProcess
leftover =
    RunningProcess
        { identity = ProcessIdentity {pid = Pid 100, startTicks = StartTicks 1000}
        , argv = Argv "sleep" ["30"]
        , ports = []
        }


-- | A second process, pid 101 running @sleep 31@, as @ps@ lists it.
otherLeftover :: RunningProcess
otherLeftover =
    RunningProcess
        { identity = ProcessIdentity {pid = Pid 101, startTicks = StartTicks 1010}
        , argv = Argv "sleep" ["31"]
        , ports = []
        }


-- | A report of one mutant @m@ with the runs given, in the worktree,
-- after an unmutated run of 10 s.
reportOf :: NonEmpty SuiteRun -> MutateReport
reportOf runs =
    MutateReport
        { worktree
        , skipped = []
        , unmutated = UnmutatedRun {elapsed = Seconds 10, logFile = "mutate/unmutated.log"}
        , mutants = MutantRun {mutant = aMutant, runs = NE.zipWith numbered (1 :| [2 ..]) runs} :| []
        , survivorsFile = Nothing
        }
  where
    -- Built whole: logFile names a field of three records here.
    numbered ordinal run =
        SuiteRun
            { outcome = run.outcome
            , elapsed = run.elapsed
            , logFile = "mutate/m-" <> show (ordinal :: Int) <> ".log"
            , leftovers = run.leftovers
            , unreadable = run.unreadable
            }


-- | The mutant @m@ over @src/a.hs@.
aMutant :: Mutant
aMutant =
    Mutant
        { name = MutantName "m"
        , file = "src/a.hs"
        , from = "count == 1"
        , to = "count >= 1"
        , arguments = []
        , repeats = repeatsOnce
        }


-- | A run of 10 s with the outcome, no leftover.
runWith :: SuiteOutcome -> SuiteRun
runWith outcome = runLeaving outcome [] 0


-- | A run of 10 s with the outcome, the leftovers and the unreadable
-- count; built whole, since @outcome@ and @unreadable@ name fields of
-- other records here.
runLeaving :: SuiteOutcome -> [RunningProcess] -> Int -> SuiteRun
runLeaving outcome leftovers unreadable =
    SuiteRun {outcome, elapsed = Seconds 10, logFile = "mutate/m-1.log", leftovers, unreadable}


-- | A run that caught the mutant by one test.
caughtRun :: SuiteRun
caughtRun = runWith caughtOutcome


-- | Caught by one test, @a test@.
caughtOutcome :: SuiteOutcome
caughtOutcome = Caught $ "a test" :| []


-- | A run the mutant survived.
survivedRun :: SuiteRun
survivedRun = runWith Survived


-- | Two runs, the first caught and the second survived: flaky.
flakyRuns :: NonEmpty SuiteRun
flakyRuns = caughtRun :| [survivedRun]


-- | One runs list per verdict, in 'MutantVerdict''s order: caught, timed
-- out, survived, flaky, untested.
everyVerdictRuns :: [NonEmpty SuiteRun]
everyVerdictRuns =
    [ caughtRun :| []
    , runWith TimedOut :| []
    , survivedRun :| []
    , flakyRuns
    , runWith Untested :| []
    ]


-- | Every MutateError constructor with the exit it stands for.
everyError :: [(MutateError, Exit)]
everyError =
    [ (MutantsFileUnread $ FileFailure "/f" Missing, UsageError)
    , (MutantsFileUnread $ FileFailure "/f" NoPermission, Unreachable)
    , (MutantsFileMalformed "x", UsageError)
    , (GitFailed $ GitUnavailable $ ProgramNotFound "git", Unreachable)
    ,
        ( WorktreeGitFailed WorktreeGitFailedData {worktree, failure = GitUnavailable $ ProgramNotFound "git"}
        , Unreachable
        )
    , (WorktreeNotIsolated WorktreeNotIsolatedData {worktree, root}, Unreachable)
    , (FileFailed $ FileFailure "/f" NoPermission, Unreachable)
    , (SuiteNotStarted $ ProgramNotFound "cabal", Unreachable)
    ,
        ( UnmutatedFailed UnmutatedFailedData {failure = UnmutatedExited 3, logFile = "mutate/unmutated.log", worktree}
        , SubjectFailed
        )
    , (LeftoversUnread $ OwnPidUnparsed "x", Unreachable)
    ,
        ( RestoreDiffers RestoreDiffersData {mutant = MutantName "m", file = "f", found = OtherBytes, worktree}
        , ReadBackDiffers
        )
    , (StillThere "/tmp/l/mutate/old.log", ReadBackDiffers)
    ]


-- | A path the disk refuses, by permission.
refuse :: FilePath -> FilePath -> Maybe FileProblem
refuse path candidate = if candidate == path then Just NoPermission else Nothing


-- | Exit code 0 as a bounded run's outcome.
exit0 :: BoundedOutcome
exit0 = ExitedWithin ExitedZero


-- | Exit code 1.
exit1 :: NonZeroExit
exit1 = fromMaybe (error "1 is nonzero") $ parseNonZeroExit 1


-- | Exit code 3.
exit3 :: NonZeroExit
exit3 = fromMaybe (error "3 is nonzero") $ parseNonZeroExit 3
