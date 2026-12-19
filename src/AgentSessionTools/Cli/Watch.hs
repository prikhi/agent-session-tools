{- | The @watch@ spec: its help, its one exit list and its request count.
The suite ties the exit list to the report's exit function and to the
exits the report produces, the request count to the fakes' call count,
and the help's state file to the path rule. The choices here: the
numbers are the rest arguments (what takes the rest, after the
positional ones), zero or more, each through the shared pull number
parser; @--since TIME@ is RFC 3339 with a zone (@Z@ or an offset),
through @time@'s ISO 8601 parser at @UTCTime@ then at @ZonedTime@;
@--bound@ goes through the bound rule every wait shares; @--bound@ or
@--wake@ without @--wait@ is refused, naming @--wait@.
-}
module AgentSessionTools.Cli.Watch
    ( watch
    , watchRequests
    , watchStateFileHelp
    , watchExitHelp
    ) where

import Data.Maybe (fromMaybe)
import Data.Time (UTCTime, ZonedTime, zonedTimeToUTC)
import Data.Time.Format.ISO8601 (iso8601ParseM)
import System.Console.CmdArgs.Explicit (Arg (..))

import Data.Text qualified as T

import AgentSessionTools.Cli.Internal.PullNumber (parsePullNumberRaw)
import AgentSessionTools.Cli.Internal.Spec (Node, Parse, Spec (..), boundHelp, leaf, parseBoundFlag, switch, valued)
import AgentSessionTools.Cli.Types (Command (..), WatchOptions (..))
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Effect.Activity (getActivityRequests)
import AgentSessionTools.GitHub.Types (PullNumber, Seconds (..))
import AgentSessionTools.Profile (harnessCeiling)
import AgentSessionTools.Watch.Types
    ( WaitMode (..)
    , WaitSettings (..)
    , WakeRule (..)
    , bodyCutLength
    , firstWindowHours
    , parseWakeRule
    , wakeRuleHelp
    , wakeRuleName
    )


-- | @watch [N...] [--since TIME] [--wait [--bound SECS] [--wake all|decisions]]@.
watch :: Node
watch =
    leaf
        Spec
            { name = "watch"
            , help =
                "Run it after a push, before a reply, or instead of polling by hand; then threads N before a reply, "
                    <> "checks classify N on a red check, git merge 'origin/<base>' on a conflict (the line checks "
                    <> "status N prints). Print what changed on the pull requests N... (none given: the signed-in "
                    <> "user's open pull requests of this repository) since each one's last poll, "
                    <> show firstWindowHours
                    <> " hours back on its first poll, or since TIME (--since: RFC 3339 with a zone, "
                    <> sinceForms
                    <> "; the window starts at TIME when that is earlier than its own start, never later, and the "
                    <> "next plain call starts at the second before this call's poll): a verdict first (WARN when "
                    <> "the bound elapsed, else OK), then per pull request a '== #N TITLE' heading and one line per "
                    <> "item in time order, "
                    <> "its kind as one word: comment (a new one), edited (a comment by one of the profile's [watch] "
                    <> "bots, edited; a human's edit is not an item), review, line (a line comment), thread "
                    <> "(resolved or unresolved), head (the head moved), checks (the required checks' summary), "
                    <> "mergeable (MERGEABLE or CONFLICTING), closed, merged, reopened; a body as an indented block "
                    <> "cut to "
                    <> show bodyCutLength
                    <> " characters (whole under --json). Each item prints once: the state file records what was "
                    <> "reported. A pull request's first poll prints the required checks' summary and the mergeable "
                    <> "value as they stand (every red then newly red), so a wait on settled checks ends on that "
                    <> "poll; the head and the threads print only when they changed since a poll before. --wait "
                    <> "polls every poll-seconds of the profile's [watch] table until an item wakes it, no watched "
                    <> "pull request is open, or the bound (the table's bound-seconds, or --bound) elapses: --wake "
                    <> decisions
                    <> " (the default) ends the wait on "
                    <> T.unpack (wakeRuleHelp DecisionsOnly)
                    <> "; --wake "
                    <> everyEvent
                    <> " ends it on "
                    <> T.unpack (wakeRuleHelp EveryEvent)
                    <> "; news that did not wake it is held and printed with the report that ends the wait. The "
                    <> "request count per run below is the floor: one pull request, one poll. 1 request per watched "
                    <> "pull request per poll, plus 1 per further 100 comments, reviews, threads, timeline items or "
                    <> "checks of a pull request (a wide --since reads more), plus 1 per 100 open pull requests when "
                    <> "no number is given; --wait repeats the poll every poll-seconds."
            , exits = watchExitHelp
            , requests = watchRequests
            , stateFiles = watchStateFileHelp
            , start = startLine
            , flags =
                [ valued
                    ["since"]
                    "TIME"
                    ( "Start a window at TIME when that is earlier than its own start (the second before the "
                        <> "last poll's, or "
                        <> show firstWindowHours
                        <> " hours back on a first poll); a later TIME leaves the window as it is. RFC 3339 with a "
                        <> "zone, "
                        <> sinceForms
                    )
                    parseSince
                    withSinceFlag
                , switch
                    ["wait"]
                    ( "Poll until an item wakes the wait or the bound elapses (exit 4 on the bound; call again); a "
                        <> "poll that finds no watched pull request open ends it at once, exit 0. Call it as one "
                        <> "foreground command with your command timeout at the ceiling ("
                        <> show (harnessCeiling.unSeconds * 1000)
                        <> " ms)"
                    )
                    withWait
                , valued
                    ["bound"]
                    "SECS"
                    ("With --wait: " <> boundHelp "watch" <> " Without --wait it is refused as a usage error, exit 2")
                    parseBoundFlag
                    withBound
                , valued
                    ["wake"]
                    "RULE"
                    ( "With --wait: which items end the wait, "
                        <> decisions
                        <> " ("
                        <> T.unpack (wakeRuleHelp DecisionsOnly)
                        <> ") or "
                        <> everyEvent
                        <> " ("
                        <> T.unpack (wakeRuleHelp EveryEvent)
                        <> "). Without --wait it is refused as a usage error, exit 2"
                    )
                    parseWake
                    withWake
                ]
            , arguments = ([], Just numbersArgument)
            , finish = \_ line -> do
                mode <- waitModeOf line
                Right $ Watch WatchOptions {numbers = line.numbers, since = line.since, mode}
            }
  where
    decisions = T.unpack $ wakeRuleName DecisionsOnly
    everyEvent = T.unpack $ wakeRuleName EveryEvent


-- | The two forms @--since@ takes, as the help and the refusal show them.
sinceForms :: String
sinceForms = "2026-12-19T03:00:00Z or 2026-12-19T03:00:00+05:00"


-- | A @watch@ line so far.
data WatchLine = WatchLine
    { numbers :: [PullNumber]
    -- ^ The numbers read, in order.
    , since :: Maybe UTCTime
    -- ^ @--since TIME@, once read.
    , waiting :: Bool
    -- ^ Whether @--wait@ was read.
    , bound :: Maybe Seconds
    -- ^ @--bound SECS@, once read.
    , wake :: Maybe WakeRule
    -- ^ @--wake RULE@, once read.
    }


-- | Before any argument: no number, no window start, one poll.
startLine :: WatchLine
startLine = WatchLine {numbers = [], since = Nothing, waiting = False, bound = Nothing, wake = Nothing}


-- | The line with one more number read.
numbered :: PullNumber -> WatchLine -> WatchLine
numbered number line =
    WatchLine
        { numbers = line.numbers <> [number]
        , since = line.since
        , waiting = line.waiting
        , bound = line.bound
        , wake = line.wake
        }


-- | The line with @--since@ read.
withSinceFlag :: UTCTime -> WatchLine -> WatchLine
withSinceFlag value line =
    WatchLine {numbers = line.numbers, since = Just value, waiting = line.waiting, bound = line.bound, wake = line.wake}


-- | The line with @--wait@ read, or unread.
withWait :: Bool -> WatchLine -> WatchLine
withWait on line =
    WatchLine {numbers = line.numbers, since = line.since, waiting = on, bound = line.bound, wake = line.wake}


-- | The line with @--bound@ read.
withBound :: Seconds -> WatchLine -> WatchLine
withBound value line =
    WatchLine {numbers = line.numbers, since = line.since, waiting = line.waiting, bound = Just value, wake = line.wake}


-- | The line with @--wake@ read.
withWake :: WakeRule -> WatchLine -> WatchLine
withWake value line =
    WatchLine
        { numbers = line.numbers
        , since = line.since
        , waiting = line.waiting
        , bound = line.bound
        , wake = Just value
        }


-- | @N...@: each number through the shared pull number parser, refused
-- in the parser's words, which name @N@.
numbersArgument :: Arg WatchLine
numbersArgument =
    Arg
        { argValue = \raw line -> (`numbered` line) <$> parsePullNumberRaw raw
        , argType = "[N...]"
        , argRequire = False
        }


-- | The wait mode at the line's end, the first clause that fits winning:
-- @--wait@ read, a wait with its bound, if given, and its rule
-- (@decisions@ when none was given); neither @--bound@ nor @--wake@
-- read, one poll; else a refusal naming the flag read and @--wait@,
-- which it needs.
waitModeOf :: WatchLine -> Either String WaitMode
waitModeOf line = case (line.waiting, line.bound, line.wake) of
    (True, bound, wake) -> Right $ WaitFor WaitSettings {bound, wake = fromMaybe DecisionsOnly wake}
    (False, Nothing, Nothing) -> Right PollOnce
    (False, Just _, Nothing) -> Left "--bound needs --wait: add it"
    (False, Nothing, Just _) -> Left "--wake needs --wait: add it"
    (False, Just _, Just _) -> Left "--bound and --wake need --wait: add it"


-- | @--since@'s value, the first clause that fits winning: RFC 3339 at
-- @UTCTime@ (@2026-12-19T03:00:00Z@, a fraction of a second allowed);
-- else at @ZonedTime@ read as UTC (@2026-12-19T03:00:00+05:00@ is
-- 2026-12-18T22:00:00Z); else refused, naming the two forms, since a
-- bare date or a time without a zone would be a guess.
parseSince :: Parse UTCTime
parseSince raw
    | Just time <- iso8601ParseM raw :: Maybe UTCTime = Right time
    | Just zoned <- iso8601ParseM raw :: Maybe ZonedTime = Right $ zonedTimeToUTC zoned
    | otherwise = Left $ "TIME is RFC 3339 with a zone, " <> sinceForms <> ", not " <> raw


-- | @--wake@'s value: one of the two spellings.
parseWake :: Parse WakeRule
parseWake raw = case parseWakeRule $ T.pack raw of
    Just rule -> Right rule
    Nothing ->
        Left $
            "RULE is "
                <> T.unpack (wakeRuleName DecisionsOnly)
                <> " or "
                <> T.unpack (wakeRuleName EveryEvent)
                <> ", not "
                <> raw


-- | The state file @watch@ keeps, as the help names it; the suite ties
-- it to the path rule 'AgentSessionTools.Watch.State.watchStateFile'.
watchStateFileHelp :: String
watchStateFileHelp = "watch/<pr>.json"


-- | The requests one @watch@ run makes with one pull request named and
-- one poll: 'getActivityRequests'. Each further watched pull request
-- adds one per poll, each further page of a connection one; no number
-- given adds the search, one request per 100 open pull requests;
-- @--wait@ repeats the poll.
watchRequests :: Int
watchRequests = getActivityRequests


-- | @watch@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Watch.Types.watchExit' ranges over; the reads'
-- failures (GitHub, the state file) end in 2 and 6, which every command
-- can return.
watchExitHelp :: [(Exit, String)]
watchExitHelp =
    [ (Done, "the report printed (the news, nothing new, a wait its event ended, or a wait with nothing open)")
    , (NotFinished, "the bound elapsed first (the held news printed, the state saved; call again)")
    ]
