{- | @agent-session-tools scan@: the private-terms scan over the working
tree and over the commit messages since the merge base with the default
branch, with the union of every profile's terms plus the attribution
trailer held in "AgentSessionTools.Private". The working tree is every
file git tracks, read as it is on disk; a file whose first 8000 bytes
hold a NUL byte is binary and skipped, and a tracked file that is gone
from the disk is not scanned.
With no merge base (a ref never fetched, as the tool's own checkout
before its first push), every commit @HEAD@ reaches is scanned. The
pre-push hook's check; exit 1 when any term is found.
-}
module AgentSessionTools.Scan
    ( -- * The report
      ScanReport (..)
    , PrivateTermHit (..)
    , HitSite (..)
    , InFileData (..)
    , InCommitData (..)
    , scanExit
    , scanExits

      -- * Running the scan
    , ScanInput (..)
    , scanTerms
    , isBinary
    , scan
    , ScanError (..)
    , describeScanError
    , scanErrorExit
    ) where

import Data.Aeson (ToJSON (..), object, (.=))
import Data.ByteString (ByteString)
import Data.List (nub)
import Data.Text (Text)
import Effectful (Eff, (:>))
import GHC.Generics (Generic)
import System.FilePath ((</>))

import Data.ByteString qualified as BS
import Data.Text.Encoding qualified as TE
import Data.Text.Encoding.Error qualified as TE

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files, describeFileFailure, readBytes)
import AgentSessionTools.Git
    ( BaseRef
    , Commit (..)
    , Git
    , GitFailure
    , commitsSince
    , describeGitFailure
    , mergeBase
    , trackedFiles
    )
import AgentSessionTools.GitHub.Types (Sha (..))
import AgentSessionTools.Private (Hit (..), Term, attributionTrailer, everyHit, renderTerm)
import AgentSessionTools.Profile (PrivateProfile (..), Profile (..), ProfileEntry (..))


-- | What the scan read, and every hit.
data ScanReport = ScanReport
    { filesScanned :: Int
    -- ^ Tracked files read and scanned.
    , binariesSkipped :: Int
    -- ^ Tracked files skipped as binary.
    , commitsScanned :: Int
    -- ^ Commit messages scanned.
    , hits :: [PrivateTermHit]
    -- ^ In file order then line order, then in commit order, newest
    -- commit first.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ScanReport


-- | A private term found by scan; exit 1 when any.
data PrivateTermHit = PrivateTermHit
    { site :: HitSite
    , term :: Term
    }
    deriving stock (Eq, Show)


-- | The fields as declared; the term as configured.
instance ToJSON PrivateTermHit where
    toJSON hit = object ["site" .= hit.site, "term" .= renderTerm hit.term]


-- | Where a hit sits.
data HitSite
    = InFile InFileData
    | InCommit InCommitData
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
    , lineNumber :: Int
    -- ^ Counted from 1, the subject the first line.
    }
    deriving stock (Eq, Show)


-- | The fields as declared; the commit as its id.
instance ToJSON InCommitData where
    toJSON site = object ["commit" .= site.commit.unSha, "lineNumber" .= site.lineNumber]


-- | Done with no hit; the subject failed with any.
scanExit :: ScanReport -> Exit
scanExit report
    | null report.hits = Done
    | otherwise = SubjectFailed


-- | The exits a scan ends with: the image of 'scanExit'.
scanExits :: [Exit]
scanExits = [Done, SubjectFailed]


-- | What the scan reads.
data ScanInput = ScanInput
    { root :: FilePath
    -- ^ The checkout root.
    , base :: BaseRef
    -- ^ The ref the merge base is taken against.
    , terms :: [Term]
    -- ^ Every term to find; 'scanTerms' builds it.
    }
    deriving stock (Eq, Show)


-- | The union of the profiles' private terms plus the attribution
-- trailer, each once.
scanTerms :: [ProfileEntry] -> [Term]
scanTerms entries =
    nub $ attributionTrailer : concat [private.terms | entry <- entries, Just private <- [entry.profile.private]]


-- | Whether the bytes are a binary file's: a NUL byte in the first 8000.
isBinary :: ByteString -> Bool
isBinary = BS.elem 0 . BS.take 8000


-- | Scan the tracked files, then the commit messages since the merge
-- base.
scan :: (Git :> es, Files :> es) => ScanInput -> Eff es (Either ScanError ScanReport)
scan input =
    trackedFiles input.root >>= \case
        Left failure -> pure $ Left $ ScanGitFailed failure
        Right files ->
            scanFiles files (0, 0, []) >>= \case
                Left failure -> pure $ Left failure
                Right (filesScanned, binariesSkipped, hitsInFiles) ->
                    mergeBase input.root input.base >>= \case
                        Left failure -> pure $ Left $ ScanGitFailed failure
                        Right base ->
                            commitsSince input.root base >>= \case
                                Left failure -> pure $ Left $ ScanGitFailed failure
                                Right commits ->
                                    pure $
                                        Right
                                            ScanReport
                                                { filesScanned
                                                , binariesSkipped
                                                , commitsScanned = length commits
                                                , hits = hitsInFiles <> concatMap commitHits commits
                                                }
  where
    scanFiles [] (scanned, skipped, hits) = pure $ Right (scanned, skipped, reverse hits)
    scanFiles (file : rest) (scanned, skipped, hits) =
        readBytes (input.root </> file) >>= \case
            Left failure
                | failure.problem == Missing -> scanFiles rest (scanned, skipped, hits)
                | otherwise -> pure $ Left $ ScanFileUnreadable failure
            Right bytes
                | isBinary bytes -> scanFiles rest (scanned, skipped + 1, hits)
                | otherwise -> scanFiles rest (scanned + 1, skipped, reverse (fileHits file bytes) <> hits)
    fileHits file bytes =
        [ PrivateTermHit {site = InFile InFileData {file, lineNumber = hit.line}, term = hit.term}
        | hit <- everyHit input.terms $ TE.decodeUtf8With TE.lenientDecode bytes
        ]
    commitHits commit =
        [ PrivateTermHit {site = InCommit InCommitData {commit = commit.sha, lineNumber = hit.line}, term = hit.term}
        | hit <- everyHit input.terms commit.message
        ]


-- | Why the scan could not read.
data ScanError
    = -- | git could not answer.
      ScanGitFailed GitFailure
    | -- | A tracked file could not be read.
      ScanFileUnreadable FileFailure
    deriving stock (Eq, Show)


-- | One line: what could not be read, and why.
describeScanError :: ScanError -> Text
describeScanError = \case
    ScanGitFailed failure -> describeGitFailure failure
    ScanFileUnreadable failure -> describeFileFailure failure


-- | A scan error is a read the tool could not make.
scanErrorExit :: ScanError -> Exit
scanErrorExit _ = Unreachable
