{- | The @checks@ group's specs: @status@, @classify@ and @rerun@, each
with its help, its exit list and its request count. The suite ties each
exit list to the report's exit function and to the exits the report
produces, each request count to the fakes' call count, and the help's
state file to the path rule. The two choices here: @N@ goes through the
shared pull number argument, and @JOB@ is the job's name as @checks
status@ lists it, read as the raw text (not empty; quoted for the shell
as the tool's own next lines print it).
-}
module AgentSessionTools.Cli.Checks
    ( checks
    , checksStatusRequests
    , classifyRequests
    , rerunRequests
    , rerunRequestsAtMost
    , checksStateFileHelp
    , checksStatusExitHelp
    , classifyExitHelp
    , rerunExitHelp
    ) where

import System.Console.CmdArgs.Explicit (Arg (..))

import AgentSessionTools.Checks.Types
    ( CheckScope (..)
    , WriteMode (..)
    , logTailLength
    , rerunPollBound
    , rerunPollSeconds
    )
import AgentSessionTools.Cli.Internal.PullNumber (numberArgument, numberOf)
import AgentSessionTools.Cli.Internal.Spec (Node, Spec (..), group, leaf, nonEmptyText, switch)
import AgentSessionTools.Cli.Types (ChecksStatusOptions (..), ClassifyOptions (..), Command (..), RerunOptions (..))
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Checks (JobName (..))
import AgentSessionTools.GitHub.Effect.Activity (getChecksRequests)
import AgentSessionTools.GitHub.Effect.RunWrites (rerunJobRequests)
import AgentSessionTools.GitHub.Effect.Runs (getRunRequests)
import AgentSessionTools.GitHub.Types (PullNumber, Seconds (..))


-- | @checks@: the three commands.
checks :: Node
checks =
    group
        "checks"
        ( "The checks on a pull request's head: the required ones by default, a red check classified from its "
            <> "evidence before any rerun, and one rerun per workflow run and job name, guarded on the run's "
            <> "attempt (the number a rerun raises). Typical use: checks status N after a push and before a "
            <> "merge; checks classify N before any rerun or fix on a red job; checks rerun N JOB once, after "
            <> "classify. One command's flags: checks COMMAND --help."
        )
        "give a command (status, classify, rerun)"
        [status, classify, rerun]


-- | A @status@ line so far.
data StatusLine = StatusLine
    { number :: Maybe PullNumber
    -- ^ @N@, once read.
    , scope :: CheckScope
    -- ^ The required checks, or every check once @--all@ is read.
    }


-- | A @classify@ line so far.
data ClassifyLine = ClassifyLine
    { number :: Maybe PullNumber
    -- ^ @N@, once read.
    , job :: Maybe JobName
    -- ^ @JOB@, once read.
    }


-- | A @rerun@ line so far.
data RerunLine = RerunLine
    { number :: Maybe PullNumber
    -- ^ @N@, once read.
    , job :: Maybe JobName
    -- ^ @JOB@, once read.
    , mode :: WriteMode
    -- ^ Post, or post nothing once @--dry-run@ is read.
    }


-- | @checks status N [--all]@.
status :: Node
status =
    leaf
        Spec
            { name = "status"
            , help =
                "Run it after a push and before a merge on pull request N. Print the head's required checks by "
                    <> "default: a verdict first (FAIL when a required check is red or the head conflicts with "
                    <> "its base, WARN while a required check is pending or none is registered yet, else OK), "
                    <> "then one line per required check: its bucket (pass, fail, cancel, pending, skipping), "
                    <> "its name and its details page; a cancelled check is red, and a skipping required check "
                    <> "counts as passing (the OK line reads 'pass or skip'). The next command follows on its "
                    <> "own line: checks classify N after a red required check, git merge of the base for a "
                    <> "conflicting head, checks status N again for a pending head or one with no check yet. "
                    <> "--all adds the optional checks under their own heading, each red one with a job behind "
                    <> "it followed by the classify command that names it. One request reads 100 checks; each "
                    <> "further 100 adds one."
            , exits = checksStatusExitHelp
            , requests = checksStatusRequests
            , stateFiles = "none"
            , start = StatusLine {number = Nothing, scope = RequiredOnly}
            , flags =
                [ switch ["all"] "Print the optional checks too, after the required ones" $ \on line ->
                    StatusLine {number = line.number, scope = if on then EveryCheck else RequiredOnly}
                ]
            , arguments = ([numberArgument statusNumbered], Nothing)
            , finish = \_ line ->
                (\number -> ChecksStatus ChecksStatusOptions {number, scope = line.scope}) <$> numberOf line.number
            }


-- | @checks classify N [JOB]@.
classify :: Node
classify =
    leaf
        Spec
            { name = "classify"
            , help =
                "Run it before any rerun or fix on a red check of pull request N. For each red required job, "
                    <> "or for JOB alone (red whether required or not; JOB is the job's name as checks status "
                    <> "lists it, in single quotes for the shell, as the tool's next: lines print it), read the "
                    <> "job, its log, this workflow run's jobs and the newest completed runs of the workflow on "
                    <> "the base branch, as many as the profile's [checks] recent-runs (a key the profile must "
                    <> "set), and print a heading with its name, its class, its runner and the run's attempt, "
                    <> "then the evidence: the failing step and its exit code, the base's buckets newest first "
                    <> "(a skipping base run decides nothing), whether another job of the same matrix passed the "
                    <> "step, and the log's last "
                    <> show logTailLength
                    <> " lines up to its last ##[error] line; a red check with no job behind it prints as "
                    <> "'no job behind: <name>' (an app's check or a status context: nothing to rerun; its "
                    <> "details page is the place to look). The classes, tried in this order with the first "
                    <> "that fits winning: Stopped (cancelled, timed out, failed at startup or stale, which is "
                    <> "GitHub's conclusion for a superseded check run), RunnerFailed (no step concluded), Setup "
                    <> "(the failing step matches the profile's [checks] setup-steps), BaseRed (the base is red "
                    <> "on the same job), Flaky (another job of the same matrix passed the step), Ours (the "
                    <> "change's own failure), or Undecided where the evidence runs out before a clause can "
                    <> "decide, with what it lacked; a rerun is allowed for Stopped, RunnerFailed, Setup and "
                    <> "Flaky. The evidence is saved per run id and job name, in the state file, under the state "
                    <> "dir that doctor prints, for rerun. The request count per run below is the floor, a head "
                    <> "with no red job; each red job adds 2 (its job and its log) and each distinct run adds 3 "
                    <> "plus recent-runs (the run, its jobs, the base's runs and each of their job lists)."
            , exits = classifyExitHelp
            , requests = classifyRequests
            , stateFiles = checksStateFileHelp
            , start = ClassifyLine {number = Nothing, job = Nothing}
            , flags = []
            , arguments =
                (
                    [ numberArgument $ \number line -> ClassifyLine {number = Just number, job = line.job}
                    , jobArgument "[JOB]" $ \job line -> ClassifyLine {number = line.number, job = Just job}
                    ]
                , Nothing
                )
            , finish = \_ line ->
                (\number -> ChecksClassify ClassifyOptions {number, job = line.job}) <$> numberOf line.number
            }


-- | @checks rerun N JOB [--dry-run]@.
rerun :: Node
rerun =
    leaf
        Spec
            { name = "rerun"
            , help =
                "Run it once, after classify, to rerun the red job JOB of pull request N with the jobs that "
                    <> "depend on it; another red job of the run is its own call (JOB is the job's name as "
                    <> "checks status lists it, in single quotes for the shell, as the tool's next: lines print "
                    <> "it). Refuse while the job's run is in progress, when no classification is saved for the "
                    <> "job, when the run's attempt moved since it was classified, when a rerun is already "
                    <> "recorded for the run and job, or when the class forbids one (Ours, BaseRed, Undecided); "
                    <> "else post the rerun, record it, and poll the run's attempt every "
                    <> show rerunPollSeconds.unSeconds
                    <> " s for up to "
                    <> show rerunPollBound.unSeconds
                    <> " s: exit 0 once it moved, 5 when it had not. --dry-run runs every pre-check, posts "
                    <> "nothing and records nothing; the report names the request it would have posted (the "
                    <> "text form on a line after the verdict, the JSON form in its request field). The request "
                    <> "count per run below is the head's checks, the run, the post and the first poll; each "
                    <> "further poll adds one, at most "
                    <> show rerunRequestsAtMost
                    <> " in all."
            , exits = rerunExitHelp
            , requests = rerunRequests
            , stateFiles = checksStateFileHelp
            , start = RerunLine {number = Nothing, job = Nothing, mode = Post}
            , flags =
                [ switch ["dry-run"] "Run the pre-checks and report the request instead of posting it" $ \on line ->
                    RerunLine {number = line.number, job = line.job, mode = if on then DryRun else Post}
                ]
            , arguments =
                (
                    [ numberArgument rerunNumbered
                    , jobArgument "JOB" $ \job line ->
                        RerunLine {number = line.number, job = Just job, mode = line.mode}
                    ]
                , Nothing
                )
            , finish = \_ line -> do
                number <- numberOf line.number
                job <- maybe (Left "give JOB, the job's name as checks status lists it") Right line.job
                Right $ ChecksRerun RerunOptions {number, job, mode = line.mode}
            }


-- | The state file @classify@ and @rerun@ keep, as the help names it;
-- the suite ties it to the path rule
-- 'AgentSessionTools.Checks.State.checksStateFile'.
checksStateFileHelp :: String
checksStateFileHelp = "checks/<pr>.json"


-- | A status line with @N@ read.
statusNumbered :: PullNumber -> StatusLine -> StatusLine
statusNumbered number line = StatusLine {number = Just number, scope = line.scope}


-- | A rerun line with @N@ read.
rerunNumbered :: PullNumber -> RerunLine -> RerunLine
rerunNumbered number line = RerunLine {number = Just number, job = line.job, mode = line.mode}


-- | The requests one @status@ run makes: 'getChecksRequests', one while
-- the rollup fits a page of 100.
checksStatusRequests :: Int
checksStatusRequests = getChecksRequests


-- | The requests one @classify@ run makes on a head with no red job:
-- the rollup alone. A red job adds its job and its log; a distinct run
-- adds the run, its jobs, the base branch's runs listing and one job
-- list per base run read.
classifyRequests :: Int
classifyRequests = getChecksRequests


-- | The requests one @rerun@ run makes when the first poll sees the
-- attempt move: the rollup, the run, the post and that poll.
rerunRequests :: Int
rerunRequests = getChecksRequests + getRunRequests + rerunJobRequests + getRunRequests


-- | The most requests one @rerun@ run makes: the rollup, the run, the
-- post, then one read per poll, the polls being the bound over the
-- interval (six at 30 s and 5 s): nine.
rerunRequestsAtMost :: Int
rerunRequestsAtMost = getChecksRequests + getRunRequests + rerunJobRequests + polls * getRunRequests
  where
    polls = rerunPollBound.unSeconds `div` rerunPollSeconds.unSeconds


-- | @status@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Checks.Types.checksStatusExit' ranges over.
checksStatusExitHelp :: [(Exit, String)]
checksStatusExitHelp =
    [ (Done, "every required check passes or skips")
    , (SubjectFailed, "a required check is red, or the head conflicts with its base")
    ,
        ( NotFinished
        , "a required check is pending, or none is registered yet (call again; each call spends one request, "
            <> "so leave a minute between calls)"
        )
    ]


-- | @classify@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Checks.Types.checksClassifyExit' ranges over; a
-- job named wrongly ends in 2, and a failed read in 2 or 6, which every
-- command can return.
classifyExitHelp :: [(Exit, String)]
classifyExitHelp = [(Done, "the classification printed")]


-- | @rerun@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Checks.Types.checksRerunExit',
-- 'AgentSessionTools.Checks.Failure.rerunRefusalExit' and, for a post
-- GitHub refused or a record not written after a landed post,
-- 'AgentSessionTools.Checks.Failure.rerunErrorExit' range over.
rerunExitHelp :: [(Exit, String)]
rerunExitHelp =
    [ (Done, "the rerun posted and the run's attempt moved, or a dry run reported")
    ,
        ( Refused
        , "a pre-check refused the rerun, or GitHub refused the post; the stop line names the next command when "
            <> "one exists"
        )
    ,
        ( ReadBackDiffers
        , "the rerun posted, then either the attempt had not moved within the bound or the record could not be "
            <> "written (check by hand: checks status N)"
        )
    ]


-- | @JOB@: the job's name as @checks status@ lists it, not empty, set
-- into the command's line by the function given; shown in the usage
-- line as the type given (@JOB@, or @[JOB]@ where it is optional);
-- refused in the parser's words, which name @JOB@.
jobArgument :: String -> (JobName -> b -> b) -> Arg b
jobArgument argType set =
    Arg
        { argValue = \raw line -> (\job -> set (JobName job) line) <$> parseJobRaw raw
        , argType
        , argRequire = False
        }
  where
    parseJobRaw raw = case nonEmptyText raw of
        Right job -> Right job
        Left _ -> Left "JOB is the job's name as checks status lists it, not an empty one"
