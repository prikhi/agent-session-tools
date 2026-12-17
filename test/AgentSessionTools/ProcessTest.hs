{- | The real Process interpreter: a program runs as an argv with its
stdin closed and returns a typed exit and both streams; a removed
variable is gone from its environment and a set one is there; a missing
program is its own failure; a detached child runs in its own session
with its output in the file, whose directory is made as needed, and its
identity reads back from @/proc@; a logged run appends the child's
output to the file, hands its identity to the callback while the
child's process-table line is still readable, and returns its exit.
-}
module AgentSessionTools.ProcessTest
    ( tests
    ) where

import Data.IORef (modifyIORef, newIORef, readIORef)
import Data.Maybe (fromMaybe)
import Effectful (liftIO, runEff)
import System.Directory (canonicalizePath)
import System.Environment (setEnv, unsetEnv)
import System.FilePath ((</>))
import System.IO.Temp (withSystemTempDirectory)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

import Data.Text qualified as T
import Data.Text.IO qualified as T

import AgentSessionTools.Assert (assertContains, assertPlainAscii, assertRight)
import AgentSessionTools.Files (FileProblem (..))
import AgentSessionTools.GitHub.Types (parseNonZeroExit)
import AgentSessionTools.Process
    ( Argv (..)
    , EnvironmentEdit (..)
    , Finished (..)
    , LogFileUnopenedData (..)
    , Logged (..)
    , LoggedRun (..)
    , Pid (..)
    , ProcessFailure (..)
    , ProcessIdentity (..)
    , ProgramExit (..)
    , ProgramNotStartedData (..)
    , StartTicks (..)
    , describeProcessFailure
    , parseProcessIdentity
    , procStatField
    , procStatPath
    , programExitCode
    , runLogged
    , runProcessIO
    , runProgram
    , runProgramIn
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
            programExitCode ExitedZero @?= 0
            programExitCode (ExitedNonZero $ nonZero 3) @?= 3
        , testCase "an argument reaches the program as one word, however it is spelled" $ do
            finished <- run $ Argv "sh" ["-c", "printf '<%s>' \"$1\"", "sh", "two words; $HOME *"]
            fmap (.stdout) finished @?= Right "<two words; $HOME *>"
        , testCase "a removed variable is gone from the program's environment; the others stay; a set one is there" $ do
            setEnv "AST_TEST_REMOVED" "gone"
            setEnv "AST_TEST_KEPT" "kept"
            removed <-
                runEff $
                    runProcessIO $
                        runProgramWithout ["AST_TEST_REMOVED"] $
                            Argv "sh" ["-c", "printf '%s|%s' \"$AST_TEST_REMOVED\" \"$AST_TEST_KEPT\""]
            set <-
                runEff $
                    runProcessIO $
                        runProgramIn EnvironmentEdit {removed = [], set = [("AST_TEST_KEPT", "replaced"), ("AST_TEST_NEW", "new")]} $
                            Argv "sh" ["-c", "printf '%s|%s' \"$AST_TEST_KEPT\" \"$AST_TEST_NEW\""]
            unsetEnv "AST_TEST_REMOVED"
            unsetEnv "AST_TEST_KEPT"
            fmap (.stdout) removed @?= Right "|kept"
            fmap (.stdout) set @?= Right "replaced|new"
        , testCase "a missing program is its own failure, and its line says to install it" $ do
            finished <- run $ Argv "/nonexistent/program" []
            finished @?= Left (ProgramNotFound "/nonexistent/program")
            mapM_
                (assertPlainAscii . describeProcessFailure)
                [ ProgramNotFound "p"
                , ProgramNotStarted ProgramNotStartedData {program = "p", why = "why"}
                , LogFileUnopened LogFileUnopenedData {path = "/log", problem = NoPermission}
                , ChildIdentityUnread "why"
                ]
            assertContains "install" $ describeProcessFailure $ ProgramNotFound "p"
        , testCase "a detached child is in its own session, and its identity is what /proc holds" $
            withSystemTempDirectory "detached" $ \directory -> do
                child <- assertRight =<< start (Argv "sleep" ["30"]) (directory </> "sleep.log")
                stat <- T.readFile $ procStatPath child.pid
                procStatField 6 stat @?= Just (T.pack $ show child.pid.unPid)
                startTicksField stat @?= Right child.startTicks
                _ <- run $ Argv "sh" ["-c", "kill " <> T.pack (show child.pid.unPid)]
                pure ()
        , testCase "a detached child's stdin is closed, its stdout and stderr land in the file, and the file's directory is made" $
            withSystemTempDirectory "detached" $ \directory -> do
                let logFile = directory </> "deep" </> "child.log"
                child <- assertRight =<< start (Argv "sh" ["-c", "cat; echo out; echo err >&2"]) logFile
                waited <- run $ untilGone child
                fmap (.exit) waited @?= Right ExitedZero
                T.readFile logFile >>= (@?= "out\nerr\n")
        , testCase "a log file that cannot be opened (a directory) is its own failure; the child is not started" $
            withSystemTempDirectory "detached" $ \directory -> do
                started <- start (Argv "sleep" ["30"]) directory
                case started of
                    Left (LogFileUnopened unopened) -> (unopened.path, unopened.problem) @?= (directory, WrongKind)
                    other -> assertFailure $ "expected the log file to be refused, got " <> show other
        , testCase "a logged run: the output lands in the file, the callback gets the identity /proc holds, the exit is typed" $
            withSystemTempDirectory "logged" $ \directory -> do
                let logFile = directory </> "child.log"
                logged <-
                    assertRight
                        =<< logRun
                            LoggedRun {argv = Argv "sh" ["-c", "cat; echo out; echo err >&2; exit 3"], directory, logFile}
                            (\child -> (child,) <$> liftIO (parseProcessIdentity <$> T.readFile (procStatPath child.pid)))
                logged.exit @?= ExitedNonZero (nonZero 3)
                snd logged.atStart @?= Right (fst logged.atStart)
                T.readFile logFile >>= (@?= "out\nerr\n")
        , testCase "a logged child that exits at once still has its process-table line read while the callback runs" $
            withSystemTempDirectory "logged" $ \directory -> do
                let logFile = directory </> "child.log"
                logged <-
                    assertRight
                        =<< logRun
                            LoggedRun {argv = Argv "sh" ["-c", "exit 0"], directory, logFile}
                            (\child -> (child,) <$> liftIO (parseProcessIdentity <$> T.readFile (procStatPath child.pid)))
                logged.exit @?= ExitedZero
                snd logged.atStart @?= Right (fst logged.atStart)
        , testCase "a logged child runs in the directory given, and its output is appended after what the file held" $
            withSystemTempDirectory "logged" $ \directory -> do
                let logFile = directory </> "child.log"
                T.writeFile logFile "before\n"
                logged <- assertRight =<< logRun LoggedRun {argv = Argv "sh" ["-c", "pwd -P"], directory, logFile} (const $ pure ())
                logged.exit @?= ExitedZero
                physical <- canonicalizePath directory
                T.readFile logFile >>= (@?= "before\n" <> T.pack physical <> "\n")
        , testCase "a logged run of a missing program is its own failure, and the callback never runs" $
            withSystemTempDirectory "logged" $ \directory -> do
                ran <- newIORef (0 :: Int)
                logged <-
                    logRun
                        LoggedRun {argv = Argv "/nonexistent/program" [], directory, logFile = directory </> "child.log"}
                        (const $ liftIO $ modifyIORef ran (+ 1))
                case logged of
                    Left (ProgramNotFound program) -> program @?= "/nonexistent/program"
                    other -> assertFailure $ "expected a missing program, got " <> show (fmap (.exit) other)
                readIORef ran >>= (@?= 0)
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
            parseProcessIdentity line @?= Right ProcessIdentity {pid = Pid 7, startTicks = StartTicks 12345}
            parseProcessIdentity "x (y) S\n" @?= Left "no pid in field 1 of: x (y) S"
            procStatPath (Pid 7) @?= "/proc/7/stat"
        ]
  where
    run = runEff . runProcessIO . runProgram
    start argv logFile = runEff $ runProcessIO $ startDetached argv logFile
    logRun logged onStarted = runEff $ runProcessIO $ runLogged logged onStarted
    nonZero = fromMaybe (error "nonzero") . parseNonZeroExit
    -- A bounded wait for the child to exit, in the shell, not a sleep in the suite.
    untilGone child =
        Argv
            "sh"
            [ "-c"
            , "for i in $(seq 1 200); do kill -0 "
                <> T.pack (show child.pid.unPid)
                <> " 2>/dev/null || exit 0; sleep 0.05; done; exit 1"
            ]
