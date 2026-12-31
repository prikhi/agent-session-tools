{- | The @watch@ spec: its summary and its help, cut to what it prints, its
next line, when to run it, its cost, its page, its flags, its exits and
its state file (the wake rules, the first window's length, the body's
cut in text and how to call a wait are on the page), its one exit list,
its request count, and its state file as the help names it
('watchStateFileHelp'). The
choices here: the numbers are the spec's rest argument (watch has no
positional one), zero or more, each through the shared pull number
parser; @--since TIME@ is RFC 3339 with a zone (@Z@ or an offset),
through the shared @--since@ parse ("AgentSessionTools.Cli.Internal.Spec");
@--bound@ goes through the bound rule every wait shares (at most
'AgentSessionTools.Cli.Internal.Spec.longestBound'); @--bound@ or
@--wake@ without @--wait@ is refused, naming @--wait@.
-}
module AgentSessionTools.Cli.Watch
    ( watch
    , watchRequests
    , watchStateFileHelp
    , watchExitHelp
    ) where

import Data.Maybe (fromMaybe)
import Data.Time (UTCTime)
import System.Console.CmdArgs.Explicit (Arg (..))

import Data.Text qualified as T

import AgentSessionTools.Cli.Internal.PullNumber (parsePullNumberRaw)
import AgentSessionTools.Cli.Internal.Spec
    ( Node
    , Parse
    , Spec (..)
    , boundHelp
    , leaf
    , pageLine
    , parseBoundFlag
    , parseSince
    , sinceForms
    , switch
    , valued
    )
import AgentSessionTools.Cli.Types (Command (..), WatchOptions (..))
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Effect.Activity (getActivityRequests)
import AgentSessionTools.GitHub.Types (PullNumber, Seconds)
import AgentSessionTools.Page.Types (UsePage (..))
import AgentSessionTools.Watch.Types
    ( WaitMode (..)
    , WaitSettings (..)
    , WakeRule (..)
    , parseWakeRule
    , wakeRuleName
    )


-- | @watch [N...] [--since TIME] [--wait [--bound SECS] [--wake all|decisions]]@.
watch :: Node
watch =
    leaf
        Spec
            { name = "watch"
            , summary = "Print what changed on pull requests N, or on yours by default"
            , help =
                "Print what changed on the pull requests N... (none given: the logged-in user's open pull "
                    <> "requests of this repository) since each one's last poll, or over a fixed window back on its "
                    <> "first: OK (WARN on the bound), then per pull request one line per item in time order "
                    <> "(comment, edited, review, line, thread, head, checks, mergeable, behind, closed, merged, "
                    <> "reopened), and pr update N after a behind item or a mergeable item reading CONFLICTING, and "
                    <> "pr finish N after a merged item. Run "
                    <> "it after a push, before a reply, or instead of polling by hand. A poll costs one request per "
                    <> "pull request, one more per further 100 items of one pull request, and with no N one per 100 "
                    <> "open pull requests for the search; the "
                    <> "figure below is one pull request polled once. Its docs/use page is "
                    <> pageLine ThreadsChecksAndWatchPage "What a first poll prints" "watch"
            , exits = watchExitHelp
            , requests = watchRequests
            , stateFiles = watchStateFileHelp
            , start = startLine
            , flags =
                [ valued
                    ["since"]
                    "TIME"
                    ( "Widen the window back to TIME, RFC 3339 with a zone ("
                        <> sinceForms
                        <> "); a later TIME changes nothing"
                    )
                    parseSince
                    withSinceFlag
                , switch
                    ["wait"]
                    ( "Poll every [watch] poll-seconds until an item not yet reported wakes the wait, nothing "
                        <> "watched is open, or the bound elapses (exit 4; call again)"
                    )
                    withWait
                , valued
                    ["bound"]
                    "SECS"
                    (boundHelp "watch" "How to call a wait under the harness's tool timeout" <> "; needs --wait")
                    parseBoundFlag
                    withBound
                , valued
                    ["wake"]
                    "RULE"
                    ( decisions
                        <> " (the default) or "
                        <> everyEvent
                        <> "; needs --wait; only required checks are watched; what each wakes on: section \"The wake "
                        <> "rules\""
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


-- | The line with @--wait@ set to the switch's value.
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


-- | The wait mode at the line's end.
-- With @--wait@ read, a wait with its bound, if given, and its rule
-- (@decisions@ when none was given). With none of the three flags read,
-- one poll. With @--bound@ read alone, a refusal naming it and @--wait@,
-- which it needs. With @--wake@ read alone, the same refusal for
-- @--wake@. With both read, one refusal naming both and @--wait@.
waitModeOf :: WatchLine -> Either String WaitMode
waitModeOf line = case (line.waiting, line.bound, line.wake) of
    (True, bound, wake) -> Right $ WaitFor WaitSettings {bound, wake = fromMaybe DecisionsOnly wake}
    (False, Nothing, Nothing) -> Right PollOnce
    (False, Just _, Nothing) -> Left "--bound needs --wait: add it"
    (False, Nothing, Just _) -> Left "--wake needs --wait: add it"
    (False, Just _, Just _) -> Left "--bound and --wake need --wait: add it"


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


-- | The state file @watch@ keeps, as the help names it;
-- 'AgentSessionTools.Watch.State.watchStateFile' builds its path.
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
-- 'AgentSessionTools.Watch.Types.watchExit' maps a report to; the reads'
-- failures (GitHub, the state file) end in 2 and 6, which every command
-- can return.
watchExitHelp :: [(Exit, String)]
watchExitHelp =
    [ (Done, "the report printed")
    ,
        ( NotFinished
        , "the bound elapsed first (the news that did not wake the wait printed, the state saved; call again)"
        )
    ]
