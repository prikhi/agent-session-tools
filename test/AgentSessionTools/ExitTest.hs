-- | The exit table: seven exits, one code each, through 'exitCode'.
module AgentSessionTools.ExitTest
    ( tests
    ) where

import System.Exit (ExitCode (..))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

import AgentSessionTools.Exit (Exit, exitCode)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Exit"
        [ testCase "the seven exits map onto 0 to 6 in declaration order, Done to success" $
            map exitCode [minBound .. maxBound :: Exit]
                @?= ExitSuccess : map ExitFailure [1 .. 6]
        ]
