{- | The GitHub token and where it comes from. t'Token' has no 'Show', 'Eq'
or JSON instance and no accessor; its one use is 'authorization', the
request header the request path sends, which req redacts when a request
is shown. So the token cannot reach output, logs, argv or error text by
accident.

The token is the GitHub CLI's stored login for @github.com@, asked of
@gh auth token@ run as an argv, read once, in memory only. The handling
imitates gh's own: gh resolves a token from the environment before its
stored login (@ActiveToken@ in @internal/config/config.go@ at v2.74.2,
through go-gh's @TokenFromEnvOrConfig@), so gh runs here without the
token variables, and the token is the stored login's.
-}
module AgentSessionTools.Token
    ( Token
    , tokenFromBytes
    , authorization
    , readGhToken
    , ghProgram
    , ghHost
    , ghTokenVariables
    , TokenError (..)
    , describeTokenError
    ) where

import Control.Exception (IOException, try)
import Data.ByteString (ByteString)
import Data.Text (Text)
import GHC.IO.Exception (IOErrorType (NoSuchThing), IOException (..))
import Network.HTTP.Req (Option, headerRedacted)
import System.Environment (getEnvironment)
import System.Exit (ExitCode (..))
import System.Process.Typed (nullStream, proc, readProcessStdout, setEnv, setStderr, setStdin)

import Data.ByteString qualified as BS
import Data.ByteString.Lazy qualified as LBS
import Data.Text qualified as T


-- | A GitHub API token.
newtype Token = Token ByteString


-- | Wrap token bytes read elsewhere (tests, mostly).
tokenFromBytes :: ByteString -> Token
tokenFromBytes = Token


-- | The @Authorization@ header that carries the token, redacted from every
-- shown request: @Bearer@, the form GitHub documents for every token.
authorization :: Token -> Option scheme
authorization (Token t) = headerRedacted "Authorization" ("Bearer " <> t)


-- | The program asked for the token, found on the PATH.
ghProgram :: FilePath
ghProgram = "gh"


-- | The host the token is for; the tool speaks to github.com only.
ghHost :: Text
ghHost = "github.com"


-- | The variables gh would take a token from before its stored login
-- (go-gh's @TokenFromEnvOrConfig@); 'readGhToken' runs gh without them.
ghTokenVariables :: [String]
ghTokenVariables = ["GH_TOKEN", "GITHUB_TOKEN", "GH_ENTERPRISE_TOKEN", "GITHUB_ENTERPRISE_TOKEN"]


-- | Why no token was read.
data TokenError
    = -- | gh is not installed, or not on the PATH.
      GhNotInstalled
    | -- | gh could not be started for another reason: the system's short
      -- description.
      GhNotStarted Text
    | -- | gh printed no token: its exit code (zero when it printed
      -- nothing). Its stderr is not kept.
      GhNoToken Int
    deriving stock (Eq, Show)


-- | Ask gh (the program given, 'ghProgram' but for tests) for the stored
-- token: @gh auth token --hostname github.com@, with an argv and no shell,
-- no input and no prompt, and without the variables gh would prefer to
-- its stored login. The token comes back on stdout only.
readGhToken :: FilePath -> IO (Either TokenError Token)
readGhToken program = do
    environment <- getEnvironment
    let kept = [(k, v) | (k, v) <- environment, k `notElem` ghTokenVariables, k /= "GH_PROMPT_DISABLED"]
    result <-
        try
            . readProcessStdout
            . setStdin nullStream
            . setStderr nullStream
            . setEnv (("GH_PROMPT_DISABLED", "1") : kept)
            $ proc program ["auth", "token", "--hostname", T.unpack ghHost]
    pure $ case result of
        Left (e :: IOException) -> Left $ case e.ioe_type of
            NoSuchThing -> GhNotInstalled
            other -> GhNotStarted $ T.pack $ if null e.ioe_description then show other else e.ioe_description
        Right (ExitSuccess, out)
            | token <- BS.dropWhileEnd (`elem` [10, 13]) (LBS.toStrict out)
            , not (BS.null token) ->
                Right $ Token token
            | otherwise -> Left $ GhNoToken 0
        Right (ExitFailure n, _) -> Left $ GhNoToken n


-- | One line: why, and the next command; never the token.
describeTokenError :: TokenError -> Text
describeTokenError = \case
    GhNotInstalled -> "gh (the GitHub CLI) is not installed or not on the PATH; install it, then run " <> login
    GhNotStarted why -> "gh (the GitHub CLI) could not be started: " <> why
    GhNoToken code ->
        "gh has no token for " <> ghHost <> " (gh auth token exit " <> T.pack (show code) <> "); run " <> login
  where
    login = "gh auth login --hostname " <> ghHost
