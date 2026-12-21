{- | What a read-back compares: the pull request as GitHub shows it after
a write, against what the read-back must show ('Expected'), field by
field in the order 'ReadBackField' lists them ('differingFields'). A
field left 'Nothing' is not compared; the state and the readiness
always are, the readiness also against the write's own reply when it
reported one. The body is compared normalized on both sides
('normalizeBody'). Pure; the shared reads are in
"AgentSessionTools.Pull.Internal.Read".
-}
module AgentSessionTools.Pull.Internal.ReadBack
    ( Expected (..)
    , differingFields
    ) where

import Data.Text (Text)

import AgentSessionTools.GitHub.Pull (PullHead, PullRequest (..), PullState)
import AgentSessionTools.GitHub.Types (Branch, Readiness)
import AgentSessionTools.Pull.Internal.Prechecks (normalizeBody)
import AgentSessionTools.Pull.Types (ReadBackField (..))


-- | What the pull request must read back as: each field the write
-- planned, 'Nothing' for one it did not. The state and the readiness
-- are never 'Nothing', since every write has both in hand. The state:
-- open and ready plan open; body plans the state it read before the
-- write. The readiness: open plans what was asked, ready plans ready,
-- body what it read before.
data Expected = Expected
    { state :: PullState
    -- ^ Open, closed or merged.
    , head :: Maybe PullHead
    -- ^ The head branch and its commit.
    , base :: Maybe Branch
    -- ^ The base branch.
    , title :: Maybe Text
    -- ^ The title, exact (GitHub's text, not a parsed 'Title').
    , body :: Maybe Text
    -- ^ The body, compared normalized on both sides.
    , readiness :: Readiness
    -- ^ Draft or ready.
    }
    deriving stock (Eq, Show)


-- | Every field of the pull request read back that differs from what
-- the write expected, in 'ReadBackField''s order, each once; a field
-- the plan left out is not compared. The second argument is the
-- readiness the write's own reply reported, when it reported one (the
-- mark-ready mutation's payload; 'Nothing' for the REST writes, whose
-- reply is not compared): a reply still a draft is the readiness
-- differing, whatever the read-back shows. From a plan of base @main@
-- read back merged into @main@ with the planned title the fields are
-- @[ReadBackState]@; from one read back open with another title,
-- @[ReadBackTitle]@; from a ready plan whose mutation answered a draft,
-- read back ready, @[ReadBackReadiness]@.
differingFields :: Expected -> Maybe Readiness -> PullRequest -> [ReadBackField]
differingFields expected answered pull =
    [ReadBackState | pull.state /= expected.state]
        <> [ReadBackHead | differs expected.head pull.head]
        <> [ReadBackBase | differs expected.base pull.base]
        <> [ReadBackTitle | differs expected.title pull.title]
        <> [ReadBackBody | differs (normalizeBody <$> expected.body) (normalizeBody pull.body)]
        <> [ReadBackReadiness | pull.readiness /= expected.readiness || answeredDiffers]
  where
    -- The reply's readiness, when it reported one, against the planned one.
    answeredDiffers = maybe False (/= expected.readiness) answered
    -- A planned value against the one found: a field not planned never differs.
    differs :: (Eq a) => Maybe a -> a -> Bool
    differs planned found = maybe False (/= found) planned
