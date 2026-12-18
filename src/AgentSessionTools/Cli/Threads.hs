{- | The @threads@ spec: its help, its one exit list and its request count.
The suite ties the exit list to the report's exit function and to the
exits the report produces, and the request count to the fake's call
count. The one choice here: @N@ goes through 'readDecimal', then
'parsePullNumber'. A refusal is the message of 'parsePullNumberRaw', which
names @N@. A dash-led @N@ such as @-1@ reaches them only after @--@, since
cmdargs reads a dash-led word as a flag first.
-}
module AgentSessionTools.Cli.Threads
    ( threads
    , threadsRequests
    , threadsExitHelp
    ) where

import System.Console.CmdArgs.Explicit (Arg (..))

import Data.Text qualified as T

import AgentSessionTools.Cli.Internal.Spec (Node, Parse, Spec (..), leaf, switch)
import AgentSessionTools.Cli.Types (Command (..), ThreadsOptions (..))
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Effect.Activity (getConversationRequests)
import AgentSessionTools.GitHub.Types (PullNumber, parsePullNumber)
import AgentSessionTools.Text (readDecimal)
import AgentSessionTools.Threads.Types (ThreadSelection (..))


-- | @threads N [--unresolved]@.
threads :: Node
threads =
    leaf
        Spec
            { name = "threads"
            , help =
                "Run it before any reply or fix on pull request N, so the reply or the fix "
                    <> "answers each thread's last reply, not its root. Print every review "
                    <> "thread whole: its file and line, resolved or unresolved, and outdated "
                    <> "when its line moved under a later push, then its root and every reply "
                    <> "in order; then the review bodies with their states; then the "
                    <> "conversation comments; each list oldest first. --unresolved prints only "
                    <> "the threads not marked resolved. Each further page of 100 threads, 100 "
                    <> "reviews or 100 comments adds one request to the requests per run."
            , exits = threadsExitHelp
            , requests = threadsRequests
            , stateFiles = "none"
            , start = startLine
            , flags =
                [ switch
                    ["unresolved"]
                    "Print only the threads not marked resolved; the reviews and the comments stay"
                    $ \on line ->
                        ThreadsLine
                            { number = line.number
                            , selection = if on then UnresolvedThreads else EveryThread
                            }
                ]
            , arguments = ([numberArgument], Nothing)
            , finish = \_ line ->
                (\number -> Threads ThreadsOptions {number, selection = line.selection})
                    <$> numberOf line
            }


-- | A @threads@ command's line so far.
data ThreadsLine = ThreadsLine
    { number :: Maybe PullNumber
    -- ^ @N@, once read.
    , selection :: ThreadSelection
    -- ^ Every thread, or the unresolved ones once @--unresolved@ is read.
    }


-- | Before any argument: every thread.
startLine :: ThreadsLine
startLine = ThreadsLine {number = Nothing, selection = EveryThread}


-- | The requests one @threads@ run makes: 'getConversationRequests', one
-- request while no connection runs past its first page of 100.
threadsRequests :: Int
threadsRequests = getConversationRequests


-- | @threads@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Threads.threadsExit' ranges over; the read's
-- failures end in 2 and 6, which every command can return.
threadsExitHelp :: [(Exit, String)]
threadsExitHelp = [(Done, "the report printed")]


-- | @N@, through the pull number's parser. Not required at cmdargs'
-- level: cmdargs checks a required argument before it honours @--help@,
-- and in its own words; 'numberOf' requires it at the line's end instead.
numberArgument :: Arg ThreadsLine
numberArgument =
    Arg
        { argValue = \raw line ->
            (\number -> ThreadsLine {number = Just number, selection = line.selection})
                <$> parsePullNumberRaw raw
        , argType = "N"
        , argRequire = False
        }


-- | A pull number from the command line: decimal digits through
-- 'readDecimal' (which refuses a sign, a space, a letter and a number
-- past 'Int'), then 'parsePullNumber' (1 or more); refused in the
-- parser's words, which name @N@ and carry the value. From @7@ it is
-- pull request 7; @0@, @x@ and @-1@ after @--@ are refused.
parsePullNumberRaw :: Parse PullNumber
parsePullNumberRaw raw = case readDecimal (T.pack raw) >>= parsePullNumber of
    Just number -> Right number
    Nothing -> Left $ "N is a pull request's number, 1 or more, not " <> raw


-- | The number, which @threads@ needs.
numberOf :: ThreadsLine -> Either String PullNumber
numberOf line = maybe (Left "give N, the pull request's number") Right line.number
