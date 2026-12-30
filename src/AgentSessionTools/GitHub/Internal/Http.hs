{- | The reads and writes over one request to GitHub, REST and GraphQL:
one object, a paged listing (the @Link@ header), a write by POST or
PATCH, a write whose reply's body is ignored, the body behind a redirect
(the one request that leaves the API host, with no token), a GraphQL
document and a connection paged by cursor. A REST listing's pages walked
are checked against the @last@ page its first reply named, a
connection's nodes against the total GitHub stated; 'pageSize' is the
entries per page a REST listing asks for. The request itself (the
client, its turn, the send, the retries and the classification) is
"AgentSessionTools.GitHub.Internal.Http.Request", whose client and query
type this module re-exports for the interpreters (the wiring takes the
client through "AgentSessionTools.GitHub.Client"); the API version and
the spacing of "AgentSessionTools.GitHub.Internal.Http.Spacing" (the two
floors, the one each kind keeps and the next start) are re-exported too.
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
    , postEmpty
    , getRedirectedBody
    , postGraphQL
    , getGraphQLPages
    , followConnection
    ) where

import Control.Applicative ((<|>))
import Control.Exception (try)
import Control.Monad (void)
import Data.Aeson (Object, Value (..), withObject, (.:?))
import Data.Aeson.Types (Parser, parseEither)
import Data.Bifunctor (first)
import Data.Either (fromRight)
import Data.List.NonEmpty (NonEmpty (..))
import Data.Maybe (fromMaybe, mapMaybe)
import Data.Text (Text)
import Data.Time (UTCTime)
import Effectful (Eff, IOE, liftIO, (:>))

import Data.Aeson qualified as Aeson
import Data.ByteString.Lazy qualified as LBS
import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T
import Network.HTTP.Req qualified as Req
import Text.URI qualified as URI

import AgentSessionTools.Clock (Clock, now)
import AgentSessionTools.GitHub.Failure (ApiFailure (..), Challenge (..), ChallengeReply (..), saidOf)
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
import AgentSessionTools.GitHub.Internal.Http.RateLimit (statedWait)
import AgentSessionTools.GitHub.Internal.Http.Request
    ( Client (..)
    , ClientSettings (..)
    , GraphQLPost (..)
    , Outgoing (..)
    , Query
    , apiVersion
    , baseUri
    , fetch
    , fetchWith
    , newClient
    , requestUri
    , sendBare
    )
import AgentSessionTools.GitHub.Internal.Http.Spacing (nextStart, readSpacing, requestSpacing, writeSpacing)
import AgentSessionTools.GitHub.Internal.Http.Status (Reply (..), classifyRedirect, classifyStorage)
import AgentSessionTools.GitHub.Internal.Http.Transport (transportOf)
import AgentSessionTools.GitHub.Internal.Http.Types (GraphQLDocument)
import AgentSessionTools.GitHub.Types (ApiPath, graphqlPath)
import AgentSessionTools.Log (Log)
import AgentSessionTools.Text (decodeLenient)


-- | Entries per page, the most GitHub serves (@per_page@, "Using
-- pagination in the REST API").
pageSize :: Int
pageSize = 100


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


-- | POST a JSON body and ignore the reply's body: a write, never sent
-- again, whose 2xx carries nothing to decode (a 201 with an empty body,
-- which a JSON decode would refuse); a 401's or 403's body is read for
-- its @message@, and a 409's or 422's for what GitHub said of the write.
-- From a 201 the answer is @Right ()@; from a 403
-- saying @no@, 'Challenged' with 'Forbidden' and the words @no@.
postEmpty
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> ApiPath
    -> Value
    -> Eff es (Either ApiFailure ())
postEmpty client path body = void <$> fetch client (PostRest body) path (requestUri client path [])


-- | The body behind a redirect: GET the path expecting a 302 whose
-- @Location@ names where the body is, then GET that URL on a bare
-- request ('sendBare': the User-Agent alone, no token, no redirect
-- followed, no retry). The first GET is a counted API request, sorted
-- through 'classifyRedirect': a 302 carrying a @Location@ is let
-- through; every other reply, a 302 with no @Location@ included, is
-- sorted as any read's is. The second GET leaves the API host, and its
-- reply is sorted by 'classifyStorage': a 404 is @Right Nothing@
-- (nothing is stored there), a 2xx is the body, anything else is
-- 'DownloadFailed'; an 'ApiFailure' either way. From a 302 to a URL that
-- answers 200 with @hello@, the answer is @Right (Just "hello")@.
getRedirectedBody
    :: (IOE :> es, Log :> es, Clock :> es)
    => Client
    -> ApiPath
    -> Eff es (Either ApiFailure (Maybe LBS.ByteString))
getRedirectedBody client path =
    fetchWith classifyRedirect client GetRest path (requestUri client path []) >>= \case
        Left failure -> pure $ Left failure
        Right reply -> case redirectTarget reply of
            Left failure -> pure $ Left failure
            Right target -> do
                result <- liftIO $ try $ sendBare client.settings.userAgent target
                pure $ case result of
                    Left (failure :: Req.HttpException) -> Left $ NoReply $ transportOf failure
                    Right Nothing -> Left $ Undecodable "location: scheme not http(s)"
                    Right (Just download) -> classifyStorage download


-- | Where a 302 points: its @Location@ header as a URI. A reply of
-- another status is the status the tool did not expect here (the
-- classifier let a 2xx through, as any read's would, but a body in
-- place of a redirect is not what this read asked for); a @Location@
-- that is not a URI is 'Undecodable', naming the header; an
-- 'ApiFailure' either way. A 302 with no @Location@ never reaches here
-- through 'classifyRedirect', which sorts it first; the clause for it
-- keeps this function total over any reply. From a 302 whose
-- @Location@ is @https://storage.test/log@ it is that URI.
redirectTarget :: Reply -> Either ApiFailure URI.URI
redirectTarget reply
    | reply.status /= 302 = Left $ UnexpectedStatus reply.status
    | otherwise = case lookup "location" reply.headers of
        Nothing -> Left $ UnexpectedStatus reply.status
        Just location ->
            maybe (Left $ Undecodable "location: not a URI") Right $ URI.mkURI $ decodeLenient location


-- | POST a GraphQL document with its variables and decode the answer's
-- @data@; a query is a read, a mutation a write. An answer with @errors@
-- comes with HTTP 200; its errors are read by their @type@: @NOT_FOUND@
-- is 'NotFound' at the GraphQL path, @FORBIDDEN@ and
-- @INSUFFICIENT_SCOPES@ are 'Challenged' with 'GraphQLForbidden' and
-- those errors' messages unless an error typed @RATE_LIMITED@ is among
-- them, which wins over both, and @RATE_LIMITED@ is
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


-- | A GraphQL answer's @data@, or the failure its @errors@ stand for, the
-- first of these that fits: rate limited, challenged, not found, else
-- the errors' messages. An error typed @FORBIDDEN@ or
-- @INSUFFICIENT_SCOPES@ is a forbidden error here. From errors typed
-- @FORBIDDEN@ saying @a@ and @INSUFFICIENT_SCOPES@ saying @b@ it is
-- 'Challenged' with 'GraphQLForbidden' and the words @a; b@. A forbidden
-- error with no message, or with one empty or of white space alone, adds
-- no words ('saidOf'); the refusal carries none when no forbidden error
-- has words. An unclassified error with no @message@ stands in the
-- 'GraphQLErrors' list as @an error with no message@.
graphQLData :: UTCTime -> Reply -> Either ApiFailure Value
graphQLData at reply =
    case parseEither answerFields =<< Aeson.eitherDecode reply.body of
        Left why -> Left $ Undecodable $ T.pack why
        Right (_, Just errors) | not (null errors) -> Left $ failureOf $ map errorFields errors
        Right (Just answer, _) -> Right answer
        Right (Nothing, _) -> Left $ Undecodable "no data and no errors"
  where
    answerFields = withObject "GraphQL" $ \answer -> (,) <$> answer .:? "data" <*> answer .:? "errors"
    errorFields :: Value -> (Maybe Text, Maybe Text)
    errorFields =
        fromRight (Nothing, Nothing)
            . parseEither (withObject "error" $ \failure -> (,) <$> failure .:? "type" <*> failure .:? "message")
    failureOf errors
        | any ((== Just "RATE_LIMITED") . fst) errors = RateLimited $ statedWait at reply.headers
        | not (null forbidden) = Challenged Challenge {how = GraphQLForbidden, said = joined $ mapMaybe snd forbidden}
        | any ((== Just "NOT_FOUND") . fst) errors = NotFound graphqlPath
        | otherwise = GraphQLErrors $ map (fromMaybe "an error with no message" . snd) errors
      where
        -- The errors typed as a refusal of the token or the account, in
        -- GitHub's order.
        forbidden = filter ((`elem` [Just "FORBIDDEN", Just "INSUFFICIENT_SCOPES"]) . fst) errors
        -- The messages the forbidden errors carry, as one text, each that
        -- names nothing dropped first ('saidOf'); none when no message is
        -- left, since the words are GitHub's or absent, never the tool's
        -- placeholder.
        joined messages = case mapMaybe saidOf messages of
            [] -> Nothing
            kept -> Just $ T.intercalate "; " kept


-- | Decode a body with a parser; the failure names aeson's path into the
-- JSON and the field.
decodeWith :: (Value -> Parser a) -> LBS.ByteString -> Either ApiFailure a
decodeWith decode body =
    first (Undecodable . T.pack) $ Aeson.eitherDecode body >>= parseEither decode
