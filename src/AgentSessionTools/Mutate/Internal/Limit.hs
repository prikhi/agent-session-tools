{- | The time limits of a mutate run: a mutant's limit derived from the
unmutated run's wall time ('timeLimit', with its two named constants,
'unmutatedMultiple' and 'limitFloor'), and the unmutated run's own
limit ('unmutatedLimit'). Pure.
-}
module AgentSessionTools.Mutate.Internal.Limit
    ( timeLimit
    , unmutatedMultiple
    , limitFloor
    , unmutatedLimit
    ) where

import AgentSessionTools.GitHub.Types (Seconds (..))


-- | A mutant's time limit from the unmutated run's wall time: that time
-- 'unmutatedMultiple' times, whole seconds, and 'limitFloor' at the
-- least. From 142 s it is 426 s; from 0 s it is 3 s.
timeLimit :: Seconds -> Seconds
timeLimit elapsed = Seconds $ max limitFloor.unSeconds $ unmutatedMultiple * elapsed.unSeconds


-- | How many unmutated runs long a mutant's run may be: 3. A mutant's run
-- rebuilds a module and its dependents where the unmutated run rebuilt
-- what the checkout's changed files, copied over the worktree, touched,
-- so a run three unmutated runs long is waiting on something, not
-- building.
unmutatedMultiple :: Int
unmutatedMultiple = 3


-- | The least a mutant's limit may be: 3 s, so a sub-second suite does
-- not get a limit no rebuild fits.
limitFloor :: Seconds
limitFloor = Seconds 3


-- | The unmutated run's own limit: 3600 s. A hung unmutated suite would
-- otherwise hold the run forever: nothing in the tool but a limit ends a
-- child, and nothing outside the tool (no supervisor over the run) does;
-- an hour is past the longest suite run observed, this repository's cold
-- unmutated run of 155 s, and a suite past an hour is unchecked.
unmutatedLimit :: Seconds
unmutatedLimit = Seconds 3600
