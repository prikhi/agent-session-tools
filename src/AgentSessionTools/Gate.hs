{- | @agent-session-tools gate@: a build or test command started detached
from the session and waited on by its log. The six commands: @launch@,
which starts the supervisor detached and waits for the record (a
'Launched') it writes; @run@, the supervisor itself, this same
executable run by 'supervise'; @wait@, @status@, @log@ and @forget@. Two
words recur: a
process's standing is whether it is live or gone ('ProcessStanding'),
and a gate's liveness is whether it is running, passed, failed or
vanished ('Liveness'). The one choice here: a process is the gate's only
when its @\/proc\/\<pid\>\/stat@ line carries the start time (in clock
ticks) the record holds, so a reused pid is gone. The types are
re-exported from "AgentSessionTools.Gate.Types",
"AgentSessionTools.Gate.Failure" and, for the log's header line,
"AgentSessionTools.Gate.Internal.Run".
-}
module AgentSessionTools.Gate
    ( -- * The types and the reports
      GateName (unGateName)
    , parseGateName
    , gateNameLengthLimit
    , TreeState (..)
    , ProcessStanding (..)
    , Launched (..)
    , Exited (..)
    , launchedCodec
    , launchedExit
    , exitedExit
    , Liveness (..)
    , Waited (..)
    , waitedExit
    , GateStatusLine (..)
    , GateStatusReport (..)
    , gateStatusExit
    , GateLogReport (..)
    , gateLogExit
    , Forgotten (..)
    , forgottenExit
    , LaunchRefusal (..)
    , GateStillRunningData (..)
    , GateStillStartingData (..)
    , launchRefusalExit
    , NamedGateRefusal (..)
    , namedGateRefusalExit
    , GateError (..)
    , GateErrorKind (..)
    , LogUnreadableData (..)
    , RecordNotWrittenData (..)
    , gateErrorExit
    , SupervisorError (..)
    , supervisorErrorExit

      -- * The next commands a stop line or a running wait's report prints
    , gateWaitNext
    , gateStatusNext
    , gateForgetNext

      -- * The log's header line
    , HeaderLine (..)
    , headerLine

      -- * The commands; 'waitOn' and 'gateLog' are named apart from 'Clock.wait' and 'Prelude.log'
    , LaunchInput (..)
    , launch
    , SuperviseInput (..)
    , supervise
    , NamedGate (..)
    , WaitInput (..)
    , waitOn
    , StatusInput (..)
    , status
    , gateLog
    , ForgetInput (..)
    , forget

      -- * Where the files are, and the supervisor's argv
    , gatesDirectory
    , recordPath
    , logPath
    , supervisorArgv
    ) where

import Control.Monad (filterM, when)
import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT, except, runExceptT, throwE)
import Data.Bifunctor (first)
import Data.Maybe (catMaybes)
import Data.Time (UTCTime)
import Effectful (Eff, (:>))
import System.FilePath (takeExtension, (</>))

import Data.Text.Encoding qualified as TE

import AgentSessionTools.Gate.Internal.Wait qualified as Wait

import AgentSessionTools.Clock (Clock, now, wait)
import AgentSessionTools.Files
    ( FileFailure (..)
    , FileProblem (..)
    , Files
    , appendBytes
    , listEntries
    , pathExists
    , readBytes
    , removeFile
    )
import AgentSessionTools.Gate.Failure
    ( GateError (..)
    , GateErrorKind (..)
    , GateStillRunningData (..)
    , GateStillStartingData (..)
    , LaunchRefusal (..)
    , LogUnreadableData (..)
    , NamedGateRefusal (..)
    , RecordNotWrittenData (..)
    , SupervisorError (..)
    , gateErrorExit
    , gateForgetNext
    , gateStatusNext
    , gateWaitNext
    , launchRefusalExit
    , logFault
    , namedGateRefusalExit
    , supervisorErrorExit
    )
import AgentSessionTools.Gate.Internal.Launch
    ( RecordWaitNext (..)
    , launchRefusal
    , recordPollInterval
    , recordWaitStep
    , supervisorArgv
    )
import AgentSessionTools.Gate.Internal.Read
    ( GateReading (..)
    , gatesDirectory
    , logPath
    , readGate
    , readRecord
    , recordPath
    , standingOf
    , stillStartingOf
    )
import AgentSessionTools.Gate.Internal.Run
    ( HeaderLine (..)
    , endsInNewline
    , exitLine
    , headerLine
    , treeState
    )
import AgentSessionTools.Gate.Internal.Wait
    ( WaitNext (..)
    , elapsedSince
    , livenessWithoutLog
    , nextWaitStep
    )
import AgentSessionTools.Gate.Types
    ( Exited (..)
    , Forgotten (..)
    , GateLogReport (..)
    , GateName (unGateName)
    , GateStatusLine (..)
    , GateStatusReport (..)
    , Launched (..)
    , Liveness (..)
    , NamedGate (..)
    , ProcessStanding (..)
    , TreeState (..)
    , Waited (..)
    , exitedExit
    , forgottenExit
    , gateLogExit
    , gateNameLengthLimit
    , gateStatusExit
    , launchedCodec
    , launchedExit
    , parseGateName
    , recordExtension
    , waitedExit
    )
import AgentSessionTools.Git (Git, statusRows)
import AgentSessionTools.GitHub.Types (Seconds (..))
import AgentSessionTools.Log (Log)
import AgentSessionTools.Process
    ( Argv (..)
    , Logged (..)
    , LoggedRun (..)
    , Process
    , ProcessIdentity (..)
    , ownProcStatPath
    , parseProcessIdentity
    , programExitCode
    , runLogged
    , startDetached
    )
import AgentSessionTools.State (writeState)
import AgentSessionTools.Text (decodeLenient)


-- | What @launch@ needs.
data LaunchInput = LaunchInput
    { name :: GateName
    -- ^ The gate's name.
    , supervisorArgv :: Argv
    -- ^ The supervisor's argv, as the function
    -- 'AgentSessionTools.Gate.Internal.Launch.supervisorArgv' builds it.
    , recordFile :: FilePath
    -- ^ The record's path ('recordPath').
    , logFile :: FilePath
    -- ^ The log's path ('logPath').
    , bound :: Seconds
    -- ^ How long to wait for the record.
    }
    deriving stock (Eq, Show)


-- | Launch: refuse when the record's supervisor is live, or, with no
-- record, when the log's header names a live supervisor (one still
-- starting the gate); remove the old log and confirm it is gone; start
-- the supervisor detached, its own stdout and stderr going to the log;
-- wait, bounded, for the record whose supervisor is the one started. The
-- old record stays until the supervisor replaces it: the supervisor
-- identity tells the new record from the old. Answers a 'LaunchRefusal'
-- or a 'GateError', else the record.
launch
    :: (Files :> es, Process :> es, Clock :> es)
    => LaunchInput -> Eff es (Either GateError (Either LaunchRefusal Launched))
launch input = runExceptT $ do
    old <- readRecord input.recordFile
    refusal <- lift $ case old of
        Just record -> launchRefusal record <$> standingOf record.supervisor
        Nothing -> fmap GateStillStarting <$> stillStartingOf input.name input.logFile
    case refusal of
        Just refused -> pure $ Left refused
        Nothing -> do
            lift $ removeFile input.logFile
            stillThere <- lift $ pathExists input.logFile
            when stillThere $ throwE GateError {file = input.logFile, why = NotRemoved}
            started <- lift (startDetached input.supervisorArgv input.logFile) >>= except . first notStarted
            began <- lift now
            Right <$> awaitRecord input started began
  where
    notStarted failure = GateError {file = input.supervisorArgv.program, why = SupervisorNotStarted failure}


-- | The started supervisor's record, polled every 'recordPollInterval'
-- until it is there, the supervisor is gone, or the bound elapses; the
-- standing is read before the record, so a supervisor that wrote and
-- exited between the two reads is still found.
awaitRecord
    :: (Files :> es, Clock :> es) => LaunchInput -> ProcessIdentity -> UTCTime -> ExceptT GateError (Eff es) Launched
awaitRecord input started began = go
  where
    go = do
        supervisorStanding <- lift $ standingOf started
        record <- readRecord input.recordFile
        moment <- lift now
        case recordWaitStep started input.bound began moment supervisorStanding record of
            RecordFound found -> pure found
            PollRecordAgain -> lift (wait recordPollInterval) >> go
            GiveUp -> do
                logBytes <- lift $ readBytes input.logFile
                throwE
                    GateError
                        { file = input.recordFile
                        , why =
                            RecordNotWritten
                                RecordNotWrittenData
                                    { supervisor = started
                                    , standing = supervisorStanding
                                    , waited = elapsedSince began moment
                                    , logTail = either (const []) (Wait.logTail . decodeLenient) logBytes
                                    }
                        }


-- | What the supervisor needs.
data SuperviseInput = SuperviseInput
    { name :: GateName
    -- ^ The gate's name.
    , command :: Argv
    -- ^ The command to run.
    , root :: FilePath
    -- ^ The checkout root, where the command runs and whose tree state
    -- the record keeps.
    , recordFile :: FilePath
    -- ^ The record's path ('recordPath').
    , logFile :: FilePath
    -- ^ The log's path ('logPath').
    }
    deriving stock (Eq, Show)


-- | Supervise: read its own identity and the tree state, write the log's
-- header, run the command with its output appended to the log and write
-- the record once it runs, wait, append the @EXIT=@ line on a fresh
-- line, write the exit into the record. The @EXIT=@ line is appended
-- even when the record could not be written, so the log stays whole.
-- Answers a 'SupervisorError' when a read or a write failed, else the
-- 'Exited' it wrote. The 'Log' constraint is 'writeState''s, which logs
-- each state write; "Console.AgentSessionTools.Command.Gate" runs the
-- supervisor on the silent stack, which drops those events.
supervise
    :: (Files :> es, Process :> es, Git :> es, Clock :> es, Log :> es)
    => SuperviseInput -> Eff es (Either SupervisorError Exited)
supervise input = runExceptT $ do
    ownLine <- lift (readBytes ownProcStatPath) >>= except . first OwnLineUnread
    own <- except $ first OwnLineUnparsed $ parseProcessIdentity $ decodeLenient ownLine
    rows <- lift (statusRows input.root) >>= except . first TreeStateUnread
    startedAt <- lift now
    let record child =
            Launched
                { name = input.name
                , supervisor = own
                , process = child
                , cwd = input.root
                , command = input.command
                , logPath = input.logFile
                , startedAt
                , tree = treeState rows
                , exited = Nothing
                }
    append $ TE.encodeUtf8 (headerLine HeaderLine {name = input.name, startedAt, supervisorPid = own.pid}) <> "\n"
    -- The record write's outcome rides in atStart, so the EXIT= line is
    -- appended before a failed write is raised.
    logged <-
        lift (runLogged run $ \child -> (child,) <$> writeState input.recordFile launchedCodec (record child))
            >>= except . first CommandNotStarted
    exitedAt <- lift now
    let code = programExitCode logged.exit
        (child, written) = logged.atStart
    soFar <- lift $ readBytes input.logFile
    append $ (if either (const False) endsInNewline soFar then "" else "\n") <> TE.encodeUtf8 (exitLine code) <> "\n"
    except $ first RecordUnwritable written
    let exited = Exited {at = exitedAt, code}
    lift (writeState input.recordFile launchedCodec (record child) {exited = Just exited})
        >>= except . first RecordUnwritable
    pure exited
  where
    run = LoggedRun {argv = input.command, directory = input.root, logFile = input.logFile}
    append bytes = lift (appendBytes input.logFile bytes) >>= except . first LogUnappendable


-- | What @wait@ needs.
data WaitInput = WaitInput
    { gate :: NamedGate
    -- ^ The gate.
    , pollSeconds :: Seconds
    -- ^ Between reads of the log.
    , bound :: Seconds
    -- ^ After this long still running, the wait reports and exits 4.
    }
    deriving stock (Eq, Show)


-- | The gate's liveness once it has ended or the bound has elapsed since
-- the wait began, with the log's tail: the record read once, then every
-- poll the supervisor's standing and the log whole, the last poll cut to
-- the bound so the wait ends on it. Answers a 'NamedGateRefusal' when no
-- record of the name exists, a 'GateError' for a file it could not use.
waitOn :: (Files :> es, Clock :> es) => WaitInput -> Eff es (Either GateError (Either NamedGateRefusal Waited))
waitOn input =
    runExceptT $
        readRecord input.gate.recordFile >>= \case
            Nothing -> pure $ Left $ NoSuchGate input.gate
            Just record -> do
                began <- lift now
                Right <$> go record began
  where
    -- One poll of the record's gate, from when the wait began: the
    -- standing, the log, the next step; a poll waits and reads again.
    go record began = do
        supervisorStanding <- lift $ standingOf record.supervisor
        reading <- readGate input.gate.recordFile supervisorStanding record
        moment <- lift now
        case nextWaitStep input.bound input.pollSeconds began moment reading.liveness of
            PollAfter duration -> lift (wait duration) >> go record began
            ReportNow ->
                pure
                    Waited
                        { name = record.name
                        , liveness = reading.liveness
                        , elapsed = elapsedSince record.startedAt moment
                        , logTail = Wait.logTail reading.text
                        }


-- | What @status@ needs.
newtype StatusInput = StatusInput
    { gatesDir :: FilePath
    -- ^ The records' directory ('gatesDirectory').
    }
    deriving stock (Eq, Show)


-- | Status: every record (a file named with 'recordExtension') one level
-- under the gates directory, in name order (as 'listEntries' lists
-- them), each with its liveness and its log's last line; no directory is
-- no gates; a record that does not decode stops the listing, naming the
-- record's path; a record gone between the listing and its read is left
-- out; a record whose log cannot be used (missing, unreadable, or
-- another launch's) is listed by its supervisor's standing and the exit
-- it holds, with an empty last line, never stopped on. A 'GateError' is
-- the directory or a record that could not be used.
status :: (Files :> es) => StatusInput -> Eff es (Either GateError GateStatusReport)
status input = runExceptT $ do
    listed <- lift $ listEntries input.gatesDir
    files <- case listed of
        Left failure
            | failure.problem == Missing -> pure []
            | otherwise -> throwE GateError {file = input.gatesDir, why = GatesUnlisted failure.problem}
        Right names -> pure [input.gatesDir </> name | name <- names, takeExtension name == recordExtension]
    gates <- catMaybes <$> traverse one files
    pure GateStatusReport {gates}
  where
    one file = readRecord file >>= traverse (line file)
    line file record = do
        supervisorStanding <- lift $ standingOf record.supervisor
        lift (runExceptT $ readGate file supervisorStanding record) >>= \case
            Right reading ->
                pure
                    GateStatusLine
                        { name = record.name
                        , liveness = reading.liveness
                        , lastLine = Wait.lastLine reading.text
                        }
            Left failure
                | logFault failure.why ->
                    pure
                        GateStatusLine
                            { name = record.name
                            , liveness = livenessWithoutLog supervisorStanding record.exited
                            , lastLine = ""
                            }
                | otherwise -> throwE failure


-- | The record's log, whole. Answers a 'NamedGateRefusal' when no record
-- of the name exists, a 'GateError' when the log could not be read.
gateLog :: (Files :> es) => NamedGate -> Eff es (Either GateError (Either NamedGateRefusal GateLogReport))
gateLog input =
    runExceptT $
        readRecord input.recordFile >>= \case
            Nothing -> pure $ Left $ NoSuchGate input
            Just record -> do
                bytes <- lift (readBytes record.logPath) >>= except . first (unreadable record)
                pure $ Right GateLogReport {name = record.name, logPath = record.logPath, text = decodeLenient bytes}
  where
    unreadable record failure =
        GateError
            { file = record.logPath
            , why = LogUnreadable LogUnreadableData {name = record.name, problem = failure.problem}
            }


-- | What @forget@ needs.
data ForgetInput = ForgetInput
    { gate :: NamedGate
    -- ^ The gate.
    , logFile :: FilePath
    -- ^ The log's path ('logPath'), for a log left behind with no record.
    }
    deriving stock (Eq, Show)


-- | Forget: refuse while the record's supervisor is live, or, with no
-- record, while the log's header names a live supervisor (one still
-- starting the gate, whose record is to come); else remove whatever is
-- there under the name (the record and its log, or the log alone when
-- no record exists), confirm each is gone, and say what was removed;
-- with neither there, refuse as no such gate. Answers a
-- 'NamedGateRefusal' or a 'GateError', else what was removed.
forget :: (Files :> es) => ForgetInput -> Eff es (Either GateError (Either NamedGateRefusal Forgotten))
forget input =
    runExceptT $
        readRecord input.gate.recordFile >>= \case
            Nothing ->
                lift (stillStartingOf input.gate.name input.logFile) >>= \case
                    Just starting -> pure $ Left $ StillStarting starting
                    Nothing -> do
                        there <- lift $ filterM pathExists [input.logFile]
                        if null there then pure $ Left $ NoSuchGate input.gate else Right <$> remove there
            Just record ->
                lift (standingOf record.supervisor) >>= \case
                    Live -> pure $ Left $ StillRunning $ running record
                    Gone -> Right <$> (remove =<< lift (filterM pathExists [input.gate.recordFile, record.logPath]))
  where
    running record = GateStillRunningData {name = input.gate.name, supervisor = record.supervisor}
    remove there = do
        lift $ mapM_ removeFile there
        remaining <- lift $ filterM pathExists there
        case remaining of
            [] -> pure Forgotten {name = input.gate.name, removed = there}
            file : _ -> throwE GateError {file, why = NotRemoved}
