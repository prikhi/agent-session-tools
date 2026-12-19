{- | Decoders from the checks read's reply into a 'HeadChecks'.
'decodeChecksReply' reads the reply to the first page: the pull request's
own facts and the first page of the head commit's rollup, each through
the decoder of "AgentSessionTools.GitHub.Internal.Wire.Activity".
'headChecksOf' builds the head checks ("AgentSessionTools.GitHub.Activity")
from the facts and the rollup's nodes whole. The query is
"AgentSessionTools.GitHub.Internal.Activity.Query".
-}
module AgentSessionTools.GitHub.Internal.Wire.Checks
    ( ChecksReply (..)
    , decodeChecksReply
    , headChecksOf
    ) where

import Data.Aeson (Value)
import Data.Aeson.Types (Parser)

import AgentSessionTools.GitHub.Activity (Check, HeadChecks (..))
import AgentSessionTools.GitHub.Internal.Http.Paging (Connection)
import AgentSessionTools.GitHub.Internal.Wire.Activity
    ( PullFacts (..)
    , atPullRequest
    , decodeChecksPage
    , decodePullFacts
    )


-- | The reply to the checks read's first page: the pull request's own
-- fields and the first page of the head commit's rollup contexts.
data ChecksReply = ChecksReply
    { pull :: PullFacts
    -- ^ The pull request's own fields.
    , checks :: Connection Check
    -- ^ The first page of the head commit's rollup contexts; an empty
    -- connection while the commit has no check.
    }
    deriving stock (Eq, Show)


-- | The reply's @data@ to the checks read's first page: the facts and the
-- rollup's first page, both read from the one pull request object. From
-- a reply whose pull request holds 6 contexts on one page the connection
-- holds those nodes with no next page.
decodeChecksReply :: Value -> Parser ChecksReply
decodeChecksReply value = do
    pull <- atPullRequest decodePullFacts value
    checks <- decodeChecksPage value
    pure ChecksReply {pull, checks}


-- | The head checks from the pull request's facts and the rollup's nodes
-- whole: the head's commit id, the base branch, the mergeable state and
-- every check in the rollup's order. From facts on base @main@,
-- mergeable @UNKNOWN@, and two nodes, the head checks carry @main@,
-- @MergeableUnknown@ and those two checks.
headChecksOf :: PullFacts -> [Check] -> HeadChecks
headChecksOf facts checks =
    HeadChecks {headSha = facts.headSha, base = facts.base, mergeable = facts.mergeable, checks}
