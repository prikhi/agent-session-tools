{- | The Pulls and Activity effects' GitHub interpreters against a local
server laid out as GitHub's API is, answering with the recorded replies,
and the fakes with the same world, for the same program: equal results.
Each operation's requests are counted against the constant beside it.
-}
module AgentSessionTools.GitHub.EffectsTest
    ( tests
    ) where

import Control.Monad (join)
import Data.Aeson (Key, Value (..), eitherDecode, object, (.=))
import Data.Aeson.Types (Parser, parseEither)
import Data.Functor (void)
import Data.List (sort)
import Data.Maybe (fromMaybe)
import Effectful (Eff, IOE, runEff, runPureEff, (:>))
import Effectful.State.Static.Local (State)
import Network.HTTP.Types (HeaderName, status200, status404)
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
import AgentSessionTools.Build (repository, summary, utc)
import AgentSessionTools.Clock (Clock)
import AgentSessionTools.Fake (FakeCall (..), World (..), emptyWorld, runClockFake, runFake, runLogCollect)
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
import AgentSessionTools.GitHub.Activity (Comment (..), Conversation (..), PullActivity (..))
import AgentSessionTools.GitHub.Client (Client)
import AgentSessionTools.GitHub.Effect.Activity
    ( Activity
    , getActivity
    , getActivityRequests
    , getConversation
    , getConversationRequests
    , runActivityGitHub
    )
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
import AgentSessionTools.GitHub.Failure (ApiFailure (..), EntryCounts (..), PageCounts (..), PagingProblem (..))
import AgentSessionTools.GitHub.Fake (runActivityFake, runPullsFake)
import AgentSessionTools.GitHub.Internal.Http.Paging (Connection (..))
import AgentSessionTools.GitHub.Internal.Wire (SearchPage (..), decodePull, decodePullSummary, decodeSearchPage)
import AgentSessionTools.GitHub.Internal.Wire.Activity (ActivityReply (..), activityOf, decodeActivityReply)
import AgentSessionTools.GitHub.Internal.Wire.Conversation (ConversationReply (..), decodeConversationReply)
import AgentSessionTools.GitHub.Pull (FileStatus (..), PullFile (..), PullRequest, PullState (..), PullSummary (..))
import AgentSessionTools.GitHub.Types (Path (..), PullNumber (..))
import AgentSessionTools.Log (Log)


-- | The parity cases and the request counts.
tests :: TestTree
tests =
    testGroup
        "Effects"
        [ testCase "getPull: found, and missing as NotFound at the same path; one request each" $ do
            raw <- gh "pull-open.json"
            pull <- decoded decodePull raw
            let world = emptyWorld {pulls = Map.fromList [(repository, [pull])]}
                handler request = pure $ case request.path of
                    ["repos", "example-org", "example-repo", "pulls", "5821"] -> ok raw
                    _ -> missing
                program :: (Pulls :> es) => Eff es (Either ApiFailure PullRequest, Either ApiFailure PullRequest)
                program = (,) <$> getPull repository (PullNumber 5821) <*> getPull repository (PullNumber 13)
            (real, seen) <- viaServer handler $ \client -> runPullsGitHub client program
            let (onFake, calls) = fake world $ runPullsFake program
            real @?= onFake
            real @?= (Right pull, Left $ NotFound $ pullPath repository $ PullNumber 13)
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
            (overflow, _) <- viaServer (\_ -> pure $ search 101 False) $ \client -> runPullsGitHub client $ listMyOpenPulls repository
            overflow @?= Left (PagingBroken $ CountMismatch EntryCounts {stated = 101, collected = 0})
        , testCase "getFiles: every page followed and the last page checked; the fake holds the same list; one request per page" $ do
            let files =
                    [ PullFile {path = Path $ "src/file-" <> T.pack (show number) <> ".hs", status = FileModified}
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
                    @?= [ GotActivity (PullNumber 102190) fixtureStart
                        , GotActivity (PullNumber 102190) window
                        , GotActivity (PullNumber 13) fixtureStart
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
        , testCase "a blocked world fails every read with its failure, the calls logged in order" $ do
            let world = emptyWorld {blockedBy = Just Challenged}
                program :: (Pulls :> es, Activity :> es) => Eff es [Either ApiFailure ()]
                program =
                    sequence
                        [ void <$> getPull repository (PullNumber 1)
                        , void <$> listMyOpenPulls repository
                        , void <$> getFiles repository (PullNumber 1)
                        , void <$> getActivity repository (PullNumber 1) fixtureStart
                        , void <$> getConversation repository (PullNumber 1)
                        ]
                calls =
                    [ GotPull (PullNumber 1)
                    , ListedMyOpenPulls
                    , GotFiles (PullNumber 1)
                    , GotActivity (PullNumber 1) fixtureStart
                    , GotConversation (PullNumber 1)
                    ]
            fake world (runPullsFake $ runActivityFake program) @?= (replicate 5 (Left Challenged), calls)
        ]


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
            [ object ["filename" .= ("src/file-" <> T.pack (show number) <> ".hs"), "status" .= ("modified" :: T.Text)]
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
-- carries that connection alone.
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
