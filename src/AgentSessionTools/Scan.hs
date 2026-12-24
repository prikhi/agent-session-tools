{- | @agent-session-tools scan@: private terms and scratch files.
The private-terms scan reads the tracked
files as they are on disk, the commit messages since the merge base with
the base ref (@origin/\<branch\>@ for the input's base branch, the
profile's @default-base@; @origin/HEAD@ without one), and the lines
those commits added. The terms are
the union of every profile's plus the terms built into the tool
("AgentSessionTools.Private"). A binary file ('isBinary' in
"AgentSessionTools.Text"), a symbolic link and a submodule are skipped
and counted ('isFile' in "AgentSessionTools.Git" says which kinds are
read); a tracked file gone from the disk is not
scanned. With no merge base (the causes are 'MergeBaseLookup''s),
every commit @HEAD@ reaches in this clone is scanned, and the report
says so, with the fetch of the base when it is a branch.
The input ('ScanInput') carries the allow entries of the profile in use
(the one @--profile@ names, else the one whose @[repository] origin@
matches the checkout's origin), none when no profile is in use. An allow
entry allows its term in the files it names, on disk and in the lines
that commits added to them; at a symbolic link it names, in the lines
commits added to the link alone, since the link's content on disk is
skipped. A hit an entry allows is left out of the report's hits and
counted under the first entry that allows it. An entry allows a hit
whose term equals its own up to letter case, with both or neither
matching only at a word's end (@matchesAlike@ in
"AgentSessionTools.Private"). The input also carries the scratch
patterns of the profile in use (none when no profile is in use or it has
no @[scratch]@ table); when it has one or more, the files the branch adds
since the same merge base (every file of @HEAD@ with none) are listed, and
each whose own name a pattern matches is a scratch file of the report
('scratchFilesAmong' in "AgentSessionTools.ScratchFiles"), which fails
the scan as a hit does. Why the scan could not run is 'ScanError',
with its exit function 'scanErrorExit'. The report, with 'scanExit', and
the hit and allow types are "AgentSessionTools.Scan.Types", re-exported
here; what the allow entries decide, and what is never allowed, is
"AgentSessionTools.Scan.Internal.Allow".
-}
module AgentSessionTools.Scan
    ( -- * The report
      ScanReport (..)
    , PrivateTermHit (..)
    , HitSite (..)
    , InFileData (..)
    , InCommitData (..)
    , InAddedLineData (..)
    , AllowedHits (..)
    , MergeBaseLookup (..)
    , MergeBaseMissingData (..)
    , ScratchCheck (..)
    , scanExit

      -- * Running the scan
    , ScanInput (..)
    , scanTerms
    , scan
    , ScanError (..)
    , AllowPathNotAFile (..)
    , scanErrorExit
    ) where

import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT, except, runExceptT)
import Data.Bifunctor (first)
import Data.List.NonEmpty (NonEmpty)
import Data.Map.Strict (Map)
import Data.Maybe (mapMaybe)
import Effectful (Eff, (:>))
import System.FilePath ((</>))

import Data.Map.Strict qualified as Map

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files, readBytes)
import AgentSessionTools.Git
    ( AddedLine (..)
    , Commit (..)
    , Git
    , GitFailure
    , TrackedFile (..)
    , TrackedKind (..)
    , addedFilesSince
    , addedLinesSince
    , commitsSince
    , defaultBaseRef
    , isFile
    , mergeBase
    , trackedFiles
    )
import AgentSessionTools.GitHub.Types (Branch)
import AgentSessionTools.GitNextCommand (fetchBaseNext)
import AgentSessionTools.Private (Hit (..), Term, everyHit, everyTerm, within)
import AgentSessionTools.Profile (AllowEntry, PrivateProfile (..), Profile (..), ProfileEntry (..))
import AgentSessionTools.Scan.Internal.Allow (allowHits, allowPathsNotFiles)
import AgentSessionTools.Scan.Types
    ( AllowPathNotAFile (..)
    , AllowedHits (..)
    , HitSite (..)
    , InAddedLineData (..)
    , InCommitData (..)
    , InFileData (..)
    , MergeBaseLookup (..)
    , MergeBaseMissingData (..)
    , PrivateTermHit (..)
    , ScanReport (..)
    , ScratchCheck (..)
    , scanExit
    )
import AgentSessionTools.ScratchFiles (ScratchPattern, scratchFilesAmong)
import AgentSessionTools.Text (decodeLenient, isBinary)


-- | The union of the profiles' private terms plus the terms built into
-- the tool, each spelling once ('everyTerm' over every profile's list).
scanTerms :: [ProfileEntry] -> [Term]
scanTerms entries = everyTerm $ map (.terms) $ mapMaybe (.profile.private) entries


-- | What the scan reads.
data ScanInput = ScanInput
    { root :: FilePath
    -- ^ The checkout root.
    , base :: Maybe Branch
    -- ^ The branch the merge base is taken against, as
    -- @origin/\<branch\>@ (the profile's @default-base@), or Nothing for
    -- @origin/HEAD@ ('defaultBaseRef'). The commits scanned are those
    -- after the merge base up to @HEAD@; with no merge base found, every
    -- commit @HEAD@ reaches.
    , terms :: [Term]
    -- ^ Every term to find: every profile's private terms and the terms
    -- built into the tool, each spelling once ('scanTerms' builds it).
    , allow :: [AllowEntry]
    -- ^ The allow entries of the profile in use alone; empty when no
    -- profile is in use or it has none.
    , scratch :: [ScratchPattern]
    -- ^ The scratch patterns of the profile in use alone; empty when no
    -- profile is in use or it has no @[scratch]@ table, and then the
    -- files the branch adds are not listed.
    }
    deriving stock (Eq, Show)


-- | Why the scan could not run.
data ScanError
    = -- | git could not answer.
      ScanGitFailed GitFailure
    | -- | A tracked file could not be read.
      ScanFileUnreadable FileFailure
    | -- | An allow entry of the profile in use names a path that is not a
      -- tracked file the scan reads, spelled as git lists it: every such
      -- path, in the entries' order, each with what git tracks there. Git
      -- tracks nothing at such a path, or tracks a submodule there. An
      -- entry naming an untracked path would allow its term in a file
      -- added there later; the scan reads no file in a submodule, so an
      -- entry naming one would allow nothing. So the scan does not run.
      AllowPathsNotFiles (NonEmpty AllowPathNotAFile)
    deriving stock (Eq, Show)


-- | A read the tool could not make is 'Unreachable'; an allow entry naming
-- a path that is not a tracked file the scan reads is the profile's to
-- fix, a 'UsageError'.
scanErrorExit :: ScanError -> Exit
scanErrorExit = \case
    ScanGitFailed _ -> Unreachable
    ScanFileUnreadable _ -> Unreachable
    AllowPathsNotFiles _ -> UsageError


-- | Scan the tracked files, then the commits since the merge base: each
-- commit's message and the lines it added; the hits the allow entries
-- allowed are counted apart. With scratch patterns, the files the branch
-- adds since that base are listed and matched too. The report says
-- whether the merge base was found, and, when none was with a branch
-- base, carries that branch's fetch. Answers a 'ScanError' when git gave no
-- answer, a tracked file could not be read, or an allow entry names a
-- path git does not track as a file or a symbolic link
-- ('allowEntryMayName'), spelled as git lists it: an untracked path (a
-- glob, a @./@ prefix or a directory among them) or a submodule;
-- checked before any file is read.
scan :: (Git :> es, Files :> es) => ScanInput -> Eff es (Either ScanError ScanReport)
scan input = runExceptT $ do
    files <- git $ trackedFiles input.root
    except $ first AllowPathsNotFiles $ allowPathsNotFiles input.allow files
    scanned <- scanFiles files
    base <- git $ mergeBase input.root baseRef
    commits <- git $ commitsSince input.root base
    added <- git $ addedLinesSince input.root base
    addedFiles <- if null input.scratch then pure [] else git $ addedFilesSince input.root base
    let (hits, allowed) =
            allowHits input.allow $ scanned.hits <> concatMap (commitHits added) commits
    pure
        ScanReport
            { filesScanned = scanned.scanned
            , binariesSkipped = scanned.binaries
            , symlinksSkipped = skippedCount scanned SymbolicLink
            , submodulesSkipped = skippedCount scanned Submodule
            , commitsScanned = length commits
            , hits
            , allowed
            , scratchFiles = scratchFilesAmong input.scratch addedFiles
            , mergeBase = lookedUp base
            }
  where
    baseRef = defaultBaseRef input.base
    -- With no merge base the report names the ref, and the fetch of the
    -- base when it is a branch: origin/HEAD names none to fetch.
    lookedUp = \case
        Just sha -> MergeBaseFound sha
        Nothing ->
            MergeBaseMissing
                MergeBaseMissingData {ref = baseRef, scratchCheck, fetch = fetchBaseNext input.root <$> input.base}
    scratchCheck = if null input.scratch then NoScratchPattern else ScratchCheckRan
    git :: (Monad m) => m (Either GitFailure a) -> ExceptT ScanError m a
    git reading = lift reading >>= except . first ScanGitFailed
    scanFiles = foldlM' (scanFile input) noneScanned
    commitHits added commit =
        [ PrivateTermHit {site = InCommit inCommit, term = hit.term}
        | hit <- everyHit input.terms commit.message
        , let inCommit = InCommitData {commit = commit.sha, lineNumber = hit.line}
        ]
            <> [ PrivateTermHit {site = InAddedLine inLine, term}
               | AddedLine {commit = sha, file, lineNumber, text} <- added
               , sha == commit.sha
               , let inLine = InAddedLineData {commit = commit.sha, file, lineNumber}
               , term <- input.terms
               , term `within` text
               ]


-- | What scanning the files found so far.
data FilesScanned = FilesScanned
    { scanned :: Int
    -- ^ Files read and scanned.
    , binaries :: Int
    -- ^ Files skipped as binary.
    , skipped :: Map TrackedKind Int
    -- ^ The entries skipped unread, counted by kind: the symbolic links
    -- and the submodules ('isFile').
    , hits :: [PrivateTermHit]
    -- ^ The hits so far, in file order then line order.
    }


-- | Nothing scanned yet.
noneScanned :: FilesScanned
noneScanned = FilesScanned {scanned = 0, binaries = 0, skipped = Map.empty, hits = []}


-- | How many entries of a kind the fold skipped unread, for the report:
-- a kind the scan reads ('isFile') is never skipped, so its count is 0.
-- Every constructor of 'TrackedKind' is named, so a kind added later
-- must say here whether the scan reads it or the report counts it.
skippedCount :: FilesScanned -> TrackedKind -> Int
skippedCount sofar = \case
    RegularFile -> 0
    ExecutableFile -> 0
    SymbolicLink -> Map.findWithDefault 0 SymbolicLink sofar.skipped
    Submodule -> Map.findWithDefault 0 Submodule sofar.skipped


-- | One tracked entry folded in: an entry of a kind the scan does not
-- read ('isFile': a link or a submodule) counted and skipped; a file
-- read, skipped as binary or scanned; a file gone from the disk left
-- out; any other read failure stops the scan.
scanFile :: (Files :> es) => ScanInput -> FilesScanned -> TrackedFile -> ExceptT ScanError (Eff es) FilesScanned
scanFile input sofar entry
    | isFile entry.kind = readFile'
    | otherwise = pure sofar {skipped = Map.insertWith (+) entry.kind 1 sofar.skipped}
  where
    readFile' =
        lift (readBytes $ input.root </> entry.path) >>= \case
            Left failure
                | failure.problem == Missing -> pure sofar
                | otherwise -> except $ Left $ ScanFileUnreadable failure
            Right bytes
                | isBinary bytes -> pure sofar {binaries = sofar.binaries + 1}
                | otherwise ->
                    pure sofar {scanned = sofar.scanned + 1, hits = sofar.hits <> fileHits bytes}
    fileHits bytes =
        [ PrivateTermHit {site = InFile inFile, term = hit.term}
        | hit <- everyHit input.terms $ decodeLenient bytes
        , let inFile = InFileData {file = entry.path, lineNumber = hit.line}
        ]


-- | A left fold in a monad, strict in the accumulator.
foldlM' :: (Monad m) => (b -> a -> m b) -> b -> [a] -> m b
foldlM' step = go
  where
    go sofar = \case
        [] -> pure sofar
        next : rest -> step sofar next >>= \sofar' -> sofar' `seq` go sofar' rest
