{- | Sorting a reply by its status and headers, and reading two kinds of body:
ok ('Nothing'), else the 'ApiFailure' it is (not found, rate limited,
challenged, a write rejected, a server error, an unexpected status). A
rate limit is read first, since GitHub answers it with a 403 that would
otherwise read as a refusal of the token. Two sorts read the body, for
what GitHub said: a 401's or 403's, for its @message@ ('challengeSaid'),
and a write's 409 or 422 ('rejectedWrite'); every other sort reads the
status and the headers alone.
'classifyRedirect' is the same sort for the one read that expects a 302
with a @Location@; 'classifyStorage' sorts the storage host's reply to
the download that redirect names.
-}
module AgentSessionTools.GitHub.Internal.Http.Status
    ( Reply (..)
    , classify
    , classifyRedirect
    , classifyStorage
    ) where

import Data.Aeson.Types (parseEither, parseMaybe)
import Data.Either (fromRight)
import Data.Maybe (isJust)
import Data.Text (Text)
import Data.Time (UTCTime)
import Network.HTTP.Types (ResponseHeaders)

import Data.Aeson qualified as Aeson
import Data.ByteString.Lazy qualified as LBS
import Data.Text qualified as T

import AgentSessionTools.GitHub.Failure
    ( ApiFailure (..)
    , Challenge (..)
    , ChallengeReply (..)
    , RejectedReason (..)
    , RejectedWrite (..)
    , saidOf
    )
import AgentSessionTools.GitHub.Internal.Http.RateLimit (rateLimitOf)
import AgentSessionTools.GitHub.Internal.Http.Types (RequestKind (..))
import AgentSessionTools.GitHub.Internal.Wire (decodeMessage, decodeRejectedWrite)
import AgentSessionTools.GitHub.Types (ApiPath)
import AgentSessionTools.Text (decodeLenient, plainText)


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


-- | The failure a reply to a request of the kind, received at the time,
-- stands for, if any, in this order: rate limited (a 403 or 429 carrying
-- @retry-after@ or a zero remaining budget), ok (2xx), challenged (a
-- 401, or a 403 with neither header, with GitHub's words where the body
-- has a @message@), not found, a write rejected (a 409 or 422 on a
-- request that writes, with what GitHub said; a read's is unexpected,
-- since a read has nothing to reject), server error (5xx), and anything
-- else is a status the tool does not handle (a redirect, say: none is
-- followed). The 422 is the page "Troubleshooting the REST API"'s; the
-- 409 is UNCHECKED: no page lists one on the three pull writes, and the
-- one instance is a client's classifier, kept so a conflict answers with
-- GitHub's message rather than a bare status.
classify :: RequestKind -> UTCTime -> ApiPath -> Reply -> Maybe ApiFailure
classify kind now path reply
    | Just wait <- rateLimitOf now code reply.headers = Just $ RateLimited wait
    | code >= 200 && code < 300 = Nothing
    | code == 401 = Just $ Challenged Challenge {how = Unauthorized, said = challengeSaid reply.body}
    | code == 403 = Just $ Challenged Challenge {how = Forbidden, said = challengeSaid reply.body}
    | code == 404 = Just $ NotFound path
    | kind == Write && code `elem` [409, 422] = Just $ Rejected $ rejectedWrite path code reply.body
    | code >= 500 && code < 600 = Just $ ServerError code
    | otherwise = Just $ UnexpectedStatus code
  where
    code = reply.status


-- | GitHub's words in a 401's or 403's body: its top-level @message@, as
-- 'decodeMessage' reads it, kept as sent. It is 'Nothing' for a body that
-- is not JSON, not an object, or has no @message@ string, since the
-- status alone is the fact and the words are the reply's courtesy; and
-- for a message empty or of white space alone, which names nothing
-- ('saidOf'). That a 401's body is such an object rests on a capture
-- (the fixture @challenged-401.json@); a 403's is UNCHECKED: no page
-- shows one, and the first live 403 on a rerun post records it. From
-- @{"message":"Bad credentials"}@ it is @Just "Bad credentials"@; from
-- @{}@, @{"message":" "}@ or @<html>@, 'Nothing'.
challengeSaid :: LBS.ByteString -> Maybe Text
challengeSaid body = Aeson.decode body >>= parseMaybe decodeMessage >>= saidOf


-- | What GitHub said of the write it rejected, from the reply's body:
-- the shape 'decodeRejectedWrite' reads ('GitHubSaid'); a body not of
-- that shape (not JSON, or JSON without a @message@) is 'UnshapedBody'
-- with its first 'rejectedBodyLength' characters, folded through
-- 'plainText' (every control but the tab shown as @?@). From a 422
-- whose body is @<html>@ the reason is @UnshapedBody "<html>"@.
rejectedWrite :: ApiPath -> Int -> LBS.ByteString -> RejectedWrite
rejectedWrite path status body =
    fromRight fallback $ Aeson.eitherDecode body >>= parseEither (decodeRejectedWrite path status)
  where
    fallback =
        RejectedWrite
            { path
            , status
            , reason = UnshapedBody $ plainText $ T.take rejectedBodyLength $ decodeLenient $ LBS.toStrict body
            }


-- | How much of a rejected write's body that is not of GitHub's shape
-- the reason keeps: 200 characters, a judgment (enough to show what
-- answered, not a whole page), as 'AgentSessionTools.Checks.Types.logTailLength'
-- is one.
rejectedBodyLength :: Int
rejectedBodyLength = 200


-- | The failure a reply stands for where a redirect is expected: a 302
-- carrying a @Location@ is ok ('Nothing'), since it is the redirect the
-- read asked for; every other reply, a 302 with no @Location@ included,
-- is sorted as 'classify' sorts it. From a 302 whose headers name a
-- location the answer is 'Nothing'; from a 302 with no @Location@,
-- 'UnexpectedStatus' 302.
classifyRedirect :: RequestKind -> UTCTime -> ApiPath -> Reply -> Maybe ApiFailure
classifyRedirect kind now path reply
    | reply.status == 302 && isJust (lookup "location" reply.headers) = Nothing
    | otherwise = classify kind now path reply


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
