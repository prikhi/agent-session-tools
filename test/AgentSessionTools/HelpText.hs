{- | The program's shape read from its own @--help@, as an agent reads
it: every command the help lists, each group's help opened in turn, the
long flags each help names, a help's description paragraph and its flag
entries as rendered, and a listing's lines (the @Commands:@ block of the
program's help or of a group's help). The command-line tests and the
module rules count the command words and the flags from here, and the
help budget measures a help's parts from here, so the budgets are checked
against what the help prints, not against the parser's internals.
-}
module AgentSessionTools.HelpText
    ( helpOf
    , programCommands
    , commandWords
    , listingLines
    , flagWords
    , programFlags
    , descriptionLines
    , flagEntries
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
commandWords help = mapMaybe wordOf $ listingLines help
  where
    wordOf line = do
        rest <- T.stripPrefix "  " line
        if " " `T.isPrefixOf` rest then Nothing else T.unpack <$> listToMaybe (T.words rest)


-- | Every line of a help's @Commands:@ list, a wrapped line included:
-- the lines after the heading up to the blank line that ends the list;
-- none for a help with no list. From @Commands:@, @  post  Post it, at@,
-- @        length@ and a blank line, the lines are the second and the
-- third.
listingLines :: Text -> [Text]
listingLines help = takeWhile (not . T.null . T.strip) $ drop 1 $ dropWhile (/= "Commands:") $ T.lines help


-- | A command's description paragraph as rendered: the lines after the
-- usage line (the line holding @[OPTIONS]@) up to the blank line before
-- the flag table's heading. From the version line, a blank, the usage
-- line, two lines of text, a blank and @Common flags:@, it is the two
-- lines of text.
descriptionLines :: Text -> [Text]
descriptionLines help =
    takeWhile (not . T.null . T.strip) $ drop 1 $ dropWhile (not . ("[OPTIONS]" `T.isInfixOf`)) $ T.lines help


-- | A command's flag entries as rendered, each its lines: the table after
-- the @Common flags:@ heading, an entry starting at a line whose first
-- character that is not a space is @-@ with at most six spaces before
-- it, and running over the lines indented past that, to the entry's
-- text column. A wrapped line can itself start with @--@ at the text
-- column, so an entry's first line is told by its indent, not by its
-- first character. From @     --json   JSON@, @                text@ and
-- @  -? --help  Help@ the entries are the first two lines and the third.
flagEntries :: Text -> [[Text]]
flagEntries help = reverse $ map reverse $ foldl' gather [] table
  where
    table = filter (not . T.null . T.strip) $ drop 1 $ dropWhile (/= "Common flags:") $ T.lines help
    -- The entries so far, newest first, each its lines newest first.
    gather entries line
        | startsEntry line = [line] : entries
        | otherwise = case entries of
            entry : rest -> (line : entry) : rest
            [] -> [[line]]
    startsEntry line = "-" `T.isPrefixOf` T.stripStart line && T.length (T.takeWhile (== ' ') line) <= 6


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
