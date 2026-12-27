{- | The real Process interpreter: a program runs as an argv with its
stdin closed and returns a typed exit and both streams; a removed
variable is gone from its environment and a set one is there; a missing
program is its own failure; a detached child runs in its own session
with its output in the file, whose directory is made as needed, and its
identity reads back from @/proc@; a logged run appends the child's
output to the file, hands its identity to the callback while the
child's process-table line is still readable, and returns its exit; a
child killed by a signal exits as the shell shows it, 128 plus the
signal; a bounded run answers how a short program exited with its
output in the file, ends a program that outlives its limit with the
grandchild it started, neither left behind (each wait read for its
exit, since the shell's wait exits 1 when the pid outlives it), sends
KILL as soon as the leader has ended on TERM to a member that ignores
it, ends a leader that ignores TERM at the grace's end, within the
limit, the grace and a margin, ends the child and its grandchild when
its own wait is interrupted by any exception before it reaches the
caller, and, stopped by TERM, INT or HUP raised in the test suite's
own process, throws 'SignalStop' with the signal to its caller with the
group gone and the old handler back, a stop during the limit's grace
caught, KILL sent to the group, a member running in the grace among it,
and the stop rethrown at once, near the limit. Beside them,
the two bound-checked number parsers of
"AgentSessionTools.GitHub.Types": 'parseNonZeroExit', which types a
child's exit here, and 'parsePullNumber'.

Coverage gaps, each a path of the real interpreter no test reaches:
the bug trap on an exit code @waitForProcess@ never yields (an
@ExitFailure 0@, or one outside 1 to 255 once a signal is mapped): the
library's own contract keeps it out, and no child can produce it; the
logged run's branch where the child started but its process-table line
could not be read (the line is read before the child is reaped, so a
real child always has one); the logged run's branch where the started
child has no pid (@getPid@ answers @Nothing@ only for a handle whose
process was already reaped, which never holds right after
@createProcess@); and the bounded run's group end with no pid, the
same (@getPid@ is asked before the child is reaped).
-}
module AgentSessionTools.ProcessTest
    ( tests
    ) where

import Control.Concurrent (forkIO, throwTo)
import Control.Concurrent.MVar (newEmptyMVar, putMVar, takeMVar, tryTakeMVar)
import Control.Exception (ErrorCall (..), try)
import Data.Foldable (for_)
import Data.IORef (modifyIORef, newIORef, readIORef)
import Data.Maybe (fromMaybe)
import Data.Time (diffUTCTime, getCurrentTime)
import Effectful (liftIO, runEff)
import System.Directory (canonicalizePath)
import System.Environment (setEnv, unsetEnv)
import System.Exit (ExitCode (..))
import System.FilePath ((</>))
import System.IO.Temp (withSystemTempDirectory)
import System.Posix.Signals (Handler (Catch), installHandler, raiseSignal, sigHUP, sigINT, sigTERM)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, assertFailure, testCase, (@?=))

import Data.Text qualified as T
import Data.Text.IO qualified as T

import AgentSessionTools.Assert (assertContains, assertPlainAscii, assertRight)
import AgentSessionTools.Files (FileProblem (..))
import AgentSessionTools.GitHub.Types
    ( NonZeroExit (unNonZeroExit)
    , PullNumber (unPullNumber)
    , Seconds (..)
    , parseNonZeroExit
    , parsePullNumber
    )
import AgentSessionTools.Process
    ( Argv (..)
    , BoundedOutcome (..)
    , BoundedRun (..)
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
    , SignalStop (..)
    , StartTicks (..)
    , describeProcessFailure
    , programExitCode
    , runBounded
    , runLogged
    , runProcessIO
    , runProgram
    , runProgramIn
    , runProgramWithout
    , shellExitCode
    , startDetached
    )
import AgentSessionTools.Process.Identity (parseProcessIdentity, procStatField, procStatPath, startTicksField)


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
        , testCase "a nonzero exit is 1 to 255: zero, 256 and a negative number are refused" $ do
            fmap (.unNonZeroExit) (parseNonZeroExit 1) @?= Just 1
            fmap (.unNonZeroExit) (parseNonZeroExit 255) @?= Just 255
            mapM_ (\code -> assertEqual (show code) Nothing $ parseNonZeroExit code) [0, 256, -9]
        , testCase "a pull number is 1 or more up to Int's largest: zero and a negative are refused" $ do
            fmap (.unPullNumber) (parsePullNumber 1) @?= Just 1
            fmap (.unPullNumber) (parsePullNumber maxBound) @?= Just maxBound
            mapM_ (\number -> assertEqual (show number) Nothing $ parsePullNumber number) [0, -1]
        , testCase "the shell's exit code from the library's: 0 to 255 as they are, a negated signal as 128 plus it" $
            mapM_
                (\(code, shown) -> assertEqual (show code) shown $ shellExitCode code)
                [ (ExitSuccess, 0)
                , (ExitFailure 1, 1)
                , (ExitFailure 255, 255)
                , (ExitFailure (-9), 137)
                , (ExitFailure (-15), 143)
                ]
        , testCase "a child killed by a signal exits as the shell shows it: kill -9 is 137, typed and as a code" $
            withSystemTempDirectory "logged" $ \directory -> do
                let logFile = directory </> "child.log"
                    argv = Argv "sh" ["-c", "kill -9 $$"]
                logged <- assertRight =<< logRun LoggedRun {argv, directory, logFile} (const $ pure ())
                logged.exit @?= ExitedNonZero (nonZero 137)
                programExitCode logged.exit @?= 137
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
            let edit = EnvironmentEdit {removed = [], set = [("AST_TEST_KEPT", "replaced"), ("AST_TEST_NEW", "new")]}
            set <-
                runEff $
                    runProcessIO $
                        runProgramIn edit $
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
        , testCase "a detached child's stdin is closed, its output lands in the file, whose directory is made" $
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
        , testCase "a logged run: the output lands in the file, the callback gets the identity /proc holds, the exit" $
            withSystemTempDirectory "logged" $ \directory -> do
                let logFile = directory </> "child.log"
                    argv = Argv "sh" ["-c", "cat; echo out; echo err >&2; exit 3"]
                logged <- assertRight =<< logRun LoggedRun {argv, directory, logFile} ownLineOf
                logged.exit @?= ExitedNonZero (nonZero 3)
                snd logged.atStart @?= Right (fst logged.atStart)
                T.readFile logFile >>= (@?= "out\nerr\n")
        , testCase "a logged child that exits at once still has its process-table line read while the callback runs" $
            withSystemTempDirectory "logged" $ \directory -> do
                let logFile = directory </> "child.log"
                    argv = Argv "sh" ["-c", "exit 0"]
                logged <- assertRight =<< logRun LoggedRun {argv, directory, logFile} ownLineOf
                logged.exit @?= ExitedZero
                snd logged.atStart @?= Right (fst logged.atStart)
        , testCase "a logged child runs in the directory given, and its output is appended after what the file held" $
            withSystemTempDirectory "logged" $ \directory -> do
                let logFile = directory </> "child.log"
                T.writeFile logFile "before\n"
                let argv = Argv "sh" ["-c", "pwd -P"]
                logged <- assertRight =<< logRun LoggedRun {argv, directory, logFile} (const $ pure ())
                logged.exit @?= ExitedZero
                physical <- canonicalizePath directory
                T.readFile logFile >>= (@?= "before\n" <> T.pack physical <> "\n")
        , testCase "a logged run of a missing program is its own failure, and the callback never runs" $
            withSystemTempDirectory "logged" $ \directory -> do
                ran <- newIORef (0 :: Int)
                let logFile = directory </> "child.log"
                logged <-
                    logRun
                        LoggedRun {argv = Argv "/nonexistent/program" [], directory, logFile}
                        (const $ liftIO $ modifyIORef ran (+ 1))
                case logged of
                    Left (ProgramNotFound program) -> program @?= "/nonexistent/program"
                    other -> assertFailure $ "expected a missing program, got " <> show (fmap (.exit) other)
                readIORef ran >>= (@?= 0)
        , testCase
            ( "a bounded run of a short program: its exit typed, its output appended to the log, the run in the"
                <> " directory given"
            )
            $ withSystemTempDirectory "bounded"
            $ \directory -> do
                let logFile = directory </> "run.log"
                T.writeFile logFile "before\n"
                let argv = Argv "sh" ["-c", "cat; pwd -P; echo err >&2; exit 3"]
                ended <- assertRight =<< bounded BoundedRun {argv, directory, logFile, limit = Seconds 30}
                ended @?= ExitedWithin (ExitedNonZero $ nonZero 3)
                physical <- canonicalizePath directory
                T.readFile logFile >>= (@?= "before\n" <> T.pack physical <> "\nerr\n")
        , testCase "a bounded run past its limit is killed with the grandchild it started, neither left behind" $
            withSystemTempDirectory "bounded" $ \directory -> do
                let logFile = directory </> "run.log"
                    -- The child prints its own pid and its grandchild's, then waits on the grandchild.
                    argv = Argv "sh" ["-c", "sleep 30 & echo $$; echo $!; wait"]
                ended <- assertRight =<< bounded BoundedRun {argv, directory, logFile, limit = Seconds 1}
                ended @?= Killed
                pids <- T.lines <$> T.readFile logFile
                length pids @?= 2
                -- Each wait read for its exit: the shell's wait exits 1 when the pid outlives it.
                mapM_ (\pid -> run (untilGonePid pid) >>= (@?= Right ExitedZero) . fmap (.exit)) pids
        , testCase
            ( "a bounded run whose leader ends on TERM while a member ignores it: KILL reaches the member as soon"
                <> " as the leader has ended, and neither is left"
            )
            $ withSystemTempDirectory "bounded"
            $ \directory -> do
                let logFile = directory </> "run.log"
                    -- The leader (sh) ends on TERM at the limit; the grace is the leader's, so with the leader
                    -- gone the member, a subshell that ignores TERM with the sleep inheriting the disposition,
                    -- is sent KILL at once, inside the grace: the run ends near the limit, which the bound
                    -- below pins (a grace waited whole would end it near the limit plus the grace; no KILL to
                    -- the group would end it only with the sleep, at 30 s).
                    argv = Argv "sh" ["-c", "(trap '' TERM; sleep 30) & echo $$; echo $!; wait"]
                before <- getCurrentTime
                ended <- assertRight =<< bounded BoundedRun {argv, directory, logFile, limit = Seconds 1}
                after <- getCurrentTime
                ended @?= Killed
                assertEqual "the run ended near the limit, under the grace, not with the sleep" True $
                    diffUTCTime after before < 4
                pids <- T.lines <$> T.readFile logFile
                length pids @?= 2
                mapM_ (\pid -> run (untilGonePid pid) >>= (@?= Right ExitedZero) . fmap (.exit)) pids
        , testCase
            ( "a bounded run whose leader ignores TERM is killed at the grace's end: the run ends within the limit,"
                <> " the grace and a margin, the group gone"
            )
            $ withSystemTempDirectory "bounded"
            $ \directory -> do
                let logFile = directory </> "run.log"
                    -- The leader ignores TERM, so the limit's TERM leaves it running; KILL at the grace's end
                    -- (Process's killGrace, 5 s) is what ends it: about six seconds of wall time, which the
                    -- bound below pins (a grace timer that could not be interrupted would run to the sleep's
                    -- end, at 30 s).
                    argv = Argv "sh" ["-c", "trap '' TERM; echo $$; sleep 30"]
                before <- getCurrentTime
                ended <- assertRight =<< bounded BoundedRun {argv, directory, logFile, limit = Seconds 1}
                after <- getCurrentTime
                ended @?= Killed
                assertEqual
                    "the run ended at the grace's end, not with the sleep: within the limit, the grace and a margin"
                    True
                    (diffUTCTime after before < withinGrace)
                pids <- T.lines <$> T.readFile logFile
                length pids @?= 1
                mapM_ (\pid -> run (untilGonePid pid) >>= (@?= Right ExitedZero) . fmap (.exit)) pids
        , testCase
            ( "a bounded run stopped by TERM, INT or HUP raised in this process throws SignalStop with the signal,"
                <> " ends the child and its grandchild, and puts the old handler back"
            )
            $ withSystemTempDirectory "bounded"
            $ \directory -> for_ [sigTERM, sigINT, sigHUP] $ \signal -> do
                let logFile = directory </> ("run-" <> show signal <> ".log")
                    argv = Argv "sh" ["-c", "sleep 30 & echo $$; echo $!; wait"]
                -- The suite's own handler for the signal, so a raise after the run reaches it, never the
                -- default disposition, which would end the suite.
                handled <- newEmptyMVar
                before <- installHandler signal (Catch $ putMVar handled ()) Nothing
                done <- newEmptyMVar
                _ <- forkIO $ do
                    outcome <- try @SignalStop $ bounded BoundedRun {argv, directory, logFile, limit = Seconds 10}
                    putMVar done outcome
                -- The child has started once its log holds both pids.
                started <- run $ untilTwoLines logFile
                fmap (.exit) started @?= Right ExitedZero
                raiseSignal signal
                outcome <- takeMVar done
                assertEqual ("the stop by " <> show signal) (Left $ SignalStop signal) outcome
                pids <- T.lines <$> T.readFile logFile
                length pids @?= 2
                mapM_ (\pid -> run (untilGonePid pid) >>= (@?= Right ExitedZero) . fmap (.exit)) pids
                -- The old handler is back: a second raise reaches the suite's own handler (a handler runs in
                -- a thread of its own), waited for under a bound.
                raiseSignal signal
                reached <- untilHandled handled
                assertEqual ("the suite's own handler for " <> show signal <> " is back") True reached
                _ <- installHandler signal before Nothing
                pure ()
        , testCase
            ( "a bounded run stopped by TERM during the limit's grace sends KILL to the group first, a member"
                <> " running in the grace among it: the outcome is the stop, at once, near the limit and under the"
                <> " grace's end"
            )
            $ withSystemTempDirectory "bounded"
            $ \directory -> do
                let logFile = directory </> "run.log"
                    -- The leader traps TERM to write a line, so the log says when the limit's TERM has reached
                    -- the group (POSIX.1-2017, XCU 2.11, Signals and Error Handling: a trapped signal received
                    -- while the shell waits in `wait` returns the wait and runs the trap); the leader then
                    -- starts a second sleep, its pid logged, and waits on it, so the group is in the grace with
                    -- a member running when the stop is raised: the stop is caught, KILL goes to the group, the
                    -- member among it, and the outcome is still the stop, at once: near the limit, not at the
                    -- grace's end.
                    script = "trap 'echo termed' TERM; echo $$; sleep 30 & echo $!; wait; sleep 30 & echo $!; wait"
                    argv = Argv "sh" ["-c", script]
                handled <- newEmptyMVar
                before <- installHandler sigTERM (Catch $ putMVar handled ()) Nothing
                done <- newEmptyMVar
                begun <- getCurrentTime
                _ <- forkIO $ do
                    outcome <- try @SignalStop $ bounded BoundedRun {argv, directory, logFile, limit = Seconds 1}
                    putMVar done outcome
                -- The limit's TERM has reached the group and the second sleep has started once the log holds the
                -- leader's fourth line, the second sleep's pid.
                termed <- run $ untilLines 4 logFile
                fmap (.exit) termed @?= Right ExitedZero
                raiseSignal sigTERM
                outcome <- takeMVar done
                ended <- getCurrentTime
                outcome @?= Left (SignalStop sigTERM)
                assertEqual
                    "the stop raised in the grace ended the group at once: the limit and a margin, under the grace"
                    True
                    (diffUTCTime ended begun < atOnce)
                logged <- T.lines <$> T.readFile logFile
                length logged @?= 4
                -- The leader, the first sleep and the second sleep (the third line is the trap's word).
                let pids = [pid | (line, pid) <- zip [1 :: Int ..] logged, line /= 3]
                mapM_ (\pid -> run (untilGonePid pid) >>= (@?= Right ExitedZero) . fmap (.exit)) pids
                _ <- installHandler sigTERM before Nothing
                pure ()
        , testCase
            ( "a bounded run whose wait is interrupted by any exception thrown to the waiting thread ends the child"
                <> " and its grandchild before the exception reaches the caller"
            )
            $ withSystemTempDirectory "bounded"
            $ \directory -> do
                let logFile = directory </> "run.log"
                    argv = Argv "sh" ["-c", "sleep 30 & echo $$; echo $!; wait"]
                    interrupted = ErrorCall "the wait is interrupted"
                done <- newEmptyMVar
                waiting <- forkIO $ do
                    outcome <- try @ErrorCall $ bounded BoundedRun {argv, directory, logFile, limit = Seconds 30}
                    putMVar done outcome
                -- The child has started once its log holds both pids.
                started <- run $ untilTwoLines logFile
                fmap (.exit) started @?= Right ExitedZero
                throwTo waiting interrupted
                outcome <- takeMVar done
                outcome @?= Left interrupted
                pids <- T.lines <$> T.readFile logFile
                length pids @?= 2
                mapM_ (\pid -> run (untilGonePid pid) >>= (@?= Right ExitedZero) . fmap (.exit)) pids
        , testCase "a bounded run of a missing program is its own failure" $
            withSystemTempDirectory "bounded" $ \directory -> do
                let logFile = directory </> "run.log"
                    argv = Argv "/nonexistent/program" []
                ended <- bounded BoundedRun {argv, directory, logFile, limit = Seconds 1}
                ended @?= Left (ProgramNotFound "/nonexistent/program")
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
    bounded = runEff . runProcessIO . runBounded
    nonZero = fromMaybe (error "nonzero") . parseNonZeroExit
    -- The bound on a run a one-second limit ends at the grace's end: the limit, the grace (Process's
    -- killGrace, 5 s) and a margin of three seconds.
    withinGrace = 1 + 5 + 3
    -- The bound on a stop that ends the group at once: the limit and the margin, under the grace's end (the
    -- limit plus 5 s).
    atOnce = 1 + 3
    -- A bounded wait for the suite's own handler to have run: its MVar read between short shell sleeps,
    -- True once the handler has put it, False after 10 s.
    untilHandled handled = go (200 :: Int)
      where
        go 0 = pure False
        go n =
            tryTakeMVar handled >>= \case
                Just () -> pure True
                Nothing -> run (Argv "sh" ["-c", "sleep 0.05"]) >> go (n - 1)
    -- A bounded wait for a pid to be gone, in the shell: an exit of 0 once it is, 1 after 10 s.
    untilGonePid pid =
        Argv
            "sh"
            [ "-c"
            , "for i in $(seq 1 200); do kill -0 " <> pid <> " 2>/dev/null || exit 0; sleep 0.05; done; exit 1"
            ]
    -- A bounded wait for a log to hold two lines, in the shell: an exit of 0 once it does, 1 after 10 s.
    untilTwoLines = untilLines 2
    -- The same wait for as many lines as given.
    untilLines :: Int -> FilePath -> Argv
    untilLines wanted logFile =
        Argv
            "sh"
            [ "-c"
            , "for i in $(seq 1 200); do [ \"$(wc -l < \"$1\")\" -ge "
                <> T.pack (show wanted)
                <> " ] && exit 0; sleep 0.05; done; exit 1"
            , "sh"
            , T.pack logFile
            ]
    -- The callback that reads the child's own process-table line while it runs, beside the identity it was handed.
    ownLineOf child = (child,) <$> liftIO (parseProcessIdentity <$> T.readFile (procStatPath child.pid))
    -- A bounded wait for the child to exit, in the shell, not a sleep in the suite.
    untilGone child =
        Argv
            "sh"
            [ "-c"
            , "for i in $(seq 1 200); do kill -0 "
                <> T.pack (show child.pid.unPid)
                <> " 2>/dev/null || exit 0; sleep 0.05; done; exit 1"
            ]
