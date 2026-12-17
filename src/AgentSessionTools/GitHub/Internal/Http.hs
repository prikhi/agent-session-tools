{- | The one place requests to GitHub are made, with req, for REST and
GraphQL alike: every request goes under the client's base URL with the
tool's headers and the token (redacted from anything shown), keeps its
distance from the previous request (300 ms; a second before a write),
follows no redirect, and has its reply classified by
"AgentSessionTools.GitHub.Internal.Http.Status" before anything decodes
it. A read alone is retried (a gateway error or a broken connection,
twice), and a rate-limit reply is read for its wait. A listing is paged
(the @Link@ header for REST, cursors for GraphQL) and its count checked
against the total GitHub stated. What a request may do (retry, wait a
rate limit out, how close it may follow the last) is decided by its
'RequestKind', never its verb. Every wait goes through the 'Clock'
effect.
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
    , getPagesWith
    , postOne
    , patchOne
    , postGraphQL
    , getGraphQLPages
    , followConnection
    ) where

import Control.Applicative ((<|>))
import Control.Concurrent.STM (TVar, atomically, newTVarIO, readTVar, writeTVar)
import Control.Exception (try)
import Control.Monad (when)
import Data.Aeson (Object, Value (..), object, withObject, (.:?), (.=))
import Data.Aeson.Types (Parser, parseEither)
import Data.Bifunctor (first)
import Data.Either (fromRight)
import Data.List.NonEmpty (NonEmpty (..))
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (UTCTime, diffUTCTime)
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
    , WindowCut (..)
    , countCheck
    , cursorStep
    , decodePage
    , lastPage
    , pageStep
    , pagesCheck
    )
import AgentSessionTools.GitHub.Internal.Http.RateLimit (rateLimitRetry, statedWait)
import AgentSessionTools.GitHub.Internal.Http.Retry (retryException, retryReply, retryWait)
import AgentSessionTools.GitHub.Internal.Http.Spacing (nextStart, readSpacing, requestSpacing, writeSpacing)
import AgentSessionTools.GitHub.Internal.Http.Status (Reply (..), classify)
import AgentSessionTools.GitHub.Internal.Http.Transport (transportOf)
import AgentSessionTools.GitHub.Internal.Http.Types
    ( BaseUrl (..)
    , GraphQLDocument
    , RequestKind (..)
    , UserAgent (..)
    , documentKind
    , documentText
    )
import AgentSessionTools.GitHub.Types (ApiPath (..), ApiSurface (..), Seconds (..), graphqlPath)
import AgentSessionTools.Log (Log, LogEvent (..), RateLimitWaitData (..), RetriedData (..), logEvent)
import AgentSessionTools.Token (Token, authorization)


-- | What a client is built from; the wiring reads it from the profile and
-- the token.
data ClientSettings = ClientSettings
    { baseUrl :: BaseUrl
    -- ^ Where the API is.
    , userAgent :: UserAgent
    -- ^ What the tool calls itself.
    , token :: Token
    -- ^ The token every request carries.
    }


-- | A configured client and the time its next request may start.
data Client = Client
    { settings :: ClientSettings
    -- ^ What it was built from.
    , nextSlot :: TVar (Maybe UTCTime)
    -- ^ When the next request may start; 'Nothing' before the first.
    }


-- | A client with no request made yet.
newClient :: ClientSettings -> IO Client
newClient settings = Client settings <$> newTVarIO Nothing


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
    fetched <- fetch client GetRest path $ requestUri client path query
    pure $ fetched >>= decodeWith decode . (.body)


-- | Every entry of a paged listing whose pages are JSON arrays, in order:
-- 'getPagesWith' over 'decodePage', the pages' entries joined.
getPages
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> ApiPath
    -> Query
    -> (Value -> Parser a)
    -> Eff es (Either ApiFailure [a])
getPages client path query decode =
    fmap concat <$> getPagesWith client path query (decodePage decode) id


-- | Every page of a paged listing, in order: @per_page@ at its most, the
-- @next@ links followed under the base URL, the pages walked checked
-- against the @last@ page the first reply named, each page read by the
-- page decoder and its entries taken by the second function (a search
-- page is an object whose entries sit under @items@; a plain listing's
-- page is the array itself).
getPagesWith
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> ApiPath
    -> Query
    -> (LBS.ByteString -> Either Text page)
    -> (page -> [a])
    -> Eff es (Either ApiFailure (NonEmpty page))
getPagesWith client path query decode entriesOf = go Nothing [] [] firstUri
  where
    firstUri = requestUri client path $ query <> [("per_page", T.pack $ show pageSize)]
    go named fetched pages uri =
        fetch client GetRest path uri >>= \case
            Left failure -> pure $ Left failure
            Right reply -> case decode reply.body of
                Left why -> pure $ Left $ Undecodable why
                Right page -> do
                    let fetched' = uri : fetched
                        named' = named <|> lastPage reply.headers
                        pages' = page : pages
                    case pageStep (baseUri client) fetched' (length $ entriesOf page) reply.headers of
                        Left problem -> pure $ Left $ PagingBroken problem
                        Right (NextPage next) -> go named' fetched' pages' next
                        Right LastPage ->
                            pure $
                                first PagingBroken (pagesCheck named' $ length fetched')
                                    >> Right (NE.reverse $ page :| pages)


-- | POST a JSON body and decode the reply: a write, never sent again.
postOne
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> ApiPath
    -> Value
    -> (Value -> Parser a)
    -> Eff es (Either ApiFailure a)
postOne client path body decode = do
    fetched <- fetch client (PostRest body) path $ requestUri client path []
    pure $ fetched >>= decodeWith decode . (.body)


-- | PATCH a JSON body and decode the reply: a write, never sent again.
patchOne
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> ApiPath
    -> Value
    -> (Value -> Parser a)
    -> Eff es (Either ApiFailure a)
patchOne client path body decode = do
    fetched <- fetch client (PatchRest body) path $ requestUri client path []
    pure $ fetched >>= decodeWith decode . (.body)


-- | POST a GraphQL document with its variables and decode the answer's
-- @data@; a query is a read, a mutation a write. An answer with @errors@
-- comes with HTTP 200; its errors are read by their @type@: @NOT_FOUND@
-- is 'NotFound' at the GraphQL path, @FORBIDDEN@ and
-- @INSUFFICIENT_SCOPES@ are 'Challenged', @RATE_LIMITED@ is
-- 'RateLimited' with the wait the reply's rate-limit headers state
-- ("Rate limits and node limits for the GraphQL API" names
-- @RATE_LIMITED@; the other values were read from live replies, GitHub
-- having no page for the field), and the rest are 'GraphQLErrors'.
postGraphQL
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> GraphQLDocument
    -> Value
    -> (Value -> Parser a)
    -> Eff es (Either ApiFailure a)
postGraphQL client document variables decode = do
    fetched <- fetch client (PostGraphQL GraphQLPost {document, variables}) graphqlPath uri
    at <- now
    pure $ fetched >>= graphQLData at >>= first (Undecodable . T.pack) . parseEither decode
  where
    uri = requestUri client graphqlPath []


-- | Every node of a GraphQL connection, in order: the first page asked
-- for with the variables for no cursor, then 'followConnection' from it.
getGraphQLPages
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> GraphQLDocument
    -> (Maybe Text -> Object)
    -> (Value -> Parser (Connection a))
    -> ([a] -> WindowCut a)
    -> Eff es (Either ApiFailure [a])
getGraphQLPages client document variablesFor decode cut =
    postGraphQL client document (Object $ variablesFor Nothing) decode >>= \case
        Left failure -> pure $ Left failure
        Right firstPage -> followConnection client document (variablesFor . Just) decode cut firstPage


-- | Every node of one connection from its first page on: each next page
-- asked for with the variables for its cursor and read with the decoder,
-- until a page has no next one, when the nodes are checked against the
-- first page's stated count; or until the cut reads a page short, when
-- the listing ends there unchecked.
followConnection
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> GraphQLDocument
    -> (Text -> Object)
    -> (Value -> Parser (Connection a))
    -> ([a] -> WindowCut a)
    -> Connection a
    -> Eff es (Either ApiFailure [a])
followConnection client document variablesAfter decode cut firstPage = go [] [] firstPage
  where
    stated = firstPage.totalCount
    go used collected current = case cut current.nodes of
        ReadShort kept -> pure $ Right $ collected <> kept
        AllWithin kept ->
            let collected' = collected <> kept
             in case cursorStep used current of
                    Left problem -> pure $ Left $ PagingBroken problem
                    Right Nothing ->
                        pure $ first PagingBroken (countCheck stated $ length collected') >> Right collected'
                    Right (Just next) ->
                        postGraphQL client document (Object $ variablesAfter next) decode >>= \case
                            Left failure -> pure $ Left failure
                            Right following -> go (next : used) collected' following


-- | A GraphQL answer's @data@, or the failure its @errors@ stand for.
graphQLData :: UTCTime -> Reply -> Either ApiFailure Value
graphQLData at reply =
    case parseEither answerFields =<< Aeson.eitherDecode reply.body of
        Left why -> Left $ Undecodable $ T.pack why
        Right (_, Just errors) | not (null errors) -> Left $ failureOf $ map errorFields errors
        Right (Just answer, _) -> Right answer
        Right (Nothing, _) -> Left $ Undecodable "no data and no errors"
  where
    answerFields = withObject "GraphQL" $ \answer -> (,) <$> answer .:? "data" <*> answer .:? "errors"
    errorFields :: Value -> (Maybe Text, Text)
    errorFields =
        fromRight (Nothing, "an error with no message")
            . parseEither
                ( withObject "error" $ \failure ->
                    (,) <$> failure .:? "type" <*> (fromMaybe "an error with no message" <$> failure .:? "message")
                )
    failureOf errors
        | any ((== Just "RATE_LIMITED") . fst) errors = RateLimited $ statedWait at reply.headers
        | any ((`elem` [Just "FORBIDDEN", Just "INSUFFICIENT_SCOPES"]) . fst) errors = Challenged
        | any ((== Just "NOT_FOUND") . fst) errors = NotFound graphqlPath
        | otherwise = GraphQLErrors $ map snd errors


-- | A request as it goes out: what it is, with the body a write or a
-- GraphQL post sends.
data Outgoing
    = -- | A REST read.
      GetRest
    | -- | A REST write by POST, with its body.
      PostRest Value
    | -- | A REST write by PATCH, with its body.
      PatchRest Value
    | -- | A GraphQL document with its variables; the document says whether
      -- it reads or writes.
      PostGraphQL GraphQLPost


-- | A GraphQL document and the variables it is posted with.
data GraphQLPost = GraphQLPost
    { document :: GraphQLDocument
    -- ^ The query or mutation.
    , variables :: Value
    -- ^ Its variables, a JSON object.
    }


-- | Whether the request reads or writes.
kindOf :: Outgoing -> RequestKind
kindOf = \case
    GetRest -> Read
    PostRest _ -> Write
    PatchRest _ -> Write
    PostGraphQL post -> documentKind post.document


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
    kind = kindOf outgoing
    attempt retried limited = do
        waitTurn client kind
        result <- liftIO $ try $ send client outgoing uri
        at <- now
        case result of
            Left (failure :: Req.HttpException)
                | retryException kind failure, Just delay <- retryWait retried -> again retried limited delay
                | otherwise -> pure $ Left $ NoReply $ transportOf failure
            Right reply
                | retryReply kind reply.status, Just delay <- retryWait retried -> again retried limited delay
                | otherwise -> case classify at path reply of
                    Nothing -> pure $ Right reply
                    Just (RateLimited stated)
                        | Just delay <- rateLimitRetry kind limited stated -> do
                            logEvent $ RateLimitWait RateLimitWaitData {path, wait = delay}
                            wait $ fromIntegral delay.unSeconds
                            attempt retried (limited + 1)
                    Just failure -> pure $ Left failure
    again retried limited delay = do
        logEvent $ Retried RetriedData {path, attempt = retried + 1, wait = delay}
        wait delay
        attempt (retried + 1) limited


-- | Reserve the next start time for a request of the kind, at least its
-- 'requestSpacing' after the previous one, and wait until it.
waitTurn :: (IOE :> es, Clock :> es) => Client -> RequestKind -> Eff es ()
waitTurn client kind = do
    at <- now
    slot <- liftIO $ atomically $ do
        previous <- readTVar client.nextSlot
        let start = nextStart (requestSpacing kind) at previous
        writeTVar client.nextSlot $ Just start
        pure start
    let delay = diffUTCTime slot at
    when (delay > 0) $ wait delay


-- | One request, with no redirect followed, no retry of the library's own
-- (the request layer retries through the clock), and every status
-- returned for 'classify' to judge. Only a URI from 'requestUri' or a
-- next link 'pageStep' kept on the base URL's scheme reaches here, and
-- 'parseBaseUrl' admits http(s) alone, so a URI req cannot use is a bug.
send :: Client -> Outgoing -> URI -> IO Reply
send client outgoing uri = case useURI uri of
    Just (Left (url, options)) -> sendTo url options
    Just (Right (url, options)) -> sendTo url options
    Nothing -> error $ "a request URI outside http(s) reached send: " <> T.unpack (URI.render uri)
  where
    sendTo :: Url scheme -> Option scheme -> IO Reply
    sendTo url options = do
        response <- runReq config $ case outgoing of
            GetRest -> req GET url NoReqBody lbsResponse $ options <> headers
            PostRest body -> req POST url (ReqBodyJson body) lbsResponse $ options <> headers
            PatchRest body -> req PATCH url (ReqBodyJson body) lbsResponse $ options <> headers
            PostGraphQL post -> req POST url (ReqBodyJson $ graphQLBody post) lbsResponse $ options <> headers
        pure
            Reply
                { status = responseStatusCode response
                , headers = Http.responseHeaders $ toVanillaResponse response
                , body = responseBody response
                }
    graphQLBody post = object ["query" .= documentText post.document, "variables" .= post.variables]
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


-- | The client's base URL, as a URI.
baseUri :: Client -> URI
baseUri client = client.settings.baseUrl.unBaseUrl


-- | The base URL, the path's surface and segments under it, and the
-- query.
requestUri :: Client -> ApiPath -> Query -> URI
requestUri client path query =
    (baseUri client)
        { URI.uriPath = (False,) <$> NE.nonEmpty (map segment $ surfaceSegments <> path.segments)
        , URI.uriQuery = [URI.QueryParam (queryKey key) (queryValue value) | (key, value) <- query]
        }
  where
    surfaceSegments = case path.surface of
        Rest -> []
        GraphQL -> ["graphql"]
    -- A query key is a literal of this layer, and a value is a rendered
    -- number or a non-empty search; modern-uri refuses only an empty text,
    -- so a refusal here is a bug.
    queryKey = either (error . show) id . URI.mkQueryKey
    queryValue = either (error . show) id . URI.mkQueryValue


-- | A path segment; modern-uri escapes it when rendering, so no segment
-- text can change the path's shape. Every segment is non-empty (the
-- repository's two come through its parser, the rest are literals of
-- this layer and rendered numbers) and modern-uri refuses only an empty
-- one, so a refusal here is a bug.
segment :: Text -> URI.RText 'URI.PathPiece
segment = either (error . show) id . URI.mkPathPiece


-- | Decode a body with a parser; the failure names aeson's path into the
-- JSON and the field.
decodeWith :: (Value -> Parser a) -> LBS.ByteString -> Either ApiFailure a
decodeWith decode body =
    first (Undecodable . T.pack) $ Aeson.eitherDecode body >>= parseEither decode
