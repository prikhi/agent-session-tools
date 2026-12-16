{- | The command line: a table of argument lists and the commands they
parse to, help and version at every level, the refusals of each
validated flag, a round trip from generated invocations to arguments and
back, and the laws of docs/agents/cli.md over every command the
program's help lists, read through 'parseArgs': every help is ASCII,
says what its exit codes mean, states its request count and its state
files; the exits in a help are the report type's; every command has a
row in the parse table.
-}
module AgentSessionTools.CliTest
    ( tests
    ) where

import Control.Monad (forM_)
import Data.Char (isDigit)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Hedgehog (Gen, forAll, property, (===))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))
import Test.Tasty.Hedgehog (testProperty)

import Data.Text qualified as T
import Hedgehog.Gen qualified as Gen
import Hedgehog.Range qualified as Range

import AgentSessionTools.Assert (assertContains, assertLeft, assertPlainAscii)
import AgentSessionTools.Cli (parseArgs)
import AgentSessionTools.Cli.Doctor (doctorExitHelp, doctorRequests, scanExitHelp, scanRequests)
import AgentSessionTools.Cli.Types (Command (..), Invocation (..), Parsed (..), Shared (..), UsageError (..))
import AgentSessionTools.Doctor (doctorExits)
import AgentSessionTools.Exit (exitCode)
import AgentSessionTools.Profile (ProfileName (..))
import AgentSessionTools.Scan (scanExits)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Cli"
        [ testGroup "parse table" $ map parsesTo table
        , testGroup "help and version" helpTests
        , testGroup "refusals" refusals
        , testProperty "an invocation rendered as arguments parses back to itself" $ property $ do
            invocation <- forAll invocations
            parseArgs (render invocation) === Right (Run invocation)
        , testCase "no command, an unknown one and a flag before the command are usage errors naming the commands" $ do
            none <- assertLeft $ parseArgs []
            none.commandWords @?= []
            assertContains "doctor" $ T.pack none.problem
            unknown <- assertLeft $ parseArgs ["bogus"]
            unknown.problem @?= "unknown command bogus; give one of: doctor, scan"
            early <- assertLeft $ parseArgs ["--json", "doctor"]
            early.commandWords @?= []
        , testGroup "laws" lawTests
        ]


-- | The laws over every command the program's help lists, each command
-- its own case.
lawTests :: [TestTree]
lawTests =
    [ testCase "every command has a row in the parse table" $
        [unwords path | path <- programCommands, path `notElem` map (take 1 . fst) table] @?= []
    , testCase "the help's command list is read (positive control)" $ do
        commandWords
            ( "t [COMMAND] ... [OPTIONS]\n  Tools.\n\nCommands:\n  post   Post it, at length\n"
                <> "         and on.\n  list   List them\n\n  -? --help  Help\n"
            )
            @?= ["post", "list"]
        commandWords "t post [OPTIONS]\n  Post it.\n\nCommon flags:\n  -v --verbose  Log\n" @?= []
        programCommands @?= [["doctor"], ["scan"]]
    , testGroup
        "a command's help is ASCII, says what its exit codes mean, and states its request count and state files"
        [ testCase (unwords path) $ do
            help <- maybe (assertFailure "no help") pure $ helpOf path
            assertPlainAscii help
            exitProblems help @?= []
            -- cmdargs wraps the help at its own width: the check reads it as one line.
            let flat = T.unwords $ T.words help
            assertContains "Requests per run: " flat
            assertContains "State files: " flat
        | path <- programCommands
        ]
    , testCase "help without exit codes is found; codes pass (positive control)" $ do
        exitProblems "Check the config. Reports a challenge." @?= noCodes
        exitProblems "Do it. Exits: 0 done, 1 broken." @?= []
        exitProblems "Do it. Exits: when it fails" @?= noCodes
    , testCase "the request count in each help is the command's constant, the one checked against the fake" $ do
        requestsIn <$> helpOf ["doctor"] @?= Just doctorRequests
        requestsIn <$> helpOf ["scan"] @?= Just scanRequests
    , testCase "the exits each help lists are the report type's exits, in order" $ do
        map (exitCode . fst) doctorExitHelp @?= map exitCode doctorExits
        map (exitCode . fst) scanExitHelp @?= map exitCode scanExits
        (helpOf ["doctor"] >>= codesIn) @?= Just [0, 1]
        (helpOf ["scan"] >>= codesIn) @?= Just [0, 1]
    ]
  where
    noCodes = ["its help gives no exit codes (\"Exits: N meaning, ...\")"]


-- | What @--help@ prints for the words, if they name a command or group.
helpOf :: [String] -> Maybe Text
helpOf path =
    either (const Nothing) Just (parseArgs $ path <> ["--help"]) >>= \case
        ShowText text -> Just $ T.pack text
        Run _ -> Nothing


-- | Every command the program's help lists, each group's help opened in
-- turn: the words that run it.
programCommands :: [[String]]
programCommands = commandsUnder []


-- | The commands under the words: each one a group's help lists, or the
-- commands of its own list when it has one.
commandsUnder :: [String] -> [[String]]
commandsUnder path =
    [ command
    | name <- commandWords $ fromMaybe "" $ helpOf path
    , let sub = path <> [name]
    , command <- case commandWords $ fromMaybe "" $ helpOf sub of
        [] -> [sub]
        _ -> commandsUnder sub
    ]


-- | The words of a help's @Commands:@ list: each line indented two
-- spaces, up to the blank line that ends the list.
commandWords :: Text -> [String]
commandWords help =
    [ T.unpack name
    | line <- takeWhile (not . T.null . T.strip) $ drop 1 $ dropWhile (/= "Commands:") $ T.lines help
    , Just rest <- [T.stripPrefix "  " line]
    , not $ " " `T.isPrefixOf` rest
    , name : _ <- [T.words rest]
    ]


-- | Why a command's help leaves its exit codes unsaid: no @Exits:@
-- followed by a code.
exitProblems :: Text -> [Text]
exitProblems help
    | codesAfterExits = []
    | otherwise = ["its help gives no exit codes (\"Exits: N meaning, ...\")"]
  where
    ws = T.words help
    codesAfterExits = or [isCode $ T.dropWhileEnd (== ',') code | ("Exits:", code) <- zip ws (drop 1 ws)]
    isCode code = not (T.null code) && T.all isDigit code


-- | The exit codes a help lists after @Exits:@, in order.
codesIn :: Text -> Maybe [Int]
codesIn help = case dropWhile (/= "Exits:") $ T.words help of
    [] -> Nothing
    _ : rest ->
        Just
            [ read $ T.unpack $ T.dropWhileEnd (== ',') w
            | w <- takeWhile (not . T.isSuffixOf ".") rest <> take 1 (dropWhile (not . T.isSuffixOf ".") rest)
            , T.all isDigit (T.dropWhileEnd (`elem` [',', '.']) w)
            , not (T.null (T.dropWhileEnd (`elem` [',', '.']) w))
            ]


-- | The request count a help states after @Requests per run:@.
requestsIn :: Text -> Int
requestsIn help = case dropWhile (/= "Requests") $ T.words help of
    _ : _ : _ : n : _ -> read $ T.unpack $ T.dropWhileEnd (== '.') n
    _ -> -1


-- | One row: the arguments parse to exactly this invocation.
parsesTo :: ([String], Invocation) -> TestTree
parsesTo (argv, expected) = testCase (unwords argv) $ parseArgs argv @?= Right (Run expected)


-- | Every command with representative arguments: long flags, @--flag=value@,
-- unique prefixes of command names, a boolean flag given a value.
table :: [([String], Invocation)]
table =
    [ (["doctor"], plain Doctor)
    , (["doctor", "--json"], Invocation (Shared Nothing True) Doctor)
    , (["doctor", "--profile", "example"], Invocation (Shared (Just $ ProfileName "example") False) Doctor)
    , (["doctor", "--profile=other", "--json"], Invocation (Shared (Just $ ProfileName "other") True) Doctor)
    , (["doc", "--json=no"], plain Doctor)
    , (["scan"], plain Scan)
    , (["scan", "--profile", "example", "--json"], Invocation (Shared (Just $ ProfileName "example") True) Scan)
    , (["sc", "--json"], Invocation (Shared Nothing True) Scan)
    ]
  where
    plain = Invocation (Shared Nothing False)


-- | Every mode, the program included: @--help@ and @-?@ print help and
-- @--version@ prints the version, never a usage error.
helpTests :: [TestTree]
helpTests =
    [ testCase (unwords $ path <> [flag]) $ case parseArgs (path <> [flag]) of
        Right (ShowText _) -> pure ()
        other -> assertFailure $ "expected text to print, got " <> show other
    | path <- modePaths
    , flag <- ["--help", "-?", "--version"]
    ]
        <> [ testCase "the program's help lists its commands; a command's help its flags" $ do
                text <- shown ["--help"]
                mapM_ (`assertContains` text) ["doctor", "scan"]
                doctorHelp <- shown ["doctor", "--help"]
                mapM_ (`assertContains` doctorHelp) ["--profile=NAME", "--json"]
           , testCase "--version is the tool's name and version at every level" $
                forM_ modePaths $ \path -> do
                    text <- shown $ path <> ["--version"]
                    assertContains "agent-session-tools 0." text
           ]
  where
    shown argv = case parseArgs argv of
        Right (ShowText text) -> pure $ T.pack text
        other -> assertFailure $ unwords argv <> ": expected text to print, got " <> show other


-- | The words that lead to each mode.
modePaths :: [[String]]
modePaths = [[], ["doctor"], ["scan"]]


-- | Each validated flag refuses a bad value, naming it; each row's
-- positive control is in the table above.
refusals :: [TestTree]
refusals =
    [ refused "--profile not empty" "--profile" ["doctor", "--profile", ""]
    , refused "--profile needs a value" "--profile" ["scan", "--profile"]
    , refused "a boolean flag's value" "--json" ["doctor", "--json=maybe"]
    , refused "doctor takes no argument" "extra" ["doctor", "extra"]
    , refused "scan takes no argument" "extra" ["scan", "--json", "extra"]
    , refused "an unknown flag" "--bogus" ["doctor", "--bogus"]
    ]


-- | The arguments are a usage error whose problem names the fragment and
-- whose words are the command's.
refused :: String -> Text -> [String] -> TestTree
refused name fragment argv = testCase name $ do
    usage <- assertLeft $ parseArgs argv
    assertContains fragment $ T.pack usage.problem
    usage.commandWords @?= take 1 argv


-- | Generated invocations, within what the command line can say.
invocations :: Gen Invocation
invocations = do
    command <- Gen.enumBounded
    profile <- Gen.maybe $ ProfileName <$> word
    json <- Gen.bool
    pure Invocation {shared = Shared {profile, json}, command}


-- | A value safe as a flag's value: it does not start with a dash.
word :: Gen Text
word =
    T.pack
        <$> ((:) <$> Gen.alphaNum <*> Gen.string (Range.linear 0 12) (Gen.element wordChars))
  where
    wordChars = ['a' .. 'z'] <> ['0' .. '9'] <> "._-"


-- | The arguments that say this invocation, flags in their long form.
render :: Invocation -> [String]
render invocation =
    [commandWord invocation.command]
        <> maybe [] (\p -> ["--profile", T.unpack p.unProfileName]) invocation.shared.profile
        <> ["--json" | invocation.shared.json]
  where
    commandWord = \case
        Doctor -> "doctor"
        Scan -> "scan"
