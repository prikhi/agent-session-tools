{- | The request layer against a local server, on the fake clock: paging
with the last-page count, GraphQL replies and cursor paging, statuses,
the User-Agent on every request, the token as a Bearer header and in no
output or log event, spacing by the request's kind, retries and rate
limits, every wait through the clock; the redirect read, whose second
request leaves the API path with the User-Agent and no token, and the
empty-bodied post, whose 401 reaches the rerun stop with doctor next.
-}
module AgentSessionTools.GitHub.HttpTest
    ( tests
    ) where

import Control.Monad (join, (>=>))
import Data.Aeson (Value (..), object, withObject, (.:), (.=))
import Data.Aeson.Types (Parser, parseJSON)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (NominalDiffTime, addUTCTime)
import Effectful (Eff, IOE, runEff)
import Hedgehog (evalIO, forAll, property, withTests, (===))
import Network.HTTP.Types
    ( status200
    , status201
    , status302
    , status401
    , status403
    , status404
    , status409
    , status422
    , status429
    , status500
    , status503
    )
import Network.Wai (Response, responseLBS)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))
import Test.Tasty.Hedgehog (testProperty)

import Data.Aeson qualified as Aeson
import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString.Char8 qualified as BC
import Data.ByteString.Lazy qualified as LBS
import Data.ByteString.Lazy.Char8 qualified as LBC
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Hedgehog.Gen qualified as Gen
import Hedgehog.Range qualified as Range

import AgentSessionTools.Assert (assertContains, assertLeft, assertNotContains, assertRight)
import AgentSessionTools.Build (codedError, rejectedWrite)
import AgentSessionTools.Checks.Failure (RerunError (..))
import AgentSessionTools.Clock (Clock)
import AgentSessionTools.Fake (runClockFake, runLogCollect)
import AgentSessionTools.Fixture
    ( Handler
    , Recorded (..)
    , fixtureFile
    , fixtureStart
    , jsonReply
    , newCounter
    , queryOf
    , testClient
    , testTokenText
    , withFixture
    , withRefusedPort
    )
import AgentSessionTools.GitHub.Failure
    ( ApiFailure (..)
    , Challenge (..)
    , ChallengeReply (..)
    , EntryCounts (..)
    , PageCounts (..)
    , PagingProblem (..)
    , RejectedCode (..)
    , RejectedError (..)
    , RejectedReason (..)
    , RejectedWrite (..)
    , TransportProblem (..)
    , describeApiFailure
    )
import AgentSessionTools.GitHub.Internal.Http
    ( getGraphQLPages
    , getOne
    , getPages
    , getRedirectedBody
    , nextStart
    , patchOne
    , postEmpty
    , postGraphQL
    , postOne
    , readSpacing
    , writeSpacing
    )
import AgentSessionTools.GitHub.Internal.Http.Paging (Connection, WindowCut (..), decodeConnection)
import AgentSessionTools.GitHub.Internal.Http.Types
    ( GraphQLDocument (..)
    , UserAgent (..)
    , githubApi
    , renderBaseUrl
    , toolUserAgent
    )
import AgentSessionTools.GitHub.Types (ApiPath, PullNumber (..), Seconds (..), apiPath, graphqlPath)
import AgentSessionTools.Log (Log, LogEvent (..), RateLimitWaitData (..), RetriedData (..), renderLogEvent)
import AgentSessionTools.Render.Stop (renderStop)
import AgentSessionTools.Render.Stop.Checks (checksRerunStop)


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
        , redirects
        ]


paging :: TestTree
paging =
    testGroup
        "paging"
        [ testCase
            "follows next links over three pages at per_page=100, on the host on another path, and checks the last page named"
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
                assertLeft result >>= (@?= PagingBroken (PageCountMismatch PageCounts {named = 4, walked = 3}))
        , testCase "a null page is an empty listing; an empty page with a next link is refused" $ do
            withFixture (\_ -> pure $ jsonReply status200 [] "null") $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ getPages client items [] int
                assertRight result >>= (@?= [])
            withFixture (\request -> linkTo ("http://127.0.0.1:" <> portOf request <> "/items?page=2") "[]" request) $ \port _ -> do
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
                        other -> assertFailure $ "expected a foreign link, got " <> show other
                    otherSeen >>= (@?= 0) . length
        , testCase "a next link to a page already fetched is refused" $
            withFixture (\request -> linkTo ("http://127.0.0.1:" <> portOf request <> "/items?per_page=100") "[1]" request) $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ getPages client items [] int
                assertLeft result >>= \case
                    PagingBroken (RepeatedLink _) -> pure ()
                    other -> assertFailure $ "expected a repeated link, got " <> show other
        , testProperty "any number of entries comes back whole and in order" $ withTests 20 $ property $ do
            count <- forAll $ Gen.int $ Range.linear 0 250
            result <- evalIO $ withFixture (numbers count Nothing) $ \port _ -> do
                client <- testClient port
                (got, _, _) <- run $ getPages client items [] int
                pure got
            result === Right [1 .. count]
        ]
  where
    -- A page of the body given, linking to the URL as the next page.
    linkTo url body _ = pure $ jsonReply status200 [("link", "<" <> url <> ">; rel=\"next\"")] body
    portOf request = maybe "0" (BC.takeWhileEnd (/= ':')) $ lookup "host" request.headers


graphql :: TestTree
graphql =
    testGroup
        "GraphQL"
        [ testCase "the query and its variables are posted to /graphql; the reply's data is decoded" $
            withFixture (\_ -> pure $ jsonReply status200 [] "{\"data\":{\"x\":1}}") $ \port seen -> do
                client <- testClient port
                (result, _, _) <- run $ postGraphQL client (Query "query { x }") (object ["n" .= (1 :: Int)]) (withObject "d" (.: "x"))
                assertRight result >>= (@?= (1 :: Int))
                request <-
                    seen >>= \case
                        [one] -> pure one
                        other -> assertFailure $ "expected one request, got " <> show (length other)
                (request.method, request.path) @?= ("POST", ["graphql"])
                Aeson.decode request.body
                    @?= Just (object ["query" .= ("query { x }" :: Text), "variables" .= object ["n" .= (1 :: Int)]])
        , testCase
            "errors with HTTP 200 are read by their type: not found, forbidden and insufficient scopes, rate limited with the headers' wait, and the rest as messages"
            $ do
                failing (Just "NOT_FOUND") >>= (@?= NotFound graphqlPath)
                failing (Just "FORBIDDEN") >>= (@?= Challenged Challenge {how = GraphQLForbidden, said = Just "m"})
                failing (Just "INSUFFICIENT_SCOPES")
                    >>= (@?= Challenged Challenge {how = GraphQLForbidden, said = Just "m"})
                failing (Just "RATE_LIMITED") >>= (@?= RateLimited (Seconds 9))
                failing (Just "SOMETHING_ELSE") >>= (@?= GraphQLErrors ["m"])
                failing Nothing >>= (@?= GraphQLErrors ["m"])
        , testCase
            ( "a GraphQL refusal carries the messages of the errors typed FORBIDDEN or INSUFFICIENT_SCOPES alone,"
                <> " in GitHub's order, joined by a semicolon"
            )
            $ withFixture
                (\_ -> pure $ errorsReply [(Just "FORBIDDEN", "a"), (Nothing, "b"), (Just "INSUFFICIENT_SCOPES", "c")])
            $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ postGraphQL client (Query "query { x }") (object []) anyValue
                assertLeft result >>= (@?= Challenged Challenge {how = GraphQLForbidden, said = Just "a; c"})
        , testCase
            ( "a GraphQL refusal whose forbidden errors carry no message carries no words, never the text"
                <> " \"an error with no message\"; one with a message beside one without carries that message alone"
            )
            $ do
                withFixture (\_ -> pure $ errorObjectsReply [object ["type" .= ("FORBIDDEN" :: Text)]]) $ \port _ -> do
                    client <- testClient port
                    (result, _, _) <- run $ postGraphQL client (Query "query { x }") (object []) anyValue
                    assertLeft result >>= (@?= Challenged Challenge {how = GraphQLForbidden, said = Nothing})
                withFixture
                    ( \_ ->
                        pure $
                            errorObjectsReply
                                [ object ["type" .= ("FORBIDDEN" :: Text)]
                                , object ["type" .= ("INSUFFICIENT_SCOPES" :: Text), "message" .= ("c" :: Text)]
                                ]
                    )
                    $ \port _ -> do
                        client <- testClient port
                        (result, _, _) <- run $ postGraphQL client (Query "query { x }") (object []) anyValue
                        assertLeft result >>= (@?= Challenged Challenge {how = GraphQLForbidden, said = Just "c"})
        , testCase "a forbidden error whose message is empty or white space alone adds no words" $ do
            withFixture (\_ -> pure $ errorsReply [(Just "FORBIDDEN", "")]) $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ postGraphQL client (Query "query { x }") (object []) anyValue
                assertLeft result >>= (@?= Challenged Challenge {how = GraphQLForbidden, said = Nothing})
            withFixture (\_ -> pure $ errorsReply [(Just "FORBIDDEN", "  "), (Just "INSUFFICIENT_SCOPES", "c")]) $
                \port _ -> do
                    client <- testClient port
                    (result, _, _) <- run $ postGraphQL client (Query "query { x }") (object []) anyValue
                    assertLeft result >>= (@?= Challenged Challenge {how = GraphQLForbidden, said = Just "c"})
        , testCase "cursor paging: after moves along the end cursors, and the nodes are checked against totalCount" $
            withFixture (cursorPages 250 250) $ \port seen -> do
                client <- testClient port
                (result, _, _) <-
                    run $
                        getGraphQLPages
                            client
                            (Query "query($after: String) { things(after: $after) { nodes } }")
                            afterVariables
                            things
                            AllWithin
                assertRight result >>= (@?= [1 .. 250])
                requests <- seen
                map (afterOf . (.body)) requests @?= [Nothing, Just "c1", Just "c2"]
        , testCase "a totalCount other than the nodes collected is refused" $
            withFixture (cursorPages 250 251) $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ getGraphQLPages client (Query "q") afterVariables things AllWithin
                assertLeft result >>= (@?= PagingBroken (CountMismatch EntryCounts {stated = 251, collected = 250}))
        , testCase "a window cut that reads a page short ends the listing there, unchecked and not paged on" $
            withFixture (cursorPages 250 999) $ \port seen -> do
                client <- testClient port
                (result, _, _) <- run $ getGraphQLPages client (Query "q") afterVariables things (ReadShort . take 3)
                assertRight result >>= (@?= [1, 2, 3])
                seen >>= (@?= 1) . length
        , testCase "an empty page that says more follows, and a cursor already used, are refused" $ do
            withFixture (\_ -> pure $ connection [] True (Just "c1") 5) $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ getGraphQLPages client (Query "q") afterVariables things AllWithin
                assertLeft result >>= (@?= PagingBroken EmptyPageWithNext)
            withFixture (\_ -> pure $ connection [1, 2] True (Just "c1") 4) $ \port seen -> do
                client <- testClient port
                (result, _, _) <- run $ getGraphQLPages client (Query "q") afterVariables things AllWithin
                assertLeft result >>= (@?= PagingBroken (RepeatedLink "c1"))
                seen >>= (@?= 2) . length
        ]
  where
    failing errorType = withFixture (\_ -> pure $ errorsReply [(errorType, "m")]) $ \port _ -> do
        client <- testClient port
        (result, _, _) <- run $ postGraphQL client (Query "query { x }") (object []) anyValue
        assertLeft result
    -- A 200 with a nine-second retry-after and no data, carrying the errors
    -- given, each typed or not, with its message; the rate-limited case
    -- reads its wait from that header.
    errorsReply errors =
        jsonReply status200 [("retry-after", "9")] $
            Aeson.encode $
                object
                    [ "data" .= Aeson.Null
                    , "errors" .= map graphQLError errors
                    ]
    -- One GraphQL error object: its message, and its type where one is
    -- given.
    graphQLError (errorType, saying) =
        object $ ["message" .= (saying :: Text)] <> maybe [] (\kind -> ["type" .= (kind :: Text)]) errorType
    -- A reply with no data and the error objects given as they are, so an
    -- error may carry a type and no message.
    errorObjectsReply errors =
        jsonReply status200 [] $ Aeson.encode $ object ["data" .= Aeson.Null, "errors" .= (errors :: [Aeson.Value])]
    afterVariables cursor = KeyMap.fromList [("after", maybe Null String cursor)]


statuses :: TestTree
statuses =
    testGroup
        "statuses"
        [ testCase "a 404 is NotFound with the path" $
            withFixture (\_ -> pure $ jsonReply status404 [] "{\"message\":\"Not Found\"}") $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ getOne client version [] anyValue
                assertLeft result >>= (@?= NotFound version)
        , testCase
            ( "a 401 (the captured body), and a 403 that is not a rate limit (a remaining budget of 12), are"
                <> " Challenged with their replies and their words"
            )
            $ do
                captured <- fixtureFile "github/challenged-401.json"
                withFixture (\_ -> pure $ jsonReply status401 [] captured) $ \port _ -> do
                    client <- testClient port
                    (result, _, _) <- run $ getOne client version [] anyValue
                    assertLeft result >>= (@?= Challenged Challenge {how = Unauthorized, said = Just "Bad credentials"})
                withFixture (\_ -> pure $ jsonReply status403 [("x-ratelimit-remaining", "12")] "{\"message\":\"no\"}") $
                    \port _ -> do
                        client <- testClient port
                        (result, _, _) <- run $ getOne client version [] anyValue
                        assertLeft result >>= (@?= Challenged Challenge {how = Forbidden, said = Just "no"})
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
                    other -> assertFailure $ "expected Undecodable naming version, got " <> show other
        , testCase
            "a 422 on a POST is Rejected with GitHub's message and errors; the same body on a GET is unexpected"
            $ do
                rejectedBody <- fixtureFile "github/rejected-write.json"
                withFixture (\_ -> pure $ jsonReply status422 [] rejectedBody) $ \port seen -> do
                    client <- testClient port
                    (posted, _, _) <- run $ postOne client version (object []) anyValue
                    assertLeft posted
                        >>= ( @?=
                                Rejected
                                    ( rejectedWrite
                                        version
                                        422
                                        "Validation Failed"
                                        [ (codedError CodeCustom)
                                            { message = Just "A pull request already exists for example-org:feature-2."
                                            , resource = Just "PullRequest"
                                            }
                                        , (codedError CodeMissingField)
                                            { field = Just "head"
                                            , resource = Just "PullRequest"
                                            }
                                        ]
                                    )
                            )
                    (got, _, _) <- run $ getOne client version [] anyValue
                    assertLeft got >>= (@?= UnexpectedStatus 422)
                    seen >>= (@?= 2) . length
        , testCase
            "a 409 on a PATCH is Rejected; a 422 whose body is not GitHub's shape carries its first 200 characters"
            $ do
                let conflict = "{\"message\":\"Conflict\",\"errors\":[]}"
                withFixture (\_ -> pure $ jsonReply status409 [] conflict) $ \port seen -> do
                    client <- testClient port
                    (result, _, _) <- run $ patchOne client version (object []) anyValue
                    assertLeft result >>= (@?= Rejected (rejectedWrite version 409 "Conflict" []))
                    seen >>= (@?= 1) . length
                withFixture (\_ -> pure $ responseLBS status422 [] "<html>\nnot json") $ \port _ -> do
                    client <- testClient port
                    (result, _, _) <- run $ postOne client version (object []) anyValue
                    assertLeft result >>= (@?= Rejected (unshaped "<html>?not json"))
                -- A body past the cut keeps its first 200 characters, the cut's own value.
                let long = LBC.pack $ replicate 300 'x'
                withFixture (\_ -> pure $ responseLBS status422 [] long) $ \port _ -> do
                    client <- testClient port
                    (result, _, _) <- run $ postOne client version (object []) anyValue
                    assertLeft result >>= (@?= Rejected (unshaped $ T.replicate 200 "x"))
        ]
  where
    unshaped body = RejectedWrite {path = version, status = 422, reason = UnshapedBody body}


userAgent :: TestTree
userAgent =
    testCase
        "every request carries the tool's User-Agent, GitHub's media type and the API version; the production base URL is api.github.com"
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
                events @?= [retried 1 0.5, retried 2 1]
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
        , testCase "a GraphQL query keeps readSpacing, as a read: a read, a query, a read start readSpacing apart" $
            withFixture (\_ -> pure $ jsonReply status200 [] "{\"data\":{}}") $ \port _ -> do
                client <- testClient port
                (_, waits, _) <- run $ do
                    _ <- getOne client version [] anyValue
                    _ <- postGraphQL client (Query "query { x }") (object []) anyValue
                    getOne client version [] anyValue
                waits @?= [readSpacing, readSpacing]
        , testCase
            "the floors: readSpacing 0.3 s (the design's request rule: at least 300 ms between requests) and writeSpacing 1 s (GitHub's best practices for the REST API: at least one second between content-creating requests)"
            $ (readSpacing, writeSpacing) @?= (0.3, 1)
        ]


retries :: TestTree
retries =
    testGroup
        "retries"
        [ testCase "a read that gets 503 twice is sent again after each retry wait, through the clock, and succeeds" $ do
            hit <- newCounter
            let handler _ = do
                    count <- hit
                    pure $
                        if count < 3
                            then jsonReply status503 [] "{}"
                            else jsonReply status200 [] "{\"version\":\"1\"}"
            withFixture handler $ \port seen -> do
                client <- testClient port
                (result, waits, events) <- run $ getOne client version [] anyValue
                _ <- assertRight result
                seen >>= (@?= 3) . length
                waits @?= [0.5, 1]
                events @?= [retried 1 0.5, retried 2 1]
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
        , testCase "a GraphQL mutation is never sent again: it writes, whatever its verb" $
            withFixture (\_ -> pure $ jsonReply status503 [] "{}") $ \port seen -> do
                client <- testClient port
                (result, waits, _) <- run $ postGraphQL client (Mutation "mutation { x }") (object []) anyValue
                assertLeft result >>= (@?= ServerError 503)
                seen >>= (@?= 1) . length
                waits @?= []
        , testCase "a GraphQL query that gets 503 twice is sent again: a query reads, whatever its verb" $ do
            hit <- newCounter
            let handler _ = do
                    count <- hit
                    pure $ if count < 3 then jsonReply status503 [] "{}" else jsonReply status200 [] "{\"data\":{\"x\":1}}"
            withFixture handler $ \port seen -> do
                client <- testClient port
                (result, waits, _) <- run $ postGraphQL client (Query "query { x }") (object []) (withObject "d" (.: "x"))
                assertRight result >>= (@?= (1 :: Int))
                seen >>= (@?= 3) . length
                waits @?= [0.5, 1]
        ]


rateLimits :: TestTree
rateLimits =
    testGroup
        "rate limits"
        [ testCase "a read that hits a limit waits retry-after through the clock and is sent again" $ do
            hit <- newCounter
            let handler _ = do
                    count <- hit
                    pure $ if count == 1 then jsonReply status403 [("retry-after", "7")] "{}" else jsonReply status200 [] "{}"
            withFixture handler $ \port seen -> do
                client <- testClient port
                (result, waits, events) <- run $ getOne client version [] anyValue
                _ <- assertRight result
                waits @?= [7]
                seen >>= (@?= 2) . length
                events @?= [RateLimitWait RateLimitWaitData {path = version, wait = Seconds 7}]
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


-- | The redirect read and the empty-bodied post. The bare request's rule,
-- no Authorization header on the storage host, imitates a vetted
-- reference: gh's own download of a job log, whose redirect Go's
-- @net/http@ client follows without forwarding the Authorization header
-- to another host (the @Client.Do@ documentation: sensitive headers are
-- dropped on a redirect to a different domain); the project's own probe
-- found the download byte-identical with and without the token (the
-- entry "A job's log is a redirect to GitHub's storage, fetched without
-- the token").
redirects :: TestTree
redirects =
    testGroup
        "redirects and empty posts"
        [ testCase
            ( "the redirect read: the 302's Location is fetched on a bare request, the User-Agent on it and no"
                <> " token; a 200 is the body"
            )
            $ withFixture (redirectServer $ jsonReply status200 [] "hello")
            $ \port seen -> do
                client <- testClient port
                (result, _, _) <- run $ getRedirectedBody client logs
                assertRight result >>= (@?= Just "hello")
                requests <- seen
                map (.path) requests @?= [["api", "logs"], ["blob", "log"]]
                map (lookup "authorization" . (.headers)) requests
                    @?= [Just $ "Bearer " <> TE.encodeUtf8 testTokenText, Nothing]
                map (lookup "user-agent" . (.headers)) requests
                    @?= replicate 2 (Just $ TE.encodeUtf8 toolUserAgent.unUserAgent)
        , testCase "the redirect read: the storage's 404 is Right Nothing; another storage status, DownloadFailed" $ do
            withFixture (redirectServer $ responseLBS status404 [] storageNotFound) $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ getRedirectedBody client logs
                assertRight result >>= (@?= Nothing)
            withFixture (redirectServer $ responseLBS status403 [] "") $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ getRedirectedBody client logs
                assertLeft result >>= (@?= DownloadFailed 403)
        , testCase "the redirect read: a 302 with no Location is UnexpectedStatus 302, nothing fetched after it" $
            withFixture (\_ -> pure $ responseLBS status302 [] "") $ \port seen -> do
                client <- testClient port
                (result, _, _) <- run $ getRedirectedBody client logs
                assertLeft result >>= (@?= UnexpectedStatus 302)
                seen >>= (@?= 1) . length
        , testCase
            ( "the redirect read: a 500 from the API path is ServerError, as any read's; a 200 there,"
                <> " unexpected"
            )
            $ do
                withFixture (\_ -> pure $ jsonReply status500 [] "{}") $ \port _ -> do
                    client <- testClient port
                    (result, _, _) <- run $ getRedirectedBody client logs
                    assertLeft result >>= (@?= ServerError 500)
                withFixture (\_ -> pure $ jsonReply status200 [] "{}") $ \port _ -> do
                    client <- testClient port
                    (result, _, _) <- run $ getRedirectedBody client logs
                    assertLeft result >>= (@?= UnexpectedStatus 200)
        , testCase "postEmpty: a 201 with an empty body is Right (); a 403 is Challenged with its words; one request each" $ do
            withFixture (\_ -> pure $ responseLBS status201 [] "") $ \port seen -> do
                client <- testClient port
                (result, _, _) <- run $ postEmpty client version (object [])
                assertRight result >>= (@?= ())
                requests <- seen
                map (.method) requests @?= ["POST"]
                map (.body) requests @?= ["{}"]
            withFixture (\_ -> pure $ jsonReply status403 [] "{\"message\":\"no\"}") $ \port seen -> do
                client <- testClient port
                (result, _, _) <- run $ postEmpty client version (object [])
                assertLeft result >>= (@?= Challenged Challenge {how = Forbidden, said = Just "no"})
                seen >>= (@?= 1) . length
        , testCase "a rerun post that GitHub answers with a 401 stops with doctor next, not checks status" $ do
            captured <- fixtureFile "github/challenged-401.json"
            withFixture (\_ -> pure $ jsonReply status401 [] captured) $ \port _ -> do
                client <- testClient port
                (result, _, _) <- run $ postEmpty client version (object [])
                failure <- assertLeft result
                let stop = renderStop $ checksRerunStop Nothing (PullNumber 7) $ RerunPostFailed failure
                assertContains "next: agent-session-tools doctor\n" stop
                assertNotContains "checks status" stop
        ]
  where
    logs = apiPath ["api", "logs"]
    -- The storage's own 404 body, with the vendor's code.
    storageNotFound = "<Error><Code>BlobNotFound</Code></Error>"
    -- The API path answers a 302 to the server's own blob path; the blob
    -- path answers the reply given.
    redirectServer blobReply request = pure $ case request.path of
        ["api", "logs"] -> responseLBS status302 [("location", "http://127.0.0.1:" <> portOf request <> "/blob/log")] ""
        ["blob", "log"] -> blobReply
        _ -> jsonReply status404 [] "{\"message\":\"Not Found\"}"
    portOf request = maybe "0" (BC.takeWhileEnd (/= ':')) $ lookup "host" request.headers


-- | A retry event of the version path.
retried :: Int -> NominalDiffTime -> LogEvent
retried attempt wait = Retried RetriedData {path = version, attempt, wait}


-- | Run request-layer calls on the fake clock with the log collected: the
-- result, the waits made, the events.
run :: Eff '[Clock, Log, IOE] a -> IO (a, [NominalDiffTime], [LogEvent])
run program = do
    ((result, waits), events) <- runEff $ runLogCollect $ runClockFake fixtureStart program
    pure (result, waits, events)


-- | A listing of 1 to @n@ at @/items@, paged by @per_page@ and @page@, the
-- next and last links under @/repositories/1/items@ as GitHub writes
-- them; the last page named can be made to lie.
numbers :: Int -> Maybe Int -> Handler
numbers total claimedLast request = do
    let query = queryOf request
        param key fallback = maybe fallback (read . BC.unpack) $ join (lookup key query)
        size = param "per_page" 30 :: Int
        page = param "page" 1 :: Int
        entries = take size $ drop ((page - 1) * size) [1 .. total]
        pages = max 1 $ (total + size - 1) `div` size
        self = "http://" <> fromMaybe "" (lookup "host" request.headers)
        link number =
            "<" <> self <> "/repositories/1/items?per_page=" <> BC.pack (show size) <> "&page=" <> BC.pack (show number) <> ">"
        header =
            [ ("link", link (page + 1) <> "; rel=\"next\", " <> link (fromMaybe pages claimedLast) <> "; rel=\"last\"")
            | page < pages
            ]
    pure $ jsonReply status200 header $ Aeson.encode entries


-- | A connection of 1 to @n@ in pages of 100 under @data.repository.things@,
-- the cursor of page @k@ being @ck@, stating the total given.
cursorPages :: Int -> Int -> Handler
cursorPages count total request = do
    let page = maybe 1 (\after -> 1 + read (T.unpack $ T.drop 1 after)) $ afterOf request.body :: Int
        nodes = take 100 $ drop ((page - 1) * 100) [1 .. count]
        more = page * 100 < count
        cursor = if null nodes then Nothing else Just $ "c" <> T.pack (show page)
    pure $ connection nodes more cursor total


-- | A connection reply under @data.repository.things@.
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
    Just (Aeson.Object request)
        | Just (Aeson.Object variables) <- KeyMap.lookup "variables" request
        , Just (Aeson.String cursor) <- KeyMap.lookup "after" variables ->
            Just cursor
    _ -> Nothing


-- | The connection under @data.repository.things@, its nodes as numbers.
things :: Value -> Parser (Connection Int)
things = withObject "data" (.: "repository") >=> withObject "repository" (.: "things") >=> decodeConnection "totalCount" int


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
