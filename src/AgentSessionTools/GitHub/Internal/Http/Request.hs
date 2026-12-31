{- | One request to GitHub as it goes out.
A client ('Client'), built by 'newClient' from its 'ClientSettings',
holds the base URL, the User-Agent and the token, and the start it
reserved for its latest request. A request is an 'Outgoing'; a GraphQL
request carries its document and variables as a 'GraphQLPost'. The URI
it goes to comes from 'requestUri' and 'baseUri', with its query
parameters ('Query'). 'send' sends one request through the req library;
'sendBare' sends the one download that leaves the API host and carries
no token. 'fetch' waits the request's turn, sends, retries a read and
classifies the reply; 'fetchWith' takes a classifier of the caller's.
Every request to the API host pins the REST API version ('apiVersion').
Every timed wait (the turn, the retries and the rate-limit wait) goes
through the 'Clock' effect.
-}
module AgentSessionTools.GitHub.Internal.Http.Request
    ( -- * Clients
      Client (..)
    , ClientSettings (..)
    , newClient
    , apiVersion
    , Query

      -- * Requests
    , Outgoing (..)
    , GraphQLPost (..)
    , fetch
    , fetchWith
    , send
    , sendBare
    , requestUri
    , baseUri
    ) where

import Control.Concurrent.STM (TVar, atomically, newTVarIO, readTVar, writeTVar)
import Control.Exception (try)
import Control.Monad (when)
import Data.Aeson (Value, object, (.=))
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

import Data.ByteString qualified as BS
import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Network.HTTP.Client qualified as Http
import Network.HTTP.Req qualified as Req
import Text.URI qualified as URI

import AgentSessionTools.Clock (Clock, now, wait)
import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Internal.Http.RateLimit (rateLimitRetry)
import AgentSessionTools.GitHub.Internal.Http.Retry (retryException, retryReply, retryWait)
import AgentSessionTools.GitHub.Internal.Http.Spacing (nextStart, requestSpacing)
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
import AgentSessionTools.GitHub.Types (ApiPath (..), ApiSurface (..), Seconds (..))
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


-- | A configured client and its latest request's reserved start.
data Client = Client
    { settings :: ClientSettings
    -- ^ What it was built from.
    , reservedStart :: TVar (Maybe UTCTime)
    -- ^ The start reserved for the latest request; the next request
    -- starts no sooner than its own kind's spacing after it ('waitTurn');
    -- 'Nothing' before the first.
    }


-- | A client with no request made yet.
newClient :: ClientSettings -> IO Client
newClient settings = Client settings <$> newTVarIO Nothing


-- | GitHub's REST API version the tool is written against
-- (@X-GitHub-Api-Version@; "API versions": a request without the header
-- gets this version too, so the header pins what the tool reads).
apiVersion :: BS.ByteString
apiVersion = "2022-11-28"


-- | Query parameters, as name and value.
type Query = [(Text, Text)]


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


-- | Wait for the client's turn, send the request, and classify the reply
-- through 'classify', which is told whether the request writes. A read
-- is sent again after a gateway error or a broken connection, once per
-- wait in 'AgentSessionTools.GitHub.Internal.Http.Retry.retryWaits'.
-- After a rate limit a read may wait it out, at most
-- 'AgentSessionTools.GitHub.Internal.Http.RateLimit.maxRateLimitRetries'
-- times. Every timed wait goes through the clock.
fetch
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> Outgoing
    -> ApiPath
    -> URI
    -> Eff es (Either ApiFailure Reply)
fetch = fetchWith classify


-- | 'fetch' with the reply sorted by the classifier given instead of
-- 'classify': the one caller that expects a redirect passes a classifier
-- that lets its 302 through. The retries and the rate-limit wait are the
-- same.
fetchWith
    :: (IOE :> es, Log :> es, Clock :> es)
    => (RequestKind -> UTCTime -> ApiPath -> Reply -> Maybe ApiFailure)
    -> Client
    -> Outgoing
    -> ApiPath
    -> URI
    -> Eff es (Either ApiFailure Reply)
fetchWith classifier client outgoing path uri = attempt 0 0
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
                | otherwise -> case classifier kind at path reply of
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
        previous <- readTVar client.reservedStart
        let start = nextStart (requestSpacing kind) at previous
        writeTVar client.reservedStart $ Just start
        pure start
    let delay = diffUTCTime slot at
    when (delay > 0) $ wait delay


-- | One request, with no redirect followed, no retry of the library's own
-- (the request layer retries through the clock), and every status
-- returned, for the classifier passed to 'fetchWith' to judge. A URI
-- reaches here only from 'requestUri', or as a next link, which
-- 'AgentSessionTools.GitHub.Internal.Http.Paging.pageStep' follows only
-- when it keeps the base URL's scheme.
-- 'AgentSessionTools.GitHub.Internal.Http.Types.parseBaseUrl' admits
-- http(s) alone, so a URI req cannot use is a bug.
send :: Client -> Outgoing -> URI -> IO Reply
send client outgoing uri = case useURI uri of
    Just (Left (url, options)) -> sendTo url options
    Just (Right (url, options)) -> sendTo url options
    Nothing -> error $ "a request URI outside http(s) reached send: " <> T.unpack (URI.render uri)
  where
    sendTo :: Url scheme -> Option scheme -> IO Reply
    sendTo url options = do
        response <- runReq plainConfig $ case outgoing of
            GetRest -> req GET url NoReqBody lbsResponse $ options <> headers
            PostRest body -> req POST url (ReqBodyJson body) lbsResponse $ options <> headers
            PatchRest body -> req PATCH url (ReqBodyJson body) lbsResponse $ options <> headers
            PostGraphQL post -> req POST url (ReqBodyJson $ graphQLBody post) lbsResponse $ options <> headers
        pure $ replyOf response
    graphQLBody post = object ["query" .= documentText post.document, "variables" .= post.variables]
    headers :: Option scheme
    headers =
        userAgentHeader client.settings.userAgent
            <> header "Accept" "application/vnd.github+json"
            <> header "X-GitHub-Api-Version" apiVersion
            <> authorization client.settings.token


-- | One GET of a URL off the API host, with the User-Agent header alone:
-- no token, no Accept or version header, no redirect followed and no
-- retry. The one caller is the download of a job's log, whose URL GitHub
-- hands over in a 302 and whose query carries the storage host's own
-- credential; the token stays on the API host. A URL outside http(s) is
-- 'Nothing': the vendor named a place req cannot reach.
sendBare :: UserAgent -> URI -> IO (Maybe Reply)
sendBare agent uri = case useURI uri of
    Just (Left (url, options)) -> Just <$> sendTo url options
    Just (Right (url, options)) -> Just <$> sendTo url options
    Nothing -> pure Nothing
  where
    sendTo :: Url scheme -> Option scheme -> IO Reply
    sendTo url options =
        replyOf <$> runReq plainConfig (req GET url NoReqBody lbsResponse $ options <> userAgentHeader agent)


-- | The @User-Agent@ header the tool sends on every request.
userAgentHeader :: UserAgent -> Option scheme
userAgentHeader agent = header "User-Agent" (TE.encodeUtf8 agent.unUserAgent)


-- | A response as the request layer reads it: its status, its headers
-- and its body whole.
replyOf :: Req.LbsResponse -> Reply
replyOf response =
    Reply
        { status = responseStatusCode response
        , headers = Http.responseHeaders $ toVanillaResponse response
        , body = responseBody response
        }


-- | req's configuration for every request of the tool, with none of the
-- library's own behaviours: every status returned for the classifier to
-- judge, no redirect followed, no retry.
plainConfig :: HttpConfig
plainConfig =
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
