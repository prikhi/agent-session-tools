{-# LANGUAGE TypeFamilies #-}

{- | Writing pull requests: open one, mark a draft ready, replace a body;
kept apart from the reads, so a command that only reads cannot post.
Two interpreters: GitHub's, which sends the request the pure builder
makes ('openRequest', 'readyRequest', 'bodyRequest') and answers
'Posted' with the decoded reply; and the one @--dry-run@ installs,
which sends nothing and answers 'NotSent' with that same request. The
dry run shows in the answer, not as a landed reply, because a pull
write's reply (the number, the record the read-back compares) is
nothing an interpreter can invent; the one builder keeps the request
the report shows the request the real interpreter sends. The requests
each operation makes are a constant beside it.
-}
module AgentSessionTools.GitHub.Effect.PullWrites
    ( PullWrites (..)
    , createPull
    , markReady
    , editBody
    , runPullWritesGitHub
    , runPullWritesDryRun

      -- * The requests
    , openRequest
    , readyRequest
    , bodyRequest
    , readyMutationName
    , createPullRequests
    , markReadyRequests
    , editBodyRequests
    ) where

import Data.Aeson (object, (.=))
import Data.Text (Text)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)

import AgentSessionTools.Clock (Clock)
import AgentSessionTools.GitHub.Effect.Pulls (pullPath, pullsPath)
import AgentSessionTools.GitHub.Failure (ApiFailure)
import AgentSessionTools.GitHub.Internal.Http (Client, patchOne, postGraphQL, postOne)
import AgentSessionTools.GitHub.Internal.Http.Types (GraphQLDocument (..))
import AgentSessionTools.GitHub.Internal.Wire
    ( decodePull
    , decodeReadyAnswer
    , encodeBodyEdit
    , encodeNewPull
    , readyMutation
    )
import AgentSessionTools.GitHub.Pull (NewPull, PullRequest)
import AgentSessionTools.GitHub.Types (NodeId (..), PullNumber, Readiness, Repository, graphqlPath)
import AgentSessionTools.GitHub.Write (WriteAnswer (..), WriteMethod (..), WriteRequest (..))
import AgentSessionTools.Log (Log)


-- | The pull request writes.
data PullWrites :: Effect where
    -- | Open a pull request; the 201's pull request.
    CreatePull :: Repository -> NewPull -> PullWrites m (Either ApiFailure (WriteAnswer PullRequest))
    -- | Mark the draft with the node id ready for review; the readiness
    -- the mutation reports after.
    MarkReady :: NodeId -> PullWrites m (Either ApiFailure (WriteAnswer Readiness))
    -- | Replace a pull request's body; the 200's pull request.
    EditBody :: Repository -> PullNumber -> Text -> PullWrites m (Either ApiFailure (WriteAnswer PullRequest))


type instance DispatchOf PullWrites = Dynamic


-- | Open the pull request ("Create a pull request": the head branch of
-- the repository into the base, with the title, the body and the draft
-- flag); the pull request GitHub answers with, or the request under
-- @--dry-run@. An 'ApiFailure' when GitHub refused or could not take
-- the post.
createPull :: (PullWrites :> es) => Repository -> NewPull -> Eff es (Either ApiFailure (WriteAnswer PullRequest))
createPull repository new = send $ CreatePull repository new


-- | Mark the draft ready for review (GraphQL's
-- @markPullRequestReadyForReview@ on the pull request's node id);
-- the readiness its payload reports, or the request under @--dry-run@.
markReady :: (PullWrites :> es) => NodeId -> Eff es (Either ApiFailure (WriteAnswer Readiness))
markReady = send . MarkReady


-- | Replace the pull request's body ("Update a pull request", the body
-- alone); the pull request GitHub answers with, or the request under
-- @--dry-run@.
editBody
    :: (PullWrites :> es) => Repository -> PullNumber -> Text -> Eff es (Either ApiFailure (WriteAnswer PullRequest))
editBody repository number body = send $ EditBody repository number body


-- | Send each request as its builder makes it, through the request
-- layer: the open by 'postOne' (the 201 decoded as the pull request),
-- the mutation by 'postGraphQL' with the request's body as its
-- variables (the payload's draft flag decoded as the readiness), the
-- body edit by 'patchOne' (the 200 decoded as the pull request).
runPullWritesGitHub :: (IOE :> es, Log :> es, Clock :> es) => Client -> Eff (PullWrites : es) a -> Eff es a
runPullWritesGitHub client = interpret_ $ \case
    CreatePull repository new ->
        let request = openRequest repository new
         in fmap Posted <$> postOne client request.path request.body decodePull
    MarkReady nodeId ->
        let request = readyRequest nodeId
         in fmap Posted <$> postGraphQL client (Mutation readyMutation) request.body decodeReadyAnswer
    EditBody repository number body ->
        let request = bodyRequest repository number body
         in fmap Posted <$> patchOne client request.path request.body decodePull


-- | Send nothing and answer each request as its builder makes it: the
-- interpreter @--dry-run@ installs, so the command runs its pre-checks
-- and its report carries the request it would have sent.
runPullWritesDryRun :: Eff (PullWrites : es) a -> Eff es a
runPullWritesDryRun = interpret_ $ \case
    CreatePull repository new -> pure $ Right $ NotSent $ openRequest repository new
    MarkReady nodeId -> pure $ Right $ NotSent $ readyRequest nodeId
    EditBody repository number body -> pure $ Right $ NotSent $ bodyRequest repository number body


-- | The open's request: @POST repos/{owner}/{repo}/pulls@ with the new
-- pull request encoded.
openRequest :: Repository -> NewPull -> WriteRequest
openRequest repository new = WriteRequest {method = RestPost, path = pullsPath repository, body = encodeNewPull new}


-- | The mark-ready's request: the mutation 'readyMutationName' on the
-- GraphQL endpoint, its variables the node id as @id@.
readyRequest :: NodeId -> WriteRequest
readyRequest nodeId =
    WriteRequest
        { method = GraphQLMutation readyMutationName
        , path = graphqlPath
        , body = object ["id" .= nodeId.unNodeId]
        }


-- | The body edit's request: @PATCH repos/{owner}/{repo}/pulls/{number}@
-- with the body alone.
bodyRequest :: Repository -> PullNumber -> Text -> WriteRequest
bodyRequest repository number body =
    WriteRequest {method = RestPatch, path = pullPath repository number, body = encodeBodyEdit body}


-- | The mutation 'readyMutation' calls, as the request line names it.
readyMutationName :: Text
readyMutationName = "markPullRequestReadyForReview"


-- | The requests one 'createPull' makes.
createPullRequests :: Int
createPullRequests = 1


-- | The requests one 'markReady' makes.
markReadyRequests :: Int
markReadyRequests = 1


-- | The requests one 'editBody' makes.
editBodyRequests :: Int
editBodyRequests = 1
