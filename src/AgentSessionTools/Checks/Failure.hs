{- | Why a @checks@ command stops: why @status@, @classify@ and @rerun@
could not read or write ('StatusCommandError', 'ClassifyError',
'RerunError'), why @rerun@ refuses before its post ('RerunRefusal'), each
with the exit function beside it; and the next commands a stop line or a
report names, whole (@checks status N@ and @checks classify N JOB@ under
the profile the run named, the job quoted so a matrix name runs as is).
The types the sums carry are "AgentSessionTools.Checks.Types" and
"AgentSessionTools.GitHub.Checks".
-}
module AgentSessionTools.Checks.Failure
    ( -- * Errors
      StatusCommandError (..)
    , statusCommandErrorExit
    , ClassifyError (..)
    , classifyErrorExit
    , RerunError (..)
    , rerunErrorExit

      -- * Refusals
    , RerunRefusal (..)
    , AttemptMovedData (..)
    , AlreadyRerunData (..)
    , ForbiddenClass (..)
    , rerunRefusalExit

      -- * Next commands
    , checksStatusNext
    , checksClassifyNext
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Checks.Types (MissingEvidence)
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Checks (CheckName, JobName (..), RunAttempt, RunId)
import AgentSessionTools.GitHub.Failure (ApiFailure, apiFailureExit)
import AgentSessionTools.GitHub.Types (NextCommand (..), PullNumber (..))
import AgentSessionTools.Profile (ProfileName (..))
import AgentSessionTools.State (StateFailure)
import AgentSessionTools.Text (quoted, showText)


-- | Why @checks status@ failed: the checks read failed, with the read's
-- failure.
newtype StatusCommandError = StatusRead {unStatusRead :: ApiFailure}
    deriving stock (Eq, Show)


-- | The exit the read's failure stands for, through 'apiFailureExit':
-- 'UsageError' or 'Unreachable'.
statusCommandErrorExit :: StatusCommandError -> Exit
statusCommandErrorExit failure = apiFailureExit failure.unStatusRead


-- | Why @checks classify@ failed.
data ClassifyError
    = -- | A read of GitHub failed: the rollup, a job, its log, a run or a
      -- listing.
      ClassifyRead ApiFailure
    | -- | The state file could not be read or written.
      ClassifyStateUnusable StateFailure
    | -- | The job named is not on the head's rollup.
      JobNotOnRollup JobName
    | -- | The job named is on the rollup, and no entry of its name is
      -- red.
      JobNotRed CheckName
    | -- | The job named is red, and no workflow job stands behind any
      -- entry of its name (an app's check run, a status context).
      NoJobBehind CheckName
    deriving stock (Eq, Show)


-- | A GitHub read's failure through 'apiFailureExit'; a state file the
-- tool could not use is unreachable; a job the call named wrongly is
-- the call's to fix.
classifyErrorExit :: ClassifyError -> Exit
classifyErrorExit = \case
    ClassifyRead failure -> apiFailureExit failure
    ClassifyStateUnusable _ -> Unreachable
    JobNotOnRollup _ -> UsageError
    JobNotRed _ -> UsageError
    NoJobBehind _ -> UsageError


-- | Why @checks rerun@ failed.
data RerunError
    = -- | A read of GitHub failed: the rollup, the run, or a poll of it.
      RerunRead ApiFailure
    | -- | The post failed; nothing is recorded.
      RerunWrite ApiFailure
    | -- | The state file could not be read or written.
      RerunStateUnusable StateFailure
    | -- | The job named is not on the head's rollup.
      RerunJobNotOnRollup JobName
    | -- | The job named is on the rollup, and no workflow job stands
      -- behind any entry of its name.
      RerunNoJobBehind CheckName
    deriving stock (Eq, Show)


-- | A GitHub read's or write's failure through 'apiFailureExit'; a state
-- file the tool could not use is unreachable; a job the call named
-- wrongly is the call's to fix.
rerunErrorExit :: RerunError -> Exit
rerunErrorExit = \case
    RerunRead failure -> apiFailureExit failure
    RerunWrite failure -> apiFailureExit failure
    RerunStateUnusable _ -> Unreachable
    RerunJobNotOnRollup _ -> UsageError
    RerunNoJobBehind _ -> UsageError


-- | Why @checks rerun@ refused before its post, decided in this order.
data RerunRefusal
    = -- | The job's run is still in progress: which.
      RunStillInProgress RunId
    | -- | No classification is saved for the run and the job name: the
      -- job is classified before any rerun.
      NotClassified JobName
    | -- | The run's attempt moved since the job was classified: the
      -- attempts compared.
      AttemptMoved AttemptMovedData
    | -- | A rerun is already recorded for the run and the job name: one
      -- rerun per run and job.
      AlreadyRerun AlreadyRerunData
    | -- | The class forbids a rerun: which.
      ClassForbids ForbiddenClass
    deriving stock (Eq, Show)


-- | The attempts @rerun@ compared.
data AttemptMovedData = AttemptMovedData
    { classified :: RunAttempt
    -- ^ The attempt the job was classified in.
    , current :: RunAttempt
    -- ^ The run's attempt now.
    }
    deriving stock (Eq, Show)


-- | The rerun already made.
data AlreadyRerunData = AlreadyRerunData
    { runId :: RunId
    -- ^ The run.
    , jobName :: JobName
    -- ^ The job's name.
    }
    deriving stock (Eq, Show)


-- | A class no rerun may follow.
data ForbiddenClass
    = -- | The change's own build or tests failed: the failing step is
      -- fixed, not rerun.
      ForbidsOurs
    | -- | The base branch is red on the same job: the base is waited for.
      ForbidsBaseRed
    | -- | The evidence lacked what the rule needs: what; the job is
      -- classified again once it has it.
      ForbidsUndecided MissingEvidence
    deriving stock (Eq, Show)


-- | A rerun refused is refused.
rerunRefusalExit :: RerunRefusal -> Exit
rerunRefusalExit _ = Refused


-- | Read the head's checks again: @agent-session-tools checks status N@,
-- under the profile when one was named. The stop lines of a run still
-- in progress and a status still pending name it; the design names
-- @watch N --wait@ there, which replaces this once that command lands.
checksStatusNext :: Maybe ProfileName -> PullNumber -> NextCommand
checksStatusNext profile number = checksCommandNext profile ["status", showText number.unPullNumber]


-- | Classify the job: @agent-session-tools checks classify N JOB@, under
-- the profile when one was named, the job's name in single quotes so a
-- matrix name with spaces and parentheses runs as is.
checksClassifyNext :: Maybe ProfileName -> PullNumber -> JobName -> NextCommand
checksClassifyNext profile number job =
    checksCommandNext profile ["classify", showText number.unPullNumber, quoted job.unJobName]


-- | A checks command as the agent runs it: the tool, @--profile NAME@
-- when the run named one (the state dir is the profile's, so the next
-- command must name the same one; the name in single quotes through
-- 'quoted', so a name with a space runs as is), @checks@ and the words.
-- From the profile @example@ and the words @status 7@ it is
-- @agent-session-tools --profile 'example' checks status 7@.
checksCommandNext :: Maybe ProfileName -> [Text] -> NextCommand
checksCommandNext profile words' =
    NextCommand $
        T.unwords $
            ["agent-session-tools"]
                <> maybe [] (\named -> ["--profile", quoted named.unProfileName]) profile
                <> ["checks"]
                <> words'
