{-# LANGUAGE TypeFamilies #-}

{- | Running a program as an argv: a program and its arguments, never a
shell, so no argument is interpreted. Three operations: a run to the
program's end with its stdin closed and its output captured; a detached
start, the child in its own POSIX session with its output in a file,
answered at once with the child's identity; and a logged run, the
child's output appended to a file and its identity handed to a callback
while it runs. A run may edit the child's environment ('EnvironmentEdit':
the variables removed, then the variables set). A process's identity is
its pid and the start ticks the kernel recorded for it, so a reused pid
is told from the process that held it. The one choice here: the logged
run reaps the child only after the callback, so a child that exits at
once still has its line of the process table read; it runs over the
process library, which reaps only when asked, while the other two run
over typed-process. Also here: where a process's line of the process
table is (@\/proc\/\<pid\>\/stat@; the own line @\/proc\/self\/stat@)
and the identity a stat line describes; and the shell's exit code for a
child a signal ended (128 plus the signal). Why a program gave no answer
is 'ProcessFailure' (not found, not started, its log unopened, or its
line of the process table unread), one line each; the real interpreter
is 'runProcessIO'. Tests script the replies.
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
    , Finished (..)
    , ProgramExit (..)
    , programExitCode
    , shellExitCode
    , ProcessIdentity (..)
    , Pid (..)
    , StartTicks (..)
    , procStatPath
    , ownProcStatPath
    , procStatField
    , startTicksField
    , parseProcessIdentity
    , ProcessFailure (..)
    , ProgramNotStartedData (..)
    , LogFileUnopenedData (..)
    , describeProcessFailure
    , runProcessIO
    ) where

import Control.Exception (IOException, try)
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
import Text.Read (readMaybe)

import Data.ByteString qualified as BS
import Data.ByteString.Lazy qualified as LBS
import Data.Text qualified as T
import System.Process qualified as P

import AgentSessionTools.Files (FileProblem, describeFileProblem, fileProblem, ioDescription)
import AgentSessionTools.GitHub.Types (NonZeroExit (unNonZeroExit), parseNonZeroExit)
import AgentSessionTools.Text (decodeLenient)


-- | The process operations.
data Process :: Effect where
    -- | Run a program to its end, with the environment edited so.
    RunProgram :: EnvironmentEdit -> Argv -> Process m (Either ProcessFailure Finished)
    -- | Start a program detached, its output in the file.
    StartDetached :: Argv -> FilePath -> Process m (Either ProcessFailure ProcessIdentity)
    -- | Run a program to its end with its output appended to the file,
    -- the callback run with its identity once it has started.
    RunLogged :: LoggedRun -> (ProcessIdentity -> m r) -> Process m (Either ProcessFailure (Logged r))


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
    -- ^ Set after the removal, each replacing an inherited value.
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


-- | 'runProgram' with the environment edited so.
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


-- | A process as the process table identifies it: a pid is reused after
-- the process exits, the pair is not.
data ProcessIdentity = ProcessIdentity
    { pid :: Pid
    -- ^ The process id.
    , startTicks :: StartTicks
    -- ^ When it started, as the kernel recorded it.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ProcessIdentity


instance FromJSON ProcessIdentity


-- | A process id.
newtype Pid = Pid {unPid :: Int}
    deriving stock (Eq, Ord, Show)
    deriving newtype (ToJSON, FromJSON)


-- | When a process started, in clock ticks after boot: field 22 of
-- @/proc/<pid>/stat@ (@proc_pid_stat(5)@, @starttime@).
newtype StartTicks = StartTicks {unStartTicks :: Int}
    deriving stock (Eq, Show)
    deriving newtype (ToJSON, FromJSON)


-- | A process's line of the process table: @/proc/<pid>/stat@, which
-- exists while the process does and goes with it.
procStatPath :: Pid -> FilePath
procStatPath pid = "/proc/" <> show pid.unPid <> "/stat"


-- | The running process's own line of the process table.
ownProcStatPath :: FilePath
ownProcStatPath = "/proc/self/stat"


-- | A field of a @/proc/<pid>/stat@ line, counted from 1 as
-- @proc_pid_stat(5)@ counts them. Field 2 is the command name in
-- parentheses and may hold spaces, so the fields after it are read from
-- the last closing parenthesis. From @7 (sleep) S 1 7 7 0 -1 4194560 0 0
-- 0 0 0 0 0 0 20 0 1 0 12345 ...@ field 6 (the session) is @7@ and field
-- 22 is @12345@.
procStatField :: Int -> Text -> Maybe Text
procStatField field line
    | field == 1 = Just $ T.strip beforeName
    | field == 2 =
        Just $ T.drop 1 $ T.dropEnd 1 $ T.strip $ T.dropEnd (T.length afterName) $ T.drop (T.length beforeName) line
    | otherwise = case drop (field - 3) $ T.words afterName of
        value : _ -> Just value
        [] -> Nothing
  where
    (beforeName, _) = T.breakOn "(" line
    afterName = snd $ T.breakOnEnd ")" line


-- | The start ticks of a @/proc/<pid>/stat@ line, or why the line does
-- not carry them.
startTicksField :: Text -> Either Text StartTicks
startTicksField line = case procStatField 22 line >>= readMaybe . T.unpack of
    Just ticks -> Right $ StartTicks ticks
    Nothing -> Left $ "no start ticks in field 22 of: " <> T.strip line


-- | The identity a @/proc/<pid>/stat@ line describes: its pid (field 1)
-- and its start ticks (field 22). From @7 (sleep) S 1 7 7 0 -1 4194560 0
-- 0 0 0 0 0 0 0 20 0 1 0 12345 ...@ the identity is pid 7 at ticks 12345.
parseProcessIdentity :: Text -> Either Text ProcessIdentity
parseProcessIdentity line = do
    pid <- maybe (Left $ "no pid in field 1 of: " <> T.strip line) (Right . Pid) rawPid
    startTicks <- startTicksField line
    pure ProcessIdentity {pid, startTicks}
  where
    rawPid = procStatField 1 line >>= readMaybe . T.unpack


-- | Why a program gave no answer.
data ProcessFailure
    = -- | The program is not installed, or not on the PATH.
      ProgramNotFound FilePath
    | -- | The program could not be started for another reason.
      ProgramNotStarted ProgramNotStartedData
    | -- | The child's log file could not be opened for it.
      LogFileUnopened LogFileUnopenedData
    | -- | The child started, but its line of the process table could not
      -- be read: why. A detached child may have exited at once.
      ChildIdentityUnread Text
    deriving stock (Eq, Show, Generic)


instance ToJSON ProcessFailure


-- | A program that could not be started, and why.
data ProgramNotStartedData = ProgramNotStartedData
    { program :: FilePath
    -- ^ The program.
    , why :: Text
    -- ^ The system's short description.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON ProgramNotStartedData


-- | A log file that could not be opened, and why.
data LogFileUnopenedData = LogFileUnopenedData
    { path :: FilePath
    -- ^ The log file.
    , problem :: FileProblem
    -- ^ Why it could not be opened.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON LogFileUnopenedData


-- | One line: what failed, and the next step where there is one.
describeProcessFailure :: ProcessFailure -> Text
describeProcessFailure = \case
    ProgramNotFound program -> T.pack program <> " is not installed or not on the PATH; install it"
    ProgramNotStarted failure -> T.pack failure.program <> " could not be started: " <> failure.why
    LogFileUnopened failure ->
        "the log file " <> T.pack failure.path <> " could not be opened: " <> describeFileProblem failure.problem
    ChildIdentityUnread why -> "the child's process-table line could not be read: " <> why


-- | The real programs: a run and a detached start through typed-process;
-- a logged run through the process library itself, which reaps the child
-- only when asked, so its process-table line is read before that.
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
                            Nothing -> pure $ Left $ ChildIdentityUnread "the child has no pid; it was never started"
                            Just rawPid ->
                                liftIO (identity $ Pid $ fromIntegral rawPid) >>= \case
                                    Left failure -> do
                                        _ <- liftIO $ P.waitForProcess child
                                        pure $ Left failure
                                    Right found -> do
                                        atStart <- unlift $ onStarted found
                                        code <- liftIO $ P.waitForProcess child
                                        pure $ Right Logged {atStart, exit = programExit code}
  where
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
