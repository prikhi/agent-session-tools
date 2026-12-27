{- | What one suite run did under a mutant: from how the bounded run
ended and the suite's output ('suiteOutcome'), the ordered alternatives,
the first that fits winning. Pure.
-}
module AgentSessionTools.Mutate.Internal.Outcome
    ( suiteOutcome
    ) where

import Data.List.NonEmpty (nonEmpty)
import Data.Maybe (mapMaybe)
import Data.Text (Text)

import AgentSessionTools.Mutate.Types (SuiteOutcome (..))
import AgentSessionTools.Process (BoundedOutcome (..), ProgramExit (..))
import AgentSessionTools.Profile (GroupedPattern, patternGroup)
import AgentSessionTools.Text (textLines)


-- | The outcome of one suite run, in order, the first that fits: the
-- bounded run ended by the limit is 'TimedOut'; an exit of 0 is
-- 'Survived'; an exit that is not 0 with lines of the log the failed-test
-- pattern matches is 'Caught' with each match's first group, a failed
-- test's name, in the log's order; else 'Untested'. From a nonzero exit
-- and a log holding @  the record names the supervisor:   FAIL@ under
-- the example pattern, the one caught test is
-- @the record names the supervisor@.
suiteOutcome :: GroupedPattern -> BoundedOutcome -> Text -> SuiteOutcome
suiteOutcome failedTest ended output = case ended of
    Killed -> TimedOut
    ExitedWithin ExitedZero -> Survived
    ExitedWithin (ExitedNonZero _) ->
        maybe Untested Caught $ nonEmpty $ mapMaybe (patternGroup failedTest) $ textLines output
