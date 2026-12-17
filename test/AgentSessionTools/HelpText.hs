{- | The program's shape read from its own @--help@, as an agent reads
it: every command the help lists, each group's help opened in turn, and
the long flags each help names. The command-line tests and the module
rules count the command words and the flags from here, so the budgets
are checked against what the help prints, not against the parser's
internals.
-}
module AgentSessionTools.HelpText
    ( helpOf
    , programCommands
    , commandWords
    , flagWords
    , programFlags
    ) where

import Data.List (nub)
import Data.Maybe (fromMaybe, listToMaybe, mapMaybe)
import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Cli (parseArgv)
import AgentSessionTools.Cli.Types (Parsed (..))


-- | What @--help@ prints for the words, if they name a command or group.
helpOf :: [String] -> Maybe Text
helpOf path =
    either (const Nothing) Just (parseArgv $ path <> ["--help"]) >>= \case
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
commandWords help = mapMaybe wordOf listed
  where
    listed = takeWhile (not . T.null . T.strip) $ drop 1 $ dropWhile (/= "Commands:") $ T.lines help
    wordOf line = do
        rest <- T.stripPrefix "  " line
        if " " `T.isPrefixOf` rest then Nothing else T.unpack <$> listToMaybe (T.words rest)


-- | The long flags a help names, cmdargs' own (@--help@, @--version@,
-- @--numeric-version@) left out: on each line of the flag table, the
-- first word starting with @--@, up to its @=@. A flag table line is
-- one cmdargs lays out as a flag then its help: it starts with a dash
-- and holds a run of two or more spaces (the help column); a flag
-- spelled in the prose of a description, which cmdargs reflows with
-- single spaces, is not one the help provides.
flagWords :: Text -> [String]
flagWords help = nub $ mapMaybe flagOf $ filter tableLine $ map T.stripStart $ T.lines help
  where
    tableLine line = "-" `T.isPrefixOf` line && "  " `T.isInfixOf` line
    flagOf line = case filter ("--" `T.isPrefixOf`) $ take 2 $ T.words line of
        word : _
            | name <- T.unpack $ T.drop 2 $ T.takeWhile (/= '=') word
            , name `notElem` cmdargsOwn ->
                Just name
        _ -> Nothing
    cmdargsOwn = ["help", "version", "numeric-version"]


-- | Every distinct long flag of the program and its commands, from their
-- helps.
programFlags :: [String]
programFlags = nub $ concatMap (flagWords . fromMaybe "" . helpOf) $ [] : programCommands
