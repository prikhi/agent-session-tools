{- | The @pr@ commands on the fakes, through their public surface alone
(the pure decisions are "AgentSessionTools.Pull.DecisionsTest", inside
the fence). The world holds one checkout on the branch @topic@ at commit
@a@, pushed, a body file on the disk, one other open pull request (so
the one opened is numbered after it), and for @ready@ and @body@ pull
request 7 as a draft or with a body. Cases: @open@ opened and read back
(its golden; the state file holding the read-back's body), as a draft,
as a dry run (its golden with the request, nothing posted, no state);
each refusal with its positive twin and several at once; GitHub
refusing the post and failing it; a read-back that differs; @ready@
readied (its golden), not ours or not open, not a draft, as a dry run,
the mutation still answering a draft and a read-back still a draft;
@body@ never read, moved, unchanged with nothing sent, edited and read
back (its golden, the state updated), as a dry run, and @--current@
(its golden and the state file's); @files@ (its golden); the request
counts against the fakes' calls, the exit lists tied both ways, the
help's state file tied to the path rule, and the text forms.

Coverage gaps: the live half of each write (a real 201, mutation payload
and 200) has no case here; the parity case in
"AgentSessionTools.GitHub.EffectsTest" is the request layer's receipt,
and the first real open's read-back is the integration's.
-}
module AgentSessionTools.PullTest
    ( tests
    ) where

import Data.Aeson (Value, (.=))
import Data.List (nub, sort)
import Data.List.NonEmpty (NonEmpty (..))
import Data.Text (Text)
import Effectful (Eff, runPureEff)
import Effectful.State.Static.Local (State)
import System.FilePath ((</>))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, assertFailure, testCase, (@?=))

import Data.Aeson qualified as Aeson
import Data.ByteString (ByteString)
import Data.ByteString qualified as BS
import Data.ByteString.Lazy qualified as LBS
import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertLeft, assertNotContains, assertRight, assertVerdictAscii)
import AgentSessionTools.Build
    ( bodyOnDisk
    , branch
    , fullSha
    , login
    , longBody
    , nodeId
    , prCheckout
    , pull
    , pullFile
    , pullFrom
    , repository
    , root
    , summaryWith
    , term
    , title
    , utc
    )
import AgentSessionTools.Cli.Pull
    ( bodyCurrentRequests
    , bodyExitHelp
    , bodyRequests
    , filesExitHelp
    , filesRequests
    , openExitHelp
    , openRequests
    , pullStateFileHelp
    , readyExitHelp
    , readyRequests
    )
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake
    ( FakeCall (..)
    , FakeCheckout (..)
    , OpenPullsFromData (..)
    , World (..)
    , emptyWorld
    , isGitHubCall
    , runFake
    , runFilesFake
    , runGitFake
    , runLogCollect
    )
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files)
import AgentSessionTools.Git (Git, GitFailure (..))
import AgentSessionTools.GitHub.Effect.PullWrites (runPullWritesDryRun)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, getFilesRequests, pullsPath)
import AgentSessionTools.GitHub.Failure (ApiFailure (..), RejectedWrite (..))
import AgentSessionTools.GitHub.Fake (runPullWritesFake, runPullsFake)
import AgentSessionTools.GitHub.Pull (FileStatus (..), PullFile, PullRequest (..), PullState (..), Title)
import AgentSessionTools.GitHub.Types
    ( Branch
    , MergeableState (..)
    , PullNumber (..)
    , Readiness (..)
    , Sha (unSha)
    , Url (..)
    , graphqlPath
    )
import AgentSessionTools.GitHub.Write (WriteMethod (..), WriteRequest (..))
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Log (Log)
import AgentSessionTools.Private (Hit (..), attributionTrailer, everyTerm)
import AgentSessionTools.Process (ProcessFailure (..))
import AgentSessionTools.Pull.Body (BodyInput (..), CurrentInput (..), currentBody, replaceBody)
import AgentSessionTools.Pull.Failure
    ( PullError (..)
    , pullBodyRefusalExit
    , pullErrorExit
    , pullOpenRefusalExit
    , pullReadyRefusalExit
    )
import AgentSessionTools.Pull.Files (FilesInput (..), listFiles)
import AgentSessionTools.Pull.Open (OpenInput (..), openPull)
import AgentSessionTools.Pull.Ready (ReadyInput (..), readyPull)
import AgentSessionTools.Pull.State (SavedBody (..), pullStateCodec, pullStateFile)
import AgentSessionTools.Pull.Types
    ( BodyRefusal (..)
    , BranchNotPushedData (..)
    , OpenRefusal (..)
    , PullBodyCurrentReport (..)
    , PullBodyReport (..)
    , PullFilesReport (..)
    , PullOpenReport (..)
    , PullReadyReport (..)
    , ReadBackField (..)
    , ReadyRefusal (..)
    , TextLocation (..)
    , TextRefusal (..)
    , TextRefusedData (..)
    , Written (..)
    , bodyLimit
    , pullBodyCurrentExit
    , pullBodyExit
    , pullFilesExit
    , pullOpenExit
    , pullReadyExit
    )
import AgentSessionTools.Render
    ( renderPullBody
    , renderPullBodyCurrent
    , renderPullFiles
    , renderPullOpen
    , renderPullReady
    )
import AgentSessionTools.State (StateDir (..), StateFailure (..), StateProblem (..), decodeStateFile, encodeStateFile)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Pull"
        [ testGroup "open" openTests
        , testGroup "open's refusals" refusalTests
        , testGroup "ready" readyTests
        , testGroup "body" bodyTests
        , testGroup "files" filesTests
        , testGroup "the text" textTests
        , testGroup "the laws" lawTests
        ]


-- | @pr open@ posting.
openTests :: [TestTree]
openTests =
    [ testCase "opened and read back as planned: numbered after the held one, the facts read back; golden; state" $ do
        let (result, after, calls) = openOn world anOpen
        report <- assertRight result >>= assertRight
        report @?= Opened (written7 Ready)
        exitCode (pullOpenExit report) @?= exitCode Done
        assertGolden "pr-open.json" report
        calls @?= [listedFromTopic, PostedPull topic, GotPull $ PullNumber 7]
        length (filter isGitHubCall calls) @?= openRequests
        held <- savedOn after 7
        held.body @?= "A description.\n\nWith two paragraphs."
    , testCase "--draft: opened as a draft and read back as one" $ do
        let (result, _, _) = openOn world $ openWith (title "Add the thing") bodyPath Draft
        report <- assertRight result >>= assertRight
        report @?= Opened (written7 Draft)
    , testCase "--dry-run: every pre-check runs, nothing is posted, no state written; golden carries the request" $ do
        let (result, after, calls) = dryOpenOn world anOpen
        report <- assertRight result >>= assertRight
        report @?= WouldOpen WriteRequest {method = RestPost, path = pullsPath repository, body = openBody}
        exitCode (pullOpenExit report) @?= exitCode Done
        assertGolden "pr-open-dry-run.json" report
        calls @?= [listedFromTopic]
        Map.lookup (stateFileOf 7) after.disk @?= Nothing
        let (refused, _, _) = dryOpenOn (worldWith $ bodyOnDisk "see secret-host\n") anOpen
        refusals <- assertRight refused >>= assertLeft
        length refusals @?= 1
    , testCase "GitHub refusing the post (a 422) is PullWrite Rejected, exit 3: sent once, nothing read back" $ do
        let rejected = Rejected rejectedOpen
            refusing = world {failOn = \call -> if call == PostedPull topic then Just rejected else Nothing}
            (result, after, calls) = openOn refusing anOpen
        result @?= Left (PullWrite rejected)
        exitCode (pullErrorExit $ PullWrite rejected) @?= exitCode Refused
        calls @?= [listedFromTopic, PostedPull topic]
        Map.lookup (stateFileOf 7) after.disk @?= Nothing
    , testCase "a 503 on the post is not sent again and exits 6: the write may have landed" $ do
        let failing = world {failOn = \call -> if call == PostedPull topic then Just (ServerError 503) else Nothing}
            (result, _, calls) = openOn failing anOpen
        result @?= Left (PullWrite $ ServerError 503)
        exitCode (pullErrorExit $ PullWrite $ ServerError 503) @?= exitCode Unreachable
        filter (== PostedPull topic) calls @?= [PostedPull topic]
    , testCase "a read-back with another title names the title; one closed with another title and body names three" $ do
        let decoy = pullFrom 7 topic headA Ready "Another title" "A description.\n\nWith two paragraphs."
            (result, after, _) = openOn (reading 7 [decoy]) anOpen
        result @?= Left (ReadBackMismatch $ ReadBackTitle :| [])
        exitCode (pullErrorExit $ ReadBackMismatch $ ReadBackTitle :| []) @?= exitCode ReadBackDiffers
        -- Nothing is saved when the read-back differs.
        Map.lookup (stateFileOf 7) after.disk @?= Nothing
        let closed = pull 7 "example-user" Closed headA MergeableUnknown
            (three, _, _) = openOn (reading 7 [closed]) anOpen
        three @?= Left (ReadBackMismatch $ ReadBackState :| [ReadBackTitle, ReadBackBody])
    , testCase "the state file the disk refuses after the post is PullStateUnusable, exit 6" $ do
        let refused = world {writeRefused = \path -> if path == stateFileOf 7 then Just NoPermission else Nothing}
            (result, _, calls) = openOn refused anOpen
        result @?= Left (PullStateUnusable $ StateFailure (stateFileOf 7) $ StateUnwritable NoPermission)
        calls @?= [listedFromTopic, PostedPull topic, GotPull $ PullNumber 7]
    ]


-- | @pr open@ refusing, each refusal beside its positive twin.
refusalTests :: [TestTree]
refusalTests =
    [ testCase "a private term in the title: the hit's line, text and term; the plain title passes (control)" $ do
        refusals <- refusalsOf world $ openWith (title "Add secret-host support") bodyPath Ready
        refusals
            @?= [inTitle $ PrivateTermFound Hit {line = 1, text = "Add secret-host support", term = term "secret-host"}]
        passes world anOpen
    , testCase "a private term in the body: the hit's line in the file" $ do
        refusals <- refusalsOf (worldWith $ bodyOnDisk "A line.\n\nsee secret-host here\n") anOpen
        refusals
            @?= [inBody $ PrivateTermFound Hit {line = 3, text = "see secret-host here", term = term "secret-host"}]
    , testCase "the attribution trailer in the body, spelled independently, is found by the term held in code" $ do
        let spelled = T.replace "_" "-" "Co_Authored_By: Someone <someone@example.com>"
        refusals <- refusalsOf (worldWith $ bodyOnDisk $ "Done.\n\n" <> spelled <> "\n") anOpen
        refusals @?= [inBody $ PrivateTermFound Hit {line = 3, text = spelled, term = attributionTrailer}]
    , testCase "a body over the limit names its count; one at the limit passes (control)" $ do
        refusals <- refusalsOf (worldWith $ bodyOnDisk $ longBody $ bodyLimit + 1) anOpen
        refusals @?= [inBody $ BodyTooLong $ bodyLimit + 1]
        passes (worldWith $ bodyOnDisk $ longBody bodyLimit) anOpen
    , testCase "a wrapped paragraph names the lines that continue; one line per paragraph passes (control)" $ do
        refusals <- refusalsOf (worldWith $ bodyOnDisk "This change makes\nthe loader read\nthe file once.\n") anOpen
        refusals @?= [inBody $ WrappedParagraph $ 2 :| [3]]
        passes (worldWith $ bodyOnDisk "This change makes the loader read the file once.\n\nIt keeps it.\n") anOpen
    , testCase "a body file that is not UTF-8 names the byte offset" $ do
        refusals <- refusalsOf (worldWith $ BS.pack [0x61, 0x62, 0xff, 0x63]) anOpen
        refusals @?= [inBody $ NotUtf8 2]
    , testCase "a detached HEAD: refused with the commit; nothing is listed, nothing posted" $ do
        let (result, _, calls) = openOn (checkoutWith $ \held -> held {currentBranch = Nothing}) anOpen
        refusals <- assertRight result >>= assertLeft
        NE.toList refusals @?= [NoCurrentBranch headA]
        calls @?= []
    , testCase "a branch never pushed, and one pushed at another commit: refused with both sides' commits" $ do
        never <- refusalsOf (checkoutWith $ \held -> held {remoteBranches = Map.empty}) anOpen
        never @?= [BranchNotPushed BranchNotPushedData {branch = topic, localHead = headA, remoteHead = Nothing}]
        elsewhere <- refusalsOf (checkoutWith $ \held -> held {remoteBranches = Map.fromList [(topic, headB)]}) anOpen
        elsewhere @?= [BranchNotPushed BranchNotPushedData {branch = topic, localHead = headA, remoteHead = Just headB}]
    , testCase "a pull request open from the branch into the base already: refused with its number, nothing posted" $ do
        let (result, _, calls) = openOn alreadyOpen anOpen
        refusals <- assertRight result >>= assertLeft
        NE.toList refusals @?= [PullAlreadyOpen $ PullNumber 6]
        calls @?= [listedFromTopic]
    , testCase "several refusals at once: the title's, the body's, the branch's and the open one's, all, in order" $ do
        let held =
                (checkoutWith $ \checkout -> checkout {remoteBranches = Map.empty})
                    { pulls = alreadyOpen.pulls
                    , disk = Map.fromList [(bodyPath, bodyOnDisk "This change makes\nthe loader.\n")]
                    }
        refusals <- refusalsOf held $ openWith (title "Add secret-host") bodyPath Ready
        refusals
            @?= [ inTitle $ PrivateTermFound Hit {line = 1, text = "Add secret-host", term = term "secret-host"}
                , inBody $ WrappedParagraph $ 2 :| []
                , BranchNotPushed BranchNotPushedData {branch = topic, localHead = headA, remoteHead = Nothing}
                , PullAlreadyOpen $ PullNumber 6
                ]
        exitCode (pullOpenRefusalExit $ NE.fromList refusals) @?= exitCode Refused
    , testCase "a body file that is not there is the call's error, exit 2; one the disk refuses, 6" $ do
        let (missing, _, _) = openOn world $ openWith (title "Add the thing") "/work/none.md" Ready
        missing @?= Left (PullFileUnread $ FileFailure "/work/none.md" Missing)
        exitCode (pullErrorExit $ PullFileUnread $ FileFailure "/work/none.md" Missing) @?= exitCode UsageError
        exitCode (pullErrorExit $ PullFileUnread $ FileFailure "/work/none.md" NoPermission) @?= exitCode Unreachable
    ]
  where
    inTitle refusal = TextRefused TextRefusedData {location = InTitle, refusal}
    inBody refusal = TextRefused TextRefusedData {location = InBody, refusal}
    passes held input = do
        let (result, _, _) = openOn held input
        _ <- assertRight result >>= assertRight
        pure ()


-- | @pr ready@.
readyTests :: [TestTree]
readyTests =
    [ testCase "a draft of ours: readied, read back as ready; golden; the search, the mutation and the read-back" $ do
        let (result, after, calls) = readyOn draftWorld aReady
        report <- assertRight result >>= assertRight
        report @?= Readied (written7 Ready)
        exitCode (pullReadyExit report) @?= exitCode Done
        assertGolden "pr-ready.json" report
        calls @?= [ListedMyOpenPulls, PostedReady $ nodeId "NODE_7", GotPull $ PullNumber 7]
        length (filter isGitHubCall calls) @?= readyRequests
        fmap (map (.readiness)) (Map.lookup repository after.pulls) @?= Just [Ready]
    , testCase "not among the signed-in user's open pull requests (not ours, or merged): NotOurs, nothing posted" $ do
        let (notOurs, _, calls) = readyOn draftWorld {mine = Map.empty} aReady
        notOurs @?= Right (Left NotOurs)
        calls @?= [ListedMyOpenPulls]
        let merged7 = pull 7 "example-user" Merged headA MergeableUnknown
            merged = draftWorld {pulls = Map.fromList [(repository, [merged7])]}
            (notOpen, _, _) = readyOn merged {mine = Map.empty} aReady
        notOpen @?= Right (Left NotOurs)
        exitCode (pullReadyRefusalExit NotOurs) @?= exitCode Refused
    , testCase "ours and open, but not a draft: NotADraft, nothing posted" $ do
        let listed = Map.fromList [(repository, [summaryWith 7 "example-user" Open Ready (utc 9 0)])]
            (result, _, calls) = readyOn draftWorld {mine = listed} aReady
        result @?= Right (Left NotADraft)
        calls @?= [ListedMyOpenPulls]
    , testCase "--dry-run: the pre-check runs, nothing is posted or read back; golden carries the mutation" $ do
        let (result, _, calls) = dryReadyOn draftWorld aReady
        report <- assertRight result >>= assertRight
        report
            @?= WouldReady
                WriteRequest
                    { method = GraphQLMutation "markPullRequestReadyForReview"
                    , path = graphqlPath
                    , body = Aeson.object ["id" .= ("NODE_7" :: Text)]
                    }
        assertGolden "pr-ready-dry-run.json" report
        calls @?= [ListedMyOpenPulls]
    , testCase "the mutation still answering a draft, and a read-back still a draft, are the readiness differing" $ do
        let (answered, _, _) = readyOn draftWorld {readyAnswer = Draft} aReady
        answered @?= Left (ReadBackMismatch $ ReadBackReadiness :| [])
        let (readBack, _, _) = readyOn (reading 7 [draft7]) {mine = draftWorld.mine} aReady
        readBack @?= Left (ReadBackMismatch $ ReadBackReadiness :| [])
    ]


-- | @pr body@.
bodyTests :: [TestTree]
bodyTests =
    [ testCase "never read: no state file refuses; one read, nothing posted" $ do
        let (result, _, calls) = bodyOn bodyWorld aBody
        result @?= Right (Left $ BodyNeverRead :| [])
        calls @?= [GotPull $ PullNumber 7]
        exitCode (pullBodyRefusalExit $ BodyNeverRead :| []) @?= exitCode Refused
    , testCase "moved: GitHub's body is not the saved one, refused; nothing posted" $ do
        let (result, _, calls) = bodyOn (bodyWorld `saved` "Older.\n") aBody
        result @?= Right (Left $ BodyMovedSinceRead :| [])
        calls @?= [GotPull $ PullNumber 7]
    , testCase "unchanged: the file's body is GitHub's once normalised; nothing posted or read back, state kept" $ do
        let held = (bodyWorld `saved` "Old body.\n") `withFile` bodyOnDisk "Old body.  \n\n"
            (result, after, calls) = bodyOn held aBody
        report <- assertRight result >>= assertRight
        report @?= BodyUnchanged (PullNumber 7)
        exitCode (pullBodyExit report) @?= exitCode Done
        calls @?= [GotPull $ PullNumber 7]
        kept <- savedOn after 7
        kept.body @?= "Old body.\n"
    , testCase "edited and read back as planned; golden; the state holds the new body; read, edit, read-back" $ do
        let (result, after, calls) = bodyOn (bodyWorld `saved` "Old body.\n") aBody
        report <- assertRight result >>= assertRight
        report @?= BodyEdited (written7 Ready)
        assertGolden "pr-body.json" report
        calls @?= [GotPull $ PullNumber 7, PatchedBody $ PullNumber 7, GotPull $ PullNumber 7]
        length (filter isGitHubCall calls) @?= bodyRequests
        updated <- savedOn after 7
        updated.body @?= "New body."
    , testCase "--dry-run: the pre-checks run, nothing is posted; golden carries the request" $ do
        let (result, after, calls) = dryBodyOn (bodyWorld `saved` "Old body.\n") aBody
        report <- assertRight result >>= assertRight
        assertGolden "pr-body-dry-run.json" report
        calls @?= [GotPull $ PullNumber 7]
        kept <- savedOn after 7
        kept.body @?= "Old body.\n"
    , testCase "a private term in the file refuses beside the state's refusal: both, in order" $ do
        let (result, _, _) = bodyOn (bodyWorld `withFile` bodyOnDisk "see secret-host\n") aBody
        result
            @?= Right
                ( Left $
                    BodyTextRefused (PrivateTermFound hitInFile) :| [BodyNeverRead]
                )
    , testCase "a read-back with another body after the edit is the body differing; the state keeps the old body" $ do
        let decoy = pullFrom 7 topic headA Ready "Add the thing" "Something else."
            held = reading 7 [current7, decoy] `saved` "Old body.\n"
            (result, after, _) = bodyOn held {pulls = bodyWorld.pulls, disk = held.disk} aBody
        result @?= Left (ReadBackMismatch $ ReadBackBody :| [])
        kept <- savedOn after 7
        kept.body @?= "Old body.\n"
    , testCase "--current: the body as GitHub holds it, exact, and saved verbatim; goldens; one read" $ do
        let held = bodyWorld {pulls = Map.fromList [(repository, [crlf7])]}
            (result, after, calls) = currentOn held aCurrent
        report <- assertRight result
        report @?= PullBodyCurrentReport {number = PullNumber 7, body = "Line one.\r\nLine two.\r\n"}
        exitCode (pullBodyCurrentExit report) @?= exitCode Done
        assertGolden "pr-body-current.json" report
        calls @?= [GotPull $ PullNumber 7]
        length (filter isGitHubCall calls) @?= bodyCurrentRequests
        stateFileOn after 7 >>= assertGolden "pulls-state.json"
    , testCase "a state file of a version this tool does not write is refused by name, through the codec" $
        decodeStateFile pullStateCodec "{\"version\":2,\"body\":\"x\"}" @?= Left (StateUnknownVersion 2)
    , testCase "the state is read before the pull request: a state file the disk refuses costs no request" $ do
        let refused = bodyWorld {readRefused = \path -> if path == stateFileOf 7 then Just NoPermission else Nothing}
            (result, _, calls) = bodyOn refused aBody
        result @?= Left (PullStateUnusable $ StateFailure (stateFileOf 7) $ StateUnreadable NoPermission)
        calls @?= []
    ]


-- | @pr files@.
filesTests :: [TestTree]
filesTests =
    [ testCase "every file with its status and counts; golden; one request for a page of files, one more per 100" $ do
        let (result, _, calls) = filesOn filesWorld FilesInput {repository, number = PullNumber 7}
        report <- assertRight result
        report @?= PullFilesReport {number = PullNumber 7, files = heldFiles}
        exitCode (pullFilesExit report) @?= exitCode Done
        assertGolden "pr-files.json" report
        calls @?= [GotFiles $ PullNumber 7]
        length (filter isGitHubCall calls) @?= filesRequests
        getFilesRequests 250 @?= 3
    , testCase "a number GitHub does not have is NotFound at the files path, the caller's usage error" $ do
        let (result, _, _) = filesOn filesWorld FilesInput {repository, number = PullNumber 8}
        failure <- assertLeft result
        exitCode (pullErrorExit failure) @?= exitCode UsageError
    ]


-- | The text forms.
textTests :: [TestTree]
textTests =
    [ testCase "open: the verdict with the number, the readiness, the commit, the base and the url; two lines dry" $ do
        let text = renderPullOpen $ Opened $ written7 Ready
        assertVerdictAscii text
        text @?= "OK: opened #7 ready " <> headA.unSha <> " into main " <> url7 <> "\n"
        renderPullOpen (Opened $ written7 Draft) @?= "OK: opened #7 draft " <> placeWords <> "\n"
        T.lines (renderPullOpen $ WouldOpen $ postRequest openBody)
            @?= ["OK: dry run, nothing sent", "request: POST /repos/example-org/example-repo/pulls"]
    , testCase "ready and body: their verdicts; the mutation's request line names it; unchanged says nothing sent" $ do
        renderPullReady (Readied $ written7 Ready)
            @?= "OK: #7 is ready for review " <> headA.unSha <> " into main " <> url7 <> "\n"
        let mutation = GraphQLMutation "markPullRequestReadyForReview"
        T.lines (renderPullReady $ WouldReady (postRequest $ Aeson.object []) {method = mutation, path = graphqlPath})
            @?= ["OK: dry run, nothing sent", "request: POST /graphql markPullRequestReadyForReview"]
        renderPullBody (BodyEdited $ written7 Ready)
            @?= "OK: the body of #7 replaced " <> headA.unSha <> " into main " <> url7 <> "\n"
        renderPullBody (BodyUnchanged $ PullNumber 7) @?= "OK: the body of #7 is unchanged; nothing sent\n"
        T.lines
            (renderPullBody $ WouldEdit (postRequest $ Aeson.object []) {method = RestPatch})
            @?= ["OK: dry run, nothing sent", "request: PATCH /repos/example-org/example-repo/pulls"]
    , testCase "--current: the verdict counts the lines; the body indented, a line end's return dropped, a control" $ do
        let text = renderPullBodyCurrent $ currentOf "Line one.\r\nLi\rne two.\r\n"
        assertVerdictAscii text
        T.lines text @?= ["OK: the body of #7 read, 2 lines, saved", "    Line one.", "    Li?ne two."]
        assertNotContains "\r" text
        renderPullBodyCurrent PullBodyCurrentReport {number = PullNumber 7, body = ""}
            @?= "OK: the body of #7 read, 0 lines, saved\n"
    , testCase "files: the verdict sums the lines; one aligned line per file; a path with a control folded" $ do
        let text = renderPullFiles PullFilesReport {number = PullNumber 7, files = heldFiles}
        assertVerdictAscii text
        T.lines text
            @?= [ "OK: 3 files on #7, +4 -1"
                , "added     +3  -0  src/a.hs"
                , "modified  +1  -1  src/b.hs"
                , "renamed   +0  -0  docs/c.md"
                ]
        assertContains "src/a?b.hs" $
            renderPullFiles PullFilesReport {number = PullNumber 7, files = [pullFile "src/a\rb.hs" FileAdded 1 0]}
        T.takeWhile (/= '\n') (renderPullFiles PullFilesReport {number = PullNumber 7, files = []})
            @?= "OK: 0 files on #7, +0 -0"
    ]


-- | The exit lists tied both ways, the error exits, the request
-- constants and the state file.
lawTests :: [TestTree]
lawTests =
    [ testCase "the exits open, ready and body produce are exactly their help's lists; files' is done alone" $ do
        let writes =
                [ pullErrorExit $ PullWrite $ Rejected rejectedOpen
                , pullErrorExit $ ReadBackMismatch $ ReadBackTitle :| []
                ]
            openExits =
                [pullOpenExit $ Opened $ written7 Ready, pullOpenRefusalExit $ NoCurrentBranch headA :| []] <> writes
            readyExits = [pullReadyExit $ Readied $ written7 Ready, pullReadyRefusalExit NotOurs] <> writes
            bodyExits =
                [ pullBodyExit $ BodyUnchanged $ PullNumber 7
                , pullBodyCurrentExit PullBodyCurrentReport {number = PullNumber 7, body = ""}
                , pullBodyRefusalExit $ BodyNeverRead :| []
                ]
                    <> writes
        sort (nub $ map exitCode openExits) @?= sort (map (exitCode . fst) openExitHelp)
        sort (nub $ map exitCode readyExits) @?= sort (map (exitCode . fst) readyExitHelp)
        sort (nub $ map exitCode bodyExits) @?= sort (map (exitCode . fst) bodyExitHelp)
        [exitCode $ pullFilesExit PullFilesReport {number = PullNumber 7, files = []}]
            @?= map (exitCode . fst) filesExitHelp
    , testCase "every PullError through pullErrorExit: a refused write 3, a failed write by its failure, the rest" $
        mapM_
            (\(failure, expected) -> assertEqual (show failure) (exitCode expected) $ exitCode $ pullErrorExit failure)
            [ (PullRead Challenged, Unreachable)
            , (PullRead $ NotFound $ pullsPath repository, UsageError)
            , (PullWrite Challenged, Refused)
            , (PullWrite $ Rejected rejectedOpen, Refused)
            , (PullWrite $ ServerError 502, Unreachable)
            , (ReadBackMismatch $ ReadBackState :| [], ReadBackDiffers)
            , (PullGitFailed $ GitUnavailable $ ProgramNotFound "git", Unreachable)
            , (PullFileUnread $ FileFailure "/f" Missing, UsageError)
            , (PullFileUnread $ FileFailure "/f" NoPermission, Unreachable)
            , (PullStateUnusable $ StateFailure "/s" $ StateUnwritable NoPermission, Unreachable)
            ]
    , testCase "the help's state file is the path rule's: pulls/<pr>.json under the state dir" $ do
        pullStateFile (StateDir "/s") (PullNumber 7) @?= "/s/pulls/7.json"
        let relative = T.unpack $ T.replace "<pr>" "7" $ T.pack pullStateFileHelp
        "/s" </> relative @?= pullStateFile (StateDir "/s") (PullNumber 7)
    , testCase "the request constants: open 3, ready 3, body 3 and 1 under --current, files 1" $
        (openRequests, readyRequests, bodyRequests, bodyCurrentRequests, filesRequests) @?= (3, 3, 3, 1, 1)
    ]


-- | What a run on the fakes yields: the result, the world after and the
-- calls.
type Ran a = (a, World, [FakeCall])


-- | A program on every fake the pr commands use, from the world.
onFakes :: World -> Eff '[Log, Pulls, Git, Files, State World, State [FakeCall]] a -> Ran a
onFakes held program =
    let ((result, _), after, calls) =
            runPureEff $ runFake held $ runFilesFake $ runGitFake $ runPullsFake $ runLogCollect program
     in (result, after, calls)


-- | Open on a world through the fake pull writes.
openOn :: World -> OpenInput -> Ran (Either PullError (Either (NonEmpty OpenRefusal) PullOpenReport))
openOn held input = onFakes held $ runPullWritesFake $ openPull input


-- | Open on a world through the pull writes that send nothing.
dryOpenOn :: World -> OpenInput -> Ran (Either PullError (Either (NonEmpty OpenRefusal) PullOpenReport))
dryOpenOn held input = onFakes held $ runPullWritesDryRun $ openPull input


-- | Ready on a world through the fake pull writes.
readyOn :: World -> ReadyInput -> Ran (Either PullError (Either ReadyRefusal PullReadyReport))
readyOn held input = onFakes held $ runPullWritesFake $ readyPull input


-- | Ready on a world through the pull writes that send nothing.
dryReadyOn :: World -> ReadyInput -> Ran (Either PullError (Either ReadyRefusal PullReadyReport))
dryReadyOn held input = onFakes held $ runPullWritesDryRun $ readyPull input


-- | Replace a body on a world through the fake pull writes.
bodyOn :: World -> BodyInput -> Ran (Either PullError (Either (NonEmpty BodyRefusal) PullBodyReport))
bodyOn held input = onFakes held $ runPullWritesFake $ replaceBody input


-- | Replace a body on a world through the pull writes that send nothing.
dryBodyOn :: World -> BodyInput -> Ran (Either PullError (Either (NonEmpty BodyRefusal) PullBodyReport))
dryBodyOn held input = onFakes held $ runPullWritesDryRun $ replaceBody input


-- | Read the current body on a world.
currentOn :: World -> CurrentInput -> Ran (Either PullError PullBodyCurrentReport)
currentOn held input = onFakes held $ currentBody input


-- | List the files on a world.
filesOn :: World -> FilesInput -> Ran (Either PullError PullFilesReport)
filesOn held input = onFakes held $ listFiles input


-- | The refusals an open answers on a world.
refusalsOf :: World -> OpenInput -> IO [OpenRefusal]
refusalsOf held input = do
    let (result, _, _) = openOn held input
    NE.toList <$> (assertRight result >>= assertLeft)


-- | The state file of the pull request as the world holds it, decoded
-- through its codec.
savedOn :: World -> Int -> IO SavedBody
savedOn held number = do
    bytes <- maybe (assertFailure "no state file written") pure $ Map.lookup (stateFileOf number) held.disk
    assertRight $ decodeStateFile pullStateCodec $ LBS.fromStrict bytes


-- | The state file of the pull request as the world holds it, as JSON
-- with its version.
stateFileOn :: World -> Int -> IO Value
stateFileOn held number = do
    bytes <- maybe (assertFailure "no state file written") pure $ Map.lookup (stateFileOf number) held.disk
    assertRight $ Aeson.eitherDecode $ LBS.fromStrict bytes


-- | The current branch of the pr worlds.
topic :: Branch
topic = branch "topic"


-- | The commit HEAD is at, and another.
headA, headB :: Sha
headA = fullSha "a"
headB = fullSha "b"


-- | The body file on the fake disk.
bodyPath :: FilePath
bodyPath = "/work/body.md"


-- | The state dir on the fake disk.
stateDir :: StateDir
stateDir = StateDir "/state"


-- | The state file of a pull request under the state dir.
stateFileOf :: Int -> FilePath
stateFileOf number = pullStateFile stateDir $ PullNumber number


-- | Pull request 7's page.
url7 :: Text
url7 = "https://github.test/example-org/example-repo/pull/7"


-- | What a write of pull request 7 prints at the readiness: commit @a@
-- into main.
written7 :: Readiness -> Written
written7 readiness = Written {number = PullNumber 7, readiness, headSha = headA, base = branch "main", url = Url url7}


-- | The request the open sends for the main world's title and body.
openBody :: Value
openBody =
    Aeson.object
        [ "head" .= ("topic" :: Text)
        , "base" .= ("main" :: Text)
        , "title" .= ("Add the thing" :: Text)
        , "body" .= ("A description.\n\nWith two paragraphs." :: Text)
        , "draft" .= False
        ]


-- | A 422 on the open, as GitHub refuses a write.
rejectedOpen :: RejectedWrite
rejectedOpen = RejectedWrite {path = pullsPath repository, status = 422, message = "Validation Failed", errors = ["m"]}


-- | The main world: the checkout on @topic@ at commit @a@, pushed; one
-- other open pull request, numbered 6, from another branch; the viewer
-- @example-user@; the body file holding two paragraphs.
world :: World
world =
    emptyWorld
        { pulls = Map.fromList [(repository, [pullFrom 6 (branch "other") headB Ready "Other" "Other body."])]
        , viewer = login "example-user"
        , checkout = Just $ prCheckout topic headA
        , disk = Map.fromList [(bodyPath, bodyOnDisk "A description.\n\nWith two paragraphs.\n")]
        }


-- | The main world with the body file holding the bytes.
worldWith :: ByteString -> World
worldWith bytes = world {disk = Map.fromList [(bodyPath, bytes)]}


-- | The main world with its checkout changed.
checkoutWith :: (FakeCheckout -> FakeCheckout) -> World
checkoutWith change = world {checkout = fmap change world.checkout}


-- | The main world with pull request 6 open from @topic@ into main
-- already.
alreadyOpen :: World
alreadyOpen = world {pulls = Map.fromList [(repository, [pullFrom 6 topic headA Ready "Other" "Other body."])]}


-- | The main world with the pull request's successive reads scripted.
reading :: Int -> [PullRequest] -> World
reading number scripted = world {pullReads = Map.fromList [((repository, PullNumber number), scripted)]}


-- | An open of the title and the body file at the readiness, into main,
-- with one private term beside the held ones.
openWith :: Title -> FilePath -> Readiness -> OpenInput
openWith heading bodyFile readiness =
    OpenInput
        { repository
        , root
        , title = heading
        , bodyFile
        , base = branch "main"
        , readiness
        , terms = everyTerm [[term "secret-host"]]
        , stateDir
        }


-- | The main open: the title @Add the thing@, the body file, ready.
anOpen :: OpenInput
anOpen = openWith (title "Add the thing") bodyPath Ready


-- | The listing the open makes: from @topic@ into main.
listedFromTopic :: FakeCall
listedFromTopic = ListedOpenPullsFrom OpenPullsFromData {headBranch = topic, base = branch "main"}


-- | Pull request 7 as a draft from @topic@ at commit @a@.
draft7 :: PullRequest
draft7 = pullFrom 7 topic headA Draft "Add the thing" "A description."


-- | The main world holding draft 7, which the search lists as ours.
draftWorld :: World
draftWorld =
    world
        { pulls = Map.fromList [(repository, [draft7])]
        , mine = Map.fromList [(repository, [summaryWith 7 "example-user" Open Draft (utc 9 0)])]
        }


-- | What ready reads and posts: pull request 7.
aReady :: ReadyInput
aReady = ReadyInput {repository, number = PullNumber 7}


-- | Pull request 7 open with the body @Old body.@ and a line end.
current7 :: PullRequest
current7 = pullFrom 7 topic headA Ready "Add the thing" "Old body.\n"


-- | Pull request 7 open with a body of two lines ending in @\\r\\n@.
crlf7 :: PullRequest
crlf7 = pullFrom 7 topic headA Ready "Add the thing" "Line one.\r\nLine two.\r\n"


-- | The main world holding pull request 7 with its old body, the body
-- file holding the new one, no state file yet.
bodyWorld :: World
bodyWorld =
    world
        { pulls = Map.fromList [(repository, [current7])]
        , disk = Map.fromList [(bodyPath, bodyOnDisk "New body.\n")]
        }


-- | A world with the body saved as pull request 7's last read.
saved :: World -> Text -> World
saved held text =
    held
        { disk = Map.insert (stateFileOf 7) (LBS.toStrict $ encodeStateFile pullStateCodec $ SavedBody text) held.disk
        }


-- | A world with the body file holding the bytes.
withFile :: World -> ByteString -> World
withFile held bytes = held {disk = Map.insert bodyPath bytes held.disk}


-- | What body reads, checks and posts: pull request 7 from the body
-- file, with one private term beside the held ones.
aBody :: BodyInput
aBody =
    BodyInput
        { repository
        , number = PullNumber 7
        , bodyFile = bodyPath
        , terms = everyTerm [[term "secret-host"]]
        , stateFile = stateFileOf 7
        }


-- | What @--current@ reads: pull request 7.
aCurrent :: CurrentInput
aCurrent = CurrentInput {repository, number = PullNumber 7, stateFile = stateFileOf 7}


-- | The three files pull request 7 changes.
heldFiles :: [PullFile]
heldFiles =
    [pullFile "src/a.hs" FileAdded 3 0, pullFile "src/b.hs" FileModified 1 1, pullFile "docs/c.md" FileRenamed 0 0]


-- | The hit a body file holding @see secret-host@ on its first line gets.
hitInFile :: Hit
hitInFile = Hit {line = 1, text = "see secret-host", term = term "secret-host"}


-- | The open's request with the body given.
postRequest :: Value -> WriteRequest
postRequest body = WriteRequest {method = RestPost, path = pullsPath repository, body}


-- | The current body report of pull request 7 with the body.
currentOf :: Text -> PullBodyCurrentReport
currentOf body = PullBodyCurrentReport {number = PullNumber 7, body}


-- | The commit, the base and the url as the verdicts print them.
placeWords :: Text
placeWords = headA.unSha <> " into main " <> url7


-- | A world holding pull request 7's files and nothing else.
filesWorld :: World
filesWorld = emptyWorld {pullFiles = Map.fromList [((repository, PullNumber 7), heldFiles)]}
