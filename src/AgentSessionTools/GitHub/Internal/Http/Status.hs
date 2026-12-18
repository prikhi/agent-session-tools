{- | A reply's status and headers sorted, before anything decodes the body:
ok ('Nothing'), else the 'ApiFailure' it is (not found, rate limited,
challenged, a server error, an unexpected status). A rate limit is read
first, since GitHub answers it with a 403 that would otherwise read as a
refusal of the token.
-}
module AgentSessionTools.GitHub.Internal.Http.Status
    ( Reply (..)
    , classify
    ) where

import Data.Time (UTCTime)
import Network.HTTP.Types (ResponseHeaders)

import Data.ByteString.Lazy qualified as LBS

import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Internal.Http.RateLimit (rateLimitOf)
import AgentSessionTools.GitHub.Types (ApiPath)


-- | A reply as received, before any decoding.
data Reply = Reply
    { status :: Int
    -- ^ The HTTP status code.
    , headers :: ResponseHeaders
    -- ^ Every header, as received.
    , body :: LBS.ByteString
    -- ^ The body, whole.
    }
    deriving stock (Show)


-- | The failure a reply received at the time stands for, if any, in this
-- order: rate limited (a 403 or 429 carrying @retry-after@ or a zero
-- remaining budget), ok (2xx), challenged (a 401, or a 403 with neither
-- header), not found, server error (5xx), and anything else is a status
-- the tool does not handle (a redirect, say: none is followed).
classify :: UTCTime -> ApiPath -> Reply -> Maybe ApiFailure
classify now path reply
    | Just wait <- rateLimitOf now code reply.headers = Just $ RateLimited wait
    | code >= 200 && code < 300 = Nothing
    | code == 401 || code == 403 = Just Challenged
    | code == 404 = Just $ NotFound path
    | code >= 500 && code < 600 = Just $ ServerError code
    | otherwise = Just $ UnexpectedStatus code
  where
    code = reply.status
