{- | The @scan@ types: the report ('ScanReport', with 'scanExit'), the
input ('ScanInput'), why the scan could not run ('ScanError', with
'scanErrorExit'), a hit ('PrivateTermHit'), where it sits ('HitSite',
the record each site carries, and the file it sits in through
'siteFile' beside it), how many hits one allow entry let stand
('AllowedHits') and a path an allow entry names that git does not
track ('UntrackedAllowPath').
-}
module AgentSessionTools.Scan.Types
    ( ScanReport (..)
    , scanExit
    , ScanInput (..)
    , ScanError (..)
    , scanErrorExit
    , PrivateTermHit (..)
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

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure)
import AgentSessionTools.Git (BaseRef, GitFailure)
import AgentSessionTools.GitHub.Types (Sha)
import AgentSessionTools.Private (Term)
import AgentSessionTools.Profile (AllowEntry)


-- | What the scan read, the hits no allow entry let stand, and how many
-- each entry let stand.
data ScanReport = ScanReport
    { filesScanned :: Int
    -- ^ Tracked files read and scanned.
    , binariesSkipped :: Int
    -- ^ Tracked files skipped as binary.
    , symlinksSkipped :: Int
    -- ^ Tracked symbolic links, skipped: the link is not a file of the tree.
    , submodulesSkipped :: Int
    -- ^ Tracked submodules, skipped: their files belong to another checkout.
    , commitsScanned :: Int
    -- ^ Commits whose message and added lines were scanned.
    , hits :: [PrivateTermHit]
    -- ^ In file order then line order; then per commit, newest first, its
    -- message's hits then its added lines'; a hit an allow entry let
    -- stand is left out (counted under @allowed@).
    , allowed :: [AllowedHits]
    -- ^ One per allow entry of the profile in use, in the profile's
    -- order; empty when no profile is in use or it has no allow entry.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ScanReport


-- | Done when no hit is left after the allow entries; the subject failed
-- with any.
scanExit :: ScanReport -> Exit
scanExit report
    | null report.hits = Done
    | otherwise = SubjectFailed


-- | What the scan reads.
data ScanInput = ScanInput
    { root :: FilePath
    -- ^ The checkout root.
    , base :: BaseRef
    -- ^ The ref the merge base is taken against.
    , terms :: [Term]
    -- ^ Every term to find; 'scanTerms' builds it.
    , allow :: [AllowEntry]
    -- ^ The allow entries of the profile in use; empty when no profile is
    -- in use or it has none.
    }
    deriving stock (Eq, Show)


-- | Why the scan could not run.
data ScanError
    = -- | git could not answer.
      ScanGitFailed GitFailure
    | -- | A tracked file could not be read.
      ScanFileUnreadable FileFailure
    | -- | An allow entry of the profile in use names a path git does not
      -- track: every such path, in the entries' order. A stale entry
      -- hides nothing today and would hide a hit tomorrow, so the scan
      -- does not run.
      AllowPathsUntracked (NonEmpty UntrackedAllowPath)
    deriving stock (Eq, Show)


-- | A read the tool could not make is 'Unreachable'; an allow entry naming
-- an untracked path is the profile's to fix, a 'UsageError'.
scanErrorExit :: ScanError -> Exit
scanErrorExit = \case
    ScanGitFailed _ -> Unreachable
    ScanFileUnreadable _ -> Unreachable
    AllowPathsUntracked _ -> UsageError


-- | A private term found by scan, and where.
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
    -- ^ Counted from 1; the subject is line 1.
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
    -- from 1: @git show <commit>:<file>@ prints the file with the line at
    -- that number.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON InAddedLineData


-- | The file a hit sits in: a tracked file's path, or the file a commit
-- added the line to; a commit message is in no file. From @InAddedLine@
-- at @pkg/a.cabal@ it is @Just \"pkg/a.cabal\"@; from @InCommit@ it is
-- @Nothing@.
siteFile :: HitSite -> Maybe FilePath
siteFile = \case
    InFile inFile -> Just inFile.file
    InCommit _ -> Nothing
    InAddedLine inLine -> Just inLine.file


-- | One allow entry of the profile in use, and how many hits it let stand.
data AllowedHits = AllowedHits
    { term :: Term
    -- ^ The entry's term, as configured.
    , paths :: NonEmpty FilePath
    -- ^ The files the entry names, each relative to the checkout root as
    -- git names it and matched whole: no glob, and a directory names no
    -- file in it.
    , hitsAllowed :: Int
    -- ^ How many hits of the entry's term in those files, in the tree and
    -- in the lines commits added there, this entry let stand; a hit an
    -- earlier entry let stand is not counted again. A line counts once per
    -- spelling of the term the scan runs with: two profiles listing the
    -- term in different cases make one line count twice.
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
