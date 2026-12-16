{- | The module rules (docs/agents/architecture.md, "Module rules") as checks
over the source tree: every @X.Internal@ module is fenced in @.hlint.yaml@
(which the flake's hlint check enforces); the executable's Main stays a
dispatch table (short, importing only the wiring modules, the finish, the
exit and the command line); every @src@ module has its line in the module map
and every map line names a module; the wiring modules stay short; no module
passes the size limit; a module many others import is printed for review; no
line passes the line-length limit, string literals included; the command
words and flags, counted from the command line's shape, stay within their
budgets.

The limits are named constants below, each with its reason and the
measurement it was set from. A number is a signal for a reader, never a
target: a module reshaped to pass a limit is a miss of its own class.
-}
module ModuleRulesTest
    ( tests
    ) where

import Control.Monad (filterM)
import Data.List (intercalate, nub, sort)
import Data.Maybe (mapMaybe)
import Data.Text (Text)
import System.Console.CmdArgs.Explicit (Mode (..), flagNames, fromGroup)
import System.Directory (doesDirectoryExist, doesFileExist, listDirectory)
import System.FilePath (dropExtension, splitDirectories, takeExtension, (</>))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, testCaseInfo, (@?=))

import Data.Char qualified as Char
import Data.Text qualified as T
import Data.Text.IO qualified as T

import AgentSessionTools.Cli (programMode)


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
        , testCase "every src module has its map line, and every map line names a module" $ do
            modules <- sourceModules sourceRoot
            mapText <- T.readFile mapFile
            mapProblems (map (.name) modules) (mapModules mapText) @?= []
        , testCase "the wiring modules and every module stay under their limits" $ do
            modules <- sourceModules sourceRoot
            sizeProblems modules @?= []
        , testCaseInfo "modules imported widely (printed for review, never failed)" $ do
            modules <- sourceModules sourceRoot
            pure $ fanInReport modules
        , testCase "no line passes the line-length limit, literals included; a file known to break it still does" $ do
            files <- concat <$> mapM sourceFiles checkedRoots
            longLineProblems files @?= []
        , testCase "the command words and flags, counted from the Cli specs, stay within their budgets" $
            budgetProblems (commandWordsOf programMode) (flagsOf programMode) @?= []
        , testCaseInfo "the command words and flags as counted" $
            pure $
                budgetReport (commandWordsOf programMode) (flagsOf programMode)
        , testCase "a long Main, or one importing a command, is found; a dispatch table passes" $ do
            let table =
                    T.unlines
                        [ "module Console.AgentSessionTools.Main (run) where"
                        , "import Data.Text qualified as T"
                        , "import Console.AgentSessionTools.Command.Doctor qualified as Doctor"
                        , "import Console.AgentSessionTools.Finish (finish)"
                        , "import AgentSessionTools.Cli (parseArgs)"
                        , "import AgentSessionTools.Cli.Types (Command (..))"
                        ]
            mainProblems table @?= []
            mainProblems (table <> padding wiringLimit)
                @?= [ "Main has "
                        <> showT (wiringLimit + 6)
                        <> " lines, more than "
                        <> showT wiringLimit
                        <> ": move code to the wiring modules"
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
        , testCase "a missing or loosened fence is found; a fenced one passes" $ do
            let modules = ["A.B", "A.B.Internal", "A.B.Internal.C", "D.Internal.E", "F"]
                fence = "    - {name: [A.B.Internal, A.B.Internal.**], within: [A.B, A.B.**]}\n"
                loose = "    - {name: [D.Internal, D.Internal.**], within: [D, D.**, F]}\n"
            unfenced modules fence @?= ["D"]
            unfenced modules (fence <> loose) @?= ["D"]
            unfenced (filter (/= "D.Internal.E") modules) fence @?= []
        , testCase "an unmapped module and a stale map line are found; a matching map passes" $ do
            let modules = ["A", "A.B"]
                block = mapDocument ["-- a section", "A  -- what A holds", "A.B  -- what A.B holds"]
            mapModules block @?= modules
            mapProblems modules (mapModules block) @?= []
            mapProblems ("C" : modules) (mapModules block) @?= ["C has no line in " <> T.pack mapFile]
            mapProblems modules (mapModules (mapDocument ["A  -- a", "A.B  -- b", "A.C  -- gone"]))
                @?= ["the map names A.C, which is not a module under " <> T.pack sourceRoot]
            mapModules ("```\nA  -- before the heading\n```\n" <> mapDocument []) @?= []
            mapModules (mapDocument ["prose A  -- not a module name"]) @?= []
        , testCase "a wiring module and a module past their limits are found" $ do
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
                importers prefix n =
                    [ Module
                        { name = prefix <> showT i
                        , text = "import AgentSessionTools.Exit (Exit)\n"
                        }
                    | i <- [1 .. n]
                    ]
            fanIn (exit : importers "AgentSessionTools.Exit.Sub" (fanInLimit + 1)) @?= []
            fanIn (exit : importers "AgentSessionTools.Other" fanInLimit) @?= []
            fanIn (exit : importers "AgentSessionTools.Other" (fanInLimit + 1))
                @?= [("AgentSessionTools.Exit", fanInLimit + 1)]
        , testCase "a line past the limit is found with its length; a known file passes while it breaks, else not" $ do
            let long = T.replicate (lineLengthLimit + 1) "x" <> "\n"
                known = case knownLongLines of
                    path : _ -> path
                    [] -> "test/Known.hs"
            longLineProblems [("src/A.hs", "short\n" <> long)]
                @?= ["src/A.hs:2 is " <> showT (lineLengthLimit + 1) <> " characters, over " <> showT lineLengthLimit]
            longLineProblems [("src/A.hs", T.replicate lineLengthLimit "x" <> "\n")] @?= []
            longLineProblems [(known, long)] @?= []
            longLineProblems [(known, "clean\n")]
                @?= [T.pack known <> " has no line over the limit any more: remove it from knownLongLines"]
        , testCase "command words and flags past their budgets are found; within them passes" $ do
            budgetProblems (replicate commandWordBudget "w") (replicate flagBudget "f") @?= []
            budgetProblems (replicate (commandWordBudget + 1) "w") (replicate (flagBudget + 1) "f")
                @?= [ showT (commandWordBudget + 1)
                        <> " command words, more than the budget "
                        <> showT commandWordBudget
                        <> overBudget
                    , showT (flagBudget + 1) <> " flags, more than the budget " <> showT flagBudget <> overBudget
                    ]
        ]


-- | The most lines Main and a wiring module may have. Measured at the first
-- command line: Main is 31 lines and the one wiring module 76; the tree this
-- repository's shape was measured against has its Main at about 70 and its
-- wiring modules under 150. A wiring module past this holds a decision that
-- belongs in a command module.
wiringLimit :: Int
wiringLimit = 150


-- | The most lines any module may have. Measured at the first command line:
-- the largest module is the request path at 453 lines and the median module
-- about 115. A module past this holds more than one topic and is split by
-- topic.
sizeLimit :: Int
sizeLimit = 500


-- | The fan-in past which a module is printed for review: more importers
-- outside its own tree than this, and a change to it reaches most of the
-- program. Measured at the first command line: the widest module is the
-- shared types at 16 importers outside its tree, so the one line this
-- prints is that module's, for review. Printed, never failed: a shared type
-- or the exit sum is meant to be imported widely.
fanInLimit :: Int
fanInLimit = 10


-- | The most characters a line may have, string literals included (the
-- formatter's column limit is the same number, but it does not wrap a
-- literal). The writing law's forced maximum.
lineLengthLimit :: Int
lineLengthLimit = 120


-- | The files that broke the line-length limit when the rule was first
-- measured (62 lines, written before the rule existed); each passes while
-- it still breaks the limit and fails once it is clean, so the entry comes
-- off with the fix.
knownLongLines :: [FilePath]
knownLongLines =
    [ "src/AgentSessionTools/GitHub/Internal/Http.hs"
    , "src/AgentSessionTools/GitHub/Types.hs"
    , "src/AgentSessionTools/State.hs"
    , "test/AgentSessionTools/FilesTest.hs"
    , "test/AgentSessionTools/GitHub/EffectsTest.hs"
    , "test/AgentSessionTools/GitHub/Http/PagingTest.hs"
    , "test/AgentSessionTools/GitHub/Http/RetryTest.hs"
    , "test/AgentSessionTools/GitHub/Http/StatusTest.hs"
    , "test/AgentSessionTools/GitHub/Http/TransportTest.hs"
    , "test/AgentSessionTools/GitHub/HttpTest.hs"
    , "test/AgentSessionTools/GitHub/WireTest.hs"
    , "test/AgentSessionTools/PrivateTest.hs"
    , "test/AgentSessionTools/StateTest.hs"
    , "test/AgentSessionTools/TokenTest.hs"
    ]


-- | The most command words (every group's and command's word) the command
-- line may have. Measured at the first command line: 2 (doctor, scan); the
-- design's map plans 24 commands under 7 groups, 31 words. Past this, a new
-- command retires or merges one: commands grow by field within a subject,
-- never by shape.
commandWordBudget :: Int
commandWordBudget = 31


-- | The most distinct flags the command line may have, cmdargs' own
-- (@--help@, @--version@, @--numeric-version@) left out. Measured at the
-- first command line: 2 (@--profile@, @--json@); the design's usage lines
-- carry 14 more. Past this, a new flag retires or merges one: a question
-- answered by a report is never answered by a flag.
flagBudget :: Int
flagBudget = 16


-- | The library's source folder.
sourceRoot :: FilePath
sourceRoot = "src"


-- | The folders the line-length rule reads.
checkedRoots :: [FilePath]
checkedRoots = ["app", "src", "test"]


-- | The module map, read by 'mapModules'.
mapFile :: FilePath
mapFile = "docs/agents/architecture.md"


-- | Where the executable's Main may be, by the package that compiles it: the
-- library (today) or the executable's own folder.
mainCandidates :: [FilePath]
mainCandidates =
    [ "src/Console/AgentSessionTools/Main.hs"
    , "app/Console/AgentSessionTools/Main.hs"
    ]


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
    unique = foldr (\x acc -> if x `elem` acc then acc else x : acc) []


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
-- or an import of this package's modules other than the wiring modules, the
-- finish, the exit and the command line.
mainProblems :: Text -> [Text]
mainProblems text =
    [ "Main has "
        <> showT size
        <> " lines, more than "
        <> showT wiringLimit
        <> ": move code to the wiring modules"
    | size > wiringLimit
    ]
        <> [ "Main imports " <> m <> ": only " <> allowedInMain
           | m <- imports text
           , ours m
           , not $ allowed m
           ]
  where
    size = lineCount text
    ours m = any (`T.isPrefixOf` m) ["AgentSessionTools.", "Console."]
    allowed m =
        "Console.AgentSessionTools.Command." `T.isPrefixOf` m || m `elem` allowedModulesInMain


-- | The modules of this package Main may import besides the wiring modules.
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
    "the wiring modules (Console.AgentSessionTools.Command.*), "
        <> T.intercalate ", " allowedModulesInMain


-- | The module names of the map's lines: the lines of the first fenced block
-- after the "## Module map" heading that start with a module name, then two
-- spaces and @--@. The block's own section lines (starting with @--@) are not
-- map lines.
mapModules :: Text -> [Text]
mapModules document = mapMaybe mapLine block
  where
    block =
        takeWhile (not . isFence) $
            drop 1 $
                dropWhile (not . isFence) $
                    drop 1 $
                        dropWhile (/= "## Module map") $
                            T.lines document
    isFence = T.isPrefixOf "```"
    mapLine line = case T.breakOn "  --" line of
        (name, rest)
            | not (T.null rest)
            , isModuleName (T.stripEnd name) ->
                Just (T.stripEnd name)
        _ -> Nothing
    isModuleName name = case T.uncons name of
        Just (first, _) -> Char.isUpper first && T.all nameChar name
        Nothing -> False
    nameChar c = Char.isAlphaNum c || c == '.' || c == '_' || c == '\''


-- | The modules with no line in the map, then the map lines naming no module.
mapProblems :: [Text] -> [Text] -> [Text]
mapProblems modules mapped =
    [m <> " has no line in " <> T.pack mapFile | m <- sort modules, m `notElem` mapped]
        <> [ "the map names " <> m <> ", which is not a module under " <> T.pack sourceRoot
           | m <- mapped
           , m `notElem` modules
           ]


-- | The wiring modules (Console.AgentSessionTools.Command.*) over the wiring
-- limit, then every module over the size limit. Main is 'mainProblems''s.
sizeProblems :: [Module] -> [Text]
sizeProblems modules =
    [ m.name
        <> " has "
        <> showT n
        <> " lines, more than the wiring limit "
        <> showT wiringLimit
        <> ": move the decision to a command module"
    | m <- modules
    , "Console.AgentSessionTools.Command." `T.isPrefixOf` m.name
    , let n = lineCount m.text
    , n > wiringLimit
    ]
        <> [ m.name
                <> " has "
                <> showT n
                <> " lines, more than the size limit "
                <> showT sizeLimit
                <> ": split by topic"
           | m <- modules
           , let n = lineCount m.text
           , n > sizeLimit
           ]


-- | Each module with more importers outside its own tree (the module and its
-- submodules) than the fan-in limit, with the count.
fanIn :: [Module] -> [(Text, Int)]
fanIn modules =
    [ (m.name, n)
    | m <- modules
    , let n = length [() | o <- modules, not (inTree m.name o.name), m.name `elem` imports o.text]
    , n > fanInLimit
    ]
  where
    inTree owner other = other == owner || (owner <> ".") `T.isPrefixOf` other


-- | The fan-in finding as one line, for the test's output.
fanInReport :: [Module] -> String
fanInReport modules = case fanIn modules of
    [] -> "no module is imported by more than " <> show fanInLimit <> " modules outside its tree"
    wide -> intercalate "; " (map one wide)
  where
    one (m, n) = T.unpack m <> " is imported by " <> show n <> " modules outside its tree"


-- | Each line over the line-length limit, by file and line, except in a file
-- known to break it; a known file that is clean is reported so its entry
-- comes off.
longLineProblems :: [(FilePath, Text)] -> [Text]
longLineProblems files =
    concat
        [ if path `elem` knownLongLines
            then [T.pack path <> " has no line over the limit any more: remove it from knownLongLines" | null long]
            else
                [ T.pack path <> ":" <> showT n <> " is " <> showT len <> " characters, over " <> showT lineLengthLimit
                | (n, len) <- long
                ]
        | (path, text) <- files
        , let long = [(n, T.length l) | (n, l) <- zip [1 :: Int ..] (T.lines text), T.length l > lineLengthLimit]
        ]


-- | Every mode name below the program's: the groups' words and the commands'.
commandWordsOf :: Mode a -> [String]
commandWordsOf mode = concat [lastWord m : commandWordsOf m | m <- fromGroup mode.modeGroupModes]
  where
    lastWord m = case reverse $ concatMap words $ take 1 m.modeNames of
        w : _ -> w
        [] -> ""


-- | Every distinct long flag name of every mode below the program's, cmdargs'
-- own help and version flags left out.
flagsOf :: Mode a -> [String]
flagsOf mode = nub $ concatMap longNames $ modesBelow mode
  where
    longNames m = [n | f <- fromGroup m.modeGroupFlags, n <- flagNames f, length n > 1, n `notElem` cmdargsOwn]
    cmdargsOwn = ["help", "version", "numeric-version"]
    modesBelow m = m : concatMap modesBelow (fromGroup m.modeGroupModes)


-- | The counts past their budgets.
budgetProblems :: [String] -> [String] -> [Text]
budgetProblems commandWords flags =
    [ showT (length commandWords) <> " command words, more than the budget " <> showT commandWordBudget <> overBudget
    | length commandWords > commandWordBudget
    ]
        <> [ showT (length flags) <> " flags, more than the budget " <> showT flagBudget <> overBudget
           | length flags > flagBudget
           ]


-- | What a count past its budget asks for.
overBudget :: Text
overBudget = ": retire or merge one"


-- | The counts as one line, for the test's output.
budgetReport :: [String] -> [String] -> String
budgetReport commandWords flags =
    show (length commandWords)
        <> " of "
        <> show commandWordBudget
        <> " command words ("
        <> unwords commandWords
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
    [ T.takeWhile (\c -> c /= ' ' && c /= '(') $ dropQualified rest
    | line <- T.lines text
    , Just rest <- [T.stripPrefix "import " line]
    ]
  where
    dropQualified rest = maybe rest T.stripStart $ T.stripPrefix "qualified " rest


-- | The modules under a source folder, by name and text.
sourceModules :: FilePath -> IO [Module]
sourceModules root = map (\(path, text) -> Module (toName path) text) <$> sourceFiles root
  where
    toName path = T.intercalate "." $ map T.pack $ drop 1 $ splitDirectories $ dropExtension path


-- | Every Haskell file under a folder, by path and text.
sourceFiles :: FilePath -> IO [(FilePath, Text)]
sourceFiles root = go root >>= mapM (\path -> (path,) <$> T.readFile path)
  where
    go dir = do
        entries <- listDirectory dir
        concat
            <$> mapM
                ( \e -> do
                    let path = dir </> e
                    isDir <- doesDirectoryExist path
                    under isDir path
                )
                entries
    under isDir path
        | isDir = go path
        | takeExtension path == ".hs" = pure [path]
        | otherwise = pure []


-- | A map document for the decoys: the heading, then the lines in one block.
mapDocument :: [Text] -> Text
mapDocument lines' = T.unlines $ ["## Module map", "", "```"] <> lines' <> ["```"]


-- | A text of this many comment lines.
padding :: Int -> Text
padding n = T.unlines $ replicate n "-- padding"


-- | The lines of a text.
lineCount :: Text -> Int
lineCount = length . T.lines


-- | A number as text.
showT :: Int -> Text
showT = T.pack . show
