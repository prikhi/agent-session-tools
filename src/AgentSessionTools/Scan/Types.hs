{- | The @scan@ types: the report ('ScanReport', with 'scanExit'; its
scratch files are "AgentSessionTools.ScratchFiles"' 'ScratchFile'),
whether a merge base with the base ref was found ('MergeBaseLookup'; the
ref, whether the scratch check ran ('ScratchCheck') and the fetch when
none was, 'MergeBaseMissingData'), a hit
('PrivateTermHit'), where it sits ('HitSite'; 'InFileData',
'InCommitData' and 'InAddedLineData', the record each constructor
carries; 'matchableFile', the file an allow entry can name for it), how
many hits one allow entry allowed ('AllowedHits') and a path an allow
entry names that is not a tracked file the scan reads
('AllowPathNotAFile').
-}
module AgentSessionTools.Scan.Types
    ( ScanReport (..)
    , scanExit
    , MergeBaseLookup (..)
    , MergeBaseMissingData (..)
    , ScratchCheck (..)
    , PrivateTermHit (..)
    , HitSite (..)
    , InFileData (..)
    , InCommitData (..)
    , InAddedLineData (..)
    , matchableFile
    , AllowedHits (..)
    , AllowPathNotAFile (..)
    ) where

import Data.Aeson (ToJSON)
import Data.List.NonEmpty (NonEmpty)
import GHC.Generics (Generic)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Git (BaseRef, TrackedKind, quotedByGit)
import AgentSessionTools.GitHub.Types (NextCommand, Sha)
import AgentSessionTools.Private (Term)
import AgentSessionTools.ScratchFiles (ScratchFile)


-- | What the scan read, the hits no allow entry allowed, and how many
-- each entry allowed.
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
    -- ^ The tree's hits first, by tracked file in git's order, then by
    -- line; then each commit's hits, newest commit first, its message's
    -- before its added lines'. A hit an allow entry allowed is left out
    -- (counted under @allowed@).
    , allowed :: [AllowedHits]
    -- ^ One per allow entry of the profile in use, in the profile's
    -- order; empty when no profile is in use or it has no allow entry.
    , scratchFiles :: [ScratchFile]
    -- ^ The files the branch adds since the merge base (every file of
    -- @HEAD@ with none) whose names a scratch pattern of the profile in
    -- use matches, in git's order; empty when the profile in use has no
    -- pattern. No allow entry touches them.
    , mergeBase :: MergeBaseLookup
    -- ^ Whether a merge base with the base ref was found, so whether the
    -- commits and the added files were taken since it or without one;
    -- held with scratch patterns or without.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ScanReport


-- | Whether the scan found a merge base of @HEAD@ with the base ref.
data MergeBaseLookup
    = -- | Found: the commits after it were read, and, with scratch
      -- patterns, the files @HEAD@ adds against it.
      MergeBaseFound Sha
    | -- | None found (the base never fetched here, the clone shallow, a
      -- mistyped @default-base@, or no history shared with the base): the
      -- commits @HEAD@ reaches in this clone were read (a shallow clone
      -- holds none past its depth), and, with scratch patterns, every file
      -- of @HEAD@ counted as added.
      MergeBaseMissing MergeBaseMissingData
    deriving stock (Eq, Show, Generic)


instance ToJSON MergeBaseLookup


-- | The base ref no merge base was found with, whether every file of
-- @HEAD@ was counted as added, and the command that fetches the base.
data MergeBaseMissingData = MergeBaseMissingData
    { ref :: BaseRef
    -- ^ The ref the merge base was sought with: @origin/\<branch\>@ for
    -- the profile's @default-base@, else @origin/HEAD@.
    , scratchCheck :: ScratchCheck
    -- ^ Whether the scratch check ran, so whether every file of @HEAD@
    -- was counted as added.
    , fetch :: Maybe NextCommand
    -- ^ The fetch of the base branch into @origin/\<branch\>@, deepening
    -- a shallow clone ('fetchBaseNext' in
    -- "AgentSessionTools.GitNextCommand"), when the base is a branch;
    -- Nothing for @origin/HEAD@, which names no branch to fetch.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON MergeBaseMissingData


-- | Whether the scratch check ran over the files the branch adds. Its
-- JSON form is the constructor's name as a string.
data ScratchCheck
    = -- | The profile in use has scratch patterns, so the files were
      -- listed: with no merge base, every file of @HEAD@.
      ScratchCheckRan
    | -- | The profile in use has no scratch pattern, so no file was listed
      -- or counted.
      NoScratchPattern
    deriving stock (Eq, Show, Generic)


instance ToJSON ScratchCheck


-- | 'Done' when no hit is left after the allow entries and no scratch
-- file is found; 'SubjectFailed' when either is.
scanExit :: ScanReport -> Exit
scanExit report
    | null report.hits && null report.scratchFiles = Done
    | otherwise = SubjectFailed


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
    -- the commit's @+++@ header spells it: a path git quoted keeps its
    -- quotes and escapes ('quotedByGit').
    , lineNumber :: Int
    -- ^ The line's number in the file as the commit left it, counted
    -- from 1: @git show <commit>:<file>@ prints the file with the line at
    -- that number.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON InAddedLineData


-- | The file an allow entry can name for a hit: a tracked file's path, or
-- the file a commit added the line to, unless git quoted that path in
-- the @+++@ header ('quotedByGit'); a commit message is in no file. A
-- quoted path gives Nothing because the field keeps git's quoted
-- spelling, while an entry's paths are checked against the raw tracked
-- paths. For a hit in a line a commit added to @pkg/a.cabal@ it is
-- @Just \"pkg/a.cabal\"@; for one in a line of the file tab<TAB>here.txt,
-- whose path git quotes in the header, it is @Nothing@, as for a hit in
-- a commit message.
matchableFile :: HitSite -> Maybe FilePath
matchableFile = \case
    InFile inFile -> Just inFile.file
    InCommit _ -> Nothing
    InAddedLine inLine
        | quotedByGit inLine.file -> Nothing
        | otherwise -> Just inLine.file


-- | One allow entry of the profile in use, and how many hits it allowed.
data AllowedHits = AllowedHits
    { term :: Term
    -- ^ The entry's term, as configured.
    , paths :: NonEmpty FilePath
    -- ^ The files the entry names, each relative to the checkout root as
    -- git names it and matched whole. Every one is a regular or
    -- executable file git tracks, or a symbolic link, since the scan
    -- stops on any other path ('allowPathsNotFiles' in
    -- "AgentSessionTools.Scan.Internal.Allow").
    , hitsAllowed :: Int
    -- ^ How many hits this entry allowed: hits of its term in those
    -- files, on disk and in the lines that commits added there; at a
    -- symbolic link, in the lines commits added to the link alone, since
    -- its content on disk is not scanned. A hit in
    -- a line whose file git quoted in the @+++@ header (a name holding a
    -- double quote, a backslash or an ASCII control character;
    -- 'quotedByGit') is never counted. A hit an earlier entry allowed is
    -- not counted again. One line gives one hit per spelling of the term
    -- the scan runs with: when two profiles list the term in different
    -- cases, one line gives two hits.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON AllowedHits


-- | A path an allow entry names that is not a tracked file the scan
-- reads: git tracks nothing there, or tracks a submodule there, in
-- which the scan reads no file ('allowEntryMayName' in
-- "AgentSessionTools.Git").
data AllowPathNotAFile = AllowPathNotAFile
    { term :: Term
    -- ^ The entry's term, as configured.
    , path :: FilePath
    -- ^ The path, as the profile gives it.
    , kind :: Maybe TrackedKind
    -- ^ What git tracks at the path: Nothing when it tracks nothing
    -- there; Just 'Submodule' otherwise. Never a file kind or a symbolic
    -- link: the scan stops on no path an entry may name.
    }
    deriving stock (Eq, Show)
