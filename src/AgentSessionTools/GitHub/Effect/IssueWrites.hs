{-# LANGUAGE TypeFamilies #-}

{- | Writing issues: replace an issue's body; kept apart from the reads,
so a command that only reads cannot post. One builder makes the
'WriteRequest' ('issueBodyRequest'); the real interpreter sends it and
answers 'Posted' with the decoded reply, and the dry-run interpreter
sends nothing and answers 'NotSent' with the same request, as the pull
writes do; 'runIssueWritesFor' picks one by the mode. The request count
is at the module's foot.
-}
module AgentSessionTools.GitHub.Effect.IssueWrites
    ( IssueWrites (..)
    , replaceIssueBody
    , runIssueWritesFor
    , runIssueWritesGitHub
    , runIssueWritesDryRun
    , issueBodyRequest

      -- * The requests
    , replaceIssueBodyRequests
    ) where

import Data.Text (Text)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)

import AgentSessionTools.Clock (Clock)
import AgentSessionTools.GitHub.Effect.Issues (issuePath)
import AgentSessionTools.GitHub.Failure (ApiFailure)
import AgentSessionTools.GitHub.Internal.Http (Client, patchOne)
import AgentSessionTools.GitHub.Internal.Wire (decodeIssue, encodeReplacedBody)
import AgentSessionTools.GitHub.Issue (Issue, IssueNumber)
import AgentSessionTools.GitHub.Types (Repository)
import AgentSessionTools.GitHub.Write (WriteAnswer (..), WriteMethod (..), WriteMode (..), WriteRequest (..))
import AgentSessionTools.Log (Log)


-- | The issue writes.
data IssueWrites :: Effect where
    -- | Replace an issue's body; the issue the 200 reply carries.
    ReplaceIssueBody :: Repository -> IssueNumber -> Text -> IssueWrites m (Either ApiFailure (WriteAnswer Issue))


type instance DispatchOf IssueWrites = Dynamic


-- | Replace the issue's body (REST's "Update an issue", the body alone);
-- the issue GitHub answers with, or the request under @--dry-run@. An
-- 'ApiFailure' when GitHub rejected or could not take the patch.
replaceIssueBody
    :: (IssueWrites :> es) => Repository -> IssueNumber -> Text -> Eff es (Either ApiFailure (WriteAnswer Issue))
replaceIssueBody repository number body = send $ ReplaceIssueBody repository number body


-- | The interpreter the mode picks: GitHub's under 'Post', the one that
-- sends nothing under 'DryRun'.
runIssueWritesFor
    :: (IOE :> es, Log :> es, Clock :> es) => WriteMode -> Client -> Eff (IssueWrites : es) a -> Eff es a
runIssueWritesFor = \case
    Post -> runIssueWritesGitHub
    DryRun -> const runIssueWritesDryRun


-- | Send the request 'issueBodyRequest' makes, a REST patch through the
-- request layer, the 200 reply decoded as the issue. The request layer
-- waits its turn through the clock, hence 'Clock' in the constraint.
runIssueWritesGitHub :: (IOE :> es, Log :> es, Clock :> es) => Client -> Eff (IssueWrites : es) a -> Eff es a
runIssueWritesGitHub client = interpret_ $ \case
    ReplaceIssueBody repository number body ->
        let request = issueBodyRequest repository number body
         in fmap Posted <$> patchOne client request.path request.body decodeIssue


-- | Send nothing and answer the request 'issueBodyRequest' makes: the
-- interpreter @--dry-run@ installs, so the command runs its reads and
-- its pre-checks and its report carries the request it would have sent.
runIssueWritesDryRun :: Eff (IssueWrites : es) a -> Eff es a
runIssueWritesDryRun = interpret_ $ \case
    ReplaceIssueBody repository number body -> pure $ Right $ NotSent $ issueBodyRequest repository number body


-- | The body's request: @PATCH repos/{owner}/{repo}/issues/{number}@
-- with the body alone, so nothing else of the issue changes. From issue
-- 34 and @"- [x] Done (#7)"@ the body sent is
-- @{"body": "- [x] Done (#7)"}@.
issueBodyRequest :: Repository -> IssueNumber -> Text -> WriteRequest
issueBodyRequest repository number body =
    WriteRequest {method = RestPatch, path = issuePath repository number, body = encodeReplacedBody body}


-- | The requests one 'replaceIssueBody' makes.
replaceIssueBodyRequests :: Int
replaceIssueBodyRequests = 1
