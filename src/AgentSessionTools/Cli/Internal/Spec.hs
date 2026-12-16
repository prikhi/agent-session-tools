{- | The command line's machinery over cmdargs' Explicit interface: a
'Node' is a command ('leaf', from its 'Spec') or a group of them
('group'); every command takes the shared flags, @--help@ and
@--version@. A command's help is built from its spec: what it does, then
its exit codes from the report type's exits, its request count and the
state files it reads, so none of the three is kept by hand. Only
"AgentSessionTools.Cli" and its modules use it.
-}
module AgentSessionTools.Cli.Internal.Spec
    ( Node (..)
    , Spec (..)
    , leaf
    , group
    , commandHelp
    , Parse
    , valued
    , switch
    , nonEmptyText
    , toolVersion
    ) where

import Data.Bifunctor (first)
import Data.List (intercalate, isPrefixOf)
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

import Data.Text qualified as T

import AgentSessionTools.Cli.Types (Command, Invocation (..), Parsed (..), Shared (..), UsageError (..))
import AgentSessionTools.Exit (Exit, exitCode)
import AgentSessionTools.Profile (ProfileName (..))
import Paths_agent_session_tools (version)


-- | A command or a group of commands. 'shape' is its mode for listings
-- and help, named by its own word; 'parse' reads the arguments after its
-- word, given the words before it.
data Node = Node
    { shape :: Mode ()
    , parse :: [String] -> [String] -> Either UsageError Parsed
    }


-- | One command, defined once: its word and help, what its help derives
-- from, the value its flags and arguments build, and how that value
-- becomes the command.
data Spec b = Spec
    { name :: Name
    , help :: Help
    -- ^ What the command does, in a sentence or two.
    , exits :: [(Exit, Help)]
    -- ^ The exits the command ends with beyond 2 and 6, each with what
    -- it means here; the list is the report type's.
    , requests :: Int
    -- ^ Requests to GitHub per run.
    , stateFiles :: Help
    -- ^ The state files the command reads, named, or @none@.
    , start :: b
    -- ^ Before any flag or argument.
    , flags :: [Flag b]
    -- ^ Its own flags, after the shared ones in help.
    , args :: ([Arg b], Maybe (Arg b))
    -- ^ Its positional arguments in order, and what takes the rest.
    , finish :: Shared -> b -> Either String Command
    -- ^ At the line's end: the required values, and the rules across
    -- flags, checked in one place.
    }


-- | A command's line so far: the shared options, its own value, and the
-- text to print instead of running (help, the version).
data Draft b = Draft
    { shared :: Shared
    , own :: b
    , shown :: Maybe String
    }


-- | A group's line: a command picked, text to print, or neither.
data Pick
    = Picked Node
    | Shown String
    | NoCommand


-- | A command's node. Every error carries the command's words; @--help@
-- wins over a missing value because nothing is required until 'finish'.
leaf :: Spec b -> Node
leaf spec = Node {shape = remap2 (const ()) (const startDraft) $ commandMode [spec.name], parse}
  where
    startDraft = Draft {shared = Shared {profile = Nothing, json = False}, own = spec.start, shown = Nothing}
    parse before argv = first (UsageError (drop 1 before <> [spec.name])) $ do
        line <- process (commandMode $ before <> [spec.name]) argv
        case line.shown of
            Just text -> Right $ ShowText text
            Nothing -> Run . Invocation line.shared <$> spec.finish line.shared line.own
    commandMode words' = self
      where
        self =
            (modeEmpty startDraft)
                { modeNames = [unwords words']
                , modeHelp = commandHelp spec
                , modeArgs = (map ownArg $ fst spec.args, ownArg <$> snd spec.args)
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
    ownArg a = a {argValue = onUpdate (.own) setOwn a.argValue}
    setShared v d = Draft {shared = v, own = d.own, shown = d.shown}
    setOwn v d = Draft {shared = d.shared, own = v, shown = d.shown}
    setShown v d = Draft {shared = d.shared, own = d.own, shown = Just v}


-- | A command's help, whole: what it does, then @Exits: N meaning, ...@
-- from its exits, @Requests per run: N@ and @State files: ...@. From a
-- spec with exits @[(Done, "every check passed")]@, 2 requests and no
-- state files the tail is @Exits: 0 every check passed. Requests per
-- run: 2. State files: none.@
commandHelp :: Spec b -> Help
commandHelp spec =
    spec.help
        <> " Exits: "
        <> intercalate ", " [show (code e) <> " " <> meaning | (e, meaning) <- spec.exits]
        <> ". Requests per run: "
        <> show spec.requests
        <> ". State files: "
        <> spec.stateFiles
        <> "."
  where
    code e = case exitCode e of
        ExitSuccess -> 0 :: Int
        ExitFailure n -> n


-- | A group: its word, help, the message when no command follows, and
-- its commands. The first argument picks a command when it is not a flag
-- (cmdargs' own lookup: a unique prefix will do); otherwise the group's
-- own flags are read.
group :: Name -> Help -> String -> [Node] -> Node
group name help refusal children = Node {shape = remap2 (const ()) (const NoCommand) $ groupMode [name], parse}
  where
    parse before argv = case argv of
        word : _
            | not ("-" `isPrefixOf` word)
            , not (any (word `isPrefixOf`) childNames) ->
                Left $ UsageError (drop 1 words') $ "unknown command " <> word <> "; give one of: " <> known
        _ ->
            first (UsageError $ drop 1 words') (process (groupMode words') picking) >>= \case
                Picked child -> child.parse words' rest
                Shown text -> Right $ ShowText text
                NoCommand -> Left $ UsageError (drop 1 words') refusal
      where
        words' = before <> [name]
        (picking, rest) = case argv of
            word : more | not ("-" `isPrefixOf` word) -> ([word], more)
            _ -> (argv, [])
    -- A mode's name is its whole path ("agent-session-tools doctor"); the child's own word is the last.
    childNames = concatMap ownWord children
    ownWord child = [lastWord | modeName <- take 1 child.shape.modeNames, lastWord : _ <- [reverse $ words modeName]]
    known = intercalate ", " childNames
    groupMode words' = self
      where
        self =
            (modeEmpty NoCommand)
                { modeNames = [unwords words']
                , modeHelp = help
                , modeGroupModes = toGroup [remap2 (const $ Picked child) (const ()) child.shape | child <- children]
                , modeGroupFlags = toGroup $ textFlags (const . Shown) [] self oneMode
                }
    oneMode = \case
        HelpFormatDefault -> HelpFormatOne
        other -> other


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
        "Use this profile instead of the one the checkout's origin picks"
        (fmap ProfileName . nonEmptyText)
        $ \v s -> s {profile = Just v}
    , switch ["json"] "Print the typed report as JSON instead of text" $ \on s -> s {json = on}
    ]


-- | A yes-or-no flag (names: the long one first); an error names the
-- flag.
switch :: [Name] -> Help -> (Bool -> a -> a) -> Flag a
switch names help set = plain {flagValue = \raw a -> first (named <>) $ plain.flagValue raw a}
  where
    plain = flagBool names set help
    named = "--" <> concat (take 1 names) <> ": "


-- | A value's parser; 'Left' says what was wanted.
type Parse a = String -> Either String a


-- | A flag taking a value (names: the long one first), parsed into its
-- type as it is read; an error names the flag.
valued :: [Name] -> String -> Help -> Parse v -> (v -> a -> a) -> Flag a
valued names typ help parse set = flagReq names update typ help
  where
    update raw a = first (("--" <> concat (take 1 names) <> ": ") <>) $ (`set` a) <$> parse raw


-- | A value that is not empty.
nonEmptyText :: Parse T.Text
nonEmptyText = \case
    "" -> Left "give a value, not an empty one"
    raw -> Right $ T.pack raw


-- | A flag over a part of a larger value.
onPart :: (whole -> part) -> (part -> whole -> whole) -> Flag part -> Flag whole
onPart get set f = f {flagValue = onUpdate get set f.flagValue}


-- | An update over a part of a larger value.
onUpdate :: (whole -> part) -> (part -> whole -> whole) -> Update part -> Update whole
onUpdate get set update raw whole = (`set` whole) <$> update raw (get whole)
