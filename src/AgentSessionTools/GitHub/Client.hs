{- | The client every GitHub effect's interpreter shares: built once by the
wiring from the base URL, the User-Agent and the token, and handed to
each @run*GitHub@, so every request of a run keeps its distance from the
previous one. The request layer behind it is
"AgentSessionTools.GitHub.Internal.Http", which only the interpreters
call; what the wiring and the suite's fixture server need to build the
client comes through here.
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

