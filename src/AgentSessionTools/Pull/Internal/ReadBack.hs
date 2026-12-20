{- | What a read-back compares: the pull request as GitHub shows it after
a write, against what the write planned ('Expected'), field by field in
the order 'ReadBackField' lists them ('differingFields'). A field the
command did not plan ('Nothing') is not compared: @pr ready@ plans the
readiness alone. The body is compared as 'normalizeBody' leaves both
sides. Pure; the commands under "AgentSessionTools.Pull" call it after
every write.
-}
module AgentSessionTools.Pull.Internal.ReadBack
    ( Expected (..)
    , differingFields
    ) where

import Data.Text (Text)

import AgentSessionTools.GitHub.Pull (PullHead, PullRequest (..), PullState (..))
import AgentSessionTools.GitHub.Types (Branch, Readiness)
import AgentSessionTools.Pull.Internal.Prechecks (normalizeBody)
import AgentSessionTools.Pull.Types (ReadBackField (..))


-- | What the pull request must read back as, and be open: each field
-- the write planned, 'Nothing' for one it did not.
data Expected = Expected
    { head :: Maybe PullHead
    -- ^ The head branch and its commit.
    , base :: Maybe Branch
    -- ^ The base branch.
    , title :: Maybe Text
    -- ^ The title, exact.
    , body :: Maybe Text
    -- ^ The body, compared normalised on both sides.
    , readiness :: Readiness
    -- ^ Draft or ready.
    }
    deriving stock (Eq, Show)


-- | Every field of the pull request read back that differs from the
-- plan, in 'ReadBackField''s order; a field the plan left out is not
-- compared. From a plan of base @main@ read back merged into @main@
-- with the planned title the fields are @[ReadBackState]@; from one
-- read back open with another title, @[ReadBackTitle]@.
differingFields :: Expected -> PullRequest -> [ReadBackField]
differingFields expected pull =
    [ReadBackState | pull.state /= Open]
        <> [ReadBackHead | Just planned <- [expected.head], pull.head /= planned]
        <> [ReadBackBase | Just planned <- [expected.base], pull.base /= planned]
        <> [ReadBackTitle | Just planned <- [expected.title], pull.title /= planned]
        <> [ReadBackBody | Just planned <- [expected.body], normalizeBody pull.body /= normalizeBody planned]
        <> [ReadBackReadiness | pull.readiness /= expected.readiness]
