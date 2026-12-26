{- | The decoder of the branches read's reply into a 'PullBranches': the
pull request's own fields, with no connection, read through the shared
facts' decoder of "AgentSessionTools.GitHub.Internal.Wire.Activity"
('decodePullFacts') and the two fields that read alone decodes
(@headRefName@, @isCrossRepository@). The query is
"AgentSessionTools.GitHub.Internal.Activity.Query".
-}
module AgentSessionTools.GitHub.Internal.Wire.Branches
    ( decodeBranchesReply
    ) where

import Data.Aeson (Value, (.:))
import Data.Aeson.Types (Parser)

import AgentSessionTools.GitHub.Activity (HeadRepository (..), PullBranches (..))
import AgentSessionTools.GitHub.Internal.Wire (decodeBranch)
import AgentSessionTools.GitHub.Internal.Wire.Activity (PullFacts (..), atPullRequest, decodePullFacts)
import AgentSessionTools.GitHub.Pull (PullHead (..))


-- | The reply's @data@ to the branches read: the shared facts, then the
-- head branch's name (@headRefName@, a branch name) and whether it is in
-- another repository (@isCrossRepository@, a boolean). From
-- @{"headRefName": "topic", "isCrossRepository": false, "baseRefName":
-- "main", "mergeStateStatus": "BEHIND", ...}@ the branches are @topic@
-- in this repository into @main@, behind.
decodeBranchesReply :: Value -> Parser PullBranches
decodeBranchesReply = atPullRequest $ \pullRequest -> do
    facts <- decodePullFacts pullRequest
    branch <- pullRequest .: "headRefName" >>= decodeBranch
    crossRepository <- pullRequest .: "isCrossRepository"
    pure
        PullBranches
            { state = facts.state
            , head = PullHead {branch, sha = facts.headSha}
            , headRepository = if crossRepository then HeadInAnotherRepository else HeadInThisRepository
            , base = facts.base
            , mergeState = facts.mergeState
            }
