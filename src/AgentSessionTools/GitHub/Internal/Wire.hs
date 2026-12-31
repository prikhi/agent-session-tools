{- | Decoders from GitHub's JSON, and the encoders of what the tool sends:
the decoders read into "AgentSessionTools.GitHub.Pull",
"AgentSessionTools.GitHub.Issue",
"AgentSessionTools.GitHub.Types" and, for a write GitHub rejected,
"AgentSessionTools.GitHub.Failure", and GitHub's words in a 401's or
403's body ('decodeMessage'); one fixture per decoder under
@test/fixtures/github/@. Fields the tool does not use are ignored; an enum value the tool does not know fails by
name; impossible combinations of the wire's fields (open and merged, say)
are refused at decoding.
-}
module AgentSessionTools.GitHub.Internal.Wire
    ( -- * Pull requests
      decodePull
    , decodePullWithMerge
    , decodeNodeId
    , decodePullSummary
    , SearchPage (..)
    , decodeSearchPage
    , decodePullFile

      -- * Issues
    , decodeIssue

      -- * Writes
    , encodeNewPull
    , encodeReplacedBody
    , readyMutation
    , decodeReadyAnswer
    , decodeRejectedWrite

      -- * Shared readers
    , decodeMessage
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

import AgentSessionTools.GitHub.Failure
    ( GitHubSaidData (..)
    , RejectedError (..)
    , RejectedReason (..)
    , RejectedWrite (..)
    , parseRejectedCode
    )
import AgentSessionTools.GitHub.Issue (Issue (..), IssueNumber (..))
import AgentSessionTools.GitHub.Pull
    ( NewPull (..)
    , PullFile (..)
    , PullHead (..)
    , PullHeadRepository (..)
    , PullMergeState (..)
    , PullRequest (..)
    , PullState (..)
    , PullSummary (..)
    , PullWithMerge (..)
    , Title (unTitle)
    , parseFileStatus
    )
import AgentSessionTools.GitHub.Types
    ( ApiPath
    , Branch (unBranch)
    , Login
    , MergeableState (..)
    , NodeId
    , Path (..)
    , PullNumber (..)
    , Readiness (..)
    , Repository
    , Sha
    , Url (..)
    , parseBranch
    , parseLogin
    , parseNodeId
    , parseRepository
    , parseSha
    )


-- | A pull request (@GET /repos/{owner}/{repo}/pulls/{number}@). Merged is
-- @merged_at@ set; @mergeable@ is 'MergeableUnknown' when GitHub sends
-- @null@ (it is still computing) or leaves it out.
decodePull :: Value -> Parser PullRequest
decodePull = withObject "PullRequest" $ \pull -> do
    number <- PullNumber <$> pull .: "number"
    state <- pull .:? "merged_at" >>= pullState pull
    headRef <- pull .: "head" >>= withObject "head" pullHeadOf
    base <- pull .: "base" >>= withObject "base" ((.: "ref") >=> decodeBranch)
    title <- pull .: "title"
    body <- fromMaybe "" <$> pull .:? "body"
    readiness <- readinessOf <$> pull .: "draft"
    mergeable <- mergeableOf <$> pull .:? "mergeable"
    author <- pull .: "user" >>= decodeLogin
    url <- Url <$> pull .: "html_url"
    pure PullRequest {number, state, head = headRef, base, title, body, readiness, mergeable, author, url}


-- | A pull request read for its merge (@GET
-- /repos/{owner}/{repo}/pulls/{number}@, the REST page "Get a pull
-- request"): the state as 'decodePull' reads it, the merge commit
-- (@merge_commit_sha@) read for a merged pull request alone and refused
-- when missing there, where the head's branch is (@head.repo.full_name@
-- against @base.repo.full_name@; a @null@ head repository, a deleted
-- one, is 'HeadForkGone'), the base and the body. From a closed pull
-- request with @merged_at@ set, a @merge_commit_sha@ of forty hex digits
-- and its head's repository the base's, its merge is 'MergeStateMerged'
-- with that commit and its head 'HeadInBase'.
decodePullWithMerge :: Value -> Parser PullWithMerge
decodePullWithMerge = withObject "PullRequest" $ \pull -> do
    number <- PullNumber <$> pull .: "number"
    state <- pull .:? "merged_at" >>= pullState pull
    merge <- case state of
        Open -> pure MergeStateOpen
        Closed -> pure MergeStateClosed
        Merged -> MergeStateMerged <$> (pull .: "merge_commit_sha" >>= decodeSha)
    (headRef, headRepo) <-
        pull .: "head"
            >>= withObject
                "head"
                ( \headObject -> do
                    headRef <- pullHeadOf headObject
                    headRepo <- headObject .:? "repo" >>= traverse decodeRepository
                    pure (headRef, headRepo)
                )
    (base, baseRepo) <-
        pull .: "base"
            >>= withObject
                "base"
                ( \baseObject -> do
                    base <- baseObject .: "ref" >>= decodeBranch
                    baseRepo <- baseObject .: "repo" >>= decodeRepository
                    pure (base, baseRepo)
                )
    body <- fromMaybe "" <$> pull .:? "body"
    let headRepository = case headRepo of
            Nothing -> HeadForkGone
            Just found
                | found == baseRepo -> HeadInBase
                | otherwise -> HeadInFork found
    pure PullWithMerge {number, merge, head = headRef, headRepository, base, body}


-- | A pull request's head object: its branch (@ref@) and its commit
-- (@sha@).
pullHeadOf :: Object -> Parser PullHead
pullHeadOf headObject = do
    branch <- headObject .: "ref" >>= decodeBranch
    sha <- headObject .: "sha" >>= decodeSha
    pure PullHead {branch, sha}


-- | A repository object's @full_name@, through 'parseRepository'.
decodeRepository :: Value -> Parser Repository
decodeRepository =
    withObject "Repository" $ \repository -> repository .: "full_name" >>= ruled "full_name" parseRepository


-- | An object's GraphQL id (@node_id@), which GraphQL mutations take,
-- through 'parseNodeId'.
decodeNodeId :: Value -> Parser NodeId
decodeNodeId = withObject "node" $ \node -> node .: "node_id" >>= ruled "node_id" parseNodeId


-- | A pull request as an item of @GET /search/issues@ shows it: an issue
-- with a @pull_request@ object, whose @merged_at@ says whether it was
-- merged; its @node_id@ is the pull request's own (the receipt: a search
-- item of this project's own repository read live beside its REST
-- object, the two @node_id@s equal; no page states it).
decodePullSummary :: Value -> Parser PullSummary
decodePullSummary = withObject "Issue" $ \item -> do
    number <- PullNumber <$> item .: "number"
    nodeId <- decodeNodeId $ Object item
    title <- item .: "title"
    state <- item .: "pull_request" >>= withObject "pull_request" (.:? "merged_at") >>= pullState item
    readiness <- readinessOf <$> item .: "draft"
    author <- item .: "user" >>= decodeLogin
    url <- Url <$> item .: "html_url"
    updatedAt <- item .: "updated_at" >>= decodeTime
    pure PullSummary {number, nodeId, title, state, readiness, author, url, updatedAt}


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
-- path, its status, which is one of the vendor's seven values, and its
-- lines added and deleted.
decodePullFile :: Value -> Parser PullFile
decodePullFile = withObject "DiffEntry" $ \entry -> do
    path <- Path <$> entry .: "filename"
    status <- entry .: "status" >>= vendorValue "status" parseFileStatus
    additions <- entry .: "additions"
    deletions <- entry .: "deletions"
    pure PullFile {path, status, additions, deletions}


-- | An issue (@GET /repos/{owner}/{repo}/issues/{number}@, the REST page
-- "Get an issue"; the reply of "Update an issue" too): its number and
-- its body, kept byte for byte, empty when GitHub sends @null@. From
-- @{"number": 34, "body": "- [ ] A box\r\n"}@ it is issue 34 with that
-- body, its carriage return kept.
decodeIssue :: Value -> Parser Issue
decodeIssue = withObject "Issue" $ \issue -> do
    number <- IssueNumber <$> issue .: "number"
    body <- fromMaybe "" <$> issue .:? "body"
    pure Issue {number, body}


-- | @POST /repos/{owner}/{repo}/pulls@: the head branch of the same
-- repository, the base, the title, the body and the draft flag.
encodeNewPull :: NewPull -> Value
encodeNewPull new =
    object
        [ "head" .= new.head.unBranch
        , "base" .= new.base.unBranch
        , "title" .= new.title.unTitle
        , "body" .= new.body
        , "draft" .= (new.readiness == Draft)
        ]


-- | The JSON sent with the body alone, which both patches take (@PATCH
-- /repos/{owner}/{repo}/pulls/{number}@ and @PATCH
-- /repos/{owner}/{repo}/issues/{number}@), so nothing else of the pull
-- request or the issue changes. From @"A body."@ it is
-- @{"body": "A body."}@.
encodeReplacedBody :: Text -> Value
encodeReplacedBody body = object ["body" .= body]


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


-- | What GitHub said of a write it rejected with a 409 or a 422, at the
-- path and the status: the shape of the page "Troubleshooting the REST
-- API" (its heading "Validation failed"), a @message@ and an @errors@
-- array (absent: no errors), each error's @code@ required and one of
-- the page's six ('AgentSessionTools.GitHub.Failure.RejectedCode'; an
-- unlisted one fails by name) and its own @message@, @field@ and
-- @resource@ kept where present, nothing composed. From @{"message":
-- "Validation Failed", "errors": [{"resource": "PullRequest", "field":
-- "head", "code": "missing_field"}]}@ the reason is @GitHubSaid@ with
-- the message and the one error @RejectedError {code =
-- CodeMissingField, message = Nothing, field = Just "head", resource =
-- Just "PullRequest"}@.
decodeRejectedWrite :: ApiPath -> Int -> Value -> Parser RejectedWrite
decodeRejectedWrite path status = withObject "rejection" $ \rejection -> do
    message <- rejection .: "message"
    entries <- fromMaybe [] <$> rejection .:? "errors"
    errors <- traverse (withObject "error" rejectedError) entries
    pure RejectedWrite {path, status, reason = GitHubSaid GitHubSaidData {message, errors}}
  where
    rejectedError entry = do
        code <- entry .: "code" >>= vendorValue "code" parseRejectedCode
        message <- entry .:? "message"
        field <- entry .:? "field"
        resource <- entry .:? "resource"
        pure RejectedError {code, message, field, resource}


-- | GitHub's words in a 401's or 403's body, whatever the request: the
-- JSON object's top-level @message@ string, kept as sent; a value that is
-- not an object, or an object with no @message@ string, fails. From
-- @{"message": "Bad credentials"}@ it is @Bad credentials@; from @{}@ it
-- fails.
decodeMessage :: Value -> Parser Text
decodeMessage = withObject "reply" (.: "message")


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
