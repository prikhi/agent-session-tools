{- | The @threads@ spec: its summary, its help, its one exit list and its
request count.
@N@ goes through the shared pull number argument
("AgentSessionTools.Cli.Internal.PullNumber"), whose refusal names @N@.
-}
module AgentSessionTools.Cli.Threads
    ( threads
    , threadsRequests
    , threadsExitHelp
    ) where

import AgentSessionTools.Cli.Internal.PullNumber (numberArgument, numberOf)
import AgentSessionTools.Cli.Internal.Spec (Node, Spec (..), leaf, pageLine, switch)
import AgentSessionTools.Cli.Types (Command (..), ThreadsOptions (..))
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.GitHub.Effect.Activity (getConversationRequests)
import AgentSessionTools.GitHub.Types (PullNumber)
import AgentSessionTools.Page.Types (UsePage (..))
import AgentSessionTools.Threads.Types (ThreadSelection (..))


-- | @threads N [--unresolved]@.
threads :: Node
threads =
    leaf
        Spec
            { name = "threads"
            , summary = "Print every thread, review and comment of a pull request, whole"
            , help =
                "Run it before any reply or fix on pull request N, so the reply or the fix "
                    <> "answers each thread's last reply, not its root. Print every review "
                    <> "thread whole: its file and line, resolved (by whom, when GitHub names "
                    <> "the resolver) or unresolved, and outdated "
                    <> "when its line moved under a later push, then its root and every reply "
                    <> "in order; then the review bodies with their states; then the "
                    <> "conversation comments; each list oldest first. --unresolved prints only "
                    <> "the threads not marked resolved. Each further page of 100 threads, 100 "
                    <> "reviews or 100 comments adds one request to the requests per run. Its docs/use page is "
                    <> pageLine ThreadsChecksAndWatchPage "One session, start to end" "threads"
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
            , arguments = ([numberArgument numbered], Nothing)
            , finish = \_ line ->
                (\number -> Threads ThreadsOptions {number, selection = line.selection})
                    <$> numberOf line.number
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


-- | The line with @N@ read.
numbered :: PullNumber -> ThreadsLine -> ThreadsLine
numbered number line = ThreadsLine {number = Just number, selection = line.selection}


-- | The requests one @threads@ run makes: 'getConversationRequests', one
-- request while no connection runs past its first page of 100.
threadsRequests :: Int
threadsRequests = getConversationRequests


-- | @threads@'s exits with what each means here: the one list, which
-- 'AgentSessionTools.Threads.threadsExit' maps a report to; the read's
-- failures end in 2 and 6, which every command can return.
threadsExitHelp :: [(Exit, String)]
threadsExitHelp = [(Done, "the report printed")]
