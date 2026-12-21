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
does not track) has its exit function beside it.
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
    , describeScanError
    , scanErrorExit
    ) where

import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT, except, runExceptT)
import Data.Aeson (ToJSON)
import Data.Bifunctor (first)
import Data.ByteString (ByteString)
import Data.List.NonEmpty (NonEmpty)
import Data.Maybe (listToMaybe, mapMaybe)
import Data.Text (Text)
import Effectful (Eff, (:>))
import GHC.Generics (Generic)
import System.FilePath ((</>))

import Data.ByteString qualified as BS
import Data.List.NonEmpty qualified as NE
import Data.Set qualified as Set
import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files, describeFileFailure, readBytes)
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
    , describeGitFailure
    , mergeBase
    , trackedFiles
    )
import AgentSessionTools.GitHub.Types (Sha)
import AgentSessionTools.Private (Hit (..), Term, everyHit, everyTerm, matchesAlike, renderTerm, within)
import AgentSessionTools.Profile (AllowEntry (..), PrivateProfile (..), Profile (..), ProfileEntry (..))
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
    -- message's hits then its added lines'; an allowed hit left out.
    , allowed :: [AllowedHits]
    -- ^ One per allow entry of the profile in use, in the profile's
    -- order; none without one.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ScanReport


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
    -- commits added there, that the report's hits leave out.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON AllowedHits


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
    except $ first AllowPathsUntracked $ allowPathsTracked input.allow files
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


-- | Every path of the allow entries that git does not track, with its
-- entry's term, in the entries' order; none, and the scan goes on. From
-- one entry naming @a.cabal@ and @gone.txt@ over the tracked @a.cabal@
-- it is @gone.txt@ with that entry's term.
allowPathsTracked :: [AllowEntry] -> [TrackedFile] -> Either (NonEmpty UntrackedAllowPath) ()
allowPathsTracked entries files = maybe (Right ()) Left $ NE.nonEmpty untracked
  where
    tracked = Set.fromList $ map (.path) files
    untracked =
        [ UntrackedAllowPath {term = entry.term, path}
        | entry <- entries
        , path <- NE.toList entry.paths
        , not $ Set.member path tracked
        ]


-- | The hits no allow entry lets stand, in their order, and each entry
-- with the count it let stand. An entry lets a hit stand when the hit's
-- term matches alike the entry's (another profile may spell it in another
-- case) and the hit sits in a file the entry names; a hit
-- two entries allow counts for the first. From the hits of @me@ in
-- @a.cabal@ and in a commit message, with one entry allowing @me@ in
-- @a.cabal@, it is the commit message's hit, and that entry with 1.
allowHits :: [AllowEntry] -> [PrivateTermHit] -> ([PrivateTermHit], [AllowedHits])
allowHits entries found =
    ( [hit | (hit, Nothing) <- judged]
    , [ AllowedHits
            { term = entry.term
            , paths = entry.paths
            , hitsAllowed = length [() | (_, Just allowing) <- judged, allowing == position]
            }
      | (position, entry) <- numbered
      ]
    )
  where
    numbered = zip [0 :: Int ..] entries
    judged = [(hit, listToMaybe [position | (position, entry) <- numbered, allows entry hit]) | hit <- found]
    allows entry hit = matchesAlike entry.term hit.term && maybe False (`elem` entry.paths) (siteFile hit.site)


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
      -- would hide nothing today and a hit tomorrow, so the scan does not
      -- run.
      AllowPathsUntracked (NonEmpty UntrackedAllowPath)
    deriving stock (Eq, Show)


-- | A path an allow entry names that git does not track.
data UntrackedAllowPath = UntrackedAllowPath
    { term :: Term
    -- ^ The entry's term, as configured.
    , path :: FilePath
    -- ^ The path, as the profile gives it.
    }
    deriving stock (Eq, Show)


-- | One line: what could not be read or used, and why.
describeScanError :: ScanError -> Text
describeScanError = \case
    ScanGitFailed failure -> describeGitFailure failure
    ScanFileUnreadable failure -> describeFileFailure failure
    AllowPathsUntracked untracked ->
        "an allow entry names a path git does not track: "
            <> T.intercalate ", " (map named $ NE.toList untracked)
  where
    named each = T.pack each.path <> " (" <> renderTerm each.term <> ")"


-- | A read the tool could not make is 'Unreachable'; an allow entry naming
-- an untracked path is the profile's to fix, a 'UsageError'.
scanErrorExit :: ScanError -> Exit
scanErrorExit = \case
    ScanGitFailed _ -> Unreachable
    ScanFileUnreadable _ -> Unreachable
    AllowPathsUntracked _ -> UsageError
