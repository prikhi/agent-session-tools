{- | A pull request as GitHub shows it, decoded by
"AgentSessionTools.GitHub.Internal.Wire": the whole record read by
number, the summary a search lists, the files it changes, and the pull
request the tool opens.
-}
module AgentSessionTools.GitHub.Pull
    ( PullState (..)
    , PullHead (..)
    , PullRequest (..)
    , PullSummary (..)
    , NewPull (..)
    , FileStatus (..)
    , fileStatusName
    , parseFileStatus
    , PullFile (..)
    ) where

import Data.Text (Text)
import Data.Time (UTCTime)

import AgentSessionTools.GitHub.Types (Branch, Login, MergeableState, Path, PullNumber, Readiness, Sha, Url)


-- | Whether a pull request is open, closed unmerged, or merged.
data PullState
    = Open
    | Closed
    | Merged
    deriving stock (Eq, Show, Bounded, Enum)


-- | A pull request's head: a branch of the repository and the commit it
-- pointed at when read.
data PullHead = PullHead
    { branch :: Branch
    , sha :: Sha
    }
    deriving stock (Eq, Show)


-- | One pull request of the repository, as GitHub last showed it.
data PullRequest = PullRequest
    { number :: PullNumber
    , state :: PullState
    , head :: PullHead
    , base :: Branch
    , title :: Text
    , body :: Text
    , readiness :: Readiness
    , mergeable :: MergeableState
    , author :: Login
    , url :: Url
    }
    deriving stock (Eq, Show)


-- | A pull request as a search lists it: what a listing shows; the whole
-- record is a t'PullRequest' read by number.
data PullSummary = PullSummary
    { number :: PullNumber
    , title :: Text
    , state :: PullState
    , readiness :: Readiness
    , author :: Login
    , url :: Url
    , updatedAt :: UTCTime
    }
    deriving stock (Eq, Show)


-- | A pull request to open: a branch of the repository into another.
data NewPull = NewPull
    { head :: Branch
    , base :: Branch
    , title :: Text
    , body :: Text
    , readiness :: Readiness
    }
    deriving stock (Eq, Show)


-- | GitHub's status of a file a pull request touches; the wire string is
-- the vendor's value.
data FileStatus
    = FileAdded
    | FileRemoved
    | FileModified
    | FileRenamed
    | FileCopied
    | FileChanged
    | FileUnchanged
    deriving stock (Eq, Show, Bounded, Enum)


-- | A file status as GitHub spells it (@status@ of a pull request's file,
-- "List pull requests files").
fileStatusName :: FileStatus -> Text
fileStatusName = \case
    FileAdded -> "added"
    FileRemoved -> "removed"
    FileModified -> "modified"
    FileRenamed -> "renamed"
    FileCopied -> "copied"
    FileChanged -> "changed"
    FileUnchanged -> "unchanged"


-- | A file status from GitHub's spelling.
parseFileStatus :: Text -> Maybe FileStatus
parseFileStatus raw = lookup raw [(fileStatusName s, s) | s <- [minBound .. maxBound]]


-- | One file a pull request changes.
data PullFile = PullFile
    { path :: Path
    , status :: FileStatus
    }
    deriving stock (Eq, Show)
