{- | How close a request may follow the last, purely: the two floors
('readSpacing', 'writeSpacing'), the one a request of each kind keeps
('requestSpacing'), and when a request may start given the previous
start ('nextStart'). Nothing here waits or reads the clock.
-}
module AgentSessionTools.GitHub.Internal.Http.Spacing
    ( readSpacing
    , writeSpacing
    , requestSpacing
    , nextStart
    ) where

import Data.Time (NominalDiffTime, UTCTime, addUTCTime)

import AgentSessionTools.GitHub.Internal.Http.Types (RequestKind (..))


-- | The least time between the starts of two requests: the design's
-- request rule, at least 300 ms between requests.
readSpacing :: NominalDiffTime
readSpacing = 0.3


-- | The least time between the previous request's start and a write's:
-- "wait at least one second between each request" that creates content
-- ("Best practices for using the REST API", on POST, PATCH, PUT and
-- DELETE requests). The GraphQL rate-limit page ("Rate limits and node
-- limits for the GraphQL API") asks no spacing of queries, so a query
-- keeps 'readSpacing'.
writeSpacing :: NominalDiffTime
writeSpacing = 1


-- | The spacing a request of the kind keeps from the previous one.
requestSpacing :: RequestKind -> NominalDiffTime
requestSpacing = \case
    Read -> readSpacing
    Write -> writeSpacing


-- | When a request may start: now, or the spacing after the previous
-- start if that is later. With a spacing of 0.3 s, now at 10:00:00.1
-- and the previous start at 10:00:00, the request starts at 10:00:00.3.
nextStart :: NominalDiffTime -> UTCTime -> Maybe UTCTime -> UTCTime
nextStart spacing at = maybe at (max at . addUTCTime spacing)
