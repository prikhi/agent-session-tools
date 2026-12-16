{- | Small builders for the values tests put in worlds: the repository,
commit ids, times, pull requests and their summaries. Each takes only
what tests vary and fills the rest with plain defaults.
-}
module AgentSessionTools.Build
    ( repo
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
    ( Branch (..)
    , Login (..)
    , MergeableState (..)
    , Owner (..)
    , PullNumber (..)
    , Readiness (..)
    , RepoName (..)
    , RepoRef (..)
    , Sha
    , Url (..)
    , mkSha
    )


-- | The repository tests use.
repo :: RepoRef
repo = RepoRef (Owner "example-org") (RepoName "example-repo")


-- | A full commit id from a short prefix, padded with zeros and a final
-- digit.
fullSha :: Text -> Sha
fullSha prefix = either (error . T.unpack) id $ mkSha $ T.justifyLeft 39 '0' prefix <> "1"


-- | 2026-12-08, at hours:minutes UTC.
utc :: Int -> Int -> UTCTime
utc hours mins = UTCTime (fromGregorian 2026 12 8) (fromIntegral $ hours * 3600 + mins * 60)


-- | A ready pull request by an author at a head, from a branch into main.
pull :: Int -> Text -> PullState -> Sha -> MergeableState -> PullRequest
pull n author state headSha mergeable =
    PullRequest
        { number = PullNumber n
        , state
        , head = PullHead {branch = Branch "topic", sha = headSha}
        , base = Branch "main"
        , title = "Pull request " <> T.pack (show n)
        , body = "A description."
        , readiness = Ready
        , mergeable
        , author = Login author
        , url = Url $ "https://github.test/example-org/example-repo/pull/" <> T.pack (show n)
        }


-- | A ready pull request as a search lists it.
summary :: Int -> Text -> PullState -> UTCTime -> PullSummary
summary n author state updatedAt =
    PullSummary
        { number = PullNumber n
        , title = "Pull request " <> T.pack (show n)
        , state
        , readiness = Ready
        , author = Login author
        , url = Url $ "https://github.test/example-org/example-repo/pull/" <> T.pack (show n)
        , updatedAt
        }
