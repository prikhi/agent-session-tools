{- | A repository on GitHub: its owner and its name ('Repository'), parsed
from @owner/name@ ('parseRepository', which refuses any other form),
rendered back ('renderRepository'), and the API path segments every
repository endpoint starts with ('repositorySegments'). The constructor
is kept for the tests.
-}
module AgentSessionTools.GitHub.Repository
    ( Repository (..)
    , RepositoryOwner (..)
    , RepositoryName (..)
    , parseRepository
    , renderRepository
    , repositorySegments
    ) where

import Data.Text (Text)

import Data.Text qualified as T


-- | A repository on GitHub, such as @example-org/example-repo@.
data Repository = Repository
    { owner :: RepositoryOwner
    -- ^ The user or organisation that holds it.
    , name :: RepositoryName
    -- ^ Its name within the owner.
    }
    deriving stock (Eq, Ord, Show)


-- | The user or organisation that holds a repository (GitHub's path word
-- for it is @owner@).
newtype RepositoryOwner = RepositoryOwner {unRepositoryOwner :: Text}
    deriving stock (Eq, Ord, Show)


-- | A repository's name within its owner (GitHub's path word for it is
-- @repo@).
newtype RepositoryName = RepositoryName {unRepositoryName :: Text}
    deriving stock (Eq, Ord, Show)


-- | A repository from @owner/name@; both parts must be non-empty and hold
-- no further slash. From @example-org/example-repo@ the owner is
-- @example-org@ and the name @example-repo@; @example-repo@ alone is
-- refused.
parseRepository :: Text -> Either Text Repository
parseRepository raw = case T.splitOn "/" raw of
    [owner, name]
        | not (T.null owner) && not (T.null name) ->
            Right Repository {owner = RepositoryOwner owner, name = RepositoryName name}
    _ -> Left $ "not owner/name: " <> raw


-- | @owner/name@.
renderRepository :: Repository -> Text
renderRepository repository = repository.owner.unRepositoryOwner <> "/" <> repository.name.unRepositoryName


-- | @repos/{owner}/{repo}@ as API path segments, the prefix of every
-- repository endpoint: for @example-org/example-repo@ they are
-- @["repos", "example-org", "example-repo"]@.
repositorySegments :: Repository -> [Text]
repositorySegments repository =
    ["repos", repository.owner.unRepositoryOwner, repository.name.unRepositoryName]
