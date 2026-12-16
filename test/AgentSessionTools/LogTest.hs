-- | The log: each event renders as one ASCII line with the tool's prefix.
module AgentSessionTools.LogTest
    ( tests
    ) where

import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase)

import AgentSessionTools.Assert (assertContains, assertNotContains, assertPlainAscii)
import AgentSessionTools.GitHub.Types (Seconds (..), apiPath)
import AgentSessionTools.Log (LogEvent (..), renderLogEvent)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Log"
        [ testCase "each event renders as one ASCII line with the tool's prefix and the path or file it is about" $
            mapM_
                ( \(event, about) -> do
                    let line = renderLogEvent event
                    assertPlainAscii line
                    assertContains "agent-session-tools: " line
                    assertContains about line
                    assertNotContains "\n" line
                )
                [ (Retried (apiPath ["repos", "x"]) 1 0.5, "/repos/x")
                , (RateLimitWait (apiPath ["repos", "x"]) (Seconds 7), "7 s")
                , (StateWritten "/state/watch/12.json", "/state/watch/12.json")
                ]
        ]
