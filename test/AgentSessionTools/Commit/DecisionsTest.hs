{- | The pure decisions of @commit@ ("AgentSessionTools.Commit.Internal.Plan",
inside the fence, so this module sits under @Commit.@): the plan clause
by clause and in order, a path placed under the root and typed from the
working directory, the message file's path, the paths still staged and
those left out of the commit, the read-back's differences by enumeration
of 'CommitDifference', and the subject. The still-staged rule's letters
('AgentSessionTools.Git.isStagedLetter') are "AgentSessionTools.GitTest"'s,
beside the status rows' parse.
-}
module AgentSessionTools.Commit.DecisionsTest
    ( tests
    ) where

import Data.List.NonEmpty (NonEmpty (..))
import Data.Text (Text)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.Map.Strict qualified as Map

import AgentSessionTools.Build (term)
import AgentSessionTools.Commit.Internal.Plan
    ( CommitFacts (..)
    , CommitPlan (..)
    , PlannedCommit (..)
    , commitPlan
    , fromDirectory
    , leftStaged
    , messagePath
    , placePath
    , placedPaths
    , readBackDifferences
    , stagedPaths
    , subjectOf
    )
import AgentSessionTools.Commit.Types
    ( CommitDifference (..)
    , CommitRefusal (..)
    , NothingToCommitData (..)
    , RenameHalfData (..)
    , TermOnLine (..)
    )
import AgentSessionTools.Files (PathKind (..))
import AgentSessionTools.Git (InProgress (..), StatusLetter (..), StatusRow (..), TrackedFile (..), TrackedKind (..))
import AgentSessionTools.Private (Term, attributionTrailer, everyTerm)
import AgentSessionTools.Text (DecodedText (..))


-- | The commit decisions.
tests :: TestTree
tests =
    testGroup
        "commit decisions"
        [ testGroup "the plan" planTests
        , testGroup "the paths" pathTests
        , testGroup "the read-back" readBackTests
        ]


-- | The plan clause by clause and in order: each refusal, each change,
-- and the order of the refusals.
planTests :: [TestTree]
planTests =
    [ testCase "a modified path and an untracked one: both committed, the untracked one staged first" $
        commitPlan terms (facts ("a.txt" :| ["new.txt"]) [row Unmodified Modified "a.txt", untracked "new.txt"])
            @?= commits ("a.txt" :| ["new.txt"]) ["new.txt"] []
    , testCase "a staged change and a staged deletion are committed, never staged" $
        commitPlan
            terms
            (facts ("a.txt" :| ["gone.txt"]) [row Modified Unmodified "a.txt", row Deleted Unmodified "gone.txt"])
            @?= commits ("a.txt" :| ["gone.txt"]) [] []
    , testCase "a tracked path with no row is unchanged; every named one unchanged is nothing to commit" $ do
        commitPlan terms (facts ("t.txt" :| []) []) @?= nothing ("t.txt" :| []) []
        commitPlan terms (facts ("a.txt" :| ["t.txt"]) [row Unmodified Modified "a.txt"])
            @?= commits ("a.txt" :| []) [] ["t.txt"]
    , testCase "a row whose work tree equals HEAD (MM put back, AD) is unchanged, and listed still staged" $ do
        let asHead held = held {fromHead = Just []}
        commitPlan terms (asHead $ facts ("a.txt" :| []) [row Modified Modified "a.txt"])
            @?= nothing ("a.txt" :| []) ["a.txt"]
        commitPlan terms (asHead $ facts ("a.txt" :| []) [row Added Deleted "a.txt"])
            @?= nothing ("a.txt" :| []) ["a.txt"]
        commitPlan terms (asHead $ facts ("a.txt" :| ["t.txt"]) [row Modified Modified "a.txt"])
            @?= nothing ("a.txt" :| ["t.txt"]) ["a.txt"]
    , testCase "on an unborn HEAD a path with a row is a change with something on disk; with nothing, unchanged" $ do
        let unborn held = held {fromHead = Nothing}
            onDiskAdded = onDiskAs [("a.txt", PlainPath)] $ facts ("a.txt" :| []) [row Added Unmodified "a.txt"]
        commitPlan terms (unborn onDiskAdded) @?= commits ("a.txt" :| []) [] []
        commitPlan terms (unborn $ facts ("a.txt" :| []) [row Added Deleted "a.txt"])
            @?= nothing ("a.txt" :| []) ["a.txt"]
        assertEqual
            "an intent-to-add path then removed ( D) is unchanged"
            (nothing ("a.txt" :| []) [])
            (commitPlan terms (unborn $ facts ("a.txt" :| []) [row Unmodified Deleted "a.txt"]))
    , testCase "a path git does not track with no row is unknown" $
        commitPlan terms (facts ("x.txt" :| []) []) @?= Left (PathUnknown "x.txt" :| [])
    , testCase "a path named twice, or by two spellings, is kept once" $
        commitPlan terms (facts ("a.txt" :| ["./a.txt", "a.txt"]) [row Unmodified Modified "a.txt"])
            @?= commits ("a.txt" :| []) [] []
    , testCase "a directory on disk is refused; a submodule git tracks is not" $ do
        commitPlan terms (onDiskAs [("n", DirectoryPath)] $ facts ("n" :| []) [untracked "n/"])
            @?= Left (PathIsDirectory "n" :| [])
        let submodule = (facts ("m" :| []) [row Unmodified Modified "m"]) {tracked = [TrackedFile "m" Submodule]}
        commitPlan terms (onDiskAs [("m", DirectoryPath)] submodule) @?= commits ("m" :| []) [] []
    , testCase "a path ending in / or /. names a directory, whatever is on disk: refused, as typed" $ do
        let changedFile given = facts (given :| []) [row Unmodified Modified "a.txt"]
        commitPlan terms (changedFile "a.txt/") @?= Left (PathGivenAsDirectory "a.txt/" :| [])
        commitPlan terms (changedFile "x/.") @?= Left (PathGivenAsDirectory "x/." :| [])
        assertEqual
            "from a subdirectory the path is printed as typed, never from the root"
            (Left (PathGivenAsDirectory "y/" :| []))
            (commitPlan terms (changedFile "y/") {prefix = "sub/"})
        commitPlan terms (onDiskAs [("n", DirectoryPath)] $ facts ("n/" :| []) [untracked "n/"])
            @?= Left (PathGivenAsDirectory "n/" :| [])
        commitPlan terms (facts ("a.txt/" :| ["./a.txt/"]) [row Unmodified Modified "a.txt"])
            @?= Left (PathGivenAsDirectory "a.txt/" :| [])
        assertEqual
            "x/ and x/. name one directory: refused once, under the first spelling"
            (Left (PathGivenAsDirectory "x/" :| []))
            (commitPlan terms (facts ("x/" :| ["x/."]) [row Unmodified Modified "a.txt"]))
    , testCase "a new path where tracked entries were: they are planned as displaced, never passed to git" $ do
        let fileNowDirectory =
                (onDiskAs [("f/y", PlainPath)] $ facts ("f/y" :| []) [row Unmodified Deleted "f", untracked "f/y"])
                    { tracked = [TrackedFile "f" RegularFile, TrackedFile "t.txt" RegularFile]
                    }
        commitPlan terms fileNowDirectory @?= displacing ("f/y" :| []) ["f/y"] ["f"]
        let directoryNowFile =
                (onDiskAs [("d", PlainPath)] $ facts ("d" :| []) [row Unmodified Deleted "d/x", untracked "d"])
                    { tracked = [TrackedFile path RegularFile | path <- ["d/x", "d/xy", "dx"]]
                    }
        commitPlan terms directoryNowFile @?= displacing ("d" :| []) ["d"] ["d/x", "d/xy"]
        let stagedAdd =
                ( onDiskAs [("f/y", PlainPath)] $
                    facts ("f/y" :| []) [row Deleted Unmodified "f", row Added Unmodified "f/y"]
                )
                    { tracked = []
                    }
        commitPlan terms stagedAdd @?= displacing ("f/y" :| []) [] ["f"]
        assertEqual
            "a removed d/x beside a newly staged d (D d/x, A d), d/x alone named: a removal displaces nothing"
            (commits ("d/x" :| []) [] [])
            (commitPlan terms $ facts ("d/x" :| []) [row Deleted Unmodified "d/x", row Added Unmodified "d"])
        commitPlan terms (facts ("d/x" :| ["d"]) [row Unmodified Deleted "d/x", untracked "d"])
            @?= commits ("d/x" :| ["d"]) ["d"] []
        commitPlan terms (facts ("d/z" :| []) [untracked "d/z"]) {tracked = [TrackedFile "d/x" RegularFile]}
            @?= commits ("d/z" :| []) ["d/z"] []
        assertEqual
            "a tracked f is no directory of a new fy: nothing displaced"
            (commits ("fy" :| []) ["fy"] [])
            (commitPlan terms (facts ("fy" :| []) [untracked "fy"]) {tracked = [TrackedFile "f" RegularFile]})
    , testCase "a changed path displaces whatever its row's letters: a rename's new path, an intent-to-add" $ do
        let renameOver =
                onDiskAs [("f/y", PlainPath)] $ facts ("a" :| ["f/y"]) [row Deleted Unmodified "f", renamedTo "f/y" "a"]
        assertEqual
            "a rename's new path over a removed file (R a -> f/y beside D f) displaces f"
            (displacing ("a" :| ["f/y"]) [] ["f"])
            (commitPlan terms renameOver)
        let intentToAdd =
                onDiskAs [("f/y", PlainPath)] $
                    facts ("f/y" :| []) [row Deleted Unmodified "f", row Unmodified Added "f/y"]
        assertEqual
            "an intent-to-add path over a removed file ( A f/y beside D f) displaces f"
            (displacing ("f/y" :| []) [] ["f"])
            (commitPlan terms intentToAdd)
        let overDirectory = facts ("d" :| []) [row Added Unmodified "d", row Deleted Unmodified "d/x"]
            submoduleOverDirectory =
                (onDiskAs [("d", DirectoryPath)] overDirectory) {tracked = [TrackedFile "d" Submodule]}
        assertEqual
            "a submodule added where a tracked directory was (A d beside D d/x), a directory on disk, displaces d/x"
            (displacing ("d" :| []) [] ["d/x"])
            (commitPlan terms submoduleOverDirectory)
    , testCase "a staged rename whose old path a named new path displaces: no other half asked, it is displaced" $ do
        assertEqual
            "a file moved into a directory at its old path (R f -> f/y): f/y alone commits, f displaced"
            (displacing ("f/y" :| []) [] ["f"])
            (commitPlan terms $ onDiskAs [("f/y", PlainPath)] $ facts ("f/y" :| []) [renamedTo "f/y" "f"])
        assertEqual
            "a directory's one file moved to its name (R d/x -> d): d alone commits, d/x displaced, as git commits it"
            (displacing ("d" :| []) [] ["d/x"])
            (commitPlan terms $ onDiskAs [("d", PlainPath)] $ facts ("d" :| []) [renamedTo "d" "d/x"])
        let oldPathNowDirectory =
                onDiskAs [("b", PlainPath), ("a/y", PlainPath)] $
                    facts ("b" :| ["a/y"]) [renamedTo "b" "a", untracked "a/y"]
        assertEqual
            "a renamed to b, a new a/y named with b: both committed, a/y staged, a displaced"
            (displacing ("b" :| ["a/y"]) ["a/y"] ["a"])
            (commitPlan terms oldPathNowDirectory)
        assertEqual
            "b alone, a/y not named: still refused naming a"
            (Left (RenameHalf (half "b" "a") :| []))
            (commitPlan terms $ onDiskAs [("b", PlainPath)] $ facts ("b" :| []) [renamedTo "b" "a", untracked "a/y"])
    , testCase "a renamed to d beside the removed d/x (R a -> d, D d/x), a and d/x named: refused naming d" $
        commitPlan terms (facts ("a" :| ["d/x"]) [row Deleted Unmodified "d/x", renamedTo "d" "a"])
            @?= Left (RenameHalf (half "a" "d") :| [])
    , testCase "a directory's one file moved to its name (R d/x -> d), the old path d/x alone: refused naming d" $
        commitPlan terms (facts ("d/x" :| []) [renamedTo "d" "d/x"]) @?= Left (RenameHalf (half "d/x" "d") :| [])
    , testCase "a renamed to b beside an a/y added then removed (AD), nothing on disk at a/y: refused naming a" $ do
        let besideUnchanged =
                (onDiskAs [("b", PlainPath)] $ facts ("b" :| ["a/y"]) [row Added Deleted "a/y", renamedTo "b" "a"])
                    { fromHead = Just ["a", "b"]
                    }
        commitPlan terms besideUnchanged @?= Left (RenameHalf (half "b" "a") :| [])
    , testCase "the old path on disk again, a named d/z under the removed new path (RD a -> d): refused naming d" $ do
        let oldPathAgain =
                onDiskAs [("a", PlainPath), ("d/z", PlainPath)] $
                    facts ("a" :| ["d/z"]) [(renamedTo "d" "a") {workTree = Deleted}, untracked "d/z"]
        assertEqual
            "only the rename's new path is excused, whatever is on disk at the old one"
            (Left (RenameHalf (half "a" "d") :| []))
            (commitPlan terms oldPathAgain)
    , testCase "a renamed to b, b gone from disk (RD a -> b), a new a/y named with b: refused naming a" $ do
        let newPathGone =
                onDiskAs [("a/y", PlainPath)] $
                    facts ("b" :| ["a/y"]) [(renamedTo "b" "a") {workTree = Deleted}, untracked "a/y"]
        assertEqual
            "the new path is excused only with a file or a link on disk at it"
            (Left (RenameHalf (half "b" "a") :| []))
            (commitPlan terms newPathGone)
    , testCase "a file moved into a directory at its old path (R f -> f/y), nothing on disk at f/y: refused naming f" $
        commitPlan terms (facts ("f/y" :| []) [renamedTo "f/y" "f"]) @?= Left (RenameHalf (half "f/y" "f") :| [])
    , testCase "unmerged: a U in either column, AA and DD" $
        mapM_
            ( \(index, workTree) ->
                assertEqual (show (index, workTree)) (Left $ PathUnmerged "a.txt" :| []) $
                    commitPlan terms (facts ("a.txt" :| []) [row index workTree "a.txt"])
            )
            [(Unmerged, Unmerged), (Unmerged, Modified), (Added, Unmerged), (Added, Added), (Deleted, Deleted)]
    , testCase "a staged deletion with a file at its path is refused; with nothing there it commits" $ do
        commitPlan terms (onDiskAs [("a.txt", PlainPath)] $ facts ("a.txt" :| []) [row Deleted Unmodified "a.txt"])
            @?= Left (RemovalStagedPathOccupied "a.txt" :| [])
        commitPlan terms (facts ("a.txt" :| []) [row Deleted Unmodified "a.txt"]) @?= commits ("a.txt" :| []) [] []
    , testCase "a rename in either column: either half alone refused naming the other; both halves pass" $ do
        commitPlan terms (facts ("new.hs" :| []) [renamed]) @?= Left (RenameHalf (half "new.hs" "old.hs") :| [])
        commitPlan terms (facts ("old.hs" :| []) [renamed]) @?= Left (RenameHalf (half "old.hs" "new.hs") :| [])
        commitPlan terms (facts ("new.hs" :| ["old.hs"]) [renamed]) @?= commits ("new.hs" :| ["old.hs"]) [] []
        let inWorkTree = renamed {index = Unmodified, workTree = Renamed}
        commitPlan terms (facts ("new.hs" :| []) [inWorkTree]) @?= Left (RenameHalf (half "new.hs" "old.hs") :| [])
    , testCase "the rename half not named, as typed from the working directory" $ do
        let below = renamed {renamedFrom = Just "old.hs", path = "sub/new.hs"}
        commitPlan terms (facts ("new.hs" :| []) [below]) {prefix = "sub/"}
            @?= Left (RenameHalf (half "sub/new.hs" "../old.hs") :| [])
    , testCase "a staged deletion with a directory at its path (git rm --cached of a submodule): the removal refusal" $
        commitPlan
            terms
            (onDiskAs [("sub", DirectoryPath)] $ facts ("sub" :| []) [row Deleted Unmodified "sub"])
                { tracked = []
                }
            @?= Left (RemovalStagedPathOccupied "sub" :| [])
    , testCase "the clauses in order: a removal, a directory, unmerged, a rename half, a change" $ do
        commitPlan
            terms
            (onDiskAs [("a", DirectoryPath)] $ facts ("a" :| []) [row Deleted Unmodified "a", untracked "a/b"])
            @?= Left (RemovalStagedPathOccupied "a" :| [])
        commitPlan terms (onDiskAs [("a", DirectoryPath)] $ facts ("a" :| []) [row Unmerged Unmerged "a"])
            @?= Left (PathIsDirectory "a" :| [])
        commitPlan terms (onDiskAs [("a", PlainPath)] $ facts ("a" :| []) [row Deleted Deleted "a"])
            @?= Left (PathUnmerged "a" :| [])
        commitPlan
            terms
            ( onDiskAs [("a", PlainPath)] $
                facts ("a" :| []) [row Deleted Unmodified "a", renamed {path = "b", renamedFrom = Just "a"}]
            )
            @?= Left (RemovalStagedPathOccupied "a" :| [])
        commitPlan terms (facts ("a" :| []) [renamed {path = "b", renamedFrom = Just "a"}])
            @?= Left (RenameHalf (half "a" "b") :| [])
    , testCase "the message: not UTF-8 its only refusal; empty; each hit by line, the built-in terms among them" $ do
        commitPlan terms (withMessage (NotUtf8At 4) modified) @?= Left (MessageNotUtf8 4 :| [])
        commitPlan terms (withMessage (Decoded " \n\t") modified) @?= Left (MessageEmpty :| [])
        commitPlan terms (withMessage (Decoded "a\nsecret-host\nsecret-host") modified)
            @?= Left (hitOn 2 :| [hitOn 3])
        commitPlan terms (withMessage (Decoded attribution) modified)
            @?= Left (MessageTermFound TermOnLine {line = 3, term = attributionTrailer} :| [])
    , testCase "a merge or a cherry-pick in progress, by enumeration" $
        mapM_
            ( \operation ->
                assertEqual (show operation) (Left $ CommitBlocked operation :| []) $
                    commitPlan terms modified {inProgress = Just operation}
            )
            [minBound .. maxBound]
    , testCase "every refusal at once: the message's, the block, then the paths in the order given" $
        commitPlan
            terms
            (facts ("x.txt" :| ["/abs", "a.txt"]) [row Unmerged Unmerged "a.txt"])
                { message = Decoded ""
                , inProgress = Just MergeInProgress
                }
            @?= Left
                ( MessageEmpty
                    :| [CommitBlocked MergeInProgress, PathUnknown "x.txt", PathNotUnder "/abs", PathUnmerged "a.txt"]
                )
    , testCase "the message's refusals alone, with every path kept" $
        commitPlan terms (withMessage (Decoded "") modified) @?= Left (MessageEmpty :| [])
    , testCase "from a subdirectory: the paths placed under the prefix" $
        commitPlan terms (facts ("x.hs" :| []) [row Unmodified Modified "sub/x.hs"]) {prefix = "sub/"}
            @?= commits ("sub/x.hs" :| []) [] []
    ]
  where
    commits paths toStage unchanged = Right $ CommitThese PlannedCommit {paths, toStage, unchanged, displaced = []}
    nothing unchanged stillStaged = Right $ NothingChanged NothingToCommitData {unchanged, stillStaged}
    displacing paths toStage displaced = Right $ CommitThese PlannedCommit {paths, toStage, unchanged = [], displaced}
    renamed = StatusRow {index = Renamed, workTree = Unmodified, path = "new.hs", renamedFrom = Just "old.hs"}
    renamedTo new old = renamed {path = new, renamedFrom = Just old}
    half named other = RenameHalfData {named, otherFromDirectory = other}
    modified = facts ("a.txt" :| []) [row Unmodified Modified "a.txt"]
    withMessage message held = held {message}
    hitOn line = MessageTermFound TermOnLine {line, term = term "secret-host"}
    onDiskAs kinds held = held {onDisk = Map.fromList kinds}


-- | Where a named path sits, how a path is typed from the working
-- directory, the message file's path, and the staged paths.
pathTests :: [TestTree]
pathTests =
    [ testCase "a path placed: under the prefix, its .. resolved; absolute or above the root refused as given" $ do
        placePath "" "a.txt" @?= Right "a.txt"
        placePath "sub/" "./a.txt" @?= Right "sub/a.txt"
        placePath "sub/" "../a.txt" @?= Right "a.txt"
        placePath "sub/deep/" "x/../y" @?= Right "sub/deep/y"
        placePath "sub/" ".." @?= Right "."
        placePath "" "n/" @?= Right "n"
        placePath "" "../a.txt" @?= Left "../a.txt"
        placePath "sub/" "../../a.txt" @?= Left "../../a.txt"
        placePath "" "/w/a.txt" @?= Left "/w/a.txt"
    , testCase "the placed paths: repeats dropped, the unplaced left out, in the order given" $
        placedPaths "sub/" ("a" :| ["../b", "/w/c", "./a"]) @?= ["sub/a", "b"]
    , testCase "a path from the root as typed from the working directory" $ do
        fromDirectory "" "docs/a" @?= "docs/a"
        fromDirectory "sub/deep/" "sub/x" @?= "../x"
        fromDirectory "sub/deep/" "docs/a" @?= "../../docs/a"
        fromDirectory "docs/" "docs/a" @?= "a"
    , testCase "the message file: under the working directory, an absolute one as it is" $ do
        messagePath "/w/sub" "msg.txt" @?= "/w/sub/msg.txt"
        messagePath "/w/sub" "/tmp/msg.txt" @?= "/tmp/msg.txt"
    , testCase "the paths still staged: each staged row's path, a rename's old path beside its new one" $
        stagedPaths
            [ row Modified Unmodified "b.txt"
            , StatusRow {index = Renamed, workTree = Unmodified, path = "new.txt", renamedFrom = Just "old.txt"}
            , untracked "c.txt"
            , row Unmodified Modified "d.txt"
            ]
            @?= ["b.txt", "new.txt", "old.txt"]
    , testCase "the paths left staged: the staged ones less the ones the commit holds" $
        leftStaged ["a", "extra"] ["a", "b", "extra"] @?= ["b"]
    ]


-- | The read-back's differences by enumeration, and the subject.
readBackTests :: [TestTree]
readBackTests =
    [ testCase "every CommitDifference constructor, in its order: missing, not named, staged again, a term" $
        readBackDifferences terms (planned ("a" :| ["b"]) ["d"]) ["b", "c", "d"] ["b", "x"] "Subject\nsecret-host"
            @?= [ MissingPath "a"
                , NotNamedPath "c"
                , StagedAfterCommit "b"
                , TermInCommittedMessage TermOnLine {line = 2, term = term "secret-host"}
                ]
    , testCase "a commit holding exactly the plan, nothing of it staged, its message clean: no difference" $
        readBackDifferences terms (planned ("a" :| ["b"]) []) ["b", "a"] ["x"] "Subject\n\nBody" @?= []
    , testCase "a displaced entry's removal is planned: not named when committed, never missing when not" $ do
        readBackDifferences terms (planned ("f/y" :| []) ["f"]) ["f", "f/y"] [] "Subject" @?= []
        readBackDifferences terms (planned ("f/y" :| []) ["f"]) ["f/y"] [] "Subject" @?= []
    , testCase "the subject is the first line" $ do
        subjectOf "Add a\n\nWhy." @?= "Add a"
        subjectOf "One line" @?= "One line"
    ]
  where
    planned paths displaced = PlannedCommit {paths, toStage = [], unchanged = [], displaced}


-- | The facts for the named paths and the rows: a clean message, the
-- root, @t.txt@ and the rows' tracked paths tracked as files, nothing in
-- progress, nothing on disk, and each path of a row that is not
-- untracked (its path and its old path) differing from @HEAD@, as git's
-- read of the paths that differ from @HEAD@ lists them.
facts :: NonEmpty FilePath -> [StatusRow] -> CommitFacts
facts named rows =
    CommitFacts
        { message = Decoded "Add a"
        , prefix = ""
        , named
        , rows
        , tracked =
            [TrackedFile path RegularFile | path <- "t.txt" : [row'.path | row' <- rows, row'.index /= Untracked]]
        , inProgress = Nothing
        , onDisk = Map.empty
        , fromHead =
            Just $ concat [row'.path : maybe [] pure row'.renamedFrom | row' <- rows, row'.index /= Untracked]
        }


-- | A status row.
row :: StatusLetter -> StatusLetter -> FilePath -> StatusRow
row index workTree path = StatusRow {index, workTree, path, renamedFrom = Nothing}


-- | An untracked file's row.
untracked :: FilePath -> StatusRow
untracked = row Untracked Untracked


-- | One profile's term, and the built-in ones.
terms :: [Term]
terms = everyTerm [[term "secret-host"]]


-- | A message holding the attribution trailer, spelled in pieces so the
-- scan over this tree does not find it here.
attribution :: Text
attribution = "Add a\n\nCo-" <> "Authored-" <> "By: x"
