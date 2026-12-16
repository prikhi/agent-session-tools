{- | Decoders from GitHub's JSON into "AgentSessionTools.GitHub.Pull" and
"AgentSessionTools.GitHub.Types", and the encoders of what the tool
sends; one fixture per decoder under @test/fixtures/github/@. Fields the
tool does not use are ignored; an enum value the tool does not know fails
by name; impossible combinations of the wire's fields (open and merged,
say) are refused at decoding.
-}
module AgentSessionTools.GitHub.Internal.Wire
    ( -- * Pull requests
      decodePull
    , decodeNodeId
    , decodePullSummary
    , SearchPage (..)
    , decodeSearchPage
    , decodePullFile

      -- * Writes
    , encodeNewPull
    , readyMutation
    , decodeReadyAnswer

      -- * Shared readers
    , decodeLogin
    , decodeSha
    , decodeTime
    , readinessOf
    ) where

import Control.Monad (when)
import Data.Aeson (Object, Value (..), object, withObject, (.:), (.:?), (.=))
import Data.Aeson.Types (Parser)
import Data.Foldable (toList)
import Data.Maybe (fromMaybe, isJust)
import Data.Text (Text)
import Data.Time (UTCTime)

import Data.Aeson qualified as Aeson
import Data.Text qualified as T

import AgentSessionTools.GitHub.Pull
    ( NewPull (..)
    , PullFile (..)
    , PullHead (..)
    , PullRequest (..)
    , PullState (..)
    , PullSummary (..)
    , parseFileStatus
    )
import AgentSessionTools.GitHub.Types
    ( Branch (..)
    , Login (..)
    , MergeableState (..)
    , Path (..)
    , PullNumber (..)
    , Readiness (..)
    , Sha
    , Url (..)
    , mkSha
    )


-- | A pull request (@GET /repos/{owner}/{repo}/pulls/{number}@). Merged is
-- @merged_at@ set; @mergeable@ is 'MergeableUnknown' when GitHub sends
-- @null@ (it is still computing) or leaves it out.
decodePull :: Value -> Parser PullRequest
decodePull = withObject "PullRequest" $ \o -> do
    number <- PullNumber <$> o .: "number"
    state <- o .:? "merged_at" >>= pullState o
    headRef <- o .: "head" >>= withObject "head" (\h -> PullHead . Branch <$> h .: "ref" <*> (h .: "sha" >>= decodeSha))
    base <- o .: "base" >>= withObject "base" (fmap Branch . (.: "ref"))
    title <- o .: "title"
    body <- fromMaybe "" <$> o .:? "body"
    readiness <- readinessOf <$> o .: "draft"
    mergeable <- mergeableOf <$> o .:? "mergeable"
    author <- o .: "user" >>= decodeLogin
    url <- Url <$> o .: "html_url"
    pure PullRequest {number, state, head = headRef, base, title, body, readiness, mergeable, author, url}


-- | An object's GraphQL id (@node_id@), which GraphQL mutations take.
decodeNodeId :: Value -> Parser Text
decodeNodeId = withObject "node" (.: "node_id")


-- | A pull request as an item of @GET /search/issues@ shows it: an issue
-- with a @pull_request@ object, whose @merged_at@ says whether it was
-- merged.
decodePullSummary :: Value -> Parser PullSummary
decodePullSummary = withObject "Issue" $ \o -> do
    number <- PullNumber <$> o .: "number"
    title <- o .: "title"
    state <- o .: "pull_request" >>= withObject "pull_request" (.:? "merged_at") >>= pullState o
    readiness <- readinessOf <$> o .: "draft"
    author <- o .: "user" >>= decodeLogin
    url <- Url <$> o .: "html_url"
    updatedAt <- o .: "updated_at" >>= decodeTime
    pure PullSummary {number, title, state, readiness, author, url, updatedAt}


-- | A search's answer (@GET /search/issues@): the matches it states, whether
-- it timed out, and the items of this page.
data SearchPage a = SearchPage
    { totalCount :: Int
    -- ^ @total_count@, the matches GitHub states.
    , incomplete :: Bool
    -- ^ @incomplete_results@: the search timed out and may miss matches.
    , items :: [a]
    }
    deriving stock (Eq, Show)


-- | A page of @GET /search/issues@, its items read by the decoder.
decodeSearchPage :: (Value -> Parser a) -> Value -> Parser (SearchPage a)
decodeSearchPage decode = withObject "search" $ \o -> do
    totalCount <- o .: "total_count"
    incomplete <- o .: "incomplete_results"
    items <- o .: "items" >>= Aeson.withArray "items" (traverse decode . toList)
    pure SearchPage {totalCount, incomplete, items}


-- | One file of @GET /repos/{owner}/{repo}/pulls/{number}/files@: its
-- path and its status, which is one of the vendor's seven values.
decodePullFile :: Value -> Parser PullFile
decodePullFile = withObject "DiffEntry" $ \o -> do
    path <- Path <$> o .: "filename"
    raw <- o .: "status"
    status <- maybe (fail $ "status: unknown value " <> show (raw :: Text)) pure $ parseFileStatus raw
    pure PullFile {path, status}


-- | @POST /repos/{owner}/{repo}/pulls@: the head branch of the same
-- repository, the base, the title, the body and the draft flag.
encodeNewPull :: NewPull -> Value
encodeNewPull new =
    object
        [ "head" .= new.head.unBranch
        , "base" .= new.base.unBranch
        , "title" .= new.title
        , "body" .= new.body
        , "draft" .= (new.readiness == Draft)
        ]


-- | GraphQL's @markPullRequestReadyForReview@ for the pull request whose
-- @node_id@ is @$id@, answering its draft flag after.
readyMutation :: Text
readyMutation =
    "mutation($id: ID!) { markPullRequestReadyForReview(input: {pullRequestId: $id}) { pullRequest { isDraft } } }"


-- | The answer to 'readyMutation': the pull request's readiness after.
decodeReadyAnswer :: Value -> Parser Readiness
decodeReadyAnswer =
    withObject "data" $ \o ->
        o .: "markPullRequestReadyForReview"
            >>= withObject "payload" (.: "pullRequest")
            >>= withObject "PullRequest" (fmap readinessOf . (.: "isDraft"))


-- | Open, closed or merged, from the object's @state@ and whether it was
-- merged at some time; open and merged at once is refused.
pullState :: Object -> Maybe Text -> Parser PullState
pullState o mergedAt =
    o .: "state" >>= \case
        ("open" :: Text)
            | isJust mergedAt -> fail "state: open and merged at once"
            | otherwise -> pure Open
        "closed" -> pure $ if isJust mergedAt then Merged else Closed
        other -> fail $ "state: unknown value " <> show other


-- | The draft flag as readiness.
readinessOf :: Bool -> Readiness
readinessOf draft = if draft then Draft else Ready


-- | GitHub's @mergeable@: @true@, @false@, or @null@ while it computes.
mergeableOf :: Maybe Bool -> MergeableState
mergeableOf = \case
    Nothing -> MergeableUnknown
    Just True -> Mergeable
    Just False -> Conflicting


-- | A user object's login (authors, reviewers).
decodeLogin :: Value -> Parser Login
decodeLogin = withObject "User" $ \o -> do
    login <- o .: "login"
    when (T.null login) $ fail "login: empty"
    pure $ Login login


-- | A full commit id.
decodeSha :: Text -> Parser Sha
decodeSha = either (fail . T.unpack) pure . mkSha


-- | A time in GitHub's RFC 3339 form.
decodeTime :: Text -> Parser UTCTime
decodeTime = Aeson.parseJSON . String
