{- | @agent-session-tools gate@: a build or test command started detached
from the session and waited on by its log. @launch@ starts the
supervisor (@gate run@, this same executable) in its own session and
waits, bounded, for the record it writes; the supervisor writes the
log's header, runs the command with its output appended to the log,
writes the record, waits, ends the log with @EXIT=\<code\>@ and writes
the exit into the record; @wait@ polls the log whole until its last line
is that or the supervisor is gone, under a bound; @status@ lists every
record with its liveness; @log@ prints the log whole; @forget@ removes a
record that is not running, and its log. A process is the gate's only
when its line of the process table carries the start ticks the record
holds. Every read and write goes through the effects, every wait
through 'Clock'. The types, the reports and the exit functions are
"AgentSessionTools.Gate.Types", re-exported here.
-}
module AgentSessionTools.Gate
    ( -- * The types and the reports
      GateName (unGateName)
    , parseGateName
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
    , GateStatus (..)
    , GateStatusReport (..)
    , gateStatusExit
    , GateLog (..)
    , gateLogExit
    , Forgotten (..)
    , forgottenExit
    , LaunchRefusal (..)
    , GateStillRunningData (..)
    , launchRefusalExit
    , NamedGateRefusal (..)
    , namedGateRefusalExit
    , GateError (..)
    , GateErrorKind (..)
    , RecordNotWrittenData (..)
    , gateErrorExit
    , SupervisorError (..)
    , supervisorErrorExit
    , gateWaitNext
    , gateStatusNext

      -- * Where the files are
    , gatesDirectory
    , recordPath
    , logPath
    , supervisorArgv

      -- * The commands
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
    , forget
    ) where

import Control.Monad (filterM, when)
import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT, except, runExceptT, throwE)
import Data.Bifunctor (first)
import Data.ByteString (ByteString)
import Data.Maybe (catMaybes)
import Data.Text (Text)
import Data.Time (UTCTime)
import Effectful (Eff, (:>))
import System.FilePath (takeDirectory, takeExtension, (</>))

import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Data.Text.Encoding.Error qualified as TE

import AgentSessionTools.Clock (Clock, now, wait)
import AgentSessionTools.Files
    ( FileFailure (..)
    , FileProblem (..)
    , Files
    , appendBytes
    , describeFileFailure
    , listFiles
    , pathExists
    , readBytes
    , removeFile
    )
import AgentSessionTools.Gate.Internal.Launch
    ( RecordWaitNext (..)
    , launchRefusal
    , recordPollInterval
    , recordWaitStep
    , supervisorArgv
    )
import AgentSessionTools.Gate.Internal.Run (HeaderLine (..), endsInNewline, exitLine, headerLine, treeState)
import AgentSessionTools.Gate.Internal.Wait
    ( WaitNext (..)
    , elapsedSince
    , lastLine
    , livenessOf
    , logTail
    , nextWaitStep
    , standing
    )
import AgentSessionTools.Gate.Types
    ( Exited (..)
    , Forgotten (..)
    , GateError (..)
    , GateErrorKind (..)
    , GateLog (..)
    , GateName (unGateName)
    , GateStatus (..)
    , GateStatusReport (..)
    , GateStillRunningData (..)
    , LaunchRefusal (..)
    , Launched (..)
    , Liveness (..)
    , NamedGateRefusal (..)
    , ProcessStanding (..)
    , RecordNotWrittenData (..)
    , SupervisorError (..)
    , TreeState (..)
    , Waited (..)
    , exitedExit
    , forgottenExit
    , gateErrorExit
    , gateLogExit
    , gateStatusExit
    , gateStatusNext
    , gateWaitNext
    , launchRefusalExit
    , launchedCodec
    , launchedExit
    , namedGateRefusalExit
    , parseGateName
    , supervisorErrorExit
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
    , procStatPath
    , programExitCode
    , runLogged
    , startDetached
    )
import AgentSessionTools.Profile (LogDir (..), ProfileName (..))
import AgentSessionTools.State (StateDir, StateFailure (..), checkoutKey, readState, stateFilePath, writeState)


-- | Where a checkout's gate records live: @gates/@ under the state dir.
gatesDirectory :: StateDir -> FilePath
gatesDirectory stateDir = stateFilePath stateDir "gates"


-- | A gate's record: @gates/\<name\>.json@ under the state dir.
recordPath :: StateDir -> GateName -> FilePath
recordPath stateDir name = gatesDirectory stateDir </> T.unpack name.unGateName <> ".json"


-- | A gate's log:
-- @\<log-dir\>/agent-session-tools/\<profile\>/\<checkout-key\>/\<name\>.log@,
-- the key the state dir's own. From log dir @/tmp@, profile @example@,
-- root @/srv/example-repo@ and gate @build@ it is
-- @/tmp/agent-session-tools/example/-srv-example-repo/build.log@.
logPath :: LogDir -> ProfileName -> FilePath -> GateName -> FilePath
logPath logDir profile root name =
    logDir.unLogDir
        </> "agent-session-tools"
        </> T.unpack profile.unProfileName
        </> checkoutKey root
        </> T.unpack name.unGateName
            <> ".log"


-- | What @launch@ needs.
data LaunchInput = LaunchInput
    { name :: GateName
    -- ^ The gate's name.
    , supervisor :: Argv
    -- ^ The supervisor's argv ('supervisorArgv').
    , recordFile :: FilePath
    -- ^ The record's path ('recordPath').
    , logFile :: FilePath
    -- ^ The log's path ('logPath').
    , bound :: Seconds
    -- ^ How long to wait for the record.
    }
    deriving stock (Eq, Show)


-- | Launch: refuse when the record's supervisor is live; remove the old
-- log and confirm it is gone; start the supervisor detached; wait,
-- bounded, for the record whose supervisor is the one started. The old
-- record stays until the supervisor replaces it, so @status@ keeps its
-- tail meanwhile.
launch
    :: (Files :> es, Process :> es, Clock :> es)
    => LaunchInput -> Eff es (Either GateError (Either LaunchRefusal Launched))
launch input = runExceptT $ do
    old <- readRecord input.recordFile
    refusal <- case old of
        Nothing -> pure Nothing
        Just record -> launchRefusal record <$> lift (standingOf record.supervisor)
    case refusal of
        Just refused -> pure $ Left refused
        Nothing -> do
            lift $ removeFile input.logFile
            stillThere <- lift $ pathExists input.logFile
            when stillThere $ throwE GateError {file = input.logFile, why = NotRemoved}
            started <- lift (startDetached input.supervisor input.logFile) >>= except . first notStarted
            began <- lift now
            Right <$> awaitRecord input started began
  where
    notStarted failure = GateError {file = input.supervisor.program, why = SupervisorNotStarted failure}


-- | Poll for the started supervisor's record every 'recordPollInterval'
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
                                    , logTail = either (const []) (logTail . decode) logBytes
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


-- | Supervise: read the own identity and the tree state, write the log's
-- header, run the command with its output appended to the log and write
-- the record once it runs, wait, append the @EXIT=@ line on a fresh
-- line, write the exit into the record. The @EXIT=@ line is appended
-- even when the record could not be written, so the log stays whole.
supervise
    :: (Files :> es, Process :> es, Git :> es, Clock :> es, Log :> es)
    => SuperviseInput -> Eff es (Either SupervisorError Exited)
supervise input = runExceptT $ do
    ownLine <- lift (readBytes ownProcStatPath) >>= except . first (OwnIdentityUnread . describeFileFailure)
    own <- except $ first OwnIdentityUnread $ parseProcessIdentity $ decode ownLine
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
    append $ TE.encodeUtf8 (headerLine HeaderLine {name = input.name, startedAt, supervisor = own.pid}) <> "\n"
    logged <-
        lift (runLogged run $ \child -> (child,) <$> writeState input.recordFile launchedCodec (record child))
            >>= except . first CommandNotStarted
    at <- lift now
    let code = programExitCode logged.exit
        (child, written) = logged.atStart
    soFar <- lift $ readBytes input.logFile
    append $ (if either (const False) endsInNewline soFar then "" else "\n") <> TE.encodeUtf8 (exitLine code) <> "\n"
    except $ first RecordUnwritable written
    let exited = Exited {at, code}
    lift (writeState input.recordFile launchedCodec (record child) {exited = Just exited})
        >>= except . first RecordUnwritable
    pure exited
  where
    run = LoggedRun {argv = input.command, directory = input.root, logFile = input.logFile}
    append bytes = lift (appendBytes input.logFile bytes) >>= except . first LogUnappendable


-- | A gate named on the command line, and where its record is.
data NamedGate = NamedGate
    { name :: GateName
    -- ^ The gate's name.
    , recordFile :: FilePath
    -- ^ The record's path ('recordPath').
    }
    deriving stock (Eq, Show)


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


-- | Wait: read the record once; then, every poll, read the supervisor's
-- standing and the log whole and decide the liveness; report when the
-- gate has ended or the bound has elapsed since the wait began, the last
-- poll cut to the bound so the wait ends on it.
waitOn :: (Files :> es, Clock :> es) => WaitInput -> Eff es (Either GateError (Either NamedGateRefusal Waited))
waitOn input =
    runExceptT $
        readRecord input.gate.recordFile >>= \case
            Nothing -> pure $ Left $ NoSuchGate input.gate.name
            Just record -> do
                began <- lift now
                let go = do
                        reading <- readGate record
                        moment <- lift now
                        case nextWaitStep input.bound input.pollSeconds began moment reading.liveness of
                            PollAfter duration -> lift (wait duration) >> go
                            ReportNow ->
                                pure
                                    Waited
                                        { name = record.name
                                        , liveness = reading.liveness
                                        , elapsed = elapsedSince record.startedAt moment
                                        , logTail = logTail reading.text
                                        }
                Right <$> go


-- | What @status@ needs.
newtype StatusInput = StatusInput
    { gatesDir :: FilePath
    -- ^ The records' directory ('gatesDirectory').
    }
    deriving stock (Eq, Show)


-- | Status: every @.json@ record at the top of the gates directory, in
-- name order, each with its liveness and its log's last line; no
-- directory is no gates; a record that does not decode stops the
-- listing by name; a record gone between the listing and its read is
-- left out.
status :: (Files :> es) => StatusInput -> Eff es (Either GateError GateStatusReport)
status input = runExceptT $ do
    listed <- lift $ listFiles input.gatesDir
    files <- case listed of
        Left failure
            | failure.problem == Missing -> pure []
            | otherwise -> throwE GateError {file = input.gatesDir, why = GatesUnlisted failure.problem}
        Right relative ->
            pure [input.gatesDir </> path | path <- relative, takeExtension path == ".json", takeDirectory path == "."]
    gates <- catMaybes <$> traverse one files
    pure GateStatusReport {gates}
  where
    one file =
        readRecord file
            >>= traverse
                ( \record -> do
                    reading <- readGate record
                    pure GateStatus {name = record.name, liveness = reading.liveness, lastLine = lastLine reading.text}
                )


-- | Log: the record's log, whole.
gateLog :: (Files :> es) => NamedGate -> Eff es (Either GateError (Either NamedGateRefusal GateLog))
gateLog input =
    runExceptT $
        readRecord input.recordFile >>= \case
            Nothing -> pure $ Left $ NoSuchGate input.name
            Just record -> do
                bytes <- lift (readBytes record.logPath) >>= except . first (unreadable record.logPath)
                pure $ Right GateLog {name = record.name, logPath = record.logPath, text = decode bytes}
  where
    unreadable path failure = GateError {file = path, why = LogUnreadable failure.problem}


-- | Forget: refuse while the record's supervisor is live; else remove
-- the record and the log, confirm each is gone, and say what was
-- removed.
forget :: (Files :> es) => NamedGate -> Eff es (Either GateError (Either NamedGateRefusal Forgotten))
forget input =
    runExceptT $
        readRecord input.recordFile >>= \case
            Nothing -> pure $ Left $ NoSuchGate input.name
            Just record ->
                lift (standingOf record.supervisor) >>= \case
                    Live -> pure $ Left $ StillRunning input.name
                    Gone -> do
                        there <- lift $ filterM pathExists [input.recordFile, record.logPath]
                        lift $ mapM_ removeFile there
                        remaining <- lift $ filterM pathExists there
                        case remaining of
                            [] -> pure $ Right Forgotten {name = input.name, removed = there}
                            file : _ -> throwE GateError {file, why = NotRemoved}


-- | What a read of a gate's log found.
data GateReading = GateReading
    { liveness :: Liveness
    -- ^ The gate's state.
    , text :: Text
    -- ^ The log, whole.
    }


-- | The supervisor's standing, then the log whole, then the liveness
-- from both; the standing is read first, so a supervisor that appended
-- @EXIT=@ and exited between the two reads is read from the log, and
-- one gone before the log read has written its last line already.
readGate :: (Files :> es) => Launched -> ExceptT GateError (Eff es) GateReading
readGate record = do
    supervisorStanding <- lift $ standingOf record.supervisor
    bytes <- lift (readBytes record.logPath) >>= except . first unreadable
    let text = decode bytes
    liveness <- except $ first (GateError record.logPath) $ livenessOf record.supervisor.pid supervisorStanding text
    pure GateReading {liveness, text}
  where
    unreadable failure = GateError {file = record.logPath, why = LogUnreadable failure.problem}


-- | The record at the path, 'Nothing' when there is none; one that
-- cannot be used stops the command by name.
readRecord :: (Files :> es) => FilePath -> ExceptT GateError (Eff es) (Maybe Launched)
readRecord file =
    lift (readState file launchedCodec)
        >>= except . first (\failure -> GateError {file, why = RecordUnreadable failure.problem})


-- | Whether the identity names a live process: its line of the process
-- table, read and compared.
standingOf :: (Files :> es) => ProcessIdentity -> Eff es ProcessStanding
standingOf identity = standing identity <$> readBytes (procStatPath identity.pid)


-- | Bytes as text, an invalid sequence replaced.
decode :: ByteString -> Text
decode = TE.decodeUtf8With TE.lenientDecode
