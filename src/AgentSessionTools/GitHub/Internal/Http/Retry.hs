{- | Which failed requests are tried again, and how long the request
layer waits first. Only reads are: a write that timed out may still have
happened, and sending it again could open a pull request twice.
-}
module AgentSessionTools.GitHub.Internal.Http.Retry
    ( retryReply
    , retryException
    , retryWait
    , retryWaits
    ) where

import Data.Time (NominalDiffTime)

import Network.HTTP.Client qualified as Http
import Network.HTTP.Req qualified as Req

import AgentSessionTools.GitHub.Internal.Http.Types (RequestKind (..))


-- | Retry a reply, by its status: a read that got a gateway error (502,
-- 503, 504).
retryReply :: RequestKind -> Int -> Bool
retryReply kind status = kind == Read && status `elem` [502, 503, 504]


-- | Retry an exception: a read whose connection failed, timed out or
-- closed without an answer.
retryException :: RequestKind -> Req.HttpException -> Bool
retryException kind failure = kind == Read && transient failure
  where
    transient = \case
        Req.VanillaHttpException (Http.HttpExceptionRequest _ content) -> case content of
            Http.ConnectionTimeout -> True
            Http.ResponseTimeout -> True
            Http.ConnectionFailure _ -> True
            Http.NoResponseDataReceived -> True
            _ -> False
        Req.VanillaHttpException (Http.InvalidUrlException _ _) -> False
        Req.JsonHttpException _ -> False


-- | The wait before the next retry, after this many retries already made;
-- 'Nothing' once 'retryWaits' are spent.
retryWait :: Int -> Maybe NominalDiffTime
retryWait retried = case drop retried retryWaits of
    next : _ -> Just next
    [] -> Nothing


-- | Two retries, half a second then a second later: longer than the
-- spacing between requests, and few, so a failing host gets few calls.
retryWaits :: [NominalDiffTime]
retryWaits = [0.5, 1]
