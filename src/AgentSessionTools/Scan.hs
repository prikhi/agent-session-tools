{- | @agent-session-tools scan@: the private-terms scan over the tracked
files as they are on disk, the commit messages since the merge base with
the default branch, and the lines those commits added, with the union of
every profile's terms plus the terms held in "AgentSessionTools.Private".
A binary file, a symbolic link and a submodule are skipped and counted;
a tracked file gone from the disk is not scanned. With no merge base (a
ref never fetched, as the tool's own checkout before its first push),
every commit @HEAD@ reaches is scanned. The allow entries of the profile
in use let a term stand in the files they name, in the tree and in the
lines commits added there; a commit message is never allowed. The report
(the counts read and skipped, each hit with its site: a file's line, a
commit message's line, or a line a commit added, and what each allow
entry let stand) has its exit function beside it: exit 1 when any term
is found. Why the scan could not run ('ScanError': git could not answer,
a tracked file could not be read, or an allow entry names a path git
does not track) has its exit function beside it. The hit and allow
types are "AgentSessionTools.Scan.Types", re-exported here; what the
allow entries decide is "AgentSessionTools.Scan.Internal.Allow".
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
    , scanExit

      -- * Running the scan
    , ScanInput (..)
    , scanTerms
    , isBinary
    , binaryWindow
    , scan
    , ScanError (..)
    , UntrackedAllowPath (..)
    , scanErrorExit
    ) where

import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT, except, runExceptT)
import Data.Aeson (ToJSON)
import Data.Bifunctor (first)
import Data.ByteString (ByteString)
import Data.List.NonEmpty (NonEmpty)
import Data.Maybe (mapMaybe)
import Effectful (Eff, (:>))
import GHC.Generics (Generic)
import System.FilePath ((</>))

import Data.ByteString qualified as BS

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files, readBytes)
import AgentSessionTools.Git
    ( AddedLine (..)
    , BaseRef
    , Commit (..)
    , Git
    , GitFailure
    , TrackedFile (..)
    , TrackedKind (..)
    , addedLinesSince
    , commitsSince
    , mergeBase
    , trackedFiles
    )
import AgentSessionTools.Private (Hit (..), Term, everyHit, everyTerm, within)
import AgentSessionTools.Profile (AllowEntry, PrivateProfile (..), Profile (..), ProfileEntry (..))
import AgentSessionTools.Scan.Internal.Allow (allowHits, untrackedAllowPaths)
import AgentSessionTools.Scan.Types
    ( AllowedHits (..)
    , HitSite (..)
    , InAddedLineData (..)
    , InCommitData (..)
    , InFileData (..)
    , PrivateTermHit (..)
    , UntrackedAllowPath (..)
    )
import AgentSessionTools.Text (decodeLenient)


-- | What the scan read, and every hit.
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
    -- order; none without one.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ScanReport


-- | Done with no hit; the subject failed with any.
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
    -- ^ The allow entries of the profile in use; none without one.
    }
    deriving stock (Eq, Show)


-- | The union of the profiles' private terms plus the terms held in code,
-- each once ('everyTerm' over every profile's list).
scanTerms :: [ProfileEntry] -> [Term]
scanTerms entries = everyTerm $ map (.terms) $ mapMaybe (.profile.private) entries


-- | Whether the bytes are a binary file's: a NUL byte in the first
-- 'binaryWindow' bytes.
isBinary :: ByteString -> Bool
isBinary = BS.elem 0 . BS.take binaryWindow


-- | How many leading bytes decide whether a file is binary: 8000, git's
-- own rule (@FIRST_FEW_BYTES@ in @xdiff-interface.c@, which
-- @buffer_is_binary@ applies).
binaryWindow :: Int
binaryWindow = 8000


-- | Scan the tracked files, then the commits since the merge base: each
-- commit's message and the lines it added; the hits the allow entries
-- let stand are counted apart. Answers a 'ScanError' when git gave no
-- answer, a tracked file could not be read, or an allow entry names a
-- path git does not track (checked before any file is read).
scan :: (Git :> es, Files :> es) => ScanInput -> Eff es (Either ScanError ScanReport)
scan input = runExceptT $ do
    files <- git $ trackedFiles input.root
    except $ first AllowPathsUntracked $ untrackedAllowPaths input.allow files
    scanned <- scanFiles files
    base <- git $ mergeBase input.root input.base
    commits <- git $ commitsSince input.root base
    added <- git $ addedLinesSince input.root base
    let (hits, allowed) = allowHits input.allow $ scanned.hits <> concatMap (commitHits added) commits
    pure
        ScanReport
            { filesScanned = scanned.scanned
            , binariesSkipped = scanned.binaries
            , symlinksSkipped = scanned.symlinks
            , submodulesSkipped = scanned.submodules
            , commitsScanned = length commits
            , hits
            , allowed
            }
  where
    git :: (Monad m) => m (Either GitFailure a) -> ExceptT ScanError m a
    git reading = lift reading >>= except . first ScanGitFailed
    scanFiles = foldlM' (scanFile input) noneScanned
    commitHits added commit =
        [ PrivateTermHit {site = InCommit InCommitData {commit = commit.sha, lineNumber = hit.line}, term = hit.term}
        | hit <- everyHit input.terms commit.message
        ]
            <> [ PrivateTermHit {site = InAddedLine InAddedLineData {commit = commit.sha, file, lineNumber}, term}
               | AddedLine {commit = sha, file, lineNumber, text} <- added
               , sha == commit.sha
               , term <- input.terms
               , term `within` text
               ]


-- | What scanning the files found so far.
data FilesScanned = FilesScanned
    { scanned :: Int
    -- ^ Files read and scanned.
    , binaries :: Int
    -- ^ Files skipped as binary.
    , symlinks :: Int
    -- ^ Symbolic links skipped.
    , submodules :: Int
    -- ^ Submodules skipped.
    , hits :: [PrivateTermHit]
    -- ^ The hits so far, in file order then line order.
    }


-- | Nothing scanned yet.
noneScanned :: FilesScanned
noneScanned = FilesScanned {scanned = 0, binaries = 0, symlinks = 0, submodules = 0, hits = []}


-- | One tracked entry folded in: a link or a submodule counted and
-- skipped; a file read, skipped as binary or scanned; a file gone from
-- the disk left out; any other read failure stops the scan.
scanFile :: (Files :> es) => ScanInput -> FilesScanned -> TrackedFile -> ExceptT ScanError (Eff es) FilesScanned
scanFile input sofar entry = case entry.kind of
    SymbolicLink -> pure sofar {symlinks = sofar.symlinks + 1}
    Submodule -> pure sofar {submodules = sofar.submodules + 1}
    RegularFile -> readFile'
    ExecutableFile -> readFile'
  where
    readFile' =
        lift (readBytes $ input.root </> entry.path) >>= \case
            Left failure
                | failure.problem == Missing -> pure sofar
                | otherwise -> except $ Left $ ScanFileUnreadable failure
            Right bytes
                | isBinary bytes -> pure sofar {binaries = sofar.binaries + 1}
                | otherwise -> pure sofar {scanned = sofar.scanned + 1, hits = sofar.hits <> fileHits bytes}
    fileHits bytes =
        [ PrivateTermHit {site = InFile InFileData {file = entry.path, lineNumber = hit.line}, term = hit.term}
        | hit <- everyHit input.terms $ decodeLenient bytes
        ]


-- | A left fold in a monad, strict in the accumulator.
foldlM' :: (Monad m) => (b -> a -> m b) -> b -> [a] -> m b
foldlM' step = go
  where
    go sofar = \case
        [] -> pure sofar
        next : rest -> step sofar next >>= \sofar' -> sofar' `seq` go sofar' rest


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
