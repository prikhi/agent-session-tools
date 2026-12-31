{- | The module rules (docs/agents/architecture.md, "Module rules") as checks
over the source tree: every @X.Internal@ module is fenced in @.hlint.yaml@;
the executable's Main stays a dispatch table and the suite's Main imports
no wiring module (a @Console.*@ module); every @src@ module opens with a
header haddock whose first line is its map entry; the command wiring
modules (@Console.AgentSessionTools.Command.*@, one per command group or
lone command) and every @src@ module stay under their limits; a module
many others import is printed for review; no line passes the line-length
limit; the command words and flags, counted from the program's @--help@,
stay within their budgets. The limits are named constants below, each with
its reason and the measurement it was set from; a number is a signal for
a reader, never a target.
-}
module ModuleRulesTest
    ( tests
    ) where

import Control.Monad (filterM)
import Data.List (intercalate, nub, sort)
import Data.Maybe (listToMaybe, mapMaybe)
import Data.Text (Text)
import System.Directory (doesDirectoryExist, doesFileExist, listDirectory)
import System.FilePath (dropExtension, splitDirectories, takeExtension, (</>))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, testCaseInfo, (@?=))

import Data.Text qualified as T
import Data.Text.IO qualified as T

import AgentSessionTools.HelpText (programCommands, programFlags)


-- | The checks, on the real tree and on decoys.
tests :: TestTree
tests =
    testGroup
        "Module rules"
        [ testCase "every Internal module has its hlint fence" $ do
            modules <- sourceModules sourceRoot
            config <- T.readFile ".hlint.yaml"
            unfenced (map (.name) modules) config @?= []
        , testCase "Main is a dispatch table" $ do
            text <- readMain
            mainProblems text @?= []
        , testCase "the suite's Main imports no wiring module (the hlint fence admits any module named Main)" $ do
            text <- T.readFile suiteMain
            suiteMainProblems text @?= []
        , testCase "every src module opens with a header haddock whose first line is non-empty: its map entry" $ do
            modules <- sourceModules sourceRoot
            headerProblems modules @?= []
        , testCase "the command wiring modules and every src module stay under their limits" $ do
            modules <- sourceModules sourceRoot
            sizeProblems modules @?= []
        , testCaseInfo "modules imported widely (printed for review, never failed)" $ do
            modules <- sourceModules sourceRoot
            pure $ fanInReport modules
        , testCase "no line passes the line-length limit, literals included; a file known to break it still does" $ do
            files <- concat <$> mapM sourceFiles checkedRoots
            longLineProblems knownLongLines files @?= []
        , testCase "the command words and flags, counted from the program's help, stay within their budgets" $
            budgetProblems (wordPaths programCommands) programFlags @?= []
        , testCaseInfo "the command words and flags as counted" $
            pure $
                budgetReport (wordPaths programCommands) programFlags
        , testCase "a long Main, or one importing a command, is found; a dispatch table passes" $ do
            let table =
                    T.unlines
                        [ "module Console.AgentSessionTools.Main (run) where"
                        , "import Data.Text qualified as T"
                        , "import Console.AgentSessionTools.Command.Doctor qualified as Doctor"
                        , "import Console.AgentSessionTools.Finish (finish)"
                        , "import AgentSessionTools.Cli (parseArgv)"
                        , "import AgentSessionTools.Cli.Types (Command (..))"
                        ]
            mainProblems table @?= []
            mainProblems (table <> padding wiringLimit)
                @?= [ "Main has "
                        <> showT (wiringLimit + 6)
                        <> " lines, more than "
                        <> showT wiringLimit
                        <> ": move code to the command wiring modules"
                    ]
            let outside =
                    T.unlines
                        [ "import AgentSessionTools.Watch (watchOnce)"
                        , "import Console.AgentSessionTools.Stack (runStack)"
                        ]
            mainProblems (table <> outside)
                @?= [ "Main imports AgentSessionTools.Watch: only " <> allowedInMain
                    , "Main imports Console.AgentSessionTools.Stack: only " <> allowedInMain
                    ]
        , testCase "a suite Main importing a wiring module is found; one importing the library passes" $ do
            let suite = T.unlines ["module Main (main) where", "import AgentSessionTools.CliTest qualified"]
            suiteMainProblems suite @?= []
            suiteMainProblems (suite <> "import Console.AgentSessionTools.Setup (locate)\n")
                @?= ["test/Main.hs imports Console.AgentSessionTools.Setup: the suite reaches the wiring through no import"]
        , testCase "a missing or loosened fence is found; a fenced one passes" $ do
            let modules = ["A.B", "A.B.Internal", "A.B.Internal.C", "D.Internal.E", "F"]
                fence = "    - {name: [A.B.Internal, A.B.Internal.**], within: [A.B, A.B.**]}\n"
                loose = "    - {name: [D.Internal, D.Internal.**], within: [D, D.**, F]}\n"
            unfenced modules fence @?= ["D"]
            unfenced modules (fence <> loose) @?= ["D"]
            unfenced (filter (/= "D.Internal.E") modules) fence @?= []
        , testCase
            "a module with no header haddock, or one opening on an empty line, is found; a headed one passes"
            $ do
                let headed opening = Module {name = "A.B", text = T.unlines $ opening <> body}
                    body = ["module A.B (b) where", "", "-- | A thing.", "b :: Int", "b = 1"]
                    none = ["A.B has no header haddock before its module line: " <> headerAsks]
                headerProblems [headed ["{- | What A.B holds, in a block.", "-}"]] @?= []
                headerProblems [headed ["{-# LANGUAGE TypeFamilies #-}", "", "-- | What A.B holds, on one line."]]
                    @?= []
                headerProblems [headed []] @?= none
                headerProblems [headed ["-- A plain comment is no haddock."]] @?= none
                headerProblems [headed ["{- |", "What A.B holds, a line too late.", "-}"]]
                    @?= ["A.B's header haddock opens on an empty line: " <> headerAsks]
        , testCase "a command wiring module and a module past their limits are found" $ do
            let small = Module {name = "AgentSessionTools.Exit", text = padding 10}
                wide =
                    Module
                        { name = "Console.AgentSessionTools.Command.Doctor"
                        , text = padding (wiringLimit + 1)
                        }
                huge = Module {name = "AgentSessionTools.Watch", text = padding (sizeLimit + 1)}
            sizeProblems [small] @?= []
            sizeProblems [small, wide, huge]
                @?= [ "Console.AgentSessionTools.Command.Doctor has "
                        <> showT (wiringLimit + 1)
                        <> " lines, more than the wiring limit "
                        <> showT wiringLimit
                        <> ": move the decision to a command module"
                    , "AgentSessionTools.Watch has "
                        <> showT (sizeLimit + 1)
                        <> " lines, more than the size limit "
                        <> showT sizeLimit
                        <> ": split by topic"
                    ]
        , testCase "fan-in past the limit is reported; a module's own tree does not count" $ do
            let exit = Module {name = "AgentSessionTools.Exit", text = ""}
                importers prefix count =
                    [ Module
                        { name = prefix <> showT index
                        , text = "import AgentSessionTools.Exit (Exit)\n"
                        }
                    | index <- [1 .. count]
                    ]
            fanIn (exit : importers "AgentSessionTools.Exit.Sub" (fanInLimit + 1)) @?= []
            fanIn (exit : importers "AgentSessionTools.Other" fanInLimit) @?= []
            fanIn (exit : importers "AgentSessionTools.Other" (fanInLimit + 1))
                @?= [("AgentSessionTools.Exit", fanInLimit + 1)]
        , testCase "a line past the limit is found with its length; a known file passes while it breaks, else not" $ do
            let long = T.replicate (lineLengthLimit + 1) "x" <> "\n"
                known = "test/Known.hs"
            longLineProblems [] [("src/A.hs", "short\n" <> long)]
                @?= ["src/A.hs:2 is " <> showT (lineLengthLimit + 1) <> " characters, over " <> showT lineLengthLimit]
            longLineProblems [] [("src/A.hs", T.replicate lineLengthLimit "x" <> "\n")] @?= []
            longLineProblems [known] [(known, long)] @?= []
            longLineProblems [known] [(known, "clean\n")]
                @?= [T.pack known <> " has no line over the limit any more: remove it from knownLongLines"]
        , testCase "a group's word counts once and each command's word once: the distinct prefixes of the paths" $ do
            wordPaths [["gate", "wait"], ["gate", "log"], ["ps"]]
                @?= [["gate"], ["gate", "wait"], ["gate", "log"], ["ps"]]
            wordPaths [] @?= []
        , testCase
            ( "past a budget the message asks the crossing change to retire or merge a word or a flag no agent"
                <> " would miss, else to raise the budget and say in its decisions entry why an agent needs the new one"
            )
            $ overBudget
                @?= ": retire or merge one no agent using the tool would miss, else raise the budget and say in this"
                    <> " change's entry of docs/agents/decisions.md why an agent needs the new one"
        , testCase "command words and flags past their budgets are found; within them passes" $ do
            budgetProblems (wordPaths $ oneWordCommands commandWordBudget) (replicate flagBudget "f") @?= []
            budgetProblems (wordPaths $ oneWordCommands $ commandWordBudget + 1) (replicate (flagBudget + 1) "f")
                @?= [ showT (commandWordBudget + 1)
                        <> " command words, more than the budget "
                        <> showT commandWordBudget
                        <> overBudget
                    , showT (flagBudget + 1) <> " flags, more than the budget " <> showT flagBudget <> overBudget
                    ]
        ]


-- | The most lines Main and a command wiring module may have. Measured at
-- the first command line: Main is 31 lines and the one command wiring
-- module 76. The limit came from the client, whose Main is about 70
-- lines and whose wiring modules are each under 150 (the Words list of
-- AGENTS.md, The client); it is 170, for the reason the decisions entry
-- "`pr finish` closes out a merged pull request in this checkout, acting
-- by default; the word budget is 32 and the wiring limit is 170" gives:
-- the @pr@ wiring module's six chains at 169 lines, each chain a command called on an input built in
-- "Console.AgentSessionTools.PullInput" and its answer printed, so a
-- sixth chain of wiring is no decision. A change that crosses it reads
-- whether the module holds a decision: one that does moves it to a
-- command module; one that does not raises this limit with its reason.
wiringLimit :: Int
wiringLimit = 170


-- | The most lines any @src@ module may have (the test tree carries no
-- size limit). Measured at the first command line: the largest module was
-- the request layer at 453 lines and the median about 115. A module past
-- this holds more than one topic and is split by topic.
sizeLimit :: Int
sizeLimit = 500


-- | The fan-in past which a module is printed for review: more importers
-- outside its own tree than this, and a change to it reaches most of the
-- program. An estimate, set below the widest module's count of importers
-- when first measured, at the first command line, as 'sizeLimit' was (the
-- shared GitHub types, at 16 importers outside their tree). The line
-- 'fanInReport' builds, printed by its test case, names every module
-- past this limit with its count, for review. Printed, never failed: a
-- shared type or the exit sum is meant to be imported widely.
fanInLimit :: Int
fanInLimit = 10


-- | The most characters a line may have, string literals included (the
-- formatter's column limit is the same number, but it does not wrap a
-- literal). The writing law's forced maximum.
lineLengthLimit :: Int
lineLengthLimit = 120


-- | The files that break the line-length limit while a fix is pending:
-- each passes while it still breaks the limit and fails once it is clean,
-- so the entry comes off with the fix. The @src@ tree is clean; the test
-- files below still hold test-case names and assertions past the limit
-- (the formatter wraps no literal), left for a later pass that wraps
-- them by hand.
knownLongLines :: [FilePath]
knownLongLines =
    [ "test/AgentSessionTools/ClockTest.hs"
    , "test/AgentSessionTools/DoctorTest.hs"
    , "test/AgentSessionTools/FilesTest.hs"
    , "test/AgentSessionTools/GitHub/ActivityTest.hs"
    , "test/AgentSessionTools/GitHub/EffectsTest.hs"
    , "test/AgentSessionTools/GitHub/Fake.hs"
    , "test/AgentSessionTools/GitHub/Http/PagingTest.hs"
    , "test/AgentSessionTools/GitHub/Http/RetryTest.hs"
    , "test/AgentSessionTools/GitHub/Http/StatusTest.hs"
    , "test/AgentSessionTools/GitHub/Http/TransportTest.hs"
    , "test/AgentSessionTools/GitHub/HttpTest.hs"
    , "test/AgentSessionTools/GitHub/WireTest.hs"
    , "test/AgentSessionTools/GitTest.hs"
    , "test/AgentSessionTools/LogTest.hs"
    , "test/AgentSessionTools/PrivateTest.hs"
    , "test/AgentSessionTools/ProfileTest.hs"
    , "test/AgentSessionTools/ScanTest.hs"
    , "test/AgentSessionTools/StateTest.hs"
    , "test/AgentSessionTools/TokenTest.hs"
    , "test/ModuleRulesTest.hs"
    ]


-- | The most command words (every group's and command's word) the command
-- line may have, each group's word once and each command's word once
-- ('wordPaths'). Measured at the first command line: 2 (doctor, scan);
-- the design's map planned 24 commands under 7 groups, 31 words, and
-- @pr finish@ is the 32nd, since an agent looking for a merged pull
-- request's close-out would not look for it as a field of an existing
-- command (commands grow by field within a subject, never by shape, and
-- the close-out is a subject of its own). @diagram@ and @diagram render@
-- are the 33rd and 34th, since a render is a subject of its own (an
-- image from a source file), a field of no existing command's report,
-- and the group's word keeps the design's later diagram commands under
-- one listing (the entry "@diagram render@ prepares the source with the
-- profile's init line, runs the renderer as an argv and reads the output
-- back" in @docs/agents/decisions.md@ holds the case). Past this,
-- the change that crosses it retires or merges a word where an agent
-- loses nothing by it, else raises this constant with the agent's case
-- in its entry (the entry "The command-word and flag budgets are decided
-- by the change that crosses them, and an agent's use of the tool
-- outranks them" in @docs/agents/decisions.md@).
commandWordBudget :: Int
commandWordBudget = 34


-- | The most distinct flags the command line may have, cmdargs' own
-- (@--help@, @--version@, @--numeric-version@) left out. Measured at the
-- first command line: 2 (@--profile@, @--json@); the design's usage lines
-- carry 14 more. A question answered by a report is never answered by a
-- flag. @diagram render@'s @-o OUT@ (@--output@) is the 17th, since it
-- is the renderer's own flag, which an agent that knows the renderer
-- already types, and a second positional path after @SRC@ would read as
-- a second source (the entry "@diagram render@ prepares the source with
-- the profile's init line, runs the renderer as an argv and reads the
-- output back" in @docs/agents/decisions.md@ holds the case). Past this,
-- the change that crosses it retires or
-- merges a flag where an agent loses nothing by it, else raises this
-- constant with the agent's case in its entry (the entry "The
-- command-word and flag budgets are decided by the change that crosses
-- them, and an agent's use of the tool outranks them" in
-- @docs/agents/decisions.md@).
flagBudget :: Int
flagBudget = 17


-- | The library's source directory.
sourceRoot :: FilePath
sourceRoot = "src"


-- | The directories the line-length rule reads.
checkedRoots :: [FilePath]
checkedRoots = ["app", "src", "test"]


-- | Where the executable's Main may be, by the package that compiles it: the
-- library (today) or the executable's own directory.
mainCandidates :: [FilePath]
mainCandidates =
    [ "src/Console/AgentSessionTools/Main.hs"
    , "app/Console/AgentSessionTools/Main.hs"
    ]


-- | The suite's own Main.
suiteMain :: FilePath
suiteMain = "test/Main.hs"


-- | A source module.
data Module = Module
    { name :: Text
    -- ^ The dotted module name, from the path under the source root.
    , text :: Text
    -- ^ The file's content.
    }


-- | The owners (X of @X.Internal@) of the Internal modules whose fence is
-- not in the hlint config exactly: the Internal tree only within X and
-- X's modules.
unfenced :: [Text] -> Text -> [Text]
unfenced modules config = [owner | owner <- owners, fence owner `notElem` fences]
  where
    owners = sort $ unique $ mapMaybe internalOwner modules
    fences = map T.strip $ T.lines config
    fence owner =
        "- {name: ["
            <> owner
            <> ".Internal, "
            <> owner
            <> ".Internal.**], within: ["
            <> owner
            <> ", "
            <> owner
            <> ".**]}"
    unique = foldr (\owner seen -> if owner `elem` seen then seen else owner : seen) []


-- | X, for a module @X.Internal@ or @X.Internal.Y@.
internalOwner :: Text -> Maybe Text
internalOwner name = case T.breakOn ".Internal" name of
    (owner, rest)
        | not (T.null owner)
        , rest == ".Internal" || ".Internal." `T.isPrefixOf` rest ->
            Just owner
    _ -> Nothing


-- | Main's text, from the first candidate path that exists.
readMain :: IO Text
readMain = do
    present <- filterM doesFileExist mainCandidates
    case present of
        path : _ -> T.readFile path
        [] -> assertFailure $ "Main is at none of " <> show mainCandidates


-- | Why a Main is not a dispatch table: more than the wiring limit of lines,
-- or an import of this package's modules other than the command wiring
-- modules, the finish, the exit and the command line.
mainProblems :: Text -> [Text]
mainProblems text =
    [ "Main has "
        <> showT size
        <> " lines, more than "
        <> showT wiringLimit
        <> ": move code to the command wiring modules"
    | size > wiringLimit
    ]
        <> [ "Main imports " <> imported <> ": only " <> allowedInMain
           | imported <- imports text
           , ours imported
           , not $ allowed imported
           ]
  where
    size = lineCount text
    ours imported = any (`T.isPrefixOf` imported) ["AgentSessionTools.", "Console."]
    allowed imported =
        "Console.AgentSessionTools.Command." `T.isPrefixOf` imported || imported `elem` allowedModulesInMain


-- | Why the suite's Main is not a plain list of groups: an import of a
-- wiring module, which the hlint fence admits for any module named Main.
suiteMainProblems :: Text -> [Text]
suiteMainProblems text =
    [ T.pack suiteMain <> " imports " <> imported <> ": the suite reaches the wiring through no import"
    | imported <- imports text
    , "Console." `T.isPrefixOf` imported
    ]


-- | The modules of this package Main may import besides the command wiring
-- modules.
allowedModulesInMain :: [Text]
allowedModulesInMain =
    [ "Console.AgentSessionTools.Finish"
    , "AgentSessionTools.Exit"
    , "AgentSessionTools.Cli"
    , "AgentSessionTools.Cli.Types"
    ]


-- | What Main may import, as the problem line says it.
allowedInMain :: Text
allowedInMain =
    "the command wiring modules (Console.AgentSessionTools.Command.*), "
        <> T.intercalate ", " allowedModulesInMain


-- | Each module whose header is not its map entry, with why: the lines
-- before its @module@ line hold no haddock opener (@{- |@ or @-- |@), or
-- the opener's own line is empty after the marker. The header's first
-- line is the module's entry in the map (docs/agents/architecture.md,
-- "The map"), so an empty one lists nothing.
headerProblems :: [Module] -> [Text]
headerProblems modules = [held.name <> problem | held <- modules, Just problem <- [headerProblem held.text]]


-- | What is wrong with a module text's header, if anything. From a text
-- opening @{- | What it holds.@ it is 'Nothing'; from one whose first
-- line is @module A (a) where@ it is @Just " has no header haddock before
-- its module line: ..."@. The dots stand for 'headerAsks'; the module's
-- name is left for 'headerProblems' to put in front.
headerProblem :: Text -> Maybe Text
headerProblem text = case mapMaybe opener $ takeWhile (not . T.isPrefixOf "module ") $ T.lines text of
    [] -> Just $ " has no header haddock before its module line: " <> headerAsks
    rest : _
        | T.null (T.strip rest) -> Just $ "'s header haddock opens on an empty line: " <> headerAsks
        | otherwise -> Nothing
  where
    opener line = listToMaybe $ mapMaybe (`T.stripPrefix` line) ["{- |", "-- |"]


-- | What a header problem asks for: the map entry, and the opener's
-- spelling, which is the formatter's (it writes a @{-|@ as @{- |@, and a
-- @--|@ is no comment to GHC), so no other spelling reaches this check.
headerAsks :: Text
headerAsks =
    "its first line is the module's map entry (docs/agents/architecture.md, The map); "
        <> "the opener is {- | or -- |, as the formatter writes it"


-- | The command wiring modules (Console.AgentSessionTools.Command.*) over
-- the wiring limit, then every module over the size limit. Main is
-- 'mainProblems''s.
sizeProblems :: [Module] -> [Text]
sizeProblems modules =
    [ held.name
        <> " has "
        <> showT count
        <> " lines, more than the wiring limit "
        <> showT wiringLimit
        <> ": move the decision to a command module"
    | held <- modules
    , "Console.AgentSessionTools.Command." `T.isPrefixOf` held.name
    , let count = lineCount held.text
    , count > wiringLimit
    ]
        <> [ held.name
                <> " has "
                <> showT count
                <> " lines, more than the size limit "
                <> showT sizeLimit
                <> ": split by topic"
           | held <- modules
           , let count = lineCount held.text
           , count > sizeLimit
           ]


-- | Each module with more importers outside its own tree (the module and its
-- submodules) than the fan-in limit, with the count.
fanIn :: [Module] -> [(Text, Int)]
fanIn modules =
    [ (held.name, count)
    | held <- modules
    , let count = length [() | other <- modules, not (inTree held.name other.name), held.name `elem` imports other.text]
    , count > fanInLimit
    ]
  where
    inTree owner other = other == owner || (owner <> ".") `T.isPrefixOf` other


-- | The fan-in finding as one line, for the test's output.
fanInReport :: [Module] -> String
fanInReport modules = case fanIn modules of
    [] -> "no module is imported by more than " <> show fanInLimit <> " modules outside its tree"
    wide -> intercalate "; " (map one wide)
  where
    one (name, count) = T.unpack name <> " is imported by " <> show count <> " modules outside its tree"


-- | Each line over the line-length limit, by file and line, except in a file
-- known to break it; a known file that is clean is reported so its entry
-- comes off. The known files are 'knownLongLines' for the tree, and the
-- decoy's for its case.
longLineProblems :: [FilePath] -> [(FilePath, Text)] -> [Text]
longLineProblems known files =
    concat
        [ if path `elem` known
            then [T.pack path <> " has no line over the limit any more: remove it from knownLongLines" | null long]
            else
                [ T.pack path <> ":" <> showT number <> " is " <> showT width <> " characters, over " <> showT lineLengthLimit
                | (number, width) <- long
                ]
        | (path, text) <- files
        , let long = [(number, T.length line) | (number, line) <- zip [1 :: Int ..] (T.lines text), T.length line > lineLengthLimit]
        ]


-- | The paths that stand for the counted command words, one per group's
-- word and one per command's word: the distinct non-empty prefixes of
-- the command paths the help lists, in the order first seen, so a path
-- stands for one word and @status@ under @gate@ and under @checks@
-- counts twice, as the budget's reason counts them. From
-- @[["gate", "wait"], ["gate", "log"], ["ps"]]@ the paths are
-- @["gate"]@, @["gate", "wait"]@, @["gate", "log"]@ and @["ps"]@: 4
-- words, where the command paths alone hold 5.
wordPaths :: [[String]] -> [[String]]
wordPaths commands = nub [take n path | path <- commands, n <- [1 .. length path]]


-- | Distinct one-word command paths, this many: a decoy at a budget,
-- counted through 'wordPaths' as the tree's are.
oneWordCommands :: Int -> [[String]]
oneWordCommands count = [["w" <> show index] | index <- [1 .. count]]


-- | The counts past their budgets: the command words are the paths that
-- stand for them ('wordPaths').
budgetProblems :: [[String]] -> [String] -> [Text]
budgetProblems paths flags =
    [ showT (length paths) <> " command words, more than the budget " <> showT commandWordBudget <> overBudget
    | length paths > commandWordBudget
    ]
        <> [ showT (length flags) <> " flags, more than the budget " <> showT flagBudget <> overBudget
           | length flags > flagBudget
           ]


-- | What a count past its budget asks of the change that crosses it:
-- retire or merge a command word (or a flag) no agent using the tool
-- would miss, else raise the budget and say in that change's entry of
-- @docs/agents/decisions.md@ why an agent needs the new one.
overBudget :: Text
overBudget =
    ": retire or merge one no agent using the tool would miss, else raise the budget and say in this"
        <> " change's entry of docs/agents/decisions.md why an agent needs the new one"


-- | The counts as one line, for the test's output: one word per path,
-- each path's words joined by a space, the paths by a comma.
budgetReport :: [[String]] -> [String] -> String
budgetReport paths flags =
    show (length paths)
        <> " of "
        <> show commandWordBudget
        <> " command words, one per path ("
        <> intercalate ", " (map unwords paths)
        <> "); "
        <> show (length flags)
        <> " of "
        <> show flagBudget
        <> " flags ("
        <> unwords (map ("--" <>) flags)
        <> ")"


-- | The modules a text imports, from its import lines.
imports :: Text -> [Text]
imports text =
    [ T.takeWhile (\character -> character /= ' ' && character /= '(') $ dropQualified rest
    | rest <- mapMaybe (T.stripPrefix "import ") $ T.lines text
    ]
  where
    dropQualified rest = maybe rest T.stripStart $ T.stripPrefix "qualified " rest


-- | The modules under a source directory, by name and text.
sourceModules :: FilePath -> IO [Module]
sourceModules root = map (\(path, text) -> Module (toName path) text) <$> sourceFiles root
  where
    toName path = T.intercalate "." $ map T.pack $ drop 1 $ splitDirectories $ dropExtension path


-- | Every Haskell file under a directory, by path and text.
sourceFiles :: FilePath -> IO [(FilePath, Text)]
sourceFiles root = go root >>= mapM (\path -> (path,) <$> T.readFile path)
  where
    go directory = do
        entries <- listDirectory directory
        concat
            <$> mapM
                ( \entry -> do
                    let path = directory </> entry
                    isDirectory <- doesDirectoryExist path
                    under isDirectory path
                )
                entries
    under isDirectory path
        | isDirectory = go path
        | takeExtension path == ".hs" = pure [path]
        | otherwise = pure []


-- | A text of this many comment lines.
padding :: Int -> Text
padding count = T.unlines $ replicate count "-- padding"


-- | The lines of a text.
lineCount :: Text -> Int
lineCount = length . T.lines


-- | A number as text.
showT :: Int -> Text
showT = T.pack . show
