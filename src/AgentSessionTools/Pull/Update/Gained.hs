{- | What the base gained: as a @pr update@ show prints it and the state
file keeps it, 'BaseGained' (the commits each side holds that the other
lacks, every file the base changed with the sides that changed it, the
rule files and the definitions among them) and the bound its text form
is cut at ('gainedShown'). "AgentSessionTools.Pull.Update.Types"
re-exports it all.
-}
module AgentSessionTools.Pull.Update.Gained
    ( BaseGained (..)
    , GainedFile (..)
    , ChangedSides (..)
    , RuleFiles (..)
    , Definitions (..)
    , DefinitionLine (..)
    , DefinitionChange (..)
    , gainedShown
    ) where

import Data.Aeson (FromJSON, ToJSON)
import Data.Text (Text)
import GHC.Generics (Generic)

import AgentSessionTools.Git (RangeCommit)
import AgentSessionTools.Pull.Types (currentBodyShown)


-- | What the base gained since the merge base, as a show prints it and
-- the state file keeps it.
data BaseGained = BaseGained
    { localCommits :: [RangeCommit]
    -- ^ The worktree's commits no @origin/*@ ref holds, newest first,
    -- every one (a side branch merged here among them), which the push
    -- sends.
    , remoteCommits :: [RangeCommit]
    -- ^ The remote head branch's commits @HEAD@ lacks, newest first
    -- (first parent), which merge first.
    , baseCommits :: [RangeCommit]
    -- ^ The base's commits @HEAD@ lacks, newest first (first parent).
    , files :: [GainedFile]
    -- ^ Every file the base changed since the merge base, in git's order.
    , ruleFiles :: RuleFiles
    -- ^ Which of those files a rule path names.
    , definitions :: Definitions
    -- ^ The definitions the base added or changed.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON BaseGained


instance FromJSON BaseGained


-- | A file the base changed.
data GainedFile = GainedFile
    { path :: FilePath
    -- ^ From the checkout root, raw.
    , sides :: ChangedSides
    -- ^ Whether the branch changed it too.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON GainedFile


instance FromJSON GainedFile


-- | Which sides changed a file since the merge base.
data ChangedSides
    = -- | The base alone.
      BaseAlone
    | -- | The base and the branch both.
      BothSides
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON ChangedSides


instance FromJSON ChangedSides


-- | The rule files among the files the base changed.
data RuleFiles
    = -- | The profile has no @rule-paths@: the check did not run.
      RulePathsUnset
    | -- | The files a rule path names, in the files' order.
      RuleFilesNamed [FilePath]
    deriving stock (Eq, Show, Generic)


instance ToJSON RuleFiles


instance FromJSON RuleFiles


-- | The definitions the base added or changed.
data Definitions
    = -- | The profile has no @definitions@: the check did not run.
      DefinitionsUnset
    | -- | The definition lines found, by path, then line.
      DefinitionsFound [DefinitionLine]
    deriving stock (Eq, Show, Generic)


instance ToJSON Definitions


instance FromJSON Definitions


-- | A line of the base's tip that a definition pattern matches.
data DefinitionLine = DefinitionLine
    { path :: FilePath
    -- ^ The file, from the checkout root.
    , lineNumber :: Int
    -- ^ The line's number in the base's tip, counted from 1.
    , text :: Text
    -- ^ The line.
    , change :: DefinitionChange
    -- ^ How the base changed it.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON DefinitionLine


instance FromJSON DefinitionLine


-- | How the base changed a definition.
data DefinitionChange
    = -- | The base added the line.
      DefinitionAdded
    | -- | The line is the nearest one at or above a hunk the base
      -- changed: a definition whose body changed (a hunk that only
      -- removes lines marks it too, and the removed line is not listed).
      DefinitionBodyChanged
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON DefinitionChange


instance FromJSON DefinitionChange


-- | The most characters of the shows' blocks the text form prints,
-- counted over the lines as printed: 'currentBodyShown', for the same
-- bound (the harness keeps an output past about 30 KB in a file and
-- hands the agent a short preview in its place); the whole of each saved
-- show is in its state file.
gainedShown :: Int
gainedShown = currentBodyShown
