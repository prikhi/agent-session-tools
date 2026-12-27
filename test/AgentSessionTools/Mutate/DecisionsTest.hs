{- | The pure decisions of @mutate@, named under the tree so the fence
admits the Internal modules: the one-occurrence replacement and the
occurrence count (a hedgehog property each, and the overlapping count);
the mutants file's parse (the worked example, each key missing, a
literal multi-line string, the optional keys, a bad name, a name too
long, a zero count, an unknown key, no table, a file that is not TOML)
and its text, which parses back to the mutants; the time limit's
multiple and floor, and the unmutated run's own limit; a mutant's
verdict by enumeration and clause order, with the three helpers over
the outcome and verdict sums; a suite run's outcome, one case per
adjacent clause pair; whether a mutant's file is one the tool may
mutate ('inTree') and the pre-checks' step from its kind read on disk
by enumeration ('sourceStep'); the pre-checks' verdict clause by clause
and in order, and its join with the read of the processes running under
the worktree; the overlay's step by enumeration of the path's kind
against each row and of the status letters in either column, the
unmerged pairs git-status(1) prints with a @D@ judged by the disk, and
its removal step by enumeration of the kind at the worktree's path; the
restore's read-back by enumeration.
-}
module AgentSessionTools.Mutate.DecisionsTest
    ( tests
    ) where

import Data.List.NonEmpty (NonEmpty (..))
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Hedgehog (Gen, forAll, property, (===))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))
import Test.Tasty.Hedgehog (testProperty)

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Hedgehog.Gen qualified as Gen
import Hedgehog.Range qualified as Range

import AgentSessionTools.Assert (assertContains, assertLeft, assertRight)
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), PathKind (..))
import AgentSessionTools.Git (StatusLetter (..), StatusRow (..), TrackedFile (..), TrackedKind (..))
import AgentSessionTools.GitHub.Types (Seconds (..), parseNonZeroExit)
import AgentSessionTools.Mutate.Failure
    ( MutantRefusal (..)
    , MutateRefusal (..)
    , RefusalReason (..)
    , RestoreReadBack (..)
    )
import AgentSessionTools.Mutate.Internal.Apply (applyMutant, occurrences)
import AgentSessionTools.Mutate.Internal.File (parseMutantsFile, renderMutantsFile)
import AgentSessionTools.Mutate.Internal.Limit (limitFloor, timeLimit, unmutatedLimit, unmutatedMultiple)
import AgentSessionTools.Mutate.Internal.Outcome (suiteOutcome)
import AgentSessionTools.Mutate.Internal.Plan
    ( OverlayStep (..)
    , ReadyMutant (..)
    , RemovalStep (..)
    , Source (..)
    , SourceReading (..)
    , SourceStep (..)
    , inTree
    , mutantRefusals
    , overlayStep
    , refusalsAtStart
    , removalStep
    , restoreReadBack
    , sourceStep
    )
import AgentSessionTools.Mutate.Types
    ( Mutant (..)
    , MutantName (..)
    , MutantVerdict (..)
    , MutantsFile (..)
    , OverlaySkipReason (..)
    , Repeats (unRepeats)
    , SuiteOutcome (..)
    , SuiteRun (..)
    , mutantVerdict
    , outcomeCaught
    , parseMutantName
    , parseRepeats
    , repeatsOnce
    , verdictFails
    , verdictReruns
    )
import AgentSessionTools.Process
    ( Argv (..)
    , BoundedOutcome (..)
    , Pid (..)
    , ProcessIdentity (..)
    , ProgramExit (..)
    , StartTicks (..)
    )
import AgentSessionTools.Profile (GroupedPattern, parseGroupedPattern)
import AgentSessionTools.Ps (RunningProcess (..))


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "mutate decisions"
        [ testProperty "a text with one occurrence: the replacement lands there, the rest is unchanged" $ property $ do
            before <- forAll filler
            after <- forAll filler
            from <- forAll replaced
            to <- forAll filler
            occurrences from (before <> from <> after) === 1
            applyMutant from to (before <> from <> after) === before <> to <> after
        , testProperty "occurrences counts as the file holds them: n texts between separators are n" $ property $ do
            -- The separators are never empty: two texts that touch (aa then aa, as aaaa) hold a third,
            -- overlapping start, which the count reports, as the unit case below pins.
            separators <- forAll $ Gen.list (Range.linear 1 6) separator
            from <- forAll replaced
            occurrences from (T.intercalate from separators) === length separators - 1
        , testCase
            ( "overlapping occurrences each count, an empty text occurs nowhere, a text with no occurrence comes back"
                <> " unchanged, and the worked replacement"
            )
            $ do
                occurrences "aa" "aaa" @?= 2
                occurrences "" "abc" @?= 0
                applyMutant "x" "y" "abc" @?= "abc"
                applyMutant "count == 1" "count >= 1" "ok = count == 1\n" @?= "ok = count >= 1\n"
        , testCase "the worked example parses to its two mutants, the literal string's first newline trimmed" $ do
            file <- assertRight $ parseMutantsFile example
            three <- assertRight $ parseRepeats 3
            NE.toList file.unMutantsFile
                @?= [ Mutant
                        { name = MutantName "guard-dropped"
                        , file = "src/AgentSessionTools/Mutate/Internal/Apply.hs"
                        , from = "| T.null from = 0"
                        , to = "| T.null from = 1"
                        , arguments = []
                        , repeats = repeatsOnce
                        }
                    , Mutant
                        { name = MutantName "limit-one-run"
                        , file = "src/AgentSessionTools/Mutate/Internal/Limit.hs"
                        , from = "unmutatedMultiple = 3\n"
                        , to = "unmutatedMultiple = 1\n"
                        , arguments = ["--test-options=-p Limit"]
                        , repeats = three
                        }
                    ]
        , testCase "each required key missing is refused by name; the two optional ones default" $ do
            mapM_
                (\key -> assertContains key =<< assertLeft (parseMutantsFile $ without key))
                ["name", "file", "from", "to"]
            bare <- assertRight $ parseMutantsFile $ oneWith "name = \"m\""
            map (\mutant -> (mutant.arguments, mutant.repeats)) (NE.toList bare.unMutantsFile) @?= [([], repeatsOnce)]
        , testCase
            ( "a bad name, a zero count, an unknown key, a file with no table and a file that is not TOML are refused,"
                <> " the first four named"
            )
            $ do
                assertContains "name" =<< assertLeft (parseMutantsFile $ oneWith "name = \"a/b\"")
                assertContains "repeats" =<< assertLeft (parseMutantsFile $ oneWith "name = \"m\"\nrepeats = 0")
                assertContains "typo" =<< assertLeft (parseMutantsFile $ oneWith "name = \"m\"\ntypo = 1")
                assertContains "one [[mutant]] table or more" =<< assertLeft (parseMutantsFile "mutant = []\n")
                -- A file that is not TOML carries toml-parser's own line, whose words are the library's: the refusal
                -- alone is pinned here; the exit and the path as the stop's site are MutateTest's not-TOML case.
                _ <- assertLeft $ parseMutantsFile "[[mutant"
                pure ()
        , testCase
            ( "a mutant's name: letters, digits, dash, underscore, at most 231 characters; a slash, a space, a dot,"
                <> " the empty and a longer one refused; a repeat count of 1 or more"
            )
            $ do
                parseMutantName "guard-dropped_2" @?= Right (MutantName "guard-dropped_2")
                mapM_
                    (\bad -> assertEqual (T.unpack bad) True $ either (const True) (const False) $ parseMutantName bad)
                    ["a/b", "a b", "", "a.b", T.replicate 232 "a"]
                parseMutantName (T.replicate 231 "a") @?= Right (MutantName $ T.replicate 231 "a")
                assertContains "231" =<< assertLeft (parseMutantName $ T.replicate 232 "a")
                fmap (.unRepeats) (parseRepeats 3) @?= Right 3
                repeatsOnce.unRepeats @?= 1
                assertContains "above 0" =<< assertLeft (parseRepeats 0)
        , testCase "the file's text parses back to the mutants: a quote, a backslash, a newline, a tab among them" $ do
            two <- assertRight $ parseRepeats 2
            let mutants =
                    Mutant
                        { name = MutantName "quoted"
                        , file = "a \"b\"/c.hs"
                        , from = "say \"hi\\\\\"\n\t"
                        , to = "\x01 control"
                        , arguments = ["--x", "y z"]
                        , repeats = two
                        }
                        :| [plain]
                plain =
                    Mutant
                        { name = MutantName "plain"
                        , file = "f"
                        , from = "a"
                        , to = "b"
                        , arguments = []
                        , repeats = repeatsOnce
                        }
            parsed <- assertRight $ parseMutantsFile $ renderMutantsFile $ MutantsFile mutants
            parsed @?= MutantsFile mutants
            assertContains "repeats = 2" $ renderMutantsFile $ MutantsFile mutants
        , testCase
            ( "the limit: three unmutated runs, at least 3 s (142 s is 426 s, 0 s and 1 s are 3 s); the unmutated"
                <> " run's own limit"
            )
            $ do
                timeLimit (Seconds 142) @?= Seconds 426
                timeLimit (Seconds 0) @?= Seconds 3
                timeLimit (Seconds 1) @?= Seconds 3
                timeLimit (Seconds 2) @?= Seconds 6
                (unmutatedMultiple, limitFloor, unmutatedLimit) @?= (3, Seconds 3, Seconds 3600)
        , testCase "a mutant's verdict by enumeration of the runs' outcomes, and the clauses' order" $ do
            mutantVerdict (runs [Caught one]) @?= MutantCaught
            mutantVerdict (runs [TimedOut]) @?= MutantTimedOut
            mutantVerdict (runs [Survived]) @?= MutantSurvived
            mutantVerdict (runs [Untested]) @?= MutantUntested
            -- The order that shows: timed out before caught (all timed out is timed out, not caught), and
            -- caught-or-timed-out before flaky. The untested clause's place is free: no runs satisfy an
            -- all-clause while one is untested, so a flip moving it below them survives; survived and timed
            -- out are each an all-clause over disjoint outcomes, so no runs reach both and their order shows
            -- nowhere.
            mutantVerdict (runs [Caught one, Untested]) @?= MutantUntested
            mutantVerdict (runs [Survived, Untested]) @?= MutantUntested
            mutantVerdict (runs [TimedOut, TimedOut]) @?= MutantTimedOut
            mutantVerdict (runs [Caught one, TimedOut]) @?= MutantCaught
            mutantVerdict (runs [Caught one, Survived, Caught one]) @?= MutantFlaky
            mutantVerdict (runs [TimedOut, Survived]) @?= MutantFlaky
            [minBound .. maxBound] @?= [MutantCaught, MutantTimedOut, MutantSurvived, MutantFlaky, MutantUntested]
        , testCase "the helpers by enumeration: a run counts as caught, a verdict fails the run, one is rerun" $ do
            map outcomeCaught [TimedOut, Survived, Caught one, Untested] @?= [True, False, True, False]
            map verdictFails [minBound .. maxBound] @?= [False, False, True, True, True]
            map verdictReruns [minBound .. maxBound] @?= [False, False, True, True, False]
        , testCase "a suite run's outcome, one case per adjacent clause pair, in order" $ do
            let failing = "  a test:   FAIL\n"
            -- The limit beside a failed-test line: timed out, not caught.
            suiteOutcome leaf Killed failing @?= TimedOut
            -- Killed carries no exit, so the limit beside an exit of 0 is a pair the type cannot hold; the
            -- clause's order against survived is the type's. The limit alone is pinned.
            suiteOutcome leaf Killed "" @?= TimedOut
            -- An exit of 0 beside a failed-test line: survived, not caught.
            suiteOutcome leaf (ExitedWithin ExitedZero) failing @?= Survived
            -- A nonzero exit with a failed-test line: caught, with the group.
            suiteOutcome leaf (ExitedWithin $ ExitedNonZero exit1) failing @?= Caught ("a test" :| [])
            -- A nonzero exit with no such line: untested.
            suiteOutcome leaf (ExitedWithin $ ExitedNonZero exit1) "build failed\n" @?= Untested
            -- Every matching line, in the log's order, under CRLF line ends too.
            suiteOutcome leaf (ExitedWithin $ ExitedNonZero exit1) "  b:  FAIL\r\n  a:  FAIL\r\n"
                @?= Caught ("b" :| ["a"])
        , testCase "the pre-checks' verdict clause by clause and in order; with none, every mutant with its source" $ do
            let source = Source {bytes = "ok = count == 1\n", kind = PlainPath, text = "ok = count == 1\n"}
                sources =
                    Map.fromList [("f", SourceRead source), ("bin", SourceNotText 3), ("link", SourceNotInTree)]
                mutantOf name file from to =
                    Mutant {name = MutantName name, file, from, to, arguments = [], repeats = repeatsOnce}
                refusalsOf mutants = either (map (.reason) . NE.toList) (const []) $ mutantRefusals mutants sources
            refusalsOf (mutantOf "a" "f" "" "x" :| []) @?= [TextEmpty]
            refusalsOf (mutantOf "a" "f" "nowhere" "x" :| []) @?= [TextAbsent]
            refusalsOf (mutantOf "a" "f" " " "x" :| []) @?= [TextNotUnique 4]
            refusalsOf (mutantOf "a" "f" "count" "count" :| []) @?= [TextUnchanged]
            refusalsOf (mutantOf "a" "link" "count" "x" :| []) @?= [FileNotInTree]
            refusalsOf (mutantOf "a" "nope" "count" "x" :| []) @?= [FileNotInTree]
            refusalsOf (mutantOf "a" "bin" "count" "x" :| []) @?= [FileNotText 3]
            refusalsOf (mutantOf "a" "f" "count" "x" :| [mutantOf "a" "f" "ok" "y"]) @?= [NameRepeated, NameRepeated]
            -- The order within one mutant: the file's reasons, then the text's, then the replacement's, then the
            -- name's.
            refusalsOf (mutantOf "a" "bin" "" "" :| [mutantOf "a" "f" "" ""])
                @?= [FileNotText 3, TextUnchanged, NameRepeated, TextEmpty, TextUnchanged, NameRepeated]
            ready <- assertRight $ mutantRefusals (mutantOf "a" "f" "count" "x" :| [mutantOf "b" "f" "ok" "y"]) sources
            map (.mutant.name) (NE.toList ready) @?= [MutantName "a", MutantName "b"]
            map (.source) (NE.toList ready) @?= [source, source]
            -- A refusal carries the mutant's name and file.
            refused <- assertLeft $ mutantRefusals (mutantOf "a" "f" "nowhere" "x" :| []) sources
            NE.toList refused @?= [MutantRefusal {mutant = MutantName "a", file = "f", reason = TextAbsent}]
        , testCase "a mutant's file is in the tree when git tracks it as a file or a status row lists it untracked" $ do
            let tracked =
                    [ TrackedFile "src/a.hs" RegularFile
                    , TrackedFile "bin/run" ExecutableFile
                    , TrackedFile "link" SymbolicLink
                    , TrackedFile "sub" Submodule
                    ]
                rows = [StatusRow {index = Untracked, workTree = Untracked, path = "new.txt", renamedFrom = Nothing}]
            map (inTree tracked rows) ["src/a.hs", "bin/run", "link", "sub", "new.txt", "nope"]
                @?= [True, True, False, False, True, False]
        , testCase "the run's refusals at once: each mutant's, then the worktree in use; the ready mutants with none" $
            do
                let source = Source {bytes = "ok\n", kind = PlainPath, text = "ok\n"}
                    sources = Map.fromList [("f", SourceRead source)]
                    good =
                        Mutant
                            { name = MutantName "a"
                            , file = "f"
                            , from = "ok"
                            , to = "x"
                            , arguments = []
                            , repeats = repeatsOnce
                            }
                    bad = good {name = MutantName "b", from = "nowhere"}
                    busy =
                        RunningProcess
                            { identity = ProcessIdentity {pid = Pid 7, startTicks = StartTicks 1}
                            , argv = Argv "sleep" ["1"]
                            , ports = []
                            }
                    badRefusal = MutantRefused MutantRefusal {mutant = MutantName "b", file = "f", reason = TextAbsent}
                refusalsAtStart (bad :| []) sources [busy] @?= Left (badRefusal :| [WorktreeInUse $ busy :| []])
                refusalsAtStart (bad :| []) sources [] @?= Left (badRefusal :| [])
                refusalsAtStart (good :| []) sources [busy] @?= Left (WorktreeInUse (busy :| []) :| [])
                refusalsAtStart (good :| []) sources [] @?= Right (ReadyMutant {mutant = good, source} :| [])
        , testCase
            ( "the overlay's step by enumeration of the path's kind against each row and of the status letters in"
                <> " either column: a deletion removed whatever is on disk in the checkout, a file copied, another"
                <> " kind skipped as such, a missing path skipped as gone, another failure the run's; the unmerged"
                <> " DU and UD judged by the disk, copied with a file there and removed with none, DD removed"
            )
            $ do
                let modified = StatusRow {index = Unmodified, workTree = Modified, path = "p", renamedFrom = Nothing}
                    deleted = modified {workTree = Deleted}
                    staged = modified {index = Deleted, workTree = Unmodified}
                    untracked = modified {index = Untracked, workTree = Untracked}
                    stepsOf row = map (overlayStep row . Right) [minBound .. maxBound]
                    skipped = Right $ SkipPath SkipAnotherKind
                    indexLetter letter = modified {index = letter, workTree = Unmodified}
                    workTreeLetter letter = modified {index = Unmodified, workTree = letter}
                    onPlain row = overlayStep row $ Right PlainPath
                    expectedFor letter = Right $ if letter == Deleted then RemoveFromWorktree else CopyOver
                stepsOf modified @?= [skipped, skipped, Right CopyOver, Right CopyOver, skipped]
                stepsOf untracked @?= [skipped, skipped, Right CopyOver, Right CopyOver, skipped]
                stepsOf deleted @?= replicate 5 (Right RemoveFromWorktree)
                stepsOf staged @?= replicate 5 (Right RemoveFromWorktree)
                map (onPlain . indexLetter) [minBound .. maxBound] @?= map expectedFor [minBound .. maxBound]
                map (onPlain . workTreeLetter) [minBound .. maxBound] @?= map expectedFor [minBound .. maxBound]
                -- The rows above pin each letter alone: a D in either column removes, any other letter copies.
                -- The unmerged pairs git-status(1) prints with a D (Short Format): DU (deleted by us) and UD
                -- (deleted by them) leave a version in the tree (git's own conflict line, "Version <side> of
                -- <path> left in tree"), so the disk decides, as for a row with no deletion: the file there is
                -- copied, nothing there is removed; DD (both deleted) leaves nothing and is removed by its letters.
                let deletedByUs = modified {index = Deleted, workTree = Unmerged}
                    deletedByThem = modified {index = Unmerged, workTree = Deleted}
                    nothingThere = Left $ FileFailure "p" Missing
                assertEqual "deleted by them (UD), a plain file on disk: copied" (Right CopyOver) $
                    onPlain deletedByThem
                assertEqual "deleted by us (DU), a plain file on disk: copied" (Right CopyOver) $ onPlain deletedByUs
                assertEqual "deleted by them (UD), nothing on disk: removed" (Right RemoveFromWorktree) $
                    overlayStep deletedByThem nothingThere
                assertEqual "deleted by us (DU), nothing on disk: removed" (Right RemoveFromWorktree) $
                    overlayStep deletedByUs nothingThere
                assertEqual "deleted by them (UD), a link on disk: skipped as another kind" skipped $
                    overlayStep deletedByThem (Right LinkPath)
                assertEqual "both deleted (DD): removed" (Right RemoveFromWorktree) $
                    onPlain modified {index = Deleted, workTree = Deleted}
                overlayStep modified (Left $ FileFailure "p" Missing) @?= Right (SkipPath SkipGoneSinceStatusRead)
                overlayStep deleted (Left $ FileFailure "p" Missing) @?= Right RemoveFromWorktree
                overlayStep modified (Left $ FileFailure "p" NoPermission) @?= Left (FileFailure "p" NoPermission)
        , testCase
            ( "the pre-checks' step for a mutant's file by enumeration of its kind on disk: a plain or executable"
                <> " file read, another kind, a missing path or a path under a file not in the tree, another"
                <> " failure the run's"
            )
            $ do
                map (sourceStep . Right) [minBound .. maxBound]
                    @?= [ Right SourceNotRegular
                        , Right SourceNotRegular
                        , Right $ ReadSource ExecutablePath
                        , Right $ ReadSource PlainPath
                        , Right SourceNotRegular
                        ]
                sourceStep (Left $ FileFailure "p" Missing) @?= Right SourceNotRegular
                sourceStep (Left $ FileFailure "p" WrongKind) @?= Right SourceNotRegular
                sourceStep (Left $ FileFailure "p" NoPermission) @?= Left (FileFailure "p" NoPermission)
        , testCase
            ( "the overlay's removal step by enumeration of the kind at the worktree's path: a file, a link or"
                <> " nothing removed, a directory skipped as one at a removed path, another kind skipped as such,"
                <> " another failure the run's"
            )
            $ do
                map (removalStep . Right) [minBound .. maxBound]
                    @?= [ Right RemovePath
                        , Right $ SkipRemoval SkipDirectoryAtRemovedPath
                        , Right RemovePath
                        , Right RemovePath
                        , Right $ SkipRemoval SkipAnotherKind
                        ]
                [minBound .. maxBound] @?= [LinkPath, DirectoryPath, ExecutablePath, PlainPath, OtherPath]
                removalStep (Left $ FileFailure "p" Missing) @?= Right RemovePath
                removalStep (Left $ FileFailure "p" NoPermission) @?= Left (FileFailure "p" NoPermission)
                [minBound .. maxBound] @?= [SkipAnotherKind, SkipGoneSinceStatusRead, SkipDirectoryAtRemovedPath]
        , testCase
            ( "the restore's read-back by enumeration: a failed read, a failed kind read, other bytes, another kind,"
                <> " or as restored"
            )
            $ do
                let source = Source {bytes = "ok\n", kind = PlainPath, text = "ok\n"}
                    refused = FileFailure "p" NoPermission
                restoreReadBack source (Left refused) (Right PlainPath) @?= Just (Unread refused)
                restoreReadBack source (Right "ok\n") (Left refused) @?= Just (Unread refused)
                restoreReadBack source (Right "other\n") (Right PlainPath) @?= Just OtherBytes
                restoreReadBack source (Right "ok\n") (Right ExecutablePath) @?= Just OtherKind
                restoreReadBack source (Right "ok\n") (Right PlainPath) @?= Nothing
        ]
  where
    one = "a test" :| []
    runs outcomes = NE.fromList [runOf outcome | outcome <- outcomes]
    runOf outcome = SuiteRun {outcome, elapsed = Seconds 1, logFile = "l", leftovers = [], unreadable = 0}
    leaf = compiled "^[[:space:]]+(.*[^[:space:]]):[[:space:]]+FAIL( \\([0-9.]+s\\))?$"
    exit1 = fromMaybe (error "1 is nonzero") $ parseNonZeroExit 1


-- | A grouped pattern from a literal; not named @pattern@, which hlint's
-- parser takes as a keyword.
compiled :: Text -> GroupedPattern
compiled = either (error . T.unpack) id . parseGroupedPattern


-- | A filler of characters outside the replaced text's alphabet, possibly
-- empty.
filler :: Gen Text
filler = T.pack <$> Gen.string (Range.linear 0 8) (Gen.element ("xyz \n" :: String))


-- | A separator: a 'filler' that is never empty, so two replaced texts
-- never touch.
separator :: Gen Text
separator = T.pack <$> Gen.string (Range.linear 1 8) (Gen.element ("xyz \n" :: String))


-- | A text to replace, of one to four characters from an alphabet no
-- filler uses, so a text built from fillers and texts to replace holds
-- one where it was put and nowhere else.
replaced :: Gen Text
replaced = T.pack <$> Gen.string (Range.linear 1 4) (Gen.element ("ab" :: String))


-- | The worked example of the mutants file.
example :: Text
example =
    T.unlines
        [ "[[mutant]]"
        , "name = \"guard-dropped\""
        , "file = \"src/AgentSessionTools/Mutate/Internal/Apply.hs\""
        , "from = \"| T.null from = 0\""
        , "to = \"| T.null from = 1\""
        , ""
        , "[[mutant]]"
        , "name = \"limit-one-run\""
        , "file = \"src/AgentSessionTools/Mutate/Internal/Limit.hs\""
        , "from = '''"
        , "unmutatedMultiple = 3"
        , "'''"
        , "to = '''"
        , "unmutatedMultiple = 1"
        , "'''"
        , "arguments = [\"--test-options=-p Limit\"]"
        , "repeats = 3"
        ]


-- | One mutant whose name line is the text given, which stands where the
-- name line goes and may hold more keys; the other three keys fixed.
oneWith :: Text -> Text
oneWith nameLine = T.unlines ["[[mutant]]", nameLine, "file = \"f\"", "from = \"a\"", "to = \"b\""]


-- | One mutant with the named key left out.
without :: Text -> Text
without key =
    T.unlines $ "[[mutant]]" : [line | (held, line) <- keyed, held /= key]
  where
    keyed = [("name", "name = \"m\""), ("file", "file = \"f\""), ("from", "from = \"a\""), ("to", "to = \"b\"")]
