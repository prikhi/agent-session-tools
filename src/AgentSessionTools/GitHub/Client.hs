{- | The GitHub client and its settings, re-exported past the fence:
the client, built once from the base URL, the User-Agent and the token,
holding its latest request's start, so every request of a run keeps its
distance from the previous one; the base URL, rendered and parsed, and
the User-Agent with its parser; and the tool's own values of them
('githubApi', 'toolUserAgent'). The request layer that owns them,
"AgentSessionTools.GitHub.Internal.Http" and
"AgentSessionTools.GitHub.Internal.Http.Types", is fenced to the GitHub
tree; this module is the one way through the fence to the client.
-}
module AgentSessionTools.GitHub.Client
    ( Client
    , ClientSettings (..)
    , newClient
    , BaseUrl
    , parseBaseUrl
    , renderBaseUrl
    , githubApi
    , UserAgent
    , parseUserAgent
    , toolUserAgent
    ) where

import AgentSessionTools.GitHub.Internal.Http (Client, ClientSettings (..), newClient)
import AgentSessionTools.GitHub.Internal.Http.Types
    ( BaseUrl
    , UserAgent
    , githubApi
    , parseBaseUrl
    , parseUserAgent
    , renderBaseUrl
    , toolUserAgent
    )

