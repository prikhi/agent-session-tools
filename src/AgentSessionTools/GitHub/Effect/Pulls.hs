{-# LANGUAGE TypeFamilies #-}

{- | Reading pull requests: one by number (whole, or read for its merge,
with the merge commit and where its head is), the logged-in user's open ones
(a search, paginated), a pull request's files (paginated), and the open
ones from a head branch into a base (a paged listing that GitHub's
filter keeps to one page). A function whose effects include 'Pulls' and
no write effect can only read them. At the module's foot: the requests
each operation makes (a number, or for a paginated read a function of
its entries' count), the paths ('pullPath', 'pullsPath',
'pullFilesPath', 'searchPath') and the search query ('myOpenPullsQuery').
-}
module AgentSessionTools.GitHub.Effect.Pulls
    ( Pulls (..)
    , getPull
    , getPullWithMerge
    , listMyOpenPulls
    , getFiles
    , listOpenPullsFromHead
    , runPullsGitHub

      -- * Requests per operation
    , getPullRequests
    , getPullWithMergeRequests
    , listMyOpenPullsRequests
    , getFilesRequests
    , listOpenPullsFromHeadRequests
    , myOpenPullsQuery
    , pullPath
    , pullsPath
    , pullFilesPath
    , searchPath
    ) where

import Data.Aeson.Types (parseEither)
import Data.Bifunctor (first)
import Data.Functor ((<&>))
import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)

import Data.Aeson qualified as Aeson
import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Clock (Clock)
import AgentSessionTools.GitHub.Failure (ApiFailure (..), PagingProblem (..))
import AgentSessionTools.GitHub.Internal.Http (Client, Query, getOne, getPages, getPagesWith, pageSize)
import AgentSessionTools.GitHub.Internal.Http.Paging (countCheck)
import AgentSessionTools.GitHub.Internal.Wire
    ( SearchPage (..)
    , decodePull
    , decodePullFile
    , decodePullSummary
    , decodePullWithMerge
    , decodeSearchPage
    )
import AgentSessionTools.GitHub.Pull (PullFile, PullRequest, PullSummary, PullWithMerge)
import AgentSessionTools.GitHub.Types
    ( ApiPath
    , Branch (unBranch)
    , PullNumber
    , Repository (..)
    , RepositoryOwner (..)
    , apiPath
    , numberText
    , renderRepository
    , repositorySegments
    )
import AgentSessionTools.Log (Log)


-- | The pull request reads.
data Pulls :: Effect where
    -- | One pull request by number.
    GetPull :: Repository -> PullNumber -> Pulls m (Either ApiFailure PullRequest)
    -- | One pull request by number, read for its merge.
    GetPullWithMerge :: Repository -> PullNumber -> Pulls m (Either ApiFailure PullWithMerge)
    -- | The logged-in user's open pull requests of the repository.
    ListMyOpenPulls :: Repository -> Pulls m (Either ApiFailure [PullSummary])
    -- | Every file a pull request changes.
    GetFiles :: Repository -> PullNumber -> Pulls m (Either ApiFailure [PullFile])
    -- | The open pull requests from a head branch of the repository into
    -- a base branch: the head first, then the base.
    ListOpenPullsFromHead :: Repository -> Branch -> Branch -> Pulls m (Either ApiFailure [PullRequest])


type instance DispatchOf Pulls = Dynamic


-- | One pull request by number.
getPull :: (Pulls :> es) => Repository -> PullNumber -> Eff es (Either ApiFailure PullRequest)
getPull repository number = send $ GetPull repository number


-- | One pull request by number read for its merge: the commit GitHub
-- put on the base for a merged one, the head and where its branch is,
-- the base and the body. The by-number reads share 'pullPath' and differ
-- by their decoder.
getPullWithMerge :: (Pulls :> es) => Repository -> PullNumber -> Eff es (Either ApiFailure PullWithMerge)
getPullWithMerge repository number = send $ GetPullWithMerge repository number


-- | The logged-in user's open pull requests of the repository, as the
-- search lists them.
listMyOpenPulls :: (Pulls :> es) => Repository -> Eff es (Either ApiFailure [PullSummary])
listMyOpenPulls = send . ListMyOpenPulls


-- | Every file a pull request changes, in GitHub's order.
getFiles :: (Pulls :> es) => Repository -> PullNumber -> Eff es (Either ApiFailure [PullFile])
getFiles repository number = send $ GetFiles repository number


-- | The open pull requests from the head branch (the first branch) of
-- the repository into the base branch (the second): one at most, since
-- GitHub refuses a second from the same head into the same base (no
-- page states it; the receipt is a community one, the action
-- @peter-evans/create-pull-request@ matching that refusal's message).
listOpenPullsFromHead
    :: (Pulls :> es) => Repository -> Branch -> Branch -> Eff es (Either ApiFailure [PullRequest])
listOpenPullsFromHead repository headBranch base = send $ ListOpenPullsFromHead repository headBranch base


-- | Answer from GitHub. The listing is one search (@GET /search/issues@
-- with 'myOpenPullsQuery'), paged by its @Link@ header in pages of
-- 'pageSize' like any listing: a search that timed out on any page, or
-- one whose pages hold a different number of items than @total_count@
-- states, is 'PagingBroken'. The files are a paged listing, as is the
-- listing by head and base (@GET /repos/{owner}/{repo}/pulls@ with
-- 'openPullsFromHeadQuery': "List pull requests", whose items
-- 'decodePull' reads: a listing item carries no @mergeable@ key, which
-- the decoder reads as not computed; the receipt is a live listing of
-- this project's own repository, @gh api ... --jq '.[0] |
-- has("mergeable")'@ answering false, the item holding 36 keys against
-- the single object's 48).
runPullsGitHub :: (IOE :> es, Log :> es, Clock :> es) => Client -> Eff (Pulls : es) a -> Eff es a
runPullsGitHub client = interpret_ $ \case
    GetPull repository number -> getOne client (pullPath repository number) [] decodePull
    GetPullWithMerge repository number -> getOne client (pullPath repository number) [] decodePullWithMerge
    ListMyOpenPulls repository ->
        getPagesWith client searchPath [("q", myOpenPullsQuery repository)] decodeSearch (.items)
            <&> (>>= complete)
    GetFiles repository number -> getPages client (pullFilesPath repository number) [] decodePullFile
    ListOpenPullsFromHead repository headBranch base ->
        getPages client (pullsPath repository) (openPullsFromHeadQuery repository headBranch base) decodePull
  where
    decodeSearch body =
        first T.pack $ Aeson.eitherDecode body >>= parseEither (decodeSearchPage decodePullSummary)
    complete :: NonEmpty (SearchPage PullSummary) -> Either ApiFailure [PullSummary]
    complete pages
        | any (.incomplete) pages = Left $ PagingBroken SearchIncomplete
        | otherwise = first PagingBroken (countCheck (NE.head pages).totalCount $ length items) >> Right items
      where
        items = concatMap (.items) pages


-- | The requests one 'getPull' makes.
getPullRequests :: Int
getPullRequests = 1


-- | The requests one 'getPullWithMerge' makes: the one read of the pull
-- request, the path 'getPull' reads.
getPullWithMergeRequests :: Int
getPullWithMergeRequests = 1


-- | The requests one 'listMyOpenPulls' makes for this many matches: one
-- per page of 'pageSize', at least one.
listMyOpenPullsRequests :: Int -> Int
listMyOpenPullsRequests matches = max 1 $ (matches + pageSize - 1) `div` pageSize


-- | The requests one 'getFiles' makes for a pull request with this many
-- files: one per page of 'pageSize', at least one.
getFilesRequests :: Int -> Int
getFilesRequests files = max 1 $ (files + pageSize - 1) `div` pageSize


-- | The requests one 'listOpenPullsFromHead' makes: one, since at most
-- one open pull request comes from a head into a base, so the listing
-- is one page.
listOpenPullsFromHeadRequests :: Int
listOpenPullsFromHeadRequests = 1


-- | The search for the logged-in user's open pull requests of the
-- repository: @repo:@, @is:pr@, @is:open@ and @author:\@me@ ("Searching
-- issues and pull requests").
myOpenPullsQuery :: Repository -> Text
myOpenPullsQuery repository =
    T.unwords ["repo:" <> renderRepository repository, "is:pr", "is:open", "author:@me"]


-- | The query of the listing by head and base ("List pull requests"):
-- @head@ as @OWNER:BRANCH@ with the repository's owner, @base@ and
-- @state=open@. From @example-org/example-repo@, @topic@ and @main@
-- it is @head=example-org:topic&base=main&state=open@.
openPullsFromHeadQuery :: Repository -> Branch -> Branch -> Query
openPullsFromHeadQuery repository headBranch base =
    [ ("head", repository.owner.unRepositoryOwner <> ":" <> headBranch.unBranch)
    , ("base", base.unBranch)
    , ("state", "open")
    ]


-- | @repos/<owner>/<name>/pulls@: the listing, and where one is opened.
pullsPath :: Repository -> ApiPath
pullsPath repository = apiPath $ repositorySegments repository <> ["pulls"]


-- | @repos/<owner>/<name>/pulls/<number>@.
pullPath :: Repository -> PullNumber -> ApiPath
pullPath repository number = apiPath $ repositorySegments repository <> ["pulls", numberText number]


-- | @repos/<owner>/<name>/pulls/<number>/files@.
pullFilesPath :: Repository -> PullNumber -> ApiPath
pullFilesPath repository number = apiPath $ repositorySegments repository <> ["pulls", numberText number, "files"]


-- | @search/issues@, which lists pull requests too.
searchPath :: ApiPath
searchPath = apiPath ["search", "issues"]
