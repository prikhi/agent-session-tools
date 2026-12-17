{- | The @gate@ group's specs: @launch@, @run@ (internal: the supervisor
@launch@ starts), @wait@, @status@, @log@ and @forget@, each with its
help, its exit list and its request count (none); and the @ps@ spec
beside the group, as "AgentSessionTools.Cli.Doctor" holds @scan@ beside
@doctor@. The one choice here: @NAME@ goes through the gate name's
parser, and the command comes after @--@, since cmdargs reads every
word after it as an argument.
-}
module AgentSessionTools.Cli.Gate
    ( gate
    , gateRequests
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
import Text.Read (readMaybe)

import Data.Text qualified as T

import AgentSessionTools.Cli.Internal.Spec (Node, Parse, Spec (..), group, leaf, nonEmptyText, valued)
import AgentSessionTools.Cli.Types (Command (..), GateCommandOptions (..), WaitOptions (..))
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Gate.Types (GateName, parseGateName, tailLength)
import AgentSessionTools.GitHub.Types (Seconds (..))
import AgentSessionTools.Process (Argv (..))
import AgentSessionTools.Profile (harnessCeiling, parseBound)


-- | @gate@: the six commands.
gate :: Node
gate =
    group
        "gate"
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
            , help =
                "Start CMD detached in the checkout root under the name NAME, its output in a log that ends with "
                    <> "EXIT=<code> when it exits; refuse while a gate of that name is still running or still "
                    <> "starting; wait up to the profile's bound-seconds for its record, else stop naming the "
                    <> "supervisor's pid; print the command's pid and the log's path, and WARN when the tree "
                    <> "was dirty. --profile and --json go before --; every word after -- belongs to CMD."
            , exits = launchExitHelp
            , requests = gateRequests
            , stateFiles = recordStateFile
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
            , help =
                "Internal: the supervisor that gate launch starts detached. Write the log's header, run CMD "
                    <> "with its output appended to the log, write the record, wait, end the log with EXIT=<code> "
                    <> "and write the exit into the record; print nothing."
            , exits = runExitHelp
            , requests = gateRequests
            , stateFiles = recordStateFile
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
            , help =
                "Wait on the gate NAME: every poll-seconds seconds (the profile's [gate] table), read its log "
                    <> "whole and inspect its last line; print whether it is running, passed, failed or vanished "
                    <> "(its supervisor gone with no EXIT line), the seconds since the launch and the last "
                    <> show tailLength
                    <> " lines; after the bound still running, exit 4; call again to resume."
            , exits = waitExitHelp
            , requests = gateRequests
            , stateFiles = recordStateFile
            , start = startLine
            , flags =
                [ valued
                    ["bound"]
                    "SECS"
                    ( "Report after this many seconds instead of the profile's bound-seconds, exit 4; under "
                        <> show harnessCeiling.unSeconds
                        <> " (the harness's ceiling on one foreground command), else refused as a usage error, exit 2"
                    )
                    parseBoundFlag
                    $ \value line -> GateLine {name = line.name, command = line.command, bound = Just value}
                ]
            , arguments = ([nameArgument], Nothing)
            , finish = \_ line -> (\name -> GateWait WaitOptions {name, bound = line.bound}) <$> nameOf line
            }


-- | @gate status@.
status :: Node
status =
    leaf
        Spec
            { name = "status"
            , help =
                "Every gate with a record here: a verdict line first (WARN while any runs, FAIL when any failed or "
                    <> "vanished, else OK), then one line each: running, passed, failed with its exit, or vanished "
                    <> "(its supervisor gone with no EXIT line), and its log's last line."
            , exits = statusExitHelp
            , requests = gateRequests
            , stateFiles = "every gates/<name>.json"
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
            , help =
                "Print the gate's log whole: its header line, the command's output, and the EXIT=<code> line "
                    <> "once it has exited; a command that wrote nothing leaves the header and the EXIT line."
            , exits = logExitHelp
            , requests = gateRequests
            , stateFiles = recordStateFile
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
            , help =
                "Remove whatever is under the name (the record and its log, or a log left with no record), once "
                    <> "the gate is neither running nor starting; say what was removed."
            , exits = forgetExitHelp
            , requests = gateRequests
            , stateFiles = recordStateFile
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


-- | The state file every named gate command reads, as the help names it.
recordStateFile :: String
recordStateFile = "gates/<name>.json"


-- | The requests one run of any gate command makes: none.
gateRequests :: Int
gateRequests = 0


-- | The requests one @ps@ run makes: none.
psRequests :: Int
psRequests = 0


-- | @launch@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Gate.launchedExit',
-- 'AgentSessionTools.Gate.launchRefusalExit' and
-- 'AgentSessionTools.Gate.gateErrorExit' range over.
launchExitHelp :: [(Exit, String)]
launchExitHelp =
    [ (Done, "the gate started (its record and log are written)")
    , (Refused, "a gate of that name is still running or still starting")
    , (ReadBackDiffers, "the old log is still there after its removal (check by hand)")
    ]


-- | @run@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Gate.exitedExit' ranges over.
runExitHelp :: [(Exit, String)]
runExitHelp = [(Done, "the command exited zero"), (SubjectFailed, "the command exited nonzero")]


-- | @wait@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Gate.waitedExit' and
-- 'AgentSessionTools.Gate.namedGateRefusalExit' range over.
waitExitHelp :: [(Exit, String)]
waitExitHelp =
    [ (Done, "the gate passed")
    , (SubjectFailed, "the gate failed or vanished")
    , (Refused, "no gate of that name")
    , (NotFinished, "the bound elapsed while the gate still runs")
    ]


-- | @status@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Gate.gateStatusExit' ranges over.
statusExitHelp :: [(Exit, String)]
statusExitHelp = [(Done, "every record listed (none running)"), (NotFinished, "a gate is still running")]


-- | @log@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Gate.gateLogExit' and
-- 'AgentSessionTools.Gate.namedGateRefusalExit' range over.
logExitHelp :: [(Exit, String)]
logExitHelp = [(Done, "the log printed"), (Refused, "no gate of that name")]


-- | @forget@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Gate.forgottenExit',
-- 'AgentSessionTools.Gate.namedGateRefusalExit' and
-- 'AgentSessionTools.Gate.gateErrorExit' range over.
forgetExitHelp :: [(Exit, String)]
forgetExitHelp =
    [ (Done, "whatever was under the name removed (the record and its log, or a log left with no record)")
    , (Refused, "no gate of that name (or one still running or still starting)")
    , (ReadBackDiffers, "a file is still there after its removal (check by hand)")
    ]


-- | @ps@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Ps.psExit' ranges over.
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


-- | @--bound@'s value: not empty, then whole seconds through the
-- profile's bound rule.
parseBoundFlag :: Parse Seconds
parseBoundFlag raw = do
    text <- nonEmptyText raw
    case readMaybe $ T.unpack text of
        Just number -> first T.unpack $ parseBound number
        Nothing -> Left $ "give whole seconds, not " <> raw


-- | The name, which every command given @NAME@ (@wait@, @log@, @forget@)
-- needs.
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
