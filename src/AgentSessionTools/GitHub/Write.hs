{- | A write to GitHub: the mode a posting command runs in ('WriteMode':
post, or post nothing under @--dry-run@), the request a pull write sends
('WriteRequest': its verb, path and body), the verb ('WriteMethod': a
REST POST or PATCH, or a GraphQL mutation with its name and document,
'MutationCall'), that request as JSON and as one printed line
('writeRequestLine': the verb, the path, a mutation's name), and the
answer an interpreter gives ('WriteAnswer': the reply when it posted,
the request when it did not). Both interpreters take the request from
the one builder per operation, so the one a dry run shows is the one a
post sends.
-}
module AgentSessionTools.GitHub.Write
    ( WriteMode (..)
    , WriteRequest (..)
    , WriteMethod (..)
    , MutationCall (..)
    , writeRequestLine
    , WriteAnswer (..)
    ) where

import Data.Aeson (ToJSON (..), Value, object, (.=))
import Data.Text (Text)
import GHC.Generics (Generic)

import AgentSessionTools.GitHub.Internal.Http.Types (GraphQLDocument)
import AgentSessionTools.GitHub.Types (ApiPath, renderApiPath)


-- | Whether a posting command records its write and reads it back, or
-- does neither. What posts to GitHub belongs to its effect's
-- interpreter, which the wiring installs by the mode; under @--dry-run@
-- it installs the one that sends nothing, so nothing posts whatever the
-- command does. A local write with no interpreter of its own is the
-- command's to skip on the mode: @pr update@ skips its merges and state
-- files, and @pr finish@ its copies, removals, switches, deletions and
-- base moves; each still runs its fetch, which writes the
-- remote-tracking refs and @FETCH_HEAD@.
data WriteMode
    = -- | Record nothing and read nothing back; the interpreter installed
      -- with it posts nothing: a pull write answers the request it would
      -- have sent, which the report carries, the run write
      -- ("AgentSessionTools.GitHub.Effect.RunWrites") answers as if it
      -- had landed, and the push ("AgentSessionTools.Git.Push") runs
      -- nothing and answers as taken: @--dry-run@.
      DryRun
    | -- | Post the request, record it and read it back.
      Post
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON WriteMode


-- | One request a pull write sends: the verb, the path and the body,
-- built by the write effect's builder, so the real interpreter and the
-- dry-run one hold the same request.
data WriteRequest = WriteRequest
    { method :: WriteMethod
    -- ^ The verb.
    , path :: ApiPath
    -- ^ The path posted to.
    , body :: Value
    -- ^ The JSON body: a REST request's own, or a GraphQL mutation's
    -- variables.
    }
    deriving stock (Eq, Show)


-- | The request as the text form prints it: @method@ is the verb sent
-- (@POST@, @PATCH@), @path@ the rendered path, @body@ the body, and for a
-- mutation @mutation@ its name. From the mutation
-- @markPullRequestReadyForReview@ on @/graphql@ with the variables
-- @{"id": "N"}@ it is @{"method": "POST", "path": "/graphql", "body":
-- {"id": "N"}, "mutation": "markPullRequestReadyForReview"}@.
instance ToJSON WriteRequest where
    toJSON request =
        object $ ["method" .= verbWord request.method, "path" .= request.path, "body" .= request.body] <> mutationKey
      where
        mutationKey = case request.method of
            GraphQLMutation call -> ["mutation" .= call.name]
            RestPost -> []
            RestPatch -> []


-- | The verbs the tool sends a write with.
data WriteMethod
    = -- | A REST @POST@.
      RestPost
    | -- | A REST @PATCH@.
      RestPatch
    | -- | A GraphQL mutation, posted to the GraphQL endpoint: its name
      -- and its document.
      GraphQLMutation MutationCall
    deriving stock (Eq, Show)


-- | A GraphQL mutation as the tool calls it: the name the request line
-- prints and the document the real interpreter posts, held together so
-- the one shown is the one sent.
data MutationCall = MutationCall
    { name :: Text
    -- ^ The mutation's name, as the GraphQL reference lists it.
    , document :: GraphQLDocument
    -- ^ The document posted, with its variables as the request's body.
    }
    deriving stock (Eq, Show)


-- | The verb as the wire spells it: @POST@ for a REST post and for a
-- mutation, @PATCH@ for a REST patch.
verbWord :: WriteMethod -> Text
verbWord = \case
    RestPost -> "POST"
    RestPatch -> "PATCH"
    GraphQLMutation _ -> "POST"


-- | The request as one line: the verb and the path, a mutation's name
-- after the GraphQL path. From a @POST@ of @/repos/o/n/pulls@ it is
-- @POST /repos/o/n/pulls@; from the mutation
-- @markPullRequestReadyForReview@ it is
-- @POST /graphql markPullRequestReadyForReview@.
writeRequestLine :: WriteRequest -> Text
writeRequestLine request = verbWord request.method <> " " <> renderApiPath request.path <> mutationSuffix
  where
    mutationSuffix = case request.method of
        GraphQLMutation call -> " " <> call.name
        RestPost -> ""
        RestPatch -> ""


-- | What a write's interpreter answers: the reply it decoded, or the
-- request it did not send.
data WriteAnswer a
    = -- | The request was sent and GitHub answered this.
      Posted a
    | -- | Nothing was sent: the request as it would have gone, the
      -- answer of the interpreter @--dry-run@ installs.
      NotSent WriteRequest
    deriving stock (Eq, Show)
