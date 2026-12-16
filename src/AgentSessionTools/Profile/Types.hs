{- | The profile's typed values: one record per table of the file, each
key read once into its type. A value with a rule (a price, a pattern)
has its parser beside it. "AgentSessionTools.Profile" re-exports these
with the file's reader and the profiles on the machine.
-}
module AgentSessionTools.Profile.Types
    ( Profile (..)
    , RepoProfile (..)
    , WatchProfile (..)
    , ChecksProfile (..)
    , GateProfile (..)
    , TranscriptProfile (..)
    , ModelName (..)
    , ModelPrices (..)
    , Price (unPrice)
    , mkPrice
    , CensusProfile (..)
    , ProcedureName (..)
    , Procedure (..)
    , Pattern
    , mkPattern
    , patternSource
    , patternMatches
    , EvalProfile (..)
    , DiagramProfile (..)
    , Puppeteer (..)
    , PrivateProfile (..)
    ) where

import Data.Bifunctor (first)
import Data.Map.Strict (Map)
import Data.Text (Text)
import Text.Regex.TDFA (Regex, defaultCompOpt, defaultExecOpt, matchTest)

import Data.Text qualified as T
import Text.Regex.TDFA.Text qualified as Regex

import AgentSessionTools.GitHub.Types (Branch, Login, RepoRef, Seconds)
import AgentSessionTools.Private (Term)
import AgentSessionTools.Process (Argv)


-- | The whole file: the repository, and the tables each command group
-- reads.
data Profile = Profile
    { repo :: RepoProfile
    , watch :: Maybe WatchProfile
    , checks :: Maybe ChecksProfile
    , gate :: Maybe GateProfile
    , transcript :: Maybe TranscriptProfile
    , census :: Maybe CensusProfile
    , eval :: Maybe EvalProfile
    , diagram :: Maybe DiagramProfile
    , private :: Maybe PrivateProfile
    }
    deriving stock (Eq, Show)


-- | @[repo]@: the repository on GitHub.
data RepoProfile = RepoProfile
    { origin :: RepoRef
    -- ^ Matched against the checkout's origin URL (@origin@).
    , defaultBase :: Maybe Branch
    -- ^ The default for @pr open --base@ and the branch the merge base is
    -- taken against (@default-base@); without it, @origin/HEAD@.
    }
    deriving stock (Eq, Show)


-- | @[watch]@.
data WatchProfile = WatchProfile
    { bots :: [Login]
    -- ^ Logins whose edited comments count as news (@bots@).
    , pollSeconds :: Seconds
    -- ^ Between polls under @--wait@ (@poll-seconds@).
    , boundSeconds :: Seconds
    -- ^ The default bound of a wait, under the harness's 600 s ceiling
    -- (@bound-seconds@).
    }
    deriving stock (Eq, Show)


-- | @[checks]@.
data ChecksProfile = ChecksProfile
    { recentRuns :: Int
    -- ^ Default-branch runs @checks classify@ inspects per job
    -- (@recent-runs@), above zero.
    , setupSteps :: [Pattern]
    -- ^ Step names that are setup, not the change's own work
    -- (@setup-steps@); none when the key is absent.
    }
    deriving stock (Eq, Show)


-- | @[gate]@.
data GateProfile = GateProfile
    { logDir :: FilePath
    -- ^ Where gate logs live (@log-dir@).
    , pollSeconds :: Seconds
    -- ^ Between polls under @gate wait@ (@poll-seconds@).
    , boundSeconds :: Seconds
    -- ^ The default bound of a wait (@bound-seconds@).
    }
    deriving stock (Eq, Show)


-- | @[transcript]@.
data TranscriptProfile = TranscriptProfile
    { projectsDir :: FilePath
    -- ^ Where the harness keeps transcripts (@projects-dir@), as written.
    , prices :: Map ModelName ModelPrices
    -- ^ USD per million tokens, per model (@[transcript.prices]@).
    }
    deriving stock (Eq, Show)


-- | A model's name as the transcript spells it.
newtype ModelName = ModelName {unModelName :: Text}
    deriving stock (Eq, Ord, Show)


-- | A model's prices in USD per million tokens.
data ModelPrices = ModelPrices
    { input :: Price
    , cacheWrite :: Price
    -- ^ @cache-write@
    , cacheRead :: Price
    -- ^ @cache-read@
    , output :: Price
    }
    deriving stock (Eq, Show)


-- | USD per million tokens; never negative.
newtype Price = Price {unPrice :: Double}
    deriving stock (Eq, Show)


-- | Accept a price of zero or more.
mkPrice :: Double -> Either Text Price
mkPrice value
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
    { regex :: Pattern
    -- ^ What a command line of the procedure looks like (@pattern@).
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


instance Eq Pattern where
    a == b = a.source == b.source


instance Show Pattern where
    show p = "Pattern " <> show p.source


-- | Compile a pattern; the error says what regex-tdfa refused.
mkPattern :: Text -> Either Text Pattern
mkPattern source =
    first (\why -> "not a regex: " <> T.pack why) $
        Pattern source <$> Regex.compile defaultCompOpt defaultExecOpt source


-- | The pattern as written.
patternSource :: Pattern -> Text
patternSource p = p.source


-- | Whether the pattern matches anywhere in the text.
patternMatches :: Pattern -> Text -> Bool
patternMatches p = matchTest p.compiled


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
    -- ^ The browser's own flags.
    }
    deriving stock (Eq, Show)


-- | @[private]@.
newtype PrivateProfile = PrivateProfile
    { terms :: [Term]
    -- ^ Never posted, never in a tree (@terms@).
    }
    deriving stock (Eq, Show)
