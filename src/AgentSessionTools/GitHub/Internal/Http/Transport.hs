{- | The client boundary for failures below HTTP: the HTTP library's
exception, read into the closed 'TransportProblem'. Nothing of the
exception itself (the request it carries, the library's wording) goes
further.
-}
module AgentSessionTools.GitHub.Internal.Http.Transport
    ( transportOf
    , transportOfHttp
    ) where

import Control.Exception (SomeException (..), fromException)
import Data.List (isInfixOf)
import Data.Typeable (typeOf)
import GHC.IO.Exception (IOException (..))

import Data.Text qualified as T
import Network.HTTP.Client qualified as Http
import Network.HTTP.Req qualified as Req

import AgentSessionTools.GitHub.Failure (TransportProblem (..))


-- | req's exception.
transportOf :: Req.HttpException -> TransportProblem
transportOf = \case
    Req.VanillaHttpException e -> transportOfHttp e
    Req.JsonHttpException _ -> OtherTransport "the reply was not JSON"


-- | http-client's exception.
transportOfHttp :: Http.HttpException -> TransportProblem
transportOfHttp = \case
    Http.HttpExceptionRequest _ content -> problemOf content
    Http.InvalidUrlException _ _ -> OtherTransport "an invalid URL"


-- | The problem a request's failure stands for.
problemOf :: Http.HttpExceptionContent -> TransportProblem
problemOf = \case
    Http.ConnectionFailure inner -> connectionProblem inner
    Http.ConnectionTimeout -> ConnectTimedOut
    Http.ResponseTimeout -> OtherTransport "the host took the request but did not answer in time"
    Http.NoResponseDataReceived -> ConnectionClosed
    Http.ConnectionClosed -> ConnectionClosed
    Http.IncompleteHeaders -> ConnectionClosed
    Http.InternalException inner -> internalProblem inner
    Http.TooManyRedirects _ -> OtherTransport "too many redirects"
    Http.ProxyConnectException {} -> OtherTransport "the proxy refused the connection"
    Http.InvalidProxySettings _ -> OtherTransport "invalid proxy settings"
    Http.TlsNotSupported -> TlsFailed
    Http.InvalidStatusLine _ -> OtherTransport "an invalid HTTP status line"
    Http.InvalidHeader _ -> OtherTransport "an invalid HTTP header"
    Http.InvalidRequestHeader _ -> OtherTransport "an invalid request header"
    Http.ResponseBodyTooShort {} -> ConnectionClosed
    Http.InvalidChunkHeaders -> OtherTransport "invalid chunk headers"
    Http.HttpZlibException _ -> OtherTransport "a body that does not decompress"
    Http.InvalidDestinationHost _ -> OtherTransport "an invalid host name"
    Http.InvalidProxyEnvironmentVariable name _ -> OtherTransport $ "an invalid proxy variable " <> name
    Http.WrongRequestBodyStreamSize {} -> OtherTransport "the request body's size changed"
    Http.StatusCodeException {} -> OtherTransport "an unexpected status"
    Http.OverlongHeaders -> OtherTransport "overlong headers"
    Http.TooManyHeaderFields -> OtherTransport "too many header fields"


-- | What http-client wraps: an IO error, or the TLS library's (its type's
-- name says so).
internalProblem :: SomeException -> TransportProblem
internalProblem inner@(SomeException e) = case fromException inner of
    Just io -> ioProblem io
    Nothing
        | "TLS" `isInfixOf` typeName -> TlsFailed
        | otherwise -> OtherTransport $ T.pack typeName
  where
    typeName = show $ typeOf e


-- | A failed connect: a DNS failure, a refusal, no route, or another
-- system error (its short reason only).
connectionProblem :: SomeException -> TransportProblem
connectionProblem inner = maybe (OtherTransport "the connection failed") ioProblem $ fromException inner


-- | An IO error by where it arose (the resolver, a connect) and the
-- system's description (@Connection refused@, @Name or service not
-- known@).
ioProblem :: IOException -> TransportProblem
ioProblem e
    | "getAddrInfo" `isInfixOf` e.ioe_location = NameNotResolved
    | "refused" `T.isInfixOf` T.toLower reason = ConnectionRefused
    | any (`T.isInfixOf` T.toLower reason) ["unreachable", "no route"] = NoRoute
    | "timed out" `T.isInfixOf` T.toLower reason = ConnectTimedOut
    | otherwise = OtherTransport reason
  where
    reason = T.pack $ if null e.ioe_description then show e.ioe_type else e.ioe_description
