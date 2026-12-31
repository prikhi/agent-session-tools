{-# LANGUAGE TypeFamilies #-}

{- | Reading issues: one by number ('getIssue'). A function whose effects
include 'Issues' and no write effect can only read them. At the
module's foot: the requests a read makes ('getIssueRequests') and the
path ('issuePath').
-}
module AgentSessionTools.GitHub.Effect.Issues
    ( Issues (..)
    , getIssue
    , runIssuesGitHub

      -- * Requests per operation
    , getIssueRequests
    , issuePath
    ) where

import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)

import AgentSessionTools.Clock (Clock)
import AgentSessionTools.GitHub.Failure (ApiFailure)
import AgentSessionTools.GitHub.Internal.Http (Client, getOne)
import AgentSessionTools.GitHub.Internal.Wire (decodeIssue)
import AgentSessionTools.GitHub.Issue (Issue, IssueNumber, issueNumberText)
import AgentSessionTools.GitHub.Types (ApiPath, Repository, apiPath, repositorySegments)
import AgentSessionTools.Log (Log)


-- | The issue reads.
data Issues :: Effect where
    -- | One issue by number.
    GetIssue :: Repository -> IssueNumber -> Issues m (Either ApiFailure Issue)


type instance DispatchOf Issues = Dynamic


-- | One issue by number (REST's "Get an issue").
getIssue :: (Issues :> es) => Repository -> IssueNumber -> Eff es (Either ApiFailure Issue)
getIssue repository number = send $ GetIssue repository number


-- | Answer from GitHub: @GET /repos/{owner}/{repo}/issues/{number}@,
-- one request, its reply read by 'decodeIssue'.
runIssuesGitHub :: (IOE :> es, Log :> es, Clock :> es) => Client -> Eff (Issues : es) a -> Eff es a
runIssuesGitHub client = interpret_ $ \case
    GetIssue repository number -> getOne client (issuePath repository number) [] decodeIssue


-- | The requests one 'getIssue' makes.
getIssueRequests :: Int
getIssueRequests = 1


-- | @repos/<owner>/<name>/issues/<number>@: where an issue is read and
-- where its body is replaced.
issuePath :: Repository -> IssueNumber -> ApiPath
issuePath repository number = apiPath $ repositorySegments repository <> ["issues", issueNumberText number]
