{- | A write to GitHub, as the pull writes make it: the mode a posting
command runs in ('WriteMode': post, or post nothing under @--dry-run@,
shared with the run writes of
"AgentSessionTools.GitHub.Effect.RunWrites"), the request a pull write
sends ('WriteRequest', with its verb 'WriteMethod', built once by the
builder of "AgentSessionTools.GitHub.Effect.PullWrites" and sent by its
real interpreter) and the answer an interpreter gives ('WriteAnswer':
the reply when it posted, the request when it did not). Under
@--dry-run@ the @pr@ reports carry a 'WriteRequest', and their text
form prints it on the line after the verdict ('writeRequestLine');
@checks rerun@'s report carries its path alone, an 'ApiPath'.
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
-- does neither: the one decision the command itself holds. The post
-- belongs to the write effect's interpreter, which the wiring installs
-- by the mode; under @--dry-run@ it installs the one that sends
-- nothing, so the dry run's guarantee is the interpreter's, never a
-- branch in the command.
data WriteMode
    = -- | Record nothing and read nothing back; the interpreter installed
      -- with it posts nothing: a pull write answers the request it would
      -- have sent, which the report carries, and the run write
      -- ("AgentSessionTools.GitHub.Effect.RunWrites") answers as if it
      -- had landed: @--dry-run@.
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
