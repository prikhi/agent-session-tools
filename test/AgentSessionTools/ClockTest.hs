-- | The clock: the fake moves on by each wait and records them; the real one reads the wall clock.
module AgentSessionTools.ClockTest
    ( tests
    ) where

import Data.Time (UTCTime (..), addUTCTime, fromGregorian, getCurrentTime)
import Effectful (runEff, runPureEff)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertBool, testCase, (@?=))

import AgentSessionTools.Clock (now, runClockIO, wait)
import AgentSessionTools.Fake (runClockFake)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Clock"
        [ testCase "the fake clock starts where told, moves on by each wait, and returns the waits in order" $ do
            let start = UTCTime (fromGregorian 2026 1 1) 0
                program = do
                    atStart <- now
                    wait 2
                    afterTwo <- now
                    wait 0.5
                    afterHalf <- now
                    pure (atStart, afterTwo, afterHalf)
                (times, waits) = runPureEff $ runClockFake start program
            times @?= (start, addUTCTime 2 start, addUTCTime 2.5 start)
            waits @?= [2, 0.5]
        , testCase "the real clock reads the wall clock, between two wall-clock reads; a wait of zero makes no wait" $ do
            before <- getCurrentTime
            (at, ()) <- runEff $ runClockIO $ (,) <$> now <*> wait 0
            after <- getCurrentTime
            assertBool "now lies between two wall-clock reads" $ before <= at && at <= after
        ]
