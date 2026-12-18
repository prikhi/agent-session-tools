{- | A local HTTP server for the real request path to talk to: each test
gives a handler, and the server records every request it receives (with
its body), so a test can check headers, payloads and count calls without
timing or shared state. Spacing and retries run on the fake clock.
-}
module AgentSessionTools.Fixture
    ( Recorded (..)
    , Handler
    , withFixture
    , withRefusedPort
    , newCounter
    , testToken
    , testTokenText
    , testClient
    , testClientWith
    , loopbackBase
    , fixtureStart
    , jsonReply
    , fixtureFile
    , atData
    , queryOf
    ) where

import Control.Concurrent.STM (TVar, atomically, modifyTVar', newTVarIO, readTVarIO, stateTVar)
import Control.Exception (bracket)
import Control.Monad ((>=>))
import Data.Aeson (Value, withObject, (.:))
import Data.Aeson.Types (Parser)
import Data.ByteString (ByteString)
import Data.Text (Text)
import Data.Time (UTCTime (..), fromGregorian)
import Network.HTTP.Types (Header, Method, ResponseHeaders, Status, hContentType)
import Network.Wai
    ( Application
    , Response
    , pathInfo
    , rawQueryString
    , requestHeaders
    , requestMethod
    , responseLBS
    , strictRequestBody
    )
import Network.Wai.Handler.Warp (testWithApplication)

import Data.ByteString.Lazy qualified as LBS
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Network.HTTP.Types.URI qualified as Uri
import Network.Socket qualified as Socket

import AgentSessionTools.GitHub.Client (BaseUrl, Client, ClientSettings (..), newClient, parseBaseUrl, toolUserAgent)
import AgentSessionTools.Token (Token, tokenFromBytes)


-- | One request as the server saw it.
data Recorded = Recorded
    { method :: Method
    , path :: [Text]
    , query :: ByteString
    , headers :: [Header]
    , body :: LBS.ByteString
    }
    deriving stock (Show)


-- | Answer a request; the server records it first.
type Handler = Recorded -> IO Response


-- | Run a server with the handler; the action gets its port and a reader
-- for the requests so far, oldest first.
withFixture :: Handler -> (Int -> IO [Recorded] -> IO a) -> IO a
withFixture handler action = do
    seen <- newTVarIO []
    testWithApplication (pure $ app seen) $ \port ->
        action port (reverse <$> readTVarIO seen)
  where
    app :: TVar [Recorded] -> Application
    app seen request respond = do
        body <- strictRequestBody request
        let recorded =
                Recorded
                    { method = requestMethod request
                    , path = pathInfo request
                    , query = rawQueryString request
                    , headers = requestHeaders request
                    , body
                    }
        atomically $ modifyTVar' seen (recorded :)
        handler recorded >>= respond


-- | A counter for a handler: 1 on the first call, then 2, and so on.
newCounter :: IO (IO Int)
newCounter = do
    count <- newTVarIO (0 :: Int)
    pure $ atomically $ stateTVar count $ \k -> (k + 1, k + 1)


-- | The token the suite uses: distinct enough to find anywhere it leaks.
testTokenText :: Text
testTokenText = "s3cr3t-test-token-4f9a"


-- | 'testTokenText' as a token.
testToken :: Token
testToken = tokenFromBytes $ TE.encodeUtf8 testTokenText


-- | A client for a fixture's port with the suite's token.
testClient :: Int -> IO Client
testClient port = testClientWith port testToken


-- | A client for a fixture's port with the token given.
testClientWith :: Int -> Token -> IO Client
testClientWith port token =
    newClient ClientSettings {baseUrl = loopbackBase port, userAgent = toolUserAgent, token}


-- | The API root of a fixture on the loopback host.
loopbackBase :: Int -> BaseUrl
loopbackBase port =
    either (error . T.unpack) id $ parseBaseUrl $ "http://127.0.0.1:" <> T.pack (show port)


-- | When the fake clock starts in the request-path tests.
fixtureStart :: UTCTime
fixtureStart = UTCTime (fromGregorian 2026 1 1) 0


-- | A reply with a JSON content type.
jsonReply :: Status -> ResponseHeaders -> LBS.ByteString -> Response
jsonReply status headers =
    responseLBS status ((hContentType, "application/json;charset=utf-8") : headers)


-- | A file under @test/fixtures/@.
fixtureFile :: FilePath -> IO LBS.ByteString
fixtureFile name = LBS.readFile $ "test/fixtures/" <> name


-- | A decoder of a GraphQL reply's @data@, applied to the whole reply as
-- a fixture holds it.
atData :: (Value -> Parser a) -> Value -> Parser a
atData decode = withObject "reply" (.: "data") >=> decode


-- | A recorded request's query, decoded.
queryOf :: Recorded -> [(ByteString, Maybe ByteString)]
queryOf request = Uri.parseQuery request.query


-- | Run with a local TCP port that refuses every connection: a socket bound
-- to it that never listens holds it for the whole run, so no other test's
-- server can take the port meanwhile and accept the connection instead.
withRefusedPort :: (Int -> IO a) -> IO a
withRefusedPort act = bracket open Socket.close (Socket.socketPort >=> act . fromIntegral)
  where
    open = do
        sock <- Socket.socket Socket.AF_INET Socket.Stream Socket.defaultProtocol
        Socket.bind sock $ Socket.SockAddrInet 0 $ Socket.tupleToHostAddress (127, 0, 0, 1)
        pure sock
