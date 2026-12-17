{- | Where a gate's files are, and the reads every gate command shares,
over 'Files': the record through its codec, the supervisor's standing
from its line of the process table, and the log whole with the
liveness read from it. The commands are in "AgentSessionTools.Gate",
which re-exports the paths.
-}
module AgentSessionTools.Gate.Internal.Read
    ( -- * Where the files are
      gatesDirectory
    , recordPath
    , logPath

      -- * The reads
    , GateReading (..)
    , readGate
    , readRecord
    , standingOf
    , decode
    ) where

import Control.Monad.Trans.Class (lift)
import Control.Monad.Trans.Except (ExceptT, except)
import Data.Bifunctor (first)
import Data.ByteString (ByteString)
import Data.Text (Text)
import Effectful (Eff, (:>))
import System.FilePath ((</>))

import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Data.Text.Encoding.Error qualified as TE

import AgentSessionTools.Files (FileFailure (..), Files, readBytes)
import AgentSessionTools.Gate.Failure (GateError (..), GateErrorKind (..), LogUnreadableData (..))
import AgentSessionTools.Gate.Internal.Wait (livenessFromExited, livenessOf, standing)
import AgentSessionTools.Gate.Types
    ( GateName (unGateName)
    , Launched (..)
    , Liveness (..)
    , ProcessStanding
    , launchedCodec
    )
import AgentSessionTools.Process (ProcessIdentity (..), procStatPath)
import AgentSessionTools.Profile (LogDir (..), ProfileName (..))
import AgentSessionTools.State (StateDir, StateFailure (..), checkoutKey, readState, stateFilePath)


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


-- | What a read of a gate's log found.
data GateReading = GateReading
    { liveness :: Liveness
    -- ^ The gate's state.
    , text :: Text
    -- ^ The log, whole.
    }


-- | The log whole, then the liveness from it and the supervisor's
-- standing; the caller reads the standing first, so a supervisor that
-- appended @EXIT=@ and exited between the two reads is read from the
-- log, and one gone before the log read has written its last line
-- already. A reading with the supervisor gone and no @EXIT=@ line reads
-- the record at the path once more: the exit the supervisor wrote there
-- decides, and only a record with none is vanished.
readGate
    :: (Files :> es) => FilePath -> ProcessStanding -> Launched -> ExceptT GateError (Eff es) GateReading
readGate recordFile supervisorStanding record = do
    bytes <- lift (readBytes record.logPath) >>= except . first unreadable
    let text = decode bytes
    liveness <-
        except $
            first (GateError record.logPath) $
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
