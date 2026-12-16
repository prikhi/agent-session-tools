-- | The suite.
module Main (main) where

import Test.Tasty (defaultMain, testGroup)

import AgentSessionTools.ClockTest qualified
import AgentSessionTools.ExitTest qualified
import AgentSessionTools.FilesTest qualified
import AgentSessionTools.GitHub.EffectsTest qualified
import AgentSessionTools.GitHub.Http.PagingTest qualified
import AgentSessionTools.GitHub.Http.RetryTest qualified
import AgentSessionTools.GitHub.Http.StatusTest qualified
import AgentSessionTools.GitHub.Http.TransportTest qualified
import AgentSessionTools.GitHub.HttpTest qualified
import AgentSessionTools.GitHub.WireTest qualified
import AgentSessionTools.LogTest qualified
import AgentSessionTools.PrivateTest qualified
import AgentSessionTools.StateTest qualified
import AgentSessionTools.TokenTest qualified
import ModuleRulesTest qualified


-- | Run every test group.
main :: IO ()
main =
    defaultMain $
        testGroup
            "agent-session-tools"
            [ ModuleRulesTest.tests
            , AgentSessionTools.ExitTest.tests
            , AgentSessionTools.ClockTest.tests
            , AgentSessionTools.LogTest.tests
            , AgentSessionTools.FilesTest.tests
            , AgentSessionTools.StateTest.tests
            , AgentSessionTools.PrivateTest.tests
            , AgentSessionTools.TokenTest.tests
            , AgentSessionTools.GitHub.Http.TransportTest.tests
            , AgentSessionTools.GitHub.Http.RetryTest.tests
            , AgentSessionTools.GitHub.Http.StatusTest.tests
            , AgentSessionTools.GitHub.Http.PagingTest.tests
            , AgentSessionTools.GitHub.HttpTest.tests
            , AgentSessionTools.GitHub.WireTest.tests
            , AgentSessionTools.GitHub.EffectsTest.tests
            ]
