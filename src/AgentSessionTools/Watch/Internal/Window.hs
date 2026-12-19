{- | What @watch@ reads with: each pull request's window start
('windowStart'), and the start the verdict names for the set
('reportSince'). Pure; the command in "AgentSessionTools.Watch" calls
them before its first poll and after its last.
-}
module AgentSessionTools.Watch.Internal.Window
    ( windowStart
    , reportSince
    ) where

import Data.Maybe (fromMaybe)
import Data.Time (UTCTime)


-- | A pull request's window start for a run: the saved last poll's
-- start, else the first-poll default given; then @--since@ when it is
-- earlier, so the flag only widens the window, and a later @--since@
-- leaves it as it is. From a saved start of 08:00 and @--since 07:00@
-- the window starts at 07:00; from the same saved start and @--since
-- 09:00@, at 08:00; from nothing saved and no @--since@, the default.
windowStart :: Maybe UTCTime -> Maybe UTCTime -> UTCTime -> UTCTime
windowStart since saved firstWindow = maybe base (min base) since
  where
    base = fromMaybe firstWindow saved


-- | The window's start the verdict names for a set: the earliest of the
-- set's window starts; for an empty set, @--since@ when given, else the
-- first-poll default given. From the starts 08:00 and 07:30 it is
-- 07:30; from no start and @--since 07:00@, 07:00.
reportSince :: Maybe UTCTime -> UTCTime -> [UTCTime] -> UTCTime
reportSince since firstWindow = \case
    [] -> fromMaybe firstWindow since
    starts -> minimum starts
