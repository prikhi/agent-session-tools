{- | The @checks@ commands' stop builders: why @status@, @classify@ and
@rerun@ could not read or write, and why @rerun@ refused, each in the one
stop-line form of "AgentSessionTools.Render.Stop" with its next command
(@checks status N@ to read again, @checks classify N JOB@ to classify
again, @doctor@ for a refused token, @rm -f@ on a state file the tool
cannot read, none where the agent's next step is a fix or a finding).
"AgentSessionTools.Render" re-exports them.
-}
module AgentSessionTools.Render.Stop.Checks
    ( checksStatusStop
    , classifyStop
    , rerunStop
    , rerunRefusalStop
    ) where

import Data.Text (Text)

import AgentSessionTools.Checks.Failure
    ( AlreadyRerunData (..)
    , AttemptMovedData (..)
    , ClassifyError (..)
    , ForbiddenClass (..)
    , RerunError (..)
    , RerunRefusal (..)
    , StatusCommandError (..)
    , checksClassifyNext
    , checksStatusNext
    )
import AgentSessionTools.GitHub.Checks (CheckName (..), JobName (..), RunAttempt (..), RunId (..))
import AgentSessionTools.GitHub.Types (NextCommand, PullNumber)
import AgentSessionTools.Profile (ProfileName)
import AgentSessionTools.Render.Stop (Stop (..), apiReadStop, stateStop)
import AgentSessionTools.Text (showText)


-- | The checks could not be read: GitHub is the site, the failure's own
-- line the why; @doctor@ under the run's profile is the next command
-- when GitHub refused the token or the account.
checksStatusStop :: Maybe ProfileName -> StatusCommandError -> Stop
checksStatusStop profile failure =
    apiReadStop "checks status" "the checks could not be read" profile failure.unStatusRead


-- | @classify@ could not read GitHub or its state file, or the job named
-- is not a red job on the rollup: a name on no rollup entry, or one that
-- is not red, names @checks status N@ as the next command, which lists
-- the checks; a red check no job stands behind has no next command (an
-- app's check or a status context cannot be classified). A state file
-- that does not decode, or is of a version this tool does not read,
-- names @rm -f@ on it as the next command.
classifyStop :: Maybe ProfileName -> PullNumber -> ClassifyError -> Stop
classifyStop profile number = \case
    ClassifyRead failure -> apiReadStop command "GitHub could not be read" profile failure
    ClassifyStateUnusable failure -> stateStop command failure
    JobNotOnRollup job -> stop (notOnRollup job) "the job's name is as the rollup shows it" statusAgain
    JobNotRed name ->
        stop
            ("check " <> name.unCheckName <> " is not red")
            "classify reads a red check; this one passed, is pending or skipping"
            statusAgain
    NoJobBehind name -> stop (noJobBehind name) "an app's check or a status context has no job, steps or log" Nothing
  where
    command = "checks classify"
    statusAgain = Just $ checksStatusNext profile number
    stop what why next = Stop {command, what, site = "GitHub", why, next}


-- | @rerun@ could not read GitHub, post, or use its state file, or the
-- job named is not on the rollup with a job behind it: a read's or
-- write's failure in its own words, @doctor@ next for a refused token; a
-- name the rollup lacks, or one with no job behind it, in the line's
-- words and with no next command.
rerunStop :: Maybe ProfileName -> RerunError -> Stop
rerunStop profile = \case
    RerunRead failure -> apiReadStop command "GitHub could not be read" profile failure
    RerunWrite failure -> apiReadStop command "the rerun could not be posted" profile failure
    RerunStateUnusable failure -> stateStop command failure
    RerunJobNotOnRollup job -> stop (notOnRollup job) "the job's name is as the rollup shows it"
    RerunNoJobBehind name -> stop (noJobBehind name) "an app's check or a status context cannot be rerun"
  where
    command = "checks rerun"
    stop what why = Stop {command, what, site = "GitHub", why, next = Nothing}


-- | @rerun@ refused: the run still in progress, with @checks status N@
-- as the next command (read again); no classification saved, with
-- @checks classify N JOB@; the attempt moved since the classification,
-- with @classify@ again; a rerun already recorded, with no next command
-- (a second stop is a CI-configuration finding for the owner); the
-- class forbidding one, with no next command for the change's own red
-- (the failing step is fixed) and @classify@ again for a red base or an
-- undecided class.
rerunRefusalStop :: Maybe ProfileName -> PullNumber -> JobName -> RerunRefusal -> Stop
rerunRefusalStop profile number job = \case
    RunStillInProgress runId ->
        stop ("run " <> showText runId.unRunId <> " is still in progress") "the attempt is read once it has completed" $
            Just $
                checksStatusNext profile number
    NotClassified _ ->
        stop ("no classification saved for " <> jobWords) "a red job is classified before any rerun" classifyAgain
    AttemptMoved moved ->
        stop
            ("the run's attempt moved since " <> jobWords <> " was classified")
            ( "classified at attempt "
                <> showText moved.classified.unRunAttempt
                <> ", now at "
                <> showText moved.current.unRunAttempt
                <> "; the evidence is of an older attempt"
            )
            classifyAgain
    AlreadyRerun already ->
        stop
            ("a rerun is already recorded for " <> jobWords <> " of run " <> showText already.runId.unRunId)
            "one rerun per run and job name; a second stop is a CI-configuration finding for the owner"
            Nothing
    ClassForbids forbidden -> case forbidden of
        ForbidsOurs -> stop (classIs "Ours") "the change's own build or tests failed; fix the failing step" Nothing
        ForbidsBaseRed ->
            stop (classIs "BaseRed") "the base branch is red on the same job; wait for the base" classifyAgain
        ForbidsUndecided _ ->
            stop (classIs "Undecided") "the evidence lacked what the rule needs; classify again" classifyAgain
  where
    jobWords = "job " <> job.unJobName
    classIs name = "the class of " <> jobWords <> " is " <> name
    classifyAgain = Just $ checksClassifyNext profile number job
    stop what why next = Stop {command = "checks rerun", what, site = "the saved classification", why, next}


-- | No check of the name on the head's rollup.
notOnRollup :: JobName -> Text
notOnRollup job = "no check named " <> job.unJobName <> " on the head's rollup"


-- | No workflow job behind the check.
noJobBehind :: CheckName -> Text
noJobBehind name = "no workflow job behind check " <> name.unCheckName


-- | The next command a refusal names, when one does; spelled once for
-- the type's sake.
_nextOf :: Stop -> Maybe NextCommand
_nextOf = (.next)
