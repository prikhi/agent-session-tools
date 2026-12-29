{- | @page@ on the fake disk, which holds a short page under a data
directory: a command with a page printed whole (the report and its
golden, the text form the file's text), every word of the table to its
page by enumeration, a word with no page refused with its exit and its
stop line (the commands with a page, the command's own help next), a
page missing from the data directory with its exit and its stop line
naming the path, the request count, and the exit list tied to
'pageExit' and 'pageRefusalExit' both ways. Then the table against the
tree: every page the table names is a file under @docs/use/@ (a page on
'pagesNotYetLanded' passes while missing and fails once it lands), every
file there is the page of a command, every page constructor is in the
table, and every word of the table is a top-level command of the
program. Last, the shipped page read through the real 'getDataDir'
(cabal's, which a test run points at the package's source) and the real
'Files' interpreter, against the file in the working directory.

Coverage gap: the wiring's own call of @getDataDir@
("Console.AgentSessionTools.Command.Page"), which an installed binary
resolves to the data directory of its install, is outside the suite's
reach (no test imports a wiring module); its receipt is one run of the
built binary at the close: @nix build@, then
@result/bin/agent-session-tools page watch@ printing the page.
-}
module AgentSessionTools.PageTest
    ( tests
    ) where

import Data.List (isSuffixOf, nub, sort)
import Effectful (runEff, runPureEff)
import System.Directory (listDirectory)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.ByteString qualified as BS
import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Assert (assertContains, assertLeft, assertPlainAscii, assertRight)
import AgentSessionTools.Cli.Page (pageExitHelp, pageRequests)
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Fake (World (..), emptyWorld, isGitHubCall, runFake, runFilesFake)
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), runFilesIO)
import AgentSessionTools.GitHub.Types (NextCommand (..))
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.HelpText (programCommands)
import AgentSessionTools.Page
    ( CommandWord (..)
    , PageError (..)
    , PageInput (..)
    , PageRefusal (..)
    , PageReport (..)
    , UsePage (..)
    , page
    , pageErrorExit
    , pageExit
    , pageRefusalExit
    , pageTable
    , usePageFile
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
        , testCase "every word of the table names its page, read from that page's file under the data directory" $
            mapM_
                ( \(word, expected) -> do
                    let held = emptyWorld {disk = Map.singleton (dataDir <> "/" <> usePageFile expected) "page"}
                    (answer, _) <- runOn held $ T.unpack word.unCommandWord
                    report <- assertRight =<< assertRight answer
                    assertEqual (T.unpack word.unCommandWord) expected report.page
                )
                pageTable
        , testCase "a word with no page is refused, exit 3, naming the commands with one and the help next" $ do
            (answer, calls) <- runOn world "doctor"
            refusal <- assertLeft =<< assertRight answer
            refusal @?= NoPageFor (CommandWord "doctor")
            pageRefusalExit refusal @?= Refused
            calls @?= []
            let stop = pageRefusalStop refusal
            stop.next @?= Just (NextCommand "agent-session-tools doctor --help")
            let line = renderStop stop
            assertPlainAscii line
            assertContains "agent-session-tools: page: no docs/use page for doctor (COMMAND)" line
            assertContains "the commands with one are scan, gate, ps, threads, checks and watch" line
            assertContains "doctor --help holds doctor's contract." line
        , testCase "a page missing from the data directory stops, exit 6, its path the stop line's site" $ do
            (answer, _) <- runOn emptyWorld "scan"
            failure <- assertLeft answer
            failure @?= PageUnread FileFailure {path = dataDir <> "/docs/use/scan.md", problem = Missing}
            pageErrorExit failure @?= Unreachable
            let stop = pageStop failure
            assertContains "agent-session-tools: page: the page could not be read (/data/docs/use/scan.md)" $
                renderStop stop
            stop.next @?= Nothing
        , testCase "the exits page lists are the ones its report and its refusal end with, both ways" $
            nub [pageExit watchReport, pageRefusalExit (NoPageFor $ CommandWord "doctor")] @?= map fst pageExitHelp
        , testCase "the table and the tree: every page it names is under docs/use, every page there is a command's" $ do
            shipped <- sort . map ("docs/use/" <>) . filter (".md" `isSuffixOf`) <$> listDirectory "docs/use"
            tableProblems shipped @?= []
        , testCase "the table's problems are found: a page not shipped, a file no command names, a page landed" $ do
            let named = nub $ map (usePageFile . snd) pageTable
            tableProblems (named <> ["docs/use/other.md"])
                @?= ["docs/use/other.md is shipped and the page of no command"]
                    <> [ T.pack landed <> " is shipped now: remove it from pagesNotYetLanded"
                       | landed <- pagesNotYetLanded
                       ]
            tableProblems []
                @?= [ T.pack missing <> " is named by the table and not shipped"
                    | missing <- named
                    , missing `notElem` pagesNotYetLanded
                    ]
        , testCase "every page the tool ships is in the table, and every word of it is a command of the program" $ do
            [usePage | usePage <- [minBound .. maxBound], usePage `notElem` map snd pageTable] @?= []
            let topLevel = nub [commandWord | commandWord : _ <- programCommands]
            [word | (CommandWord word, _) <- pageTable, T.unpack word `notElem` topLevel] @?= []
        , testCase "the shipped page is read through the real data directory and the real disk, as the file is" $ do
            shippedDir <- getDataDir
            answer <- runEff $ runFilesIO $ page PageInput {command = CommandWord "gate", dataDir = shippedDir}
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
    runOn held word = do
        let input = PageInput {command = CommandWord $ T.pack word, dataDir}
            (answer, _, calls) = runPureEff $ runFake held $ runFilesFake $ page input
        pure (answer, calls)


-- | The pages the table names whose file this tree does not hold yet,
-- since another change writes them: each passes while its file is
-- missing and fails once it lands, so the entry comes off with the
-- landing (the form of @knownLongLines@ in @ModuleRulesTest@).
pagesNotYetLanded :: [FilePath]
pagesNotYetLanded = ["docs/use/threads-checks-and-watch.md", "docs/use/scan.md"]


-- | Why the table and the shipped pages disagree, given the files under
-- @docs/use/@: a page the table names that is not shipped (and not on
-- 'pagesNotYetLanded'), a shipped file no command's word names, a page
-- on that list that has landed, and a page on it the table does not name.
tableProblems :: [FilePath] -> [T.Text]
tableProblems shipped =
    [ T.pack named <> " is named by the table and not shipped"
    | named <- targets
    , named `notElem` shipped
    , named `notElem` pagesNotYetLanded
    ]
        <> [T.pack file <> " is shipped and the page of no command" | file <- shipped, file `notElem` targets]
        <> [ T.pack landed <> " is shipped now: remove it from pagesNotYetLanded"
           | landed <- pagesNotYetLanded
           , landed `elem` shipped
           ]
        <> [ T.pack pending <> " is not a page the table names"
           | pending <- pagesNotYetLanded
           , pending `notElem` targets
           ]
  where
    targets = nub $ map (usePageFile . snd) pageTable
