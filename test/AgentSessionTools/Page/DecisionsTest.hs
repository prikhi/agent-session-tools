{- | The decisions of @page@ ("AgentSessionTools.Page.Internal.Table")
and what holds them to the tree, named under @Page.@ so the
Internal-module fence admits its imports: every word of the table to its
page, read from that page's file through 'page' on the fake disk;
'pageFor' clause by clause and in order; the table against the files
under @docs/use/@ both ways ('pagesNotYetLanded'); every page
constructor in the table and every word of it a top-level command; every
help's page line naming a @## @ heading of the page it names, and its
word's page that file; and every help whose command has a page naming
it, but those on 'pagelessHelps'. Each tie has its positive control. The
pages are read from @docs/use/@ in the working directory, as the suite
reads its fixtures, and the helps from the program's own @--help@
("AgentSessionTools.HelpText").
-}
module AgentSessionTools.Page.DecisionsTest
    ( tests
    ) where

import Control.Monad (forM, guard)
import Data.Either (isRight)
import Data.List (isSuffixOf, nub, sort)
import Data.Maybe (listToMaybe)
import Data.Text (Text)
import Effectful (runPureEff)
import System.Directory (listDirectory)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Data.Text.IO qualified as T

import AgentSessionTools.Assert (assertRight)
import AgentSessionTools.Fake (World (..), emptyWorld, runFake, runFilesFake)
import AgentSessionTools.HelpText (helpOf, programCommands)
import AgentSessionTools.Page (CommandWord (..), NoPageReason (..), PageInput (..), PageReport (..), UsePage (..), page)
import AgentSessionTools.Page.Internal.Table (pageFor, pageTable)
import AgentSessionTools.Page.Types (usePageFile)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Page decisions"
        [ testCase "every word of the table names its page, read from that page's file under the data directory" $
            mapM_
                ( \(word, expected) -> do
                    let held = emptyWorld {disk = Map.singleton ("/data/" <> usePageFile expected) "page"}
                        input = PageInput {command = word, commands = listed, dataDir = "/data"}
                        (answer, _, _) = runPureEff $ runFake held $ runFilesFake $ page input
                    report <- assertRight =<< assertRight answer
                    assertEqual (T.unpack word.unCommandWord) expected report.page
                )
                pageTable
        , testCase "pageFor: the table's page first, then a listed word with none, then any other word" $ do
            pageFor listed (CommandWord "checks") @?= Right ThreadsChecksAndWatchPage
            pageFor listed (CommandWord "doctor") @?= Left CommandWithoutPage
            pageFor listed (CommandWord "status") @?= Left NotACommand
            -- The table's clause comes first: a word of the table is its page even where the listing lacks it.
            pageFor [] (CommandWord "watch") @?= Right ThreadsChecksAndWatchPage
        , testCase "the table and the tree: every page it names is under docs/use, every page there is a command's" $ do
            shipped <- shippedPages
            tableProblems pagesNotYetLanded shipped @?= []
        , testCase
            ( "the table's problems are found: a page not shipped, a file no command names, a pending page that"
                <> " landed, a pending page the table does not name"
            )
            $ do
                let named = nub $ map (usePageFile . snd) pageTable
                    landed = take 1 named
                    pending = landed <> ["docs/use/later.md"]
                tableProblems pending (named <> ["docs/use/other.md"])
                    @?= [ "docs/use/other.md is shipped and the page of no command: map a command's word to it in"
                            <> " pageTable, or remove the file"
                        ]
                        <> [T.pack page' <> " is shipped now: remove it from pagesNotYetLanded" | page' <- landed]
                        <> ["docs/use/later.md is not a page the table names: remove it from pagesNotYetLanded"]
                tableProblems [] (drop 1 named)
                    @?= [ T.pack missing
                            <> " is named by the table and not shipped: write the page under docs/use/, or put it on"
                            <> " pagesNotYetLanded while another change writes it"
                        | missing <- take 1 named
                        ]
        , testCase "every page constructor (UsePage) is in the table, and every word of the table is top-level" $ do
            [usePage | usePage <- [minBound .. maxBound], usePage `notElem` map snd pageTable] @?= []
            [word | (word, _) <- pageTable, word `notElem` listed] @?= []
        , testCase "every help's page line names a ## heading of the page it names, and its word's page is it" $ do
            pages <- shippedTexts
            pageLineProblems listed helps pages @?= []
        , testCase
            ( "a page line naming a title its page lacks, a file no page is, or a file its word does not name is"
                <> " found (positive control)"
            )
            $ do
                let pages = [("docs/use/a.md", "# A\n\n## One\n"), ("docs/use/b.md", "# B\n\n## Two\n")]
                    line file section word =
                        "Do it. Its docs/use page is "
                            <> file
                            <> ", section \""
                            <> section
                            <> "\"; agent-session-tools page "
                            <> word
                            <> " prints it."
                    toA = const $ Right "docs/use/a.md"
                pageLineProblems' toA [(["t"], line "docs/use/a.md" "One" "t")] pages @?= []
                pageLineProblems' toA [(["t"], line "docs/use/a.md" "Two" "t")] pages
                    @?= [ "t: its page line names the section \"Two\", no ## heading of docs/use/a.md; name a heading"
                            <> " the page holds"
                        ]
                pageLineProblems' toA [(["t"], line "docs/use/c.md" "One" "t")] pages
                    @?= [ "t: its page line names docs/use/c.md, which is no docs/use page"
                        , "t: agent-session-tools page t prints docs/use/a.md, not docs/use/c.md"
                        ]
                pageLineProblems' (const $ Right "docs/use/b.md") [(["t"], line "docs/use/a.md" "One" "t")] pages
                    @?= ["t: agent-session-tools page t prints docs/use/b.md, not docs/use/a.md"]
        , testCase "every help whose command has a page names it, but those on pagelessHelps, listed until it does" $
            helpsWithPageProblems listed pagelessHelps helps @?= []
        , testCase "a help with a page and no line, or listed and naming its page, is found (positive control)" $ do
            let named =
                    "Do it. Its docs/use page is docs/use/a.md, section \"One\"; agent-session-tools page t prints it."
                hasPage word = word == CommandWord "t"
            helpsWithPageProblems' hasPage [] [(["t"], named), (["u"], "Do it.")] @?= []
            helpsWithPageProblems' hasPage [] [(["t", "x"], "Do it.")]
                @?= ["t x: its command has a docs/use page and its help names none; add its page line"]
            helpsWithPageProblems' hasPage [["t"]] [(["t"], named)]
                @?= ["t names its page now: remove it from pagelessHelps"]
        ]
  where
    helps = [(path, T.unwords $ T.words help) | path <- programCommands, Just help <- [helpOf path]]


-- | The words of the program's listing, its top-level commands, read from
-- its own @--help@.
listed :: [CommandWord]
listed = nub [CommandWord $ T.pack word | word : _ <- programCommands]


-- | The pages the table names whose file another change writes, kept
-- empty between such changes as the landing's form: each passes while
-- its file is missing and fails once it lands, so the entry comes off
-- with the landing (the form of @knownLongLines@ in @ModuleRulesTest@).
pagesNotYetLanded :: [FilePath]
pagesNotYetLanded = []


-- | The helps whose command has a @docs/use/@ page and whose help names
-- none yet: each passes while it names none and fails once it does, so
-- the entry comes off with the line (the form of @knownLongLines@ in
-- @ModuleRulesTest@).
pagelessHelps :: [[String]]
pagelessHelps =
    [ ["gate", "launch"]
    , ["gate", "run"]
    , ["gate", "status"]
    , ["gate", "log"]
    , ["gate", "forget"]
    , ["ps"]
    , ["checks", "rerun"]
    ]


-- | The files under @docs/use/@, each as @docs/use/<name>.md@, in order.
shippedPages :: IO [FilePath]
shippedPages = sort . map ("docs/use/" <>) . filter (".md" `isSuffixOf`) <$> listDirectory "docs/use"


-- | The files under @docs/use/@ with their text.
shippedTexts :: IO [(FilePath, Text)]
shippedTexts = shippedPages >>= \files -> forM files $ \file -> (file,) <$> T.readFile file


-- | Why the table and the shipped pages disagree, given the pending pages
-- and the files under @docs/use/@: a page the table names that is not
-- shipped (and not pending), a shipped file no command's word names, a
-- pending page that has landed, and a pending page the table does not
-- name.
tableProblems :: [FilePath] -> [FilePath] -> [Text]
tableProblems pending shipped =
    [ T.pack named
        <> " is named by the table and not shipped: write the page under docs/use/, or put it on"
        <> " pagesNotYetLanded while another change writes it"
    | named <- targets
    , named `notElem` shipped
    , named `notElem` pending
    ]
        <> [ T.pack file
                <> " is shipped and the page of no command: map a command's word to it in pageTable, or remove the file"
           | file <- shipped
           , file `notElem` targets
           ]
        <> [ T.pack landed <> " is shipped now: remove it from pagesNotYetLanded"
           | landed <- pending
           , landed `elem` shipped
           ]
        <> [ T.pack later <> " is not a page the table names: remove it from pagesNotYetLanded"
           | later <- pending
           , later `notElem` targets
           ]
  where
    targets = nub $ map (usePageFile . snd) pageTable


-- | A help's page line: the file, the section and the word @page@ takes.
data PageLine = PageLine
    { file :: FilePath
    -- ^ The page's file, as the line names it.
    , section :: Text
    -- ^ The section's title, as the line quotes it.
    , word :: CommandWord
    -- ^ The word after @agent-session-tools page@.
    }


-- | The page line a help holds, read from its text as one line, the form
-- 'AgentSessionTools.Cli.Internal.Spec.pageLine' writes. From @... is
-- docs/use/scan.md, section \"When scan finds no merge base\";
-- agent-session-tools page scan prints it.@ it is the scan page's file,
-- that section and @scan@; a help with no such line has none.
pageLineOf :: Text -> Maybe PageLine
pageLineOf help = do
    let (before, fromSection) = T.breakOn sectionMark help
    guard $ not $ T.null fromSection
    file <- listToMaybe $ reverse $ T.words before
    let (section, fromWord) = T.breakOn wordMark $ T.drop (T.length sectionMark) fromSection
    guard $ not $ T.null fromWord
    let (word, rest) = T.breakOn " prints it." $ T.drop (T.length wordMark) fromWord
    guard $ not $ T.null rest
    pure PageLine {file = T.unpack file, section, word = CommandWord word}
  where
    sectionMark = ", section \""
    wordMark = "\"; agent-session-tools page "


-- | Why the helps' page lines break their tie to the pages, given the
-- program's listing, the helps and the shipped pages with their text:
-- 'pageLineProblems'' with the table's lookup.
pageLineProblems :: [CommandWord] -> [([String], Text)] -> [(FilePath, Text)] -> [Text]
pageLineProblems words' = pageLineProblems' (fmap usePageFile . pageFor words')


-- | Why the helps' page lines break their tie to the pages, given the
-- file each word's page is: a line naming a file that is no page, a
-- section that is no @## @ heading of its file, or a file the word's
-- page is not.
pageLineProblems' :: (CommandWord -> Either NoPageReason FilePath) -> [([String], Text)] -> [(FilePath, Text)] -> [Text]
pageLineProblems' fileOf helps' pages = concatMap problemsOf helps'
  where
    problemsOf (path, help) = case pageLineOf help of
        Nothing -> []
        Just line -> headingProblems path line <> fileProblems path line
    headingProblems path line = case lookup line.file pages of
        Nothing -> [name path <> ": its page line names " <> T.pack line.file <> ", which is no docs/use page"]
        Just text
            | ("## " <> line.section) `elem` T.lines text -> []
            | otherwise ->
                [ name path
                    <> ": its page line names the section \""
                    <> line.section
                    <> "\", no ## heading of "
                    <> T.pack line.file
                    <> "; name a heading the page holds"
                ]
    fileProblems path line = case fileOf line.word of
        Right file | file == line.file -> []
        other ->
            [ name path
                <> ": agent-session-tools page "
                <> line.word.unCommandWord
                <> " prints "
                <> either (const "no page") T.pack other
                <> ", not "
                <> T.pack line.file
            ]
    name = T.pack . unwords


-- | Why the helps break the rule that a help whose command has a page
-- names it, given the program's listing, the known helps with none and
-- the helps: 'helpsWithPageProblems'' with the table's lookup.
helpsWithPageProblems :: [CommandWord] -> [[String]] -> [([String], Text)] -> [Text]
helpsWithPageProblems words' = helpsWithPageProblems' (isRight . pageFor words')


-- | Why the helps break the rule, given which command words have a page:
-- a help not on the known list whose command has a page and which names
-- none, and a help on the list which names its page now.
helpsWithPageProblems' :: (CommandWord -> Bool) -> [[String]] -> [([String], Text)] -> [Text]
helpsWithPageProblems' hasPage known = concatMap problemsOf
  where
    problemsOf (path, help) = case path of
        [] -> []
        commandWord : _
            | path `elem` known ->
                [name path <> " names its page now: remove it from pagelessHelps" | namesOwn commandWord help]
            | hasPage (CommandWord $ T.pack commandWord) && not (namesOwn commandWord help) ->
                [name path <> ": its command has a docs/use page and its help names none; add its page line"]
            | otherwise -> []
    namesOwn commandWord help = ("agent-session-tools page " <> T.pack commandWord <> " prints it.") `T.isInfixOf` help
    name = T.pack . unwords
