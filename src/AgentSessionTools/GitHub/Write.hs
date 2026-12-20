{- | A write to GitHub, as every posting command shares it: the mode the
command runs in ('WriteMode': post, or post nothing under @--dry-run@),
the request a write sends ('WriteRequest', with its verb 'WriteMethod',
built once by the write effect's pure builder and sent by its real
interpreter) and the answer an interpreter gives ('WriteAnswer': the
reply when it posted, the request when it did not). The effects that
post are "AgentSessionTools.GitHub.Effect.RunWrites" and
"AgentSessionTools.GitHub.Effect.PullWrites"; the commands that post
carry the request in their reports, and the text form prints it on the
line after the verdict ('writeRequestLine').
-}
module AgentSessionTools.GitHub.Write
    ( WriteMode (..)
    , WriteRequest (..)
    , WriteMethod (..)
    , writeRequestLine
    , WriteAnswer (..)
    ) where

import Data.Aeson (ToJSON, Value)
import Data.Text (Text)
import GHC.Generics (Generic)

import AgentSessionTools.GitHub.Types (ApiPath, renderApiPath)


-- | Whether a posting command posts, records and reads back, or does
-- none of it. The post itself goes through the write effect's
-- interpreter either way; under @--dry-run@ the wiring installs the
-- interpreter that sends nothing, so the dry run's guarantee is the
-- interpreter's, never a branch in the command.
data WriteMode
    = -- | Record nothing and read nothing back; the interpreter installed
      -- with it posts nothing and answers the request it would have
      -- sent, which the report carries: @--dry-run@.
      DryRun
    | -- | Post the request, record it and read it back.
      Post
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON WriteMode


-- | One request a write sends: the verb, the path and the body, built by
-- the write effect's pure builder, so the real interpreter and the
-- dry-run one hold the one request.
data WriteRequest = WriteRequest
    { method :: WriteMethod
    -- ^ The verb.
    , path :: ApiPath
    -- ^ The path posted to.
    , body :: Value
    -- ^ The JSON body: a REST request's own, or a GraphQL mutation's
    -- variables.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON WriteRequest


-- | The verbs the tool sends a write with.
data WriteMethod
    = -- | A REST @POST@.
      RestPost
    | -- | A REST @PATCH@.
      RestPatch
    | -- | A GraphQL mutation, posted to the GraphQL endpoint: the
      -- mutation's name.
      GraphQLMutation Text
    deriving stock (Eq, Show, Generic)


instance ToJSON WriteMethod


-- | The request as one line: the verb and the path, a mutation's name
-- after the GraphQL path. From a @POST@ of @/repos/o/n/pulls@ it is
-- @POST /repos/o/n/pulls@; from the mutation
-- @markPullRequestReadyForReview@ it is
-- @POST /graphql markPullRequestReadyForReview@.
writeRequestLine :: WriteRequest -> Text
writeRequestLine request = case request.method of
    RestPost -> "POST " <> renderApiPath request.path
    RestPatch -> "PATCH " <> renderApiPath request.path
    GraphQLMutation name -> "POST " <> renderApiPath request.path <> " " <> name


-- | What a write's interpreter answers: the reply it decoded, or the
-- request it did not send.
data WriteAnswer a
    = -- | The request was sent and GitHub answered this.
      Posted a
    | -- | Nothing was sent: the request as it would have gone, the
      -- answer of the interpreter @--dry-run@ installs.
      NotSent WriteRequest
    deriving stock (Eq, Show, Functor)
