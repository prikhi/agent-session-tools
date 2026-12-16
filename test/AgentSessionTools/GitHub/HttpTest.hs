{- | The request path against a local server, on the fake clock: paging
with the last-page count, GraphQL answers and cursor paging, statuses,
the User-Agent on every request, the token as a Bearer header and in no
output or log event, spacing, retries and rate limits, every wait through
the clock.
-}
module AgentSessionTools.GitHub.HttpTest
    ( tests
    ) where

import Control.Monad (join, (>=>))
import Data.Aeson (Value, object, withObject, (.:), (.=))
import Data.Aeson.Types (Parser, parseJSON)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (NominalDiffTime, addUTCTime)
import Effectful (Eff, IOE, runEff)
import Hedgehog (evalIO, forAll, property, withTests, (===))
import Network.HTTP.Types (status200, status302, status401, status403, status404, status429, status500, status503)
import Network.Wai (Response, responseLBS)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))
import Test.Tasty.Hedgehog (testProperty)

import Data.Aeson qualified as Aeson
import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString.Char8 qualified as BC
import Data.ByteString.Lazy qualified as LBS
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Hedgehog.Gen qualified as Gen
import Hedgehog.Range qualified as Range

import AgentSessionTools.Assert (assertLeft, assertNotContains, assertRight)
import AgentSessionTools.Clock (Clock)
import AgentSessionTools.Fake (runClockFake, runLogCollect)
import AgentSessionTools.Fixture
    ( Handler
    , Recorded (..)
    , fixtureStart
    , jsonReply
    , newCounter
    , queryOf
    , testClient
    , testTokenText
    , withFixture
    , withRefusedPort
    )
import AgentSessionTools.GitHub.Failure (ApiFailure (..), PagingProblem (..), TransportProblem (..), describeApiFailure)
import AgentSessionTools.GitHub.Internal.Http
    ( getGraphQLPages
    , getOne
    , getPages
    , nextStart
    , postGraphQL
    , postOne
    , readSpacing
    , writeSpacing
    )
import AgentSessionTools.GitHub.Internal.Http.Paging (Connection, decodeConnection)
import AgentSessionTools.GitHub.Internal.Http.Types (UserAgent (..), githubApi, renderBaseUrl, toolUserAgent)
import AgentSessionTools.GitHub.Types (ApiPath, Seconds (..), apiPath, graphqlPath)
import AgentSessionTools.Log (Log, LogEvent (..), renderLogEvent)


-- | The groups.
tests :: TestTree
tests =
    testGroup
        "Http"
        [ paging
        , graphql
        , statuses
        , userAgent
        , token
        , spacing
        , retries
        , rateLimits
        ]


paging :: TestTree
paging =
    testGroup
        "paging"
        [ testCase
            "follows next links over three pages at per_page=100, under the root on another path, and checks the last page named"
            $ withFixture (numbers 250 Nothing)
            $ \port seen -> do
                client <- testClient port
                (result, _, _) <- run $ getPages client items [] int
                assertRight result >>= (@?= [1 .. 250])
                requests <- seen
                map (lookup "per_page" . queryOf) requests @?= replicate 3 (Just (Just "100"))
                map (.path) requests @?= [["items"], ["repositories", "1", "items"], ["repositories", "1", "items"]]
        , testCase "a last page the first reply named but the listing never reached is refused" $
            withFixture (numbers 250 (Just 4)) $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ getPages client items [] int
                assertLeft result >>= (@?= PagingBroken (PageCountMismatch 4 3))
        , testCase "a null page is an empty listing; an empty page with a next link is refused" $ do
            withFixture (\_ -> pure $ jsonReply status200 [] "null") $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ getPages client items [] int
                assertRight result >>= (@?= [])
            withFixture (\r -> linkTo ("http://127.0.0.1:" <> portOf r <> "/items?page=2") "[]" r) $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ getPages client items [] int
                assertLeft result >>= (@?= PagingBroken EmptyPageWithNext)
        , testCase "a next link to another host is refused and not followed" $
            withFixture (\_ -> pure $ jsonReply status200 [] "[]") $ \otherPort otherSeen ->
                withFixture (linkTo ("http://127.0.0.1:" <> BC.pack (show otherPort) <> "/items?page=2") "[1]") $ \port _ -> do
                    client <- testClient port
                    (result, _, _) <- run $ getPages client items [] int
                    assertLeft result >>= \case
                        PagingBroken (ForeignLink _) -> pure ()
                        other -> fail $ "expected a foreign link, got " <> show other
                    otherSeen >>= (@?= 0) . length
        , testCase "a next link to a page already fetched is refused" $
            withFixture (\r -> linkTo ("http://127.0.0.1:" <> portOf r <> "/items?per_page=100") "[1]" r) $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ getPages client items [] int
                assertLeft result >>= \case
                    PagingBroken (RepeatedLink _) -> pure ()
                    other -> fail $ "expected a repeated link, got " <> show other
        , testProperty "any number of entries comes back whole and in order" $ withTests 20 $ property $ do
            n <- forAll $ Gen.int $ Range.linear 0 250
            result <- evalIO $ withFixture (numbers n Nothing) $ \port _ -> do
                client <- testClient port
                (r, _, _) <- run $ getPages client items [] int
                pure r
            result === Right [1 .. n]
        ]
  where
    -- A page of the body given, linking to the URL as the next page.
    linkTo url body _ = pure $ jsonReply status200 [("link", "<" <> url <> ">; rel=\"next\"")] body
    portOf r = maybe "0" (BC.takeWhileEnd (/= ':')) $ lookup "host" r.headers


graphql :: TestTree
graphql =
    testGroup
        "GraphQL"
        [ testCase "the query and its variables are posted to /graphql; the answer's data is decoded" $
            withFixture (\_ -> pure $ jsonReply status200 [] "{\"data\":{\"x\":1}}") $ \port seen -> do
                client <- testClient port
                (result, _, _) <- run $ postGraphQL client "query { x }" (object ["n" .= (1 :: Int)]) (withObject "d" (.: "x"))
                assertRight result >>= (@?= (1 :: Int))
                [r] <- seen
                (r.method, r.path) @?= ("POST", ["graphql"])
                Aeson.decode r.body @?= Just (object ["query" .= ("query { x }" :: Text), "variables" .= object ["n" .= (1 :: Int)]])
        , testCase
            "errors with HTTP 200 are read by their type: not found, forbidden and insufficient scopes, rate limited with the headers' wait, and the rest as messages"
            $ do
                failing (Just "NOT_FOUND") >>= (@?= NotFound graphqlPath)
                failing (Just "FORBIDDEN") >>= (@?= Challenged)
                failing (Just "INSUFFICIENT_SCOPES") >>= (@?= Challenged)
                failing (Just "RATE_LIMITED") >>= (@?= RateLimited (Seconds 9))
                failing (Just "SOMETHING_ELSE") >>= (@?= GraphQLErrors ["m"])
                failing Nothing >>= (@?= GraphQLErrors ["m"])
        , testCase "cursor paging: after moves along the end cursors, and the nodes are checked against totalCount" $
            withFixture (cursorPages 250 250) $ \port seen -> do
                client <- testClient port
                (result, _, _) <-
                    run $ getGraphQLPages client "query($after: String) { things(after: $after) { nodes } }" KeyMap.empty things
                assertRight result >>= (@?= [1 .. 250])
                requests <- seen
                map (afterOf . (.body)) requests @?= [Nothing, Just "c1", Just "c2"]
        , testCase "a totalCount other than the nodes collected is refused" $
            withFixture (cursorPages 250 251) $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ getGraphQLPages client "q" KeyMap.empty things
                assertLeft result >>= (@?= PagingBroken (CountMismatch 251 250))
        , testCase "an empty page that says more follows, and a cursor already used, are refused" $ do
            withFixture (\_ -> pure $ connection [] True (Just "c1") 5) $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ getGraphQLPages client "q" KeyMap.empty things
                assertLeft result >>= (@?= PagingBroken EmptyPageWithNext)
            withFixture (\_ -> pure $ connection [1, 2] True (Just "c1") 4) $ \port seen -> do
                client <- testClient port
                (result, _, _) <- run $ getGraphQLPages client "q" KeyMap.empty things
                assertLeft result >>= (@?= PagingBroken (RepeatedLink "c1"))
                seen >>= (@?= 2) . length
        ]
  where
    failing typ = withFixture (\_ -> pure $ answer typ) $ \port _ -> do
        client <- testClient port
        (result, _, _) <- run $ postGraphQL client "query { x }" (object []) anyValue
        assertLeft result
    answer typ =
        jsonReply status200 [("retry-after", "9")] $
            Aeson.encode $
                object
                    [ "data" .= Aeson.Null
                    , "errors" .= [object $ ["message" .= ("m" :: Text)] <> maybe [] (\t -> ["type" .= (t :: Text)]) typ]
                    ]


statuses :: TestTree
statuses =
    testGroup
        "statuses"
        [ testCase "a 404 is NotFound with the path" $
            withFixture (\_ -> pure $ jsonReply status404 [] "{\"message\":\"Not Found\"}") $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ getOne client version [] anyValue
                assertLeft result >>= (@?= NotFound version)
        , testCase "a 401, and a 403 with no rate-limit header, are Challenged" $ do
            withFixture (\_ -> pure $ jsonReply status401 [] "{\"message\":\"Bad credentials\"}") $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ getOne client version [] anyValue
                assertLeft result >>= (@?= Challenged)
            withFixture (\_ -> pure $ jsonReply status403 [("x-ratelimit-remaining", "12")] "{\"message\":\"no\"}") $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ getOne client version [] anyValue
                assertLeft result >>= (@?= Challenged)
        , testCase "a 500 is ServerError, not retried" $
            withFixture (\_ -> pure $ jsonReply status500 [] "{}") $ \port seen -> do
                client <- testClient port
                (result, _, _) <- run $ getOne client version [] anyValue
                assertLeft result >>= (@?= ServerError 500)
                seen >>= (@?= 1) . length
        , testCase "a redirect is UnexpectedStatus and not followed, so the token stays on the API host" $
            withFixture (\_ -> pure $ jsonReply status200 [] "{}") $ \otherPort otherSeen ->
                withFixture
                    (\_ -> pure $ responseLBS status302 [("location", "http://127.0.0.1:" <> BC.pack (show otherPort) <> "/x")] "")
                    $ \port _ -> do
                        client <- testClient port
                        (result, _, _) <- run $ getOne client version [] anyValue
                        assertLeft result >>= (@?= UnexpectedStatus 302)
                        otherSeen >>= (@?= 0) . length
        , testCase "a body that does not decode is Undecodable, naming the field" $
            withFixture (\_ -> pure $ jsonReply status200 [] "{\"other\":1}") $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ getOne client version [] versionField
                assertLeft result >>= \case
                    Undecodable why | "version" `T.isInfixOf` why -> pure ()
                    other -> fail $ "expected Undecodable naming version, got " <> show other
        ]


userAgent :: TestTree
userAgent =
    testCase
        "every request carries the tool's User-Agent, GitHub's media type and the API version; the production root is api.github.com"
        $ withFixture (numbers 150 Nothing)
        $ \port seen -> do
            client <- testClient port
            _ <- run $ getPages client items [] int
            _ <- run $ getOne client version [] anyValue
            requests <- seen
            length requests @?= 3
            renderBaseUrl githubApi @?= "https://api.github.com"
            map (lookup "user-agent" . (.headers)) requests @?= replicate 3 (Just $ TE.encodeUtf8 toolUserAgent.unUserAgent)
            T.isPrefixOf "agent-session-tools/" toolUserAgent.unUserAgent @?= True
            map (lookup "accept" . (.headers)) requests @?= replicate 3 (Just "application/vnd.github+json")
            map (lookup "x-github-api-version" . (.headers)) requests @?= replicate 3 (Just "2022-11-28")


token :: TestTree
token =
    testGroup
        "token"
        [ testCase "the token goes to the API host as a Bearer header" $
            withFixture (\_ -> pure $ jsonReply status200 [] "{}") $ \port seen -> do
                client <- testClient port
                _ <- run $ getOne client version [] anyValue
                seen >>= (@?= [Just $ "Bearer " <> TE.encodeUtf8 testTokenText]) . map (lookup "authorization" . (.headers))
        , testCase
            "a refused connection: the read is sent again after the retry waits, then NoReply; the error and the log hold no token"
            $ withRefusedPort
            $ \port -> do
                client <- testClient port
                (result, waits, events) <- run $ getOne client version [] anyValue
                failure <- assertLeft result
                failure @?= NoReply ConnectionRefused
                waits @?= [0.5, 1]
                events @?= [Retried version 1 0.5, Retried version 2 1]
                assertNotContains testTokenText $ T.pack $ show failure
                assertNotContains testTokenText $ describeApiFailure failure
                mapM_ (assertNotContains testTokenText . renderLogEvent) events
        ]


spacing :: TestTree
spacing =
    testGroup
        "spacing"
        [ testCase "nextStart: now at first or when the spacing has passed, else the spacing after (pure)" $ do
            nextStart 0.3 fixtureStart Nothing @?= fixtureStart
            nextStart 0.3 (addUTCTime 1 fixtureStart) (Just fixtureStart) @?= addUTCTime 1 fixtureStart
            nextStart 0.3 (addUTCTime 0.1 fixtureStart) (Just fixtureStart) @?= addUTCTime 0.3 fixtureStart
        , testCase
            "reads start readSpacing apart, a write writeSpacing after the previous request, a read after it readSpacing; nothing sleeps"
            $ withFixture (\_ -> pure $ jsonReply status200 [] "{}")
            $ \port _ -> do
                client <- testClient port
                (_, waits, _) <- run $ do
                    mapM_ (\_ -> getOne client version [] anyValue) [1 .. 3 :: Int]
                    _ <- postOne client version (object []) anyValue
                    getOne client version [] anyValue
                waits @?= [readSpacing, readSpacing, writeSpacing, readSpacing]
        ]


retries :: TestTree
retries =
    testGroup
        "retries"
        [ testCase "a read that gets 503 twice is sent again after each retry wait, through the clock, and succeeds" $ do
            hit <- newCounter
            let handler _ = do
                    n <- hit
                    pure $
                        if n < 3
                            then jsonReply status503 [] "{}"
                            else jsonReply status200 [] "{\"version\":\"1\"}"
            withFixture handler $ \port seen -> do
                client <- testClient port
                (result, waits, events) <- run $ getOne client version [] anyValue
                _ <- assertRight result
                seen >>= (@?= 3) . length
                waits @?= [0.5, 1]
                events @?= [Retried version 1 0.5, Retried version 2 1]
        , testCase "a read that gets 503 three times is ServerError after the last" $
            withFixture (\_ -> pure $ jsonReply status503 [] "{}") $ \port seen -> do
                client <- testClient port
                (result, waits, _) <- run $ getOne client version [] anyValue
                assertLeft result >>= (@?= ServerError 503)
                seen >>= (@?= 3) . length
                waits @?= [0.5, 1]
        , testCase "a write is never sent again" $
            withFixture (\_ -> pure $ jsonReply status503 [] "{}") $ \port seen -> do
                client <- testClient port
                (result, waits, _) <- run $ postOne client version (object []) anyValue
                assertLeft result >>= (@?= ServerError 503)
                seen >>= (@?= 1) . length
                waits @?= []
        ]


rateLimits :: TestTree
rateLimits =
    testGroup
        "rate limits"
        [ testCase "a read that hits a limit waits retry-after through the clock and is sent again" $ do
            hit <- newCounter
            let handler _ = do
                    n <- hit
                    pure $ if n == 1 then jsonReply status403 [("retry-after", "7")] "{}" else jsonReply status200 [] "{}"
            withFixture handler $ \port seen -> do
                client <- testClient port
                (result, waits, events) <- run $ getOne client version [] anyValue
                _ <- assertRight result
                waits @?= [7]
                seen >>= (@?= 2) . length
                events @?= [RateLimitWait version (Seconds 7)]
        , testCase "a write that hits a limit is not sent again, and nothing was written" $
            withFixture (\_ -> pure $ jsonReply status429 [("retry-after", "1")] "{}") $ \port seen -> do
                client <- testClient port
                (result, waits, _) <- run $ postOne client version (object []) anyValue
                assertLeft result >>= (@?= RateLimited (Seconds 1))
                seen >>= (@?= 1) . length
                waits @?= []
        , testCase "a spent hourly limit fails at once with the wait to its reset, no wait made"
            $ withFixture
                (\_ -> pure $ jsonReply status403 [("x-ratelimit-remaining", "0"), ("x-ratelimit-reset", "1767229200")] "{}")
            $ \port seen -> do
                client <- testClient port
                (result, waits, _) <- run $ getOne client version [] anyValue
                assertLeft result >>= (@?= RateLimited (Seconds 3600))
                waits @?= []
                seen >>= (@?= 1) . length
        ]


-- | Run request-path calls on the fake clock with the log collected: the
-- result, the waits made, the events.
run :: Eff '[Clock, Log, IOE] a -> IO (a, [NominalDiffTime], [LogEvent])
run program = do
    ((a, waits), events) <- runEff $ runLogCollect $ runClockFake fixtureStart program
    pure (a, waits, events)


-- | A listing of 1 to @n@ at @/items@, paged by @per_page@ and @page@, the
-- next and last links under @/repositories/1/items@ as GitHub writes
-- them; the last page named can be made to lie.
numbers :: Int -> Maybe Int -> Handler
numbers n claimedLast request = do
    let query = queryOf request
        param k d = maybe d (read . BC.unpack) $ join (lookup k query)
        size = param "per_page" 30 :: Int
        page = param "page" 1 :: Int
        entries = take size $ drop ((page - 1) * size) [1 .. n]
        pages = max 1 $ (n + size - 1) `div` size
        self = "http://" <> fromMaybe "" (lookup "host" request.headers)
        link k = "<" <> self <> "/repositories/1/items?per_page=" <> BC.pack (show size) <> "&page=" <> BC.pack (show k) <> ">"
        header =
            [ ("link", link (page + 1) <> "; rel=\"next\", " <> link (fromMaybe pages claimedLast) <> "; rel=\"last\"")
            | page < pages
            ]
    pure $ jsonReply status200 header $ Aeson.encode entries


-- | A connection of 1 to @n@ in pages of 100 under @data.repository.things@,
-- the cursor of page @k@ being @ck@, stating the total given.
cursorPages :: Int -> Int -> Handler
cursorPages n total request = do
    let page = maybe 1 (\c -> 1 + read (T.unpack $ T.drop 1 c)) $ afterOf request.body :: Int
        nodes = take 100 $ drop ((page - 1) * 100) [1 .. n]
        more = page * 100 < n
        cursor = if null nodes then Nothing else Just $ "c" <> T.pack (show page)
    pure $ connection nodes more cursor total


-- | A connection answer under @data.repository.things@.
connection :: [Int] -> Bool -> Maybe Text -> Int -> Response
connection nodes more cursor total =
    jsonReply status200 [] $
        Aeson.encode $
            object
                [ "data"
                    .= object
                        [ "repository"
                            .= object
                                [ "things"
                                    .= object
                                        [ "nodes" .= nodes
                                        , "pageInfo" .= object ["hasNextPage" .= more, "endCursor" .= cursor]
                                        , "totalCount" .= total
                                        ]
                                ]
                        ]
                ]


-- | The @after@ variable of a GraphQL request body.
afterOf :: LBS.ByteString -> Maybe Text
afterOf body = case Aeson.decode body of
    Just (Aeson.Object o)
        | Just (Aeson.Object variables) <- KeyMap.lookup "variables" o
        , Just (Aeson.String cursor) <- KeyMap.lookup "after" variables ->
            Just cursor
    _ -> Nothing


-- | The connection under @data.repository.things@, its nodes as numbers.
things :: Value -> Parser (Connection Int)
things = withObject "data" (.: "repository") >=> withObject "repository" (.: "things") >=> decodeConnection int


items, version :: ApiPath
items = apiPath ["items"]
version = apiPath ["version"]


int :: Value -> Parser Int
int = parseJSON


-- | The @version@ field.
versionField :: Value -> Parser Text
versionField = withObject "v" (.: "version")


-- | Accept any JSON: for tests about the reply, not its shape.
anyValue :: Value -> Parser Value
anyValue = pure
