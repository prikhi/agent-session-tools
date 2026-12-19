{- | The @checks@ group's specs: @status@, @classify@ and @rerun@, each
with its help, its exit list and its request count. The suite ties each
exit list to the report's exit function and to the exits the report
produces, and each request count to the fakes' call count. The two
choices here: @N@ goes through the shared pull number argument, and
@JOB@ is the job's name as the rollup shows it, read as the raw text
(not empty; a matrix name with spaces is quoted for the shell).
-}
module AgentSessionTools.Cli.Checks
    ( checks
    , checksStatusRequests
    , classifyRequests
    , rerunRequests
    , checksStatusExitHelp
    , classifyExitHelp
    , rerunExitHelp
    ) where

import System.Console.CmdArgs.Explicit (Arg (..))

import AgentSessionTools.Checks (rerunPollBound, rerunPollSeconds)
import AgentSessionTools.Checks.Types (CheckScope (..), WriteMode (..))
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
        ( "The checks on a pull request's head: the required ones and nothing else, a red classified from its "
            <> "evidence before any rerun, and one rerun per run and job name, guarded on the run's attempt. "
            <> "Typical use: checks status N after a push and before a merge; checks classify N before any "
            <> "rerun or fix on a red; checks rerun N JOB once, after classify. One command's flags: "
            <> "checks COMMAND --help."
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
    -- ^ Post, or print once @--dry-run@ is read.
    }


-- | @checks status N [--all]@.
status :: Node
status =
    leaf
        Spec
            { name = "status"
            , help =
                "Run it after a push and before a merge on pull request N. Print the head's required checks and "
                    <> "nothing else: a verdict first (FAIL when a required check is red or the head conflicts "
                    <> "with its base, WARN while a required check is pending or none is registered yet, else "
                    <> "OK), then one line per required check: its bucket (pass, fail, cancel, pending, "
                    <> "skipping), its name and its details page; a cancelled check is red. --all adds the "
                    <> "optional checks under their own heading. The requests per run read one page of 100 "
                    <> "checks; each further 100 adds one."
            , exits = checksStatusExitHelp
            , requests = checksStatusRequests
            , stateFiles = "none"
            , start = StatusLine {number = Nothing, scope = RequiredOnly}
            , flags =
                [ switch ["all"] "Print the optional checks too, after the required ones" $ \on line ->
                    StatusLine {number = line.number, scope = if on then EveryCheck else RequiredOnly}
                ]
            , arguments = ([numberArgument statusNumbered], end)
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
                    <> "or for JOB alone (the job's name as the rollup shows it, red whether required or not), "
                    <> "read the job, its log, this run's jobs and the base branch's newest recent-runs completed "
                    <> "runs of the workflow (the profile's [checks] table), and print its class, decided in this "
                    <> "order: Stopped, RunnerFailed, Setup, BaseRed, Flaky, Ours, or Undecided with what the "
                    <> "evidence lacked; with it the evidence: the runner, the failing step and its exit code, the "
                    <> "base's buckets newest first, whether a sibling matrix job passed the step, and the log's "
                    <> "tail ending at its error line. The evidence is saved per run id and job name for rerun. "
                    <> "The requests per run count a head with no red job: each red job adds 2 (its job and its "
                    <> "log) and each distinct run adds 3 plus recent-runs (the run, its jobs, the base's runs "
                    <> "and each of their job lists)."
            , exits = classifyExitHelp
            , requests = classifyRequests
            , stateFiles = checksStateFile
            , start = ClassifyLine {number = Nothing, job = Nothing}
            , flags = []
            , arguments =
                (
                    [ numberArgument $ \number line -> ClassifyLine {number = Just number, job = line.job}
                    , jobArgument $ \job line -> ClassifyLine {number = line.number, job = Just job}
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
                "Run it once, after classify, to rerun the red job JOB (its name as the rollup shows it) of pull "
                    <> "request N, with the jobs that depend on it. Refuse while the job's run is in progress, when "
                    <> "no classification is saved for the job, when the run's attempt moved since it was "
                    <> "classified, when a rerun is already recorded for the run and job, or when the class "
                    <> "forbids one (Ours, BaseRed, Undecided); else post the rerun, record it, and poll the "
                    <> "run's attempt every "
                    <> show rerunPollSeconds.unSeconds
                    <> " s for up to "
                    <> show rerunPollBound.unSeconds
                    <> " s: exit 0 once it moved, 5 when it had not. --dry-run runs every pre-check, prints the "
                    <> "request on its own line (before the report, under --json too) and posts nothing; "
                    <> "nothing is recorded. The requests per run count the rollup, the run, the post and the "
                    <> "first poll; each further poll adds one (at most 6)."
            , exits = rerunExitHelp
            , requests = rerunRequests
            , stateFiles = checksStateFile
            , start = RerunLine {number = Nothing, job = Nothing, mode = Post}
            , flags =
                [ switch ["dry-run"] "Run the pre-checks and print the request instead of posting it" $ \on line ->
                    RerunLine {number = line.number, job = line.job, mode = if on then DryRun else Post}
                ]
            , arguments =
                (
                    [ numberArgument rerunNumbered
                    , jobArgument $ \job line -> RerunLine {number = line.number, job = Just job, mode = line.mode}
                    ]
                , end
                )
            , finish = \_ line -> do
                number <- numberOf line.number
                job <- maybe (Left "give JOB, the job's name as the rollup shows it") Right line.job
                Right $ ChecksRerun RerunOptions {number, job, mode = line.mode}
            }


-- | The state file @classify@ and @rerun@ keep, as the help names it.
checksStateFile :: String
checksStateFile = "checks/<pr>.json"


-- | No argument takes the rest of the line.
end :: Maybe (Arg b)
end = Nothing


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


-- | @status@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Checks.Types.checksStatusExit' ranges over.
checksStatusExitHelp :: [(Exit, String)]
checksStatusExitHelp =
    [ (Done, "every required check passes")
    , (SubjectFailed, "a required check is red, or the head conflicts with its base")
    , (NotFinished, "a required check is pending, or none is registered yet (call again)")
    ]


-- | @classify@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Checks.Types.checksClassifyExit' ranges over; a
-- job named wrongly ends in 2, and a failed read in 2 or 6, which every
-- command can return.
classifyExitHelp :: [(Exit, String)]
classifyExitHelp = [(Done, "the classification printed")]


-- | @rerun@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Checks.Types.checksRerunExit' and
-- 'AgentSessionTools.Checks.Failure.rerunRefusalExit' range over.
rerunExitHelp :: [(Exit, String)]
rerunExitHelp =
    [ (Done, "the rerun posted and the run's attempt moved, or a dry run printed")
    , (Refused, "a pre-check refused the rerun; the stop line names the next command")
    , (ReadBackDiffers, "the rerun posted, and the attempt had not moved within the bound (check by hand)")
    ]


-- | @JOB@: the job's name as the rollup shows it, not empty, set into
-- the command's line by the function given; refused in the parser's
-- words, which name @JOB@.
jobArgument :: (JobName -> b -> b) -> Arg b
jobArgument set =
    Arg
        { argValue = \raw line -> (\job -> set (JobName job) line) <$> parseJobRaw raw
        , argType = "JOB"
        , argRequire = False
        }
  where
    parseJobRaw raw = case nonEmptyText raw of
        Right job -> Right job
        Left _ -> Left "JOB is the job's name as the rollup shows it, not an empty one"
