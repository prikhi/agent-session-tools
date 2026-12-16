{- | GitHub's rate limits, as a reply states them, and when a read that hit
one is tried again. GitHub answers a spent limit with 403 or 429: with a
@retry-after@ header the wait is that many seconds; with
@x-ratelimit-remaining: 0@ nothing may be sent before @x-ratelimit-reset@
(UTC epoch seconds); else the wait is at least a minute ("Rate limits for
the REST API", "Exceeding the rate limit"). A read is retried twice at
most, each wait doubling the last, and only when the wait is short; a
write never is.
-}
module AgentSessionTools.GitHub.Internal.Http.RateLimit
    ( rateLimitOf
    , statedWait
    , rateLimitRetry
    , maxRateLimitWait
    , maxRateLimitRetries
    , fallbackWait
    ) where

import Data.Maybe (isJust)
import Data.Time (UTCTime, diffUTCTime)
import Data.Time.Clock.POSIX (posixSecondsToUTCTime)
import Network.HTTP.Types (HeaderName, ResponseHeaders)
import Text.Read (readMaybe)

import Data.ByteString.Char8 qualified as BC

import AgentSessionTools.GitHub.Internal.Http.Types (HttpMethod (..))
import AgentSessionTools.GitHub.Types (Seconds (..))


-- | The wait a reply received at the time asks for, if the reply is a
-- rate limit: a 429, or a 403 carrying @retry-after@ or a zero remaining
-- budget. A 403 with neither is GitHub's own refusal, not a limit.
rateLimitOf :: UTCTime -> Int -> ResponseHeaders -> Maybe Seconds
rateLimitOf now status headers
    | status == 429 = Just $ statedWait now headers
    | status == 403 && (hasRetryAfter || spent) = Just $ statedWait now headers
    | otherwise = Nothing
  where
    hasRetryAfter = isJust $ lookup "retry-after" headers
    spent = headerNumber "x-ratelimit-remaining" headers == Just 0


-- | The wait a rate-limited reply's headers state: @retry-after@ seconds;
-- else the time to @x-ratelimit-reset@, at least a second; else
-- 'fallbackWait'.
statedWait :: UTCTime -> ResponseHeaders -> Seconds
statedWait now headers =
    case (headerNumber "retry-after" headers, headerNumber "x-ratelimit-reset" headers) of
        (Just after, _) -> Seconds $ fromInteger $ max 1 after
        (Nothing, Just reset) -> Seconds $ max 1 $ ceiling $ diffUTCTime (posixSecondsToUTCTime $ fromInteger reset) now
        (Nothing, Nothing) -> fallbackWait


-- | A header's value as a number.
headerNumber :: HeaderName -> ResponseHeaders -> Maybe Integer
headerNumber name headers = lookup name headers >>= readMaybe . BC.unpack


-- | How long to wait before trying the request again, if at all: only a
-- read, at most 'maxRateLimitRetries' times, the wait the limit states
-- doubled for each retry already made, and never longer than
-- 'maxRateLimitWait'.
rateLimitRetry :: HttpMethod -> Int -> Seconds -> Maybe Seconds
rateLimitRetry method retried stated
    | method /= HttpGet = Nothing
    | retried >= maxRateLimitRetries = Nothing
    | wait > maxRateLimitWait = Nothing
    | otherwise = Just wait
  where
    wait = Seconds $ max 1 stated.unSeconds * 2 ^ retried


-- | The longest wait a retry makes: two minutes. A longer limit (the
-- hourly one, mostly) fails the request, naming the wait.
maxRateLimitWait :: Seconds
maxRateLimitWait = Seconds 120


-- | Retries after a rate limit, per request.
maxRateLimitRetries :: Int
maxRateLimitRetries = 2


-- | The wait when a rate-limited reply states none: the minute GitHub's
-- guidance asks for.
fallbackWait :: Seconds
fallbackWait = Seconds 60
