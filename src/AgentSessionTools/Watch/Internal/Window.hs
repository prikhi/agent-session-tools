{- | What @watch@ reads with: each pull request's window start
('windowStart'), the start the report's @since@ names for the set
('reportSince'), and the start a poll leaves for the next call
('secondBefore'). A window start is the one value the flag @--since@,
the state file's @since@ and the report's @since@ all hold; "window" in
prose is the span it opens. Pure; the command in
"AgentSessionTools.Watch" calls them before its first poll and after
its last.
-}
module AgentSessionTools.Watch.Internal.Window
    ( windowStart
    , reportSince
    , secondBefore
    ) where

import Data.Maybe (fromMaybe)
import Data.Time (UTCTime (..), addUTCTime)


-- | A pull request's window start for a run, from the saved start (the
-- state file's @since@), the first-poll default and the flag @--since@,
-- in that order: the saved start, else the default; then @--since@ when
-- it is earlier, so the flag only widens the window, and a later
-- @--since@ leaves it as it is. From a saved start of 08:00, any
-- default and @--since 07:00@ the window starts at 07:00; from the same
-- saved start and @--since 09:00@, at 08:00; from nothing saved and no
-- @--since@, the default.
windowStart :: Maybe UTCTime -> UTCTime -> Maybe UTCTime -> UTCTime
windowStart saved firstWindowStart = maybe base (min base)
  where
    base = fromMaybe firstWindowStart saved


-- | The window's start the report's @since@ names for a set, from the
-- set's window starts, the flag @--since@ and the first-poll default, in
-- that order: the earliest of the starts; for an empty set, @--since@
-- when given, else the default. From the starts 08:00 and 07:30 it is
-- 07:30; from no start and @--since 07:00@, 07:00.
reportSince :: [UTCTime] -> Maybe UTCTime -> UTCTime -> UTCTime
reportSince starts since firstWindowStart = case starts of
    [] -> fromMaybe firstWindowStart since
    _ -> minimum starts


-- | The whole second before a time: the time floored to its second,
-- less one. The window start a poll saves and the first-poll default go
-- through it: GitHub dates an item at whole seconds and filters the
-- timeline strictly at @since:@ (an item dated in the @since:@ second is
-- left out), so a window starting at a poll's own clock read would
-- leave an item dated in that second, landing after the read, between
-- two windows for good; one whole second earlier reads the poll's second
-- again, and the reported marks and the seen baselines keep the overlap
-- from printing twice. From 09:00:00.5 it is 08:59:59; from 09:00:00,
-- 08:59:59.
secondBefore :: UTCTime -> UTCTime
secondBefore time = addUTCTime (-1) $ UTCTime time.utctDay $ fromIntegral (floor time.utctDayTime :: Integer)
