-- | The log: each event renders as one ASCII line with the tool's prefix.
module AgentSessionTools.LogTest
    ( tests
    ) where

import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase)

import AgentSessionTools.Assert (assertContains, assertNotContains, assertPlainAscii)
import AgentSessionTools.GitHub.Failure (ApiFailure (..), TransportProblem (..))
import AgentSessionTools.GitHub.Types (PullNumber (..), Seconds (..), apiPath)
import AgentSessionTools.Log
    ( AfterFailedRead (..)
    , LogEvent (..)
    , RateLimitWaitData (..)
    , RetriedData (..)
    , WaitReadFailedData (..)
    , WaitedRead (..)
    , renderLogEvent
    )


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Log"
        [ testCase "each event renders as one ASCII line with the tool's prefix and names what it is about" $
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
                ,
                    ( WaitReadFailed
                        WaitReadFailedData
                            { reading = PullActivityRead $ PullNumber 7
                            , failure = ServerError 502
                            , afterwards = ReadAgainAtNextPoll
                            }
                    , "pull request 7's read failed (server error 502; retry later); the wait reads it again at its next poll"
                    )
                ,
                    ( WaitReadFailed
                        WaitReadFailedData
                            { reading = PullActivityRead $ PullNumber 8
                            , failure = ServerError 503
                            , afterwards = WaitEndedFirst
                            }
                    , "pull request 8's read failed (server error 503; retry later); the wait ended before reading it again"
                    )
                ,
                    ( WaitReadFailed
                        WaitReadFailedData
                            { reading = OpenPullsSearch
                            , failure = NoReply ConnectionRefused
                            , afterwards = ReadAgainAtNextPoll
                            }
                    , "the search for the open pull requests failed (the connection was refused"
                    )
                ]
        ]
