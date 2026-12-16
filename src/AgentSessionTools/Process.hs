{-# LANGUAGE TypeFamilies #-}

{- | Running a program as an argv: a program and its arguments, never a
shell, so no argument is interpreted. A run waits for the program with
its stdin closed and its stdout and stderr captured, and answers with a
typed exit. A detached start puts the child in its own POSIX session
with its stdin closed and its stdout and stderr in a file, and answers
with the child's identity: its pid and the start ticks the kernel
recorded for it, which a later read of the process table compares. Git,
Doctor and the gate commands run programs through this effect; tests
script the replies.
-}
module AgentSessionTools.Process
    ( Process (..)
    , Argv (..)
    , runProgram
    , runProgramWithout
    , startDetached
    , Finished (..)
    , ProgramExit (..)
    , ChildIdentity (..)
    , Pid (..)
    , StartTicks (..)
    , procStatField
    , startTicksField
    , ProcessFailure (..)
    , describeProcessFailure
    , runProcessIO
    ) where

import Control.Exception (IOException, try)
import Data.ByteString (ByteString)
import Data.Text (Text)
import Effectful (Dispatch (Dynamic), DispatchOf, Eff, Effect, IOE, liftIO, (:>))
import Effectful.Dispatch.Dynamic (interpret_, send)
import GHC.IO.Exception (IOErrorType (NoSuchThing), IOException (..))
import System.Environment (getEnvironment)
import System.Exit (ExitCode (..))
import System.IO (IOMode (AppendMode), hClose, openFile)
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

import Data.ByteString.Lazy qualified as LBS
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Data.Text.Encoding.Error qualified as TE

import AgentSessionTools.Files (FileProblem, describeFileProblem, fileProblem)
import AgentSessionTools.GitHub.Types (NonZeroExit, mkNonZeroExit)


-- | The process operations.
data Process :: Effect where
    RunProgram :: [Text] -> Argv -> Process m (Either ProcessFailure Finished)
    StartDetached :: Argv -> FilePath -> Process m (Either ProcessFailure ChildIdentity)


type instance DispatchOf Process = Dynamic


-- | A program and its arguments, as the kernel receives them: no shell
-- reads them.
data Argv = Argv
    { program :: FilePath
    -- ^ The program, found on the PATH or by its path.
    , arguments :: [Text]
    -- ^ Its arguments, one each.
    }
    deriving stock (Eq, Ord, Show)


-- | Run the program and wait for it, with its stdin closed, its stdout
-- and stderr captured, and the environment inherited.
runProgram :: (Process :> es) => Argv -> Eff es (Either ProcessFailure Finished)
runProgram = send . RunProgram []


-- | 'runProgram' with the named variables removed from the program's
-- environment.
runProgramWithout :: (Process :> es) => [Text] -> Argv -> Eff es (Either ProcessFailure Finished)
runProgramWithout withheld = send . RunProgram withheld


-- | Start the program in its own session, its stdin closed and its
-- stdout and stderr appended to the file, and return at once with the
-- child's identity.
startDetached :: (Process :> es) => Argv -> FilePath -> Eff es (Either ProcessFailure ChildIdentity)
startDetached argv logFile = send $ StartDetached argv logFile


-- | What a program that ran to its end left behind.
data Finished = Finished
    { exit :: ProgramExit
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


-- | A detached child as the process table identifies it: a pid is reused
-- after the child exits, the pair is not.
data ChildIdentity = ChildIdentity
    { pid :: Pid
    , startTicks :: StartTicks
    }
    deriving stock (Eq, Show)


-- | A process id.
newtype Pid = Pid {unPid :: Int}
    deriving stock (Eq, Ord, Show)


-- | When a process started, in clock ticks after boot: field 22 of
-- @/proc/<pid>/stat@ (@proc_pid_stat(5)@, @starttime@).
newtype StartTicks = StartTicks {unStartTicks :: Int}
    deriving stock (Eq, Show)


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


-- | Why a program gave no answer.
data ProcessFailure
    = -- | The program is not installed, or not on the PATH.
      ProgramMissing FilePath
    | -- | The program could not be started for another reason: the
      -- system's short description.
      ProgramNotStarted FilePath Text
    | -- | The detached child's log file could not be opened for it.
      LogFileUnopened FilePath FileProblem
    | -- | The child started, but its line of the process table could not
      -- be read: why. It may have exited at once.
      ChildIdentityUnread Text
    deriving stock (Eq, Show)


-- | One line: what failed, and the next step where there is one.
describeProcessFailure :: ProcessFailure -> Text
describeProcessFailure = \case
    ProgramMissing program -> T.pack program <> " is not installed or not on the PATH; install it"
    ProgramNotStarted program why -> T.pack program <> " could not be started: " <> why
    LogFileUnopened path problem ->
        "the log file " <> T.pack path <> " could not be opened: " <> describeFileProblem problem
    ChildIdentityUnread why -> "the child's process table line could not be read: " <> why


-- | The real programs, through typed-process.
runProcessIO :: (IOE :> es) => Eff (Process : es) a -> Eff es a
runProcessIO = interpret_ $ \case
    RunProgram withheld argv -> liftIO $ do
        environment <- getEnvironment
        let kept = [(k, v) | (k, v) <- environment, T.pack k `notElem` withheld]
        result <- try $ readProcess $ setStdin nullStream $ setEnv kept $ configure argv
        pure $ case result of
            Left e -> Left $ notStarted argv.program e
            Right (code, out, err) ->
                Right Finished {exit = programExit code, stdout = LBS.toStrict out, stderr = LBS.toStrict err}
    StartDetached argv logFile -> liftIO $ do
        opened <- try $ openFile logFile AppendMode
        case opened of
            Left (e :: IOException) -> pure $ Left $ LogFileUnopened logFile $ fileProblem e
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
                    Left e -> pure $ Left $ notStarted argv.program e
                    Right process ->
                        getPid process >>= \case
                            Nothing -> pure $ Left $ ChildIdentityUnread "the child has no pid; it exited at once"
                            Just rawPid -> identity $ Pid $ fromIntegral rawPid
  where
    configure argv = proc argv.program $ map T.unpack argv.arguments
    notStarted program (e :: IOException) = case e.ioe_type of
        NoSuchThing -> ProgramMissing program
        other -> ProgramNotStarted program $ T.pack $ if null e.ioe_description then show other else e.ioe_description
    programExit = \case
        ExitSuccess -> ExitedZero
        ExitFailure code -> either (const ExitedZero) ExitedNonZero $ mkNonZeroExit code
    identity pid = do
        stat <- try $ LBS.readFile $ "/proc/" <> show pid.unPid <> "/stat"
        pure $ case stat of
            Left (e :: IOException) -> Left $ ChildIdentityUnread $ T.pack $ show e.ioe_type
            Right line ->
                ChildIdentity pid <$> either (Left . ChildIdentityUnread) Right (startTicksField $ decode line)
    decode = TE.decodeUtf8With TE.lenientDecode . LBS.toStrict
