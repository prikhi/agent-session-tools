{- | Classifying replies: each status to its failure, a 401 or 403 keeping
its reply and its body's message, which reaches the failure's one line,
and carrying no words where the body has no message or a blank one; the
rate limit read before the status from the headers GitHub documents, and
when a read may wait a limit out.
-}
module AgentSessionTools.GitHub.Http.StatusTest
    ( tests
    ) where

import Data.Time (UTCTime)
import Data.Time.Clock.POSIX (posixSecondsToUTCTime)
import Hedgehog (forAll, property, (===))
import Network.HTTP.Types (ResponseHeaders, hContentType)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))
import Test.Tasty.Hedgehog (testProperty)

import Data.ByteString.Char8 qualified as BC
import Hedgehog.Gen qualified as Gen
import Hedgehog.Range qualified as Range

import AgentSessionTools.Assert (assertContains)
import AgentSessionTools.Build (codedError, rejectedWrite)
import AgentSessionTools.GitHub.Failure
    ( ApiFailure (..)
    , Challenge (..)
    , ChallengeReply (..)
    , RejectedCode (..)
    , RejectedError (..)
    , RejectedReason (..)
    , RejectedWrite (..)
    , describeApiFailure
    )
import AgentSessionTools.GitHub.Internal.Http.RateLimit
    ( fallbackWait
    , maxRateLimitRetries
    , maxRateLimitWait
    , rateLimitOf
    , rateLimitRetry
    , statedWait
    )
import AgentSessionTools.GitHub.Internal.Http.Status (Reply (..), classify, classifyRedirect, classifyStorage)
import AgentSessionTools.GitHub.Internal.Http.Types (RequestKind (..))
import AgentSessionTools.GitHub.Types (Seconds (..), apiPath)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Status"
        [ testCase
            "each status is sorted: ok, challenged (401, a plain 403), not found with the path, server error, the rest unexpected"
            $ do
                judge (Reply 200 json "{}") @?= Nothing
                judge (Reply 201 json "{}") @?= Nothing
                judge (Reply 401 json "{\"message\":\"Bad credentials\"}")
                    @?= Just (challenge Unauthorized "Bad credentials")
                judge (Reply 403 json "{\"message\":\"no\"}") @?= Just (challenge Forbidden "no")
                judge (Reply 404 json "{}") @?= Just (NotFound path)
                judge (Reply 500 json "{}") @?= Just (ServerError 500)
                judge (Reply 503 json "{}") @?= Just (ServerError 503)
                judge (Reply 302 [("location", "https://elsewhere.test/")] "") @?= Just (UnexpectedStatus 302)
                judge (Reply 422 json "{}") @?= Just (UnexpectedStatus 422)
        , testCase
            ( "a write's 409 or 422 is Rejected with the body's message; a read's stays unexpected;"
                <> " a write's 403 and 404 as a read's"
            )
            $ do
                let refused = "{\"message\":\"Validation Failed\",\"errors\":[{\"code\":\"custom\",\"message\":\"m\"}]}"
                    custom = (codedError CodeCustom) {message = Just "m"}
                classify Write clockNow path (Reply 422 json refused)
                    @?= Just (Rejected $ rejectedWrite path 422 "Validation Failed" [custom])
                classify Write clockNow path (Reply 409 json "{\"message\":\"Conflict\"}")
                    @?= Just (Rejected $ rejectedWrite path 409 "Conflict" [])
                classify Read clockNow path (Reply 409 json "{\"message\":\"Conflict\"}")
                    @?= Just (UnexpectedStatus 409)
                classify Write clockNow path (Reply 422 json "not json")
                    @?= Just (Rejected RejectedWrite {path, status = 422, reason = UnshapedBody "not json"})
                -- A code the page does not list is not GitHub's shape to the decoder: the body is kept as sent.
                let unlistedCode = "{\"message\":\"Validation Failed\",\"errors\":[{\"code\":\"exploded\"}]}"
                classify Write clockNow path (Reply 422 json unlistedCode)
                    @?= Just
                        ( Rejected
                            RejectedWrite
                                { path
                                , status = 422
                                , reason =
                                    UnshapedBody $
                                        "{\"message\":\"Validation Failed\"," <> "\"errors\":[{\"code\":\"exploded\"}]}"
                                }
                        )
                classify Write clockNow path (Reply 403 json "{}") @?= judge (Reply 403 json "{}")
                classify Write clockNow path (Reply 403 json "{\"message\":\"no\"}") @?= Just (challenge Forbidden "no")
                classify Write clockNow path (Reply 404 json "{}") @?= Just (NotFound path)
                classify Write clockNow path (Reply 201 json "{}") @?= Nothing
        , testCase
            "a rate limit is read before the status: retry-after, a spent budget's reset, a bare 429 as the fallback minute; a 403 with neither is challenged"
            $ do
                judge (Reply 403 [("retry-after", "30")] "{}") @?= Just (RateLimited (Seconds 30))
                judge (Reply 403 [("x-ratelimit-remaining", "0"), ("x-ratelimit-reset", "1796972496")] "{}")
                    @?= Just (RateLimited (Seconds 96))
                judge (Reply 429 [] "{}") @?= Just (RateLimited fallbackWait)
                judge (Reply 429 [("retry-after", "2")] "{}") @?= Just (RateLimited (Seconds 2))
                judge (Reply 403 [("x-ratelimit-remaining", "12")] "{\"message\":\"Must have admin rights\"}")
                    @?= Just (challenge Forbidden "Must have admin rights")
                judge (Reply 404 [("retry-after", "30")] "{}") @?= Just (NotFound path)
        , testCase "a 403's words, its body's message, reach the describer's line" $ do
            let refusal = judge (Reply 403 [("x-ratelimit-remaining", "12")] "{\"message\":\"Must have admin rights\"}")
            assertContains "Must have admin rights" $ maybe "no failure" describeApiFailure refusal
        , testCase
            ( "a 401 or 403 carries its reply and the body's message as sent; a body of {}, one not JSON, one"
                <> " not an object, or a message not a string, carries no words"
            )
            $ do
                judge (Reply 401 json "{\"message\":\"Bad credentials\"}")
                    @?= Just (Challenged Challenge {how = Unauthorized, said = Just "Bad credentials"})
                judge (Reply 403 json "{\"message\":\"  Spaced\\tand tabbed \"}")
                    @?= Just (challenge Forbidden "  Spaced\tand tabbed ")
                judge (Reply 403 json "{}") @?= Just (wordless Forbidden)
                judge (Reply 403 [] "<html>Forbidden</html>") @?= Just (wordless Forbidden)
                judge (Reply 401 json "[\"Bad credentials\"]") @?= Just (wordless Unauthorized)
                judge (Reply 403 json "{\"message\":7}") @?= Just (wordless Forbidden)
        , testCase "a 401 or 403 whose message is empty or white space alone carries no words" $ do
            judge (Reply 403 json "{\"message\":\"\"}") @?= Just (wordless Forbidden)
            judge (Reply 403 json "{\"message\":\"   \"}") @?= Just (wordless Forbidden)
            judge (Reply 401 json "{\"message\":\"\\t\"}") @?= Just (wordless Unauthorized)
        , testCase
            "the wait a reply states: retry-after first, else the reset at least a second away, else the fallback; no limit on a 200"
            $ do
                statedWait clockNow [("retry-after", "30"), ("x-ratelimit-reset", "1796972496")] @?= Seconds 30
                statedWait clockNow [("x-ratelimit-reset", "1796972496")] @?= Seconds 96
                statedWait clockNow [("x-ratelimit-reset", "0")] @?= Seconds 1
                statedWait clockNow [] @?= fallbackWait
                rateLimitOf clockNow 200 [("retry-after", "30")] @?= Nothing
        , testCase "a read may wait a limit out: short waits only, doubling, twice at most; a write never" $ do
            rateLimitRetry Read 0 (Seconds 30) @?= Just (Seconds 30)
            rateLimitRetry Read 1 (Seconds 30) @?= Just (Seconds 60)
            rateLimitRetry Read 2 (Seconds 30) @?= Nothing
            rateLimitRetry Read 0 (Seconds 121) @?= Nothing
            rateLimitRetry Read 1 (Seconds 61) @?= Nothing
            rateLimitRetry Read 0 (Seconds 0) @?= Just (Seconds 1)
            rateLimitRetry Write 0 (Seconds 1) @?= Nothing
            (maxRateLimitWait, maxRateLimitRetries) @?= (Seconds 120, 2)
            fallbackWait @?= Seconds 60
        , testCase "a redirect is let through with a Location and sorted as any read's without one" $ do
            classifyRedirect Read clockNow path (Reply 302 [("location", "https://storage.test/log")] "") @?= Nothing
            classifyRedirect Read clockNow path (Reply 302 [] "") @?= Just (UnexpectedStatus 302)
            classifyRedirect Read clockNow path (Reply 404 json "{}") @?= Just (NotFound path)
        , testCase
            ( "the storage's reply to a download: a 404 is nothing stored, a 2xx the body, the rest"
                <> " DownloadFailed"
            )
            $ do
                classifyStorage (Reply 404 [] "<Error><Code>BlobNotFound</Code></Error>") @?= Right Nothing
                classifyStorage (Reply 200 [] "hello") @?= Right (Just "hello")
                classifyStorage (Reply 206 [] "part") @?= Right (Just "part")
                classifyStorage (Reply 403 [] "") @?= Left (DownloadFailed 403)
                classifyStorage (Reply 500 [] "") @?= Left (DownloadFailed 500)
                -- A redirect from the storage host is not followed: the one redirect the read follows is the API's.
                classifyStorage (Reply 302 [("location", "https://storage.test/x")] "") @?= Left (DownloadFailed 302)
        , testProperty "a success is no failure" $ property $ do
            status <- forAll $ Gen.int $ Range.linear 200 299
            judge (Reply status json "[]") === Nothing
        , testProperty "a 403 or 429 with retry-after is rate limited for that long" $ property $ do
            status <- forAll $ Gen.element [403, 429]
            wait <- forAll $ Gen.int $ Range.linear 1 10000
            judge (Reply status [("retry-after", BC.pack $ show wait)] "{}") === Just (RateLimited (Seconds wait))
        ]
  where
    path = apiPath ["version"]
    judge = classify Read clockNow path
    -- Each makes a 'Challenged' failure for the kind of refusal given: with
    -- GitHub's words, and with none.
    challenge how saying = Challenged Challenge {how, said = Just saying}
    wordless how = Challenged Challenge {how, said = Nothing}


-- | When the replies are judged: 1796972400 seconds into the epoch.
clockNow :: UTCTime
clockNow = posixSecondsToUTCTime 1796972400


json :: ResponseHeaders
json = [(hContentType, "application/json;charset=utf-8")]
