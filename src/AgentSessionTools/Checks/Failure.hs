{- | Why a @checks@ command stops: why @status@, @classify@ and @rerun@
could not read or write ('StatusCommandError', 'ClassifyError',
'RerunError'), why @rerun@ refuses before its post ('RerunRefusal') and
why a class forbids one ('ForbiddenClass', 'forbiddenOf'), each with the
exit function beside it; and the next commands a stop line or a report
names, whole (@checks status N@, @checks classify N@ and @checks classify
N JOB@ under the profile the command named, the job quoted so a matrix
name runs as is). The types the sums carry are
"AgentSessionTools.Checks.Types" and "AgentSessionTools.GitHub.Checks".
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
    , forbiddenOf
    , forbiddenClass
    , rerunRefusalExit

      -- * Next commands
    , checksStatusNext
    , checksClassifyRequiredNext
    , checksClassifyNext
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Checks.Types (MissingEvidence, RedClass (..))
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Checks (CheckName, JobName (..), RunAttempt, RunId)
import AgentSessionTools.GitHub.Failure (ApiFailure (..), apiFailureExit)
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


-- | Why @checks classify@ failed; each constructor names the step that
-- failed and why. A job named wrongly carries the name as typed
-- ('JobName') when no rollup entry matched it, else the matched entry's
-- name ('CheckName'): a workflow job and its check run share one name,
-- the same text ('AgentSessionTools.GitHub.Checks.checkNameOf' and
-- 'AgentSessionTools.GitHub.Checks.jobNameOf'), so the two newtypes
-- spell one thing, and the name an agent types for @JOB@ is matched on
-- the rollup as it stands.
data ClassifyError
    = -- | A read of GitHub failed: the rollup, a job, its log, a run or a
      -- listing.
      ClassifyReadFailed ApiFailure
    | -- | The state file could not be read or written.
      ClassifyStateUnusable StateFailure
    | -- | The job named is not on the head's rollup: the name as typed.
      ClassifyJobNotOnRollup JobName
    | -- | The job named is on the rollup, and no entry of its name is
      -- red: the entry's name.
      ClassifyJobNotRed CheckName
    | -- | The job named is red, and no workflow job stands behind any
      -- entry of its name (an app's check run, a status context): the
      -- entry's name.
      ClassifyNoJobBehind CheckName
    deriving stock (Eq, Show)


-- | A GitHub read's failure through 'apiFailureExit'; a state file the
-- tool could not use is unreachable; a job the call named wrongly is
-- the call's to fix.
classifyErrorExit :: ClassifyError -> Exit
classifyErrorExit = \case
    ClassifyReadFailed failure -> apiFailureExit failure
    ClassifyStateUnusable _ -> Unreachable
    ClassifyJobNotOnRollup _ -> UsageError
    ClassifyJobNotRed _ -> UsageError
    ClassifyNoJobBehind _ -> UsageError


-- | Why @checks rerun@ failed; each constructor names the step that
-- failed and why. A job named wrongly carries the name as typed or the
-- matched entry's, as 'ClassifyError' says.
data RerunError
    = -- | A read of GitHub failed: the rollup, the run, or a poll of it
      -- after the post (the rerun is recorded by then).
      RerunReadFailed ApiFailure
    | -- | The post failed, or GitHub refused it; nothing is recorded.
      RerunPostFailed ApiFailure
    | -- | The state file could not be read before the post.
      RerunStateUnusable StateFailure
    | -- | The post landed and the record of it could not be written: the
      -- rerun is on GitHub and not in the state file, so the one-rerun
      -- guard does not know it.
      RerunRecordUnwritten StateFailure
    | -- | The job named is not on the head's rollup: the name as typed.
      RerunJobNotOnRollup JobName
    | -- | The job named is on the rollup, and no workflow job stands
      -- behind any entry of its name: the entry's name.
      RerunNoJobBehind CheckName
    deriving stock (Eq, Show)


-- | A GitHub read's failure through 'apiFailureExit'. A post GitHub
-- itself refused is 'Refused', as a pre-check's refusal is, since nothing
-- was written: any 'Challenged' reply (a 401, the token not accepted; a
-- 403, the token's scope or a run that cannot be re-run; a GraphQL
-- refusal, which the REST post never gets), or a 409 or a 422,
-- 'Rejected' (a request GitHub would not take, with what it said, which
-- 'apiFailureExit' answers 'Refused' already). A post that could not be
-- made goes through 'apiFailureExit'. A state file the tool could not read is
-- unreachable; a record the tool could not write after a landed post is
-- 'ReadBackDiffers', since the write landed and the record the plan
-- expected did not. A job the call named wrongly is the call's to fix.
rerunErrorExit :: RerunError -> Exit
rerunErrorExit = \case
    RerunReadFailed failure -> apiFailureExit failure
    RerunPostFailed (Challenged _) -> Refused
    RerunPostFailed failure -> apiFailureExit failure
    RerunStateUnusable _ -> Unreachable
    RerunRecordUnwritten _ -> ReadBackDiffers
    RerunJobNotOnRollup _ -> UsageError
    RerunNoJobBehind _ -> UsageError


-- | Why @checks rerun@ refused before its post; the constructors are
-- listed in the order 'AgentSessionTools.Checks.Internal.Rerun.rerunDecision'
-- tries them.
data RerunRefusal
    = -- | The job's run is still in progress: the run.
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
    | -- | The class forbids a rerun: the class.
      ClassForbids ForbiddenClass
    deriving stock (Eq, Show)


-- | The attempts @rerun@ compared.
data AttemptMovedData = AttemptMovedData
    { classifiedAttempt :: RunAttempt
    -- ^ The attempt the job was classified in.
    , currentAttempt :: RunAttempt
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


-- | Why a class forbids a rerun: each constructor mirrors the 'RedClass'
-- it stands for; 'forbiddenOf' and 'forbiddenClass' are the two
-- directions.
data ForbiddenClass
    = -- | The change's own build or tests failed: the agent fixes the
      -- failing step, no rerun.
      ForbidsOurs
    | -- | The base branch is red on the same job: the base is waited for.
      ForbidsBaseRed
    | -- | The evidence lacked what the rule needs: the evidence lacked;
      -- the job is classified again once it has it.
      ForbidsUndecided MissingEvidence
    deriving stock (Eq, Show)


-- | Why a class forbids a rerun, if it does: the change's own failure
-- wants a fix; a red base, waiting; an undecided class, another
-- classify; a stopped, runner-failed, setup or flaky job may be rerun.
forbiddenOf :: RedClass -> Maybe ForbiddenClass
forbiddenOf = \case
    Ours -> Just ForbidsOurs
    BaseRed -> Just ForbidsBaseRed
    Undecided missing -> Just $ ForbidsUndecided missing
    Stopped -> Nothing
    RunnerFailed -> Nothing
    Setup -> Nothing
    Flaky -> Nothing


-- | The class a forbidding stands for, so a stop line names it in the
-- report's own words. From @ForbidsUndecided NoLog@ it is
-- @Undecided NoLog@.
forbiddenClass :: ForbiddenClass -> RedClass
forbiddenClass = \case
    ForbidsOurs -> Ours
    ForbidsBaseRed -> BaseRed
    ForbidsUndecided missing -> Undecided missing


-- | Every refusal exits 'Refused'.
rerunRefusalExit :: RerunRefusal -> Exit
rerunRefusalExit _ = Refused


-- | Read the head's checks again: @agent-session-tools checks status N@,
-- under the profile when one was named.
checksStatusNext :: Maybe ProfileName -> PullNumber -> NextCommand
checksStatusNext profile number = checksCommandNext profile ["status", showText number.unPullNumber]


-- | Classify every red required job: @agent-session-tools checks
-- classify N@, under the profile when one was named.
checksClassifyRequiredNext :: Maybe ProfileName -> PullNumber -> NextCommand
checksClassifyRequiredNext profile number = checksCommandNext profile ["classify", showText number.unPullNumber]


-- | Classify the job: @agent-session-tools checks classify N JOB@, under
-- the profile when one was named, the job's name in single quotes so a
-- matrix name with spaces and parentheses runs as is.
checksClassifyNext :: Maybe ProfileName -> PullNumber -> JobName -> NextCommand
checksClassifyNext profile number job =
    checksCommandNext profile ["classify", showText number.unPullNumber, quoted job.unJobName]


-- | A checks command as the agent runs it: the tool, @--profile NAME@
-- when the command named one (the state dir is the profile's, so the
-- next command must name the same one; the name in single quotes
-- through 'quoted', so a name with a space runs as is), @checks@ and the
-- words. From the profile @example@ and the words @status 7@ it is
-- @agent-session-tools --profile 'example' checks status 7@.
checksCommandNext :: Maybe ProfileName -> [Text] -> NextCommand
checksCommandNext profile parts =
    NextCommand $
        T.unwords $
            ["agent-session-tools"]
                <> maybe [] (\named -> ["--profile", quoted named.unProfileName]) profile
                <> ["checks"]
                <> parts
