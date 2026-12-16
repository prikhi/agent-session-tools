-- | The suite.
module Main (main) where

import Test.Tasty (defaultMain, testGroup)

import AgentSessionTools.ExitTest qualified
import ModuleRulesTest qualified


-- | Run every test group.
main :: IO ()
main =
    defaultMain $
        testGroup
            "agent-session-tools"
            [ ModuleRulesTest.tests
            , AgentSessionTools.ExitTest.tests
            ]
