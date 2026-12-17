-- | The log: each event renders as one ASCII line with the tool's prefix.
module AgentSessionTools.LogTest
    ( tests
    ) where

import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase)

import AgentSessionTools.Assert (assertContains, assertNotContains, assertPlainAscii)
import AgentSessionTools.GitHub.Types (Seconds (..), apiPath)
import AgentSessionTools.Log (LogEvent (..), RateLimitWaitData (..), RetriedData (..), renderLogEvent)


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
                [ (Retried RetriedData {path = apiPath ["repos", "x"], attempt = 1, wait = 0.5}, "/repos/x: retry 1 after 0.5s")
                , (RateLimitWait RateLimitWaitData {path = apiPath ["repos", "x"], wait = Seconds 7}, "7 s")
                , (StateWritten "/state/watch/12.json", "/state/watch/12.json")
                ]
        ]
