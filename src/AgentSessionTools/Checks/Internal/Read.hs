{- | The reads the @checks@ commands share, deciding nothing: the head's
rollup with the pull request's facts ('readRollup'), the state file, the
empty state when there is none yet ('readChecksState'), and one run as
its latest attempt stands ('readRun'), each through its effect, its
failure wrapped in the error constructor the command gives; and that
lift itself ('orFail': an action answering 'Either', lifted into the
command's 'ExceptT').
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


-- | The head's rollup with the pull request's facts (the head sha, the
-- base branch and the mergeable state: 'HeadChecks'), through
-- 'getChecks'; its 'ApiFailure' wrapped in the command's error
-- constructor.
readRollup :: (Activity :> es) => (ApiFailure -> e) -> Repository -> PullNumber -> ExceptT e (Eff es) HeadChecks
readRollup wrap repository number = orFail wrap $ getChecks repository number


-- | The state file @checks/\<pr\>.json@ through its codec, the empty
-- state when there is no file yet; its 'StateFailure' wrapped in the
-- command's error constructor.
readChecksState :: (Files :> es) => (StateFailure -> e) -> FilePath -> ExceptT e (Eff es) ChecksState
readChecksState wrap file = fromMaybe emptyChecksState <$> orFail wrap (readState file checksStateCodec)


-- | One run as its latest attempt stands, through 'getRun'; its
-- 'ApiFailure' wrapped in the command's error constructor.
readRun :: (Runs :> es) => (ApiFailure -> e) -> Repository -> RunId -> ExceptT e (Eff es) WorkflowRun
readRun wrap repository runId = orFail wrap $ getRun repository runId


-- | An action answering 'Either', lifted into the command's 'ExceptT'
-- with its failure wrapped in the command's error constructor: the
-- command's own reads and writes go through it, so each names the step
-- that failed.
orFail :: (Functor m) => (e -> e') -> m (Either e a) -> ExceptT e' m a
orFail wrap action = ExceptT $ first wrap <$> action
