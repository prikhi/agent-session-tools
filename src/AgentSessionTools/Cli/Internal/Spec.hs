{- | The command line's machinery over cmdargs' Explicit interface: a
'Node' is a command ('leaf', from its 'Spec') or a group of them
('group'), named by its own word ('nodeWord'), a group told by
'isGroupNode'; every command takes the
shared flags, @--help@ and
@--version@, and a group takes the shared flags before its command word
and carries them into the command. A listing (the @Commands:@ block of
the program's help or of a group's help) shows each command and group
by its word and its summary, one line each; a command's own help is
built from its spec ('commandHelp'): what it does, then its exit codes
from the spec's own list, its request count and the state files it
reads; 'toolVersion'
is the text @--version@ prints. A flag is built by 'switch' (yes or no)
or 'valued' (a value through a 'Parse'); 'nonEmptyText' is the 'Parse'
of a text that is not empty; 'pageLine' is the tail of the line a help
names a @docs/use/@ page in. Three shared parses live here: 'parseBoundFlag',
a wait's @--bound SECS@ (at most 'longestBound') with its help
('boundHelp'); 'parseSince',
the parse of a @--since TIME@ flag, RFC 3339 with a zone, with the two
forms its help and its refusal show ('sinceForms'); and
'parseSessionRaw', the parse of a @SESSION@ word (a session id, or a
path when it holds a @/@ or ends in @.jsonl@).
-}
module AgentSessionTools.Cli.Internal.Spec
    ( Node (..)
    , Spec (..)
    , leaf
    , group
    , nodeWord
    , isGroupNode
    , commandHelp
    , Parse
    , valued
    , switch
    , nonEmptyText
    , parseBoundFlag
    , longestBound
    , boundHelp
    , pageLine
    , parseSince
    , sinceForms
    , parseSessionRaw
    , toolVersion
    ) where

import Data.Bifunctor (first)
import Data.Either (isRight)
import Data.List (intercalate, isPrefixOf)
import Data.Maybe (fromMaybe, listToMaybe)
import Data.Time (UTCTime, ZonedTime, zonedTimeToUTC)
import Data.Time.Format.ISO8601 (iso8601ParseM)
import Data.Version (showVersion)
import System.Console.CmdArgs.Explicit
    ( Arg (..)
    , Flag (..)
    , Group (..)
    , Help
    , HelpFormat (..)
    , Mode (..)
    , Name
    , Update
    , flagBool
    , flagHelpFormat
    , flagNumericVersion
    , flagReq
    , flagVersion
    , helpText
    , modeEmpty
    , process
    , remap2
    , toGroup
    )
import System.Console.CmdArgs.Text (showText)
import System.Exit (ExitCode (..))
import Text.Read (readMaybe)

import Data.Text qualified as T

import AgentSessionTools.Cli.Types (Command, CommandLineError (..), Invocation (..), Parsed (..), Shared (..))
import AgentSessionTools.Exit (Exit, exitCode)
import AgentSessionTools.GitHub.Types (Seconds (..))
import AgentSessionTools.Page.Types (UsePage, usePageFile)
import AgentSessionTools.Profile (ProfileName (..))
import AgentSessionTools.Transcript.Types (SessionRef, parseSessionRef)
import Paths_agent_session_tools (version)


-- | A command or a group of commands. 'shape' is its mode for listings,
-- named by its own word and holding its summary; 'parse' reads the
-- arguments after its word, given the shared options read so far and
-- the words before it, and builds the mode its own help comes from.
data Node = Node
    { shape :: Mode ()
    -- ^ The mode a listing shows: the word and the summary.
    , parse :: Shared -> [String] -> [String] -> Either CommandLineError Parsed
    -- ^ The parser: the shared options so far, the words before this
    -- node's, the arguments after it.
    }


-- | One command, defined once: its word and help, what its help derives
-- from, the value its flags and arguments build, and how that value
-- becomes the command.
data Spec b = Spec
    { name :: Name
    -- ^ The command's word.
    , summary :: Help
    -- ^ The one line a listing shows after the word: what the command
    -- answers, in one clause.
    , help :: Help
    -- ^ What the command does, in a sentence or two.
    , exits :: [(Exit, Help)]
    -- ^ The exits the command ends with beyond 2 and 6, each with what
    -- it means here; the one list, beside the report's exit function.
    , requests :: Int
    -- ^ Requests to GitHub per run.
    , stateFiles :: Help
    -- ^ The state files the command reads, named, or @none@.
    , start :: b
    -- ^ Before any flag or argument.
    , flags :: [Flag b]
    -- ^ Its own flags, after the shared ones in help.
    , arguments :: ([Arg b], Maybe (Arg b))
    -- ^ Its positional arguments in order, and what takes the rest.
    , finish :: Shared -> b -> Either String Command
    -- ^ At the line's end, from the shared options (which no command
    -- reads here, hence the @\\_@ at every site) and the command's own
    -- value: the required values, and the rules across flags, checked in
    -- one place.
    }


-- | A command's line so far: the shared options, its own value, the
-- text to print instead of running (help, the version), and the first
-- positional argument the command's parser refused.
data LineSoFar b = LineSoFar
    { shared :: Shared
    -- ^ The shared options read so far.
    , own :: b
    -- ^ The command's own value so far.
    , shown :: Maybe String
    -- ^ Text to print instead of running, once a flag asked for it.
    , refused :: Maybe String
    -- ^ The first positional argument's refusal, in the parser's words;
    -- held until the line's end, so cmdargs never wraps it in its own.
    }


-- | A group's line so far: the shared options, and whether a flag asked
-- for text to print.
data GroupLine = GroupLine
    { shared :: Shared
    -- ^ The shared options read before the command word.
    , shown :: Maybe String
    -- ^ Text to print instead of running: help, or the version.
    }


-- | The shared options before any flag.
noShared :: Shared
noShared = Shared {profile = Nothing, json = False}


-- | A command's node. A listing shows its summary; its own @--help@ shows
-- its whole help, from the mode 'parse' builds. Every error carries the
-- command's words; @--help@ wins over a missing value, and over a
-- refused argument, because nothing is required until 'finish'; a
-- refused argument is reported in the parser's words alone.
leaf :: Spec b -> Node
leaf spec = Node {shape, parse}
  where
    shape =
        (remap2 (const ()) (const $ startLine noShared spec) $ commandMode spec noShared [spec.name])
            { modeHelp = spec.summary
            }
    parse shared before argv = first (CommandLineError (drop 1 before <> [spec.name])) $ do
        line <- process (commandMode spec shared $ before <> [spec.name]) argv
        case (line.shown, line.refused) of
            (Just text, _) -> Right $ ShowText text
            (Nothing, Just problem) -> Left problem
            (Nothing, Nothing) -> Run . Invocation line.shared <$> spec.finish line.shared line.own


-- | A command's line before any argument.
startLine :: Shared -> Spec b -> LineSoFar b
startLine shared spec = LineSoFar {shared, own = spec.start, shown = Nothing, refused = Nothing}


-- | A command's mode, named by its words, starting from the shared
-- options given.
commandMode :: Spec b -> Shared -> [String] -> Mode (LineSoFar b)
commandMode spec shared commandWords = self
  where
    self =
        (modeEmpty $ startLine shared spec)
            { modeNames = [unwords commandWords]
            , modeHelp = commandHelp spec
            , modeArgs = (map ownArg $ fst spec.arguments, ownArg <$> snd spec.arguments)
            , modeGroupFlags =
                Group
                    { groupUnnamed = []
                    , groupHidden = []
                    , groupNamed =
                        [
                            ( "Common flags"
                            , map (onPart (.shared) setShared) sharedFlags
                                <> map (onPart (.own) setOwn) spec.flags
                                <> textFlags setShown [toolVersion] self id
                            )
                        ]
                    }
            }
    -- A positional argument's refusal is held in the line, the first
    -- one kept, instead of returned to cmdargs, which would wrap it as
    -- "Unhandled argument, <refusal>: <value>".
    ownArg argument = argument {argValue = \raw line -> Right $ held line $ argument.argValue raw line.own}
    held line = either (setRefused line) (`setOwn` line)
    setShared value line = LineSoFar {shared = value, own = line.own, shown = line.shown, refused = line.refused}
    setOwn value line = LineSoFar {shared = line.shared, own = value, shown = line.shown, refused = line.refused}
    setShown value line = LineSoFar {shared = line.shared, own = line.own, shown = Just value, refused = line.refused}
    setRefused line problem =
        LineSoFar
            { shared = line.shared
            , own = line.own
            , shown = line.shown
            , refused = Just $ fromMaybe problem line.refused
            }


-- | A command's help, whole: what it does, then @Exits: N meaning, ...@
-- from its exits, @Requests per run: N@ and @State files: ...@. From a
-- spec with exits @[(Done, "every check passed")]@, 2 requests and no
-- state files the tail is @Exits: 0 every check passed. Requests per
-- run: 2. State files: none.@
commandHelp :: Spec b -> Help
commandHelp spec =
    spec.help
        <> " Exits: "
        <> intercalate ", " [show (code exit) <> " " <> meaning | (exit, meaning) <- spec.exits]
        <> ". Requests per run: "
        <> show spec.requests
        <> ". State files: "
        <> spec.stateFiles
        <> "."
  where
    code exit = case exitCode exit of
        ExitSuccess -> 0 :: Int
        ExitFailure number -> number


-- | A group: its word, its summary (the one line a listing shows after
-- the word), its help, the message when no command follows, and its
-- commands. The first word that is not a flag, nor a shared flag's
-- value, picks a command (by its word, or a unique prefix of it); the
-- shared flags before it are read at the group and carried into the
-- command, so @--json doctor@ and @doctor --json@ say the same. With no
-- command word the group's own flags are read: help (its help, then
-- each command's word and summary), the version, or the message that a
-- command is missing.
group :: Name -> Help -> Help -> String -> [Node] -> Node
group name summary help noCommandProblem children = Node {shape, parse}
  where
    shape = (remap2 (const ()) (const $ GroupLine noShared Nothing) $ groupMode noShared [name]) {modeHelp = summary}
    parse shared before argv = case commandWordAt mode argv of
        Nothing ->
            atGroup argv >>= \line -> case line.shown of
                Just text -> Right $ ShowText text
                Nothing -> Left $ usage noCommandProblem
        Just index -> do
            let (leading, afterLeading) = splitAt index argv
                word = fromMaybe "" $ listToMaybe afterLeading
            child <- childFor word
            line <- atGroup leading
            case line.shown of
                Just text -> Right $ ShowText text
                Nothing -> child.parse line.shared commandWords (drop 1 afterLeading)
      where
        commandWords = before <> [name]
        mode = groupMode shared commandWords
        atGroup = first usage . process mode
        usage = CommandLineError (drop 1 commandWords)
        childFor word = case filter ((== word) . fst) named of
            (_, child) : _ -> Right child
            [] -> case filter ((word `isPrefixOf`) . fst) named of
                [(_, child)] -> Right child
                [] -> Left $ usage $ "unknown command " <> word <> "; give one of: " <> known
                several ->
                    Left $ usage $ "ambiguous command " <> word <> "; it begins " <> intercalate ", " (map fst several)
    named = [(nodeWord child, child) | child <- children]
    known = intercalate ", " $ map fst named
    groupMode shared commandWords = self
      where
        self =
            (modeEmpty $ GroupLine shared Nothing)
                { modeNames = [unwords commandWords]
                , modeHelp = help
                , modeGroupModes =
                    toGroup [remap2 (const $ GroupLine noShared Nothing) (const ()) child.shape | child <- children]
                , modeGroupFlags =
                    toGroup $
                        map (onPart (.shared) setShared) sharedFlags
                            <> textFlags setShown [] self oneMode
                }
    setShared value line = GroupLine {shared = value, shown = line.shown}
    setShown text line = GroupLine {shared = line.shared, shown = Just text}
    oneMode = \case
        HelpFormatDefault -> HelpFormatOne
        other -> other


-- | A node's own word: the last word of its mode's name, which is its
-- whole path. From the mode named @agent-session-tools checks@ it is
-- @checks@.
nodeWord :: Node -> Name
nodeWord node = fromMaybe "" $ listToMaybe node.shape.modeNames >>= listToMaybe . reverse . words


-- | Whether a node is a group: its listing mode holds its commands' modes,
-- where a command's holds none. From @checks@ it is true; from @doctor@,
-- false.
isGroupNode :: Node -> Bool
isGroupNode node = not $ null $ groupUnnamed node.shape.modeGroupModes


-- | The index of the command word in the arguments: the first word that
-- is not a flag and not a flag's value, found by reading the words
-- before it as the group's own flags. In @--profile p scan --json@ it is
-- 2; in @scan --json@ it is 0; @--json@ alone has none.
commandWordAt :: Mode GroupLine -> [String] -> Maybe Int
commandWordAt mode argv =
    listToMaybe
        [ index
        | (index, word) <- zip [0 ..] argv
        , not ("-" `isPrefixOf` word)
        , isRight $ process mode $ take index argv
        ]


-- | @--help@ (with cmdargs' formats), @--version@ and @--numeric-version@,
-- each setting the text to print; help has the header lines given.
textFlags :: (String -> a -> a) -> [String] -> Mode a -> (HelpFormat -> HelpFormat) -> [Flag a]
textFlags set header self format =
    [ flagHelpFormat $ \helpFormat textFormat -> set $ showText textFormat $ helpText header (format helpFormat) self
    , flagVersion $ set $ toolVersion <> "\n"
    , flagNumericVersion $ set $ showVersion version <> "\n"
    ]


-- | @agent-session-tools <version>@.
toolVersion :: String
toolVersion = "agent-session-tools " <> showVersion version


-- | The flags every command takes.
sharedFlags :: [Flag Shared]
sharedFlags =
    [ valued
        ["profile"]
        "NAME"
        "Use this profile instead of the one matching the checkout's origin"
        (fmap ProfileName . nonEmptyText)
        $ \value shared -> shared {profile = Just value}
    , switch ["json"] "Print the typed report as JSON instead of text" $ \on shared -> shared {json = on}
    ]


-- | A yes-or-no flag (names: the long one first); an error names the
-- flag.
switch :: [Name] -> Help -> (Bool -> a -> a) -> Flag a
switch names help set = plain {flagValue = \raw value -> first (named <>) $ plain.flagValue raw value}
  where
    plain = flagBool names set help
    named = "--" <> concat (take 1 names) <> ": "


-- | A value's parser; 'Left' says what was wanted.
type Parse a = String -> Either String a


-- | A flag taking a value (names: the long one first), parsed into its
-- type as it is read; an error names the flag. The placeholder is the
-- value's name in help (@NAME@).
valued :: [Name] -> String -> Help -> Parse v -> (v -> a -> a) -> Flag a
valued names placeholder help parse set = flagReq names update placeholder help
  where
    update raw value = first (("--" <> concat (take 1 names) <> ": ") <>) $ (`set` value) <$> parse raw


-- | A value that is not empty.
nonEmptyText :: Parse T.Text
nonEmptyText = \case
    "" -> Left "give a value, not an empty one"
    raw -> Right $ T.pack raw


-- | A wait's @--bound SECS@: not empty, then whole seconds from 1 to
-- 'longestBound', the first clause that fits winning; the one parse
-- @gate wait@ and @watch@ share. A bound at or over the harness's
-- ceiling ('AgentSessionTools.Profile.harnessCeiling') is taken, since a background command runs
-- past it, and the command's @docs/use/@ page says so (its help points
-- there: 'boundHelp'); the profile's
-- @bound-seconds@ keys keep the ceiling's rule
-- ('AgentSessionTools.Profile.parseBound'), since a plain call is a
-- foreground one. From @600@ it is 600 s; from @7201@, a refusal naming
-- 7200.
parseBoundFlag :: Parse Seconds
parseBoundFlag raw = do
    text <- nonEmptyText raw
    case readMaybe $ T.unpack text of
        Just number
            | number < 1 -> Left $ "give a whole number above 0, not " <> show number
            | number > toInteger longestBound.unSeconds ->
                Left $
                    "a bound is at most "
                        <> show longestBound.unSeconds
                        <> " s (two hours, the cap on the bound a call gives), not "
                        <> show number
            | otherwise -> Right $ Seconds $ fromInteger number
        Nothing -> Left $ "give whole seconds, not " <> raw


-- | The longest bound a call may give: two hours, a cap on a mistyped
-- bound, set at the longest the harness's REPL tool awaits one shell
-- command (its @$@ documents a timeout of at most 7200000 ms).
longestBound :: Seconds
longestBound = Seconds 7200


-- | The tail of the line a help names a @docs/use/@ page in, the same
-- form in every help that names one: the page's file ('usePageFile'), the
-- section the help's reader wants, named as a section of it, and the
-- @page@ command that prints the page, by the word given; the help writes
-- the lead. From 'ScanPage', @When scan finds no merge base@ and @scan@ it
-- is @docs/use/scan.md, section \"When scan finds no merge base\";
-- agent-session-tools page scan prints it.@
pageLine :: UsePage -> String -> String -> Help
pageLine usePage section commandWord =
    usePageFile usePage
        <> ", section \""
        <> section
        <> "\"; agent-session-tools page "
        <> commandWord
        <> " prints it."


-- | The help of a wait's @--bound SECS@, for the command whose profile
-- table (@gate@ or @watch@) holds the default, and the section of the
-- command's @docs/use/@ page that gives the bound's cap ('longestBound',
-- past which a bound is refused) and when a wait runs in the background:
-- the one text @gate wait@ and @watch@ share, with no figure of a limit.
-- From @gate@ and @The three rules under a tool timeout@ it is @Report
-- after SECS, not the [gate] bound-seconds; its cap and a background call:
-- section \"The three rules under a tool timeout\"@.
boundHelp :: String -> String -> Help
boundHelp table section =
    "Report after SECS, not the ["
        <> table
        <> "] bound-seconds; its cap and a background call: section \""
        <> section
        <> "\""


-- | The two forms a @--since TIME@ takes, as its help and its refusal
-- show them.
sinceForms :: String
sinceForms = "2026-12-19T03:00:00Z or 2026-12-19T03:00:00+05:00"


-- | The parse of a @--since TIME@ flag, the first clause that fits
-- winning: RFC 3339 at @UTCTime@ (@2026-12-19T03:00:00Z@, a fraction of
-- a second allowed); else at @ZonedTime@ read as UTC
-- (@2026-12-19T03:00:00+05:00@ is 2026-12-18T22:00:00Z); else refused,
-- naming the two forms, since a bare date or a time without a zone
-- would be a guess. Through @time@'s "Data.Time.Format.ISO8601".
parseSince :: Parse UTCTime
parseSince raw
    | Just time <- iso8601ParseM raw :: Maybe UTCTime = Right time
    | Just zoned <- iso8601ParseM raw :: Maybe ZonedTime = Right $ zonedTimeToUTC zoned
    | otherwise = Left $ "TIME is RFC 3339 with a zone, " <> sinceForms <> ", not " <> raw


-- | A session reference from its raw command-line word, through the
-- session reference's parser ('parseSessionRef'), refused in the
-- parser's words, which name @SESSION@; the one parse the @transcript@
-- and @census@ commands share. From @a/b.jsonl@ it is the path; from
-- @example-session@, the id.
parseSessionRaw :: Parse SessionRef
parseSessionRaw raw = first T.unpack $ parseSessionRef $ T.pack raw


-- | A flag over a part of a larger value.
onPart :: (whole -> part) -> (part -> whole -> whole) -> Flag part -> Flag whole
onPart get set flag = flag {flagValue = onUpdate get set flag.flagValue}


-- | An update over a part of a larger value.
onUpdate :: (whole -> part) -> (part -> whole -> whole) -> Update part -> Update whole
onUpdate get set update raw whole = (`set` whole) <$> update raw (get whole)
