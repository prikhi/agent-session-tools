{- | The @scan@ types a hit and an allow decision span: where a hit sits
('HitSite', with the file it sits in through 'siteFile' beside it), a
hit ('PrivateTermHit'), what one allow entry let stand ('AllowedHits')
and a path an allow entry names that git does not track
('UntrackedAllowPath'). The report, the input, the error and their exit
functions stay beside 'AgentSessionTools.Scan.scan', which re-exports
these.
-}
module AgentSessionTools.Scan.Types
    ( PrivateTermHit (..)
    , HitSite (..)
    , InFileData (..)
    , InCommitData (..)
    , InAddedLineData (..)
    , siteFile
    , AllowedHits (..)
    , UntrackedAllowPath (..)
    ) where

import Data.Aeson (ToJSON)
import Data.List.NonEmpty (NonEmpty)
import GHC.Generics (Generic)

import AgentSessionTools.GitHub.Types (Sha)
import AgentSessionTools.Private (Term)


-- | A private term found by scan; exit 1 when any.
data PrivateTermHit = PrivateTermHit
    { site :: HitSite
    -- ^ Where the term was found.
    , term :: Term
    -- ^ The term, as configured.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PrivateTermHit


-- | Where a hit sits.
data HitSite
    = -- | In a tracked file as it is on disk.
      InFile InFileData
    | -- | In a commit's message.
      InCommit InCommitData
    | -- | In a line a commit added, whether or not the line is still in
      -- the tree.
      InAddedLine InAddedLineData
    deriving stock (Eq, Show, Generic)


instance ToJSON HitSite


-- | A hit in the working tree.
data InFileData = InFileData
    { file :: FilePath
    -- ^ Relative to the checkout root.
    , lineNumber :: Int
    -- ^ Counted from 1.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON InFileData


-- | A hit in a commit message.
data InCommitData = InCommitData
    { commit :: Sha
    -- ^ The commit.
    , lineNumber :: Int
    -- ^ Counted from 1, the subject the first line.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON InCommitData


-- | A hit in a line a commit added.
data InAddedLineData = InAddedLineData
    { commit :: Sha
    -- ^ The commit that added the line.
    , file :: FilePath
    -- ^ The file the line was added to, relative to the checkout root, as
    -- the commit names it.
    , lineNumber :: Int
    -- ^ The line's number in the file as the commit left it, counted
    -- from 1: @git show <commit>:<file>@ shows it there.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON InAddedLineData


-- | The file a hit sits in: a tracked file's path, or the file a commit
-- added the line to; a commit message is in no file.
siteFile :: HitSite -> Maybe FilePath
siteFile = \case
    InFile inFile -> Just inFile.file
    InCommit _ -> Nothing
    InAddedLine inLine -> Just inLine.file


-- | One allow entry of the profile in use, and the hits it let stand.
data AllowedHits = AllowedHits
    { term :: Term
    -- ^ The entry's term, as configured.
    , paths :: NonEmpty FilePath
    -- ^ The files the entry names.
    , hitsAllowed :: Int
    -- ^ The hits of the term in those files, in the tree and in the lines
    -- commits added there, that the report's hits leave out: one hit per
    -- line per spelling of the term, so a line holding a term two profiles
    -- spell alike counts twice.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON AllowedHits


-- | A path an allow entry names that git does not track.
data UntrackedAllowPath = UntrackedAllowPath
    { term :: Term
    -- ^ The entry's term, as configured.
    , path :: FilePath
    -- ^ The path, as the profile gives it.
    }
    deriving stock (Eq, Show)
