{- | The profile's typed values: one record per table of the file, each
key read once into its type. A value with a rule has its parser beside
it: a price, a pattern, and the three dirs under the one absolute-path
rule (the profile's @[gate] log-dir@, the transcript's projects dir and the
census's notes root). A pattern compiles once, from its source as
written ('parsePattern') or from a text taken literally
('literalPattern'), and answers whether it matches ('patternMatches')
and where its first match starts ('patternMatchStart'); a
@definitions@ entry is two of them ('Definition'), and a @rule-paths@
entry's type and parser are in "AgentSessionTools.RulePaths". The eval's
marker and first path, and each of an
allow entry's paths (one or more), are stored as the text the file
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
    , EvalProfile (..)
    , DiagramProfile (..)
    , Puppeteer (..)
    , PrivateProfile (..)
    , AllowEntry (..)
    , ScratchProfile (..)
    ) where

import Data.Aeson (ToJSON)
import Data.Bifunctor (first)
import Data.List.NonEmpty (NonEmpty)
import Data.Map.Strict (Map)
import Data.Text (Text)
import Text.Regex.TDFA (Regex, defaultCompOpt, defaultExecOpt, matchOnceText, matchTest)

import Data.Text qualified as T
import Text.Regex.TDFA.Text qualified as Regex

import AgentSessionTools.GitHub.Types (Branch, Login, Repository, Seconds)
import AgentSessionTools.Private (Term)
import AgentSessionTools.Process (Argv)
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
    -- ^ Base-branch runs (the pull request's base) @checks classify@
    -- inspects per job (@recent-runs@).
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
-- whose home); the one rule the log dir and the projects dir share.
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


-- | A regular expression (regex-tdfa syntax), compiled once as the
-- profile is read; equal when the sources are, since every pattern is
-- compiled with regex-tdfa's default options ('parsePattern').
data Pattern = Pattern
    { source :: Text
    -- ^ As written.
    , compiled :: Regex
    -- ^ The compiled form 'patternMatches' runs.
    }


-- | Equal when the sources are.
instance Eq Pattern where
    first' == second = first'.source == second.source


-- | The source, as a constructor call.
instance Show Pattern where
    show held = "Pattern " <> show held.source


-- | A pattern from its source, compiled with regex-tdfa's defaults
-- (@Text.Regex.TDFA.Common@'s @defaultCompOpt@: case-sensitive,
-- @multiline@ on, so @^@ and @$@ match at every line boundary of a
-- multi-line text, and @.@ and a negated class stop at a newline); the
-- error says what regex-tdfa refused.
parsePattern :: Text -> Either Text Pattern
parsePattern source =
    first (\why -> "not a regex: " <> T.pack why) $
        Pattern source <$> Regex.compile defaultCompOpt defaultExecOpt source


-- | A pattern matching a text literally: each of regex-tdfa's special
-- characters (@\\ ^ $ . | ? * + ( ) [ ] { }@) gets a backslash before
-- it, and the escaped text is the source, compiled as 'parsePattern'
-- compiles one. The compile cannot refuse an escaped text (every
-- special character is escaped), so the refusal is unreachable. From
-- @/srv/a.b+c@ the source is @/srv/a\\.b\\+c@, which matches
-- @ls /srv/a.b+c/run@ and not @ls /srv/aXb+c/run@.
literalPattern :: Text -> Pattern
literalPattern text =
    either (error . T.unpack . ("a literal pattern does not compile: " <>)) id $ parsePattern escaped
  where
    escaped = T.concatMap escapedCharacter text
    escapedCharacter character
        | character `elem` specials = T.pack ['\\', character]
        | otherwise = T.singleton character
    specials = "\\^$.|?*+()[]{}" :: String


-- | The pattern as written.
patternSource :: Pattern -> Text
patternSource held = held.source


-- | Whether the pattern matches anywhere in the text.
patternMatches :: Pattern -> Text -> Bool
patternMatches held = matchTest held.compiled


-- | Where the pattern's first match starts in the text: the offset in
-- characters, from 0, of the leftmost match; 'Nothing' when it matches
-- nowhere. From the pattern @b+@ over @aabba@ it is @Just 2@; over
-- @aaa@, 'Nothing'.
patternMatchStart :: Pattern -> Text -> Maybe Int
patternMatchStart held text = (\(before, _, _) -> T.length before) <$> matchOnceText held.compiled text


-- | @[eval]@.
data EvalProfile = EvalProfile
    { marker :: Text
    -- ^ The eval-comment line @eval run@ appends and removes (@marker@).
    , wait :: Argv
    -- ^ The program whose exit is the verdict (@wait@).
    , firstPath :: Text
    -- ^ Named by @eval run --help@ as the path to try first
    -- (@first-path@).
    }
    deriving stock (Eq, Show)


-- | @[diagram]@.
data DiagramProfile = DiagramProfile
    { renderer :: Argv
    -- ^ The renderer (@renderer@).
    , initLine :: Text
    -- ^ Prepended when the source has no init line (@init@).
    , puppeteer :: Puppeteer
    -- ^ Written to a file and passed as @-p@ (@puppeteer@).
    }
    deriving stock (Eq, Show)


-- | The renderer's browser settings.
data Puppeteer = Puppeteer
    { headless :: Text
    -- ^ The browser's headless mode, as puppeteer spells it.
    , args :: [Text]
    -- ^ The browser's own flags (@args@, puppeteer's own key).
    }
    deriving stock (Eq, Show)


-- | @[private]@.
data PrivateProfile = PrivateProfile
    { terms :: [Term]
    -- ^ Each term is never posted; in the tree it is a hit everywhere
    -- except at the paths that an allow entry of the profile in use names
    -- for it (@terms@). The scan checks every profile's terms, so a term
    -- listed here is a hit in other checkouts too.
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
    -- ^ One of @[private]@'s @terms@, spelled as it is listed there;
    -- never a spelling that matches the same lines as either term built
    -- into the tool (the attribution trailer and the attribution line):
    -- any letter case, the same word end (@term@).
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
