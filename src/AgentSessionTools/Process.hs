{-# LANGUAGE TypeFamilies #-}

{- | Running a program as an argv: a program and its arguments, never a
shell, so no argument is interpreted. Four operations: a run to the
program's end with its stdin closed and its output captured; a detached
start, the child in its own POSIX session with its output in a file,
answered at once with the child's identity; a logged run, the
child's output appended to a file and its identity handed to a callback
while it runs; and a bounded run, the child a process group of its own
with its output appended to a file, waited for under a time limit, at
which its whole group is ended ('BoundedOutcome': exited, or killed at
the limit). A run may edit the child's environment ('EnvironmentEdit':
the variables removed, then the variables set). A process's identity
(its pid and start ticks) and the readers of its line of the process
table are "AgentSessionTools.Process.Identity", the identity types
re-exported here. The one choice here: the logged run reaps the child
only after the callback, so a child that exits at once still has its
line of the process table read. The library split: the logged run and
the bounded run go through the process library, which reaps only when
asked, while the other two go through typed-process. Also here: the shell's exit code for a
child a signal ended (128 plus the signal). A stop of the tool by a
signal while a bounded run waits is 'SignalStop', thrown to the waiting
thread by the run's handlers, in "AgentSessionTools.Process.Signal",
re-exported here. Why a program gave no answer
is 'ProcessFailure' (not found, not started, its log unopened, or its
line of the process table unread), one line each, in
"AgentSessionTools.Process.Failure", re-exported here; the real
interpreter is 'runProcessIO'. Tests script the replies.
-}
module AgentSessionTools.Process
    ( Process (..)
    , Argv (..)
    , EnvironmentEdit (..)
    , noEdit
    , runProgram
    , runProgramWithout
    , runProgramIn
    , startDetached
    , LoggedRun (..)
    , runLogged
    , Logged (..)
    , BoundedRun (..)
    , BoundedOutcome (..)
    , runBounded
    , SignalStop (..)
    , Finished (..)
    , ProgramExit (..)
    , programExitCode
    , shellExitCode
    , ProcessIdentity (..)
    , Pid (..)
    , StartTicks (..)
    , ProcessFailure (..)
    , ProgramNotStartedData (..)
    , LogFileUnopenedData (..)
    , describeProcessFailure
    , runProcessIO
    ) where

import Control.Concurrent (myThreadId, throwTo)
import Control.Exception (IOException, SomeException, bracket, mask_, onException, throwIO, try)
import Data.Aeson (FromJSON, ToJSON)
import Data.ByteString (ByteString)
import Data.Text (Text)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, liftIO, (:>))
import Effectful.Dispatch.Dynamic (interpret, localSeqUnlift, send)
import GHC.Generics (Generic)
import GHC.IO.Exception (IOErrorType (NoSuchThing), IOException (..))
import System.Directory (createDirectoryIfMissing)
import System.Environment (getEnvironment)
import System.Exit (ExitCode (..))
import System.FilePath (takeDirectory)
import System.IO (IOMode (AppendMode, ReadMode), hClose, openFile)
import System.Posix.Signals (Handler (Catch), installHandler, sigKILL, sigTERM, signalProcessGroup)
import System.Process.Typed
    ( getPid
    , nullStream
    , proc
    , readProcess
    , setEnv
    , setNewSession
    , setStderr
    , setStdin
    , setStdout
    , startProcess
    , useHandleOpen
    )
import System.Timeout (timeout)

import Data.ByteString qualified as BS
import Data.ByteString.Lazy qualified as LBS
import Data.Text qualified as T
import System.Process qualified as P

import AgentSessionTools.Files (fileProblem, ioDescription)
import AgentSessionTools.GitHub.Types (NonZeroExit (unNonZeroExit), Seconds (..), parseNonZeroExit)
import AgentSessionTools.Process.Failure
    ( LogFileUnopenedData (..)
    , ProcessFailure (..)
    , ProgramNotStartedData (..)
    , describeProcessFailure
    )
import AgentSessionTools.Process.Identity
    ( Pid (..)
    , ProcessIdentity (..)
    , StartTicks (..)
    , procStatPath
    , startTicksField
    )
import AgentSessionTools.Process.Signal (SignalStop (..), stopSignals)
import AgentSessionTools.Text (decodeLenient)


-- | The process operations.
data Process :: Effect where
    -- | Run a program to its end, the environment as the 'EnvironmentEdit' says.
    RunProgram :: EnvironmentEdit -> Argv -> Process m (Either ProcessFailure Finished)
    -- | Start a program detached, its output in the file.
    StartDetached :: Argv -> FilePath -> Process m (Either ProcessFailure ProcessIdentity)
    -- | Run a program to its end with its output appended to the file,
    -- the callback run with its identity once it has started.
    RunLogged :: LoggedRun -> (ProcessIdentity -> m r) -> Process m (Either ProcessFailure (Logged r))
    -- | Run a program as a process group of its own, its output appended
    -- to the file, under a time limit that ends the group.
    RunBounded :: BoundedRun -> Process m (Either ProcessFailure BoundedOutcome)


type instance DispatchOf Process = Dynamic


-- | A program and its arguments, as the kernel receives them: no shell
-- reads them.
data Argv = Argv
    { program :: FilePath
    -- ^ The program, found on the PATH or by its path.
    , arguments :: [Text]
    -- ^ Its arguments, one each.
    }
    deriving stock (Eq, Ord, Show, Generic)


instance ToJSON Argv


instance FromJSON Argv


-- | How a program's environment differs from the tool's own: the
-- variables removed, then the variables set.
data EnvironmentEdit = EnvironmentEdit
    { removed :: [Text]
    -- ^ Removed from the inherited environment.
    , set :: [(Text, Text)]
    -- ^ Set after the removal; each replaces any inherited variable of its name.
    }
    deriving stock (Eq, Show)


-- | The environment inherited as it is.
noEdit :: EnvironmentEdit
noEdit = EnvironmentEdit {removed = [], set = []}


-- | Run the program and wait for it, with its stdin closed, its stdout
-- and stderr captured, and the environment inherited.
runProgram :: (Process :> es) => Argv -> Eff es (Either ProcessFailure Finished)
runProgram = send . RunProgram noEdit


-- | 'runProgram' with the named variables removed from the program's
-- environment.
runProgramWithout :: (Process :> es) => [Text] -> Argv -> Eff es (Either ProcessFailure Finished)
runProgramWithout removed = send . RunProgram EnvironmentEdit {removed, set = []}


-- | 'runProgram' with the environment edited as the 'EnvironmentEdit' says.
runProgramIn :: (Process :> es) => EnvironmentEdit -> Argv -> Eff es (Either ProcessFailure Finished)
runProgramIn edit = send . RunProgram edit


-- | Start the program in its own session, its stdin closed and its
-- stdout and stderr appended to the file (its directories made as
-- needed), and return at once with the child's identity.
startDetached :: (Process :> es) => Argv -> FilePath -> Eff es (Either ProcessFailure ProcessIdentity)
startDetached argv logFile = send $ StartDetached argv logFile


-- | A program to run to its end with its output in a file.
data LoggedRun = LoggedRun
    { argv :: Argv
    -- ^ The program and its arguments.
    , directory :: FilePath
    -- ^ The directory it runs in.
    , logFile :: FilePath
    -- ^ The file its stdout and stderr are appended to.
    }
    deriving stock (Eq, Show)


-- | Run the program in the directory with its stdin closed and its
-- stdout and stderr appended to the file; once it has started, run the
-- callback with its identity; then wait for its exit. The callback runs
-- once, on the caller's thread, before the wait; an exception in it
-- leaves the child running, unwaited. The callback's answer and the
-- exit come back together.
runLogged :: (Process :> es) => LoggedRun -> (ProcessIdentity -> Eff es r) -> Eff es (Either ProcessFailure (Logged r))
runLogged run onStarted = send $ RunLogged run onStarted


-- | What a logged run left: the callback's answer from the start, and how
-- the program exited.
data Logged r = Logged
    { atStart :: r
    -- ^ What the callback answered while the program ran.
    , exit :: ProgramExit
    -- ^ How the program exited.
    }
    deriving stock (Eq, Show)


-- | A program to run as a process group of its own, its output in a
-- file, under a time limit.
data BoundedRun = BoundedRun
    { argv :: Argv
    -- ^ The program and its arguments.
    , directory :: FilePath
    -- ^ The directory it runs in.
    , logFile :: FilePath
    -- ^ The file its stdout and stderr are appended to.
    , limit :: Seconds
    -- ^ The wall time it may run; at the limit its whole process group
    -- is ended.
    }
    deriving stock (Eq, Show)


-- | How a bounded run ended.
data BoundedOutcome
    = -- | The program exited within the limit: how.
      ExitedWithin ProgramExit
    | -- | The limit elapsed and the program's process group was ended.
      Killed
    deriving stock (Eq, Show)


-- | Run the program in the directory as the leader of a new process
-- group, with its stdin closed and its stdout and stderr appended to the
-- file (its directories made as needed), and wait for it under the
-- limit: within it, how it exited; at it, the group is sent @SIGTERM@,
-- its leader given 'killGrace' to end, then @SIGKILL@ goes to the whole
-- group whatever the leader did (a member still running when the leader
-- has ended is sent it at once), the program is reaped, and the answer
-- is 'Killed'. A stop of the tool by @SIGTERM@, @SIGINT@ or @SIGHUP@
-- while it waits (a handler for each, installed for the wait and the
-- limit's group end, throws 'SignalStop' with the signal to the waiting
-- thread) ends the group the same way before the stop reaches the top of
-- the program, which dies by the signal; a stop thrown during the grace
-- is caught, @SIGKILL@ goes to the group and the child is reaped, then
-- the stop is rethrown, so the group is gone before the stop reaches the
-- top. Any other signal (@SIGKILL@, @SIGQUIT@) is not
-- caught and leaves the group running. No caller reads the clock for
-- it: the limit is the operation's own mechanics (base's
-- @System.Timeout.timeout@ in the real interpreter), which the fake
-- scripts.
runBounded :: (Process :> es) => BoundedRun -> Eff es (Either ProcessFailure BoundedOutcome)
runBounded = send . RunBounded


-- | How long a bounded run's leader gets after @SIGTERM@ before @SIGKILL@
-- goes to the whole group: 5 s, since a build or a test runner ends
-- cleanly on TERM in the common case, and KILL is for the hung. The grace
-- is the leader's (the program the bounded run starts): the wait is on
-- it alone, so a member still running when the leader has ended on TERM
-- is sent KILL at once.
killGrace :: Seconds
killGrace = Seconds 5


-- | What a program that ran to its end left behind.
data Finished = Finished
    { exit :: ProgramExit
    -- ^ How it exited.
    , stdout :: ByteString
    -- ^ Everything it wrote to stdout.
    , stderr :: ByteString
    -- ^ Everything it wrote to stderr.
    }
    deriving stock (Eq, Show)


-- | How a program exited.
data ProgramExit
    = -- | Exit code zero.
      ExitedZero
    | -- | Any other exit code.
      ExitedNonZero NonZeroExit
    deriving stock (Eq, Show)


-- | The exit as the shell's @$?@ shows it: 0, or the nonzero code.
programExitCode :: ProgramExit -> Int
programExitCode = \case
    ExitedZero -> 0
    ExitedNonZero code -> code.unNonZeroExit


-- | The exit code as the shell's @$?@ shows it, from the code the process
-- library reports: a code of 0 to 255 as it is; a negative code is the
-- signal that killed the child (@System.Process.waitForProcess@'s
-- haddock: "a negative value ExitFailure -signum indicates that the
-- child was terminated by signal signum"), shown as 128 plus the signal,
-- as sh reports a command that a signal ended (POSIX.1-2017, XCU 2.8.2
-- "Exit Status for Commands": "greater than 128"). From @ExitFailure (-9)@
-- it is 137.
shellExitCode :: ExitCode -> Int
shellExitCode = \case
    ExitSuccess -> 0
    ExitFailure code
        | code < 0 -> 128 - code
        | otherwise -> code


-- | The real programs: a run and a detached start through typed-process;
-- a logged run and a bounded run through the process library itself,
-- which reaps the child only when asked, so the logged run's
-- process-table line is read before that and the bounded run's group
-- can be ended before its leader is reaped.
runProcessIO :: (IOE :> es) => Eff (Process : es) a -> Eff es a
runProcessIO = interpret $ \environment -> \case
    RunProgram edit argv -> liftIO $ do
        inherited <- getEnvironment
        let kept = [(name, value) | (name, value) <- inherited, T.pack name `notElem` edit.removed]
            setNames = map fst edit.set
            edited = [(name, value) | (name, value) <- kept, T.pack name `notElem` setNames]
            final = edited <> [(T.unpack name, T.unpack value) | (name, value) <- edit.set]
        result <- try $ readProcess $ setStdin nullStream $ setEnv final $ configure argv
        pure $ case result of
            Left failure -> Left $ notStarted argv.program failure
            Right (code, out, err) ->
                Right Finished {exit = programExit code, stdout = LBS.toStrict out, stderr = LBS.toStrict err}
    StartDetached argv logFile -> liftIO $ do
        opened <- openLog logFile
        case opened of
            Left failure -> pure $ Left failure
            Right handle -> do
                -- The child gets its own copies of the handle at the spawn;
                -- the parent's is closed at once, so nothing here holds the
                -- log open while the child writes it.
                started <-
                    try $
                        startProcess $
                            setNewSession True $
                                setStdin nullStream $
                                    setStdout (useHandleOpen handle) $
                                        setStderr (useHandleOpen handle) $
                                            configure argv
                hClose handle
                case started of
                    Left failure -> pure $ Left $ notStarted argv.program failure
                    Right process ->
                        getPid process >>= \case
                            Nothing -> pure $ Left $ ChildIdentityUnread "the child has no pid; it exited at once"
                            Just rawPid -> identity $ Pid $ fromIntegral rawPid
    RunLogged run onStarted -> localSeqUnlift environment $ \unlift -> do
        opened <- liftIO $ openLog run.logFile
        case opened of
            Left failure -> pure $ Left failure
            Right handle -> do
                -- createProcess closes the handles it was given once the
                -- child holds its own; stdin is /dev/null, as nullStream
                -- gives it above, so a child that reads gets an end of file.
                started <- liftIO $ try $ do
                    noInput <- openFile "/dev/null" ReadMode
                    P.createProcess
                        (P.proc run.argv.program $ map T.unpack run.argv.arguments)
                            { P.cwd = Just run.directory
                            , P.std_in = P.UseHandle noInput
                            , P.std_out = P.UseHandle handle
                            , P.std_err = P.UseHandle handle
                            }
                case started of
                    Left failure -> do
                        liftIO $ hClose handle
                        pure $ Left $ notStarted run.argv.program failure
                    Right (_, _, _, child) ->
                        liftIO (P.getPid child) >>= \case
                            Nothing -> pure $ Left $ ChildIdentityUnread "the child has no pid; it was already reaped"
                            Just rawPid ->
                                liftIO (identity $ Pid $ fromIntegral rawPid) >>= \case
                                    Left failure -> do
                                        _ <- liftIO $ P.waitForProcess child
                                        pure $ Left failure
                                    Right found -> do
                                        atStart <- unlift $ onStarted found
                                        code <- liftIO $ P.waitForProcess child
                                        pure $ Right Logged {atStart, exit = programExit code}
    -- The child leads a new process group (create_group: process's
    -- CreateProcess, "Create a new process group"), so the limit ends
    -- the child and everything it started; the wait is the library's
    -- waitForProcess under base's System.Timeout.timeout.
    RunBounded run -> liftIO $ do
        opened <- openLog run.logFile
        case opened of
            Left failure -> pure $ Left failure
            Right handle -> do
                started <- try $ do
                    noInput <- openFile "/dev/null" ReadMode
                    P.createProcess
                        (P.proc run.argv.program $ map T.unpack run.argv.arguments)
                            { P.cwd = Just run.directory
                            , P.std_in = P.UseHandle noInput
                            , P.std_out = P.UseHandle handle
                            , P.std_err = P.UseHandle handle
                            , P.create_group = True
                            }
                case started of
                    Left failure -> do
                        hClose handle
                        pure $ Left $ notStarted run.argv.program failure
                    Right (_, _, _, child) -> do
                        -- A stop of the tool by one of stopSignals while it waits: each handler throws
                        -- SignalStop with its signal to this thread, so the wait's onException ends the group
                        -- before the stop reaches the top of the program (where the wiring's Finish ends the
                        -- tool by the signal); the handlers live through the wait and the limit's group end,
                        -- and endGroup catches a stop thrown during the grace, sends KILL and reaps the child,
                        -- then rethrows it, so a stop during the grace still ends the group before it propagates.
                        waiting <- myThreadId
                        let stopOn signal = installHandler signal (Catch $ throwTo waiting $ SignalStop signal) Nothing
                            restore signal old = installHandler signal old Nothing
                            under signal inner = bracket (stopOn signal) (restore signal) (const inner)
                            handled action = foldr under action stopSignals
                            wait = timeout (microseconds run.limit) (P.waitForProcess child)
                        handled $ do
                            waited <- wait `onException` endGroup child
                            case waited of
                                Just code -> pure $ Right $ ExitedWithin $ programExit code
                                Nothing -> do
                                    endGroup child
                                    pure $ Right Killed
  where
    -- End the child's process group: TERM to the group (its id is the child's
    -- pid, the group's leader), then a wait on the leader bounded by the grace,
    -- then KILL to the whole group when the leader ends or the grace runs out,
    -- whichever is first (a member that ignored TERM would live on otherwise),
    -- then the child reaped; a group already gone refuses the signal, which is
    -- no failure here. The grace's timer fires under mask_: its exception is
    -- delivered at the wait, an interruptible point (base's Control.Exception,
    -- "Interruptible operations": an operation that may block receives an
    -- asynchronous exception under mask; that waitForProcess is one is
    -- UNCHECKED, the process library's page silent on it, and ProcessTest's
    -- leader-ignores-TERM case is the observation); an uninterruptible mask
    -- would hold it until the leader exits on its own, and KILL would never
    -- come at the grace's end. A stop of the tool thrown during the grace is
    -- delivered at that wait too and caught; KILL goes to the group and the
    -- child is reaped; then the stop is rethrown. The mask_ closes the window
    -- between the catch and the KILL to a second stop, both waits interruptible.
    endGroup child =
        mask_ $
            P.getPid child >>= \case
                Nothing -> pure ()
                Just rawPid -> do
                    let group = fromIntegral rawPid
                    _ <- try @IOException $ signalProcessGroup sigTERM group
                    graced <- try @SomeException $ timeout (microseconds killGrace) (P.waitForProcess child)
                    _ <- try @IOException $ signalProcessGroup sigKILL group
                    _ <- P.waitForProcess child
                    either throwIO (const $ pure ()) graced
    microseconds seconds = seconds.unSeconds * 1_000_000
    configure argv = proc argv.program $ map T.unpack argv.arguments
    notStarted program (failure :: IOException) = case failure.ioe_type of
        NoSuchThing -> ProgramNotFound program
        _ -> ProgramNotStarted ProgramNotStartedData {program, why = ioDescription failure}
    -- waitForProcess yields ExitSuccess, ExitFailure 1 to 255, or the
    -- negated signal (1 to 127, so 129 to 255 as the shell shows it);
    -- never ExitFailure 0 (a zero exit is ExitSuccess) and never a code
    -- past 255, so a refused code is a bug.
    programExit code = case shellExitCode code of
        0 -> ExitedZero
        shown -> maybe (error $ impossibleExit code) ExitedNonZero $ parseNonZeroExit shown
    impossibleExit code =
        "a child exited with "
            <> show code
            <> ", which waitForProcess never yields: it yields ExitSuccess, ExitFailure 1 to 255, or a negated signal"
    -- The log, opened for appending, its directories made as needed.
    openLog logFile = do
        opened <- try $ do
            createDirectoryIfMissing True $ takeDirectory logFile
            openFile logFile AppendMode
        pure $ case opened of
            Left (failure :: IOException) ->
                Left $ LogFileUnopened LogFileUnopenedData {path = logFile, problem = fileProblem failure}
            Right handle -> Right handle
    -- A strict read: a lazy one would raise outside the try once the
    -- child has exited and its /proc entry is gone.
    identity pid = do
        stat <- try $ BS.readFile $ procStatPath pid
        pure $ case stat of
            Left (failure :: IOException) -> Left $ ChildIdentityUnread $ T.pack $ show failure.ioe_type
            Right line ->
                ProcessIdentity pid <$> either (Left . ChildIdentityUnread) Right (startTicksField $ decodeLenient line)
