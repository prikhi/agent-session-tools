{- | The GitHub token and where it comes from. t'Token' has no 'Show', 'Eq'
or JSON instance and no accessor; its one use is 'authorization', the
request header the request layer sends, which req redacts when a request
is shown. So the token cannot reach output, logs, argv or error text by
accident.

The token is the GitHub CLI's stored login for @github.com@, asked of
@gh auth token@ run as an argv through the 'Process' effect, read once,
in memory only. The handling imitates gh's own: gh resolves a token from
the environment before its stored login (@ActiveToken@ in
@internal/config/config.go@ at v2.74.2, through go-gh's
@TokenFromEnvOrConfig@), so gh runs here without the token variables, and
the token is the stored login's. Why no token was read ('TokenError': gh
not installed, gh not started, or gh printing no token) has its exit
function beside it.
-}
module AgentSessionTools.Token
    ( Token
    , tokenFromBytes
    , authorization
    , readGhToken
    , ghTokenArgv
    , ghTokenEnvironment
    , ghProgram
    , ghHost
    , ghTokenVariables
    , TokenError (..)
    , describeTokenError
    , tokenErrorExit
    ) where

import Data.ByteString (ByteString)
import Data.Text (Text)
import Effectful (Eff, (:>))
import Network.HTTP.Req (Option, headerRedacted)

import Data.ByteString qualified as BS

import AgentSessionTools.Exit (Exit (Unreachable))
import AgentSessionTools.GitHub.Types (NonZeroExit (unNonZeroExit))
import AgentSessionTools.Process
    ( Argv (..)
    , EnvironmentEdit (..)
    , Finished (..)
    , Process
    , ProcessFailure (..)
    , ProgramExit (..)
    , ProgramNotStartedData (..)
    , describeProcessFailure
    , runProgramIn
    )
import AgentSessionTools.Text (showText)


-- | A GitHub API token.
newtype Token = Token ByteString


-- | Wrap token bytes read elsewhere (tests, mostly).
tokenFromBytes :: ByteString -> Token
tokenFromBytes = Token


-- | The @Authorization@ header that carries the token, redacted from every
-- shown request: @Bearer@, the form GitHub documents for every token
-- ("Authenticating to the REST API": @Authorization: Bearer YOUR-TOKEN@).
authorization :: Token -> Option scheme
authorization (Token bytes) = headerRedacted "Authorization" ("Bearer " <> bytes)


-- | The program asked for the token, found on the PATH.
ghProgram :: FilePath
ghProgram = "gh"


-- | The host the token is for; the tool speaks to github.com only.
ghHost :: Text
ghHost = "github.com"


-- | The variables gh would take a token from before its stored login
-- (go-gh's @TokenFromEnvOrConfig@); 'readGhToken' runs gh without them.
ghTokenVariables :: [Text]
ghTokenVariables = ["GH_TOKEN", "GITHUB_TOKEN", "GH_ENTERPRISE_TOKEN", "GITHUB_ENTERPRISE_TOKEN"]


-- | @gh auth token --hostname github.com@, with the program given
-- ('ghProgram' but for tests).
ghTokenArgv :: FilePath -> Argv
ghTokenArgv program = Argv {program, arguments = ["auth", "token", "--hostname", ghHost]}


-- | The environment gh gets for the token read: the token variables
-- removed, and @GH_PROMPT_DISABLED=1@ so gh never prompts.
ghTokenEnvironment :: EnvironmentEdit
ghTokenEnvironment = EnvironmentEdit {removed = ghTokenVariables, set = [("GH_PROMPT_DISABLED", "1")]}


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
-- token: 'ghTokenArgv' with an argv and no shell, no input and no prompt,
-- and without the variables gh would prefer to its stored login. The
-- token comes back on stdout only.
readGhToken :: (Process :> es) => FilePath -> Eff es (Either TokenError Token)
readGhToken program =
    runProgramIn ghTokenEnvironment (ghTokenArgv program) >>= \case
        Left (ProgramNotFound _) -> pure $ Left GhNotInstalled
        Left (ProgramNotStarted failure) -> pure $ Left $ GhNotStarted failure.why
        -- A run to the end never yields the two detached-start failures;
        -- they are named here so the sum stays total.
        Left failure@(LogFileUnopened _) -> pure $ Left $ GhNotStarted $ describeProcessFailure failure
        Left failure@(ChildIdentityUnread _) -> pure $ Left $ GhNotStarted $ describeProcessFailure failure
        Right finished -> pure $ case finished.exit of
            ExitedZero
                | not (BS.null token) -> Right $ Token token
                | otherwise -> Left $ GhNoToken 0
            ExitedNonZero code -> Left $ GhNoToken code.unNonZeroExit
          where
            token = BS.dropWhileEnd (`elem` [10, 13]) finished.stdout


-- | One line: why, and the next command; never the token.
describeTokenError :: TokenError -> Text
describeTokenError = \case
    GhNotInstalled -> "gh (the GitHub CLI) is not installed or not on the PATH; install it, then run " <> login
    GhNotStarted why -> "gh (the GitHub CLI) could not be started: " <> why
    GhNoToken code -> "gh has no token for " <> ghHost <> " (gh auth token exit " <> showText code <> "); run " <> login
  where
    login = "gh auth login --hostname " <> ghHost


-- | A token the tool could not read is a read it could not make.
tokenErrorExit :: TokenError -> Exit
tokenErrorExit = \case
    GhNotInstalled -> Unreachable
    GhNotStarted _ -> Unreachable
    GhNoToken _ -> Unreachable
