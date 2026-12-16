{- | The real Process interpreter: a program runs as an argv with its
stdin closed and answers with a typed exit and both streams; a withheld
variable is gone from its environment; a missing program is its own
failure; a detached child runs in its own session with its output in
the file, and its identity reads back from @/proc@.
-}
module AgentSessionTools.ProcessTest
    ( tests
    ) where

import Effectful (runEff)
import System.Environment (setEnv, unsetEnv)
import System.FilePath ((</>))
import System.IO.Temp (withSystemTempDirectory)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

import Data.Text qualified as T
import Data.Text.IO qualified as T

import AgentSessionTools.Assert (assertContains, assertPlainAscii, assertRight)
import AgentSessionTools.GitHub.Types (mkNonZeroExit)
import AgentSessionTools.Process
    ( Argv (..)
    , ChildIdentity (..)
    , Finished (..)
    , Pid (..)
    , ProcessFailure (..)
    , ProgramExit (..)
    , StartTicks (..)
    , describeProcessFailure
    , procStatField
    , runProcessIO
    , runProgram
    , runProgramWithout
    , startDetached
    , startTicksField
    )


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Process"
        [ testCase "a program runs as an argv with its stdin closed; its exit, stdout and stderr come back typed" $ do
            finished <- run $ Argv "sh" ["-c", "cat; echo out; echo err >&2; exit 3"]
            finished @?= Right Finished {exit = ExitedNonZero $ nonZero 3, stdout = "out\n", stderr = "err\n"}
            zero <- run $ Argv "sh" ["-c", "exit 0"]
            fmap (.exit) zero @?= Right ExitedZero
        , testCase "an argument reaches the program as one word, however it is spelled" $ do
            finished <- run $ Argv "sh" ["-c", "printf '<%s>' \"$1\"", "sh", "two words; $HOME *"]
            fmap (.stdout) finished @?= Right "<two words; $HOME *>"
        , testCase "a withheld variable is gone from the program's environment; the others stay" $ do
            setEnv "AST_TEST_WITHHELD" "gone"
            setEnv "AST_TEST_KEPT" "kept"
            finished <-
                runEff $
                    runProcessIO $
                        runProgramWithout ["AST_TEST_WITHHELD"] $
                            Argv "sh" ["-c", "printf '%s|%s' \"$AST_TEST_WITHHELD\" \"$AST_TEST_KEPT\""]
            unsetEnv "AST_TEST_WITHHELD"
            unsetEnv "AST_TEST_KEPT"
            fmap (.stdout) finished @?= Right "|kept"
        , testCase "a missing program is its own failure, and its line says to install it" $ do
            finished <- run $ Argv "/nonexistent/program" []
            finished @?= Left (ProgramMissing "/nonexistent/program")
            mapM_
                (assertPlainAscii . describeProcessFailure)
                [ProgramMissing "p", ProgramNotStarted "p" "why", ChildIdentityUnread "why"]
            assertContains "install" $ describeProcessFailure $ ProgramMissing "p"
        , testCase "a detached child is in its own session, and its identity is what /proc holds" $
            withSystemTempDirectory "detached" $ \dir -> do
                child <- assertRight =<< start (Argv "sleep" ["30"]) (dir </> "sleep.log")
                stat <- T.readFile $ "/proc/" <> show child.pid.unPid <> "/stat"
                procStatField 6 stat @?= Just (T.pack $ show child.pid.unPid)
                startTicksField stat @?= Right child.startTicks
                _ <- run $ Argv "sh" ["-c", "kill " <> T.pack (show child.pid.unPid)]
                pure ()
        , testCase "a detached child's stdin is closed, and its stdout and stderr land in the file" $
            withSystemTempDirectory "detached" $ \dir -> do
                let logFile = dir </> "child.log"
                child <- assertRight =<< start (Argv "sh" ["-c", "cat; echo out; echo err >&2"]) logFile
                -- A bounded wait for the child to exit, in the shell, not a sleep in the suite.
                waited <-
                    run $
                        Argv
                            "sh"
                            [ "-c"
                            , "for i in $(seq 1 200); do kill -0 "
                                <> T.pack (show child.pid.unPid)
                                <> " 2>/dev/null || exit 0; sleep 0.05; done; exit 1"
                            ]
                fmap (.exit) waited @?= Right ExitedZero
                T.readFile logFile >>= (@?= "out\nerr\n")
        , testCase "a log file that cannot be opened is its own failure; the child is not started" $
            withSystemTempDirectory "detached" $ \dir -> do
                started <- start (Argv "sleep" ["30"]) (dir </> "missing" </> "child.log")
                case started of
                    Left (LogFileUnopened path _) -> path @?= dir </> "missing" </> "child.log"
                    other -> fail $ "expected the log file to be refused, got " <> show other
        , testCase "the stat fields count as proc_pid_stat(5) counts them, the command name's spaces included" $ do
            let line = "7 (my cmd) S 1 7 7 0 -1 4194560 0 0 0 0 0 0 0 0 20 0 1 0 12345 1000 0\n"
            procStatField 1 line @?= Just "7"
            procStatField 2 line @?= Just "my cmd"
            procStatField 3 line @?= Just "S"
            procStatField 6 line @?= Just "7"
            procStatField 22 line @?= Just "12345"
            procStatField 40 line @?= Nothing
            startTicksField line @?= Right (StartTicks 12345)
            startTicksField "7 (x) S 1\n" @?= Left "no start ticks in field 22 of: 7 (x) S 1"
        ]
  where
    run = runEff . runProcessIO . runProgram
    start argv logFile = runEff $ runProcessIO $ startDetached argv logFile
    nonZero = either (error . T.unpack) id . mkNonZeroExit
