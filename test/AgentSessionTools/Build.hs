{- | Small builders for the values tests put in worlds: the repository,
logins, branches, commit ids, times, pull requests and their summaries.
Each takes only what tests vary and fills the rest with plain defaults; a
builder over a parsed type errors on a refusal, since its input is the
test's own literal.
-}
module AgentSessionTools.Build
    ( repository
    , login
    , branch
    , fullSha
    , utc
    , pull
    , summary
    ) where

import Data.Text (Text)
import Data.Time (UTCTime (..), fromGregorian)

import Data.Text qualified as T

import AgentSessionTools.GitHub.Pull (PullHead (..), PullRequest (..), PullState, PullSummary (..))
import AgentSessionTools.GitHub.Types
    ( Branch
    , Login
    , MergeableState (..)
    , PullNumber (..)
    , Readiness (..)
    , Repository (..)
    , RepositoryName (..)
    , RepositoryOwner (..)
    , Sha
    , Url (..)
    , parseBranch
    , parseLogin
    , parseSha
    )


-- | The repository tests use: @example-org/example-repo@.
repository :: Repository
repository = Repository {owner = RepositoryOwner "example-org", name = RepositoryName "example-repo"}


-- | A login from a literal.
login :: Text -> Login
login = either (error . T.unpack) id . parseLogin


-- | A branch from a literal.
branch :: Text -> Branch
branch = either (error . T.unpack) id . parseBranch


-- | A full commit id from a short prefix, padded with zeros and a final
-- digit.
fullSha :: Text -> Sha
fullSha prefix = either (error . T.unpack) id $ parseSha $ T.justifyLeft 39 '0' prefix <> "1"


-- | 2026-12-08, at hours:minutes UTC.
utc :: Int -> Int -> UTCTime
utc hours minutes = UTCTime (fromGregorian 2026 12 8) (fromIntegral $ hours * 3600 + minutes * 60)


-- | A ready pull request by an author at a head, from a branch into main.
pull :: Int -> Text -> PullState -> Sha -> MergeableState -> PullRequest
pull number author state headSha mergeable =
    PullRequest
        { number = PullNumber number
        , state
        , head = PullHead {branch = branch "topic", sha = headSha}
        , base = branch "main"
        , title = "Pull request " <> T.pack (show number)
        , body = "A description."
        , readiness = Ready
        , mergeable
        , author = login author
        , url = Url $ "https://github.test/example-org/example-repo/pull/" <> T.pack (show number)
        }


-- | A ready pull request as a search lists it.
summary :: Int -> Text -> PullState -> UTCTime -> PullSummary
summary number author state updatedAt =
    PullSummary
        { number = PullNumber number
        , title = "Pull request " <> T.pack (show number)
        , state
        , readiness = Ready
        , author = login author
        , url = Url $ "https://github.test/example-org/example-repo/pull/" <> T.pack (show number)
        , updatedAt
        }
