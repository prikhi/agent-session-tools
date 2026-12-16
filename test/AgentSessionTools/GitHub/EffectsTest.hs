{- | The Pulls and Activity effects' GitHub interpreters against a local
server laid out as GitHub's API is, answering with the recorded replies,
and the fakes with the same world, for the same program: equal results.
Each operation's requests are counted against the constant beside it.
-}
module AgentSessionTools.GitHub.EffectsTest
    ( tests
    ) where

import Control.Monad (join, (>=>))
import Data.Aeson (Value (..), eitherDecode, object, (.:), (.=))
import Data.Aeson.Types (Parser, parseEither)
import Data.Functor (void)
import Data.Maybe (fromMaybe)
import Effectful (Eff, IOE, runEff, runPureEff, (:>))
import Effectful.State.Static.Local (State)
import Network.HTTP.Types (status200, status404)
import Network.Wai (Response)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

import Data.Aeson qualified as Aeson
import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString.Char8 qualified as BC
import Data.ByteString.Lazy qualified as LBS
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertRight)
import AgentSessionTools.Build (repo, utc)
import AgentSessionTools.Clock (Clock)
import AgentSessionTools.Fake
    ( FakeCall (..)
    , World (..)
    , emptyWorld
    , runActivityFake
    , runClockFake
    , runFake
    , runLogCollect
    , runPullsFake
    )
import AgentSessionTools.Fixture
    ( Handler
    , Recorded (..)
    , fixtureFile
    , fixtureStart
    , jsonReply
    , queryOf
    , testClient
    , withFixture
    )
import AgentSessionTools.GitHub.Activity (PullActivity (..))
import AgentSessionTools.GitHub.Client (Client)
import AgentSessionTools.GitHub.Effect.Activity (Activity, getActivity, getActivityRequests, runActivityGitHub)
import AgentSessionTools.GitHub.Effect.Pulls
    ( Pulls
    , getFiles
    , getFilesRequests
    , getPull
    , getPullRequests
    , listMyOpenPulls
    , listMyOpenPullsRequests
    , pullFilesPath
    , pullPath
    , runPullsGitHub
    )
import AgentSessionTools.GitHub.Failure (ApiFailure (..), PagingProblem (..))
import AgentSessionTools.GitHub.Internal.Http.Paging (Connection (..))
import AgentSessionTools.GitHub.Internal.Wire (SearchPage (..), decodePull, decodePullSummary, decodeSearchPage)
import AgentSessionTools.GitHub.Internal.Wire.Activity (ActivityReply (..), activityOf, decodeActivityReply)
import AgentSessionTools.GitHub.Pull (FileStatus (..), PullFile (..), PullRequest, PullSummary (..))
import AgentSessionTools.GitHub.Types (Path (..), PullNumber (..), graphqlPath)
import AgentSessionTools.Log (Log)


-- | The parity cases and the request counts.
tests :: TestTree
tests =
    testGroup
        "Effects"
        [ testCase "getPull: found, and missing as NotFound at the same path; one request each" $ do
            raw <- gh "pull-open.json"
            pull <- decoded decodePull raw
            let world = emptyWorld {pulls = Map.fromList [(repo, [pull])]}
                handler r = pure $ case r.path of
                    ["repos", "example-org", "example-repo", "pulls", "5821"] -> ok raw
                    _ -> missing
                program :: (Pulls :> es) => Eff es (Either ApiFailure PullRequest, Either ApiFailure PullRequest)
                program = (,) <$> getPull repo (PullNumber 5821) <*> getPull repo (PullNumber 13)
            (real, seen) <- viaServer handler $ \c -> runPullsGitHub c program
            let (onFake, calls) = fake world $ runPullsFake program
            real @?= onFake
            real @?= (Right pull, Left $ NotFound $ pullPath repo $ PullNumber 13)
            calls @?= [GotPull $ PullNumber 5821, GotPull $ PullNumber 13]
            length seen @?= 2 * getPullRequests
        , testCase
            "listMyOpenPulls: one search for the signed-in user's open pull requests, a page of 100; the fake lists the same"
            $ do
                raw <- gh "search-issues.json"
                page <- decoded (decodeSearchPage decodePullSummary) raw
                let world = emptyWorld {mine = Map.fromList [(repo, page.items)]}
                    handler r = pure $ case (r.path, queryOf r) of
                        (["search", "issues"], [("q", Just "repo:example-org/example-repo is:pr is:open author:@me"), ("per_page", Just "100")]) ->
                            ok raw
                        _ -> missing
                    program :: (Pulls :> es) => Eff es (Either ApiFailure [PullSummary])
                    program = listMyOpenPulls repo
                (real, seen) <- viaServer handler $ \c -> runPullsGitHub c program
                real @?= fst (fake world $ runPullsFake program)
                fmap (map (.number)) real @?= Right [PullNumber 5811]
                length seen @?= listMyOpenPullsRequests
        , testCase "a search that timed out, or states more matches than its page holds, is PagingBroken" $ do
            let search total incomplete =
                    ok $
                        Aeson.encode $
                            object ["total_count" .= (total :: Int), "incomplete_results" .= incomplete, "items" .= ([] :: [Value])]
            (timedOut, _) <- viaServer (\_ -> pure $ search 0 True) $ \c -> runPullsGitHub c $ listMyOpenPulls repo
            timedOut @?= Left (PagingBroken SearchIncomplete)
            let world = emptyWorld {failOn = \call -> if call == ListedMyOpenPulls then Just (PagingBroken SearchIncomplete) else Nothing}
            fst (fake world $ runPullsFake $ listMyOpenPulls repo) @?= timedOut
            (overflow, _) <- viaServer (\_ -> pure $ search 101 False) $ \c -> runPullsGitHub c $ listMyOpenPulls repo
            overflow @?= Left (PagingBroken $ CountMismatch 101 0)
        , testCase "getFiles: every page followed and the last page checked; the fake holds the same list; one request per page" $ do
            let files = [PullFile {path = Path $ "src/file-" <> T.pack (show i) <> ".hs", status = FileModified} | i <- [1 .. 250 :: Int]]
                world = emptyWorld {pullFiles = Map.fromList [((repo, PullNumber 7), files)]}
                program :: (Pulls :> es) => Eff es (Either ApiFailure [PullFile])
                program = getFiles repo (PullNumber 7)
            (real, seen) <- viaServer (filesPages 250 Nothing) $ \c -> runPullsGitHub c program
            real @?= fst (fake world $ runPullsFake program)
            fmap length real @?= Right 250
            length seen @?= getFilesRequests 250
            map (.path) seen @?= replicate 3 ["repos", "example-org", "example-repo", "pulls", "7", "files"]
        , testCase
            "getFiles: a last page the first reply named but never reached is refused; a missing pull request is NotFound at the files path"
            $ do
                (lied, _) <- viaServer (filesPages 250 (Just 4)) $ \c -> runPullsGitHub c $ getFiles repo (PullNumber 7)
                lied @?= Left (PagingBroken $ PageCountMismatch 4 3)
                (gone, _) <- viaServer (\_ -> pure missing) $ \c -> runPullsGitHub c $ getFiles repo (PullNumber 8)
                gone @?= Left (NotFound $ pullFilesPath repo $ PullNumber 8)
                gone @?= fst (fake emptyWorld $ runPullsFake $ getFiles repo (PullNumber 8))
        , testCase "getActivity: whole, then cut at a window, then missing as NotFound at the GraphQL path; one request each" $ do
            raw <- gh "activity-full.json"
            reply <- decoded (Aeson.withObject "reply" (.: "data") >=> decodeActivityReply) raw
            let held =
                    activityOf
                        reply.pull
                        reply.comments.nodes
                        reply.reviews.nodes
                        reply.threads.nodes
                        reply.timeline.nodes
                        reply.checks.nodes
                world = emptyWorld {activity = Map.fromList [((repo, PullNumber 102190), held)]}
                handler r = pure $ case (r.path, numberOf r.body) of
                    (["graphql"], Just 102190) -> ok raw
                    (["graphql"], _) -> noPullRequest
                    _ -> missing
                window = utc 0 0
                program :: (Activity :> es) => Eff es [Either ApiFailure PullActivity]
                program =
                    sequence
                        [ getActivity repo (PullNumber 102190) fixtureStart
                        , getActivity repo (PullNumber 102190) window
                        , getActivity repo (PullNumber 13) fixtureStart
                        ]
            (real, seen) <- viaServer handler $ \c -> runActivityGitHub c program
            let (onFake, calls) = fake world $ runActivityFake program
            real @?= onFake
            map (fmap (length . (.comments))) real @?= [Right 6, Right 3, Left $ NotFound graphqlPath]
            calls
                @?= [ GotActivity (PullNumber 102190) fixtureStart
                    , GotActivity (PullNumber 102190) window
                    , GotActivity (PullNumber 13) fixtureStart
                    ]
            length seen @?= 3 * getActivityRequests
        , testCase "a blocked world fails every read with its failure, the calls logged in order" $ do
            let world = emptyWorld {blockedBy = Just Challenged}
                program :: (Pulls :> es, Activity :> es) => Eff es [Either ApiFailure ()]
                program =
                    sequence
                        [ void <$> getPull repo (PullNumber 1)
                        , void <$> listMyOpenPulls repo
                        , void <$> getFiles repo (PullNumber 1)
                        , void <$> getActivity repo (PullNumber 1) fixtureStart
                        ]
                calls =
                    [ GotPull (PullNumber 1)
                    , ListedMyOpenPulls
                    , GotFiles (PullNumber 1)
                    , GotActivity (PullNumber 1) fixtureStart
                    ]
            fake world (runPullsFake $ runActivityFake program) @?= (replicate 4 (Left Challenged), calls)
        ]


-- | The @number@ variable of a GraphQL request body.
numberOf :: LBS.ByteString -> Maybe Int
numberOf body = case Aeson.decode body of
    Just (Object o)
        | Just (Object variables) <- KeyMap.lookup "variables" o
        , Just (Number n) <- KeyMap.lookup "number" variables ->
            Just $ round n
    _ -> Nothing


-- | GitHub's answer about a pull request it does not have: HTTP 200, the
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
filesPages n claimedLast request = do
    let query = queryOf request
        param k d = maybe d (read . BC.unpack) $ join (lookup k query)
        size = param "per_page" 30 :: Int
        page = param "page" 1 :: Int
        entries =
            [ object ["filename" .= ("src/file-" <> T.pack (show i) <> ".hs"), "status" .= ("modified" :: T.Text)]
            | i <- take size $ drop ((page - 1) * size) [1 .. n]
            ]
        pages = max 1 $ (n + size - 1) `div` size
        self = "http://" <> fromMaybe "" (lookup "host" request.headers)
        link k =
            "<"
                <> self
                <> "/repos/example-org/example-repo/pulls/7/files?per_page="
                <> BC.pack (show size)
                <> "&page="
                <> BC.pack (show k)
                <> ">"
        header =
            [ ("link", link (page + 1) <> "; rel=\"next\", " <> link (fromMaybe pages claimedLast) <> "; rel=\"last\"")
            | page < pages
            ]
    pure $ jsonReply status200 header $ Aeson.encode entries


-- | A program's result through the real interpreter on a local server, on
-- the fake clock, and the requests the server saw.
viaServer :: Handler -> (Client -> Eff '[Clock, Log, IOE] a) -> IO (a, [Recorded])
viaServer handler program =
    withFixture handler $ \port seen -> do
        client <- testClient port
        ((a, _), _) <- runEff $ runLogCollect $ runClockFake fixtureStart $ program client
        (a,) <$> seen


-- | A program's result on the fakes, with the calls it made.
fake :: World -> Eff '[State World, State [FakeCall]] a -> (a, [FakeCall])
fake world program =
    let (a, _, calls) = runPureEff $ runFake world program
     in (a, calls)


-- | A fixture under @github/@.
gh :: FilePath -> IO LBS.ByteString
gh name = fixtureFile $ "github/" <> name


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
