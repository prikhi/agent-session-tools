{- | The decisions of @page@ ("AgentSessionTools.Page.Internal.Table")
and what holds them to the tree, named under @Page.@ so the
Internal-module fence admits its imports: every word of the table to its
page, read from that page's file through 'page' on the fake disk;
'pageFor' clause by clause and in order; the table against the files
under @docs/use/@ both ways ('pagesNotYetLanded'); every page
constructor in the table and every word of it a top-level command; every
section a help names, in its page line or a flag entry, a @## @ heading
of the page its page line names, and that page its word's; and every help
whose command has a page naming it, but those on 'pagelessHelps' and a
help that opens @Internal:@. Each tie has its positive control. The pages
are read from @docs/use/@ in the working directory, as the suite reads
its fixtures, and the helps from the program's own @--help@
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
import AgentSessionTools.HelpText (descriptionLines, helpOf, programCommands)
import AgentSessionTools.Page
    ( CommandKind (..)
    , CommandWord (..)
    , ListedCommand (..)
    , NoPageReason (..)
    , PageInput (..)
    , PageReport (..)
    , UsePage (..)
    , page
    )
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
        , testCase "pageFor: the table's page first, then a listed group or command with none, then any other word" $ do
            pageFor listed (CommandWord "checks") @?= Right ThreadsChecksAndWatchPage
            pageFor listed (CommandWord "pr") @?= Left GroupWithoutPage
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
            [word | (word, _) <- pageTable, word `notElem` map (.word) listed] @?= []
        , testCase
            ( "every section a help names, in its page line or a flag entry, is a ## heading of the page its page"
                <> " line names, and that page is its word's"
            )
            $ do
                pages <- shippedTexts
                pageLineProblems listed helps pages @?= []
        , testCase
            ( "a section its page lacks, in the page line or a flag entry, a section with no page line, a file no"
                <> " page is, or a file its word does not name is found (positive control)"
            )
            $ do
                let pages = [("docs/use/a.md", "# A\n\n## One\n\n## Three\n"), ("docs/use/b.md", "# B\n\n## Two\n")]
                    line file section word =
                        "Do it. Its docs/use page is "
                            <> file
                            <> ", section \""
                            <> section
                            <> "\"; agent-session-tools page "
                            <> word
                            <> " prints it."
                    flagEntry section = " --wake=RULE all; what each wakes on: section \"" <> section <> "\""
                    toA = const $ Right "docs/use/a.md"
                pageLineProblems' toA [(["t"], line "docs/use/a.md" "One" "t" <> flagEntry "Three")] pages @?= []
                pageLineProblems' toA [(["t"], line "docs/use/a.md" "Two" "t")] pages
                    @?= [ "t: its help names the section \"Two\", no ## heading of docs/use/a.md; name a heading the"
                            <> " page holds"
                        ]
                pageLineProblems' toA [(["t"], line "docs/use/a.md" "One" "t" <> flagEntry "Four")] pages
                    @?= [ "t: its help names the section \"Four\", no ## heading of docs/use/a.md; name a heading the"
                            <> " page holds"
                        ]
                pageLineProblems' toA [(["t"], "Do it." <> flagEntry "One")] pages
                    @?= ["t: its help names the section \"One\" and no docs/use page; add its page line"]
                pageLineProblems' toA [(["t"], line "docs/use/c.md" "One" "t")] pages
                    @?= [ "t: its page line names docs/use/c.md, which is no docs/use page"
                        , "t: agent-session-tools page t prints docs/use/a.md, not docs/use/c.md"
                        ]
                pageLineProblems' (const $ Right "docs/use/b.md") [(["t"], line "docs/use/a.md" "One" "t")] pages
                    @?= ["t: agent-session-tools page t prints docs/use/b.md, not docs/use/a.md"]
        , testCase
            ( "every help whose command has a page names it, but those on pagelessHelps, listed until it does, and"
                <> " a help that opens Internal:"
            )
            $ helpsWithPageProblems listed pagelessHelps rawHelps @?= []
        , testCase
            ( "a help with a page and no line, or listed and naming its page, is found; an internal help with a page"
                <> " and no line passes (positive control)"
            )
            $ do
                let named =
                        "Do it. Its docs/use page is docs/use/a.md, section \"One\"; agent-session-tools page t"
                            <> " prints it."
                    hasPage word = word == CommandWord "t"
                helpsWithPageProblems' hasPage [] [(["t"], named), (["u"], "Do it.")] @?= []
                helpsWithPageProblems' hasPage [] [(["t", "x"], "Do it.")]
                    @?= ["t x: its command has a docs/use page and its help names none; add its page line"]
                helpsWithPageProblems' hasPage [["t"]] [(["t"], named)]
                    @?= ["t names its page now: remove it from pagelessHelps"]
                helpsWithPageProblems' hasPage [] [(["t", "run"], "t run [OPTIONS]\n  Internal: the supervisor.\n")]
                    @?= []
        ]
  where
    rawHelps = [(path, help) | path <- programCommands, Just help <- [helpOf path]]
    helps = [(path, T.unwords $ T.words help) | (path, help) <- rawHelps]


-- | The program's listing, read from its own @--help@: each top-level
-- command's word, a group where a command path under the word has a
-- second word.
listed :: [ListedCommand]
listed =
    [ ListedCommand {word = CommandWord $ T.pack topWord, kind = kindOf topWord}
    | topWord <- nub [topWord | topWord : _ <- programCommands]
    ]
  where
    kindOf topWord
        | any (\path -> take 1 path == [topWord] && length path > 1) programCommands = CommandGroup
        | otherwise = SingleCommand


-- | The pages the table names whose file another change writes, kept
-- empty between such changes as the landing's form: each passes while
-- its file is missing and fails once it lands, so the entry comes off
-- with the landing (the form of @knownLongLines@ in @ModuleRulesTest@).
pagesNotYetLanded :: [FilePath]
pagesNotYetLanded = []


-- | The helps whose command has a @docs/use/@ page and whose help names
-- none yet: each passes while it names none and fails once it does, so
-- the entry comes off with the line (the form of @knownLongLines@ in
-- @ModuleRulesTest@). @gate run@ is not on it: its help opens
-- @Internal:@, the supervisor @gate launch@ starts, which no session
-- runs, so no page line is owed to it; the rule reads that opening from
-- the help itself, never from a list kept by hand.
pagelessHelps :: [[String]]
pagelessHelps =
    [ ["gate", "launch"]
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


-- | A help's page line: the file and the word @page@ takes.
data PageLine = PageLine
    { file :: FilePath
    -- ^ The page's file, as the line names it.
    , word :: CommandWord
    -- ^ The word after @agent-session-tools page@.
    }


-- | The page line a help holds, read from its text as one line, the form
-- 'AgentSessionTools.Cli.Internal.Spec.pageLine' writes. From @... is
-- docs/use/scan.md, section \"When scan finds no merge base\";
-- agent-session-tools page scan prints it.@ it is the scan page's file
-- and @scan@; a help with no such line has none.
pageLineOf :: Text -> Maybe PageLine
pageLineOf help = do
    let (before, fromSection) = T.breakOn sectionMark help
    guard $ not $ T.null fromSection
    file <- listToMaybe $ reverse $ T.words before
    let fromWord = snd $ T.breakOn wordMark $ T.drop (T.length sectionMark) fromSection
    guard $ not $ T.null fromWord
    let (word, rest) = T.breakOn " prints it." $ T.drop (T.length wordMark) fromWord
    guard $ not $ T.null rest
    pure PageLine {file = T.unpack file, word = CommandWord word}
  where
    sectionMark = ", section \""
    wordMark = "\"; agent-session-tools page "


-- | Every section title a help names, in its page line or a flag entry,
-- read from its text as one line: each text quoted after @section \"@, in
-- order. From @... is docs/use/a.md, section \"One\"; ... what each wakes
-- on: section \"Two\"@ they are @One@ and @Two@.
sectionsNamed :: Text -> [Text]
sectionsNamed help = [T.takeWhile (/= '"') after | after <- drop 1 $ T.splitOn "section \"" help]


-- | Why the helps' sections break their tie to the pages, given the
-- program's listing, the helps and the shipped pages with their text:
-- 'pageLineProblems'' with the table's lookup.
pageLineProblems :: [ListedCommand] -> [([String], Text)] -> [(FilePath, Text)] -> [Text]
pageLineProblems listing = pageLineProblems' (fmap usePageFile . pageFor listing)


-- | Why the helps' sections break their tie to the pages, given the file
-- each word's page is: a page line naming a file that is no page, a
-- section the help names (in its page line or a flag entry) that is no
-- @## @ heading of the page line's file, a section named in a help with
-- no page line, or a page line naming a file the word's page is not.
pageLineProblems' :: (CommandWord -> Either NoPageReason FilePath) -> [([String], Text)] -> [(FilePath, Text)] -> [Text]
pageLineProblems' fileOf helps' pages = concatMap problemsOf helps'
  where
    problemsOf (path, help) = case pageLineOf help of
        Nothing ->
            [ name path <> ": its help names the section \"" <> section <> "\" and no docs/use page; add its page line"
            | section <- sectionsNamed help
            ]
        Just line -> headingProblems path line.file help <> fileProblems path line
    headingProblems path file help = case lookup file pages of
        Nothing -> [name path <> ": its page line names " <> T.pack file <> ", which is no docs/use page"]
        Just text ->
            [ name path
                <> ": its help names the section \""
                <> section
                <> "\", no ## heading of "
                <> T.pack file
                <> "; name a heading the page holds"
            | section <- sectionsNamed help
            , ("## " <> section) `notElem` T.lines text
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
-- the helps as printed: 'helpsWithPageProblems'' with the table's lookup.
helpsWithPageProblems :: [ListedCommand] -> [[String]] -> [([String], Text)] -> [Text]
helpsWithPageProblems listing = helpsWithPageProblems' (isRight . pageFor listing)


-- | Why the helps break the rule, given which command words have a page
-- and the helps as printed: a help not on the known list whose command
-- has a page and which names none, unless its description opens
-- @Internal:@ (a command no session runs); and a help on the list which
-- names its page now.
helpsWithPageProblems' :: (CommandWord -> Bool) -> [[String]] -> [([String], Text)] -> [Text]
helpsWithPageProblems' hasPage known = concatMap problemsOf
  where
    problemsOf (path, help) = case path of
        [] -> []
        commandWord : _
            | path `elem` known ->
                [name path <> " names its page now: remove it from pagelessHelps" | namesOwn commandWord help]
            | opensInternal help -> []
            | hasPage (CommandWord $ T.pack commandWord) && not (namesOwn commandWord help) ->
                [name path <> ": its command has a docs/use page and its help names none; add its page line"]
            | otherwise -> []
    namesOwn commandWord help =
        ("agent-session-tools page " <> T.pack commandWord <> " prints it.") `T.isInfixOf` T.unwords (T.words help)
    opensInternal help = any ("Internal:" `T.isPrefixOf`) $ take 1 $ map T.strip $ descriptionLines help
    name = T.pack . unwords
