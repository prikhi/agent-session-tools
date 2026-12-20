{- | @agent-session-tools pr ready@: a draft pull request of the
logged-in user's, marked ready for review and read back after. The
listing of the user's open pull requests is read (one search), the
draft found among them by
'AgentSessionTools.Pull.Internal.Prechecks.readyPlan', the mutation
sent through 'PullWrites', then the pull request read back as open and
ready. No state file is written: no later run compares a readiness, as
@pr body@ compares a body. The types are "AgentSessionTools.Pull.Types",
the errors "AgentSessionTools.Pull.Failure".
-}
module AgentSessionTools.Pull.Ready
    ( ReadyInput (..)
    , readyPull
    ) where

import Control.Monad.Trans.Except (runExceptT)
import Effectful (Eff, (:>))

import AgentSessionTools.GitHub.Effect.PullWrites (PullWrites, markReady)
import AgentSessionTools.GitHub.Effect.Pulls (Pulls, listMyOpenPulls)
import AgentSessionTools.GitHub.Pull (PullState (..))
import AgentSessionTools.GitHub.Types (PullNumber, Readiness (..), Repository)
import AgentSessionTools.GitHub.Write (WriteAnswer (..))
import AgentSessionTools.Pull.Failure (PullError (..))
import AgentSessionTools.Pull.Internal.Prechecks (readyPlan)
import AgentSessionTools.Pull.Internal.Read (orFail, readBackAgainst, writtenPull)
import AgentSessionTools.Pull.Internal.ReadBack (Expected (..))
import AgentSessionTools.Pull.Types (PullReadyReport (..), ReadyRefusal)


-- | What @ready@ reads and posts.
data ReadyInput = ReadyInput
    { repository :: Repository
    -- ^ The repository the command's profile names.
    , number :: PullNumber
    -- ^ The pull request's number.
    }
    deriving stock (Eq, Show)


-- | Mark the draft ready. The outcomes: the 'ReadyRefusal', nothing
-- written (the inner @Left@); 'MarkedReady' after the mutation and the
-- read-back (the inner @Right@; when the mutation's reply still says
-- draft, the read-back reports the readiness as differing); 'ReadyNotSent'
-- with the request under @--dry-run@; a 'PullError' when the listing,
-- the write or the read-back failed (the outer @Left@).
readyPull
    :: (Pulls :> es, PullWrites :> es)
    => ReadyInput -> Eff es (Either PullError (Either ReadyRefusal PullReadyReport))
readyPull input = runExceptT $ do
    listed <- orFail PullReadFailed $ listMyOpenPulls input.repository
    case readyPlan input.number listed of
        Left refusal -> pure $ Left refusal
        Right nodeId ->
            orFail PullWriteFailed (markReady nodeId) >>= \case
                NotSent request -> pure $ Right ReadyNotSent {request}
                Posted answered -> do
                    pull <- readBackAgainst input.repository input.number $ expected answered
                    pure $ Right $ MarkedReady $ writtenPull pull
  where
    -- What the read-back must show: open and ready, with the readiness
    -- the mutation's own reply reported; the rest was not planned here,
    -- since ready reads nothing of the pull request before the write.
    expected answered =
        Expected
            { state = Open
            , head = Nothing
            , base = Nothing
            , title = Nothing
            , body = Nothing
            , readiness = Ready
            , answered = Just answered
            }
