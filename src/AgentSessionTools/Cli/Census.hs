{- | The @census@ group's specs: @scripts@ and @commands@, each with its
summary, its help, its exit list and its request count (none), and the
command name
each stop line prints ('scriptsCommand', 'commandsCommand'). The
choices here: @[DIR]@ is a path, refused when empty with the words
@DIR is a directory's path, not an empty name@ ('parseDirectory');
@[SESSION...]@ takes the rest of the line, each word through the shared
session parse ('parseSessionRaw'), refused in the parser's words.
-}
module AgentSessionTools.Cli.Census
    ( census
    , scriptsRequests
    , commandsRequests
    , scriptsExitHelp
    , commandsExitHelp
    , scriptsCommand
    , commandsCommand
    ) where

import Data.Bifunctor (first)
import Data.Text (Text)
import System.Console.CmdArgs.Explicit (Arg (..))

import Data.Text qualified as T

import AgentSessionTools.Census.Types (CommandsOptions (..), ScriptsOptions (..))
import AgentSessionTools.Cli.Internal.Spec (Node, Parse, Spec (..), group, leaf, nonEmptyText, parseSessionRaw)
import AgentSessionTools.Cli.Types (Command (..))
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Transcript.Types (SessionRef)


-- | @census@: the two commands.
census :: Node
census =
    group
        censusWord
        "Count what sessions typed by hand, per procedure"
        ( "The census: the commands sessions typed by hand, counted per procedure (a command sessions type "
            <> "again and again; one row of the procedure table), read from the sessions' transcripts (census "
            <> "commands) and from the script files and the fenced shell blocks of Markdown files that a "
            <> "procedure row matches, under the profile's [census] notes-root or the DIR given (census scripts). "
            <> "Each row names its covering command: the command of this tool that does the procedure, when one "
            <> "does. Run it inside a checkout: the profile is the one whose origin matches the checkout's, or "
            <> "the one --profile NAME names. Typical use, at a run's close: census commands (every session, in "
            <> "one call), then census scripts (the notes root); a generic row that two or more sessions typed and "
            <> "that names no covering command is a candidate for a command of this tool, judged at the run's "
            <> "close. One command's flags: census COMMAND --help."
        )
        "give a command (scripts, commands)"
        [scripts, commands]


-- | The @scripts@ command line so far: @DIR@, once read.
newtype ScriptsLine = ScriptsLine {dir :: Maybe FilePath}


-- | The @commands@ command line so far: the @SESSION@ words, in order.
newtype CommandsLine = CommandsLine {sessions :: [SessionRef]}


-- | @census scripts [DIR]@.
scripts :: Node
scripts =
    leaf
        Spec
            { name = scriptsWord
            , summary = "List the scripts and shell blocks under the notes root, by class"
            , help =
                "Run it at a run's close. Print the script files, and the fenced shell blocks of Markdown files "
                    <> "whose body a procedure row matches, under the root (DIR when given, else the profile's "
                    <> "[census] notes-root), one row each: its location (for a block, the file and the line of its "
                    <> "opening fence), its run dir (the first directory under the root; none for a file directly "
                    <> "under it), its class and a hint line (the first line of the file or the block that is not "
                    <> "blank, a comment or setup, cut short; (none) when every line is skipped; every control "
                    <> "character but the tab shown as ?). The class, by the procedure table (the generic rows "
                    <> "built into the tool, GitHub and shell, the profile's [census.procedures] rows and the "
                    <> "notes-root row, which matches the profile's [census] notes-root path): Project when a "
                    <> "profile row or the notes-root row matches; else GenericGitHub when a GitHub row does; else "
                    <> "GenericShell when a shell row does; else OneOff, a file only (a block no row matches is not "
                    <> "listed). The output opens "
                    <> "with a verdict line, OK, or WARN when no [census] table is in use, that counts the script "
                    <> "files and the blocks; then the counts per class and per run dir; then the rows. The walk "
                    <> "never follows a link, never enters .git, and passes over a checkout below the root and a "
                    <> "directory whose name matches a [census] skip-dirs pattern. DIR is a directory's path. "
                    <> "Exits 2 when DIR is not a directory, or a [census.procedures] row is named like a generic "
                    <> "row or notes-root; exits 6, naming the path, when the root, or a directory or a file under "
                    <> "it, could not be read."
            , exits = scriptsExitHelp
            , requests = scriptsRequests
            , stateFiles = "none"
            , start = ScriptsLine {dir = Nothing}
            , flags = []
            , arguments = ([directoryArgument], Nothing)
            , finish = \_ line -> Right $ CensusScripts ScriptsOptions {dir = line.dir}
            }


-- | @census commands [SESSION...]@.
commands :: Node
commands =
    leaf
        Spec
            { name = commandsWord
            , summary = "Rank the procedures the sessions typed by hand"
            , help =
                "Run it at a run's close. Print one row per procedure of the procedure table (the generic rows "
                    <> "built into the tool, the profile's [census.procedures] rows, and the notes-root row: a "
                    <> "Project row matching any command naming the profile's [census] notes-root path), ranked by "
                    <> "its session count, then its command count, then its name. Each row shows its class, its "
                    <> "session count, its command count, the command of this tool that covers it when one does, "
                    <> "and up to two sample commands, each cut and folded to one line, every control character "
                    <> "but the tab shown as ? (whole under --json). The output opens with a verdict line, OK, or "
                    <> "WARN when the profile has no [census] table, that counts the commands, the sessions, the "
                    <> "commands dropped as credential-looking, the commands no row matched and, when any, the "
                    <> "empty session files passed over. SESSION is a session id or a jsonl's path, as transcript "
                    <> "usage takes "
                    <> "it, zero or more; with none, every session under the profile's [transcript] projects-dir "
                    <> "is read, of every project on the machine, an empty jsonl passed over and counted; a "
                    <> "subagent's commands count under its session's id. Exits 2 when a session is not found, or "
                    <> "a [census.procedures] row is named like a generic row or notes-root; exits 6, naming the "
                    <> "dir, or the file and the line, when a dir could not be listed or a path in it read for its "
                    <> "kind, a file could not be read or holds no record (a SESSION named), or a line does not "
                    <> "decode."
            , exits = commandsExitHelp
            , requests = commandsRequests
            , stateFiles = "none"
            , start = CommandsLine {sessions = []}
            , flags = []
            , arguments = ([], Just sessionsArgument)
            , finish = \_ line -> Right $ CensusCommands CommandsOptions {sessions = line.sessions}
            }


-- | @[DIR]@, through 'parseDirectory', set into the line. Not required
-- at cmdargs' level, since the profile's notes root serves when none
-- is given.
directoryArgument :: Arg ScriptsLine
directoryArgument =
    Arg
        { argValue = \raw _ -> (\dir -> ScriptsLine {dir = Just dir}) <$> parseDirectory raw
        , argType = "[DIR]"
        , argRequire = False
        }


-- | @DIR@: a path, refused when empty with the words @DIR is a
-- directory's path, not an empty name@.
parseDirectory :: Parse FilePath
parseDirectory raw = first (const "DIR is a directory's path, not an empty name") $ T.unpack <$> nonEmptyText raw


-- | @[SESSION...]@: each word through the shared session parse,
-- appended to the line in order; giving none means every session under
-- the projects dir.
sessionsArgument :: Arg CommandsLine
sessionsArgument =
    Arg
        { argValue = \raw line -> (`appendSession` line) <$> parseSessionRaw raw
        , argType = "[SESSION...]"
        , argRequire = False
        }
  where
    appendSession session line = CommandsLine {sessions = line.sessions <> [session]}


-- | The group's word.
censusWord :: String
censusWord = "census"


-- | @scripts@'s word.
scriptsWord :: String
scriptsWord = "scripts"


-- | @commands@'s word.
commandsWord :: String
commandsWord = "commands"


-- | @census scripts@ as one text, as the stop lines print a command's
-- name.
scriptsCommand :: Text
scriptsCommand = T.pack $ unwords [censusWord, scriptsWord]


-- | @census commands@ as one text, as the stop lines print a command's
-- name.
commandsCommand :: Text
commandsCommand = T.pack $ unwords [censusWord, commandsWord]


-- | The requests one @scripts@ run makes: none.
scriptsRequests :: Int
scriptsRequests = 0


-- | The requests one @commands@ run makes: none.
commandsRequests :: Int
commandsRequests = 0


-- | @scripts@'s exits with what each means here. Only exit 0 is
-- listed: it is all 'AgentSessionTools.Census.Types.scriptsExit'
-- returns. Exits 2 and 6, which every command can return and so no
-- list shows, mean here a DIR not a directory or a profile row named
-- like a generic row or notes-root (2) and a path the disk would not
-- read (6); the command's help says so.
scriptsExitHelp :: [(Exit, String)]
scriptsExitHelp = [(Done, "the report printed")]


-- | @commands@'s exits with what each means here. Only exit 0 is
-- listed: it is all 'AgentSessionTools.Census.Types.commandsExit'
-- returns. Exits 2 and 6, which every command can return and so no
-- list shows, mean here a session not found or a profile row named
-- like a generic row or notes-root (2) and a dir unlisted, a path
-- unread for its kind, or a file unread or undecodable (6); the
-- command's help says so.
commandsExitHelp :: [(Exit, String)]
commandsExitHelp = [(Done, "the report printed")]
