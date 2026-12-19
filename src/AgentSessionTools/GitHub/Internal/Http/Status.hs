{- | A reply's status and headers sorted, before anything decodes the body:
ok ('Nothing'), else the 'ApiFailure' it is (not found, rate limited,
challenged, a server error, an unexpected status). A rate limit is read
first, since GitHub answers it with a 403 that would otherwise read as a
refusal of the token. 'classifyRedirect' is the same sort for the one
read that expects a 302 with a @Location@; 'classifyStorage' sorts the
storage host's reply to the download that redirect names.
-}
module AgentSessionTools.GitHub.Internal.Http.Status
    ( Reply (..)
    , classify
    , classifyRedirect
    , classifyStorage
    ) where

import Data.Maybe (isJust)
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


-- | The failure a reply stands for where a redirect is expected: a 302
-- carrying a @Location@ is ok ('Nothing'), since it is the redirect the
-- read asked for; every other reply, a 302 with no @Location@ included,
-- is sorted as 'classify' sorts it. From a 302 whose headers name a
-- location the answer is 'Nothing'; from a 302 with no @Location@,
-- 'UnexpectedStatus' 302.
classifyRedirect :: UTCTime -> ApiPath -> Reply -> Maybe ApiFailure
classifyRedirect now path reply
    | reply.status == 302 && isJust (lookup "location" reply.headers) = Nothing
    | otherwise = classify now path reply


-- | What the storage host's reply to a download holds, by its status
-- alone (the host is not the API, so no rate limit or token refusal is
-- read from it): a 404 is 'Nothing', since nothing is stored there; a
-- 2xx is the body; anything else is 'DownloadFailed' with the status,
-- an 'ApiFailure'. From a 200 with the body @hello@ it is
-- @Right (Just "hello")@; from a 404, @Right Nothing@; from a 403,
-- @Left (DownloadFailed 403)@.
classifyStorage :: Reply -> Either ApiFailure (Maybe LBS.ByteString)
classifyStorage reply
    | reply.status == 404 = Right Nothing
    | reply.status >= 200 && reply.status < 300 = Right $ Just reply.body
    | otherwise = Left $ DownloadFailed reply.status
