{- | The reads the @checks@ commands share, deciding nothing: the head's
rollup with the pull request's facts, the state file (the empty state
when there is none yet) and one run as its latest attempt stands, each
through its effect and lifted into the command's error with the tag the
command gives ('orFail', the lift every other read of the commands goes
through). The commands are "AgentSessionTools.Checks".
-}
module AgentSessionTools.Checks.Internal.Read
    ( readRollup
    , readChecksState
    , readRun
    , orFail
    ) where

import Control.Monad.Trans.Except (ExceptT (..))
import Data.Bifunctor (first)
import Data.Maybe (fromMaybe)
import Effectful (Eff, (:>))

import AgentSessionTools.Checks.State (ChecksState, checksStateCodec, emptyChecksState)
import AgentSessionTools.Files (Files)
import AgentSessionTools.GitHub.Activity (HeadChecks)
import AgentSessionTools.GitHub.Checks (RunId)
import AgentSessionTools.GitHub.Effect.Activity (Activity, getChecks)
import AgentSessionTools.GitHub.Effect.Runs (Runs, getRun)
import AgentSessionTools.GitHub.Failure (ApiFailure)
import AgentSessionTools.GitHub.Runs (WorkflowRun)
import AgentSessionTools.GitHub.Types (PullNumber, Repository)
import AgentSessionTools.State (StateFailure, readState)


-- | The head's rollup with the pull request's facts, through
-- 'getChecks'; its 'ApiFailure' tagged as the command's error.
readRollup :: (Activity :> es) => (ApiFailure -> e) -> Repository -> PullNumber -> ExceptT e (Eff es) HeadChecks
readRollup tag repository number = orFail tag $ getChecks repository number


-- | The state file @checks/\<pr\>.json@ through its codec, the empty
-- state when there is no file yet; its 'StateFailure' tagged as the
-- command's error.
readChecksState :: (Files :> es) => (StateFailure -> e) -> FilePath -> ExceptT e (Eff es) ChecksState
readChecksState tag file = fromMaybe emptyChecksState <$> orFail tag (readState file checksStateCodec)


-- | One run as its latest attempt stands, through 'getRun'; its
-- 'ApiFailure' tagged as the command's error.
readRun :: (Runs :> es) => (ApiFailure -> e) -> Repository -> RunId -> ExceptT e (Eff es) WorkflowRun
readRun tag repository runId = orFail tag $ getRun repository runId


-- | An action answering 'Either', lifted into the command's 'ExceptT'
-- with its failure tagged as the command's error: the command's own
-- reads and writes go through it, so each names the step that failed.
orFail :: (Functor m) => (e -> e') -> m (Either e a) -> ExceptT e' m a
orFail tag action = ExceptT $ first tag <$> action
