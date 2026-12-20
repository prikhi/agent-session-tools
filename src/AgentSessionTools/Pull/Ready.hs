{- | @agent-session-tools pr ready@: a draft of the signed-in user's
marked ready for review, and read back after. The listing of the user's
open pull requests is read (one search), the draft decided by
'AgentSessionTools.Pull.Internal.Prechecks.readyPlan', the mutation sent
through 'PullWrites' (which sends nothing under @--dry-run@ and answers
the request), then the pull request read back as open and ready. No
state is kept: nothing of a readiness is compared later. The types are
"AgentSessionTools.Pull.Types", the errors
"AgentSessionTools.Pull.Failure".
-}
module AgentSessionTools.Pull.Ready
    ( ReadyInput (..)
    , readyPull
    ) where

import Control.Monad.Trans.Except (runExceptT)
import Effectful (Eff, (:>))

import AgentSessionTools.GitHub.Effect.PullWrites (PullWrites, markReady)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, listMyOpenPulls)
import AgentSessionTools.GitHub.Types (PullNumber, Readiness (..), Repository)
import AgentSessionTools.GitHub.Write (WriteAnswer (..))
import AgentSessionTools.Pull.Failure (PullError (..))
import AgentSessionTools.Pull.Internal.Prechecks (readyPlan)
import AgentSessionTools.Pull.Internal.Read (orFail, readBackAgainst, written)
import AgentSessionTools.Pull.Internal.ReadBack (Expected (..))
import AgentSessionTools.Pull.Types (PullReadyReport (..), ReadBackField (..), ReadyRefusal)


-- | What @ready@ reads and posts.
data ReadyInput = ReadyInput
    { repository :: Repository
    -- ^ The repository the command's profile names.
    , number :: PullNumber
    -- ^ The pull request's number.
    }
    deriving stock (Eq, Show)


-- | Mark the draft ready: the signed-in user's open pull requests
-- listed, the number found among them as a draft ('ReadyRefusal' when
-- not), the mutation posted on its node id, the pull request read back
-- as open and ready (the mutation's own answer still a draft counts as
-- the readiness differing) and 'Readied'; under @--dry-run@,
-- 'WouldReady' with the request. A 'PullError' when the listing, the
-- write or the read-back failed.
readyPull
    :: (Pulls :> es, PullWrites :> es)
    => ReadyInput -> Eff es (Either PullError (Either ReadyRefusal PullReadyReport))
readyPull input = runExceptT $ do
    listed <- orFail PullRead $ listMyOpenPulls input.repository
    case readyPlan input.number listed of
        Left refusal -> pure $ Left refusal
        Right nodeId ->
            orFail PullWrite (markReady nodeId) >>= \case
                NotSent request -> pure $ Right $ WouldReady request
                Posted answered -> do
                    let known = [ReadBackReadiness | answered == Draft]
                    pull <- readBackAgainst input.repository input.number known expected
                    pure $ Right $ Readied $ written pull
  where
    -- The plan: open and ready; the rest was not planned here, since
    -- ready reads nothing of the pull request before the write.
    expected = Expected {head = Nothing, base = Nothing, title = Nothing, body = Nothing, readiness = Ready}
