{-# LANGUAGE QuasiQuotes #-}

{- | The values the request layer takes: the API's base URL, the
User-Agent the tool sends, and the tool's own value of each ('githubApi',
'toolUserAgent'); whether a request reads or writes; and a GraphQL
document, a query or a mutation, with its kind and text. Each value with
rules has its parser beside it.
-}
module AgentSessionTools.GitHub.Internal.Http.Types
    ( BaseUrl (unBaseUrl)
    , parseBaseUrl
    , renderBaseUrl
    , githubApi
    , UserAgent (unUserAgent)
    , parseUserAgent
    , toolUserAgent
    , RequestKind (..)
    , GraphQLDocument (..)
    , documentKind
    , documentText
    ) where

import Data.Maybe (isJust)
import Data.Text (Text)
import Data.Version (showVersion)
import Text.URI (URI)
import Text.URI.QQ (uri)

import Data.Text qualified as T
import Text.URI qualified as URI

import Paths_agent_session_tools (version)


-- | The API's base URL: @https://api.github.com@, or a plain @http@ URL
-- on a loopback host where a test server listens. The GraphQL endpoint
-- is @graphql@ under it.
newtype BaseUrl = BaseUrl {unBaseUrl :: URI}
    deriving stock (Eq, Show)


-- | A base URL from an @https@ URL with no path, query or fragment. Plain
-- @http@ is accepted only for a loopback host (@localhost@, @127.0.0.1@),
-- where a test server runs: the token never crosses a network
-- unencrypted.
parseBaseUrl :: Text -> Either Text BaseUrl
parseBaseUrl raw = do
    parsed <-
        either (const $ Left $ "not a URL: " <> raw) Right
            . URI.mkURI
            $ T.dropWhileEnd (== '/') raw
    scheme <- maybe (Left $ "no scheme in " <> raw) (Right . URI.unRText) $ URI.uriScheme parsed
    host <- case URI.uriAuthority parsed of
        Right authority -> Right $ URI.unRText $ URI.authHost authority
        Left _ -> Left $ "no host in " <> raw
    let loopback = host `elem` ["localhost", "127.0.0.1"]
        extra =
            isJust (URI.uriPath parsed)
                || not (null $ URI.uriQuery parsed)
                || isJust (URI.uriFragment parsed)
    case () of
        _
            | scheme /= "https" && not (scheme == "http" && loopback) ->
                Left $ "the URL must use https: " <> raw
            | extra -> Left $ "the URL must have no path, query or fragment: " <> raw
            | otherwise -> Right $ BaseUrl parsed


-- | The URL as given.
renderBaseUrl :: BaseUrl -> Text
renderBaseUrl base = URI.render base.unBaseUrl


-- | The base URL of github.com's API, the host the tool speaks to: an
-- https URL with no path, which is what 'parseBaseUrl' accepts, written
-- as a literal checked when the module compiles.
githubApi :: BaseUrl
githubApi = BaseUrl [uri|https://api.github.com|]


-- | The User-Agent sent with every request; GitHub rejects a request
-- without one ("Getting started with the REST API"). The tool names
-- itself rather than imitate a browser.
newtype UserAgent = UserAgent {unUserAgent :: Text}
    deriving stock (Eq, Show)


-- | A User-Agent from @agent-session-tools/<version>@ with an optional
-- suffix; anything that mentions Mozilla or curl is refused, so the tool
-- never poses as a browser or as another tool.
parseUserAgent :: Text -> Either Text UserAgent
parseUserAgent agent
    | not (userAgentPrefix `T.isPrefixOf` agent) || T.length agent <= T.length userAgentPrefix =
        Left $ "the user agent must be agent-session-tools/<version>: " <> agent
    | any (`T.isInfixOf` T.toLower agent) ["mozilla", "curl"] =
        Left $ "the user agent must not imitate a browser or curl: " <> agent
    | otherwise = Right $ UserAgent agent


-- | What every User-Agent of the tool starts with.
userAgentPrefix :: Text
userAgentPrefix = "agent-session-tools/"


-- | The User-Agent the tool sends: its name and the package's version,
-- which is the shape 'parseUserAgent' accepts, built here directly.
toolUserAgent :: UserAgent
toolUserAgent = UserAgent $ userAgentPrefix <> T.pack (showVersion version)


-- | Whether a request reads or writes, by what it is, not by its verb: a
-- REST @GET@ and a GraphQL query read; a REST @POST@ or @PATCH@ and a
-- GraphQL mutation write. A write that timed out may still have happened,
-- so only a read is sent again; and only a write keeps the longer spacing
-- GitHub asks of content-creating requests.
data RequestKind
    = -- | Changes nothing on GitHub.
      Read
    | -- | May change something on GitHub.
      Write
    deriving stock (Eq, Show, Bounded, Enum)


-- | A GraphQL document the tool posts, named for what it does.
data GraphQLDocument
    = -- | A query: a read.
      Query Text
    | -- | A mutation: a write.
      Mutation Text
    deriving stock (Eq, Show)


-- | What a document does.
documentKind :: GraphQLDocument -> RequestKind
documentKind = \case
    Query _ -> Read
    Mutation _ -> Write


-- | The document's text.
documentText :: GraphQLDocument -> Text
documentText = \case
    Query text -> text
    Mutation text -> text
