{-# LANGUAGE TypeFamilies #-}

{- | Writing pull requests: open one, mark a draft ready, replace a body;
kept apart from the reads, so a command that only reads cannot post.
One builder per operation makes its 'WriteRequest'; the real
interpreter sends that request by its verb and answers 'Posted' with
the decoded reply, and the dry-run interpreter sends nothing and
answers 'NotSent' with the same request, so the request the report
shows is the one sent; 'runPullWritesFor' picks one by the mode. The
request counts are at the module's foot.
-}
module AgentSessionTools.GitHub.Effect.PullWrites
    ( PullWrites (..)
    , createPull
    , markReady
    , replaceBody
    , runPullWritesFor
    , runPullWritesGitHub
    , runPullWritesDryRun

      -- * The requests
    , createPullRequests
    , markReadyRequests
    , replaceBodyRequests
    ) where

import Data.Aeson (object, (.=))
import Data.Aeson.Types (Parser)
import Data.Text (Text)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)

import Data.Aeson qualified as Aeson

import AgentSessionTools.Clock (Clock)
import AgentSessionTools.GitHub.Effect.Pulls (pullPath, pullsPath)
import AgentSessionTools.GitHub.Failure (ApiFailure)
import AgentSessionTools.GitHub.Internal.Http (Client, patchOne, postGraphQL, postOne)
import AgentSessionTools.GitHub.Internal.Http.Types (GraphQLDocument (Mutation))
import AgentSessionTools.GitHub.Internal.Wire
    ( decodePull
    , decodeReadyAnswer
    , encodeNewPull
    , encodeReplacedBody
    , readyMutation
    )
import AgentSessionTools.GitHub.Pull (NewPull, PullRequest)
import AgentSessionTools.GitHub.Types (NodeId (..), PullNumber, Readiness, Repository, graphqlPath)
import AgentSessionTools.GitHub.Write
    ( MutationCall (..)
    , WriteAnswer (..)
    , WriteMethod (..)
    , WriteMode (..)
    , WriteRequest (..)
    )
import AgentSessionTools.Log (Log)


-- | The pull request writes.
data PullWrites :: Effect where
    -- | Open a pull request; the pull request the 201 reply carries.
    CreatePull :: Repository -> NewPull -> PullWrites m (Either ApiFailure (WriteAnswer PullRequest))
    -- | Mark the draft ready for review, by its node id, since the
    -- mutation takes no number; the readiness the mutation reports after.
    MarkReady :: NodeId -> PullWrites m (Either ApiFailure (WriteAnswer Readiness))
    -- | Replace a pull request's body; the pull request the 200 reply
    -- carries.
    ReplaceBody :: Repository -> PullNumber -> Text -> PullWrites m (Either ApiFailure (WriteAnswer PullRequest))


type instance DispatchOf PullWrites = Dynamic


-- | Open the pull request (REST's "Create a pull request": the head
-- branch of the repository into the base, with the title, the body and
-- the draft flag); the pull request GitHub answers with, or the request
-- under @--dry-run@. An 'ApiFailure' when GitHub rejected or could not
-- take the post.
createPull
    :: (PullWrites :> es)
    => Repository -> NewPull -> Eff es (Either ApiFailure (WriteAnswer PullRequest))
createPull repository new = send $ CreatePull repository new


-- | Mark the draft ready for review (GraphQL's
-- @markPullRequestReadyForReview@ on the pull request's node id);
-- the readiness its payload reports, or the request under @--dry-run@.
markReady :: (PullWrites :> es) => NodeId -> Eff es (Either ApiFailure (WriteAnswer Readiness))
markReady = send . MarkReady


-- | Replace the pull request's body (REST's "Update a pull request",
-- the body alone); the pull request GitHub answers with, or the request
-- under @--dry-run@.
replaceBody
    :: (PullWrites :> es)
    => Repository -> PullNumber -> Text -> Eff es (Either ApiFailure (WriteAnswer PullRequest))
replaceBody repository number body = send $ ReplaceBody repository number body


-- | The interpreter the mode picks: GitHub's under 'Post', the one that
-- sends nothing under 'DryRun'.
runPullWritesFor
    :: (IOE :> es, Log :> es, Clock :> es) => WriteMode -> Client -> Eff (PullWrites : es) a -> Eff es a
runPullWritesFor = \case
    Post -> runPullWritesGitHub
    DryRun -> const runPullWritesDryRun


-- | Send each request as its builder makes it, through the request
-- layer by the request's own verb: a REST post by 'postOne', a REST
-- patch by 'patchOne', a mutation by 'postGraphQL' with the call's
-- document and the request's body as the variables; the reply decoded
-- as the operation says (the 201 and the 200 as the pull request, the
-- mutation's payload's draft flag as the readiness). The request layer
-- waits its turn, the spacing between requests, through the clock,
-- hence 'Clock' in the constraint.
runPullWritesGitHub
    :: forall es a. (IOE :> es, Log :> es, Clock :> es) => Client -> Eff (PullWrites : es) a -> Eff es a
runPullWritesGitHub client = interpret_ $ \case
    CreatePull repository new -> sendRequest (openRequest repository new) decodePull
    MarkReady nodeId -> sendRequest (readyRequest nodeId) decodeReadyAnswer
    ReplaceBody repository number body -> sendRequest (bodyRequest repository number body) decodePull
  where
    -- Over the signature's es (its forall scopes it), for any reply type.
    sendRequest :: WriteRequest -> (Aeson.Value -> Parser b) -> Eff es (Either ApiFailure (WriteAnswer b))
    sendRequest request decode =
        fmap Posted <$> case request.method of
            RestPost -> postOne client request.path request.body decode
            RestPatch -> patchOne client request.path request.body decode
            GraphQLMutation call -> postGraphQL client call.document request.body decode


-- | Send nothing and answer each request as its builder makes it: the
-- interpreter @--dry-run@ installs, so the command runs its pre-checks
-- and its report carries the request it would have sent.
runPullWritesDryRun :: Eff (PullWrites : es) a -> Eff es a
runPullWritesDryRun = interpret_ $ \case
    CreatePull repository new -> pure $ Right $ NotSent $ openRequest repository new
    MarkReady nodeId -> pure $ Right $ NotSent $ readyRequest nodeId
    ReplaceBody repository number body -> pure $ Right $ NotSent $ bodyRequest repository number body


-- | The open's request: @POST repos/{owner}/{repo}/pulls@ with the new
-- pull request encoded.
openRequest :: Repository -> NewPull -> WriteRequest
openRequest repository new = WriteRequest {method = RestPost, path = pullsPath repository, body = encodeNewPull new}


-- | The mark-ready's request: the mutation 'readyCall' on the GraphQL
-- endpoint, its variables the node id as @id@.
readyRequest :: NodeId -> WriteRequest
readyRequest nodeId =
    WriteRequest {method = GraphQLMutation readyCall, path = graphqlPath, body = object ["id" .= nodeId.unNodeId]}


-- | The body's request: @PATCH repos/{owner}/{repo}/pulls/{number}@
-- with the body alone.
bodyRequest :: Repository -> PullNumber -> Text -> WriteRequest
bodyRequest repository number body =
    WriteRequest {method = RestPatch, path = pullPath repository number, body = encodeReplacedBody body}


-- | The mutation @markPullRequestReadyForReview@: its name, which the
-- request line prints, and its document, the text 'readyMutation'
-- tagged as a mutation ('Mutation' of 'GraphQLDocument'), which is
-- posted; one value, so the one shown is the one sent.
readyCall :: MutationCall
readyCall = MutationCall {name = "markPullRequestReadyForReview", document = Mutation readyMutation}


-- | The requests one 'createPull' makes.
createPullRequests :: Int
createPullRequests = 1


-- | The requests one 'markReady' makes.
markReadyRequests :: Int
markReadyRequests = 1


-- | The requests one 'replaceBody' makes.
replaceBodyRequests :: Int
replaceBodyRequests = 1
