{- | Reading the token from gh, a script of the test's own, so the real gh
and its logins are never asked; the token read is seen only where the
request path puts it, the Authorization header the fixture server
records.

The vetted reference the handling imitates: gh v2.74.2,
@internal/config/config.go@ (@ActiveToken@: the environment, then the
stored config, then the keyring) and @pkg/cmd/auth/token/token.go@
(@gh auth token@ prints the token and a newline; @--hostname@ picks the
host); go-gh v2.12.1, @pkg/auth/auth.go@ (@tokenForHost@: @GH_TOKEN@ then
@GITHUB_TOKEN@ for github.com, @GH_ENTERPRISE_TOKEN@ then
@GITHUB_ENTERPRISE_TOKEN@ elsewhere, before the config's @oauth_token@).
The tool runs gh without those variables, so the token is the stored
login's.
-}
module AgentSessionTools.TokenTest
    ( tests
    ) where

import Effectful (runEff)
import Network.HTTP.Types (status404)
import System.Directory (getPermissions, setOwnerExecutable, setPermissions)
import System.Environment (setEnv, unsetEnv)
import System.FilePath ((</>))
import System.IO.Temp (withSystemTempDirectory)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

import Data.Text.IO qualified as T

import AgentSessionTools.Assert (assertContains, assertNotContains, assertRight)
import AgentSessionTools.Build (repo)
import AgentSessionTools.Fake (runClockFake, runLogCollect)
import AgentSessionTools.Fixture (Recorded (..), fixtureStart, jsonReply, testClientWith, withFixture)
import AgentSessionTools.GitHub.Effect.Pulls (getPull, runPullsGitHub)
import AgentSessionTools.GitHub.Types (PullNumber (..))
import AgentSessionTools.Token (Token, TokenError (..), describeTokenError, ghTokenVariables, readGhToken)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Token"
        [ testCase
            "gh: the token it prints, asked with an argv for github.com, prompts off, without the token variables; it reaches the API host as a Bearer header"
            $ withGh "printf 'gho_fake123\\n'"
            $ \gh calls -> do
                setEnv "GH_TOKEN" "env-token-gh-must-not-see"
                result <- readGhToken gh
                unsetEnv "GH_TOKEN"
                token <- assertRight result
                recorded <- T.readFile calls
                assertContains "argv: auth token --hostname github.com\n" recorded
                assertContains "prompt: 1\n" recorded
                assertContains "token: \n" recorded
                assertNotContains "env-token-gh-must-not-see" recorded
                withFixture (\_ -> pure $ jsonReply status404 [] "{}") $ \port seen -> do
                    client <- testClientWith port token
                    _ <- runEff $ runLogCollect $ runClockFake fixtureStart $ runPullsGitHub client $ getPull repo (PullNumber 1)
                    seen >>= (@?= [Just "Bearer gho_fake123"]) . map (lookup "authorization" . (.headers))
        , testCase "gh: not logged in is an error naming gh auth login, with nothing of gh's own text" $
            withGh "echo 'no oauth token found' >&2; exit 1" $ \gh _ -> do
                err <- tokenError =<< readGhToken gh
                err @?= GhNoToken 1
                assertContains "gh auth login --hostname github.com" $ describeTokenError err
                assertNotContains "no oauth token" $ describeTokenError err
        , testCase "gh: an empty answer is no token" $
            withGh "true" $ \gh _ -> do
                err <- tokenError =<< readGhToken gh
                err @?= GhNoToken 0
        , testCase "a missing gh says to install it" $ do
            err <- tokenError =<< readGhToken "/nonexistent/gh"
            err @?= GhNotInstalled
            assertContains "install" $ describeTokenError err
        , testCase "the variables gh reads a token from, which the tool strips, are the four go-gh names" $
            ghTokenVariables @?= ["GH_TOKEN", "GITHUB_TOKEN", "GH_ENTERPRISE_TOKEN", "GITHUB_ENTERPRISE_TOKEN"]
        ]


-- | A gh of the test's own: it records its argv, whether prompts are off
-- and the token variables it sees in a file, then runs the body.
withGh :: String -> (FilePath -> FilePath -> IO a) -> IO a
withGh body action = withSystemTempDirectory "fake-gh" $ \dir -> do
    let gh = dir </> "gh"
        calls = dir </> "calls"
    writeFile gh $
        unlines
            [ "#!/bin/sh"
            , "{ echo \"argv: $*\"; echo \"prompt: $GH_PROMPT_DISABLED\"; echo \"token: $GH_TOKEN$GITHUB_TOKEN\"; } > " <> calls
            , body
            ]
    getPermissions gh >>= setPermissions gh . setOwnerExecutable True
    action gh calls


-- | The error of a read that must not have found a token (a token has no
-- 'Show', so 'assertLeft' cannot show one).
tokenError :: Either TokenError Token -> IO TokenError
tokenError = either pure (const $ assertFailure "expected an error, got a token")
