{- | The in-memory interpreters of the GitHub effects, answered from the
'World' the way GitHub answers: a missing pull request is 'NotFound' at
the path the real interpreter would ask, the activity's comments are cut
at the window as the real interpreter cuts them, and the conversation is
the held activity's comments, reviews and threads through the real
interpreter's own 'conversationOf', so the sort is one function. Inside
the GitHub fence, so the window cut and the sort are reached as the real
interpreter reaches them.
-}
module AgentSessionTools.GitHub.Fake
    ( runPullsFake
    , runActivityFake
    ) where

import Effectful (Eff)
import Effectful.Dispatch.Dynamic (interpret_)

import Data.Map.Strict qualified as Map

import AgentSessionTools.Fake (FakeCall (..), FakeState, World (..), answer)
import AgentSessionTools.GitHub.Activity (PullActivity (..))
import AgentSessionTools.GitHub.Effect.Activity (Activity (..))
import AgentSessionTools.GitHub.Effect.Pulls (Pulls (..), pullFilesPath, pullPath)
import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Internal.Http.Paging (WindowCut (..))
import AgentSessionTools.GitHub.Internal.Wire.Activity (cutAtWindow)
import AgentSessionTools.GitHub.Internal.Wire.Conversation (conversationOf)
import AgentSessionTools.GitHub.Pull (PullRequest (..))


-- | Answer from the world.
runPullsFake :: (FakeState es) => Eff (Pulls : es) a -> Eff es a
runPullsFake = interpret_ $ \case
    GetPull repository number -> answer (GotPull number) $ \world ->
        case filter ((== number) . (.number)) (Map.findWithDefault [] repository world.pulls) of
            found : _ -> Right found
            [] -> Left $ NotFound $ pullPath repository number
    ListMyOpenPulls repository -> answer ListedMyOpenPulls $ \world ->
        Right $ Map.findWithDefault [] repository world.mine
    GetFiles repository number -> answer (GotFiles number) $ \world ->
        maybe (Left $ NotFound $ pullFilesPath repository number) Right $ Map.lookup (repository, number) world.pullFiles


-- | Answer from the world: the held activity with its comments cut at the
-- window, or the conversation from the held activity's comments, reviews
-- and threads whole; a pull request not held is 'NotFound' at the pull
-- request's path, as the real interpreter re-tags GitHub's @NOT_FOUND@.
runActivityFake :: (FakeState es) => Eff (Activity : es) a -> Eff es a
runActivityFake = interpret_ $ \case
    GetActivity repository number since -> answer (GotActivity number since) $ \world ->
        case Map.lookup (repository, number) world.activity of
            Nothing -> Left $ NotFound $ pullPath repository number
            Just held -> Right held {comments = within $ cutAtWindow since held.comments}
    GetConversation repository number -> answer (GotConversation number) $ \world ->
        case Map.lookup (repository, number) world.activity of
            Nothing -> Left $ NotFound $ pullPath repository number
            Just held -> Right $ conversationOf held.comments held.reviews held.reviewThreads
  where
    within = \case
        AllWithin kept -> kept
        ReadShort kept -> kept
