{- | @agent-session-tools scan@: the private-terms scan over the tracked
files as they are on disk, the commit messages since the merge base with
the default branch, and the lines those commits added, with the union of
every profile's terms plus the terms held in "AgentSessionTools.Private".
A binary file, a symbolic link and a submodule are skipped and counted;
a tracked file gone from the disk is not scanned. With no merge base (a
ref never fetched, as the tool's own checkout before its first push),
every commit @HEAD@ reaches is scanned. The profile in use is the
caller's pick (the one @--profile@ names, else the one the checkout's
origin picks); its allow entries come in through 'ScanInput', none when
no profile is in use, while the terms come from every profile. An allow
entry lets its term stand in the files it names: a hit of the term
there, in the tree or in a line a commit added, is left out of the
report's hits and counted under the entry. A hit in a commit message is
never let stand. The report holds the counts read and skipped; each hit
left, with its site (a file's line, a commit message's line or a line a
commit added); and how many hits each allow entry let stand. Its exit
function is 'scanExit': exit 1 when any hit is left. Why the scan could
not run ('ScanError': git could not answer, a tracked file could not be
read, or an allow entry names a path that is not a tracked file as git
names it) has its exit function, 'scanErrorExit'. The report, the input,
the error, both exit functions and the hit and allow types are
"AgentSessionTools.Scan.Types", re-exported here; what the allow entries
decide is "AgentSessionTools.Scan.Internal.Allow".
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
import Data.Bifunctor (first)
import Data.ByteString (ByteString)
import Data.Maybe (mapMaybe)
import Effectful (Eff, (:>))
import System.FilePath ((</>))

import Data.ByteString qualified as BS

import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files, readBytes)
import AgentSessionTools.Git
    ( AddedLine (..)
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
import AgentSessionTools.Profile (PrivateProfile (..), Profile (..), ProfileEntry (..))
import AgentSessionTools.Scan.Internal.Allow (allowHits, untrackedAllowPaths)
import AgentSessionTools.Scan.Types
    ( AllowedHits (..)
    , HitSite (..)
    , InAddedLineData (..)
    , InCommitData (..)
    , InFileData (..)
    , PrivateTermHit (..)
    , ScanError (..)
    , ScanInput (..)
    , ScanReport (..)
    , UntrackedAllowPath (..)
    , scanErrorExit
    , scanExit
    )
import AgentSessionTools.Text (decodeLenient)


-- | The union of the profiles' private terms plus the terms held in code,
-- each spelling once ('everyTerm' over every profile's list).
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
    let (hits, allowed) =
            allowHits input.allow $ scanned.hits <> concatMap (commitHits added) commits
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
