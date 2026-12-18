{- | Decoders from GitHub's JSON, and the encoders of what the tool sends:
the decoders read into "AgentSessionTools.GitHub.Pull" and
"AgentSessionTools.GitHub.Types", one fixture per decoder under
@test/fixtures/github/@. Fields the tool does not use are ignored; an
enum value the tool does not know fails by name; impossible combinations
of the wire's fields (open and merged, say) are refused at decoding.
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
    , decodeBranch
    , decodeSha
    , decodeTime
    , readinessOf
    , vendorValue
    ) where

import Control.Monad ((>=>))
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
    ( Branch (unBranch)
    , Login
    , MergeableState (..)
    , Path (..)
    , PullNumber (..)
    , Readiness (..)
    , Sha
    , Url (..)
    , parseBranch
    , parseLogin
    , parseSha
    )


-- | A pull request (@GET /repos/{owner}/{repo}/pulls/{number}@). Merged is
-- @merged_at@ set; @mergeable@ is 'MergeableUnknown' when GitHub sends
-- @null@ (it is still computing) or leaves it out.
decodePull :: Value -> Parser PullRequest
decodePull = withObject "PullRequest" $ \pull -> do
    number <- PullNumber <$> pull .: "number"
    state <- pull .:? "merged_at" >>= pullState pull
    headRef <- pull .: "head" >>= withObject "head" headOf
    base <- pull .: "base" >>= withObject "base" ((.: "ref") >=> decodeBranch)
    title <- pull .: "title"
    body <- fromMaybe "" <$> pull .:? "body"
    readiness <- readinessOf <$> pull .: "draft"
    mergeable <- mergeableOf <$> pull .:? "mergeable"
    author <- pull .: "user" >>= decodeLogin
    url <- Url <$> pull .: "html_url"
    pure PullRequest {number, state, head = headRef, base, title, body, readiness, mergeable, author, url}
  where
    headOf headObject = do
        branch <- headObject .: "ref" >>= decodeBranch
        sha <- headObject .: "sha" >>= decodeSha
        pure PullHead {branch, sha}


-- | An object's GraphQL id (@node_id@), which GraphQL mutations take.
decodeNodeId :: Value -> Parser Text
decodeNodeId = withObject "node" (.: "node_id")


-- | A pull request as an item of @GET /search/issues@ shows it: an issue
-- with a @pull_request@ object, whose @merged_at@ says whether it was
-- merged.
decodePullSummary :: Value -> Parser PullSummary
decodePullSummary = withObject "Issue" $ \item -> do
    number <- PullNumber <$> item .: "number"
    title <- item .: "title"
    state <- item .: "pull_request" >>= withObject "pull_request" (.:? "merged_at") >>= pullState item
    readiness <- readinessOf <$> item .: "draft"
    author <- item .: "user" >>= decodeLogin
    url <- Url <$> item .: "html_url"
    updatedAt <- item .: "updated_at" >>= decodeTime
    pure PullSummary {number, title, state, readiness, author, url, updatedAt}


-- | A search's reply (@GET /search/issues@): the matches it states,
-- whether it timed out, and the items of this page.
data SearchPage a = SearchPage
    { totalCount :: Int
    -- ^ @total_count@, the matches GitHub states.
    , incomplete :: Bool
    -- ^ @incomplete_results@: the search timed out and may miss matches.
    , items :: [a]
    -- ^ This page's matches.
    }
    deriving stock (Eq, Show)


-- | A page of @GET /search/issues@, its items read by the decoder.
decodeSearchPage :: (Value -> Parser a) -> Value -> Parser (SearchPage a)
decodeSearchPage decode = withObject "search" $ \page -> do
    totalCount <- page .: "total_count"
    incomplete <- page .: "incomplete_results"
    items <- page .: "items" >>= Aeson.withArray "items" (traverse decode . toList)
    pure SearchPage {totalCount, incomplete, items}


-- | One file of @GET /repos/{owner}/{repo}/pulls/{number}/files@: its
-- path and its status, which is one of the vendor's seven values.
decodePullFile :: Value -> Parser PullFile
decodePullFile = withObject "DiffEntry" $ \entry -> do
    path <- Path <$> entry .: "filename"
    status <- entry .: "status" >>= vendorValue "status" parseFileStatus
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


-- | The reply to 'readyMutation': the pull request's readiness after.
decodeReadyAnswer :: Value -> Parser Readiness
decodeReadyAnswer =
    withObject "data" $ \answer ->
        answer .: "markPullRequestReadyForReview"
            >>= withObject "payload" (.: "pullRequest")
            >>= withObject "PullRequest" (fmap readinessOf . (.: "isDraft"))


-- | Open, closed or merged, from the object's @state@ and whether it was
-- merged at some time; open and merged at once is refused.
pullState :: Object -> Maybe Text -> Parser PullState
pullState pull mergedAt =
    pull .: "state" >>= \case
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


-- | A user object's login (authors, reviewers), through 'parseLogin'.
decodeLogin :: Value -> Parser Login
decodeLogin = withObject "User" $ \user -> user .: "login" >>= ruled "login" parseLogin


-- | A branch name, through 'parseBranch'.
decodeBranch :: Text -> Parser Branch
decodeBranch = ruled "ref" parseBranch


-- | A full commit id, through 'parseSha'.
decodeSha :: Text -> Parser Sha
decodeSha = ruled "sha" parseSha


-- | A time in GitHub's RFC 3339 form.
decodeTime :: Text -> Parser UTCTime
decodeTime = Aeson.parseJSON . String


-- | A vendor enum's value from its spelling, else a failure naming the
-- field and the spelling.
vendorValue :: String -> (Text -> Maybe a) -> Text -> Parser a
vendorValue field parse raw = maybe (fail $ field <> ": unknown value " <> show raw) pure $ parse raw


-- | A value with a rule, through its parser; a refusal names the field.
ruled :: String -> (Text -> Either Text a) -> Text -> Parser a
ruled field parse = either (fail . ((field <> ": ") <>) . T.unpack) pure . parse
