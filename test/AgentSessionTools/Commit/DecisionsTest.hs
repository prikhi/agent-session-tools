{- | The pure decisions of @commit@ ("AgentSessionTools.Commit.Internal.Plan",
inside the fence, so this module sits under @Commit.@): the plan clause
by clause and in order, a path placed under the root, the message
file's path, the still-staged rule by enumeration of 'StatusLetter',
the read-back's differences by enumeration of 'CommitDifference', and
the subject.
-}
module AgentSessionTools.Commit.DecisionsTest
    ( tests
    ) where

import Data.List.NonEmpty (NonEmpty (..))
import Data.Text (Text)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import AgentSessionTools.Build (term)
import AgentSessionTools.Commit.Internal.Plan
    ( CommitFacts (..)
    , CommitPlan (..)
    , PlannedCommit (..)
    , commitPlan
    , isStagedLetter
    , messagePath
    , placePath
    , readBackDifferences
    , stagedPaths
    , subjectOf
    )
import AgentSessionTools.Commit.Types
    ( CommitDifference (..)
    , CommitRefusal (..)
    , RenameHalfData (..)
    , TermOnLine (..)
    )
import AgentSessionTools.Git (InProgress (..), StatusLetter (..), StatusRow (..))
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
        commitPlan terms (facts ("t.txt" :| []) []) @?= Right (NothingChanged ("t.txt" :| []))
        commitPlan terms (facts ("a.txt" :| ["t.txt"]) [row Unmodified Modified "a.txt"])
            @?= commits ("a.txt" :| []) [] ["t.txt"]
    , testCase "an untracked path with no row is unknown" $
        commitPlan terms (facts ("x.txt" :| []) []) @?= Left (PathUnknown "x.txt" :| [])
    , testCase "a path named twice, or by two spellings, is kept once" $
        commitPlan terms (facts ("a.txt" :| ["./a.txt", "a.txt"]) [row Unmodified Modified "a.txt"])
            @?= commits ("a.txt" :| []) [] []
    , testCase "unmerged: a U in either column, AA and DD" $
        mapM_
            ( \(index, workTree) ->
                assertEqual (show (index, workTree)) (Left $ PathUnmerged "a.txt" :| []) $
                    commitPlan terms (facts ("a.txt" :| []) [row index workTree "a.txt"])
            )
            [(Unmerged, Unmerged), (Unmerged, Modified), (Added, Unmerged), (Added, Added), (Deleted, Deleted)]
    , testCase "a staged deletion with an untracked file of the name; either row alone passes" $ do
        commitPlan terms (facts ("a.txt" :| []) [row Deleted Unmodified "a.txt", untracked "a.txt"])
            @?= Left (RemovalStagedFileOnDisk "a.txt" :| [])
        commitPlan terms (facts ("a.txt" :| []) [row Deleted Unmodified "a.txt"]) @?= commits ("a.txt" :| []) [] []
    , testCase "a staged rename: either half alone refused naming the other; both halves pass" $ do
        commitPlan terms (facts ("new.hs" :| []) [renamed]) @?= Left (RenameHalf (half "new.hs" "old.hs") :| [])
        commitPlan terms (facts ("old.hs" :| []) [renamed]) @?= Left (RenameHalf (half "old.hs" "new.hs") :| [])
        commitPlan terms (facts ("new.hs" :| ["old.hs"]) [renamed]) @?= commits ("new.hs" :| ["old.hs"]) [] []
    , testCase "a copy is no rename: the copy alone commits" $
        commitPlan terms (facts ("copy.hs" :| []) [renamed {index = Copied, path = "copy.hs"}])
            @?= commits ("copy.hs" :| []) [] []
    , testCase "the clauses in order: unmerged, then a removal, then a rename half, then a change" $ do
        commitPlan terms (facts ("a" :| []) [row Unmerged Unmerged "a", row Deleted Unmodified "a", untracked "a"])
            @?= Left (PathUnmerged "a" :| [])
        commitPlan
            terms
            ( facts
                ("a" :| [])
                [row Deleted Unmodified "a", untracked "a", renamed {path = "b", renamedFrom = Just "a"}]
            )
            @?= Left (RemovalStagedFileOnDisk "a" :| [])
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
    , testCase "from a subdirectory: the paths placed under the prefix" $
        commitPlan terms (facts ("x.hs" :| []) [row Unmodified Modified "sub/x.hs"]) {prefix = "sub/"}
            @?= commits ("sub/x.hs" :| []) [] []
    ]
  where
    commits paths toStage unchanged = Right $ CommitThese PlannedCommit {paths, toStage, unchanged}
    renamed = StatusRow {index = Renamed, workTree = Unmodified, path = "new.hs", renamedFrom = Just "old.hs"}
    half named other = RenameHalfData {named, other}
    modified = facts ("a.txt" :| []) [row Unmodified Modified "a.txt"]
    withMessage message held = held {message}
    hitOn line = MessageTermFound TermOnLine {line, term = term "secret-host"}


pathTests :: [TestTree]
pathTests =
    [ testCase "a path placed: under the prefix, normalised; absolute or with .. refused as given" $ do
        placePath "" "a.txt" @?= Right "a.txt"
        placePath "sub/" "./a.txt" @?= Right "sub/a.txt"
        placePath "sub/deep/" "x/../y" @?= Left "x/../y"
        placePath "" "../a.txt" @?= Left "../a.txt"
        placePath "" "/w/a.txt" @?= Left "/w/a.txt"
    , testCase "the message file: under the working directory, an absolute one as it is" $ do
        messagePath "/w/sub" "msg.txt" @?= "/w/sub/msg.txt"
        messagePath "/w/sub" "/tmp/msg.txt" @?= "/tmp/msg.txt"
    , testCase "the still-staged rule by enumeration of StatusLetter: every index letter but a space, ? and !" $
        mapM_
            ( \letter ->
                assertEqual (show letter) (letter `notElem` [Unmodified, Untracked, Ignored]) $ isStagedLetter letter
            )
            [minBound .. maxBound]
    , testCase "the paths still staged: each staged row's path, a rename's old path beside its new one" $
        stagedPaths
            [ row Modified Unmodified "b.txt"
            , StatusRow {index = Renamed, workTree = Unmodified, path = "new.txt", renamedFrom = Just "old.txt"}
            , untracked "c.txt"
            , row Unmodified Modified "d.txt"
            ]
            @?= ["b.txt", "new.txt", "old.txt"]
    ]


readBackTests :: [TestTree]
readBackTests =
    [ testCase "every CommitDifference constructor, in its order: missing, not named, a term" $
        readBackDifferences terms ("a" :| ["b"]) ["b", "c"] "Subject\nsecret-host"
            @?= [ MissingPath "a"
                , NotNamedPath "c"
                , TermInCommittedMessage TermOnLine {line = 2, term = term "secret-host"}
                ]
    , testCase "a commit holding exactly the plan, its message clean: no difference" $
        readBackDifferences terms ("a" :| ["b"]) ["b", "a"] "Subject\n\nBody" @?= []
    , testCase "the subject is the first line" $ do
        subjectOf "Add a\n\nWhy." @?= "Add a"
        subjectOf "One line" @?= "One line"
    ]


-- | The facts for the named paths and the rows: a clean message, the
-- root, @t.txt@ and the rows' tracked paths tracked, nothing in
-- progress.
facts :: NonEmpty FilePath -> [StatusRow] -> CommitFacts
facts named rows =
    CommitFacts
        { message = Decoded "Add a"
        , prefix = ""
        , named
        , rows
        , tracked = "t.txt" : [row'.path | row' <- rows, row'.index /= Untracked]
        , inProgress = Nothing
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
