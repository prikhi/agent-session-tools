{- | The profile's typed values: one record per table of the file, each
key read once into its type. A value with a rule (a price, a pattern,
and the two dirs, the gate's log dir and the transcript's projects dir,
under the one absolute-path rule) has its parser beside it. The
census's notes root, the eval's marker and first path, and each of an
allow entry's paths (one or more) are stored as the text the file
gives, checked non-empty. The parser does not check that an allow path
is a tracked file; the scan asks git when it runs.
-}
module AgentSessionTools.Profile.Types
    ( Profile (..)
    , RepositoryProfile (..)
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
    , ProcedureName (..)
    , Procedure (..)
    , Pattern
    , parsePattern
    , patternSource
    , patternMatches
    , EvalProfile (..)
    , DiagramProfile (..)
    , Puppeteer (..)
    , PrivateProfile (..)
    , AllowEntry (..)
    ) where

import Data.Aeson (ToJSON)
import Data.Bifunctor (first)
import Data.List.NonEmpty (NonEmpty)
import Data.Map.Strict (Map)
import Data.Text (Text)
import Text.Regex.TDFA (Regex, defaultCompOpt, defaultExecOpt, matchTest)

import Data.Text qualified as T
import Text.Regex.TDFA.Text qualified as Regex

import AgentSessionTools.GitHub.Types (Branch, Login, Repository, Seconds)
import AgentSessionTools.Private (Term)
import AgentSessionTools.Process (Argv)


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
    }
    deriving stock (Eq, Show)


-- | @[repository]@: the repository on GitHub.
data RepositoryProfile = RepositoryProfile
    { origin :: Repository
    -- ^ Matched against the checkout's origin URL (@origin@).
    , defaultBase :: Maybe Branch
    -- ^ The default base for @pr open@, and the branch the merge base is
    -- taken against (@default-base@); without it, @pr open@ needs
    -- @--base@, and the merge base alone falls back to @origin/HEAD@.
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
    { notesRoot :: FilePath
    -- ^ The notes root @census scripts@ walks (@notes-root@), as written.
    , procedures :: Map ProcedureName Procedure
    -- ^ The project's procedure rows (@[census.procedures]@).
    }
    deriving stock (Eq, Show)


-- | A procedure row's name, the key of its table.
newtype ProcedureName = ProcedureName {unProcedureName :: Text}
    deriving stock (Eq, Ord, Show)


-- | One procedure row.
data Procedure = Procedure
    { commandPattern :: Pattern
    -- ^ What a command line of the procedure looks like (@pattern@; the
    -- word alone is a keyword to hlint's parser).
    , logic :: FilePath
    -- ^ The private file or target the procedure's logic lives in.
    }
    deriving stock (Eq, Show)


-- | A regular expression (regex-tdfa syntax), compiled once as the
-- profile is read; equal when the sources are.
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


-- | A pattern from its source, compiled; the error says what regex-tdfa
-- refused.
parsePattern :: Text -> Either Text Pattern
parsePattern source =
    first (\why -> "not a regex: " <> T.pack why) $
        Pattern source <$> Regex.compile defaultCompOpt defaultExecOpt source


-- | The pattern as written.
patternSource :: Pattern -> Text
patternSource held = held.source


-- | Whether the pattern matches anywhere in the text.
patternMatches :: Pattern -> Text -> Bool
patternMatches held = matchTest held.compiled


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
