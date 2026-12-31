{- | The Pulls, Activity, Runs, RunWrites, Issues and IssueWrites effects' GitHub interpreters
against a local server laid out as GitHub's API is, answering with the
recorded replies, and the fakes with the same world, for the same
program: equal results. Each operation's requests are counted against
the constant beside it; the log's download, which leaves the API path,
is counted apart and checked to carry no token.
-}
module AgentSessionTools.GitHub.EffectsTest
    ( tests
    ) where

import Control.Monad (join)
import Data.Aeson (Key, Value (..), eitherDecode, object, (.=))
import Data.Aeson.Types (Parser, parseEither)
import Data.Functor (void)
import Data.List (sort)
import Data.Maybe (fromMaybe, isJust)
import Effectful (Eff, IOE, runEff, runPureEff, (:>))
import Effectful.State.Static.Local (State)
import Network.HTTP.Types (HeaderName, status200, status201, status302, status404, status422)
import Network.Wai (Response, responseLBS)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

import Data.Aeson qualified as Aeson
import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString.Char8 qualified as BC
import Data.ByteString.Lazy qualified as LBS
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertRight)
import AgentSessionTools.Build
    ( branch
    , challenged
    , codedError
    , fullSha
    , login
    , pull
    , rejectedWrite
    , repository
    , summary
    , summaryWith
    , title
    , utc
    )
import AgentSessionTools.Clock (Clock)
import AgentSessionTools.Fake
    ( FakeCall (..)
    , FakeCheckout (..)
    , GotActivityData (..)
    , ListedOpenPullsFromHeadData (..)
    , ListedWorkflowRunsData (..)
    , World (..)
    , emptyWorld
    , fakeCheckout
    , runClockFake
    , runFake
    , runLogCollect
    )
import AgentSessionTools.Fixture
    ( Handler
    , Recorded (..)
    , atData
    , fixtureFile
    , fixtureStart
    , jsonReply
    , queryOf
    , testClient
    , withFixture
    )
import AgentSessionTools.GitHub.Activity
    ( Comment (..)
    , Conversation (..)
    , HeadChecks (..)
    , PullActivity (..)
    , PullBranches (..)
    )
import AgentSessionTools.GitHub.Checks (JobId (..), RunAttempt (..), RunId (..), WorkflowId (..))
import AgentSessionTools.GitHub.Client (Client)
import AgentSessionTools.GitHub.Effect.Activity
    ( Activity
    , getActivity
    , getActivityRequests
    , getBranches
    , getBranchesRequests
    , getChecks
    , getChecksRequests
    , getConversation
    , getConversationRequests
    , runActivityGitHub
    )
import AgentSessionTools.GitHub.Effect.IssueWrites
    ( IssueWrites
    , replaceIssueBody
    , replaceIssueBodyRequests
    , runIssueWritesFor
    , runIssueWritesGitHub
    )
import AgentSessionTools.GitHub.Effect.Issues (Issues, getIssue, getIssueRequests, issuePath, runIssuesGitHub)
import AgentSessionTools.GitHub.Effect.PullWrites
    ( PullWrites
    , createPull
    , createPullRequests
    , markReady
    , markReadyRequests
    , replaceBody
    , replaceBodyRequests
    , runPullWritesFor
    , runPullWritesGitHub
    )
import AgentSessionTools.GitHub.Effect.Pulls
    ( Pulls
    , getFiles
    , getFilesRequests
    , getPull
    , getPullRequests
    , getPullWithMerge
    , getPullWithMergeRequests
    , listMyOpenPulls
    , listMyOpenPullsRequests
    , listOpenPullsFromHead
    , listOpenPullsFromHeadRequests
    , pullFilesPath
    , pullPath
    , runPullsGitHub
    )
import AgentSessionTools.GitHub.Effect.RunWrites
    ( RunWrites
    , rerunJob
    , rerunJobRequests
    , runRunWritesFor
    , runRunWritesGitHub
    )
import AgentSessionTools.GitHub.Effect.RunWrites qualified as RunWrites
import AgentSessionTools.GitHub.Effect.Runs
    ( Runs
    , getJob
    , getJobLog
    , getJobLogRequests
    , getJobRequests
    , getRun
    , getRunRequests
    , listRunJobs
    , listRunJobsRequests
    , listWorkflowRuns
    , listWorkflowRunsRequests
    , runRunsGitHub
    )
import AgentSessionTools.GitHub.Effect.Runs qualified as Runs
import AgentSessionTools.GitHub.Failure
    ( ApiFailure (..)
    , EntryCounts (..)
    , PageCounts (..)
    , PagingProblem (..)
    , RejectedCode (..)
    , RejectedError (..)
    )
import AgentSessionTools.GitHub.Fake
    ( runActivityFake
    , runIssueWritesFake
    , runIssuesFake
    , runPullWritesFake
    , runPullsFake
    , runRunWritesFake
    , runRunsFake
    )
import AgentSessionTools.GitHub.Internal.Http.Paging (Connection (..))
import AgentSessionTools.GitHub.Internal.Wire
    ( SearchPage (..)
    , decodeIssue
    , decodePull
    , decodePullSummary
    , decodePullWithMerge
    , decodeSearchPage
    , readyMutation
    )
import AgentSessionTools.GitHub.Internal.Wire.Activity (ActivityReply (..), activityOf, decodeActivityReply)
import AgentSessionTools.GitHub.Internal.Wire.Branches (decodeBranchesReply)
import AgentSessionTools.GitHub.Internal.Wire.Checks (ChecksReply (..), decodeChecksReply)
import AgentSessionTools.GitHub.Internal.Wire.Conversation (ConversationReply (..), decodeConversationReply)
import AgentSessionTools.GitHub.Internal.Wire.Runs
    ( decodeJob
    , decodeJobLog
    , decodeRunJobsPage
    , decodeWorkflowRun
    , decodeWorkflowRunsPage
    )
import AgentSessionTools.GitHub.Issue (Issue (..), IssueNumber (..))
import AgentSessionTools.GitHub.Pull
    ( FileStatus (..)
    , NewPull (..)
    , PullFile (..)
    , PullHead (..)
    , PullHeadRepository (..)
    , PullMergeState (..)
    , PullRequest (..)
    , PullState (..)
    , PullSummary (..)
    , PullWithMerge (..)
    )
import AgentSessionTools.GitHub.Runs (Job (..), JobLog (..), WorkflowRun (..))
import AgentSessionTools.GitHub.Types
    ( ApiPath
    , MergeStateStatus (..)
    , MergeableState (..)
    , Path (..)
    , PullNumber (..)
    , Readiness (..)
    , apiPath
    , parseRepository
    , parseSha
    )
import AgentSessionTools.GitHub.Write (WriteAnswer (..), WriteMode (..), writeRequestLine)
import AgentSessionTools.Log (Log)
import AgentSessionTools.Profile (RecentRuns (..))


-- | The parity cases and the request counts.
tests :: TestTree
tests =
    testGroup
        "Effects"
        [ testCase
            ( "getPullWithMerge: a merged pull request's merge commit and its head in the base's repository, and a"
                <> " missing one as NotFound at the same path; one request each"
            )
            $ do
                -- pull-merged.json is derived from pull.json, the capture of a merged pull request, its keys and
                -- every other value kept: the head's repository, user and label changed to the base's, as a
                -- branch of the same repository has them (pull.json's head is a fork's).
                raw <- gh "pull-merged.json"
                held <- decoded decodePullWithMerge raw
                let world = emptyWorld {pullsWithMerge = Map.fromList [((repository, PullNumber 5714), held)]}
                    handler request = pure $ case request.path of
                        ["repos", "example-org", "example-repo", "pulls", "5714"] -> ok raw
                        _ -> missing
                    program
                        :: (Pulls :> es) => Eff es (Either ApiFailure PullWithMerge, Either ApiFailure PullWithMerge)
                    program =
                        (,)
                            <$> getPullWithMerge repository (PullNumber 5714)
                            <*> getPullWithMerge repository (PullNumber 13)
                (real, seen) <- viaServer handler $ \client -> runPullsGitHub client program
                let (onFake, calls) = fake world $ runPullsFake program
                real @?= onFake
                real @?= (Right held, Left $ NotFound $ pullPath repository $ PullNumber 13)
                held.merge
                    @?= either (error . T.unpack) MergeStateMerged (parseSha "54d24baa316a51bc5a91800e5351b6758ca54071")
                held.headRepository @?= HeadInBase
                calls @?= [GotPullWithMerge $ PullNumber 5714, GotPullWithMerge $ PullNumber 13]
                length seen @?= 2 * getPullWithMergeRequests
        , testCase "decodePullWithMerge: an open pull request holds no merge commit, though GitHub sends one" $ do
            raw <- gh "pull-open.json"
            opened <- decoded decodePullWithMerge raw
            opened.merge @?= MergeStateOpen
            either (error . T.unpack) (\fork -> opened.headRepository @?= HeadInFork fork) $
                parseRepository "example-user/example-repo"
        , testCase
            ( "getIssue and replaceIssueBody: the issue read with its CRLF body kept, its body patched alone, and"
                <> " under DryRun the request answered with nothing sent; one request each"
            )
            $ do
                -- issue.json has the keys and shape of a live "Get an issue" reply (35 top-level keys, the
                -- REST page "Get an issue"), every value neutral, and a body whose CRLF line ends are written
                -- in, since no live body this repository holds has one; the PATCH reply is the same issue
                -- object (the REST page "Update an issue"), served as the fixture with its body replaced.
                raw <- gh "issue.json"
                held <- decoded decodeIssue raw
                assertContains "\r\n- [ ] Tick the box it finished\r\n" held.body
                let world = emptyWorld {issues = Map.fromList [((repository, IssueNumber 34), held)]}
                    patched = case eitherDecode raw of
                        Right (Object fields) -> Aeson.encode $ Object $ KeyMap.insert "body" (String "A body.") fields
                        _ -> error "issue.json is not an object"
                    handler request = pure $ case (request.method, request.path) of
                        ("GET", ["repos", "example-org", "example-repo", "issues", "34"]) -> ok raw
                        ("PATCH", ["repos", "example-org", "example-repo", "issues", "34"]) -> ok patched
                        _ -> missing
                    readBoth :: (Issues :> es) => Eff es (Either ApiFailure Issue, Either ApiFailure Issue)
                    readBoth = (,) <$> getIssue repository (IssueNumber 34) <*> getIssue repository (IssueNumber 13)
                    replace :: (IssueWrites :> es) => Eff es (Either ApiFailure (WriteAnswer Issue))
                    replace = replaceIssueBody repository (IssueNumber 34) "A body."
                (realRead, seenRead) <- viaServer handler $ \client -> runIssuesGitHub client readBoth
                let (onFake, calls) = fake world $ runIssuesFake readBoth
                realRead @?= onFake
                realRead @?= (Right held, Left $ NotFound $ issuePath repository $ IssueNumber 13)
                calls @?= [GotIssue $ IssueNumber 34, GotIssue $ IssueNumber 13]
                length seenRead @?= 2 * getIssueRequests
                (realReplaced, seenReplacing) <- viaServer handler $ \client -> runIssueWritesGitHub client replace
                realReplaced @?= fst (fake world $ runIssueWritesFake replace)
                realReplaced @?= Right (Posted Issue {number = IssueNumber 34, body = "A body."})
                length seenReplacing @?= replaceIssueBodyRequests
                map (.method) seenReplacing @?= ["PATCH"]
                map (.body) seenReplacing @?= ["{\"body\":\"A body.\"}"]
                (dryReplaced, seenDry) <- viaServer handler $ \client -> runIssueWritesFor DryRun client replace
                length seenDry @?= 0
                requestLine dryReplaced @?= Right "PATCH /repos/example-org/example-repo/issues/34"
        , testCase "getPull: found, and missing as NotFound at the same path; one request each" $ do
            raw <- gh "pull-open.json"
            held <- decoded decodePull raw
            let world = emptyWorld {pulls = Map.fromList [(repository, [held])]}
                handler request = pure $ case request.path of
                    ["repos", "example-org", "example-repo", "pulls", "5821"] -> ok raw
                    _ -> missing
                program :: (Pulls :> es) => Eff es (Either ApiFailure PullRequest, Either ApiFailure PullRequest)
                program = (,) <$> getPull repository (PullNumber 5821) <*> getPull repository (PullNumber 13)
            (real, seen) <- viaServer handler $ \client -> runPullsGitHub client program
            let (onFake, calls) = fake world $ runPullsFake program
            real @?= onFake
            real @?= (Right held, Left $ NotFound $ pullPath repository $ PullNumber 13)
            calls @?= [GotPull $ PullNumber 5821, GotPull $ PullNumber 13]
            length seen @?= 2 * getPullRequests
        , testCase
            "listMyOpenPulls: one search for the logged-in user's open pull requests, a page of 100; the fake lists the same"
            $ do
                raw <- gh "search-issues.json"
                page <- decoded (decodeSearchPage decodePullSummary) raw
                let world = emptyWorld {mine = Map.fromList [(repository, page.items)]}
                    handler request = pure $ case (request.path, queryOf request) of
                        (["search", "issues"], [("q", Just "repo:example-org/example-repo is:pr is:open author:@me"), ("per_page", Just "100")]) ->
                            ok raw
                        _ -> missing
                    program :: (Pulls :> es) => Eff es (Either ApiFailure [PullSummary])
                    program = listMyOpenPulls repository
                (real, seen) <- viaServer handler $ \client -> runPullsGitHub client program
                real @?= fst (fake world $ runPullsFake program)
                fmap (map (.number)) real @?= Right [PullNumber 5811]
                length seen @?= listMyOpenPullsRequests 1
        , testCase
            "listMyOpenPulls: 150 matches over two pages, the Link header followed, the items checked against total_count; the fake lists the same"
            $ do
                let summaries = [summary number "example-user" Open (utc 1 0) | number <- [1 .. 150]]
                    world = emptyWorld {mine = Map.fromList [(repository, summaries)]}
                    program :: (Pulls :> es) => Eff es (Either ApiFailure [PullSummary])
                    program = listMyOpenPulls repository
                (real, seen) <- viaServer (searchPages 150) $ \client -> runPullsGitHub client program
                real @?= fst (fake world $ runPullsFake program)
                fmap (map (.number)) real @?= Right (map PullNumber [1 .. 150])
                length seen @?= listMyOpenPullsRequests 150
                map (lookup "page" . queryOf) seen @?= [Nothing, Just (Just "2")]
        , testCase "a search that timed out, or states more matches than its pages hold, is PagingBroken" $ do
            let search total incomplete =
                    ok $
                        Aeson.encode $
                            object ["total_count" .= (total :: Int), "incomplete_results" .= incomplete, "items" .= ([] :: [Value])]
            (timedOut, _) <- viaServer (\_ -> pure $ search 0 True) $ \client -> runPullsGitHub client $ listMyOpenPulls repository
            timedOut @?= Left (PagingBroken SearchIncomplete)
            let world = emptyWorld {failOn = \call -> if call == ListedMyOpenPulls then Just (PagingBroken SearchIncomplete) else Nothing}
            fst (fake world $ runPullsFake $ listMyOpenPulls repository) @?= timedOut
            (overflow, _) <-
                viaServer (\_ -> pure $ search 101 False) $ \client ->
                    runPullsGitHub client $ listMyOpenPulls repository
            overflow @?= Left (PagingBroken $ CountMismatch EntryCounts {stated = 101, collected = 0})
        , testCase
            ( "listOpenPullsFromHead: the open pull requests from a head into a base, one request, the base"
                <> " filtering too; the fake lists the same"
            )
            $ do
                -- The listing's item: pull-listed.json, the single object pull-open.json less the twelve keys a
                -- listing item lacks (merged, mergeable, rebaseable, mergeable_state, merged_by, comments,
                -- review_comments, maintainer_can_modify, commits, additions, deletions, changed_files), 36 keys
                -- as a live listing's item holds, no mergeable among them.
                raw <- gh "pull-listed.json"
                held <- decoded decodePull raw
                held.mergeable @?= MergeableUnknown
                let world = emptyWorld {pulls = Map.fromList [(repository, [held])]}
                    pullsPath = ["repos", "example-org", "example-repo", "pulls"]
                    handler request = pure $ case (request.path, lookup "head" query, lookup "base" query) of
                        (path, Just (Just "example-org:feature-2"), Just (Just "main"))
                            | path == pullsPath -> ok $ "[" <> raw <> "]"
                        (path, Just (Just "example-org:feature-2"), Just (Just "release"))
                            | path == pullsPath -> ok "[]"
                        (path, Just (Just "example-org:other"), _) | path == pullsPath -> ok "[]"
                        _ -> missing
                      where
                        query = queryOf request
                    program :: (Pulls :> es) => Eff es [Either ApiFailure [PullRequest]]
                    program =
                        sequence
                            [ listOpenPullsFromHead repository (branch "feature-2") (branch "main")
                            , listOpenPullsFromHead repository (branch "other") (branch "main")
                            , listOpenPullsFromHead repository (branch "feature-2") (branch "release")
                            ]
                (real, seen) <- viaServer handler $ \client -> runPullsGitHub client program
                let (onFake, calls) = fake world $ runPullsFake program
                real @?= onFake
                real @?= [Right [held], Right [], Right []]
                calls
                    @?= [ listedFromHead "feature-2" "main"
                        , listedFromHead "other" "main"
                        , listedFromHead "feature-2" "release"
                        ]
                length seen @?= 3 * listOpenPullsFromHeadRequests
                map queryOf (take 1 seen)
                    @?= [
                            [ ("head", Just "example-org:feature-2")
                            , ("base", Just "main")
                            , ("state", Just "open")
                            , ("per_page", Just "100")
                            ]
                        ]
        , testCase
            ( "the pull writes: a 201 opens (the head's commit from the pushed branch), the mutation readies, a"
                <> " 200 replaces the body; each sent as its request says; the fake does the same; one request each"
            )
            $ do
                raw <- gh "pull-open.json"
                held <- decoded decodePull raw
                -- At creation GitHub has not computed mergeable yet: the 201 carries null (the REST page "Get a pull
                -- request": "The value of the mergeable attribute can be true, false, or null. If the value is
                -- null, then GitHub has started a background job to compute the mergeability.").
                created <- withField "mergeable" Null raw
                answer <- gh "ready-answer.json"
                let headSha = held.head.sha
                    -- One pull request held, so the opened one is numbered 5821 as the fixture is.
                    held5820 = pull 5820 "example-user" Open (fullSha "b") Mergeable
                    pushedCheckout =
                        fakeCheckout "/srv/example-repo" "git@github.test:example-org/example-repo.git" headSha
                    opening =
                        emptyWorld
                            { pulls = Map.fromList [(repository, [held5820])]
                            , mine = Map.fromList [(repository, [draft5821])]
                            , viewer = login "example-user"
                            , checkout =
                                Just pushedCheckout {remoteBranches = Map.fromList [(branch "feature-2", headSha)]}
                            }
                    replacing = emptyWorld {pulls = Map.fromList [(repository, [held])]}
                    new =
                        NewPull
                            { head = branch "feature-2"
                            , base = branch "main"
                            , title = title "A title."
                            , body = "A body."
                            , readiness = Ready
                            }
                    pullsPath = ["repos", "example-org", "example-repo", "pulls"]
                    handler request = pure $ case (request.method, request.path) of
                        ("POST", path) | path == pullsPath -> jsonReply status201 [] created
                        ("POST", ["graphql"]) -> ok $ "{\"data\":" <> answer <> "}"
                        ("PATCH", path) | path == pullsPath <> ["5821"] -> ok raw
                        _ -> missing
                    openThenReady
                        :: (PullWrites :> es)
                        => Eff
                            es
                            (Either ApiFailure (WriteAnswer PullRequest), Either ApiFailure (WriteAnswer Readiness))
                    openThenReady = (,) <$> createPull repository new <*> markReady draft5821.nodeId
                    replace :: (PullWrites :> es) => Eff es (Either ApiFailure (WriteAnswer PullRequest))
                    replace = replaceBody repository (PullNumber 5821) "A body."
                (realOpened, seenOpening) <- viaServer handler $ \client -> runPullWritesGitHub client openThenReady
                let (onFake, after, calls) = runPureEff $ runFake opening $ runPullWritesFake openThenReady
                realOpened @?= onFake
                case fst realOpened of
                    Right (Posted opened) -> opened.number @?= PullNumber 5821
                    other -> assertFailure $ "expected the opened pull request, got " <> show other
                snd realOpened @?= Right (Posted Ready)
                calls @?= [PostedPull $ branch "feature-2", PostedReady draft5821.nodeId]
                fmap (map (.readiness)) (Map.lookup repository after.pulls) @?= Just [Ready, Ready]
                length seenOpening @?= createPullRequests + markReadyRequests
                -- The server saw each request's own method and path: the one the dry run shows is the one sent.
                (dryOpened, _) <- viaServer handler $ \client -> runPullWritesFor DryRun client openThenReady
                map (.method) seenOpening @?= ["POST", "POST"]
                map (.path) seenOpening @?= [pullsPath, ["graphql"]]
                requestLine (fst dryOpened) @?= Right "POST /repos/example-org/example-repo/pulls"
                requestLine (snd dryOpened) @?= Right "POST /graphql markPullRequestReadyForReview"
                -- The mutation's document and its variables went in the body, so the one shown is the one sent.
                let mutationSent = T.pack $ BC.unpack $ LBS.toStrict $ LBS.concat $ drop 1 $ map (.body) seenOpening
                assertContains "markPullRequestReadyForReview(input: {pullRequestId: $id})" mutationSent
                assertContains "\"id\":\"NODE_5821\"" mutationSent
                -- The document whole, its selection set included: the reply is decoded from what it selects
                -- (the constant holds no quote, backslash or line end, so it is sent as written).
                assertContains ("\"query\":\"" <> readyMutation <> "\"") mutationSent
                (realReplaced, seenReplacing) <- viaServer handler $ \client -> runPullWritesGitHub client replace
                realReplaced @?= fst (fake replacing $ runPullWritesFake replace)
                realReplaced @?= Right (Posted held)
                length seenReplacing @?= replaceBodyRequests
                map (.method) seenReplacing @?= ["PATCH"]
                map (.path) seenReplacing @?= [pullsPath <> ["5821"]]
                map (.body) seenReplacing @?= ["{\"body\":\"A body.\"}"]
                (dryReplaced, _) <- viaServer handler $ \client -> runPullWritesFor DryRun client replace
                requestLine dryReplaced @?= Right "PATCH /repos/example-org/example-repo/pulls/5821"
        , testCase "a 422 on the open is Rejected with GitHub's facts through both interpreters; nothing is held" $ do
            rejectedBody <- fixtureFile "github/rejected-write.json"
            let refusing = emptyWorld {failOn = \call -> if call == posting then Just (Rejected rejected) else Nothing}
                posting = PostedPull $ branch "feature-2"
                rejected =
                    rejectedWrite
                        (apiPath ["repos", "example-org", "example-repo", "pulls"])
                        422
                        "Validation Failed"
                        [ (codedError CodeCustom)
                            { message = Just "A pull request already exists for example-org:feature-2."
                            , resource = Just "PullRequest"
                            }
                        , (codedError CodeMissingField) {field = Just "head", resource = Just "PullRequest"}
                        ]
                program :: (PullWrites :> es) => Eff es (Either ApiFailure (WriteAnswer PullRequest))
                program = createPull repository plainNew
            (real, seen) <-
                viaServer (\_ -> pure $ jsonReply status422 [] rejectedBody) $ \client ->
                    runPullWritesGitHub client program
            let (onFake, after, _) = runPureEff $ runFake refusing $ runPullWritesFake program
            real @?= Left (Rejected rejected)
            real @?= onFake
            Map.lookup repository after.pulls @?= Nothing
            length seen @?= createPullRequests
        , testCase "the write effects by mode: under DryRun the server sees nothing and the answers are not sent" $ do
            let program
                    :: (PullWrites :> es, RunWrites :> es)
                    => Eff es (Either ApiFailure (WriteAnswer PullRequest), Either ApiFailure ())
                program = (,) <$> createPull repository plainNew <*> rerunJob repository (JobId 9)
                under mode client = runRunWritesFor mode client $ runPullWritesFor mode client program
            (dry, seenDry) <- viaServer (\_ -> pure missing) $ under DryRun
            length seenDry @?= 0
            requestLine (fst dry) @?= Right "POST /repos/example-org/example-repo/pulls"
            snd dry @?= Right ()
            (posted, seenPosted) <- viaServer (\_ -> pure missing) $ under Post
            map (.method) seenPosted @?= ["POST", "POST"]
            posted
                @?= ( Left $ NotFound $ apiPath ["repos", "example-org", "example-repo", "pulls"]
                    , Left $ NotFound $ jobRerunPath $ JobId 9
                    )
        , testCase "getFiles: every page followed and the last page checked; the fake holds the same list; one request per page" $ do
            let files =
                    [ PullFile
                        { path = Path $ "src/file-" <> T.pack (show number) <> ".hs"
                        , status = FileModified
                        , additions = 1
                        , deletions = 0
                        }
                    | number <- [1 .. 250 :: Int]
                    ]
                world = emptyWorld {pullFiles = Map.fromList [((repository, PullNumber 7), files)]}
                program :: (Pulls :> es) => Eff es (Either ApiFailure [PullFile])
                program = getFiles repository (PullNumber 7)
            (real, seen) <- viaServer (filesPages 250 Nothing) $ \client -> runPullsGitHub client program
            real @?= fst (fake world $ runPullsFake program)
            fmap length real @?= Right 250
            length seen @?= getFilesRequests 250
            map (.path) seen @?= replicate 3 ["repos", "example-org", "example-repo", "pulls", "7", "files"]
        , testCase
            "getFiles: a last page the first reply named but never reached is refused; a missing pull request is NotFound at the files path"
            $ do
                (lied, _) <- viaServer (filesPages 250 (Just 4)) $ \client -> runPullsGitHub client $ getFiles repository (PullNumber 7)
                lied @?= Left (PagingBroken $ PageCountMismatch PageCounts {named = 4, walked = 3})
                (gone, _) <- viaServer (\_ -> pure missing) $ \client -> runPullsGitHub client $ getFiles repository (PullNumber 8)
                gone @?= Left (NotFound $ pullFilesPath repository $ PullNumber 8)
                gone @?= fst (fake emptyWorld $ runPullsFake $ getFiles repository (PullNumber 8))
        , testCase
            "getActivity: whole, then cut at a window, then missing as NotFound at the pull request's path; one request each"
            $ do
                raw <- gh "activity-full.json"
                held <- heldActivity raw
                let world = emptyWorld {activity = Map.fromList [((repository, PullNumber 102190), held)]}
                    handler request = pure $ case (request.path, numberOf request.body) of
                        (["graphql"], Just 102190) -> ok raw
                        (["graphql"], _) -> noPullRequest
                        _ -> missing
                    window = utc 0 0
                    program :: (Activity :> es) => Eff es [Either ApiFailure PullActivity]
                    program =
                        sequence
                            [ getActivity repository (PullNumber 102190) fixtureStart
                            , getActivity repository (PullNumber 102190) window
                            , getActivity repository (PullNumber 13) fixtureStart
                            ]
                (real, seen) <- viaServer handler $ \client -> runActivityGitHub client program
                let (onFake, calls) = fake world $ runActivityFake program
                real @?= onFake
                map (fmap (length . (.comments))) real @?= [Right 6, Right 3, Left $ NotFound $ pullPath repository $ PullNumber 13]
                calls
                    @?= [ GotActivity GotActivityData {pull = PullNumber 102190, since = fixtureStart}
                        , GotActivity GotActivityData {pull = PullNumber 102190, since = window}
                        , GotActivity GotActivityData {pull = PullNumber 13, since = fixtureStart}
                        ]
                length seen @?= 3 * getActivityRequests
        , testCase
            ( "getConversation: whole, its comments oldest first, then missing as NotFound at the pull"
                <> " request's path; one request each"
            )
            $ do
                raw <- gh "conversation.json"
                reply <- decoded (atData decodeConversationReply) raw
                held <- gh "activity-full.json" >>= heldActivity
                let world = emptyWorld {activity = Map.fromList [((repository, PullNumber 102190), held)]}
                    handler request = pure $ case (request.path, numberOf request.body) of
                        (["graphql"], Just 102190) -> ok raw
                        (["graphql"], _) -> noPullRequest
                        _ -> missing
                    program :: (Activity :> es) => Eff es [Either ApiFailure Conversation]
                    program =
                        sequence
                            [ getConversation repository (PullNumber 102190)
                            , getConversation repository (PullNumber 13)
                            ]
                (real, seen) <- viaServer handler $ \client -> runActivityGitHub client program
                let (onFake, calls) = fake world $ runActivityFake program
                real @?= onFake
                map (fmap sizes) real @?= [Right (6, 19, 6), Left $ NotFound $ pullPath repository $ PullNumber 13]
                map (fmap (map (.at) . (.comments))) (take 1 real) @?= [Right $ sort $ map (.at) reply.comments.nodes]
                calls @?= [GotConversation (PullNumber 102190), GotConversation (PullNumber 13)]
                length seen @?= 2 * getConversationRequests
                map (variableOf "since" . (.body)) seen @?= [Just Null, Just Null]
                map (variableOf "readThreads" . (.body)) seen @?= [Just $ Bool True, Just $ Bool True]
                map (variableOf "readTimeline" . (.body)) seen @?= [Just $ Bool False, Just $ Bool False]
                map (variableOf "readChecks" . (.body)) seen @?= [Just $ Bool False, Just $ Bool False]
        , testCase
            ( "getConversation: comments past one page are followed on their cursor, the other connections"
                <> " left out; 2 requests"
            )
            $ do
                page1 <- gh "conversation-paged-1.json"
                page2 <- gh "conversation-paged-2.json"
                held <- gh "activity-paged-1.json" >>= heldActivity
                let world = emptyWorld {activity = Map.fromList [((repository, PullNumber 110860), held)]}
                    handler request = pure $ case variableOf "commentsAfter" request.body of
                        Just (String "CURSOR_6") -> ok page2
                        _ -> ok page1
                    program :: (Activity :> es) => Eff es (Either ApiFailure Conversation)
                    program = getConversation repository (PullNumber 110860)
                (real, seen) <- viaServer handler $ \client -> runActivityGitHub client program
                real @?= fst (fake world $ runActivityFake program)
                fmap sizes real @?= Right (8, 3, 4)
                length seen @?= getConversationRequests + 1
                map (variableOf "commentsAfter" . (.body)) seen @?= [Just Null, Just $ String "CURSOR_6"]
                map (variableOf "readReviews" . (.body)) seen @?= [Just $ Bool True, Just $ Bool False]
        , testCase
            ( "getConversation: review threads past one page are followed on their cursor, the other"
                <> " connections left out; 2 requests"
            )
            $ do
                page1 <- gh "conversation-threads-paged-1.json"
                page2 <- gh "conversation-threads-paged-2.json"
                held <- gh "activity-paged-1.json" >>= heldActivity
                let world = emptyWorld {activity = Map.fromList [((repository, PullNumber 110860), held)]}
                    handler request = pure $ case variableOf "threadsAfter" request.body of
                        Just (String "CURSOR_13") -> ok page2
                        _ -> ok page1
                    program :: (Activity :> es) => Eff es (Either ApiFailure Conversation)
                    program = getConversation repository (PullNumber 110860)
                (real, seen) <- viaServer handler $ \client -> runActivityGitHub client program
                fmap sizes real @?= Right (8, 3, 4)
                length seen @?= getConversationRequests + 1
                map (variableOf "threadsAfter" . (.body)) seen @?= [Just Null, Just $ String "CURSOR_13"]
                map (variableOf "readComments" . (.body)) seen @?= [Just $ Bool True, Just $ Bool False]
                real @?= fst (fake world $ runActivityFake program)
        , testCase
            ( "getConversation: reviews past one page are followed on their cursor, the other connections"
                <> " left out; 2 requests"
            )
            $ do
                page1 <- gh "conversation-reviews-paged-1.json"
                page2 <- gh "conversation-reviews-paged-2.json"
                held <- gh "activity-paged-1.json" >>= heldActivity
                let world = emptyWorld {activity = Map.fromList [((repository, PullNumber 110860), held)]}
                    handler request = pure $ case variableOf "reviewsAfter" request.body of
                        Just (String "CURSOR_15") -> ok page2
                        _ -> ok page1
                    program :: (Activity :> es) => Eff es (Either ApiFailure Conversation)
                    program = getConversation repository (PullNumber 110860)
                (real, seen) <- viaServer handler $ \client -> runActivityGitHub client program
                fmap sizes real @?= Right (8, 3, 4)
                length seen @?= getConversationRequests + 1
                map (variableOf "reviewsAfter" . (.body)) seen @?= [Just Null, Just $ String "CURSOR_15"]
                map (variableOf "readThreads" . (.body)) seen @?= [Just $ Bool True, Just $ Bool False]
                real @?= fst (fake world $ runActivityFake program)
        , testCase
            ( "getChecks: the head's checks with the facts, the checks flag alone true and since null, then missing"
                <> " as NotFound at the pull request's path; one request each"
            )
            $ do
                raw <- gh "checks-reply.json"
                held <- heldChecks raw
                let world = emptyWorld {activity = Map.fromList [((repository, PullNumber 7), held)]}
                    handler request = pure $ case (request.path, numberOf request.body) of
                        (["graphql"], Just 7) -> ok raw
                        (["graphql"], _) -> noPullRequest
                        _ -> missing
                    program :: (Activity :> es) => Eff es [Either ApiFailure HeadChecks]
                    program = sequence [getChecks repository (PullNumber 7), getChecks repository (PullNumber 13)]
                (real, seen) <- viaServer handler $ \client -> runActivityGitHub client program
                let (onFake, calls) = fake world $ runActivityFake program
                real @?= onFake
                map (fmap (length . (.checks))) real
                    @?= [Right 6, Left $ NotFound $ pullPath repository $ PullNumber 13]
                map (fmap (.base)) (take 1 real) @?= [Right $ branch "main"]
                calls @?= [GotChecks (PullNumber 7), GotChecks (PullNumber 13)]
                length seen @?= 2 * getChecksRequests
                map (variableOf "readChecks" . (.body)) seen @?= [Just $ Bool True, Just $ Bool True]
                map (variableOf "readComments" . (.body)) seen @?= [Just $ Bool False, Just $ Bool False]
                map (variableOf "since" . (.body)) seen @?= [Just Null, Just Null]
        , testCase
            ( "getBranches: the facts alone, every connection's flag false and since null, then missing as NotFound"
                <> " at the pull request's path; one request each"
            )
            $ do
                raw <- gh "pull-branches.json"
                held <- decoded (atData decodeBranchesReply) raw
                let world = emptyWorld {pullBranches = Map.fromList [((repository, PullNumber 7), held)]}
                    handler request = pure $ case (request.path, numberOf request.body) of
                        (["graphql"], Just 7) -> ok raw
                        (["graphql"], _) -> noPullRequest
                        _ -> missing
                    program :: (Activity :> es) => Eff es [Either ApiFailure PullBranches]
                    program = sequence [getBranches repository (PullNumber 7), getBranches repository (PullNumber 13)]
                (real, seen) <- viaServer handler $ \client -> runActivityGitHub client program
                let (onFake, calls) = fake world $ runActivityFake program
                real @?= onFake
                map (fmap (.mergeState)) real
                    @?= [Right MergeBehind, Left $ NotFound $ pullPath repository $ PullNumber 13]
                calls @?= [GotBranches (PullNumber 7), GotBranches (PullNumber 13)]
                length seen @?= 2 * getBranchesRequests
                map (variableOf "readChecks" . (.body)) seen @?= [Just $ Bool False, Just $ Bool False]
                map (variableOf "readComments" . (.body)) seen @?= [Just $ Bool False, Just $ Bool False]
                map (variableOf "since" . (.body)) seen @?= [Just Null, Just Null]
        , testCase "getJob and getRun: found, and missing as NotFound at the same path; one request each" $ do
            jobRaw <- gh "job-failed.json"
            job <- decoded decodeJob jobRaw
            runRaw <- gh "run.json"
            run <- decoded decodeWorkflowRun runRaw
            let world =
                    emptyWorld
                        { jobs = Map.fromList [((repository, job.jobId), job)]
                        , runs = Map.fromList [((repository, run.runId), run)]
                        }
                handler request = pure $ case request.path of
                    ["repos", "example-org", "example-repo", "actions", "jobs", "100000000201"] -> ok jobRaw
                    ["repos", "example-org", "example-repo", "actions", "runs", "10000000200"] -> ok runRaw
                    _ -> missing
                program :: (Runs :> es) => Eff es ([Either ApiFailure Job], [Either ApiFailure WorkflowRun])
                program =
                    (,)
                        <$> sequence [getJob repository (JobId 100000000201), getJob repository (JobId 9)]
                        <*> sequence [getRun repository (RunId 10000000200), getRun repository (RunId 9)]
            (real, seen) <- viaServer handler $ \client -> runRunsGitHub client program
            let (onFake, calls) = fake world $ runRunsFake program
            real @?= onFake
            map (fmap (.attempt)) (fst real) @?= [Right $ RunAttempt 1, Left $ NotFound $ jobPath $ JobId 9]
            map (fmap (.attempt)) (snd real) @?= [Right $ RunAttempt 1, Left $ NotFound $ runPath $ RunId 9]
            calls @?= [GotJob (JobId 100000000201), GotJob (JobId 9), GotRun (RunId 10000000200), GotRun (RunId 9)]
            length seen @?= 2 * getJobRequests + 2 * getRunRequests
        , testCase
            ( "getJobLog: the 302 then the storage's body on a bare request, and the storage's 404 as Nothing;"
                <> " one API request each, the download uncounted and without the token"
            )
            $ do
                failedJob <- gh "job-failed.json" >>= decoded decodeJob
                skippedJob <- gh "job-skipped.json" >>= decoded decodeJob
                logBytes <- gh "job-log-failed.txt"
                notFound <- gh "blob-not-found.xml"
                let world =
                        emptyWorld
                            { jobs =
                                Map.fromList
                                    [ ((repository, failedJob.jobId), failedJob)
                                    , ((repository, skippedJob.jobId), skippedJob)
                                    ]
                            , jobLogs = Map.fromList [((repository, failedJob.jobId), decodeJobLog logBytes)]
                            }
                    handler request = pure $ case request.path of
                        ["repos", "example-org", "example-repo", "actions", "jobs", "100000000201", "logs"] ->
                            redirectTo request "failed"
                        ["repos", "example-org", "example-repo", "actions", "jobs", "100000000206", "logs"] ->
                            redirectTo request "skipped"
                        ["blob", "failed"] -> responseLBS status200 [("content-type", "text/plain")] logBytes
                        ["blob", "skipped"] -> responseLBS status404 [("content-type", "application/xml")] notFound
                        _ -> missing
                    program :: (Runs :> es) => Eff es [Either ApiFailure (Maybe JobLog)]
                    program =
                        sequence
                            [ getJobLog repository (JobId 100000000201)
                            , getJobLog repository (JobId 100000000206)
                            , getJobLog repository (JobId 9)
                            ]
                (real, seen) <- viaServer handler $ \client -> runRunsGitHub client program
                let (onFake, calls) = fake world $ runRunsFake program
                real @?= onFake
                map (fmap (fmap (length . (.lines)))) real
                    @?= [Right $ Just 45, Right Nothing, Left $ NotFound $ jobLogsPath $ JobId 9]
                calls @?= [GotJobLog (JobId 100000000201), GotJobLog (JobId 100000000206), GotJobLog (JobId 9)]
                let (api, blob) = (filter (isApiPath . (.path)) seen, filter (not . isApiPath . (.path)) seen)
                length api @?= 3 * getJobLogRequests
                map (.path) blob @?= [["blob", "failed"], ["blob", "skipped"]]
                map (lookup "authorization" . (.headers)) blob @?= [Nothing, Nothing]
                -- The security property: the token stays on the API host.
                all (isJustHeader "authorization") api @?= True
                all (isJustHeader "user-agent") blob @?= True
        , testCase "listRunJobs: the run's four jobs under filter=latest on one page; the fake holds the same list" $ do
            raw <- gh "run-jobs.json"
            jobs <- decoded decodeRunJobsPage raw
            let world = emptyWorld {runJobs = Map.fromList [((repository, RunId 10000000200), jobs)]}
                handler request = pure $ case (request.path, queryOf request) of
                    ( ["repos", "example-org", "example-repo", "actions", "runs", "10000000200", "jobs"]
                        , [("filter", Just "latest"), ("per_page", Just "100")]
                        ) ->
                            ok raw
                    _ -> missing
                program :: (Runs :> es) => Eff es [Either ApiFailure [Job]]
                program = sequence [listRunJobs repository (RunId 10000000200), listRunJobs repository (RunId 9)]
            (real, seen) <- viaServer handler $ \client -> runRunsGitHub client program
            real @?= fst (fake world $ runRunsFake program)
            map (fmap length) real @?= [Right 4, Left $ NotFound $ runJobsPath $ RunId 9]
            length seen @?= listRunJobsRequests 4 + listRunJobsRequests 0
        , testCase
            ( "listRunJobs: 150 jobs over two pages, the Link header followed; the fake lists the same; one per"
                <> " page"
            )
            $ do
                jobs <- traverse (decoded decodeJob . Aeson.encode . jobObject) [1 .. 150]
                let world = emptyWorld {runJobs = Map.fromList [((repository, RunId 10000000200), jobs)]}
                    program :: (Runs :> es) => Eff es (Either ApiFailure [Job])
                    program = listRunJobs repository (RunId 10000000200)
                (real, seen) <- viaServer (runJobsPages 150) $ \client -> runRunsGitHub client program
                real @?= fst (fake world $ runRunsFake program)
                fmap (map (.jobId)) real @?= Right (map (JobId . (200000000000 +)) [1 .. 150])
                length seen @?= listRunJobsRequests 150
                map (lookup "page" . queryOf) seen @?= [Nothing, Just (Just "2")]
        , testCase
            ( "listWorkflowRuns: one page of the newest completed pushes on the branch, at most the count asked;"
                <> " the fake lists the same; one request"
            )
            $ do
                raw <- gh "workflow-runs.json"
                listed <- decoded decodeWorkflowRunsPage raw
                let held = Map.fromList [((repository, WorkflowId 4000001, branch "main"), listed)]
                    world = emptyWorld {workflowRuns = held}
                    newestThree =
                        [ ("branch", Just "main")
                        , ("status", Just "completed")
                        , ("exclude_pull_requests", Just "true")
                        , ("per_page", Just "3")
                        ]
                    handler request = pure $ case (request.path, queryOf request) of
                        (["repos", "example-org", "example-repo", "actions", "workflows", "4000001", "runs"], query)
                            | query == newestThree ->
                                ok raw
                        _ -> missing
                    program :: (Runs :> es) => Eff es (Either ApiFailure [WorkflowRun])
                    program = listWorkflowRuns repository (WorkflowId 4000001) (branch "main") (RecentRuns 3)
                (real, seen) <- viaServer handler $ \client -> runRunsGitHub client program
                real @?= fst (fake world $ runRunsFake program)
                fmap (map (.runId)) real @?= Right (map RunId [10000000300, 10000000290, 10000000280])
                length seen @?= listWorkflowRunsRequests
                let two = listWorkflowRuns repository (WorkflowId 4000001) (branch "main") (RecentRuns 2)
                fst (fake world $ runRunsFake two) @?= Right (take 2 listed)
        , testCase
            ( "rerunJob: the 201 with no body is Right () and a missing job NotFound at the rerun path, through"
                <> " both; the fake raises the attempt"
            )
            $ do
                job <- gh "job-failed.json" >>= decoded decodeJob
                run <- gh "run.json" >>= decoded decodeWorkflowRun
                let world =
                        emptyWorld
                            { jobs = Map.fromList [((repository, job.jobId), job)]
                            , runs = Map.fromList [((repository, run.runId), run)]
                            }
                    rerunPath = ["repos", "example-org", "example-repo", "actions", "jobs", "100000000201", "rerun"]
                    handler request = pure $ case (request.method, request.path) of
                        ("POST", path) | path == rerunPath -> responseLBS status201 [] ""
                        _ -> missing
                    program :: (RunWrites :> es) => Eff es [Either ApiFailure ()]
                    program = sequence [rerunJob repository (JobId 100000000201), rerunJob repository (JobId 9)]
                (real, seen) <- viaServer handler $ \client -> runRunWritesGitHub client program
                let (onFake, after, calls) = runPureEff $ runFake world $ runRunWritesFake program
                real @?= onFake
                real @?= [Right (), Left $ NotFound $ jobRerunPath $ JobId 9]
                calls @?= [PostedRerun $ JobId 100000000201, PostedRerun $ JobId 9]
                fmap (.attempt) (Map.lookup (repository, run.runId) after.runs) @?= Just (RunAttempt 2)
                length seen @?= 2 * rerunJobRequests
                map (.body) seen @?= ["{}", "{}"]
        , testCase "a blocked world fails every GitHub call with its failure, the calls logged in order" $ do
            let world = emptyWorld {blockedBy = Just challenged}
                program
                    :: (Pulls :> es, Activity :> es, Runs :> es, RunWrites :> es, PullWrites :> es)
                    => Eff es [Either ApiFailure ()]
                program =
                    sequence
                        [ void <$> getPull repository (PullNumber 1)
                        , void <$> listMyOpenPulls repository
                        , void <$> getFiles repository (PullNumber 1)
                        , void <$> listOpenPullsFromHead repository (branch "topic") (branch "main")
                        , void
                            <$> createPull
                                repository
                                NewPull
                                    { head = branch "topic"
                                    , base = branch "main"
                                    , title = title "T"
                                    , body = ""
                                    , readiness = Ready
                                    }
                        , void <$> markReady (summaryWith 1 "example-user" Open Draft (utc 1 0)).nodeId
                        , void <$> replaceBody repository (PullNumber 1) ""
                        , void <$> getActivity repository (PullNumber 1) fixtureStart
                        , void <$> getConversation repository (PullNumber 1)
                        , void <$> getChecks repository (PullNumber 1)
                        , void <$> getJob repository (JobId 1)
                        , void <$> getJobLog repository (JobId 1)
                        , void <$> getRun repository (RunId 1)
                        , void <$> listRunJobs repository (RunId 1)
                        , void <$> listWorkflowRuns repository (WorkflowId 1) (branch "main") (RecentRuns 1)
                        , void <$> rerunJob repository (JobId 1)
                        ]
                calls =
                    [ GotPull (PullNumber 1)
                    , ListedMyOpenPulls
                    , GotFiles (PullNumber 1)
                    , listedFromHead "topic" "main"
                    , PostedPull (branch "topic")
                    , PostedReady (summaryWith 1 "example-user" Open Draft (utc 1 0)).nodeId
                    , ReplacedBody (PullNumber 1)
                    , GotActivity GotActivityData {pull = PullNumber 1, since = fixtureStart}
                    , GotConversation (PullNumber 1)
                    , GotChecks (PullNumber 1)
                    , GotJob (JobId 1)
                    , GotJobLog (JobId 1)
                    , GotRun (RunId 1)
                    , ListedRunJobs (RunId 1)
                    , ListedWorkflowRuns ListedWorkflowRunsData {workflowId = WorkflowId 1, branch = branch "main"}
                    , PostedRerun (JobId 1)
                    ]
            fake world (runPullsFake $ runActivityFake $ runRunsFake $ runRunWritesFake $ runPullWritesFake program)
                @?= (replicate 16 (Left challenged), calls)
        ]


-- | A reply with one top-level field set to the value: the fixture as
-- GitHub would send it in another state.
withField :: Key -> Value -> LBS.ByteString -> IO LBS.ByteString
withField key value raw = do
    decodedValue <- assertRight $ eitherDecode raw
    case decodedValue of
        Object fields -> pure $ Aeson.encode $ Object $ KeyMap.insert key value fields
        other -> fail $ "the fixture is not an object: " <> show other


-- | The activity a captured first reply holds, whole, as the fake world
-- holds it: the pull request's facts and every connection's nodes.
heldActivity :: LBS.ByteString -> IO PullActivity
heldActivity raw = do
    reply <- decoded (atData decodeActivityReply) raw
    pure $
        activityOf
            reply.pull
            reply.comments.nodes
            reply.reviews.nodes
            reply.reviewThreads.nodes
            reply.timeline.nodes
            reply.checks.nodes


-- | The activity the checks reply's facts and contexts make, as the fake
-- world holds it: the facts, the rollup's nodes, and no comment, review,
-- thread or timeline item.
heldChecks :: LBS.ByteString -> IO PullActivity
heldChecks raw = do
    reply <- decoded (atData decodeChecksReply) raw
    pure $ activityOf reply.pull [] [] [] [] reply.checks.nodes


-- | The paths the Runs interpreter asks, under the test repository.
jobPath, jobLogsPath, jobRerunPath :: JobId -> ApiPath
jobPath = Runs.jobPath repository
jobLogsPath = Runs.jobLogsPath repository
jobRerunPath = RunWrites.jobRerunPath repository


-- | The run paths the Runs interpreter asks, under the test repository.
runPath, runJobsPath :: RunId -> ApiPath
runPath = Runs.runPath repository
runJobsPath = Runs.runJobsPath repository


-- | Whether a recorded path is on the API (under @repos@) rather than
-- the blob path the log's redirect points at.
isApiPath :: [T.Text] -> Bool
isApiPath path = take 1 path == ["repos"]


-- | Whether a recorded request carries the header.
isJustHeader :: HeaderName -> Recorded -> Bool
isJustHeader name request = isJust $ lookup name request.headers


-- | A 302 to the server's own blob path of the name, as GitHub's logs
-- endpoint answers (a @Location@ on another host, here the same server).
redirectTo :: Recorded -> BC.ByteString -> Response
redirectTo request name =
    responseLBS status302 [("location", "http://" <> host <> "/blob/" <> name)] ""
  where
    host = fromMaybe "" $ lookup "host" request.headers


-- | A run's jobs listing of @n@ jobs in pages of @per_page@ under the
-- run's jobs path, as @{total_count, jobs}@ pages with the next and last
-- links as GitHub writes them; each job is 'jobObject'.
runJobsPages :: Int -> Handler
runJobsPages total request = do
    let listing = pagedListing total request
    pure $
        jsonReply status200 (listing.header "/repos/example-org/example-repo/actions/runs/10000000200/jobs" Nothing) $
            Aeson.encode $
                object ["total_count" .= total, "jobs" .= map jobObject listing.entries]


-- | A completed, successful job object of the run, numbered: its id is
-- the number past 200000000000, its name @job-<n>@, no step, a hosted
-- runner; the least the decoder reads.
jobObject :: Int -> Value
jobObject number =
    object
        [ "id" .= (200000000000 + number)
        , "run_id" .= (10000000200 :: Int)
        , "run_attempt" .= (1 :: Int)
        , "status" .= ("completed" :: T.Text)
        , "conclusion" .= ("success" :: T.Text)
        , "name" .= ("job-" <> T.pack (show number))
        , "steps" .= ([] :: [Value])
        , "labels" .= ["ubuntu-latest" :: T.Text]
        , "runner_name" .= ("GitHub Actions 1" :: T.Text)
        ]


-- | A variable of a GraphQL request body, when the body names it.
variableOf :: Key -> LBS.ByteString -> Maybe Value
variableOf key body = case Aeson.decode body of
    Just (Object request)
        | Just (Object variables) <- KeyMap.lookup "variables" request ->
            KeyMap.lookup key variables
    _ -> Nothing


-- | The @number@ variable of a GraphQL request body.
numberOf :: LBS.ByteString -> Maybe Int
numberOf body = case variableOf "number" body of
    Just (Number number) -> Just $ round number
    _ -> Nothing


-- | How many comments, reviews and threads a conversation holds.
sizes :: Conversation -> (Int, Int, Int)
sizes held = (length held.comments, length held.reviews, length held.reviewThreads)


-- | GitHub's reply about a pull request it does not have: HTTP 200, the
-- pull request @null@ and one error of type @NOT_FOUND@.
noPullRequest :: Response
noPullRequest =
    jsonReply status200 [] $
        Aeson.encode $
            object
                [ "data" .= object ["repository" .= object ["pullRequest" .= Null]]
                , "errors"
                    .= [ object
                            [ "type" .= ("NOT_FOUND" :: T.Text)
                            , "path" .= ["repository" :: T.Text, "pullRequest"]
                            , "message" .= ("Could not resolve to a PullRequest with the number of 13." :: T.Text)
                            ]
                       ]
                ]


-- | 1 to @n@ files in pages of @per_page@ under the pull request's files
-- path, the next and last links as GitHub writes them; the last page
-- named can be made to lie.
filesPages :: Int -> Maybe Int -> Handler
filesPages total claimedLast request = do
    let listing = pagedListing total request
        entries =
            [ object
                [ "filename" .= ("src/file-" <> T.pack (show number) <> ".hs")
                , "status" .= ("modified" :: T.Text)
                , "additions" .= (1 :: Int)
                , "deletions" .= (0 :: Int)
                ]
            | number <- listing.entries
            ]
    pure $
        jsonReply status200 (listing.header "/repos/example-org/example-repo/pulls/7/files" claimedLast) $
            Aeson.encode entries


-- | A search of @n@ matches in pages of @per_page@ at @/search/issues@,
-- the next and last links as GitHub writes them; each item carries the
-- least a pull request item holds, with the values 'summary' builds.
searchPages :: Int -> Handler
searchPages total request = do
    let listing = pagedListing total request
        items =
            [ object
                [ "number" .= number
                , "node_id" .= ("NODE_" <> T.pack (show number))
                , "title" .= ("Pull request " <> T.pack (show number))
                , "state" .= ("open" :: T.Text)
                , "pull_request" .= object ["merged_at" .= Null]
                , "draft" .= False
                , "user" .= object ["login" .= ("example-user" :: T.Text)]
                , "html_url" .= ("https://github.test/example-org/example-repo/pull/" <> T.pack (show number))
                , "updated_at" .= utc 1 0
                ]
            | number <- listing.entries
            ]
    pure $
        jsonReply status200 (listing.header "/search/issues" Nothing) $
            Aeson.encode $
                object ["total_count" .= total, "incomplete_results" .= False, "items" .= items]


-- | One page of a listing of @n@ entries, as the request's @per_page@ and
-- @page@ pick it: the entries' numbers, and the Link header for the path
-- (the last page named can be made to lie).
data PagedListing = PagedListing
    { entries :: [Int]
    -- ^ The numbers on this page.
    , header :: BC.ByteString -> Maybe Int -> [(HeaderName, BC.ByteString)]
    -- ^ The @Link@ header for the path, naming the next and the last page;
    -- none on the last page.
    }


-- | The page of a listing of @n@ entries the request asks for.
pagedListing :: Int -> Recorded -> PagedListing
pagedListing total request = PagedListing {entries, header}
  where
    query = queryOf request
    param key fallback = maybe fallback (read . BC.unpack) $ join (lookup key query)
    size = param "per_page" 30 :: Int
    page = param "page" 1 :: Int
    entries = take size $ drop ((page - 1) * size) [1 .. total]
    pages = max 1 $ (total + size - 1) `div` size
    self = "http://" <> fromMaybe "" (lookup "host" request.headers)
    link path number = "<" <> self <> path <> "?per_page=" <> BC.pack (show size) <> "&page=" <> BC.pack (show number) <> ">"
    header path claimedLast =
        [ ("link", link path (page + 1) <> "; rel=\"next\", " <> link path (fromMaybe pages claimedLast) <> "; rel=\"last\"")
        | page < pages
        ]


-- | A program's result through the real interpreter on a local server, on
-- the fake clock, and the requests the server saw.
viaServer :: Handler -> (Client -> Eff '[Clock, Log, IOE] a) -> IO (a, [Recorded])
viaServer handler program =
    withFixture handler $ \port seen -> do
        client <- testClient port
        ((result, _), _) <- runEff $ runLogCollect $ runClockFake fixtureStart $ program client
        (result,) <$> seen


-- | A program's result on the fakes, with the calls it made.
fake :: World -> Eff '[State World, State [FakeCall]] a -> (a, [FakeCall])
fake world program =
    let (result, _, calls) = runPureEff $ runFake world program
     in (result, calls)


-- | A fixture under @github/@. The paged pairs (@conversation-paged-*@,
-- @conversation-threads-paged-*@ and @conversation-reviews-paged-*@) are
-- derived from @activity-paged-1.json@: one connection's first page is
-- cut in two (the comments 5 and 3, the threads 2 and 2, the reviews 2
-- and 1), the stated count on both pages, @hasNextPage@ true on the
-- first, the cursors continuing the captures' numbering; the second page
-- carries that connection alone. Every thread node carries the captures'
-- @resolvedBy@ key, which the thread decoder reads into the resolution
-- (the conversation group's haddock in "AgentSessionTools.GitHub.WireTest").
gh :: FilePath -> IO LBS.ByteString
gh name = fixtureFile $ "github/" <> name


-- | The request line of an answer not sent, else the answer as it was.
requestLine :: (Show a) => Either ApiFailure (WriteAnswer a) -> Either String T.Text
requestLine = \case
    Right (NotSent request) -> Right $ writeRequestLine request
    other -> Left $ show other


-- | Draft 5821 by @example-user@, as the search lists it.
draft5821 :: PullSummary
draft5821 = summaryWith 5821 "example-user" Open Draft (utc 1 0)


-- | A pull request to open from @feature-2@ into @main@, titled @T@,
-- with no body, ready.
plainNew :: NewPull
plainNew = NewPull {head = branch "feature-2", base = branch "main", title = title "T", body = "", readiness = Ready}


-- | The listing by head and base recorded, from the branch into the base.
listedFromHead :: T.Text -> T.Text -> FakeCall
listedFromHead headBranch base =
    ListedOpenPullsFromHead ListedOpenPullsFromHeadData {headBranch = branch headBranch, base = branch base}


-- | 200 with a JSON body.
ok :: LBS.ByteString -> Response
ok = jsonReply status200 []


-- | 404 as GitHub sends it.
missing :: Response
missing = jsonReply status404 [] "{\"message\":\"Not Found\"}"


-- | A raw reply, decoded.
decoded :: (Value -> Parser a) -> LBS.ByteString -> IO a
decoded decode raw = do
    value <- assertRight $ eitherDecode raw
    assertRight $ parseEither decode value
