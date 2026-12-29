{- | @page@ on the fake disk, which holds a short page under a data
directory: a command with a page printed whole (the report and its
golden, the text form equal to the file's text); the two refusals with
their exit and their stop lines, a command with no page (its own help
next) and a word no command of the program's listing has (the program's
help next), and every refusal's next command parsed as a command line of
the program; a page missing from the data directory with its exit and
its stop line naming the path; the request count; and the exit list tied
to 'pageExit' and 'pageRefusalExit' both ways. Last, the shipped page
read through the real 'getDataDir' (cabal's, which a test run points at
the package's source: observed, through this case passing in the dev
shell and in the flake's check phase, with no Cabal page read for it)
and the real 'Files' interpreter, against the file in the working
directory. The table's own cases, which read
"AgentSessionTools.Page.Internal.Table", are
"AgentSessionTools.Page.DecisionsTest"'s.

Coverage gap: the wiring's own calls ("Console.AgentSessionTools.Command.Page"),
its @getDataDir@, which an installed binary resolves to the data
directory of its install, and its 'programWords', which this file passes
itself, are outside the suite's reach (no test imports a wiring module);
their receipt is runs of the built binary at the close: @nix build@, then
@result/bin/agent-session-tools page watch@ printing the page and
@result/bin/agent-session-tools page nope@ stopping with
@agent-session-tools --help@ next.
-}
module AgentSessionTools.PageTest
    ( tests
    ) where

import Control.Monad (forM_)
import Data.List (nub, stripPrefix)
import Effectful (runEff, runPureEff)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

import Data.ByteString qualified as BS
import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Assert (assertContains, assertLeft, assertPlainAscii, assertRight)
import AgentSessionTools.Cli (parseArgv, programWords)
import AgentSessionTools.Cli.Page (pageExitHelp, pageRequests)
import AgentSessionTools.Cli.Types (Parsed (..))
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Fake (World (..), emptyWorld, isGitHubCall, runFake, runFilesFake)
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), runFilesIO)
import AgentSessionTools.GitHub.Types (NextCommand (..))
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Page
    ( CommandWord (..)
    , NoPageReason (..)
    , PageError (..)
    , PageInput (..)
    , PageRefusal (..)
    , PageReport (..)
    , UsePage (..)
    , page
    , pageErrorExit
    , pageExit
    , pageRefusalExit
    )
import AgentSessionTools.Render (Stop (..), pageRefusalStop, pageStop, renderPage, renderStop)
import Paths_agent_session_tools (getDataDir)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Page"
        [ testCase "a command with a page prints it whole: its word, its page and the file's text" $ do
            (answer, calls) <- runOn world "watch"
            report <- assertRight =<< assertRight answer
            report @?= watchReport
            assertGolden "page.json" report
            renderPage report @?= pageText
            filter isGitHubCall calls @?= []
            pageRequests @?= 0
        , testCase "a command with no page is refused, exit 3, naming the commands with one and its help next" $ do
            (answer, calls) <- runOn world "doctor"
            refusal <- assertLeft =<< assertRight answer
            refusal @?= PageRefusal {command = CommandWord "doctor", reason = CommandWithoutPage}
            pageRefusalExit refusal @?= Refused
            calls @?= []
            let stop = pageRefusalStop refusal
            stop.next @?= Just (NextCommand "agent-session-tools doctor --help")
            let line = renderStop stop
            assertPlainAscii line
            assertContains "agent-session-tools: page: no docs/use page for doctor (COMMAND)" line
            assertContains "the commands with one are scan, gate, ps, threads, checks and watch" line
            assertContains "doctor --help lists doctor's flags, its exits, its request count and its state files." line
        , testCase "a word no command has, a leaf's word among them, is refused naming the program's help next" $
            forM_ ["nope", "status"] $ \word -> do
                (answer, calls) <- runOn world word
                refusal <- assertLeft =<< assertRight answer
                refusal @?= PageRefusal {command = CommandWord $ T.pack word, reason = NotACommand}
                pageRefusalExit refusal @?= Refused
                calls @?= []
                let stop = pageRefusalStop refusal
                stop.next @?= Just (NextCommand "agent-session-tools --help")
                let line = renderStop stop
                assertPlainAscii line
                assertContains ("agent-session-tools: page: no command " <> T.pack word <> " (COMMAND)") line
                assertContains "the commands with a page are scan, gate, ps, threads, checks and watch" line
                assertContains "and the program's help lists every command." line
        , testCase
            ( "each refusal's next command parses as a command line of the program: a word no command has, a"
                <> " leaf's word, a command with no page"
            )
            $ forM_ ["nope", "status", "doctor"]
            $ \word -> do
                (answer, _) <- runOn world word
                refusal <- assertLeft =<< assertRight answer
                next <- maybe (assertFailure $ word <> ": no next command") pure (pageRefusalStop refusal).next
                case words <$> stripPrefix "agent-session-tools " (T.unpack next.unNextCommand) of
                    Nothing -> assertFailure $ word <> ": the next command names another program: " <> show next
                    Just argv -> case parseArgv argv of
                        Right (ShowText _) -> pure ()
                        other -> assertFailure $ word <> ": " <> show next <> " prints no help: " <> show other
        , testCase "a page missing from the data directory stops, exit 6, its path the stop line's site" $ do
            (answer, _) <- runOn emptyWorld "scan"
            failure <- assertLeft answer
            failure @?= PageUnread FileFailure {path = dataDir <> "/docs/use/scan.md", problem = Missing}
            pageErrorExit failure @?= Unreachable
            let stop = pageStop failure
            assertContains "agent-session-tools: page: the page could not be read (/data/docs/use/scan.md)" $
                renderStop stop
            stop.next @?= Nothing
        , testCase "the exit list of page's help is the one its report and its refusal end with, both ways" $
            nub [pageExit watchReport, pageRefusalExit doctorRefusal] @?= map fst pageExitHelp
        , testCase "the shipped page is read through the real data directory and the real disk, as the file is" $ do
            shippedDir <- getDataDir
            answer <-
                runEff $
                    runFilesIO $
                        page PageInput {command = CommandWord "gate", commands = programWords, dataDir = shippedDir}
            report <- assertRight =<< assertRight answer
            onDisk <- BS.readFile "docs/use/gate-and-ps.md"
            report.text @?= TE.decodeUtf8 onDisk
            report.page @?= GateAndPsPage
        ]
  where
    dataDir = "/data"
    pageText = "# Using watch\n\nOne session, start to end.\n"
    world = emptyWorld {disk = Map.singleton (dataDir <> "/docs/use/threads-checks-and-watch.md") pageBytes}
    pageBytes = TE.encodeUtf8 pageText
    watchReport = PageReport {command = CommandWord "watch", page = ThreadsChecksAndWatchPage, text = pageText}
    doctorRefusal = PageRefusal {command = CommandWord "doctor", reason = CommandWithoutPage}
    runOn held word = do
        let input = PageInput {command = CommandWord $ T.pack word, commands = programWords, dataDir}
            (answer, _, calls) = runPureEff $ runFake held $ runFilesFake $ page input
        pure (answer, calls)
