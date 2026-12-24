{- | The pr commands' pure decisions, under the pr tree's name so the
suite may import the Internal modules (the fence admits a test named
under @AgentSessionTools.Pull@): the body decoded as UTF-8 and its
normalization (the examples, and the property that normalizing twice
changes nothing); every clause of the text checks; the wrap rule's
cases, the control among them (the control: the case that passes, so
the rule fires on the fault alone); the read-back comparison by
enumeration of 'ReadBackField' (each field made to differ) and its
order; the open plan's clauses, one case each and one per clause order
(the facts satisfy a clause and the one after it, so a swap changes the
answer); the ready and body plans' clauses the same way.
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

import AgentSessionTools.Build (branch, fullSha, login, pullFrom, scratchPattern, summaryWith, term, title, utc)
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
    , BranchAdds (..)
    , BranchFacts (..)
    , DecodedBody (..)
    , OpenFacts (..)
    , OpenFromHead (..)
    , bodyPlan
    , checkText
    , decodeBody
    , normalizeBody
    , openPlan
    , readyPlan
    )
import AgentSessionTools.Pull.Internal.ReadBack (Expected (..), differingFields)
import AgentSessionTools.Pull.Internal.Wrap (continuationLines)
import AgentSessionTools.Pull.State (SavedBody (..))
import AgentSessionTools.Pull.Types
    ( BodyRefusal (..)
    , BranchNotPushedData (..)
    , OpenRefusal (..)
    , PullAlreadyOpenData (..)
    , ReadBackField (..)
    , ReadyRefusal (..)
    , SavedBodyStanding (..)
    , TextLocation (..)
    , TextRefusal (..)
    , TextRefusedData (..)
    , bodyLimit
    )
import AgentSessionTools.ScratchFiles (ScratchFile (..))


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
        decodeBody (BS.pack [0x63, 0x61, 0x66, 0xc3, 0xa9]) @?= Decoded "caf\x00e9"
        decodeBody (BS.pack [0x61, 0xff, 0x62]) @?= NotUtf8At 1
        decodeBody (BS.pack [0x61, 0x62, 0xc3]) @?= NotUtf8At 2
        decodeBody "" @?= Decoded ""
    , testCase "CRLF and a lone CR become LF, trailing spaces and tabs go, blank lines at both ends go" $ do
        normalizeBody "\r\nA line. \r\n\nB\t\n\n" @?= "A line.\n\nB"
        normalizeBody "one\rtwo" @?= "one\ntwo"
        normalizeBody "  kept\n" @?= "  kept"
        normalizeBody "\n\n" @?= ""
    , testProperty "normalizing twice changes nothing" $ property $ do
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
    , testCase "the hits and the wrap are found on the file's lines: leading blank lines count, though not sent" $ do
        checkText terms InBody "\n\nsecret-host\n" @?= [inBody $ PrivateTermFound $ hitOn 3 "secret-host" "secret-host"]
        checkText terms InBody "\n\none\ntwo" @?= [inBody $ WrappedParagraph $ 4 :| []]
    , testCase "the limit is 65536 characters" $
        bodyLimit @?= 65536
    ]
  where
    inTitle refusal = TextRefusedData {location = InTitle, refusal}
    inBody refusal = TextRefusedData {location = InBody, refusal}
    hitOn line text spelling = Hit {line, text, term = term spelling}
    twoTerms = "secret-host and private-host"


-- | 'continuationLines': the cases, the control among them.
wrapTests :: [TestTree]
wrapTests =
    [ testCase "a paragraph wrapped at a width: every line after the first" $
        continuationLines "This change makes the loader\nread the file once and\nkeep it.\n" @?= [2, 3]
    , testCase "one line per paragraph, blank lines between (control)" $
        continuationLines "This change makes the loader read the file once.\n\nIt keeps it.\n" @?= []
    , testCase "lists, quotes, headings, tables, rules and HTML start their own lines" $
        continuationLines
            ( T.unlines
                [ "Changes:"
                , "- one"
                , "- two"
                , "* three"
                , "+ four"
                , "+ five"
                , "1. six"
                , "2) seven"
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
        continuationLines "- an item that goes\n  on to a second line\n" @?= [2]
        continuationLines "> a quote that goes\non lazily\n" @?= [2]
    , testCase "fenced code is never checked, and the fence closes" $ do
        continuationLines "Run:\n\n```sh\nmake\nmake test\n```\n\nThen it\nwraps.\n" @?= [9]
        continuationLines "~~~\na\nb\n~~~\n" @?= []
    , testCase "a fence closes only at a fence of its own character at least as wide with no info string" $ do
        -- A four-backtick block holds a three-backtick line: the prose after it is still fenced.
        continuationLines "````\n```\nstill\nfenced\n````\n" @?= []
        -- A tilde fence is not closed by a backtick fence, nor a fence by a tagged line.
        continuationLines "~~~\n```\nstill\nfenced\n~~~\n" @?= []
        continuationLines "```\n```sh\nstill\nfenced\n```\n" @?= []
        -- A wider closing fence closes.
        continuationLines "```\ncode\n`````\n\nThen it\nwraps.\n" @?= [6]
    , testCase "lines indented four spaces or a tab are code; three spaces are not" $ do
        continuationLines "Code:\n\n    a\n    b\n\tc\n" @?= []
        -- A tab right after a prose line is code too (a tab stop of four, the GFM spec's Tabs section).
        continuationLines "Text:\n\tcode\n" @?= []
        continuationLines "Text:\n   not code\n" @?= [2]
        -- One to three spaces then a tab reach the same tab stop (the Tabs section's example "  ->foo->baz->->bim"
        -- renders as an indented code block, the arrows its tabs).
        continuationLines "Text:\n \tcode\n" @?= []
        continuationLines "Text:\n   \tcode\n" @?= []
    , -- A marker then a tab is a list item (the Tabs section's example 7: "-" then two tabs then
      -- "foo" renders as a list item holding code), and a marker alone is an empty item (List
      -- items, examples 259 and 261, each inside a list; an empty item cannot interrupt a
      -- paragraph, example 263, so none follows a prose line here).
      testCase "a - item: the marker then a tab, and - alone, an empty item" $ do
        continuationLines "Intro.\n-\tfoo\n" @?= []
        continuationLines "- one\n-\n- three\n" @?= []
    , testCase "a * item: the marker then a tab, and * alone, an empty item" $ do
        continuationLines "Intro.\n*\tfoo\n" @?= []
        continuationLines "* one\n*\n* three\n" @?= []
    , testCase "a + item: the marker then a tab, and + alone, an empty item" $ do
        continuationLines "Intro.\n+\tfoo\n" @?= []
        continuationLines "+ one\n+\n+ three\n" @?= []
    , testCase "a 1. item: the marker then a tab, and 2. alone, an empty item" $ do
        continuationLines "Intro.\n1.\tfoo\n" @?= []
        continuationLines "1. one\n2.\n3. three\n" @?= []
    , testCase "a 1) item: the marker then a tab, and 2) alone, an empty item" $ do
        continuationLines "Intro.\n1)\tfoo\n" @?= []
        continuationLines "1) one\n2)\n3) three\n" @?= []
    , testCase "carriage returns do not hide a wrap: CRLF line ends, and a lone CR, which is a line end as sent" $ do
        continuationLines "one\r\ntwo\r\n" @?= [2]
        -- A lone CR is a line end to normalizeBody, so the body posts as two lines: the wrap is refused here too.
        continuationLines "one\rtwo" @?= [2]
        continuationLines "one\r\rtwo" @?= []
    , testCase "the numbers count from 1; a rule of stars or underscores, spaced, is a rule" $ do
        continuationLines "a\nb" @?= [2]
        continuationLines "* * *\nafter\n" @?= []
        continuationLines "___\nafter\n" @?= []
    , testProperty "paragraphs of one line each pass; joining two lines of one flags exactly that line" $ property $ do
        paragraphs <- forAll $ Gen.list (Range.linear 1 6) sentence
        let body = T.intercalate "\n\n" paragraphs
        continuationLines body === []
        index <- forAll $ Gen.int (Range.linear 0 (length paragraphs - 1))
        extra <- forAll sentence
        let broken =
                T.intercalate
                    "\n\n"
                    [ if at == index then paragraph <> "\n" <> extra else paragraph
                    | (at, paragraph) <- zip [0 ..] paragraphs
                    ]
        continuationLines broken === [2 * index + 2]
    ]


-- | 'differingFields': every field by enumeration, each made to differ
-- alone; a field not planned is not compared; the order.
readBackTests :: [TestTree]
readBackTests =
    [ testCase "as planned: no field differs; a plan with nothing planned compares the state and the readiness" $ do
        differing planned readBack @?= []
        differing unplanned readBack @?= []
        differing unplanned (pullFrom 7 (branch "x") (fullSha "z") Draft "y" "w") @?= [ReadBackReadiness]
    , testCase "each field made to differ names that field alone, by enumeration; a merged read-back is the state" $ do
        let cases =
                [ (ReadBackState, closed)
                , (ReadBackHead, pullFrom 7 topic (fullSha "b") Ready "Add" "Body.")
                , (ReadBackBase, baseElsewhere)
                , (ReadBackTitle, pullFrom 7 topic headA Ready "Other" "Body.")
                , (ReadBackBody, pullFrom 7 topic headA Ready "Add" "Other.")
                , (ReadBackReadiness, pullFrom 7 topic headA Draft "Add" "Body.")
                ]
        map fst cases @?= [minBound .. maxBound]
        mapM_ (\(field, pull) -> assertEqual (show field) [field] $ differing planned pull) cases
        -- Every state but the planned one differs: one row per PullState constructor.
        mapM_
            ( \state ->
                assertEqual (show state) [ReadBackState | state /= Open] $
                    differing planned $
                        pullAs state $
                            branch "main"
            )
            [minBound .. maxBound]
        -- A body planned closed reads back closed as planned.
        differing (plannedAs Closed (Just "Body.")) closed @?= []
    , testCase "the body is compared normalized on both sides; the title exactly" $ do
        differing planned (pullFrom 7 topic headA Ready "Add" "Body. \r\n\n") @?= []
        differing (plannedWith $ Just "Body.\r\n") readBack @?= []
        differing planned (pullFrom 7 topic headA Ready "Add " "Body.") @?= [ReadBackTitle]
    , testCase "the write's own reply still a draft is the readiness differing, once, whatever was read back" $ do
        differingFields planned (Just Draft) readBack @?= [ReadBackReadiness]
        differingFields planned (Just Draft) (pullFrom 7 topic headA Draft "Add" "Body.") @?= [ReadBackReadiness]
        differingFields planned (Just Ready) readBack @?= []
    , testCase "several differing fields are listed in the sum's order: the state first, the readiness last" $ do
        differing planned (pullFrom 7 topic (fullSha "b") Draft "Other" "Body.")
            @?= [ReadBackHead, ReadBackTitle, ReadBackReadiness]
        differing planned (pullAs Closed $ branch "release") @?= [ReadBackState, ReadBackBase]
        -- Every field at once lists the sum whole, in its order.
        let everything =
                PullRequest
                    { number = PullNumber 7
                    , state = Merged
                    , head = PullHead {branch = branch "other", sha = fullSha "b"}
                    , base = branch "release"
                    , title = "Other"
                    , body = "Other."
                    , readiness = Draft
                    , mergeable = MergeableUnknown
                    , author = login "example-user"
                    , url = Url "https://github.test/example-org/example-repo/pull/7"
                    }
        differing planned everything @?= [minBound .. maxBound]
    ]
  where
    readBack = pullFrom 7 topic headA Ready "Add" "Body."
    planned = plannedWith $ Just "Body."
    plannedWith = plannedAs Open
    -- The plan at the state, with the body given, the rest as the
    -- read-back holds them.
    plannedAs state body =
        Expected
            { state
            , head = Just PullHead {branch = topic, sha = headA}
            , base = Just $ branch "main"
            , title = Just "Add"
            , body
            , readiness = Ready
            }
    unplanned =
        Expected
            { state = Open
            , head = Nothing
            , base = Nothing
            , title = Nothing
            , body = Nothing
            , readiness = Ready
            }
    -- The comparison for a write whose own reply is not compared (the REST writes).
    differing expected = differingFields expected Nothing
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
    [ testCase "nothing refused: the pull request from the branch into the base, the body normalized, as asked" $
        openPlan terms [] (facts "Add" (Decoded "Body. \n") (Just pushed))
            @?= Right
                NewPull {head = topic, base = branch "main", title = title "Add", body = "Body.", readiness = Draft}
    , testCase "each refusal alone, by constructor: the title's text, the body's, no branch, not pushed, open" $ do
        openPlan terms [] (facts "secret-host" (Decoded "Body.") (Just pushed))
            @?= Left (inTitle (PrivateTermFound Hit {line = 1, text = "secret-host", term = term "secret-host"}) :| [])
        openPlan terms [] (facts "Add" (NotUtf8At 3) (Just pushed)) @?= Left (inBody (NotUtf8 3) :| [])
        openPlan terms [] (facts "Add" (Decoded "Body.") Nothing) @?= Left (HeadDetached headA :| [])
        openPlan terms [] (facts "Add" (Decoded "Body.") (Just pushed {standing = NotPushed}))
            @?= Left (notPushed Nothing :| [])
        openPlan terms [] (facts "Add" (Decoded "Body.") (Just pushed {standing = PushedElsewhere headB}))
            @?= Left (notPushed (Just headB) :| [])
        openPlan terms [] (facts "Add" (Decoded "Body.") (Just pushed {openFrom = [open6 Nothing]}))
            @?= Left (alreadyOpen6 NoBodySaved :| [])
        -- A body of the open one saved here: the refusal says so.
        openPlan terms [] (facts "Add" (Decoded "Body.") (Just pushed {openFrom = [open6 $ Just $ SavedBody "Other."]}))
            @?= Left (alreadyOpen6 BodySaved :| [])
    , testCase "the order: the title's refusals, then the body's, then the branch's, not pushed before open" $ do
        let unpushedOpen = pushed {standing = NotPushed, openFrom = [open6 Nothing]}
            every = openPlan terms [] (facts "secret-host" (Decoded "a\nb") (Just unpushedOpen))
        fmap (map constructorWord . toList') (either Right Left every)
            @?= Right ["OpenTextRefused InTitle", "OpenTextRefused InBody", "BranchNotPushed", "PullAlreadyOpen"]
    , testCase "a detached HEAD lists nothing else of the branch: its one refusal beside the text's" $
        openPlan terms [] (facts "Add" (NotUtf8At 0) Nothing) @?= Left (inBody (NotUtf8 0) :| [HeadDetached headA])
    , testCase "every open pull request from the branch is refused, one line each, with the branch pushed at HEAD" $
        openPlan terms [] (facts "Add" (Decoded "Body.") (Just pushed {openFrom = [open6 Nothing, open7]}))
            @?= Left (alreadyOpen6 NoBodySaved :| [alreadyOpen7])
    , testCase "an added file whose name a scratch pattern matches is refused, with its path and pattern" $ do
        let adding = adds ["src/a.hs", "msg2.txt"]
            opened = openPlan terms [] (facts "Add" (Decoded "Body.") (Just pushed))
        openPlan terms scratch adding @?= Left (scratchAdded "msg2.txt" "msg*.txt" :| [])
        -- The controls: the same added files with no pattern; then patterns over added files none of them matches.
        assertEqual "the same added files with no pattern open" opened (openPlan terms [] adding)
        assertEqual "patterns no added file matches open" opened (openPlan terms scratch $ adds ["src/a.hs"])
    , testCase "every scratch file is refused, in the added files' order, each by the first pattern it matches" $ do
        let adding = adds ["x.patch", "docs/msg.txt", "a.hs"]
        openPlan terms (scratch <> [scratchPattern "*.txt"]) adding
            @?= Left (scratchAdded "x.patch" "*.patch" :| [scratchAdded "docs/msg.txt" "msg*.txt"])
    , testCase "the order: the scratch files come last, after the branch's refusals and the open one's" $ do
        let refusedAll =
                (facts "secret-host" (Decoded "Body.") (Just pushed {standing = NotPushed, openFrom = [open6 Nothing]}))
                    { branchAdds = AddedSince ["msg.txt"]
                    }
        fmap (map constructorWord . toList') (either Right Left $ openPlan terms scratch refusedAll)
            @?= Right ["OpenTextRefused InTitle", "BranchNotPushed", "PullAlreadyOpen", "ScratchFileAdded"]
    , testCase "no merge base with origin/<base>: the one NoMergeBase refusal, naming the base, no scratch refusal" $
        openPlan terms scratch noMergeBase @?= Left (NoMergeBase mainBranch :| [])
    , testCase "the no-merge-base refusal names the open's base (main), not the current branch (topic)" $
        assertEqual "the refusal's base is the facts' base" (Left $ NoMergeBase mainBranch :| []) $
            openPlan terms scratch noMergeBase
    , testCase "with no scratch pattern no refusal comes of what the branch adds, a missing merge base included" $
        assertEqual
            "no pattern: the plan opens whatever the branch adds holds"
            (openPlan terms [] (facts "Add" (Decoded "Body.") (Just pushed)))
            (openPlan terms [] noMergeBase)
    , testCase "the order: no merge base comes last too, after the branch's refusals and the open one's" $ do
        let refusedAll =
                (facts "secret-host" (Decoded "Body.") (Just pushed {standing = NotPushed, openFrom = [open6 Nothing]}))
                    { branchAdds = NoMergeBaseFound
                    }
        fmap (map constructorWord . toList') (either Right Left $ openPlan terms scratch refusedAll)
            @?= Right ["OpenTextRefused InTitle", "BranchNotPushed", "PullAlreadyOpen", "NoMergeBase"]
    ]
  where
    adds files = (facts "Add" (Decoded "Body.") (Just pushed)) {branchAdds = AddedSince files}
    mainBranch = branch "main"
    -- The facts of an open from topic into main with no merge base with origin/main.
    noMergeBase = (facts "Add" (Decoded "Body.") (Just pushed)) {branchAdds = NoMergeBaseFound}
    scratch = [scratchPattern "msg*.txt", scratchPattern "*.patch"]
    scratchAdded path source = ScratchFileAdded ScratchFile {path, matchedBy = scratchPattern source}
    facts titleText decoded branchFacts =
        OpenFacts
            { title = title titleText
            , decoded
            , base = branch "main"
            , readiness = Draft
            , headSha = headA
            , branch = branchFacts
            , branchAdds = AddedSince []
            }
    pushed = BranchFacts {name = topic, standing = PushedAtCommit, openFrom = []}
    notPushed remoteHead = BranchNotPushed BranchNotPushedData {branch = topic, localHead = headA, remoteHead}
    inTitle refusal = OpenTextRefused TextRefusedData {location = InTitle, refusal}
    inBody refusal = OpenTextRefused TextRefusedData {location = InBody, refusal}
    open6 savedBody = OpenFromHead {pull = pullFrom 6 topic headA Ready "Other" "Other.", savedBody}
    open7 = OpenFromHead {pull = pullFrom 7 topic headA Ready "Third" "Third.", savedBody = Nothing}
    alreadyOpen6 savedBody = PullAlreadyOpen PullAlreadyOpenData {number = PullNumber 6, savedBodyStanding = savedBody}
    alreadyOpen7 = PullAlreadyOpen PullAlreadyOpenData {number = PullNumber 7, savedBodyStanding = NoBodySaved}
    toList' (leading :| rest) = leading : rest
    constructorWord = \case
        OpenTextRefused refused -> "OpenTextRefused " <> show refused.location
        HeadDetached _ -> "HeadDetached"
        BranchNotPushed _ -> "BranchNotPushed"
        PullAlreadyOpen _ -> "PullAlreadyOpen"
        NoMergeBase _ -> "NoMergeBase"
        ScratchFileAdded _ -> "ScratchFileAdded"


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
    [ testCase "the file's body is GitHub's once both are normalized: keep; else post the normalized text" $ do
        bodyPlan terms (facts (Decoded "Old. \r\n") (Just $ SavedBody "Old.\n")) @?= Right KeepBody
        bodyPlan terms (facts (Decoded "New.\n") (Just $ SavedBody "Old.\n")) @?= Right (PostBody "New.")
    , testCase "each refusal alone: the file's text, empty, never read, moved; the text's before the state's" $ do
        bodyPlan terms (facts (Decoded "secret-host") (Just $ SavedBody "Old.\n"))
            @?= Left (inBody (PrivateTermFound hitAlone) :| [])
        bodyPlan terms (facts (NotUtf8At 1) (Just $ SavedBody "Old.\n")) @?= Left (inBody (NotUtf8 1) :| [])
        bodyPlan terms (facts (Decoded " \n\n") (Just $ SavedBody "Old.\n")) @?= Left (BodyEmpty :| [])
        bodyPlan terms (facts (Decoded "New.") Nothing) @?= Left (BodyNeverRead :| [])
        bodyPlan terms (facts (Decoded "New.") (Just $ SavedBody "Older.")) @?= Left (BodyMovedSinceRead :| [])
        bodyPlan terms (facts (Decoded "secret-host") Nothing)
            @?= Left (inBody (PrivateTermFound hitAlone) :| [BodyNeverRead])
        bodyPlan terms (facts (Decoded "") Nothing) @?= Left (BodyEmpty :| [BodyNeverRead])
    , testCase "the saved body is compared with GitHub's verbatim: a line end's difference is a move" $
        bodyPlan terms (facts (Decoded "New.") (Just $ SavedBody "Old.\r\n")) @?= Left (BodyMovedSinceRead :| [])
    ]
  where
    facts decoded saved = BodyFacts {decoded, saved, current = pullFrom 7 topic headA Ready "Add" "Old.\n"}
    inBody refusal = BodyTextRefused TextRefusedData {location = InBody, refusal}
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
