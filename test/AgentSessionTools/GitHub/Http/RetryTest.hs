{- | The retry judges and the waits, tested directly: reads retry on
gateway errors and broken connections; writes never do.
-}
module AgentSessionTools.GitHub.Http.RetryTest
    ( tests
    ) where

import Control.Exception (toException)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

import Network.HTTP.Client qualified as Http
import Network.HTTP.Req qualified as Req

import AgentSessionTools.GitHub.Internal.Http.Retry (retryException, retryReply, retryWait, retryWaits)
import AgentSessionTools.GitHub.Internal.Http.Types (HttpMethod (..))


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Retry"
        [ testCase "a read is retried on 502, 503 and 504, and on no other status" $ do
            map (retryReply HttpGet) [502, 503, 504] @?= [True, True, True]
            map (retryReply HttpGet) [200, 400, 403, 404, 429, 500, 501] @?= replicate 7 False
        , testCase "a write is never retried on a status" $
            [retryReply m 503 | m <- [HttpPost, HttpPatch]] @?= [False, False]
        , testCase
            "a read is retried when the connection fails, times out or closes before an answer; a write is not; nothing else is"
            $ do
                request <- Http.parseRequest "http://127.0.0.1:1/x"
                let wrap = Req.VanillaHttpException . Http.HttpExceptionRequest request
                map (retryException HttpGet . wrap) [Http.ConnectionTimeout, Http.ResponseTimeout, Http.NoResponseDataReceived]
                    @?= [True, True, True]
                retryException HttpGet (wrap $ Http.ConnectionFailure $ toException $ userError "refused") @?= True
                retryException HttpPost (wrap Http.ConnectionTimeout) @?= False
                retryException HttpPatch (wrap $ Http.ConnectionFailure $ toException $ userError "refused") @?= False
                retryException HttpGet (wrap $ Http.TooManyRedirects []) @?= False
                retryException HttpGet (Req.VanillaHttpException $ Http.InvalidUrlException "x" "no scheme") @?= False
                retryException HttpGet (Req.JsonHttpException "not JSON") @?= False
        , testCase "the waits: half a second, then a second, then none" $ do
            retryWaits @?= [0.5, 1]
            map retryWait [0, 1, 2, 3] @?= [Just 0.5, Just 1, Nothing, Nothing]
        ]
