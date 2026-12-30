{- | A pull request as GitHub shows it: the whole record read by number,
the summary a search lists, the files it changes, and the pull request
the tool opens, whose title is parsed into its own type ('Title'). Each
vendor enum has its spelling and its parser beside it; the state, which
a state file holds, encodes to and decodes from JSON through aeson's
generic encoding, and a file, which the files report carries, encodes.
-}
module AgentSessionTools.GitHub.Pull
    ( PullState (..)
    , pullStateName
    , parsePullState
    , PullHead (..)
    , PullRequest (..)
    , CloseOutStanding (..)
    , PullCloseOut (..)
    , closeOutMerged
    , PullSummary (..)
    , Title (unTitle)
    , parseTitle
    , NewPull (..)
    , FileStatus (..)
    , fileStatusName
    , parseFileStatus
    , PullFile (..)
    ) where

import Data.Aeson (FromJSON, ToJSON)
import Data.Text (Text)
import Data.Time (UTCTime)
import GHC.Generics (Generic)

import Data.Text qualified as T

import AgentSessionTools.GitHub.Types
    ( Branch
    , Login
    , MergeableState
    , NodeId
    , Path
    , PullNumber
    , Readiness
    , Repository
    , Sha
    , Url
    , fromName
    )


-- | Whether a pull request is open, closed unmerged, or merged
-- (@PullRequestState@, the GraphQL reference's enums page; REST spells
-- it as @state@ with @merged_at@).
data PullState
    = -- | Open.
      Open
    | -- | Closed without merging.
      Closed
    | -- | Merged.
      Merged
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON PullState


instance FromJSON PullState


-- | A pull request state as GraphQL spells it.
pullStateName :: PullState -> Text
pullStateName = \case
    Open -> "OPEN"
    Closed -> "CLOSED"
    Merged -> "MERGED"


-- | A pull request state from GraphQL's spelling; 'Nothing' for a
-- spelling GitHub does not list, which the decoder reports by name.
parsePullState :: Text -> Maybe PullState
parsePullState = fromName pullStateName


-- | A pull request's head: a branch of the repository and the commit it
-- pointed at when read.
data PullHead = PullHead
    { branch :: Branch
    -- ^ The head branch.
    , sha :: Sha
    -- ^ The commit it pointed at when read.
    }
    deriving stock (Eq, Show)


-- | One pull request of the repository, as GitHub last showed it.
data PullRequest = PullRequest
    { number :: PullNumber
    -- ^ Its number.
    , state :: PullState
    -- ^ Open, closed or merged.
    , head :: PullHead
    -- ^ The head branch and its commit.
    , base :: Branch
    -- ^ The branch it merges into.
    , title :: Text
    -- ^ The title, one line.
    , body :: Text
    -- ^ The body; empty when GitHub sent @null@.
    , readiness :: Readiness
    -- ^ Draft or ready.
    , mergeable :: MergeableState
    -- ^ Whether it can be merged, as GitHub last computed it.
    , author :: Login
    -- ^ Who opened it.
    , url :: Url
    -- ^ Its page on the web.
    }
    deriving stock (Eq, Show)


-- | Where a pull request stands for its close-out: open, closed
-- unmerged, or merged with the commit GitHub put on the base.
data CloseOutStanding
    = -- | Open.
      StandingOpen
    | -- | Closed without merging.
      StandingClosed
    | -- | Merged: the commit on the base (@merge_commit_sha@), the merge
      -- commit, the squash commit or the last rebased commit alike (the
      -- REST page "Get a pull request").
      StandingMerged Sha
    deriving stock (Eq, Show, Generic)


instance ToJSON CloseOutStanding


-- | One pull request as its close-out reads it: the merge commit held
-- for a merged pull request alone (GitHub sets @merge_commit_sha@ on an
-- open one too, as its test merge: the REST page "Get a pull request"),
-- with its head, the head's repository, its base and its body.
data PullCloseOut = PullCloseOut
    { number :: PullNumber
    -- ^ Its number.
    , standing :: CloseOutStanding
    -- ^ Open, closed unmerged, or merged with the commit on the base.
    , head :: PullHead
    -- ^ The head branch and its commit.
    , headRepository :: Maybe Repository
    -- ^ The repository the head branch is in; 'Nothing' when GitHub sent
    -- @null@ (the repository deleted).
    , base :: Branch
    -- ^ The branch it merges into.
    , body :: Text
    -- ^ The body; empty when GitHub sent @null@.
    }
    deriving stock (Eq, Show)


-- | Whether the close-out reads the pull request as merged. From
-- 'StandingMerged' it is 'True'; from 'StandingOpen' and 'StandingClosed',
-- 'False'.
closeOutMerged :: PullCloseOut -> Bool
closeOutMerged closeOut = case closeOut.standing of
    StandingMerged _ -> True
    StandingOpen -> False
    StandingClosed -> False


-- | A pull request as a search lists it: what a listing shows, which
-- the record read by number (t'PullRequest') carries too, but for the
-- node id, which the summary alone carries: @pr ready@ finds its draft
-- in the search, and nothing reads the record before that mutation.
data PullSummary = PullSummary
    { number :: PullNumber
    -- ^ Its number.
    , nodeId :: NodeId
    -- ^ Its GraphQL id, which the ready mutation takes.
    , title :: Text
    -- ^ The title, one line.
    , state :: PullState
    -- ^ Open, closed or merged.
    , readiness :: Readiness
    -- ^ Draft or ready.
    , author :: Login
    -- ^ Who opened it.
    , url :: Url
    -- ^ Its page on the web.
    , updatedAt :: UTCTime
    -- ^ When it last changed, as the search states it.
    }
    deriving stock (Eq, Show)


-- | A pull request's title as the tool sends one: one line, no space at
-- either end, not empty; built by its parser, whose checks are the whole
-- rule. A title GitHub shows ('PullRequest', 'PullSummary') stays text:
-- it is GitHub's value, read, not parsed.
newtype Title = Title {unTitle :: Text}
    deriving stock (Eq, Show)


-- | A title from its text: the line check runs before the strip, so one
-- with a newline or a carriage return anywhere, a trailing one included,
-- is refused rather than stripped; then the space around it is stripped;
-- an empty one is refused. From @"  A title. "@ it is @A title.@.
parseTitle :: Text -> Either Text Title
parseTitle raw
    | T.any (`elem` ['\n', '\r']) raw = Left $ "not a title (one line): " <> raw
    | T.null stripped = Left "not a title: it is empty"
    | otherwise = Right $ Title stripped
  where
    stripped = T.strip raw


-- | A pull request to open: a branch of the repository into another.
data NewPull = NewPull
    { head :: Branch
    -- ^ The branch to merge.
    , base :: Branch
    -- ^ The branch to merge into.
    , title :: Title
    -- ^ The title.
    , body :: Text
    -- ^ The body.
    , readiness :: Readiness
    -- ^ Opened as a draft, or ready.
    }
    deriving stock (Eq, Show)


-- | GitHub's status of a file a pull request touches; the wire string is
-- the vendor's value (@status@ of a pull request's file, "List pull
-- requests files" in the REST reference).
data FileStatus
    = -- | Added by the pull request.
      FileAdded
    | -- | Removed by it.
      FileRemoved
    | -- | Changed in content.
      FileModified
    | -- | Renamed; the path is the new one.
      FileRenamed
    | -- | Copied from another file.
      FileCopied
    | -- | Changed in a way GitHub does not class as a modification (a
      -- mode change).
      FileChanged
    | -- | Listed, yet unchanged.
      FileUnchanged
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON FileStatus


-- | A file status as REST spells it.
fileStatusName :: FileStatus -> Text
fileStatusName = \case
    FileAdded -> "added"
    FileRemoved -> "removed"
    FileModified -> "modified"
    FileRenamed -> "renamed"
    FileCopied -> "copied"
    FileChanged -> "changed"
    FileUnchanged -> "unchanged"


-- | A file status from REST's spelling; 'Nothing' for a spelling GitHub
-- does not list, which the decoder reports by name.
parseFileStatus :: Text -> Maybe FileStatus
parseFileStatus = fromName fileStatusName


-- | One file a pull request changes.
data PullFile = PullFile
    { path :: Path
    -- ^ The file's path in the repository.
    , status :: FileStatus
    -- ^ What the pull request did to it.
    , additions :: Int
    -- ^ The lines it added.
    , deletions :: Int
    -- ^ The lines it deleted.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON PullFile
