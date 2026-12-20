{- | The @transcript@ group's specs: @usage@ and @turns@, each with its
help, its exit list and its request count (none), and the one text each
stop line names the command by ('usageCommand', 'turnsCommand'). The
suite ties each exit list to the report's exit function and to the exits
the report produces, and each request count to the fakes' call count.
The choices here: @SESSION@ goes through the session reference's parser
(an id, or a path when it holds a @/@ or ends in @.jsonl@), refused in
the parser's words; @--since TIME@ goes through the parse @watch@ shares
and @--last N@ through 'parseLastFlag'.
-}
module AgentSessionTools.Cli.Transcript
    ( transcript
    , usageRequests
    , turnsRequests
    , usageExitHelp
    , turnsExitHelp
    , usageCommand
    , turnsCommand
    ) where

import Data.Bifunctor (first)
import Data.Text (Text)
import Data.Time (UTCTime)
import System.Console.CmdArgs.Explicit (Arg (..))

import Data.Text qualified as T

import AgentSessionTools.Cli.Internal.Spec
    ( Node
    , Parse
    , Spec (..)
    , group
    , leaf
    , parseLastFlag
    , parseSince
    , sinceForms
    , valued
    )
import AgentSessionTools.Cli.Types (Command (..))
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Transcript.Types (SessionRef, TurnsOptions (..), UsageOptions (..), parseSessionRef)


-- | @transcript@: the two commands.
transcript :: Node
transcript =
    group
        transcriptWord
        ( "A session's cost and the owner's own turns, read from the session's jsonl and its subagents dir "
            <> "under the profile's [transcript] projects-dir. Typical use: transcript usage SESSION at a run's "
            <> "close, for the time table's cost; transcript turns SESSION --last 3 after a compaction or at a "
            <> "resume, before any summary is trusted. One command's flags: transcript COMMAND --help."
        )
        "give a command (usage, turns)"
        [usage, turns]


-- | A @usage@ line so far.
newtype UsageLine = UsageLine
    { session :: Maybe SessionRef
    -- ^ @SESSION@, once read.
    }


-- | A @turns@ line so far.
data TurnsLine = TurnsLine
    { session :: Maybe SessionRef
    -- ^ @SESSION@, once read.
    , since :: Maybe UTCTime
    -- ^ @--since TIME@, once read.
    , newest :: Maybe Int
    -- ^ @--last N@, once read.
    }


-- | @transcript usage SESSION@.
usage :: Node
usage =
    leaf
        Spec
            { name = usageWord
            , help =
                "Run it at a run's close, for the time table's cost. Print the session's spend: the assistant "
                    <> "records of SESSION's jsonl and of every jsonl under its subagents dir, deduped by message id "
                    <> "(one message spans several records; the last carries its final usage), summed per model and "
                    <> "priced at the profile's [transcript.prices] rows (USD per million tokens: input, cache-write, "
                    <> "cache-read, output). A verdict first: OK with the session's cost in USD, its model count and "
                    <> "its subagent count, WARN in its place when a model has no price row, and the records without "
                    <> "usage counted when any; then a heading and one line per model (its tokens by kind and its "
                    <> "cost to the cent, or WARN no price row); then subagents: and, per subagent file, its name with "
                    <> "the description of its .meta.json when it holds one, and its lines per model the same way. "
                    <> "SESSION is a session id, found as <id>.jsonl under any project dir of projects-dir, or a "
                    <> "jsonl's path (a word holding a / or ending in .jsonl); the report names the file found. "
                    <> "Under --json the cost is to the microdollar. A session not found exits 2; a file that could "
                    <> "not be read, or a line that does not decode, 6, naming the file and the line."
            , exits = usageExitHelp
            , requests = usageRequests
            , stateFiles = "none"
            , start = UsageLine {session = Nothing}
            , flags = []
            , arguments = ([sessionArgument $ \session _ -> UsageLine {session = Just session}], Nothing)
            , finish = \_ line -> (\session -> TranscriptUsage UsageOptions {session}) <$> sessionOf line.session
            }


-- | @transcript turns SESSION [--since TIME] [--last N]@.
turns :: Node
turns =
    leaf
        Spec
            { name = turnsWord
            , help =
                "Run it after a compaction or at a resume, before any summary is trusted; --last N reads the last "
                    <> "instruction without the whole file. Print the owner's turns from SESSION's jsonl, oldest "
                    <> "first: the user records of human origin and the slash commands the owner typed, the "
                    <> "queued-command attachments of human origin (a message typed while the agent worked, as "
                    <> "delivered) and the queue's enqueue records that are not the harness's notifications; a turn "
                    <> "seen in two channels (an enqueue and its delivery within 2 s) prints once with both. A "
                    <> "verdict first (OK: the turns found, and how many are shown), then per turn one line with "
                    <> "its time and its channels (user, queued_command, enqueue) and its text as an indented "
                    <> "block, a control that would break a line shown as ?; under --json the text is exact. "
                    <> "SESSION is a session id or a jsonl's path, as transcript usage takes it. A session not "
                    <> "found exits 2; a file that could not be read, or a line that does not decode, 6."
            , exits = turnsExitHelp
            , requests = turnsRequests
            , stateFiles = "none"
            , start = TurnsLine {session = Nothing, since = Nothing, newest = Nothing}
            , flags =
                [ valued
                    ["since"]
                    "TIME"
                    ("Keep the turns at or after TIME: RFC 3339 with a zone, " <> sinceForms)
                    parseSince
                    (\value line -> TurnsLine {session = line.session, since = Just value, newest = line.newest})
                , valued
                    ["last"]
                    "N"
                    "Keep the newest N turns, printed in time order; N is 1 or more"
                    parseLastFlag
                    (\value line -> TurnsLine {session = line.session, since = line.since, newest = Just value})
                ]
            , arguments =
                (
                    [ sessionArgument $ \session line ->
                        TurnsLine {session = Just session, since = line.since, newest = line.newest}
                    ]
                , Nothing
                )
            , finish = \_ line ->
                (\session -> TranscriptTurns TurnsOptions {session, since = line.since, last = line.newest})
                    <$> sessionOf line.session
            }


-- | @SESSION@, through the session reference's parser, set into the
-- command's line by the function given. Not required at cmdargs' level:
-- cmdargs checks a required argument before it honours @--help@, and in
-- its own words; 'sessionOf' requires it at the line's end instead.
sessionArgument :: (SessionRef -> b -> b) -> Arg b
sessionArgument set =
    Arg
        { argValue = \raw line -> (`set` line) <$> parseSessionRaw raw
        , argType = "SESSION"
        , argRequire = False
        }


-- | A session reference from the command line, refused in the parser's
-- words, which name @SESSION@.
parseSessionRaw :: Parse SessionRef
parseSessionRaw raw = first T.unpack $ parseSessionRef $ T.pack raw


-- | The session once read, which both commands need.
sessionOf :: Maybe SessionRef -> Either String SessionRef
sessionOf = maybe (Left "give SESSION, a session id or a jsonl's path") Right


-- | The group's word.
transcriptWord :: String
transcriptWord = "transcript"


-- | @usage@'s word.
usageWord :: String
usageWord = "usage"


-- | @turns@'s word.
turnsWord :: String
turnsWord = "turns"


-- | @transcript usage@ as one text, the form the stop lines name a
-- command in.
usageCommand :: Text
usageCommand = T.pack $ unwords [transcriptWord, usageWord]


-- | @transcript turns@ as one text, the form the stop lines name a
-- command in.
turnsCommand :: Text
turnsCommand = T.pack $ unwords [transcriptWord, turnsWord]


-- | The requests one @usage@ run makes: none.
usageRequests :: Int
usageRequests = 0


-- | The requests one @turns@ run makes: none.
turnsRequests :: Int
turnsRequests = 0


-- | @usage@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Transcript.Types.usageExit' ranges over; a session
-- not found ends in 2 and a file unread or undecodable in 6, which every
-- command can return.
usageExitHelp :: [(Exit, String)]
usageExitHelp = [(Done, "the report printed")]


-- | @turns@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Transcript.Types.turnsExit' ranges over; the same
-- 2 and 6 as @usage@'s.
turnsExitHelp :: [(Exit, String)]
turnsExitHelp = [(Done, "the report printed")]
