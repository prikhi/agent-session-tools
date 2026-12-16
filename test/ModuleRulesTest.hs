{- | The module rules (docs/agents/architecture.md, "Module rules") as checks
over the source tree: every @X.Internal@ module is fenced in @.hlint.yaml@
(which the flake's hlint check enforces); the executable's Main stays a
dispatch table (short, importing only the wiring modules, the finish, the
exit and the command line); every @src@ module has its line in the module map
and every map line names a module; the wiring modules stay short; no module
passes the size limit; a module many others import is printed for review.

The limits are named constants below, each with its reason. A number is a
signal for a reader, never a target: a module reshaped to pass a limit is a
miss of its own class.
-}
module ModuleRulesTest
    ( tests
    ) where

import Control.Monad (filterM)
import Data.List (intercalate, sort)
import Data.Maybe (mapMaybe)
import Data.Text (Text)
import System.Directory (doesDirectoryExist, doesFileExist, listDirectory)
import System.FilePath (dropExtension, splitDirectories, takeExtension, (</>))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, testCaseInfo, (@?=))

import Data.Char qualified as Char
import Data.Text qualified as T
import Data.Text.IO qualified as T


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
        ]


-- | The most lines Main and a wiring module may have. Estimated from the tree
-- this repository's shape was measured against (a personal GitHub client, read
-- before the first module here was written): its Main is about 70 lines and
-- its wiring modules are under 150. A wiring module past this holds a decision
-- that belongs in a command module. Re-set from the first measurement of this
-- tree.
wiringLimit :: Int
wiringLimit = 150


-- | The most lines any module may have. Estimated from the same tree: its
-- largest module is about 830 lines and its median about 110. A module past
-- this holds more than one topic and is split by topic. Re-set from the first
-- measurement of this tree.
sizeLimit :: Int
sizeLimit = 500


-- | The fan-in past which a module is printed for review: more importers
-- outside its own tree than this, and a change to it reaches most of the
-- program. Printed, never failed: a shared type or the exit sum is meant to be
-- imported widely. Estimated from the same tree; re-set from the first
-- measurement of this tree.
fanInLimit :: Int
fanInLimit = 10


-- The command words and flags budget goes here, beside the module limits: a
-- count over the command line's specs (AgentSessionTools.Cli.*) against a
-- limit set from the first measurement, with its reason, once the command
-- line exists.

-- | The library's source folder.
sourceRoot :: FilePath
sourceRoot = "src"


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
sourceModules root = go root >>= mapM (\path -> Module (toName path) <$> T.readFile path)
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
    toName path = T.intercalate "." $ map T.pack $ drop 1 $ splitDirectories $ dropExtension path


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
