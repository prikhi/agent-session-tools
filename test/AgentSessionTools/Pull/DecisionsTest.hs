{- | The pr commands' pure decisions, under the pr tree's name so the
suite may import the Internal modules (the fence admits a test named
under @AgentSessionTools.Pull@): the body decoded as UTF-8 and its
normalisation (the examples, and the property that normalising twice
changes nothing); every clause of the text checks; the wrap rule's nine
cases (the control among them); the read-back comparison by enumeration
of 'ReadBackField' (each field made to differ) and its order; the open
plan's clauses, one case each and one per clause order (the facts
satisfy a clause and the one after it, so a swap changes the answer);
the ready and body plans' clauses the same way.
-}
module AgentSessionTools.Pull.DecisionsTest
    ( tests
    ) where

import Data.List.NonEmpty (NonEmpty (..))
import Data.Text (Text)
import Hedgehog (Gen, forAll, property, (===))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))
import Test.Tasty.Hedgehog (testProperty)

import Data.ByteString qualified as BS
import Data.Text qualified as T
import Hedgehog.Gen qualified as Gen
import Hedgehog.Range qualified as Range

import AgentSessionTools.Build (branch, fullSha, login, pullFrom, summaryWith, term, title, utc)
import AgentSessionTools.Git (RemoteStanding (..))
import AgentSessionTools.GitHub.Pull (NewPull (..), PullHead (..), PullRequest (..), PullState (..))
import AgentSessionTools.GitHub.Types
    ( Branch
    , MergeableState (..)
    , NodeId
    , PullNumber (..)
    , Readiness (..)
    , Sha
    , Url (..)
    , parseNodeId
    )
import AgentSessionTools.Private (Hit (..), Term)
import AgentSessionTools.Pull.Internal.Prechecks
    ( BodyFacts (..)
    , BodyPlan (..)
    , BranchFacts (..)
    , OpenFacts (..)
    , bodyPlan
    , checkText
    , decodeBody
    , normalizeBody
    , openPlan
    , readyPlan
    )
import AgentSessionTools.Pull.Internal.ReadBack (Expected (..), differingFields)
import AgentSessionTools.Pull.Internal.Wrap (wrappedLines)
import AgentSessionTools.Pull.State (SavedBody (..))
import AgentSessionTools.Pull.Types
    ( BodyRefusal (..)
    , BranchNotPushedData (..)
    , OpenRefusal (..)
    , ReadBackField (..)
    , ReadyRefusal (..)
    , TextLocation (..)
    , TextRefusal (..)
    , TextRefusedData (..)
    , bodyLimit
    )


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Pull decisions"
        [ testGroup "the body" bodyTextTests
        , testGroup "the text checks" checkTextTests
        , testGroup "the wrap rule" wrapTests
        , testGroup "the read-back" readBackTests
        , testGroup "the open plan" openPlanTests
        , testGroup "the ready plan" readyPlanTests
        , testGroup "the body plan" bodyPlanTests
        ]


-- | 'decodeBody' and 'normalizeBody'.
bodyTextTests :: [TestTree]
bodyTextTests =
    [ testCase "UTF-8 decodes; an invalid byte and a sequence cut short at the end name the valid prefix's length" $ do
        decodeBody (BS.pack [0x63, 0x61, 0x66, 0xc3, 0xa9]) @?= Right "caf\x00e9"
        decodeBody (BS.pack [0x61, 0xff, 0x62]) @?= Left 1
        decodeBody (BS.pack [0x61, 0x62, 0xc3]) @?= Left 2
        decodeBody "" @?= Right ""
    , testCase "CRLF and a lone CR become LF, trailing spaces and tabs go, blank lines at both ends go" $ do
        normalizeBody "\r\nA line. \r\n\nB\t\n\n" @?= "A line.\n\nB"
        normalizeBody "one\rtwo" @?= "one\ntwo"
        normalizeBody "  kept\n" @?= "  kept"
        normalizeBody "\n\n" @?= ""
    , testProperty "normalising twice changes nothing" $ property $ do
        body <- forAll bodies
        normalizeBody (normalizeBody body) === normalizeBody body
    ]


-- | 'checkText', clause by clause and in order: the hits, then the size,
-- then the wrap, the title's checks the hits alone.
checkTextTests :: [TestTree]
checkTextTests =
    [ testCase "a title: every hit, in line then term order; neither the size nor the wrap applies to it" $ do
        checkText terms InTitle "secret-host and private-host"
            @?= map
                (inTitle . PrivateTermFound)
                [hitOn 1 twoTerms "secret-host", hitOn 1 twoTerms "private-host"]
        checkText terms InTitle (T.replicate (bodyLimit + 1) "x") @?= []
        checkText terms InTitle "a\nb" @?= []
    , testCase "a body: its hits with their lines, its size as sent against the limit, its wrapped lines; in order" $ do
        checkText terms InBody "clean\n" @?= []
        checkText terms InBody "a\n\nsecret-host\n"
            @?= [inBody $ PrivateTermFound $ hitOn 3 "secret-host" "secret-host"]
        checkText terms InBody (T.replicate (bodyLimit + 1) "x") @?= [inBody $ BodyTooLong $ bodyLimit + 1]
        checkText terms InBody (T.replicate bodyLimit "x") @?= []
        checkText terms InBody (T.replicate bodyLimit "x" <> "  \n") @?= []
        checkText terms InBody "one\ntwo" @?= [inBody $ WrappedParagraph $ 2 :| []]
        checkText terms InBody ("secret-host\nmore" <> T.replicate bodyLimit "x")
            @?= [ inBody $ PrivateTermFound $ hitOn 1 "secret-host" "secret-host"
                , inBody $ BodyTooLong $ bodyLimit + 16
                , inBody $ WrappedParagraph $ 2 :| []
                ]
    ]
  where
    inTitle refusal = TextRefusedData {location = InTitle, refusal}
    inBody refusal = TextRefusedData {location = InBody, refusal}
    hitOn line text spelling = Hit {line, text, term = term spelling}
    twoTerms = "secret-host and private-host"


-- | 'wrappedLines': the nine cases, the control among them.
wrapTests :: [TestTree]
wrapTests =
    [ testCase "a paragraph wrapped at a width: every line after the first" $
        wrappedLines "This change makes the loader\nread the file once and\nkeep it.\n" @?= [2, 3]
    , testCase "one line per paragraph, blank lines between (control)" $
        wrappedLines "This change makes the loader read the file once.\n\nIt keeps it.\n" @?= []
    , testCase "lists, quotes, headings, tables, rules and HTML start their own lines" $
        wrappedLines
            ( T.unlines
                [ "Changes:"
                , "- one"
                , "- two"
                , "* three"
                , "1. four"
                , "2) five"
                , "> quoted"
                , "> more quoted"
                , "## Heading"
                , "Text after a heading."
                , "| a | b |"
                , "|---|---|"
                , "---"
                , "<details>"
                , "<summary>x</summary>"
                ]
            )
            @?= []
    , testCase "a list item or a quote continued on a plain line is wrapped" $ do
        wrappedLines "- an item that goes\n  on to a second line\n" @?= [2]
        wrappedLines "> a quote that goes\non lazily\n" @?= [2]
    , testCase "fenced code is never checked, and the fence closes" $ do
        wrappedLines "Run:\n\n```sh\nmake\nmake test\n```\n\nThen it\nwraps.\n" @?= [9]
        wrappedLines "~~~\na\nb\n~~~\n" @?= []
    , testCase "lines indented four spaces or a tab are code" $
        wrappedLines "Code:\n\n    a\n    b\n\tc\n" @?= []
    , testCase "carriage returns do not hide a wrap" $
        wrappedLines "one\r\ntwo\r\n" @?= [2]
    , testCase "the numbers count from 1; a rule of stars or underscores, spaced, is a rule" $ do
        wrappedLines "a\nb" @?= [2]
        wrappedLines "* * *\nafter\n" @?= []
        wrappedLines "___\nafter\n" @?= []
    , testProperty "paragraphs of one line each pass; joining two lines of one flags exactly that line" $ property $ do
        paragraphs <- forAll $ Gen.list (Range.linear 1 6) sentence
        let body = T.intercalate "\n\n" paragraphs
        wrappedLines body === []
        index <- forAll $ Gen.int (Range.linear 0 (length paragraphs - 1))
        extra <- forAll sentence
        let broken =
                T.intercalate
                    "\n\n"
                    [ if at == index then paragraph <> "\n" <> extra else paragraph
                    | (at, paragraph) <- zip [0 ..] paragraphs
                    ]
        wrappedLines broken === [2 * index + 2]
    ]


-- | 'differingFields': every field by enumeration, each made to differ
-- alone; a field not planned is not compared; the order.
readBackTests :: [TestTree]
readBackTests =
    [ testCase "as planned: no field differs; a plan with nothing planned compares the state and the readiness" $ do
        differingFields planned readBack @?= []
        differingFields unplanned readBack @?= []
        differingFields unplanned (pullFrom 7 (branch "x") (fullSha "z") Draft "y" "w") @?= [ReadBackReadiness]
    , testCase "each field made to differ names that field alone, by enumeration" $ do
        let cases =
                [ (ReadBackState, closed)
                , (ReadBackHead, pullFrom 7 topic (fullSha "b") Ready "Add" "Body.")
                , (ReadBackBase, baseElsewhere)
                , (ReadBackTitle, pullFrom 7 topic headA Ready "Other" "Body.")
                , (ReadBackBody, pullFrom 7 topic headA Ready "Add" "Other.")
                , (ReadBackReadiness, pullFrom 7 topic headA Draft "Add" "Body.")
                ]
        map fst cases @?= [minBound .. maxBound]
        mapM_ (\(field, pull) -> assertEqual (show field) [field] $ differingFields planned pull) cases
    , testCase "the body is compared normalised on both sides; the title exactly" $ do
        differingFields planned (pullFrom 7 topic headA Ready "Add" "Body. \r\n\n") @?= []
        differingFields (plannedWith $ Just "Body.\r\n") readBack @?= []
        differingFields planned (pullFrom 7 topic headA Ready "Add " "Body.") @?= [ReadBackTitle]
    , testCase "several differing fields are listed in the sum's order: the state first, the readiness last" $ do
        differingFields planned (pullFrom 7 topic (fullSha "b") Draft "Other" "Body.")
            @?= [ReadBackHead, ReadBackTitle, ReadBackReadiness]
        differingFields planned (pullAs Closed $ branch "release") @?= [ReadBackState, ReadBackBase]
    ]
  where
    readBack = pullFrom 7 topic headA Ready "Add" "Body."
    planned = plannedWith $ Just "Body."
    plannedWith body =
        Expected
            { head = Just PullHead {branch = topic, sha = headA}
            , base = Just $ branch "main"
            , title = Just "Add"
            , body
            , readiness = Ready
            }
    unplanned = Expected {head = Nothing, base = Nothing, title = Nothing, body = Nothing, readiness = Ready}
    closed = pullAs Closed $ branch "main"
    baseElsewhere = pullAs Open $ branch "release"
    -- The read-back as planned but for its state and base, built whole.
    pullAs state base =
        PullRequest
            { number = PullNumber 7
            , state
            , head = PullHead {branch = topic, sha = headA}
            , base
            , title = "Add"
            , body = "Body."
            , readiness = Ready
            , mergeable = MergeableUnknown
            , author = login "example-user"
            , url = Url "https://github.test/example-org/example-repo/pull/7"
            }


-- | 'openPlan': one case per refusal, the plan when nothing refuses, and
-- one case per clause order.
openPlanTests :: [TestTree]
openPlanTests =
    [ testCase "nothing refused: the pull request from the branch into the base, the body normalised, as asked" $
        openPlan terms (facts "Add" (Right "Body. \n") (Just pushed))
            @?= Right
                NewPull {head = topic, base = branch "main", title = title "Add", body = "Body.", readiness = Draft}
    , testCase "each refusal alone, by constructor: the title's text, the body's, no branch, not pushed, open" $ do
        openPlan terms (facts "secret-host" (Right "Body.") (Just pushed))
            @?= Left (inTitle (PrivateTermFound Hit {line = 1, text = "secret-host", term = term "secret-host"}) :| [])
        openPlan terms (facts "Add" (Left 3) (Just pushed)) @?= Left (inBody (NotUtf8 3) :| [])
        openPlan terms (facts "Add" (Right "Body.") Nothing) @?= Left (NoCurrentBranch headA :| [])
        openPlan terms (facts "Add" (Right "Body.") (Just pushed {standing = NotPushed}))
            @?= Left (notPushed Nothing :| [])
        openPlan terms (facts "Add" (Right "Body.") (Just pushed {standing = PushedElsewhere headB}))
            @?= Left (notPushed (Just headB) :| [])
        openPlan terms (facts "Add" (Right "Body.") (Just pushed {openFrom = [open6]}))
            @?= Left (PullAlreadyOpen (PullNumber 6) :| [])
    , testCase "the order: the title's refusals, then the body's, then the branch's, not pushed before open" $ do
        let unpushedOpen = pushed {standing = NotPushed, openFrom = [open6]}
            every = openPlan terms (facts "secret-host" (Right "a\nb") (Just unpushedOpen))
        fmap (map constructorWord . toList') (either Right Left every)
            @?= Right ["TextRefused InTitle", "TextRefused InBody", "BranchNotPushed", "PullAlreadyOpen"]
    , testCase "a detached HEAD lists nothing else of the branch: its one refusal beside the text's" $
        openPlan terms (facts "Add" (Left 0) Nothing) @?= Left (inBody (NotUtf8 0) :| [NoCurrentBranch headA])
    , testCase "an open pull request from the branch names the first alone, with the branch pushed at HEAD" $
        openPlan terms (facts "Add" (Right "Body.") (Just pushed {openFrom = [open6, open7]}))
            @?= Left (PullAlreadyOpen (PullNumber 6) :| [])
    ]
  where
    facts heading file branchFacts =
        OpenFacts
            { title = title heading
            , file
            , base = branch "main"
            , readiness = Draft
            , headSha = headA
            , branch = branchFacts
            }
    pushed = BranchFacts {name = topic, standing = PushedAtCommit, openFrom = []}
    notPushed remoteHead = BranchNotPushed BranchNotPushedData {branch = topic, localHead = headA, remoteHead}
    inTitle refusal = TextRefused TextRefusedData {location = InTitle, refusal}
    inBody refusal = TextRefused TextRefusedData {location = InBody, refusal}
    open6 = pullFrom 6 topic headA Ready "Other" "Other."
    open7 = pullFrom 7 topic headA Ready "Third" "Third."
    toList' (first' :| rest) = first' : rest
    constructorWord = \case
        TextRefused refused -> "TextRefused " <> show refused.location
        NoCurrentBranch _ -> "NoCurrentBranch"
        BranchNotPushed _ -> "BranchNotPushed"
        PullAlreadyOpen _ -> "PullAlreadyOpen"


-- | 'readyPlan': the node id, and each refusal in order.
readyPlanTests :: [TestTree]
readyPlanTests =
    [ testCase "a draft of ours among the listing: its node id" $
        readyPlan
            (PullNumber 7)
            [summaryWith 6 "example-user" Open Ready (utc 9 0), summaryWith 7 "example-user" Open Draft (utc 9 0)]
            @?= Right (nodeIdOf "NODE_7")
    , testCase "not among the listing: NotOurs; listed and ready: NotADraft; an empty listing is NotOurs" $ do
        readyPlan (PullNumber 7) [summaryWith 6 "example-user" Open Draft (utc 9 0)] @?= Left NotOurs
        readyPlan (PullNumber 7) [summaryWith 7 "example-user" Open Ready (utc 9 0)] @?= Left NotADraft
        readyPlan (PullNumber 7) [] @?= Left NotOurs
    ]
  where
    nodeIdOf :: Text -> NodeId
    nodeIdOf = either (error . T.unpack) id . parseNodeId


-- | 'bodyPlan': keep or post, and each refusal in order.
bodyPlanTests :: [TestTree]
bodyPlanTests =
    [ testCase "the file's body is GitHub's once both are normalised: keep; else post the normalised text" $ do
        bodyPlan terms (facts (Right "Old. \r\n") (Just $ SavedBody "Old.\n")) @?= Right KeepBody
        bodyPlan terms (facts (Right "New.\n") (Just $ SavedBody "Old.\n")) @?= Right (PostBody "New.")
    , testCase "each refusal alone: the file's text, never read, moved; the order: the text's before the state's" $ do
        bodyPlan terms (facts (Right "secret-host") (Just $ SavedBody "Old.\n"))
            @?= Left (BodyTextRefused (PrivateTermFound hitAlone) :| [])
        bodyPlan terms (facts (Left 1) (Just $ SavedBody "Old.\n")) @?= Left (BodyTextRefused (NotUtf8 1) :| [])
        bodyPlan terms (facts (Right "New.") Nothing) @?= Left (BodyNeverRead :| [])
        bodyPlan terms (facts (Right "New.") (Just $ SavedBody "Older.")) @?= Left (BodyMovedSinceRead :| [])
        bodyPlan terms (facts (Right "secret-host") Nothing)
            @?= Left (BodyTextRefused (PrivateTermFound hitAlone) :| [BodyNeverRead])
    , testCase "the saved body is compared with GitHub's verbatim: a line end's difference is a move" $
        bodyPlan terms (facts (Right "New.") (Just $ SavedBody "Old.\r\n")) @?= Left (BodyMovedSinceRead :| [])
    ]
  where
    facts file saved = BodyFacts {file, saved, current = pullFrom 7 topic headA Ready "Add" "Old.\n"}
    hitAlone = Hit {line = 1, text = "secret-host", term = term "secret-host"}


-- | The terms the checks run with: two private ones, and the held ones
-- through the plans' callers.
terms :: [Term]
terms = [term "secret-host", term "private-host"]


-- | The branch the facts name.
topic :: Branch
topic = branch "topic"


-- | The commit HEAD is at, and another.
headA, headB :: Sha
headA = fullSha "a"
headB = fullSha "b"


-- | Generated bodies: lines of letters, spaces, tabs and the three line
-- ends, with blank lines at either end.
bodies :: Gen Text
bodies = T.concat <$> Gen.list (Range.linear 0 12) piece
  where
    piece = Gen.element ["a", "b c", " ", "\t", "\n", "\r\n", "\r", "\n\n"]


-- | Plain prose: words of letters, no Markdown at the start.
sentence :: Gen Text
sentence = T.unwords <$> Gen.list (Range.linear 1 8) (Gen.text (Range.linear 1 8) Gen.alpha)
