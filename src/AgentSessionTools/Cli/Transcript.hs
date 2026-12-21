{- | The @transcript@ group's specs: @usage@ and @turns@, each with its
help, its exit list and its request count (none), and the one text each
stop line names the command by ('usageCommand', 'turnsCommand'). The
suite ties each exit list to the report's exit function and to the exits
the report produces, and each request count to the fakes' call count.
The choices here: @SESSION@ goes through the session reference's parser
(an id, or a path when it holds a @/@ or ends in @.jsonl@), refused in
the parser's words; @--since TIME@ goes through the shared @--since@
parse ('parseSince') and @--last N@ through the turn count's parser
('parseLastFlag'), each refused in the parser's words.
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

import AgentSessionTools.Cli.Internal.Spec (Node, Parse, Spec (..), group, leaf, parseSince, sinceForms, valued)
import AgentSessionTools.Cli.Types (Command (..))
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Transcript.Types
    ( SessionRef
    , TurnCount
    , TurnsOptions (..)
    , UsageOptions (..)
    , parseSessionRef
    , parseTurnCount
    )


-- | @transcript@: the two commands.
transcript :: Node
transcript =
    group
        transcriptWord
        ( "A session's cost and the user's own turns, read from the session's jsonl and its subagents dir "
            <> "under the profile's [transcript] projects-dir. Run it inside a checkout: the profile is the one "
            <> "whose origin matches the checkout's, or the one --profile NAME names. Typical use: transcript "
            <> "usage SESSION at a run's close, for the run's cost; transcript turns SESSION --last 3 after a "
            <> "compaction or at a resume, before any summary is trusted. One command's flags: transcript "
            <> "COMMAND --help."
        )
        "give a command (usage, turns)"
        [usage, turns]


-- | The @usage@ command line so far: @SESSION@, once read.
newtype UsageLine = UsageLine {session :: Maybe SessionRef}


-- | The @turns@ command line so far.
data TurnsLine = TurnsLine
    { session :: Maybe SessionRef
    -- ^ @SESSION@, once read.
    , since :: Maybe UTCTime
    -- ^ @--since TIME@, once read.
    , last :: Maybe TurnCount
    -- ^ @--last N@, once read.
    }


-- | @transcript usage SESSION@.
usage :: Node
usage =
    leaf
        Spec
            { name = usageWord
            , help =
                "Run it at a run's close, for the run's cost. Print the session's spend: the assistant records "
                    <> "of SESSION's jsonl and of every jsonl under its subagents dir, each message counted once, "
                    <> "summed per model and priced at the profile's [transcript.prices] rows (USD per million "
                    <> "tokens: input, cache-write, cache-read, output; cache-write tokens come in a five-minute "
                    <> "tier and a one-hour tier, and the cache-write price is the five-minute tier's). A verdict "
                    <> "first: OK with the session's cost in USD, its model count and its subagent count, WARN in "
                    <> "its place when a model with tokens has no price row, and, when any assistant record was "
                    <> "left out (no message id, model or usage, so its tokens are not in the total), how many; "
                    <> "then one WARN line when the one-hour tier's tokens are not 0 (they are priced at the "
                    <> "five-minute rate, so the cost is a floor); then a heading and one line per model (its "
                    <> "tokens by kind and its cost to the cent, or WARN no price row); then a subagents heading "
                    <> "and, per subagent file, its name and, when the <name>.meta.json beside it holds one, its "
                    <> "description, then its lines per model the same way. SESSION is a session id, found as "
                    <> "<id>.jsonl in the "
                    <> "first directory beneath projects-dir, in name order, that holds it, or a jsonl's path (a "
                    <> "word holding a / or ending in .jsonl); the report names the file found. Under --json the "
                    <> "cost is to the microdollar (six decimals). A session not found exits 2; a projects dir "
                    <> "or a subagents dir that could not be listed, a file that could not be read, or a line "
                    <> "that does not decode, 6, naming the dir or the file and the line."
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
                "Run it after a compaction or at a resume, before any summary is trusted; --last N prints the "
                    <> "newest N turns, so the last instruction is read without the whole file. Print the user's "
                    <> "own turns from SESSION's jsonl, oldest first, from three channels: user, a user record (the "
                    <> "harness's record type) of human origin or a slash command the user typed; queued_command, "
                    <> "a queued-command attachment of human origin (a message typed while the agent worked, as "
                    <> "delivered); enqueue, the harness's record of a message as it entered the queue, when the "
                    <> "message is the user's: not a task notification, a subagent's message or another "
                    <> "session's. A message the harness recorded in two channels prints once, both named. A "
                    <> "verdict first (OK: "
                    <> "the turns found, and how many are shown), then per turn one line with its time and its "
                    <> "channels and its text as an indented block, a control that would break a line shown as ?; "
                    <> "under --json the text is exact. SESSION is a session id or a jsonl's path, as transcript "
                    <> "usage takes it. A session not found exits 2; a projects dir that could not be listed, a "
                    <> "file that could not be read, or a line that does not decode, 6."
            , exits = turnsExitHelp
            , requests = turnsRequests
            , stateFiles = "none"
            , start = TurnsLine {session = Nothing, since = Nothing, last = Nothing}
            , flags =
                [ valued
                    ["since"]
                    "TIME"
                    ( "Keep the turns at or after TIME: RFC 3339 with a zone, "
                        <> sinceForms
                        <> "; another form is a usage error, exit 2"
                    )
                    parseSince
                    ( \value line ->
                        TurnsLine {session = line.session, since = Just value, last = line.last}
                    )
                , valued
                    ["last"]
                    "N"
                    "Keep the newest N turns, printed in time order; N is 1 or more, else a usage error, exit 2"
                    parseLastFlag
                    ( \value line ->
                        TurnsLine {session = line.session, since = line.since, last = Just value}
                    )
                ]
            , arguments =
                (
                    [ sessionArgument $ \session line ->
                        TurnsLine {session = Just session, since = line.since, last = line.last}
                    ]
                , Nothing
                )
            , finish = \_ line ->
                (\session -> TranscriptTurns TurnsOptions {session, since = line.since, last = line.last})
                    <$> sessionOf line.session
            }


-- | @SESSION@, through the session reference's parser, set into the
-- command's line by the function given. Not required at cmdargs' level:
-- 'sessionOf' requires it at the line's end instead, so a refusal is
-- reported in the parser's words alone (the entry "A bad positional
-- argument is reported in the parser's words alone" in
-- @docs/agents/decisions.md@).
sessionArgument :: (SessionRef -> b -> b) -> Arg b
sessionArgument set =
    Arg
        { argValue = \raw line -> (`set` line) <$> parseSessionRaw raw
        , argType = "SESSION"
        , argRequire = False
        }


-- | A session reference from its raw command-line word, refused in the
-- parser's words, which name @SESSION@.
parseSessionRaw :: Parse SessionRef
parseSessionRaw raw = first T.unpack $ parseSessionRef $ T.pack raw


-- | A @--last N@'s value from the command line, through the turn
-- count's parser ('parseTurnCount'), refused in its words, which name
-- @N@ and carry the value. From @3@ it is 3; @0@ and @x@ are refused.
parseLastFlag :: Parse TurnCount
parseLastFlag raw = first T.unpack $ parseTurnCount $ T.pack raw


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
-- 'AgentSessionTools.Transcript.Types.usageExit' ranges over, beyond
-- the 2 (a session not found) and 6 (a dir unlisted, a file unread or
-- undecodable) every command can return.
usageExitHelp :: [(Exit, String)]
usageExitHelp = [(Done, "the report printed")]


-- | @turns@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Transcript.Types.turnsExit' ranges over, beyond
-- the same 2 and 6 as @usage@'s.
turnsExitHelp :: [(Exit, String)]
turnsExitHelp = [(Done, "the report printed")]
