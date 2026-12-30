{- | The @checks@ commands' stop builders: why @status@, @classify@ and
@rerun@ could not read or write, why @classify@ found no red job of
the name, and why @rerun@ refused, each in the one stop-line form of
"AgentSessionTools.Render.Stop" with its next command (@watch N
--wait@ to wait for a running run, @checks status N@ to list the
checks, @checks classify N JOB@ to classify again, @doctor@ for a
refused token, @rm -f@ on a state file the tool cannot read; none
where the agent's next step is a fix or a finding, or where no command
of the tool's mends it).
-}
module AgentSessionTools.Render.Stop.Checks
    ( checksStatusStop
    , checksClassifyStop
    , checksRerunStop
    , checksRerunRefusalStop
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Checks.Failure
    ( AlreadyRerunData (..)
    , AttemptMovedData (..)
    , ClassifyError (..)
    , RerunError (..)
    , RerunRefusal (..)
    , StatusCommandError (..)
    , checksClassifyNext
    , checksStatusNext
    , forbiddenClass
    )
import AgentSessionTools.Checks.Render (redClassWords)
import AgentSessionTools.Checks.Types (RedClass (..))
import AgentSessionTools.GitHub.Checks (CheckName (..), JobName (..), RunAttempt (..), RunId (..))
import AgentSessionTools.GitHub.Failure
    ( ApiFailure (..)
    , Challenge (..)
    , ChallengeReply (..)
    , challengedWords
    , rejectedWords
    , saidAfter
    )
import AgentSessionTools.GitHub.Types (PullNumber)
import AgentSessionTools.Profile (ProfileName)
import AgentSessionTools.Render.Stop (Stop (..), doctorNext, gitHubStop, stateStop)
import AgentSessionTools.State (StateFailure (..), describeStateProblem)
import AgentSessionTools.Text (showText)
import AgentSessionTools.Watch.Types (watchWaitNext)


-- | The checks could not be read: GitHub is the site, the failure's own
-- line the why; @doctor@ under the command's profile is the next command
-- when GitHub refused the token or the account.
checksStatusStop :: Maybe ProfileName -> StatusCommandError -> Stop
checksStatusStop profile failure =
    gitHubStop "checks status" "the checks could not be read" profile failure.unStatusRead


-- | @classify@ could not read GitHub or its state file, or the job named
-- is not a red job on the rollup. A name on no rollup entry, one that
-- is not red, and a red check no job stands behind (an app's check or a
-- status context, which cannot be classified) each name @checks status
-- N@ as the next command, which lists the checks, as @rerun@'s stops do
-- for the same facts. A state file that does not decode, or is of a
-- version this tool does not read, names @rm -f@ on it as the next
-- command.
checksClassifyStop :: Maybe ProfileName -> PullNumber -> ClassifyError -> Stop
checksClassifyStop profile number = \case
    ClassifyReadFailed failure -> gitHubStop command "GitHub could not be read" profile failure
    ClassifyStateUnusable failure -> stateStop command failure
    ClassifyJobNotOnRollup job -> stop (notOnRollup job) spellIt statusAgain
    ClassifyJobNotRed name ->
        stop
            (jobNamed name <> " is not red")
            "classify reads a red check; this one passed, is pending or skipping"
            statusAgain
    ClassifyNoJobBehind name ->
        stop (noJobBehind name) "an app's check or a status context has no job, steps or log" statusAgain
  where
    command = "checks classify"
    statusAgain = Just $ checksStatusNext profile number
    stop what why next = Stop {command, what, site = "GitHub", why, next}


-- | @rerun@ could not read GitHub, post, or use its state file, or the
-- job named is not on the rollup with a job behind it. A read's failure
-- is in its own words, @doctor@ next for a refused token. A post GitHub
-- refused says the refusal once: the what is @GitHub refused the rerun@,
-- and the why is GitHub's reply and words. A 403's why is the two
-- refusals the job rerun post's page lists ("Re-run a job from a workflow
-- run", the 403 Forbidden row), then GitHub's words marked off by
-- 'saidAfter', with @checks status N@ next. A 401's why is
-- 'challengedWords', the token not accepted, with @doctor@ next. A
-- GraphQL refusal, which the REST post never gets, has 'challengedWords'
-- and @doctor@ next too; the match names it because 'ChallengeReply' has
-- it. A 409 or a 422, typed 'Rejected' (a request GitHub would not take),
-- has GitHub's status and words as its why ('rejectedWords'), with
-- @checks status N@ next. A post that could not be made is in its own
-- words. A post that landed whose record could not be written says both,
-- names the file, and warns that a second rerun of the job would stack on
-- the first. A name the rollup lacks, or one with no job behind it, names
-- @checks status N@ next, which lists the checks. From a 403 saying
-- @Resource not accessible by personal access token@ the line is
-- @agent-session-tools: checks rerun: GitHub refused the rerun (GitHub);
-- a 403, the token lacks the scope, or the run cannot be re-run; GitHub
-- said: Resource not accessible by personal access token.@, then @next:
-- agent-session-tools checks status N@.
checksRerunStop :: Maybe ProfileName -> PullNumber -> RerunError -> Stop
checksRerunStop profile number = \case
    RerunReadFailed failure -> gitHubStop command "GitHub could not be read" profile failure
    RerunPostFailed (Challenged challenge) -> case challenge.how of
        Forbidden ->
            gitHub
                refusedRerun
                ("a 403, the token lacks the scope, or the run cannot be re-run" <> saidAfter challenge.said)
                statusAgain
        Unauthorized -> gitHub refusedRerun (challengedWords challenge) doctorAgain
        GraphQLForbidden -> gitHub refusedRerun (challengedWords challenge) doctorAgain
    RerunPostFailed (Rejected rejected) -> gitHub refusedRerun (rejectedWords rejected) statusAgain
    RerunPostFailed failure -> gitHubStop command "the rerun could not be posted" profile failure
    RerunStateUnusable failure -> stateStop command failure
    RerunRecordUnwritten failure ->
        Stop
            { command
            , what = "the rerun posted, and its record could not be written"
            , site = T.pack failure.path
            , why =
                describeStateProblem failure.problem
                    <> "; the rerun landed on GitHub and is not recorded here, so a second rerun of the job would "
                    <> "stack on it"
            , next = Nothing
            }
    RerunJobNotOnRollup job -> gitHub (notOnRollup job) spellIt statusAgain
    RerunNoJobBehind name ->
        gitHub (noJobBehind name) "an app's check or a status context cannot be rerun" statusAgain
  where
    command = "checks rerun"
    statusAgain = Just $ checksStatusNext profile number
    doctorAgain = Just $ doctorNext profile
    refusedRerun = "GitHub refused the rerun"
    gitHub what why next = Stop {command, what, site = "GitHub", why, next}


-- | @rerun@ refused, the site being where the fact was found. The run
-- still in progress (GitHub): @watch N --wait@ next, which waits for the
-- checks to settle. No classification saved (the state file): @checks
-- classify N JOB@ next.
-- The attempt moved since the classification (the saved classification
-- and GitHub): @classify@ again. A rerun already recorded (the state
-- file): no next command; a second red of the job after its rerun is a
-- finding to file in the repository's tracker, not a rerun. The class
-- forbidding one (the saved classification), the class in the report's
-- own words: no next command for the change's own failure (the agent
-- fixes the failing step), @classify@ again for a red base or an
-- undecided class.
checksRerunRefusalStop :: Maybe ProfileName -> PullNumber -> JobName -> RerunRefusal -> Stop
checksRerunRefusalStop profile number job = \case
    RunStillInProgress runId ->
        stop
            ("run " <> showText runId.unRunId <> " is still in progress")
            "GitHub"
            "a rerun is posted once the run has completed"
            (Just $ watchWaitNext profile number)
    NotClassified _ ->
        stop
            ("no classification saved for " <> jobWords)
            "the state file"
            "a red job is classified before any rerun"
            classifyAgain
    AttemptMoved moved ->
        stop
            ("the run's attempt moved since " <> jobWords <> " was classified")
            "the saved classification and GitHub"
            ( "classified at attempt "
                <> showText moved.classifiedAttempt.unRunAttempt
                <> ", now at "
                <> showText moved.currentAttempt.unRunAttempt
                <> "; the evidence is of an older attempt"
            )
            classifyAgain
    AlreadyRerun already ->
        stop
            ("a rerun is already recorded for " <> jobWords <> " of run " <> showText already.runId.unRunId)
            "the state file"
            ( "one rerun per run and job name; a second red of the job after its rerun is a finding to file in "
                <> "the repository's tracker, not a rerun"
            )
            Nothing
    ClassForbids forbidden -> case forbiddenClass forbidden of
        Ours -> classStop Ours "the change's own build or tests failed; fix the failing step" Nothing
        BaseRed -> classStop BaseRed "the base branch is red on the same job; wait for the base" classifyAgain
        other ->
            classStop other "the evidence lacked what the rule needs; classify again once the job has it" classifyAgain
  where
    jobWords = "job " <> job.unJobName
    classStop redClass =
        stop ("the class of " <> jobWords <> " is " <> redClassWords redClass) "the saved classification"
    classifyAgain = Just $ checksClassifyNext profile number job
    stop what site why next = Stop {command = "checks rerun", what, site, why, next}


-- | The job named is on no entry of the head's rollup.
notOnRollup :: JobName -> Text
notOnRollup job = "the job named " <> job.unJobName <> " is on no entry of the head's rollup"


-- | The why of a name the rollup lacks: an instruction to spell it as
-- @checks status@ lists it.
spellIt :: Text
spellIt = "spell the job's name as checks status lists it"


-- | The job named has no workflow job behind it.
noJobBehind :: CheckName -> Text
noJobBehind name = jobNamed name <> " has no workflow job behind it"


-- | The typed argument as the stop lines name it, whatever newtype the
-- refusal carries it in.
jobNamed :: CheckName -> Text
jobNamed name = "the job named " <> name.unCheckName
