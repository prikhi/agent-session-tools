{- | A path on the API: which API it is on ('ApiSurface') and the segments
under that API's root ('ApiPath'), built by 'apiPath' or 'graphqlPath'
and rendered by 'renderApiPath'. It holds no host, query or credentials,
so it is safe in logs and errors. A path encodes to JSON as its rendered
form.
-}
module AgentSessionTools.GitHub.ApiPath
    ( ApiPath (surface, segments)
    , ApiSurface (..)
    , apiPath
    , graphqlPath
    , renderApiPath
    ) where

import Data.Aeson (ToJSON (..))
import Data.Text (Text)

import Data.Text qualified as T


-- | A path on the API: a surface and the segments under it. It holds no
-- host, query or credentials, so it is safe in logs and errors. Built by
-- 'apiPath' or 'graphqlPath'; the constructor is hidden because a GraphQL
-- path carries no segments.
data ApiPath = ApiPath
    { surface :: ApiSurface
    -- ^ Which API the path is on.
    , segments :: [Text]
    -- ^ The path's segments below the surface's root.
    }
    deriving stock (Eq, Show)


-- | As its rendered path ('renderApiPath'), the form a report shows an
-- agent: @"/repos/example-org/example-repo"@.
instance ToJSON ApiPath where
    toJSON = toJSON . renderApiPath


-- | Which API a path is on, both under the client's base URL.
data ApiSurface
    = -- | The REST API, at the client's base URL.
      Rest
    | -- | The GraphQL API, at @graphql@ under the client's base URL.
      GraphQL
    deriving stock (Eq, Show, Bounded, Enum)


-- | A path on the REST API from its segments, such as
-- @["repos", "example-org", "example-repo"]@.
apiPath :: [Text] -> ApiPath
apiPath segments = ApiPath {surface = Rest, segments}


-- | The GraphQL endpoint.
graphqlPath :: ApiPath
graphqlPath = ApiPath {surface = GraphQL, segments = []}


-- | @/repos/example-org/example-repo@ for a path on the REST API;
-- @/graphql@ for GraphQL.
renderApiPath :: ApiPath -> Text
renderApiPath path = prefix <> T.concat (map ("/" <>) path.segments)
  where
    prefix = case path.surface of
        Rest -> ""
        GraphQL -> "/graphql"
