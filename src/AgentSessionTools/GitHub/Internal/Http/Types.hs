{- | The request-layer values the request path takes: the API root, the
User-Agent the tool sends, and the methods it sends. Each has its parser
beside it; "AgentSessionTools.GitHub.Client" hands the first two to the
wiring.
-}
module AgentSessionTools.GitHub.Internal.Http.Types
    ( BaseUrl (unBaseUrl)
    , mkBaseUrl
    , renderBaseUrl
    , githubApi
    , UserAgent (unUserAgent)
    , mkUserAgent
    , toolUserAgent
    , HttpMethod (..)
    ) where

import Data.Maybe (isJust)
import Data.Text (Text)
import Data.Version (showVersion)
import Text.URI (URI)

import Data.Text qualified as T
import Text.URI qualified as URI

import Paths_agent_session_tools (version)


-- | The API's root: @https://api.github.com@, or a plain @http@ URL on a
-- loopback host where a test server listens. The GraphQL endpoint is
-- @graphql@ under it.
newtype BaseUrl = BaseUrl {unBaseUrl :: URI}
    deriving stock (Eq, Show)


-- | Accept an @https@ URL with no path, query or fragment. Plain @http@ is
-- accepted only for a loopback host (@localhost@, @127.0.0.1@), where a
-- test server runs: the token never crosses a network unencrypted.
mkBaseUrl :: Text -> Either Text BaseUrl
mkBaseUrl raw = do
    uri <-
        either (const $ Left $ "not a URL: " <> raw) Right
            . URI.mkURI
            $ T.dropWhileEnd (== '/') raw
    scheme <- maybe (Left $ "no scheme in " <> raw) (Right . URI.unRText) $ URI.uriScheme uri
    host <- case URI.uriAuthority uri of
        Right auth -> Right $ URI.unRText $ URI.authHost auth
        Left _ -> Left $ "no host in " <> raw
    let loopback = host `elem` ["localhost", "127.0.0.1"]
        extra = isJust (URI.uriPath uri) || not (null $ URI.uriQuery uri) || isJust (URI.uriFragment uri)
    case () of
        _
            | scheme /= "https" && not (scheme == "http" && loopback) ->
                Left $ "the URL must use https: " <> raw
            | extra -> Left $ "the URL must have no path, query or fragment: " <> raw
            | otherwise -> Right $ BaseUrl uri


-- | The URL as given.
renderBaseUrl :: BaseUrl -> Text
renderBaseUrl base = URI.render base.unBaseUrl


-- | The API root of github.com, the host the tool speaks to.
githubApi :: BaseUrl
githubApi = either (error . T.unpack) id $ mkBaseUrl "https://api.github.com"


-- | The User-Agent sent with every request; GitHub rejects a request
-- without one ("Getting started with the REST API"). The tool names
-- itself rather than imitate a browser.
newtype UserAgent = UserAgent {unUserAgent :: Text}
    deriving stock (Eq, Show)


-- | Accept @agent-session-tools/<version>@ with an optional suffix; refuse
-- anything that mentions Mozilla or curl, so the tool never poses as a
-- browser or as another tool.
mkUserAgent :: Text -> Either Text UserAgent
mkUserAgent ua
    | not (prefix `T.isPrefixOf` ua) || T.length ua <= T.length prefix =
        Left $ "the user agent must be agent-session-tools/<version>: " <> ua
    | any (`T.isInfixOf` T.toLower ua) ["mozilla", "curl"] =
        Left $ "the user agent must not imitate a browser or curl: " <> ua
    | otherwise = Right $ UserAgent ua
  where
    prefix = "agent-session-tools/"


-- | The User-Agent the tool sends: its name and the package's version.
toolUserAgent :: UserAgent
toolUserAgent =
    either (error . T.unpack) id $
        mkUserAgent $
            "agent-session-tools/" <> T.pack (showVersion version)


-- | The methods the tool sends.
data HttpMethod
    = HttpGet
    | HttpPost
    | HttpPatch
    deriving stock (Eq, Show, Bounded, Enum)
