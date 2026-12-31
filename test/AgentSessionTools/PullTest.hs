{- | The @pr@ commands on the fakes, through their public surface alone
(the pure decisions are "AgentSessionTools.Pull.DecisionsTest", inside
the fence). The world holds one checkout on the branch @topic@ at commit
@a@, pushed, a body file on the disk, one other open pull request (so
the one opened is numbered after it), and for @ready@ and @body@ pull
request 7 as a draft or with a body. Cases: @open@ opened and read back
(its golden; the state file holding the read-back's body), as a draft,
as a dry run (its golden with the request, nothing posted, no state);
each refusal beside the case that passes, and several at once; a
scratch file the branch adds against the merge base of
@origin/\<base\>@ refused with nothing posted, no merge base there
refused as such with no file listed, and no added-files read with no
scratch pattern; GitHub
rejecting the post and failing it; a read-back that differs in each
field; @ready@ marked ready (its golden), not ours or not open, not a
draft, as a dry run, the mutation still answering a draft and a
read-back still a draft; @body@ never read, moved, empty, unchanged
with nothing sent (its golden), replaced and read back (its golden, the
state updated), on a closed pull request, as a dry run, and @--current@
(its golden and the state file's); @files@ (its golden); the request
counts against the fakes' calls, the exit lists tied both ways, the
help's state file tied to the path rule, and the text forms.

Coverage gaps: the live half of each write (a real 201, mutation payload
and 200) has no case here; the parity case in
"AgentSessionTools.GitHub.EffectsTest" is the request layer's receipt,
and the first real open's read-back is the integration's. The testing
page lists the pr group's wiring lines, which are outside the suite's
reach; the scratch check adds two of them. The first of the two is the choice
of the scratch patterns (the profile in use's alone,
through @scratchPatterns@ in "Console.AgentSessionTools.Setup", carried
by @Located@); its live run at the close: under a profile in use with a
@[scratch]@ table, @pr open --dry-run@ from a branch adding a file the
table names stops with the scratch line and the @git -C ... rm
--cached@ next line, and the dry run passes when only another profile
on the machine lists the pattern. The second is the checkout root
handed to the stop builder (@setting.here.root@ in
"Console.AgentSessionTools.Command.Pull"); its live run: the same
refusing dry run started from a subdirectory of the checkout, whose
next line's @-C@ names the checkout root, not the subdirectory.
-}
module AgentSessionTools.PullTest
    ( tests
    ) where

import Data.Aeson (Value, (.=))
import Data.List (nub, sort)
import Data.List.NonEmpty (NonEmpty (..))
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Effectful (Eff, runPureEff)
import Effectful.State.Static.Local (State)
import System.FilePath ((</>))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, assertFailure, testCase, (@?), (@?=))

import Data.Aeson qualified as Aeson
import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString (ByteString)
import Data.ByteString qualified as BS
import Data.ByteString.Lazy qualified as LBS
import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert
    ( assertContains
    , assertLastLine
    , assertLeft
    , assertNotContains
    , assertRight
    , assertVerdictAscii
    )
import AgentSessionTools.Build
    ( bodyOnDisk
    , branch
    , challenged
    , codedError
    , fullSha
    , login
    , longBody
    , nodeId
    , prCheckout
    , pull
    , pullFile
    , pullFrom
    , rejectedWrite
    , repository
    , root
    , scratchPattern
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
    , finishExitHelp
    , openExitHelp
    , openRequests
    , pullStateFileHelp
    , readyExitHelp
    , readyRequests
    , updateExitHelp
    , updateRequests
    , updateStateFileHelp
    )
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake
    ( FakeCall (..)
    , FakeCheckout (..)
    , ListedOpenPullsFromHeadData (..)
    , World (..)
    , emptyWorld
    , isGitHubCall
    , runFake
    , runFilesFake
    , runGitFake
    , runLogCollect
    )
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files)
import AgentSessionTools.Git
    ( Git
    , GitExitedData (..)
    , GitFailure (..)
    , GitRead (..)
    , defaultBaseRef
    , fetchBranchesRequests
    )
import AgentSessionTools.Git.Push (pushBranchRequests)
import AgentSessionTools.GitHub.Effect.Activity (getBranchesRequests)
import AgentSessionTools.GitHub.Effect.PullWrites (runPullWritesDryRun)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, getFilesRequests, pullFilesPath, pullsPath)
import AgentSessionTools.GitHub.Failure (ApiFailure (..), RejectedCode (..), RejectedError (..), RejectedWrite)
import AgentSessionTools.GitHub.Fake (runPullWritesFake, runPullsFake)
import AgentSessionTools.GitHub.Issue (IssueNumber (..))
import AgentSessionTools.GitHub.Pull (FileStatus (..), PullFile, PullHead (..), PullRequest (..), PullState (..), Title)
import AgentSessionTools.GitHub.Types
    ( Branch
    , MergeStateStatus (..)
    , MergeableState (..)
    , PullNumber (..)
    , Readiness (..)
    , Seconds (..)
    , Sha (unSha)
    , Url (..)
    , graphqlPath
    , parseNonZeroExit
    )
import AgentSessionTools.GitHub.Write (WriteMethod (..), WriteMode (Post), WriteRequest (..), writeRequestLine)
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Log (Log)
import AgentSessionTools.Private (Hit (..), attributionTrailer, everyTerm)
import AgentSessionTools.Process (ProcessFailure (..))
import AgentSessionTools.Pull.Body (BodyInput (..), CurrentInput (..), currentBody, replacePullBody)
import AgentSessionTools.Pull.Failure (PullError (..), pullErrorExit)
import AgentSessionTools.Pull.Files (FilesInput (..), listFiles)
import AgentSessionTools.Pull.Finish.Types qualified as Finish
import AgentSessionTools.Pull.Open (OpenInput (..), openBase, openPull)
import AgentSessionTools.Pull.Ready (ReadyInput (..), readyPull)
import AgentSessionTools.Pull.State (SavedBody (..), pullStateCodec, pullStateFile, updateStateFile)
import AgentSessionTools.Pull.Types
    ( BodyRefusal (..)
    , BranchNotPushedData (..)
    , OpenRefusal (..)
    , PullAlreadyOpenData (..)
    , PullBodyCurrentReport (..)
    , PullBodyReport (..)
    , PullFilesReport (..)
    , PullOpenReport (..)
    , PullReadyReport (..)
    , ReadBackField (..)
    , ReadyRefusal (..)
    , SavedBodyStanding (..)
    , TextLocation (..)
    , TextRefusal (..)
    , TextRefusedData (..)
    , WrittenPull (..)
    , bodyLimit
    , currentBodyShown
    , pullBodyCurrentExit
    , pullBodyExit
    , pullBodyRefusalExit
    , pullFilesExit
    , pullOpenExit
    , pullOpenRefusalExit
    , pullReadyExit
    , pullReadyRefusalExit
    )
import AgentSessionTools.Pull.Update.Types
    ( MergeRanData (..)
    , NoMergeBaseData (NoMergeBaseData)
    , PullUpdateError (..)
    , PullUpdateReport (PullUpdateReport)
    , PullUpdated (PullUpdated)
    , RefusedPull (RefusedPull)
    , UpdateFailure (..)
    , UpdateOutcome (..)
    , UpdateRefusal (..)
    , UpdateWrite (..)
    , pullUpdateErrorExit
    , pullUpdateExit
    , pullUpdateRefusalExit
    )
import AgentSessionTools.Render
    ( renderPullBody
    , renderPullBodyCurrent
    , renderPullFiles
    , renderPullOpen
    , renderPullReady
    )
import AgentSessionTools.ScratchFiles (ScratchFile (..))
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
        report @?= OpenNotSent {request = postRequest openBody}
        exitCode (pullOpenExit report) @?= exitCode Done
        assertGolden "pr-open-dry-run.json" report
        -- The JSON form carries the request under the key the help names, the verb as sent.
        requestPath report @?= Just "/repos/example-org/example-repo/pulls"
        requestVerb report @?= Just "POST"
        calls @?= [listedFromTopic]
        Map.lookup (stateFileOf 7) after.disk @?= Nothing
        let (refused, _, _) = dryOpenOn (worldWith $ bodyOnDisk "see secret-host\n") anOpen
        refusals <- assertRight refused >>= assertLeft
        length refusals @?= 1
    , testCase "GitHub rejecting the post (a 422) is a rejected write, exit 3: sent once, nothing read back" $ do
        let rejected = Rejected rejectedOpen
            refusing = world {failOn = \call -> if call == PostedPull topic then Just rejected else Nothing}
            (result, after, calls) = openOn refusing anOpen
        result @?= Left (PullWriteFailed rejected)
        exitCode (pullErrorExit $ PullWriteFailed rejected) @?= exitCode Refused
        calls @?= [listedFromTopic, PostedPull topic]
        Map.lookup (stateFileOf 7) after.disk @?= Nothing
    , testCase "a 503 on the post is not sent again and exits 6: the write may have landed" $ do
        let failing = world {failOn = \call -> if call == PostedPull topic then Just (ServerError 503) else Nothing}
            (result, _, calls) = openOn failing anOpen
        result @?= Left (PullWriteFailed $ ServerError 503)
        exitCode (pullErrorExit $ PullWriteFailed $ ServerError 503) @?= exitCode Unreachable
        filter (== PostedPull topic) calls @?= [PostedPull topic]
    , testCase "a read-back with another title names the title; one closed with another title and body names three" $ do
        let decoy = pullFrom 7 topic headA Ready "Another title" "A description.\n\nWith two paragraphs."
            (result, after, _) = openOn (reading 7 [decoy]) anOpen
        result @?= Left (ReadBackDiffered $ ReadBackTitle :| [])
        exitCode (pullErrorExit $ ReadBackDiffered $ ReadBackTitle :| []) @?= exitCode ReadBackDiffers
        -- Nothing is saved when the read-back differs.
        Map.lookup (stateFileOf 7) after.disk @?= Nothing
        let closed = pull 7 "example-user" Closed headA MergeableUnknown
            (three, _, _) = openOn (reading 7 [closed]) anOpen
        three @?= Left (ReadBackDiffered $ ReadBackState :| [ReadBackTitle, ReadBackBody])
    , testCase "a read-back with another head commit names the head alone; one into another base, the base alone" $ do
        let movedHead = pullFrom 7 topic headB Ready "Add the thing" "A description.\n\nWith two paragraphs."
            (moved, _, _) = openOn (reading 7 [movedHead]) anOpen
        moved @?= Left (ReadBackDiffered $ ReadBackHead :| [])
        let rebased = pullAt Open (branch "release") headA "A description.\n\nWith two paragraphs."
            (elsewhere, _, _) = openOn (reading 7 [rebased]) anOpen
        elsewhere @?= Left (ReadBackDiffered $ ReadBackBase :| [])
    , testCase "the state file the disk refuses after the post is PullStateUnusable, exit 6" $ do
        let refused = world {writeRefused = \path -> if path == stateFileOf 7 then Just NoPermission else Nothing}
            (result, _, calls) = openOn refused anOpen
        result @?= Left (PullStateUnusable $ StateFailure (stateFileOf 7) $ StateUnwritable NoPermission)
        calls @?= [listedFromTopic, PostedPull topic, GotPull $ PullNumber 7]
    ]


-- | @pr open@ refusing, each refusal beside the case that passes (the
-- control: the case that passes, so the rule fires on the fault alone).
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
    , testCase "the attribution trailer in the body, spelled independently, is found by the built-in term" $ do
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
        NE.toList refusals @?= [HeadDetached headA]
        calls @?= []
    , testCase "a branch never pushed, and one pushed at another commit: refused with both sides' commits" $ do
        never <- refusalsOf (checkoutWith $ \held -> held {remoteBranches = Map.empty}) anOpen
        never @?= [BranchNotPushed BranchNotPushedData {branch = topic, localHead = headA, remoteHead = Nothing}]
        elsewhere <- refusalsOf (checkoutWith $ \held -> held {remoteBranches = Map.fromList [(topic, headB)]}) anOpen
        elsewhere @?= [BranchNotPushed BranchNotPushedData {branch = topic, localHead = headA, remoteHead = Just headB}]
    , testCase "a pull request open from the branch already: refused with its number and whether its body is saved" $ do
        let (result, _, calls) = openOn alreadyOpen anOpen
        refusals <- assertRight result >>= assertLeft
        NE.toList refusals
            @?= [PullAlreadyOpen PullAlreadyOpenData {number = PullNumber 6, savedBodyStanding = NoBodySaved}]
        calls @?= [listedFromTopic]
        -- With #6's body saved here, the refusal says so, and the next command replaces it from the file.
        saved6 <- refusalsOf (alreadyOpen `savedFor` 6) anOpen
        saved6 @?= [PullAlreadyOpen PullAlreadyOpenData {number = PullNumber 6, savedBodyStanding = BodySaved}]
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
                , PullAlreadyOpen PullAlreadyOpenData {number = PullNumber 6, savedBodyStanding = NoBodySaved}
                ]
        exitCode (pullOpenRefusalExit $ NE.fromList refusals) @?= exitCode Refused
    , testCase
        ( "a scratch file the branch adds against origin/<base>: refused with its path and pattern, nothing"
            <> " posted; the same branch passes with no pattern (control)"
        )
        $ do
            let (result, _, calls) = openOn scratchWorld scratchOpen
            refusals <- assertRight result >>= assertLeft
            NE.toList refusals
                @?= [ScratchFileAdded ScratchFile {path = "msg2.txt", matchedBy = scratchPattern "msg*.txt"}]
            exitCode (pullOpenRefusalExit refusals) @?= exitCode Refused
            assertEqual "nothing posted when a scratch file is refused" [listedFromTopic] calls
            passes scratchWorld anOpen
    , testCase "the merge base is the one with origin/<base>, the base the open targets" $ do
        -- The world holds a merge base for origin/main alone, so an open into release finds none.
        refusals <- refusalsOf scratchWorld $ scratchOpenInto $ branch "release"
        assertEqual
            "an open into release, with no merge base here, is refused as such"
            [NoMergeBase $ branch "release"]
            refusals
    , testCase "with no scratch pattern the added files are not read: a world that would fail the read opens" $ do
        let failing = checkoutWith $ \held -> held {bases = scratchBases, addedFiles = Map.empty}
        passes failing anOpen
        -- The control: with patterns, the same world fails the read.
        let (result, _, _) = openOn failing scratchOpen
        failure <- assertLeft result
        assertEqual "the read is made when there are patterns" (PullGitFailed $ noAddedFiles headB) failure
    , testCase
        ( "with scratch patterns and no merge base with origin/<base>: the one NoMergeBase refusal, no file of"
            <> " HEAD called a scratch file, no file listed and nothing posted; with no pattern it opens (control)"
        )
        $ do
            -- HEAD's tree holds the base's own keep.patch; with no merge base it cannot be told from the base's.
            let unfetched = checkoutWith $ \held -> held {addedFiles = Map.fromList [(Nothing, ["keep.patch"])]}
                (result, _, calls) = openOn unfetched scratchOpen
            refusals <- assertRight result >>= assertLeft
            assertEqual "the one refusal names the base" [NoMergeBase $ branch "main"] (NE.toList refusals)
            exitCode (pullOpenRefusalExit refusals) @?= exitCode Refused
            assertEqual "nothing posted" [listedFromTopic] calls
            passes unfetched anOpen
    , testCase "a body file that is not there is the call's error, exit 2; one the disk refuses, 6" $ do
        let (missing, _, _) = openOn world $ openWith (title "Add the thing") "/work/none.md" Ready
        missing @?= Left (PullFileUnread $ FileFailure "/work/none.md" Missing)
        exitCode (pullErrorExit $ PullFileUnread $ FileFailure "/work/none.md" Missing) @?= exitCode UsageError
        exitCode (pullErrorExit $ PullFileUnread $ FileFailure "/work/none.md" NoPermission) @?= exitCode Unreachable
    ]
  where
    inTitle refusal = OpenTextRefused TextRefusedData {location = InTitle, refusal}
    inBody refusal = OpenTextRefused TextRefusedData {location = InBody, refusal}
    passes held input = do
        let (result, _, _) = openOn held input
        _ <- assertRight result >>= assertRight
        pure ()
    -- The fake git's failure for a merge base its map lacks.
    noAddedFiles baseSha =
        GitExited
            GitExitedData
                { read = ReadAddedFiles
                , code = fromMaybe (error "128 is nonzero") $ parseNonZeroExit 128
                , line = "fatal: the fake holds no added files against " <> baseSha.unSha
                }
    -- The merge base of HEAD with origin/main: commit b.
    scratchBases = Map.fromList [(defaultBaseRef $ Just $ branch "main", headB)]
    -- The main world whose branch adds a second draft, msg2.txt, and src/a.hs against main's merge base.
    scratchWorld =
        checkoutWith $ \held ->
            held {bases = scratchBases, addedFiles = Map.fromList [(Just headB, ["src/a.hs", "msg2.txt"])]}
    scratchOpen = scratchOpenInto $ branch "main"
    -- The main open into the base, with two scratch patterns; built whole, since the fields are shared.
    scratchOpenInto into =
        OpenInput
            { repository
            , root
            , title = title "Add the thing"
            , bodyFile = bodyPath
            , base = into
            , readiness = Ready
            , terms = everyTerm [[term "secret-host"]]
            , stateDir
            , scratch = [scratchPattern "msg*.txt", scratchPattern "*.patch"]
            }


-- | @pr ready@.
readyTests :: [TestTree]
readyTests =
    [ testCase "a draft of ours: marked ready, read back as ready; golden; the search, the mutation, the read-back" $ do
        let (result, after, calls) = readyOn draftWorld aReady
        report <- assertRight result >>= assertRight
        report @?= MarkedReady (written7 Ready)
        exitCode (pullReadyExit report) @?= exitCode Done
        assertGolden "pr-ready.json" report
        calls @?= [ListedMyOpenPulls, PostedReady $ nodeId "NODE_7", GotPull $ PullNumber 7]
        length (filter isGitHubCall calls) @?= readyRequests
        fmap (map (.readiness)) (Map.lookup repository after.pulls) @?= Just [Ready]
    , testCase "not among the logged-in user's open pull requests (not ours, or merged): NotOurs, nothing posted" $ do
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
        request <- case report of
            ReadyNotSent {request} -> pure request
            other -> assertFailure $ "expected the request, got " <> show other
        request.path @?= graphqlPath
        request.body @?= Aeson.object ["id" .= ("NODE_7" :: Text)]
        writeRequestLine request @?= "POST /graphql markPullRequestReadyForReview"
        assertGolden "pr-ready-dry-run.json" report
        requestPath report @?= Just "/graphql"
        requestVerb report @?= Just "POST"
        calls @?= [ListedMyOpenPulls]
    , testCase "the mutation still answering a draft, and a read-back still a draft, are the readiness differing" $ do
        let (answered, _, _) = readyOn draftWorld {readyAnswer = Draft} aReady
        answered @?= Left (ReadBackDiffered $ ReadBackReadiness :| [])
        let (readBack, _, _) = readyOn (reading 7 [draft7]) {mine = draftWorld.mine} aReady
        readBack @?= Left (ReadBackDiffered $ ReadBackReadiness :| [])
        -- Both at once name the readiness once.
        let (both, _, _) = readyOn (reading 7 [draft7]) {mine = draftWorld.mine, readyAnswer = Draft} aReady
        both @?= Left (ReadBackDiffered $ ReadBackReadiness :| [])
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
    , testCase "unchanged: the file's body is GitHub's once normalized; nothing posted or read back; the golden" $ do
        let held = (bodyWorld `saved` "Old body.\n") `withFile` bodyOnDisk "Old body.  \n\n"
            (result, after, calls) = bodyOn held aBody
        report <- assertRight result >>= assertRight
        report @?= BodyUnchanged (PullNumber 7)
        exitCode (pullBodyExit report) @?= exitCode Done
        assertGolden "pr-body-unchanged.json" report
        calls @?= [GotPull $ PullNumber 7]
        kept <- savedOn after 7
        kept.body @?= "Old body.\n"
    , testCase "empty once normalized: refused beside the state's refusal, nothing posted; blank lines are empty" $ do
        let (result, _, calls) = bodyOn (bodyWorld `withFile` bodyOnDisk "\n\n  \n") aBody
        result @?= Right (Left $ BodyEmpty :| [BodyNeverRead])
        calls @?= [GotPull $ PullNumber 7]
        let (alone, _, _) = bodyOn ((bodyWorld `saved` "Old body.\n") `withFile` bodyOnDisk "") aBody
        alone @?= Right (Left $ BodyEmpty :| [])
        exitCode (pullBodyRefusalExit $ BodyEmpty :| []) @?= exitCode Refused
    , testCase "replaced and read back as planned; golden; the state holds the new body; read, replace, read-back" $ do
        let (result, after, calls) = bodyOn (bodyWorld `saved` "Old body.\n") aBody
        report <- assertRight result >>= assertRight
        report @?= BodyReplaced (written7 Ready)
        assertGolden "pr-body.json" report
        calls @?= [GotPull $ PullNumber 7, ReplacedBody $ PullNumber 7, GotPull $ PullNumber 7]
        length (filter isGitHubCall calls) @?= bodyRequests
        updated <- savedOn after 7
        updated.body @?= "New body."
    , testCase "a closed pull request's body is replaced and read back as closed: the state read before is planned" $ do
        let closed7 = pullAt Closed (branch "main") headA "Old body.\n"
            held = (bodyWorld {pulls = Map.fromList [(repository, [closed7])]}) `saved` "Old body.\n"
            (result, after, calls) = bodyOn held aBody
        report <- assertRight result >>= assertRight
        report @?= BodyReplaced (written7 Ready)
        calls @?= [GotPull $ PullNumber 7, ReplacedBody $ PullNumber 7, GotPull $ PullNumber 7]
        updated <- savedOn after 7
        updated.body @?= "New body."
    , testCase "--dry-run: the pre-checks run, nothing is posted; golden carries the request" $ do
        let (result, after, calls) = dryBodyOn (bodyWorld `saved` "Old body.\n") aBody
        report <- assertRight result >>= assertRight
        assertGolden "pr-body-dry-run.json" report
        requestPath report @?= Just "/repos/example-org/example-repo/pulls/7"
        requestVerb report @?= Just "PATCH"
        calls @?= [GotPull $ PullNumber 7]
        kept <- savedOn after 7
        kept.body @?= "Old body.\n"
    , testCase "a private term in the file refuses beside the state's refusal: both, in order" $ do
        let (result, _, _) = bodyOn (bodyWorld `withFile` bodyOnDisk "see secret-host\n") aBody
        result
            @?= Right
                ( Left $
                    BodyTextRefused TextRefusedData {location = InBody, refusal = PrivateTermFound hitInFile}
                        :| [BodyNeverRead]
                )
    , testCase "a read-back with another body after the replace names the body; the state keeps the old body" $ do
        let decoy = pullFrom 7 topic headA Ready "Add the thing" "Something else."
            held = reading 7 [current7, decoy] `saved` "Old body.\n"
            (result, after, _) = bodyOn held {pulls = bodyWorld.pulls, disk = held.disk} aBody
        result @?= Left (ReadBackDiffered $ ReadBackBody :| [])
        kept <- savedOn after 7
        kept.body @?= "Old body.\n"
    , testCase "a read-back with another title after the replace names the title; another head commit, the head" $ do
        let retitled = pullFrom 7 topic headA Ready "Another title" "New body."
            (titleDiffers, _, _) = bodyOn (replaced [current7, retitled]) aBody
        titleDiffers @?= Left (ReadBackDiffered $ ReadBackTitle :| [])
        let pushed = pullFrom 7 topic headB Ready "Add the thing" "New body."
            (headDiffers, _, _) = bodyOn (replaced [current7, pushed]) aBody
        headDiffers @?= Left (ReadBackDiffered $ ReadBackHead :| [])
    , testCase "a read-back into another base after the replace names the base; a draft read back ready, readiness" $ do
        let rebased = pullAt Open (branch "release") headA "New body."
            (baseDiffers, _, _) = bodyOn (replaced [current7, rebased]) aBody
        baseDiffers @?= Left (ReadBackDiffered $ ReadBackBase :| [])
        -- The readiness read before the write is planned: a draft's body replaced must read back a draft.
        let draftCurrent7 = pullFrom 7 topic headA Draft "Add the thing" "Old body.\n"
            readied = pullFrom 7 topic headA Ready "Add the thing" "New body."
            (readinessDiffers, _, _) = bodyOn (replaced [draftCurrent7, readied]) aBody
        readinessDiffers @?= Left (ReadBackDiffered $ ReadBackReadiness :| [])
    , testCase "a draft's body replaced and read back a draft is as planned: the readiness read before is the plan" $ do
        -- The write's own reply is not compared (a REST write answers no readiness of its own): a draft stays one.
        let draftCurrent7 = pullFrom 7 topic headA Draft "Add the thing" "Old body.\n"
            draftReplaced = pullFrom 7 topic headA Draft "Add the thing" "New body."
            (result, after, _) = bodyOn (replaced [draftCurrent7, draftReplaced]) aBody
        report <- assertRight result >>= assertRight
        report @?= BodyReplaced (written7 Draft)
        updated <- savedOn after 7
        updated.body @?= "New body."
    , testCase "--current: the body as GitHub holds it, exact, and saved verbatim; goldens; one read" $ do
        let held = bodyWorld {pulls = Map.fromList [(repository, [twoLinesWithReturns7])]}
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
    , testCase "a number GitHub does not have is NotFound at the files path, a read's failure, a usage error" $ do
        let (result, _, _) = filesOn filesWorld FilesInput {repository, number = PullNumber 8}
        result @?= Left (PullReadFailed $ NotFound $ pullFilesPath repository $ PullNumber 8)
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
        renderPullOpen (Opened $ written7 Draft) @?= "OK: opened #7 draft " <> commitBaseUrl <> "\n"
        T.lines (renderPullOpen OpenNotSent {request = postRequest openBody})
            @?= ["OK: dry run, nothing sent", "request: POST /repos/example-org/example-repo/pulls"]
    , testCase "ready and body: the same five facts after their verb; the mutation's request line names it" $ do
        renderPullReady (MarkedReady $ written7 Ready)
            @?= "OK: marked ready: #7 ready " <> headA.unSha <> " into main " <> url7 <> "\n"
        -- The mutation's request, as the dry run answers it.
        let (dry, _, _) = dryReadyOn draftWorld aReady
        notSent <- assertRight dry >>= assertRight
        T.lines (renderPullReady notSent)
            @?= ["OK: dry run, nothing sent", "request: POST /graphql markPullRequestReadyForReview"]
        renderPullBody (BodyReplaced $ written7 Draft)
            @?= "OK: body replaced: #7 draft " <> headA.unSha <> " into main " <> url7 <> "\n"
        renderPullBody (BodyUnchanged $ PullNumber 7) @?= "OK: the body of #7 is unchanged; nothing sent\n"
        T.lines
            (renderPullBody ReplaceNotSent {request = (postRequest $ Aeson.object []) {method = RestPatch}})
            @?= ["OK: dry run, nothing sent", "request: PATCH /repos/example-org/example-repo/pulls"]
    , testCase "--current: the verdict counts the lines; the body indented, a line end's return dropped, a control" $ do
        let text = renderPullBodyCurrent $ currentOf "Line one.\r\nLi\rne two.\r\n"
        assertVerdictAscii text
        T.lines text @?= ["OK: the body of #7 read, 2 lines, saved", "    Line one.", "    Li?ne two."]
        assertNotContains "\r" text
        renderPullBodyCurrent PullBodyCurrentReport {number = PullNumber 7, body = ""}
            @?= "OK: the body of #7 read, 0 lines, saved\n"
    , testCase "--current: a long body is cut on a line boundary; the lines left out counted, the state file named" $ do
        -- Each line prints as four spaces, 96 characters and a newline: 101; the cut lands on a line boundary.
        let line = T.replicate 96 "x"
            body = T.intercalate "\n" $ replicate 300 line
            text = renderPullBodyCurrent $ currentOf body
            printed = T.lines text
            shown = length printed - 2
        take 1 printed @?= ["OK: the body of #7 read, 300 lines, saved"]
        assertLastLine "the 102 lines left out are in pulls/7.json under the state dir, and under --json" text
        shown @?= 198
        shown * 101 <= currentBodyShown @? "the block printed stays within the limit"
        (shown + 1) * 101 > currentBodyShown @? "one more line would pass it"
        -- A body within the limit prints whole, with no closing line.
        assertLastLine ("    " <> line) $ renderPullBodyCurrent $ currentOf $ T.intercalate "\n" $ replicate 100 line
    , testCase "--current: the first line counts too; a block landing on the limit prints whole, one more is cut" $ do
        -- A first line past the limit is left out like any other, so nothing of the body prints.
        T.lines (renderPullBodyCurrent $ currentOf $ T.replicate (currentBodyShown + 1) "x")
            @?= [ "OK: the body of #7 read, 1 line, saved"
                , "the 1 line left out is in pulls/7.json under the state dir, and under --json"
                ]
        -- Printed lines summing to the limit exactly print whole: 200 lines of 95 characters, 100 printed each.
        let line = T.replicate 95 "x"
            exact = renderPullBodyCurrent $ currentOf $ T.intercalate "\n" $ replicate 200 line
        length (T.lines exact) @?= 201
        assertLastLine ("    " <> line) exact
        assertLastLine "the 1 line left out is in pulls/7.json under the state dir, and under --json" $
            renderPullBodyCurrent $
                currentOf $
                    T.intercalate "\n" $
                        replicate 201 line
    , testCase "--current: one character over the limit cuts the line carrying it: 199 lines of 95, then one of 96" $ do
        -- The 199 print at 100 each, 19,900; the last, at 101 (four spaces, 96 and the newline), would make 20,001.
        let line = T.replicate 95 "x"
            text = renderPullBodyCurrent $ currentOf $ T.intercalate "\n" $ replicate 199 line <> [T.replicate 96 "x"]
            printed = T.lines text
        199 * 100 + 101 @?= currentBodyShown + 1
        take 1 printed @?= ["OK: the body of #7 read, 200 lines, saved"]
        length printed @?= 201
        drop 199 printed
            @?= ["    " <> line, "the 1 line left out is in pulls/7.json under the state dir, and under --json"]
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
        -- The error exits are every PullError's through the enumeration below, less the universal 2 and 6.
        let errorExits = filter (`notElem` [UsageError, Unreachable]) $ map (pullErrorExit . fst) everyPullError
            openExits =
                [pullOpenExit $ Opened $ written7 Ready, pullOpenRefusalExit $ HeadDetached headA :| []] <> errorExits
            readyExits = [pullReadyExit $ MarkedReady $ written7 Ready, pullReadyRefusalExit NotOurs] <> errorExits
            bodyExits =
                [ pullBodyExit $ BodyUnchanged $ PullNumber 7
                , pullBodyCurrentExit PullBodyCurrentReport {number = PullNumber 7, body = ""}
                , pullBodyRefusalExit $ BodyNeverRead :| []
                ]
                    <> errorExits
        sort (nub $ map exitCode openExits) @?= sort (map (exitCode . fst) openExitHelp)
        sort (nub $ map exitCode readyExits) @?= sort (map (exitCode . fst) readyExitHelp)
        sort (nub $ map exitCode bodyExits) @?= sort (map (exitCode . fst) bodyExitHelp)
        [exitCode $ pullFilesExit PullFilesReport {number = PullNumber 7, files = []}]
            @?= map (exitCode . fst) filesExitHelp
    , testCase "every PullError through pullErrorExit: a refused write 3, a failed write by its failure, the rest" $
        mapM_
            (\(failure, expected) -> assertEqual (show failure) (exitCode expected) $ exitCode $ pullErrorExit failure)
            everyPullError
    , testCase "the help's state file is the path rule's: pulls/<pr>.json under the state dir" $ do
        pullStateFile (StateDir "/s") (PullNumber 7) @?= "/s/pulls/7.json"
        let relative = T.unpack $ T.replace "<pr>" "7" $ T.pack pullStateFileHelp
        "/s" </> relative @?= pullStateFile (StateDir "/s") (PullNumber 7)
    , testCase "the request constants: open 3, ready 3, body 3 and 1 under --current, files 1" $
        (openRequests, readyRequests, bodyRequests, bodyCurrentRequests, filesRequests) @?= (3, 3, 3, 1, 1)
    , testCase "update's exits are its help's list: an outcome done or failed, a refusal, a failure after a merge" $ do
        -- Pull.UpdateTest runs the command to each of these; a failure before a merge, a push or a save is the
        -- universal 2 or 6.
        let main = branch "main"
            one outcome = PullUpdateReport Post [PullUpdated (PullNumber 7) outcome]
            gitLost = UpdateGitFailed $ GitUnavailable $ ProgramNotFound "git"
            updateExits =
                [ pullUpdateExit $ one $ Skipped MergeClean
                , pullUpdateExit $ one $ NoMergeBaseHere $ NoMergeBaseData main "/w"
                , pullUpdateRefusalExit $ RefusedPull (PullNumber 7) (NoWorktree main) :| []
                , pullUpdateErrorExit
                    PullUpdateError
                        { failure = gitLost
                        , writes = [FetchRan (main :| []), MergeRan MergeRanData {number = PullNumber 7, branch = main}]
                        , report = Nothing
                        }
                ]
        map exitCode updateExits @?= map (exitCode . fst) updateExitHelp
    , testCase "finish's exits are its help's list, both ways: done, kept, a refusal, a failure after a write" $ do
        -- Pull.FinishTest runs the command to each of these; a failure before any write is the universal 2 or
        -- 6, or 3 for GitHub refusing the first issue write, which the refusal's 3 stands for here.
        let commit = fullSha "d1"
            entry outcome =
                Finish.PullFinishEntry
                    { number = PullNumber 7
                    , base = branch "main"
                    , head = branch "topic"
                    , mergeProof = Finish.MergeOnBase commit
                    , branchProof = Finish.BranchCarried commit
                    , worktree = Finish.NoWorktree
                    , copies = Nothing
                    , ignored = []
                    , baseMove = Finish.BaseUnchanged commit
                    , remoteHead = Finish.HeadGone
                    , outcome
                    }
            report outcome =
                Finish.PullFinishReport
                    { mode = Post
                    , mainCheckout = "/w"
                    , pulls = entry outcome :| []
                    , issueTicks = []
                    , partOfWithoutTicks = []
                    , workingDirectoryRemoved = False
                    }
            finishExits =
                [ Finish.pullFinishExit $ report Finish.OutcomeDone
                , Finish.pullFinishExit $ report $ Finish.OutcomeKept Finish.KeptByMergeProof
                , Finish.pullFinishRefusalExit $
                    Finish.PullFinishRefusedPull {number = PullNumber 7, refusal = Finish.PullStillOpen} :| []
                , Finish.pullFinishErrorExit
                    Finish.PullFinishError
                        { failure = Finish.PullFinishTickReadBack $ IssueNumber 34
                        , writes = [Finish.TicksWritten $ IssueNumber 34]
                        , cd = Nothing
                        }
                ]
        map exitCode finishExits @?= map (exitCode . fst) finishExitHelp
    , testCase "update's state file in the help is the path rule's: updates/<pr>.json under the state dir" $ do
        let held = updateStateFile (StateDir "/s") (PullNumber 7)
        held @?= "/s/updates/7.json"
        "/s" </> T.unpack (T.replace "<pr>" "7" $ T.pack updateStateFileHelp) @?= held
    , testCase "update's request count: its read, the fetch and the push, the three Pull.UpdateTest counts" $
        updateRequests @?= getBranchesRequests + fetchBranchesRequests + pushBranchRequests
    , testCase "the body limit is 65536, as community captures of the API's refusal spell it" $
        bodyLimit @?= 65536
    , testCase "the base: --base when given, else the profile's default-base, else nothing" $ do
        openBase (Just $ branch "given") (Just $ branch "main") @?= Just (branch "given")
        openBase Nothing (Just $ branch "main") @?= Just (branch "main")
        openBase Nothing Nothing @?= Nothing
    ]
  where
    -- Every PullError constructor with the exit it stands for.
    everyPullError =
        [ (PullReadFailed challenged, Unreachable)
        , (PullReadFailed $ NotFound $ pullsPath repository, UsageError)
        , (PullWriteFailed challenged, Refused)
        , (PullWriteFailed $ Rejected rejectedOpen, Refused)
        , (PullWriteFailed $ GraphQLErrors ["Pull request is not a draft."], Refused)
        , -- A write GitHub would not take: the path not found is the caller's, 2; a rate limit 6.
          (PullWriteFailed $ NotFound $ pullsPath repository, UsageError)
        , (PullWriteFailed $ RateLimited $ Seconds 9, Unreachable)
        , (PullWriteFailed $ ServerError 502, Unreachable)
        , (ReadBackDiffered $ ReadBackState :| [], ReadBackDiffers)
        , (PullGitFailed $ GitUnavailable $ ProgramNotFound "git", Unreachable)
        , (PullFileUnread $ FileFailure "/f" Missing, UsageError)
        , (PullFileUnread $ FileFailure "/f" NoPermission, Unreachable)
        , (PullStateUnusable $ StateFailure "/s" $ StateUnwritable NoPermission, Unreachable)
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
bodyOn held input = onFakes held $ runPullWritesFake $ replacePullBody input


-- | Replace a body on a world through the pull writes that send nothing.
dryBodyOn :: World -> BodyInput -> Ran (Either PullError (Either (NonEmpty BodyRefusal) PullBodyReport))
dryBodyOn held input = onFakes held $ runPullWritesDryRun $ replacePullBody input


-- | The request a dry-run report carries, read from its JSON form by
-- the key the help names: its path.
requestPath :: (Aeson.ToJSON report) => report -> Maybe Text
requestPath = requestField "path"


-- | The verb of the request a dry-run report carries, as its JSON form
-- spells it.
requestVerb :: (Aeson.ToJSON report) => report -> Maybe Text
requestVerb = requestField "method"


-- | A text field of the @request@ object in a report's JSON form.
requestField :: (Aeson.ToJSON report) => Aeson.Key -> report -> Maybe Text
requestField key report = case Aeson.toJSON report of
    Aeson.Object fields -> case KeyMap.lookup "request" fields of
        Just (Aeson.Object request) -> case KeyMap.lookup key request of
            Just (Aeson.String text) -> Just text
            _ -> Nothing
        _ -> Nothing
    _ -> Nothing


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
written7 :: Readiness -> WrittenPull
written7 readiness =
    WrittenPull {number = PullNumber 7, readiness, headSha = headA, base = branch "main", url = Url url7}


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


-- | A 422 on the open, as GitHub rejects a write: one error with its
-- own message.
rejectedOpen :: RejectedWrite
rejectedOpen =
    rejectedWrite (pullsPath repository) 422 "Validation Failed" [(codedError CodeCustom) {message = Just "m"}]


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
openWith titleText bodyFile readiness =
    OpenInput
        { repository
        , root
        , title = titleText
        , bodyFile
        , base = branch "main"
        , readiness
        , terms = everyTerm [[term "secret-host"]]
        , stateDir
        , scratch = []
        }


-- | The main open: the title @Add the thing@, the body file, ready.
anOpen :: OpenInput
anOpen = openWith (title "Add the thing") bodyPath Ready


-- | The listing the open makes: from @topic@ into main.
listedFromTopic :: FakeCall
listedFromTopic = ListedOpenPullsFromHead ListedOpenPullsFromHeadData {headBranch = topic, base = branch "main"}


-- | A world with the body of the pull request saved as read, under the
-- number.
savedFor :: World -> Int -> World
savedFor held number =
    held
        { disk =
            Map.insert
                (stateFileOf number)
                (LBS.toStrict $ encodeStateFile pullStateCodec $ SavedBody "Other body.")
                held.disk
        }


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
twoLinesWithReturns7 :: PullRequest
twoLinesWithReturns7 = pullFrom 7 topic headA Ready "Add the thing" "Line one.\r\nLine two.\r\n"


-- | The body world with pull request 7's successive reads scripted, the
-- body saved as the first read's.
replaced :: [PullRequest] -> World
replaced scripted = (reading 7 scripted) {pulls = bodyWorld.pulls, disk = (bodyWorld `saved` "Old body.\n").disk}


-- | Pull request 7 titled @Add the thing@, at the state, into the base,
-- at the commit, with the body; built whole, since the fields are
-- shared across records.
pullAt :: PullState -> Branch -> Sha -> Text -> PullRequest
pullAt state base sha body =
    PullRequest
        { number = PullNumber 7
        , state
        , head = PullHead {branch = topic, sha}
        , base
        , title = "Add the thing"
        , body
        , readiness = Ready
        , mergeable = MergeableUnknown
        , author = login "example-user"
        , url = Url url7
        }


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
        , stateDir
        }


-- | What @--current@ reads: pull request 7.
aCurrent :: CurrentInput
aCurrent = CurrentInput {repository, number = PullNumber 7, stateDir}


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
commitBaseUrl :: Text
commitBaseUrl = headA.unSha <> " into main " <> url7


-- | A world holding pull request 7's files and nothing else.
filesWorld :: World
filesWorld = emptyWorld {pullFiles = Map.fromList [((repository, PullNumber 7), heldFiles)]}
