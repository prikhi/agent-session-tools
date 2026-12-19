{- | The @watch@ spec: its help, its one exit list and its request count.
The suite ties the exit list to the report's exit function and to the
exits the report produces, the request count to the fakes' call count,
and the help's state file to the path rule. The choices here: the
numbers are the rest arguments, zero or more, each through the shared
pull number parser; @--since TIME@ is RFC 3339 with a zone (@Z@ or an
offset), through @time@'s ISO 8601 parser at @UTCTime@ then at
@ZonedTime@; @--bound@ goes through the bound rule every wait shares;
@--bound@ or @--wake@ without @--wait@ is refused naming @--wait@.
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
import AgentSessionTools.Cli.Internal.Spec (Node, Parse, Spec (..), leaf, parseBoundFlag, switch, valued)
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
    , wakeRuleName
    )


-- | @watch [N...] [--since TIME] [--wait [--bound SECS] [--wake all|decisions]]@.
watch :: Node
watch =
    leaf
        Spec
            { name = "watch"
            , help =
                "Run it after a push, before a reply, or instead of polling by hand. Print what changed on the "
                    <> "pull requests N... (none given: the signed-in user's open pull requests) since each one's "
                    <> "last poll, "
                    <> show firstWindowHours
                    <> " hours back on its first poll, or since TIME (--since; RFC 3339 with a zone, "
                    <> "2026-12-19T03:00:00Z or 2026-12-19T03:00:00+05:00): a verdict first, then per pull request "
                    <> "a '== #N TITLE' heading and one line per item in time order (a new comment, a comment a "
                    <> "login in the profile's [watch] bots edited, a review, a line comment, a thread resolved or "
                    <> "unresolved, the head moved, the required checks' summary, the mergeable value, closed, "
                    <> "merged, reopened), a body as an indented block cut to "
                    <> show bodyCutLength
                    <> " characters (whole under --json); each item prints once, marked in the state file. --wait "
                    <> "polls every poll-seconds of the profile's [watch] table until an item wakes it or the bound "
                    <> "elapses: --wake "
                    <> decisions
                    <> " (the default) ends the wait on a review approving or requesting changes, the required "
                    <> "checks all passing or any red, a conflict, a close or a merge; --wake "
                    <> everyEvent
                    <> " ends it on any item; news that did not wake it is held and printed with the report that "
                    <> "ends the wait. 1 request per watched pull request per poll, plus 1 per 100 open pull "
                    <> "requests when no number is given; --wait repeats the poll every poll-seconds."
            , exits = watchExitHelp
            , requests = watchRequests
            , stateFiles = watchStateFileHelp
            , start = startLine
            , flags =
                [ valued
                    ["since"]
                    "TIME"
                    "Start every window here: RFC 3339 with a zone, 2026-12-19T03:00:00Z or 2026-12-19T03:00:00+05:00"
                    parseSince
                    withSince
                , switch ["wait"] "Poll until an item wakes the wait or the bound elapses (exit 4; call again)" withWait
                , valued
                    ["bound"]
                    "SECS"
                    ( "With --wait: report after this many seconds instead of the profile's bound-seconds, exit 4; "
                        <> "under "
                        <> show harnessCeiling.unSeconds
                        <> " (the harness's ceiling on one foreground command), else refused as a usage error, exit 2"
                    )
                    parseBoundFlag
                    withBound
                , valued
                    ["wake"]
                    "RULE"
                    ( "With --wait: which items end the wait, "
                        <> decisions
                        <> " (a review approving or requesting changes, the required checks all passing or any red, "
                        <> "a conflict, a close, a merge) or "
                        <> everyEvent
                        <> " (any item)"
                    )
                    parseWake
                    withWake
                ]
            , arguments = ([], Just numbersArgument)
            , finish = \_ line -> do
                mode <- waitModeOf line
                Right $ Watch WatchOptions {numbers = line.numbers, since = line.since, wait = mode}
            }
  where
    decisions = T.unpack $ wakeRuleName DecisionsOnly
    everyEvent = T.unpack $ wakeRuleName EveryEvent


-- | A @watch@ line so far; the setters below build it whole, since its
-- field names are 'WatchOptions''s too.
data WatchLine = WatchLine
    { numbers :: [PullNumber]
    -- ^ The numbers read, in order.
    , since :: Maybe UTCTime
    -- ^ @--since TIME@, once read.
    , wait :: Bool
    -- ^ Whether @--wait@ was read.
    , bound :: Maybe Seconds
    -- ^ @--bound SECS@, once read.
    , wake :: Maybe WakeRule
    -- ^ @--wake RULE@, once read.
    }


-- | Before any argument: no number, no window, one poll.
startLine :: WatchLine
startLine = WatchLine {numbers = [], since = Nothing, wait = False, bound = Nothing, wake = Nothing}


-- | The line with one more number read.
numbered :: PullNumber -> WatchLine -> WatchLine
numbered number line =
    WatchLine
        { numbers = line.numbers <> [number]
        , since = line.since
        , wait = line.wait
        , bound = line.bound
        , wake = line.wake
        }


-- | The line with @--since@ read.
withSince :: UTCTime -> WatchLine -> WatchLine
withSince value line =
    WatchLine {numbers = line.numbers, since = Just value, wait = line.wait, bound = line.bound, wake = line.wake}


-- | The line with @--wait@ read, or unread.
withWait :: Bool -> WatchLine -> WatchLine
withWait on line =
    WatchLine {numbers = line.numbers, since = line.since, wait = on, bound = line.bound, wake = line.wake}


-- | The line with @--bound@ read.
withBound :: Seconds -> WatchLine -> WatchLine
withBound value line =
    WatchLine {numbers = line.numbers, since = line.since, wait = line.wait, bound = Just value, wake = line.wake}


-- | The line with @--wake@ read.
withWake :: WakeRule -> WatchLine -> WatchLine
withWake value line =
    WatchLine {numbers = line.numbers, since = line.since, wait = line.wait, bound = line.bound, wake = Just value}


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
-- @--wait@ with its bound and rule (@decisions@ when none was given);
-- neither @--bound@ nor @--wake@ without it, one poll; else a refusal
-- naming @--wait@, which the two flags shape.
waitModeOf :: WatchLine -> Either String WaitMode
waitModeOf line = case (line.wait, line.bound, line.wake) of
    (True, bound, wake) -> Right $ WaitFor WaitSettings {bound, wake = fromMaybe DecisionsOnly wake}
    (False, Nothing, Nothing) -> Right PollOnce
    (False, _, _) -> Left "--bound and --wake shape a wait: give --wait with them"


-- | @--since@'s value: RFC 3339 at @UTCTime@ (@2026-12-19T03:00:00Z@, a
-- fraction of a second allowed), else at @ZonedTime@
-- (@2026-12-19T03:00:00+05:00@) read as UTC; a bare date or a time with
-- no zone is refused naming the two forms, since a time without a zone
-- would be a guess.
parseSince :: Parse UTCTime
parseSince raw = case iso8601ParseM raw of
    Just utc -> Right utc
    Nothing -> case iso8601ParseM raw :: Maybe ZonedTime of
        Just zoned -> Right $ zonedTimeToUTC zoned
        Nothing -> Left $ "TIME is RFC 3339 with a zone, 2026-12-19T03:00:00Z or 2026-12-19T03:00:00+05:00, not " <> raw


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
-- adds one per poll; no number given adds the search, one request per
-- 100 open pull requests; @--wait@ repeats the poll.
watchRequests :: Int
watchRequests = getActivityRequests


-- | @watch@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Watch.Types.watchExit' ranges over; the read's
-- failures end in 2 and 6, which every command can return.
watchExitHelp :: [(Exit, String)]
watchExitHelp =
    [ (Done, "the report printed: the news, or nothing new; a wait that ended on its event")
    ,
        ( NotFinished
        , "the wait's bound elapsed before the event asked for; the held news printed, the state saved; call again"
        )
    ]
