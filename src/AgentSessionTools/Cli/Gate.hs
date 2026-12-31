{- | The @gate@ group's specs: @launch@, @run@ (internal: the supervisor
@launch@ starts), @wait@, @status@, @log@ and @forget@, each with its
summary, its help, its exit list and its request count (none), and the
state file
the gate commands keep, as the help names it ('gateStateFileHelp').
The @ps@ spec sits beside the group, as "AgentSessionTools.Cli.Doctor"
holds @scan@ beside @doctor@: a lone command's spec joins the module of
the group it landed with rather than opening one of its own, and @ps@
landed with the gate group, which it serves (the gate commands' stops
name @ps@ as their next command). The two choices here: @NAME@ goes through
the gate name's parser; the command comes after @--@, since cmdargs
reads every word after it as an argument.
-}
module AgentSessionTools.Cli.Gate
    ( gate
    , gateRequests
    , gateStateFileHelp
    , launchExitHelp
    , runExitHelp
    , waitExitHelp
    , statusExitHelp
    , logExitHelp
    , forgetExitHelp
    , ps
    , psRequests
    , psExitHelp
    ) where

import Data.Bifunctor (first)
import System.Console.CmdArgs.Explicit (Arg (..))

import Data.Text qualified as T

import AgentSessionTools.Cli.Internal.Spec
    ( Node
    , Parse
    , Spec (..)
    , boundHelp
    , group
    , leaf
    , pageLine
    , parseBoundFlag
    , valued
    )
import AgentSessionTools.Cli.Types (Command (..), GateCommandOptions (..), WaitOptions (..))
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Gate.Types (GateName, parseGateName, tailLength)
import AgentSessionTools.GitHub.Types (Seconds)
import AgentSessionTools.Page.Types (UsePage (..))
import AgentSessionTools.Process (Argv (..))


-- | @gate@: the six commands.
gate :: Node
gate =
    group
        "gate"
        "Run a build or test detached, and wait on it by its log"
        ( "A build or test command started detached from the session by a supervisor (gate run, this same "
            <> "program), which runs it, writes its record and ends its log with EXIT=<code>; waited on under "
            <> "a bound. Typical use: gate launch NAME -- CMD; gate wait NAME --bound 540; exit 4 means call "
            <> "wait again. One command's flags: gate COMMAND --help."
        )
        "give a command (launch, run, wait, status, log, forget)"
        [launch, run, wait, status, gateLog, forget]


-- | A gate command's line so far.
data GateLine = GateLine
    { name :: Maybe GateName
    -- ^ @NAME@, once read.
    , command :: [String]
    -- ^ The words after @--@, in order.
    , bound :: Maybe Seconds
    -- ^ @--bound SECS@, once read.
    }


-- | Before any argument.
startLine :: GateLine
startLine = GateLine {name = Nothing, command = [], bound = Nothing}


-- | @gate launch NAME -- CMD ARGS...@.
launch :: Node
launch =
    leaf
        Spec
            { name = "launch"
            , summary = "Start a command detached under a name, and wait for its record"
            , help =
                "Start CMD detached in the checkout root under the name NAME, its output in a log that ends with "
                    <> "EXIT=<code> when it exits; refuse while a gate of that name is still running or still "
                    <> "starting; wait up to the profile's bound-seconds for its record, else stop naming the "
                    <> "supervisor's pid; print the command's pid and the log's path, and WARN when the tree "
                    <> "was dirty. --profile and --json go before --; every word after -- belongs to CMD."
            , exits = launchExitHelp
            , requests = gateRequests
            , stateFiles = gateStateFileHelp
            , start = startLine
            , flags = []
            , arguments = ([nameArgument], Just commandArgument)
            , finish = \_ line -> GateLaunch <$> namedCommand line
            }


-- | @gate run NAME -- CMD ARGS...@.
run :: Node
run =
    leaf
        Spec
            { name = "run"
            , summary = "Internal: the supervisor that gate launch starts"
            , help =
                "Internal: the supervisor that gate launch starts detached. Write the log's header, run CMD "
                    <> "with its output appended to the log, write the record, wait, end the log with EXIT=<code> "
                    <> "and write the exit into the record; print nothing."
            , exits = runExitHelp
            , requests = gateRequests
            , stateFiles = gateStateFileHelp
            , start = startLine
            , flags = []
            , arguments = ([nameArgument], Just commandArgument)
            , finish = \_ line -> GateRun <$> namedCommand line
            }


-- | @gate wait NAME [--bound SECS]@.
wait :: Node
wait =
    leaf
        Spec
            { name = "wait"
            , summary = "Wait on a gate's log until it ends or the bound elapses"
            , help =
                "Wait on the gate NAME: every poll-seconds seconds (the profile's [gate] table), read its log "
                    <> "whole and inspect its last line; print whether it is running, passed, failed or vanished "
                    <> "(its supervisor gone with no EXIT line), the seconds since the launch and the last "
                    <> show tailLength
                    <> " lines; still running after the bound (the profile's [gate] bound-seconds, or --bound), "
                    <> "exit 4; call again to resume. Its docs/use page is "
                    <> pageLine GateAndPsPage timeoutSection "gate"
            , exits = waitExitHelp
            , requests = gateRequests
            , stateFiles = gateStateFileHelp
            , start = startLine
            , flags =
                [ valued ["bound"] "SECS" (boundHelp "gate" timeoutSection) parseBoundFlag $ \value line ->
                    GateLine {name = line.name, command = line.command, bound = Just value}
                ]
            , arguments = ([nameArgument], Nothing)
            , finish = \_ line -> (\name -> GateWait WaitOptions {name, bound = line.bound}) <$> nameOf line
            }
  where
    -- The gate page's section that holds the waits' rules under the harness's timeout, which the page line
    -- and the --bound entry both name.
    timeoutSection = "The three rules under a tool timeout"


-- | @gate status@.
status :: Node
status =
    leaf
        Spec
            { name = "status"
            , summary = "List every gate with a record, and whether it runs"
            , help =
                "Every gate with a record here: a verdict line first (WARN while any runs, FAIL when any failed or "
                    <> "vanished, else OK), then one line each: running, passed, failed with its exit, or vanished "
                    <> "(its supervisor gone with no EXIT line), and its log's last line."
            , exits = statusExitHelp
            , requests = gateRequests
            , stateFiles = "every " <> gateStateFileHelp
            , start = startLine
            , flags = []
            , arguments = ([], Nothing)
            , finish = \_ _ -> Right GateStatus
            }


-- | @gate log NAME@.
gateLog :: Node
gateLog =
    leaf
        Spec
            { name = "log"
            , summary = "Print a gate's log whole"
            , help =
                "Print the gate's log whole: its header line, the command's output, and the EXIT=<code> line "
                    <> "once it has exited; a command that wrote nothing leaves the header and the EXIT line."
            , exits = logExitHelp
            , requests = gateRequests
            , stateFiles = gateStateFileHelp
            , start = startLine
            , flags = []
            , arguments = ([nameArgument], Nothing)
            , finish = \_ line -> GateLog <$> nameOf line
            }


-- | @gate forget NAME@.
forget :: Node
forget =
    leaf
        Spec
            { name = "forget"
            , summary = "Remove a finished gate's record and its log"
            , help =
                "Remove whatever is under the name (the record and its log, or a log left with no record), once "
                    <> "the gate is neither running nor starting; say what was removed."
            , exits = forgetExitHelp
            , requests = gateRequests
            , stateFiles = gateStateFileHelp
            , start = startLine
            , flags = []
            , arguments = ([nameArgument], Nothing)
            , finish = \_ line -> GateForget <$> nameOf line
            }


-- | @ps@: the processes under the checkout.
ps :: Node
ps =
    leaf
        Spec
            { name = "ps"
            , summary = "List the processes running under this checkout"
            , help =
                "Every process whose working directory is at or under the checkout root, one line each: its pid, "
                    <> "the TCP ports it listens on and its argv, read from /proc; a process the account may not read "
                    <> "is left out and counted. Run it before a pause and at a resume; nothing is killed."
            , exits = psExitHelp
            , requests = psRequests
            , stateFiles = "none"
            , start = ()
            , flags = []
            , arguments = ([], Nothing)
            , finish = \_ () -> Right Ps
            }


-- | The state file the gate commands keep, as the help names it;
-- 'AgentSessionTools.Gate.recordPath' builds its path.
gateStateFileHelp :: String
gateStateFileHelp = "gates/<name>.json"


-- | The requests one run of any gate command makes: none.
gateRequests :: Int
gateRequests = 0


-- | The requests one @ps@ run makes: none.
psRequests :: Int
psRequests = 0


-- | @launch@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Gate.launchedExit',
-- 'AgentSessionTools.Gate.launchRefusalExit' and
-- 'AgentSessionTools.Gate.gateErrorExit' map a report, a refusal or an
-- error to.
launchExitHelp :: [(Exit, String)]
launchExitHelp =
    [ (Done, "the gate started (its record and log are written)")
    , (Refused, "a gate of that name is still running or still starting")
    , (ReadBackDiffers, "the old log is still there after its removal (check by hand)")
    ]


-- | @run@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Gate.exitedExit' maps a report to.
runExitHelp :: [(Exit, String)]
runExitHelp = [(Done, "the command exited zero"), (SubjectFailed, "the command exited nonzero")]


-- | @wait@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Gate.waitedExit' and
-- 'AgentSessionTools.Gate.namedGateRefusalExit' map a report or a
-- refusal to.
waitExitHelp :: [(Exit, String)]
waitExitHelp =
    [ (Done, "the gate passed")
    , (SubjectFailed, "the gate failed or vanished")
    , (Refused, "no gate of that name")
    , (NotFinished, "the bound elapsed while the gate still runs")
    ]


-- | @status@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Gate.gateStatusExit' maps a report to.
statusExitHelp :: [(Exit, String)]
statusExitHelp = [(Done, "every record listed (none running)"), (NotFinished, "a gate is still running")]


-- | @log@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Gate.gateLogExit' and
-- 'AgentSessionTools.Gate.namedGateRefusalExit' map a report or a
-- refusal to.
logExitHelp :: [(Exit, String)]
logExitHelp = [(Done, "the log printed"), (Refused, "no gate of that name")]


-- | @forget@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Gate.forgottenExit',
-- 'AgentSessionTools.Gate.namedGateRefusalExit' and
-- 'AgentSessionTools.Gate.gateErrorExit' map a report, a refusal or an
-- error to.
forgetExitHelp :: [(Exit, String)]
forgetExitHelp =
    [ (Done, "whatever was under the name removed (the record and its log, or a log left with no record)")
    , (Refused, "no gate of that name (or one still running or still starting)")
    , (ReadBackDiffers, "a file is still there after its removal (check by hand)")
    ]


-- | @ps@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Ps.psExit' maps a report to.
psExitHelp :: [(Exit, String)]
psExitHelp = [(Done, "the listing printed")]


-- | @NAME@, through the gate name's parser. Not required at cmdargs'
-- level: cmdargs checks a required argument before it honours @--help@,
-- and in its own words; 'nameOf' requires it at the line's end instead.
nameArgument :: Arg GateLine
nameArgument =
    Arg
        { argValue = \raw line ->
            (\name -> GateLine {name = Just name, command = line.command, bound = line.bound}) <$> parseGateNameRaw raw
        , argType = "NAME"
        , argRequire = False
        }


-- | The words after @--@, each kept in order.
commandArgument :: Arg GateLine
commandArgument =
    Arg
        { argValue = \raw line -> Right GateLine {name = line.name, command = line.command <> [raw], bound = line.bound}
        , argType = "-- CMD ARGS..."
        , argRequire = False
        }


-- | A gate name from the command line, refused in the parser's words,
-- which carry the value.
parseGateNameRaw :: Parse GateName
parseGateNameRaw raw = first T.unpack $ parseGateName $ T.pack raw


-- | The name, which every command given @NAME@ needs: @wait@, @log@ and
-- @forget@ directly, and @launch@ and @run@ through 'namedCommand'.
nameOf :: GateLine -> Either String GateName
nameOf line = maybe (Left "give NAME, the gate's name") Right line.name


-- | The name and the command, which @launch@ and @run@ need.
namedCommand :: GateLine -> Either String GateCommandOptions
namedCommand line = do
    name <- nameOf line
    command <- case line.command of
        program : arguments -> Right Argv {program, arguments = map T.pack arguments}
        [] -> Left "give the command after --, as -- CMD ARGS..."
    Right GateCommandOptions {name, command}
