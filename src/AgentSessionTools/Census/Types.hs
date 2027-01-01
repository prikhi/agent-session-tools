{- | The @census@ types: the class, the two reports, their exits and the
option records. The class is 'ProcedureClass', printed and encoded as
its word ('classWord'). The scripts report ('ScriptsReport') holds one
'ScriptRow' per script file or counted fenced block under the root:
each row is either the whole file or one block, and a block's row
carries its opening fence's line ('ScriptKind'); with the rows per
class ('ClassCount') and per run dir ('RunDirCount'). The commands
report ('CommandsReport') holds one 'ProcedureRow' per row of the
procedure table, ranked by distinct sessions, with the session, command,
dropped, unmatched and empty-file counts; a row names the tool command
that covers it when one does ('CoveringCommand', printed and encoded
as its words, 'coveringCommandWords'). Each report says whether the
profile's @[census]@ table took part ('ProfileTable', read from the
profile by 'profileTableOf') and carries its exit function beside it.
The option records the command line builds are 'ScriptsOptions' and
'CommandsOptions'. Why a census command stops is
"AgentSessionTools.Census.Failure".
-}
module AgentSessionTools.Census.Types
    ( -- * The class
      ProcedureClass (..)
    , classWord

      -- * The covering command
    , CoveringCommand (..)
    , coveringCommandWords

      -- * The profile's part
    , ProfileTable (..)
    , profileTableOf

      -- * The scripts report
    , ScriptsReport (..)
    , ScriptRow (..)
    , ScriptKind (..)
    , ClassCount (..)
    , RunDirCount (..)
    , scriptsExit

      -- * The commands report
    , CommandsReport (..)
    , ProcedureRow (..)
    , commandsExit

      -- * Options
    , ScriptsOptions (..)
    , CommandsOptions (..)
    ) where

import Data.Aeson (ToJSON (..))
import Data.Text (Text)
import GHC.Generics (Generic)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Profile.Types (CensusProfile, ProcedureName)
import AgentSessionTools.Transcript.Types (SessionRef)


-- | What a row is: 'Project' when a profile procedure row, or the
-- profile's notes-root row, matches the text ('Project' wins over a
-- generic match, because a profile row points at the project's own
-- file); else 'GenericGitHub' when a GitHub row matches; else
-- 'GenericShell' when a shell row does; else 'OneOff'.
data ProcedureClass
    = -- | A shell command every project types: a loop, a git read, a
      -- heredoc, a detached launch.
      GenericShell
    | -- | A GitHub command: a gh read or write, an API path.
      GenericGitHub
    | -- | A procedure of the project: one a profile row, or the
      -- notes-root row, matches.
      Project
    | -- | Nothing in the table matches it.
      OneOff
    deriving stock (Eq, Show, Bounded, Enum)


-- | The class's word ('classWord'), the one the text form prints.
instance ToJSON ProcedureClass where
    toJSON = toJSON . classWord


-- | A class as one word, its constructor's name: @GenericShell@,
-- @GenericGitHub@, @Project@ or @OneOff@.
classWord :: ProcedureClass -> Text
classWord = \case
    GenericShell -> "GenericShell"
    GenericGitHub -> "GenericGitHub"
    Project -> "Project"
    OneOff -> "OneOff"


-- | A command of this tool that covers a procedure: the command a
-- session runs instead of typing the procedure by hand.
data CoveringCommand
    = -- | @gate launch@.
      GateLaunchCover
    | -- | @gate wait@.
      GateWaitCover
    | -- | @threads@.
      ThreadsCover
    | -- | @checks status@.
      ChecksStatusCover
    | -- | @checks classify@.
      ChecksClassifyCover
    | -- | @checks rerun@.
      ChecksRerunCover
    | -- | @watch@.
      WatchCover
    | -- | @pr files@.
      PrFilesCover
    | -- | @pr open@, which covers the row together with @pr ready@ and
      -- @pr body@.
      PrOpenCover
    | -- | @ps@.
      PsCover
    | -- | @transcript usage@.
      TranscriptUsageCover
    | -- | @commit@.
      CommitCover
    | -- | @diagram render@.
      DiagramRenderCover
    deriving stock (Eq, Show, Bounded, Enum)


-- | The command's words ('coveringCommandWords'), the ones the text
-- form prints.
instance ToJSON CoveringCommand where
    toJSON = toJSON . coveringCommandWords


-- | A covering command as the words that run it, the group's word
-- first: @gate launch@, @gate wait@, @threads@, @checks status@,
-- @checks classify@, @checks rerun@, @watch@, @pr files@, @pr open@,
-- @ps@, @transcript usage@, @commit@, @diagram render@.
coveringCommandWords :: CoveringCommand -> Text
coveringCommandWords = \case
    GateLaunchCover -> "gate launch"
    GateWaitCover -> "gate wait"
    ThreadsCover -> "threads"
    ChecksStatusCover -> "checks status"
    ChecksClassifyCover -> "checks classify"
    ChecksRerunCover -> "checks rerun"
    WatchCover -> "watch"
    PrFilesCover -> "pr files"
    PrOpenCover -> "pr open"
    PsCover -> "ps"
    TranscriptUsageCover -> "transcript usage"
    CommitCover -> "commit"
    DiagramRenderCover -> "diagram render"


-- | Whether the profile's @[census]@ table took part in a census.
data ProfileTable
    = -- | Its rows and its notes-root row were in the table (and, for
      -- @scripts@, its @skip-dirs@ ruled the walk).
      ProfileTableUsed
    | -- | No @[census]@ table was in use: the generic rows alone, so
      -- the profile's rows and the notes-root row are not in the table
      -- and no row is 'Project'; and, for @scripts@, no @skip-dirs@
      -- pattern passed a directory over (@.git@ is passed over as
      -- always).
      NoProfileTable
    deriving stock (Eq, Show, Generic)


instance ToJSON ProfileTable


-- | Whether a census ran with the profile's @[census]@ table:
-- 'ProfileTableUsed' when the profile has one.
profileTableOf :: Maybe CensusProfile -> ProfileTable
profileTableOf = maybe NoProfileTable (const ProfileTableUsed)


-- | The script files and the fenced shell blocks under a root, one row
-- each, with the counts; read by the close checklist for what a run
-- scripted by hand.
data ScriptsReport = ScriptsReport
    { root :: FilePath
    -- ^ The directory walked, as the call or the profile named it.
    , profileTable :: ProfileTable
    -- ^ Whether the profile's @[census]@ table took part.
    , rows :: [ScriptRow]
    -- ^ One per script file and per counted block, in walk order: depth
    -- first, a directory's entries by name, a file's blocks by line.
    , byClass :: [ClassCount]
    -- ^ The rows per class, every class once in the sum's order
    -- ('GenericShell', 'GenericGitHub', 'Project', 'OneOff'; the text
    -- form prints them so), a class with no row at 0.
    , byRunDir :: [RunDirCount]
    -- ^ The rows per run dir, most first, then by name; the rows
    -- directly under the root counted under no run dir.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ScriptsReport


-- | One script file, or one fenced shell block of a Markdown file that
-- a procedure row matches.
data ScriptRow = ScriptRow
    { file :: FilePath
    -- ^ The file's path, starting with the root.
    , runDir :: Maybe Text
    -- ^ The run dir: the first directory under the root the file lies
    -- in; 'Nothing' for a file directly under the root.
    , scriptClass :: ProcedureClass
    -- ^ What the file's or the block's content is, by the table.
    , hint :: Text
    -- ^ The first line of substance, cut to 90 characters: for a file,
    -- the first that is not a shebang, a @#@ comment, blank, @set -@,
    -- @import @, @from @, @\"\"\"@ or @cd @; for a block, the first
    -- not blank and not opening @#@ or @//@; empty when every line is
    -- skipped (the text form then prints @(none)@).
    , kind :: ScriptKind
    -- ^ The file itself, or a block at its opening fence's line.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ScriptRow


-- | What a row stands for.
data ScriptKind
    = -- | The file itself, a script by its name or its execute bit.
      WholeFile
    | -- | A fenced block of a Markdown file, at the line, from 1, of its
      -- opening fence.
      FencedBlock Int
    deriving stock (Eq, Show, Generic)


instance ToJSON ScriptKind


-- | How many rows a class has.
data ClassCount = ClassCount
    { scriptClass :: ProcedureClass
    -- ^ The class.
    , count :: Int
    -- ^ Its rows.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ClassCount


-- | How many rows a run dir has.
data RunDirCount = RunDirCount
    { runDir :: Maybe Text
    -- ^ The run dir; 'Nothing' for the rows directly under the root.
    , count :: Int
    -- ^ Its rows.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON RunDirCount


-- | Always exits 'Done', whatever the report holds.
scriptsExit :: ScriptsReport -> Exit
scriptsExit _ = Done


-- | What the sessions typed as Bash commands, one row per procedure of
-- the table, ranked by distinct sessions; read by the close checklist
-- for the procedures no command covers, and quoted as a ticket's
-- receipt.
data CommandsReport = CommandsReport
    { sessions :: Int
    -- ^ The sessions read, with commands or without, each once.
    , commands :: Int
    -- ^ The commands analysed: every Bash tool call of the sessions'
    -- files, less the dropped commands.
    , dropped :: Int
    -- ^ The commands dropped before analysis as credential-looking,
    -- never shown.
    , unmatched :: Int
    -- ^ The analysed commands no row of the table matched.
    , emptyFiles :: Int
    -- ^ The session jsonls passed over as empty (no bytes) when no
    -- @SESSION@ was named: the harness makes a session's file before
    -- it writes its first record. 0 when sessions were named.
    , profileTable :: ProfileTable
    -- ^ Whether the profile's @[census]@ table took part.
    , rows :: [ProcedureRow]
    -- ^ One per table row, the rows with no command included, ranked by
    -- each row's sessions, then its commands, both most first, then by
    -- name.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON CommandsReport


-- | One procedure's row.
data ProcedureRow = ProcedureRow
    { procedure :: ProcedureName
    -- ^ The procedure's name as the table spells it.
    , procedureClass :: ProcedureClass
    -- ^ The row's class: a generic row's, or 'Project' for a profile's
    -- row and the notes-root row.
    , coveredBy :: Maybe CoveringCommand
    -- ^ The tool command that covers the row's first alternative, when
    -- one does; none for a profile's row and the notes-root row.
    , sessions :: Int
    -- ^ The distinct sessions with a command the row matched; the
    -- ranking key.
    , commands :: Int
    -- ^ The commands the row matched, over every session.
    , samples :: [Text]
    -- ^ Up to two matched commands, whole, one per session: first by a
    -- match starting within the first 80 characters, then by the
    -- session's own jsonl over a subagent's, then by the shorter.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ProcedureRow


-- | Always exits 'Done', whatever the report holds.
commandsExit :: CommandsReport -> Exit
commandsExit _ = Done


-- | What @census scripts@ takes: @[DIR]@, the directory to walk instead
-- of the profile's notes root.
newtype ScriptsOptions = ScriptsOptions {dir :: Maybe FilePath}
    deriving stock (Eq, Show)


-- | What @census commands@ takes: @[SESSION...]@, the sessions to read;
-- none for every session under the profile's projects dir.
newtype CommandsOptions = CommandsOptions {sessions :: [SessionRef]}
    deriving stock (Eq, Show)
