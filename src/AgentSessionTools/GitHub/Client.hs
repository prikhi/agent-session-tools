{- | The client every GitHub effect's interpreter shares: built once by the
wiring from the API root, the User-Agent and the token, and handed to
each @run*GitHub@, so every request of a run keeps its distance from the
previous one. The request path behind it is
"AgentSessionTools.GitHub.Internal.Http", which only the interpreters
call; what the wiring needs to build the client comes through here.
-}
module AgentSessionTools.GitHub.Client
    ( Client
    , ClientSettings (..)
    , newClient
    , BaseUrl
    , mkBaseUrl
    , renderBaseUrl
    , githubApi
    , UserAgent
    , mkUserAgent
    , toolUserAgent
    ) where

import AgentSessionTools.GitHub.Internal.Http (Client, ClientSettings (..), newClient)
import AgentSessionTools.GitHub.Internal.Http.Types
    ( BaseUrl
    , UserAgent
    , githubApi
    , mkBaseUrl
    , mkUserAgent
    , renderBaseUrl
    , toolUserAgent
    )

