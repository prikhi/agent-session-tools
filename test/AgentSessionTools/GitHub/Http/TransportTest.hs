{- | The client boundary for failures below HTTP: http-client's and req's
exceptions, as the network library raises them, read into the closed
'TransportProblem', with no library text kept.
-}
module AgentSessionTools.GitHub.Http.TransportTest
    ( tests
    ) where

import Control.Exception (toException)
import GHC.IO.Exception (IOErrorType (..), IOException (..))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

import Network.HTTP.Client qualified as Http
import Network.HTTP.Req qualified as Req

import AgentSessionTools.Assert (assertContains, assertNotContains, assertPlainAscii)
import AgentSessionTools.GitHub.Failure (TransportProblem (..), describeTransportProblem)
import AgentSessionTools.GitHub.Internal.Http.Transport (transportOf, transportOfHttp)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Transport"
        [ testCase "a DNS failure, a refusal, no route, the two timeouts, a closed connection and a TLS failure are each named" $ do
            request <- Http.parseRequest "https://api.github.test/user"
            let failing = transportOfHttp . Http.HttpExceptionRequest request
                connect = failing . Http.ConnectionFailure . toException
            connect (ioError' NoSuchThing dnsLocation "Name or service not known") @?= NameNotResolved
            connect (ioError' NoSuchThing "Network.Socket.connect: <socket: 11>" "Connection refused") @?= ConnectionRefused
            connect (ioError' NoSuchThing "Network.Socket.connect: <socket: 11>" "Network is unreachable") @?= NoRoute
            connect (ioError' OtherError "Network.Socket.connect: <socket: 11>" "Something odd") @?= OtherTransport "Something odd"
            failing Http.ConnectionTimeout @?= ConnectTimedOut
            failing Http.ResponseTimeout @?= ResponseTimedOut
            failing Http.NoResponseDataReceived @?= ConnectionClosed
            failing Http.ConnectionClosed @?= ConnectionClosed
            failing Http.TlsNotSupported @?= TlsFailed
        , testCase
            "req's wrapper is read through; a reply that is not JSON and an invalid URL are other problems with no library text"
            $ do
                request <- Http.parseRequest "https://api.github.test/user"
                transportOf (Req.VanillaHttpException $ Http.HttpExceptionRequest request Http.ConnectionTimeout) @?= ConnectTimedOut
                transportOf (Req.JsonHttpException "boom") @?= OtherTransport "the reply was not JSON"
                transportOfHttp (Http.InvalidUrlException "x" "no scheme") @?= OtherTransport "an invalid URL"
        , testCase "each problem's line says why and what to do, in ASCII, and nothing of the library's" $ do
            mapM_
                ( \problem -> do
                    let line = describeTransportProblem problem
                    assertPlainAscii line
                    assertNotContains "getAddrInfo" line
                    assertNotContains "HttpException" line
                )
                [ NameNotResolved
                , ConnectionRefused
                , NoRoute
                , ConnectTimedOut
                , ResponseTimedOut
                , ConnectionClosed
                , TlsFailed
                , OtherTransport "x"
                ]
            assertContains "does not resolve" $ describeTransportProblem NameNotResolved
            assertContains "did not answer" $ describeTransportProblem ResponseTimedOut
            assertContains "nothing listens" $ describeTransportProblem ConnectionRefused
            assertContains "retry" $ describeTransportProblem NoRoute
        ]


-- | An IO error as the network library raises one: its type, where it
-- arose, and the system's description.
ioError' :: IOErrorType -> String -> String -> IOException
ioError' kind location description =
    IOError
        { ioe_handle = Nothing
        , ioe_type = kind
        , ioe_location = location
        , ioe_description = description
        , ioe_errno = Nothing
        , ioe_filename = Nothing
        }


-- | Where the resolver's failure arises (as network 3 words it).
dnsLocation :: String
dnsLocation =
    "Network.Socket.getAddrInfo (called with preferred socket type/protocol: AddrInfo {}, host name: Just \"api.github.test\", service name: Just \"443\")"
