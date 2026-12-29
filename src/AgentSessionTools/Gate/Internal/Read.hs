{- | Where a gate's files are, and the reads the gate commands share.
The reads go over 'Files': the record through its codec, the supervisor's
standing from its line of the process table, the log whole with the
liveness read from it (a vanished reading settled by the exit in the
record, which it reads once more), and whether a log's header names a
gate still starting (the supervisor it names live, read by pid).
-}
module AgentSessionTools.Gate.Internal.Read
    ( -- * Where the files are
      gatesDirectory
    , recordPath
    , logDirectory
    , logPath

      -- * The reads
    , GateReading (..)
    , readGate
    , readRecord
    , standingOf
    , stillStartingOf
    ) where

import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT, except)
import Data.Bifunctor (first)
import Data.Text (Text)
import Effectful (Eff, (:>))
import System.FilePath ((</>))

import Data.Text qualified as T

import AgentSessionTools.Files (FileFailure (..), Files, readBytes)
import AgentSessionTools.Gate.Failure
    ( GateError (..)
    , GateErrorKind (..)
    , GateStillStartingData
    , LogUnreadableData (..)
    )
import AgentSessionTools.Gate.Internal.Launch (stillStarting)
import AgentSessionTools.Gate.Internal.Run (HeaderLine (..), parseHeaderLine)
import AgentSessionTools.Gate.Internal.Wait (livenessFromExited, livenessOf, pidStanding, standing)
import AgentSessionTools.Gate.Types
    ( GateName (unGateName)
    , Launched (..)
    , Liveness (..)
    , ProcessStanding
    , launchedCodec
    , recordExtension
    )
import AgentSessionTools.Process.Identity (ProcessIdentity (..), procStatPath)
import AgentSessionTools.Profile (LogDir (..), ProfileName (..))
import AgentSessionTools.State (StateDir, StateFailure (..), checkoutKey, readState, stateFilePath)
import AgentSessionTools.Text (decodeLenient, firstLine)


-- | Where a checkout's gate records live: @gates/@ under the state dir.
gatesDirectory :: StateDir -> FilePath
gatesDirectory stateDir = stateFilePath stateDir "gates"


-- | A gate's record: @gates/\<name\>.json@ under the state dir.
recordPath :: StateDir -> GateName -> FilePath
recordPath stateDir name = gatesDirectory stateDir </> T.unpack name.unGateName <> recordExtension


-- | Where a checkout's gate logs live: the profile's @[gate] log-dir@
-- plus @agent-session-tools/\<profile\>/\<checkout-key\>/@; the
-- checkout key is 'checkoutKey' of the root, the same key the state dir
-- uses. From a @[gate] log-dir@ of @/tmp@, the profile @example@ and
-- the root @/srv/example-repo@ it is
-- @/tmp/agent-session-tools/example/-srv-example-repo@.
logDirectory :: LogDir -> ProfileName -> FilePath -> FilePath
logDirectory logDir profile root =
    logDir.unLogDir </> "agent-session-tools" </> T.unpack profile.unProfileName </> checkoutKey root


-- | A gate's log: @\<name\>.log@ under 'logDirectory'. From a @[gate]
-- log-dir@ of @/tmp@, the profile @example@, the root
-- @/srv/example-repo@ and the gate @build@ it is
-- @/tmp/agent-session-tools/example/-srv-example-repo/build.log@.
logPath :: LogDir -> ProfileName -> FilePath -> GateName -> FilePath
logPath logDir profile root name =
    logDirectory logDir profile root </> T.unpack name.unGateName <> ".log"


-- | What a read of a gate's log found.
data GateReading = GateReading
    { liveness :: Liveness
    -- ^ The gate's state.
    , text :: Text
    -- ^ The log, whole.
    }


-- | The log whole, then the liveness from it and the supervisor's
-- standing. The caller reads the standing before the log: when the
-- supervisor was already gone at the standing's read, the log read after
-- it holds every line that supervisor wrote. A supervisor live at the standing's read and gone by the log's has
-- appended @EXIT=@ too, and the log decides. A reading with the
-- supervisor gone and no @EXIT=@ line reads the record at the path once
-- more: the exit the supervisor wrote there decides, and only a record
-- with none is vanished.
readGate
    :: (Files :> es) => FilePath -> ProcessStanding -> Launched -> ExceptT GateError (Eff es) GateReading
readGate recordFile supervisorStanding record = do
    bytes <- lift (readBytes record.logPath) >>= except . first unreadable
    let text = decodeLenient bytes
    liveness <-
        except $
            first (\why -> GateError {file = record.logPath, why}) $
                livenessOf record.name record.supervisor.pid supervisorStanding text
    settled <- case liveness of
        Vanished -> livenessFromExited . (>>= (.exited)) <$> readRecord recordFile
        other -> pure other
    pure GateReading {liveness = settled, text}
  where
    unreadable failure =
        GateError
            { file = record.logPath
            , why = LogUnreadable LogUnreadableData {name = record.name, problem = failure.problem}
            }


-- | The record at the path, 'Nothing' when there is none; one that
-- cannot be used stops the command, naming the record's path.
readRecord :: (Files :> es) => FilePath -> ExceptT GateError (Eff es) (Maybe Launched)
readRecord file =
    lift (readState file launchedCodec)
        >>= except . first (\failure -> GateError {file, why = RecordUnreadable failure.problem})


-- | Whether the identity names a live process: its line of the process
-- table (@\/proc\/\<pid\>\/stat@), read and its start ticks compared with
-- the identity's.
standingOf :: (Files :> es) => ProcessIdentity -> Eff es ProcessStanding
standingOf identity = standing identity <$> readBytes (procStatPath identity.pid)


-- | The gate the log at the path is still starting, if it is: its
-- header's supervisor, read from the process table by pid, is live. With
-- no log, no header or a gone supervisor, the answer is 'Nothing'.
-- @launch@ and @forget@ each make this read once no record has refused
-- them, before either touches the log. At that point either the record
-- file is missing, or it holds an earlier launch's record: a live
-- supervisor has not yet written its own.
stillStartingOf :: (Files :> es) => GateName -> FilePath -> Eff es (Maybe GateStillStartingData)
stillStartingOf name logFile = do
    logBytes <- readBytes logFile
    case parseHeaderLine . firstLine . decodeLenient =<< either (const Nothing) Just logBytes of
        Nothing -> pure Nothing
        Just header ->
            stillStarting name header.supervisorPid . pidStanding
                <$> readBytes (procStatPath header.supervisorPid)
