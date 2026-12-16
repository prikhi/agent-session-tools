{- | The one place requests to GitHub are made, with req, for REST and
GraphQL alike. Every request goes under the client's API root, carries
the User-Agent, GitHub's media type and API version and the token
(redacted from anything shown); keeps its distance from the previous
request (at least 'readSpacing' between requests, 'writeSpacing' before a
write, as GitHub's best practices ask); follows no redirect; and has its
reply classified by "AgentSessionTools.GitHub.Internal.Http.Status" before
anything decodes it. Only reads are retried: twice after a gateway error
or a broken connection, and after a short rate limit. Listings follow
@Link: rel="next"@ within the API root and check the pages walked
against the @last@ page the first reply named; GraphQL connections follow
their cursors and check the nodes against @totalCount@. Every wait goes
through the 'Clock' effect.
-}
module AgentSessionTools.GitHub.Internal.Http
    ( -- * Clients
      Client
    , ClientSettings (..)
    , newClient
    , readSpacing
    , writeSpacing
    , requestSpacing
    , nextStart
    , apiVersion
    , pageSize

      -- * Requests
    , Query
    , getOne
    , getPages
    , postOne
    , patchOne
    , postGraphQL
    , getGraphQLPages
    ) where

import Control.Applicative ((<|>))
import Control.Concurrent.STM (TVar, atomically, newTVarIO, readTVar, writeTVar)
import Control.Exception (try)
import Control.Monad (when)
import Data.Aeson (Object, Value (..), object, withObject, (.:?), (.=))
import Data.Aeson.Types (Parser, parseEither)
import Data.Bifunctor (first)
import Data.Either (fromRight)
import Data.Foldable (toList)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (NominalDiffTime, UTCTime, addUTCTime, diffUTCTime)
import Effectful (Eff, IOE, liftIO, (:>))
import Network.HTTP.Req
    ( GET (..)
    , HttpConfig (..)
    , NoReqBody (..)
    , Option
    , PATCH (..)
    , POST (..)
    , ReqBodyJson (..)
    , Url
    , defaultHttpConfig
    , header
    , lbsResponse
    , req
    , responseBody
    , responseStatusCode
    , runReq
    , toVanillaResponse
    , useURI
    )
import Text.URI (URI)

import Data.Aeson qualified as Aeson
import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString qualified as BS
import Data.ByteString.Lazy qualified as LBS
import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Network.HTTP.Client qualified as Http
import Network.HTTP.Req qualified as Req
import Text.URI qualified as URI

import AgentSessionTools.Clock (Clock, now, wait)
import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Internal.Http.Paging
    ( Connection (..)
    , PageStep (..)
    , countCheck
    , cursorStep
    , decodePage
    , lastPage
    , pageStep
    , pagesCheck
    )
import AgentSessionTools.GitHub.Internal.Http.RateLimit (rateLimitRetry, statedWait)
import AgentSessionTools.GitHub.Internal.Http.Retry (retryException, retryReply, retryWait)
import AgentSessionTools.GitHub.Internal.Http.Status (Reply (..), classify)
import AgentSessionTools.GitHub.Internal.Http.Transport (transportOf)
import AgentSessionTools.GitHub.Internal.Http.Types (BaseUrl (..), HttpMethod (..), UserAgent (..))
import AgentSessionTools.GitHub.Types
    ( ApiPath
    , ApiRoot (..)
    , Seconds (..)
    , apiPath
    , apiPathPieces
    , apiPathRoot
    , graphqlPath
    )
import AgentSessionTools.Log (Log, LogEvent (..), logEvent)
import AgentSessionTools.Token (Token, authorization)


-- | What a client is built from; the wiring reads it from the profile and
-- the token.
data ClientSettings = ClientSettings
    { baseUrl :: BaseUrl
    , userAgent :: UserAgent
    , token :: Token
    }


-- | A configured client and the time its next request may start.
data Client = Client
    { settings :: ClientSettings
    , nextSlot :: TVar (Maybe UTCTime)
    }


-- | A client with no request made yet.
newClient :: ClientSettings -> IO Client
newClient settings = Client settings <$> newTVarIO Nothing


-- | The least time between the starts of two requests.
readSpacing :: NominalDiffTime
readSpacing = 0.3


-- | The least time between the previous request's start and a write's:
-- "wait at least one second between each request" that is a POST, PATCH,
-- PUT or DELETE ("Best practices for using the REST API").
writeSpacing :: NominalDiffTime
writeSpacing = 1


-- | The spacing a request of the method keeps from the previous one.
requestSpacing :: HttpMethod -> NominalDiffTime
requestSpacing = \case
    HttpGet -> readSpacing
    HttpPost -> writeSpacing
    HttpPatch -> writeSpacing


-- | When a request may start: now, or the spacing after the previous
-- start if that is later.
nextStart :: NominalDiffTime -> UTCTime -> Maybe UTCTime -> UTCTime
nextStart spacing at = maybe at (max at . addUTCTime spacing)


-- | GitHub's REST API version the tool is written against
-- (@X-GitHub-Api-Version@; "API versions": a request without the header
-- gets this version too, so the header pins what the tool reads).
apiVersion :: BS.ByteString
apiVersion = "2022-11-28"


-- | Entries per page, the most GitHub serves (@per_page@, "Using
-- pagination in the REST API").
pageSize :: Int
pageSize = 100


-- | Query parameters, as name and value.
type Query = [(Text, Text)]


-- | One object from a path.
getOne
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> ApiPath
    -> Query
    -> (Value -> Parser a)
    -> Eff es (Either ApiFailure a)
getOne client path query decode = do
    fetched <- fetch client Get path $ requestUri client path query
    pure $ fetched >>= decodeWith decode . (.body)


-- | Every entry of a paged listing, in order: @per_page@ at its most, the
-- @next@ links followed under the API root, and the pages walked checked
-- against the @last@ page the first reply named.
getPages
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> ApiPath
    -> Query
    -> (Value -> Parser a)
    -> Eff es (Either ApiFailure [a])
getPages client path query decode = go Nothing [] [] firstUri
  where
    firstUri = requestUri client path $ query <> [("per_page", T.pack $ show pageSize)]
    go named fetched acc uri =
        fetch client Get path uri >>= \case
            Left failure -> pure $ Left failure
            Right reply -> case decodePage decode reply.body of
                Left why -> pure $ Left $ Undecodable why
                Right entries -> do
                    let fetched' = uri : fetched
                        named' = named <|> lastPage reply.headers
                        acc' = acc <> entries
                    case pageStep (apiRoot client) fetched' (length entries) reply.headers of
                        Left problem -> pure $ Left $ PagingBroken problem
                        Right (NextPage next) -> go named' fetched' acc' next
                        Right LastPage ->
                            pure $ first PagingBroken (pagesCheck named' $ length fetched') >> Right acc'


-- | POST a JSON body and decode the reply. Never retried: a write that
-- timed out may have happened, and sending it again could post twice.
postOne
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> ApiPath
    -> Value
    -> (Value -> Parser a)
    -> Eff es (Either ApiFailure a)
postOne client path body decode = do
    fetched <- fetch client (Post body) path $ requestUri client path []
    pure $ fetched >>= decodeWith decode . (.body)


-- | PATCH a JSON body and decode the reply. Never retried.
patchOne
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> ApiPath
    -> Value
    -> (Value -> Parser a)
    -> Eff es (Either ApiFailure a)
patchOne client path body decode = do
    fetched <- fetch client (Patch body) path $ requestUri client path []
    pure $ fetched >>= decodeWith decode . (.body)


-- | POST a GraphQL query with its variables and decode the answer's
-- @data@. An answer with @errors@ comes with HTTP 200; its errors are
-- read by their @type@ (NOT_FOUND is 'NotFound', FORBIDDEN and
-- INSUFFICIENT_SCOPES are 'Challenged', RATE_LIMITED is 'RateLimited'
-- with the wait the reply's rate-limit headers state; "Rate limits and
-- node limits for the GraphQL API"), the rest are 'GraphQLErrors'. Never
-- retried.
postGraphQL
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> Text
    -> Value
    -> (Value -> Parser a)
    -> Eff es (Either ApiFailure a)
postGraphQL client query variables decode = do
    fetched <- fetch client (Post $ object ["query" .= query, "variables" .= variables]) graphqlPath uri
    at <- now
    pure $ fetched >>= graphQLData at >>= first (Undecodable . T.pack) . parseEither decode
  where
    uri = requestUri client graphqlPath []


-- | Every node of a GraphQL connection, in order: the query takes
-- @$after: String@, the variables are sent with @after@ set to each
-- page's end cursor in turn, the decoder finds the connection in each
-- answer's @data@, and the nodes collected are checked against
-- @totalCount@.
getGraphQLPages
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> Text
    -> Object
    -> (Value -> Parser (Connection a))
    -> Eff es (Either ApiFailure [a])
getGraphQLPages client query variables decode = go [] [] Nothing
  where
    go used acc cursor = do
        let page = KeyMap.insert "after" (maybe Null String cursor) variables
        postGraphQL client query (Object page) decode >>= \case
            Left failure -> pure $ Left failure
            Right connection -> do
                let acc' = acc <> connection.nodes
                    used' = toList cursor <> used
                case cursorStep used' connection of
                    Left problem -> pure $ Left $ PagingBroken problem
                    Right (Just next) -> go used' acc' (Just next)
                    Right Nothing ->
                        pure $ first PagingBroken (countCheck connection.totalCount $ length acc') >> Right acc'


-- | A GraphQL answer's @data@, or the failure its @errors@ stand for.
graphQLData :: UTCTime -> Reply -> Either ApiFailure Value
graphQLData at reply =
    case parseEither (withObject "GraphQL" $ \o -> (,) <$> o .:? "data" <*> o .:? "errors") =<< Aeson.eitherDecode reply.body of
        Left why -> Left $ Undecodable $ T.pack why
        Right (_, Just errors) | not (null errors) -> Left $ failureOf $ map errorFields errors
        Right (Just d, _) -> Right d
        Right (Nothing, _) -> Left $ Undecodable "no data and no errors"
  where
    errorFields :: Value -> (Maybe Text, Text)
    errorFields =
        fromRight (Nothing, "an error with no message")
            . parseEither
                (withObject "error" $ \e -> (,) <$> e .:? "type" <*> (fromMaybe "an error with no message" <$> e .:? "message"))
    failureOf errors
        | any ((== Just "RATE_LIMITED") . fst) errors = RateLimited $ statedWait at reply.headers
        | any ((`elem` [Just "FORBIDDEN", Just "INSUFFICIENT_SCOPES"]) . fst) errors = Challenged
        | any ((== Just "NOT_FOUND") . fst) errors = NotFound graphqlPath
        | otherwise = GraphQLErrors $ map snd errors


-- | A request's method, with the body a write sends.
data Outgoing
    = Get
    | Post Value
    | Patch Value


-- | Wait for the client's turn, send the request, and classify the reply;
-- a read is sent again after a gateway error or a broken connection
-- ('retryWait' times), and after a rate limit a read may wait it out
-- ('rateLimitRetry' times); every wait through the clock.
fetch
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> Outgoing
    -> ApiPath
    -> URI
    -> Eff es (Either ApiFailure Reply)
fetch client outgoing path uri = attempt 0 0
  where
    method = methodOf outgoing
    attempt retried limited = do
        waitTurn client method
        result <- liftIO $ try $ send client outgoing uri
        at <- now
        case result of
            Left (e :: Req.HttpException)
                | retryException method e, Just delay <- retryWait retried -> again retried limited delay
                | otherwise -> pure $ Left $ NoReply $ transportOf e
            Right reply
                | retryReply method reply.status, Just delay <- retryWait retried -> again retried limited delay
                | otherwise -> case classify at path reply of
                    Nothing -> pure $ Right reply
                    Just (RateLimited stated)
                        | Just delay <- rateLimitRetry method limited stated -> do
                            logEvent $ RateLimitWait path delay
                            wait $ fromIntegral delay.unSeconds
                            attempt retried (limited + 1)
                    Just failure -> pure $ Left failure
    again retried limited delay = do
        logEvent $ Retried path (retried + 1) delay
        wait delay
        attempt (retried + 1) limited


-- | Reserve the next start time for a request of the method, at least
-- its 'requestSpacing' after the previous one, and wait until it.
waitTurn :: (IOE :> es, Clock :> es) => Client -> HttpMethod -> Eff es ()
waitTurn client method = do
    at <- now
    slot <- liftIO $ atomically $ do
        previous <- readTVar client.nextSlot
        let start = nextStart (requestSpacing method) at previous
        writeTVar client.nextSlot $ Just start
        pure start
    let delay = diffUTCTime slot at
    when (delay > 0) $ wait delay


-- | The method a request goes out with.
methodOf :: Outgoing -> HttpMethod
methodOf = \case
    Get -> HttpGet
    Post _ -> HttpPost
    Patch _ -> HttpPatch


-- | One request, with no redirect followed, no retry of the library's own
-- (the request path retries through the clock), and every status returned
-- for 'classify' to judge.
send :: Client -> Outgoing -> URI -> IO Reply
send client outgoing uri = case useURI uri of
    Just (Left (url, opts)) -> sendTo url opts
    Just (Right (url, opts)) -> sendTo url opts
    -- Only URIs from 'requestUri' and checked next links reach here.
    Nothing -> ioError $ userError $ "not an http(s) URL: " <> T.unpack (URI.render uri)
  where
    sendTo :: Url scheme -> Option scheme -> IO Reply
    sendTo url opts = do
        response <- runReq config $ case outgoing of
            Get -> req GET url NoReqBody lbsResponse $ opts <> headers
            Post body -> req POST url (ReqBodyJson body) lbsResponse $ opts <> headers
            Patch body -> req PATCH url (ReqBodyJson body) lbsResponse $ opts <> headers
        pure
            Reply
                { status = responseStatusCode response
                , headers = Http.responseHeaders $ toVanillaResponse response
                , body = responseBody response
                }
    headers :: Option scheme
    headers =
        header "User-Agent" (TE.encodeUtf8 client.settings.userAgent.unUserAgent)
            <> header "Accept" "application/vnd.github+json"
            <> header "X-GitHub-Api-Version" apiVersion
            <> authorization client.settings.token
    config =
        defaultHttpConfig
            { httpConfigCheckResponse = \_ _ _ -> Nothing
            , httpConfigRedirectCount = 0
            , httpConfigRetryJudge = \_ _ -> False
            , httpConfigRetryJudgeException = \_ _ -> False
            }


-- | The client's REST root.
apiRoot :: Client -> URI
apiRoot client = client.settings.baseUrl.unBaseUrl


-- | The path's root on the host, the path's segments under it, and the
-- query.
requestUri :: Client -> ApiPath -> Query -> URI
requestUri client path query =
    (apiRoot client)
        { URI.uriPath = (False,) <$> NE.nonEmpty (map piece $ rootPieces <> apiPathPieces path)
        , URI.uriQuery = [URI.QueryParam (queryKey k) (queryValue v) | (k, v) <- query]
        }
  where
    rootPieces = maybe [] (map URI.unRText . toList . snd) (URI.uriPath $ apiRoot client) <> rootPrefix
    rootPrefix = case apiPathRoot path of
        RestRoot -> []
        GraphQLRoot -> apiPathPieces graphqlEndpoint
    graphqlEndpoint = apiPath ["graphql"]
    queryKey = either (error . show) id . URI.mkQueryKey
    queryValue = either (error . show) id . URI.mkQueryValue


-- | A path segment; modern-uri escapes it when rendering, so no segment
-- text can change the path's shape.
piece :: Text -> URI.RText 'URI.PathPiece
piece = either (error . show) id . URI.mkPathPiece


-- | Decode a body with a parser; the failure names aeson's path into the
-- JSON and the field.
decodeWith :: (Value -> Parser a) -> LBS.ByteString -> Either ApiFailure a
decodeWith decode body =
    first (Undecodable . T.pack) $ Aeson.eitherDecode body >>= parseEither decode
