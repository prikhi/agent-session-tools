{- | The profile's typed values: one record per table of the file, each
key read once into its type. A value with a rule has its parser beside
it: a price, the recent-runs count, the @[diagram] init@ line
(Mermaid's init directive, 'InitDirective') and the three dirs under
the one absolute-path rule (the profile's @[gate] log-dir@, the
transcript's projects dir and the census's notes root); a key with a
default has it beside its record (the @[diagram] renderer@,
'defaultRenderer', @mmdc@ with no arguments, which the parser, the helps
and the renderer-not-started stop read). A pattern
('Pattern', compiled once, with its parsers and what it answers) is
defined in "AgentSessionTools.Profile.Pattern" and re-exported here; a
@definitions@ entry is two of them ('Definition'), and a @rule-paths@
entry's type and parser are in "AgentSessionTools.RulePaths". The eval's
marker and first path, each of an allow entry's paths (one or more),
and the puppeteer settings' @headless@ are stored as the text the file
gives, checked non-empty. The parser does not check that an allow path
is a tracked file; the scan asks git when it runs.
-}
module AgentSessionTools.Profile.Types
    ( Profile (..)
    , RepositoryProfile (..)
    , Definition (..)
    , WatchProfile (..)
    , ChecksProfile (..)
    , RecentRuns (..)
    , parseRecentRuns
    , GateProfile (..)
    , LogDir (..)
    , parseLogDir
    , TranscriptProfile (..)
    , ProjectsDir (..)
    , parseProjectsDir
    , ModelName (..)
    , ModelPrices (..)
    , Price (unPrice)
    , parsePrice
    , CensusProfile (..)
    , NotesRoot (..)
    , parseNotesRoot
    , ProcedureName (..)
    , Procedure (..)
    , Pattern
    , parsePattern
    , literalPattern
    , patternSource
    , patternMatches
    , patternMatchStart
    , GroupedPattern
    , parseGroupedPattern
    , groupedPattern
    , patternGroup
    , MutateProfile (..)
    , EvalProfile (..)
    , DiagramProfile (..)
    , defaultRenderer
    , InitDirective
    , parseInitDirective
    , initDirectiveText
    , initLinePrefix
    , Puppeteer (..)
    , PrivateProfile (..)
    , AllowEntry (..)
    , ScratchProfile (..)
    ) where

import Data.Aeson (ToJSON)
import Data.List.NonEmpty (NonEmpty)
import Data.Map.Strict (Map)
import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.GitHub.Types (Branch, Login, Repository, Seconds)
import AgentSessionTools.Private (Term)
import AgentSessionTools.Process (Argv (..))
import AgentSessionTools.Profile.Pattern
    ( GroupedPattern
    , Pattern
    , groupedPattern
    , literalPattern
    , parseGroupedPattern
    , parsePattern
    , patternGroup
    , patternMatchStart
    , patternMatches
    , patternSource
    )
import AgentSessionTools.RulePaths (RulePath)
import AgentSessionTools.ScratchFiles (ScratchPattern)


-- | The whole file: the repository, and the tables each command group
-- reads.
data Profile = Profile
    { repository :: RepositoryProfile
    -- ^ @[repository]@, required.
    , watch :: Maybe WatchProfile
    -- ^ @[watch]@, when present.
    , checks :: Maybe ChecksProfile
    -- ^ @[checks]@, when present.
    , gate :: Maybe GateProfile
    -- ^ @[gate]@, when present.
    , transcript :: Maybe TranscriptProfile
    -- ^ @[transcript]@, when present.
    , census :: Maybe CensusProfile
    -- ^ @[census]@, when present.
    , mutate :: Maybe MutateProfile
    -- ^ @[mutate]@, when present.
    , eval :: Maybe EvalProfile
    -- ^ @[eval]@, when present.
    , diagram :: Maybe DiagramProfile
    -- ^ @[diagram]@, when present.
    , private :: Maybe PrivateProfile
    -- ^ @[private]@, when present.
    , scratch :: Maybe ScratchProfile
    -- ^ @[scratch]@, when present.
    }
    deriving stock (Eq, Show)


-- | @[repository]@: the repository on GitHub.
data RepositoryProfile = RepositoryProfile
    { origin :: Repository
    -- ^ Matched against the checkout's origin URL (@origin@).
    , defaultBase :: Maybe Branch
    -- ^ The default base for @pr open@, and the branch @scan@'s merge base
    -- is taken against (@default-base@); without it, @pr open@ needs
    -- @--base@, and @scan@'s merge base falls back to @origin/HEAD@.
    , rulePaths :: Maybe [RulePath]
    -- ^ The project's rule files, a path or a directory each
    -- (@rule-paths@), which @pr update@ marks among the files the base
    -- changed; without the key that check does not run.
    , definitions :: Maybe [Definition]
    -- ^ How a definition looks, per kind of file (@definitions@); @pr
    -- update@ lists the definitions these entries match among what the
    -- base gained; without the key that check does not run.
    }
    deriving stock (Eq, Show)


-- | One @definitions@ entry: which files it reads and which of their
-- lines start a definition.
data Definition = Definition
    { filePattern :: Pattern
    -- ^ A regex over a file's path from the checkout root (@files@).
    , linePattern :: Pattern
    -- ^ A regex over one line of such a file (the key @pattern@); the
    -- field is not named @pattern@, because hlint's parser takes
    -- @pattern@ as a keyword.
    }
    deriving stock (Eq, Show)


-- | @[watch]@.
data WatchProfile = WatchProfile
    { bots :: [Login]
    -- ^ Logins whose edited comments count as news (@bots@).
    , pollSeconds :: Seconds
    -- ^ Between polls under @--wait@ (@poll-seconds@).
    , boundSeconds :: Seconds
    -- ^ The default bound of a wait (@bound-seconds@), under the
    -- harness's 600 s ceiling: the harness's Bash tool documents its
    -- @timeout@ parameter as at most 600000 ms for a foreground command.
    }
    deriving stock (Eq, Show)


-- | @[checks]@.
data ChecksProfile = ChecksProfile
    { recentRuns :: RecentRuns
    -- ^ How many of the base branch's newest completed runs (the pull
    -- request's base) @checks classify@ inspects per job (@recent-runs@).
    , setupSteps :: [Pattern]
    -- ^ Step names that are setup, not the change's own work
    -- (@setup-steps@); none when the key is absent.
    }
    deriving stock (Eq, Show)


-- | How many of the base branch's newest completed runs @checks
-- classify@ reads per job: 1 to 100, since the runs come in one page
-- and 100 is the most GitHub serves on one (@per_page@, "Using
-- pagination in the REST API").
newtype RecentRuns = RecentRuns {unRecentRuns :: Int}
    deriving stock (Eq, Show)


-- | A count of recent runs from a whole number: 1 to 100. From 5 it is
-- 5; 0 and 101 are refused.
parseRecentRuns :: Integer -> Either Text RecentRuns
parseRecentRuns number
    | number < 1 || number > 100 =
        Left $ "give a whole number from 1 to 100 (one page of runs), not " <> T.pack (show number)
    | otherwise = Right $ RecentRuns $ fromInteger number


-- | @[gate]@.
data GateProfile = GateProfile
    { logDir :: LogDir
    -- ^ Where gate logs live (@log-dir@).
    , pollSeconds :: Seconds
    -- ^ Between polls under @gate wait@ (@poll-seconds@).
    , boundSeconds :: Seconds
    -- ^ The default bound of a wait (@bound-seconds@), under the same
    -- ceiling as the watch's.
    }
    deriving stock (Eq, Show)


-- | The directory gate logs live under: an absolute path, built by its
-- parser, so the supervisor and every later command find the same log
-- whatever directory each runs in.
newtype LogDir = LogDir {unLogDir :: FilePath}
    deriving stock (Eq, Show)


-- | A log dir from its text, through 'parseAbsoluteDir'. From @/tmp@
-- the dir is @/tmp@; @logs@ is refused.
parseLogDir :: Text -> Either Text LogDir
parseLogDir = fmap LogDir . parseAbsoluteDir


-- | A directory from its text: not empty, and absolute (@~@ is not
-- expanded, since the tool expands it nowhere and a reader would guess
-- whose home); the one rule the log dir, the projects dir and the notes
-- root share.
-- From @/tmp@ it is @/tmp@; @logs@, @~/logs@ and the empty text are
-- refused.
parseAbsoluteDir :: Text -> Either Text FilePath
parseAbsoluteDir raw
    | T.null raw = Left "give a path, not an empty one"
    | not ("/" `T.isPrefixOf` raw) = Left $ "give an absolute path, not " <> raw
    | otherwise = Right $ T.unpack raw


-- | @[transcript]@.
data TranscriptProfile = TranscriptProfile
    { projectsDir :: ProjectsDir
    -- ^ Where the harness keeps transcripts (@projects-dir@).
    , prices :: Map ModelName ModelPrices
    -- ^ USD per million tokens, per model (@[transcript.prices]@).
    }
    deriving stock (Eq, Show)


-- | The directory the harness keeps transcripts under: one directory per
-- session start directory beneath it, named by that directory's path
-- with every @/@ and every @.@ as @-@, holding its sessions as
-- @\<id\>.jsonl@; an absolute path, built by its parser (@~@ is not
-- expanded), so a session id resolves to the same file whatever
-- directory the command runs in.
newtype ProjectsDir = ProjectsDir {unProjectsDir :: FilePath}
    deriving stock (Eq, Show)


-- | A projects dir from its text, through 'parseAbsoluteDir'. From
-- @/srv/example/.claude/projects@ the dir is that path;
-- @~/.claude/projects@ is refused.
parseProjectsDir :: Text -> Either Text ProjectsDir
parseProjectsDir = fmap ProjectsDir . parseAbsoluteDir


-- | A model's name as the transcript spells it; the usage report
-- carries it, so it has a JSON form.
newtype ModelName = ModelName {unModelName :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | A model's prices in USD per million tokens.
data ModelPrices = ModelPrices
    { input :: Price
    -- ^ @input@
    , cacheWrite :: Price
    -- ^ @cache-write@
    , cacheRead :: Price
    -- ^ @cache-read@
    , output :: Price
    -- ^ @output@
    }
    deriving stock (Eq, Show)


-- | USD per million tokens; never negative.
newtype Price = Price {unPrice :: Double}
    deriving stock (Eq, Show)


-- | A price from a number of zero or more.
parsePrice :: Double -> Either Text Price
parsePrice value
    | value < 0 = Left $ "a price is never negative: " <> T.pack (show value)
    | otherwise = Right $ Price value


-- | @[census]@.
data CensusProfile = CensusProfile
    { notesRoot :: NotesRoot
    -- ^ The directory @census scripts@ walks when the call names no
    -- @DIR@ (@notes-root@).
    , procedures :: Map ProcedureName Procedure
    -- ^ The project's procedure rows (@[census.procedures]@); none when
    -- the key is absent.
    , skipDirs :: [Pattern]
    -- ^ Patterns over a directory's own name (@skip-dirs@); @census
    -- scripts@ skips a directory whose own name matches one, and
    -- everything beneath it; none when the key is absent.
    }
    deriving stock (Eq, Show)


-- | The directory @census scripts@ walks when the call names none: an
-- absolute path, built by its parser (@~@ is not expanded), so a census
-- report row's path reads the same whatever directory the command runs
-- in.
newtype NotesRoot = NotesRoot {unNotesRoot :: FilePath}
    deriving stock (Eq, Show)


-- | A notes root from its text, through 'parseAbsoluteDir'. From
-- @/srv/example/notes@ the root is that path; @~/notes@ is refused.
parseNotesRoot :: Text -> Either Text NotesRoot
parseNotesRoot = fmap NotesRoot . parseAbsoluteDir


-- | A procedure row's name, the key of its table; the census reports
-- carry it, so it has a JSON form.
newtype ProcedureName = ProcedureName {unProcedureName :: Text}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON)


-- | One procedure row.
data Procedure = Procedure
    { commandPattern :: Pattern
    -- ^ What a command line of the procedure looks like (the key
    -- @pattern@); the field is not named @pattern@, because hlint's
    -- parser takes @pattern@ as a keyword.
    , logic :: FilePath
    -- ^ The private file or target the procedure's logic lives in.
    }
    deriving stock (Eq, Show)


-- | @[mutate]@.
data MutateProfile = MutateProfile
    { suite :: Argv
    -- ^ The command that builds and runs the suite in the worktree, the
    -- program first (@suite@).
    , failedTest :: GroupedPattern
    -- ^ A regex over one line of the suite's output that names a failed
    -- test, its first group the test's name (@failed-test@); one with no
    -- group is refused at the parse.
    }
    deriving stock (Eq, Show)


-- | @[eval]@.
data EvalProfile = EvalProfile
    { marker :: Text
    -- ^ The eval-comment line @eval run@ appends and removes (@marker@).
    , wait :: Argv
    -- ^ The program whose exit is the verdict (@wait@).
    , firstPath :: Text
    -- ^ The command the designed @eval run@ tries first, before it appends
    -- an eval comment, kept as profile data so the ordering is the
    -- project's (@first-path@; a command, as the example's @cabal test@).
    }
    deriving stock (Eq, Show)


-- | @[diagram]@.
data DiagramProfile = DiagramProfile
    { renderer :: Argv
    -- ^ The renderer (@renderer@); 'defaultRenderer' when the key is
    -- absent.
    , initLine :: InitDirective
    -- ^ Mermaid's init directive (@init@), added to the prepared source
    -- when the source carries no style of its own.
    , puppeteer :: Puppeteer
    -- ^ Written to a file and passed as @-p@ (@puppeteer@).
    }
    deriving stock (Eq, Show)


-- | The renderer when the profile's @[diagram] renderer@ key is absent:
-- @mmdc@, mermaid-cli's program, with no arguments, looked up on the
-- PATH.
defaultRenderer :: Argv
defaultRenderer = Argv {program = "mmdc", arguments = []}


-- | The @[diagram] init@ line: Mermaid's init directive, a text that
-- starts with 'initLinePrefix', as 'parseInitDirective', the one way in,
-- admits it; read through 'initDirectiveText'.
newtype InitDirective = InitDirective {unInitDirective :: Text}
    deriving stock (Eq, Show)


-- | An init directive from its text, refused unless it starts with
-- 'initLinePrefix'. From @%%{init: {"theme": "neutral"}}%%@ it is that
-- directive; @{"theme": "neutral"}@ and the empty text are refused.
parseInitDirective :: Text -> Either Text InitDirective
parseInitDirective raw
    | initLinePrefix `T.isPrefixOf` raw = Right $ InitDirective raw
    | otherwise = Left $ "give Mermaid's init directive, a line starting " <> initLinePrefix


-- | The directive's text, as 'parseInitDirective' admitted it.
initDirectiveText :: InitDirective -> Text
initDirectiveText directive = directive.unInitDirective


-- | The text Mermaid's init directive starts with: @%%{init:@ (the
-- Mermaid documentation, @packages/docs/config/configuration.md@ in the
-- mermaid repository, its section on precedence, which names the
-- directive legacy and deprecated in favour of front matter).
initLinePrefix :: Text
initLinePrefix = "%%{init:"


-- TODO: headless is the profile's text, written to the settings file as a
-- JSON string, so a profile's true reaches puppeteer as "true";
-- puppeteer's LaunchOptions page (pptr.dev/api/puppeteer.launchoptions,
-- puppeteer 26.3.0) lists boolean | 'shell' and no "new", the example
-- profile's value. When a profile wants the boolean and the renderer's
-- puppeteer is seen to read it, give the field a type of its own (the
-- Doubts of the diagram render entry in docs/agents/decisions.md).

-- | The renderer's browser settings.
data Puppeteer = Puppeteer
    { headless :: Text
    -- ^ The browser's headless mode (@headless@, puppeteer's own key), as
    -- the profile spells it.
    , args :: [Text]
    -- ^ The browser's own flags (@args@, puppeteer's own key).
    }
    deriving stock (Eq, Show)


-- | @[private]@.
data PrivateProfile = PrivateProfile
    { terms :: [Term]
    -- ^ The private terms (@terms@). The tool refuses to post a text that
    -- holds one. In the tree a term is a hit everywhere except at the
    -- paths that an allow entry of the profile in use names for it. The
    -- scan checks every profile's terms, so a term listed here is a hit in
    -- other checkouts too.
    , allow :: [AllowEntry]
    -- ^ The allow entries (@[[private.allow]]@); none when the key is
    -- absent. Each allows one of this profile's terms at named tracked
    -- files. An entry is in force only while this profile is the one in
    -- use: the one @--profile@ names, else the one matching the
    -- checkout's origin.
    }
    deriving stock (Eq, Show)


-- | One @[[private.allow]]@ table: one of @[private]@'s @terms@ and the
-- tracked files where @scan@ neither reports a hit of the term nor
-- fails on it, while this profile is the one in use; anywhere else a hit
-- of the term fails the scan. In a file whose name holds a double quote,
-- a backslash or an ASCII control character, the term is allowed on disk
-- only: a hit in a line a commit added to that file still fails the
-- scan.
data AllowEntry = AllowEntry
    { term :: Term
    -- ^ One of @[private]@'s @terms@, spelled as it is listed there
    -- (@term@). It is never a spelling that matches the same lines as
    -- either term built into the tool (the attribution trailer and the
    -- attribution line). Such a spelling has the same text in any letter
    -- case, and the same word end: a @\\b@ suffix on both or on neither.
    , paths :: NonEmpty FilePath
    -- ^ Regular or executable files git tracks, or symbolic links it
    -- tracks, each spelled as git names it from the checkout root (@git
    -- ls-files -z@, which prints a name unquoted): one file per path,
    -- matched exactly, no glob, no directory, no submodule (@paths@). At
    -- a link the term is allowed in the lines commits added to the link
    -- alone, since the scan does not read a link's content on disk. A
    -- path that is not such a file passes the parser and stops the scan
    -- with exit 2.
    }
    deriving stock (Eq, Show)


-- | @[scratch]@: the names of the files a session writes for its own
-- use, which no branch may add.
newtype ScratchProfile = ScratchProfile
    { patterns :: [ScratchPattern]
    -- ^ Shell globs over a file's own name (@patterns@); @scan@ fails,
    -- and @pr open@ refuses, when a file the branch adds against the
    -- base has a name one matches, while this profile is the one in
    -- use. An empty list checks nothing.
    }
    deriving stock (Eq, Show)
