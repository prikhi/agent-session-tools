{- | Reading the token from gh, a script of the test's own, so the real gh
and its logins are never asked; the token read is seen only where the
request layer puts it, the Authorization header the fixture server
records. The scripts are written by 'setup' before any test runs, each
in a directory of its own.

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
    ( setup
    ) where

import Effectful (runEff, runPureEff)
import Network.HTTP.Types (status404)
import System.Directory (createDirectoryIfMissing, getPermissions, setOwnerExecutable, setPermissions)
import System.Environment (setEnv, unsetEnv)
import System.FilePath ((</>))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

import Data.Map.Strict qualified as Map
import Data.Text.IO qualified as T

import AgentSessionTools.Assert (assertContains, assertNotContains, assertRight)
import AgentSessionTools.Build (repository)
import AgentSessionTools.Fake (World (..), emptyWorld, exitedWith, runClockFake, runFake, runLogCollect, runProcessFake)
import AgentSessionTools.Fixture (Recorded (..), fixtureStart, jsonReply, testClientWith, withFixture)
import AgentSessionTools.GitHub.Effect.Pulls (getPull, runPullsGitHub)
import AgentSessionTools.GitHub.Types (PullNumber (..))
import AgentSessionTools.Process (runProcessIO)
import AgentSessionTools.Token
    ( Token
    , TokenError (..)
    , describeTokenError
    , ghTokenArgv
    , ghTokenVariables
    , readGhToken
    )


-- | The three fake gh scripts, written and closed under the directory
-- before the suite starts, and the checks that run them.
setup :: FilePath -> IO TestTree
setup scripts = do
    prints <- writeGh (scripts </> "prints") "printf 'gho_fake123\\n'"
    refuses <- writeGh (scripts </> "refuses") "echo 'no oauth token found' >&2; exit 1"
    silent <- writeGh (scripts </> "silent") "true"
    pure $ tests prints refuses silent


-- | The checks, given the scripts' paths.
tests :: FakeGh -> FakeGh -> FakeGh -> TestTree
tests prints refuses silent =
    testGroup
        "Token"
        [ testCase
            "gh: the token it prints, asked with an argv for github.com, prompts off, without the token variables; it reaches the API host as a Bearer header"
            $ do
                setEnv "GH_TOKEN" "env-token-gh-must-not-see"
                result <- readReal prints.gh
                unsetEnv "GH_TOKEN"
                token <- assertRight result
                recorded <- T.readFile prints.calls
                assertContains "argv: auth token --hostname github.com\n" recorded
                assertContains "prompt: 1\n" recorded
                assertContains "token: \n" recorded
                assertNotContains "env-token-gh-must-not-see" recorded
                withFixture (\_ -> pure $ jsonReply status404 [] "{}") $ \port seen -> do
                    client <- testClientWith port token
                    _ <-
                        runEff $
                            runLogCollect $
                                runClockFake fixtureStart $
                                    runPullsGitHub client $
                                        getPull repository (PullNumber 1)
                    seen >>= (@?= [Just "Bearer gho_fake123"]) . map (lookup "authorization" . (.headers))
        , testCase "gh: not logged in is an error naming gh auth login, with nothing of gh's own text" $ do
            failure <- tokenError =<< readReal refuses.gh
            failure @?= GhNoToken 1
            assertContains "gh auth login --hostname github.com" $ describeTokenError failure
            assertNotContains "no oauth token" $ describeTokenError failure
        , testCase "gh: an empty answer is no token" $ do
            failure <- tokenError =<< readReal silent.gh
            failure @?= GhNoToken 0
        , testCase "a missing gh says to install it" $ do
            failure <- tokenError =<< readReal "/nonexistent/gh"
            failure @?= GhNotInstalled
            assertContains "install" $ describeTokenError failure
        , testCase "on the fake machine: the scripted gh's token reaches the API host; its argv is the one the real gh gets" $ do
            let world = emptyWorld {programs = Map.fromList [(ghTokenArgv "gh", exitedWith 0 "gho_fake456\n" "")]}
                (result, _, _) = runPureEff $ runFake world $ runProcessFake $ readGhToken "gh"
            token <- assertRight result
            withFixture (\_ -> pure $ jsonReply status404 [] "{}") $ \port seen -> do
                client <- testClientWith port token
                _ <-
                    runEff $
                        runLogCollect $
                            runClockFake fixtureStart $
                                runPullsGitHub client $
                                    getPull repository (PullNumber 1)
                seen >>= (@?= [Just "Bearer gho_fake456"]) . map (lookup "authorization" . (.headers))
        , testCase "the variables gh reads a token from, which the tool strips, are the four go-gh names" $
            ghTokenVariables @?= ["GH_TOKEN", "GITHUB_TOKEN", "GH_ENTERPRISE_TOKEN", "GITHUB_ENTERPRISE_TOKEN"]
        ]
  where
    readReal gh = runEff $ runProcessIO $ readGhToken gh


-- | A gh of the test's own: the script, and the file it records its argv,
-- whether prompts are off and the token variables it sees into.
data FakeGh = FakeGh
    { gh :: FilePath
    -- ^ The script.
    , calls :: FilePath
    -- ^ What the script recorded on its last run.
    }


-- | Write a gh script with the body under its own directory, its handle
-- closed before this returns, and make it executable.
writeGh :: FilePath -> String -> IO FakeGh
writeGh directory body = do
    createDirectoryIfMissing True directory
    let gh = directory </> "gh"
        calls = directory </> "calls"
    -- writeFile closes the handle before it returns.
    writeFile gh $
        unlines
            [ "#!/bin/sh"
            , "{ echo \"argv: $*\"; echo \"prompt: $GH_PROMPT_DISABLED\"; echo \"token: $GH_TOKEN$GITHUB_TOKEN\"; } > " <> calls
            , body
            ]
    getPermissions gh >>= setPermissions gh . setOwnerExecutable True
    pure FakeGh {gh, calls}


-- | The error of a read that must not have found a token (a token has no
-- 'Show', so 'assertLeft' cannot show one).
tokenError :: Either TokenError Token -> IO TokenError
tokenError = either pure (const $ assertFailure "expected an error, got a token")
