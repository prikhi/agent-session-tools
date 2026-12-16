{-# LANGUAGE TypeFamilies #-}

{- | Reading pull requests: one by number, the signed-in user's open ones,
and a pull request's files. A function whose effects include 'Pulls' and
no write effect can only read them. The requests each operation makes
are a constant beside it, which the parity test checks against the
fixture server's count.
-}
module AgentSessionTools.GitHub.Effect.Pulls
    ( Pulls (..)
    , getPull
    , listMyOpenPulls
    , getFiles
    , runPullsGitHub

      -- * Requests per operation
    , getPullRequests
    , listMyOpenPullsRequests
    , getFilesRequests
    , myOpenPullsQuery
    , pullPath
    , pullFilesPath
    ) where

import Data.Bifunctor (first)
import Data.Functor ((<&>))
import Data.Text (Text)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)

import Data.Text qualified as T

import AgentSessionTools.Clock (Clock)
import AgentSessionTools.GitHub.Failure (ApiFailure (..), PagingProblem (..))
import AgentSessionTools.GitHub.Internal.Http (Client, getOne, getPages, pageSize)
import AgentSessionTools.GitHub.Internal.Http.Paging (countCheck)
import AgentSessionTools.GitHub.Internal.Wire
    ( SearchPage (..)
    , decodePull
    , decodePullFile
    , decodePullSummary
    , decodeSearchPage
    )
import AgentSessionTools.GitHub.Pull (PullFile, PullRequest, PullSummary)
import AgentSessionTools.GitHub.Types (ApiPath, PullNumber (..), RepoRef, apiPath, renderRepoRef, repoSegments)
import AgentSessionTools.Log (Log)


-- | The pull request reads.
data Pulls :: Effect where
    GetPull :: RepoRef -> PullNumber -> Pulls m (Either ApiFailure PullRequest)
    ListMyOpenPulls :: RepoRef -> Pulls m (Either ApiFailure [PullSummary])
    GetFiles :: RepoRef -> PullNumber -> Pulls m (Either ApiFailure [PullFile])


type instance DispatchOf Pulls = Dynamic


-- | One pull request by number.
getPull :: (Pulls :> es) => RepoRef -> PullNumber -> Eff es (Either ApiFailure PullRequest)
getPull repo number = send $ GetPull repo number


-- | The signed-in user's open pull requests of the repository, as the
-- search lists them.
listMyOpenPulls :: (Pulls :> es) => RepoRef -> Eff es (Either ApiFailure [PullSummary])
listMyOpenPulls = send . ListMyOpenPulls


-- | Every file a pull request changes, in GitHub's order.
getFiles :: (Pulls :> es) => RepoRef -> PullNumber -> Eff es (Either ApiFailure [PullFile])
getFiles repo number = send $ GetFiles repo number


-- | Answer from GitHub. The listing is one search (@GET /search/issues@
-- with 'myOpenPullsQuery', one page of 'pageSize'): a search that timed
-- out, or one stating more matches than the page holds, is
-- 'PagingBroken'. The files are a paged listing.
runPullsGitHub :: (IOE :> es, Log :> es, Clock :> es) => Client -> Eff (Pulls : es) a -> Eff es a
runPullsGitHub client = interpret_ $ \case
    GetPull repo number -> getOne client (pullPath repo number) [] decodePull
    ListMyOpenPulls repo ->
        getOne
            client
            (apiPath ["search", "issues"])
            [("q", myOpenPullsQuery repo), ("per_page", T.pack $ show pageSize)]
            (decodeSearchPage decodePullSummary)
            <&> (>>= complete)
    GetFiles repo number -> getPages client (pullFilesPath repo number) [] decodePullFile
  where
    complete page
        | page.incomplete = Left $ PagingBroken SearchIncomplete
        | otherwise = first PagingBroken (countCheck page.totalCount $ length page.items) >> Right page.items


-- | The requests one 'getPull' makes.
getPullRequests :: Int
getPullRequests = 1


-- | The requests one 'listMyOpenPulls' makes.
listMyOpenPullsRequests :: Int
listMyOpenPullsRequests = 1


-- | The requests one 'getFiles' makes for a pull request with this many
-- files: one per page of 'pageSize', at least one.
getFilesRequests :: Int -> Int
getFilesRequests files = max 1 $ (files + pageSize - 1) `div` pageSize


-- | The search for the signed-in user's open pull requests of the
-- repository: @repo:@, @is:pr@, @is:open@ and @author:\@me@ ("Searching
-- issues and pull requests").
myOpenPullsQuery :: RepoRef -> Text
myOpenPullsQuery repo = T.unwords ["repo:" <> renderRepoRef repo, "is:pr", "is:open", "author:@me"]


-- | @repos/<owner>/<name>/pulls/<number>@.
pullPath :: RepoRef -> PullNumber -> ApiPath
pullPath repo number = apiPath $ repoSegments repo <> ["pulls", numberText number]


-- | @repos/<owner>/<name>/pulls/<number>/files@.
pullFilesPath :: RepoRef -> PullNumber -> ApiPath
pullFilesPath repo number = apiPath $ repoSegments repo <> ["pulls", numberText number, "files"]


-- | A number as a path segment.
numberText :: PullNumber -> Text
numberText number = T.pack $ show number.unPullNumber
