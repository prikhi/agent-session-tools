{- | Why a @gate@ command stops: why @launch@ and the commands given
@NAME@ (@wait@, @log@, @forget@) refuse, why a gate command could not
read, list, remove, start or wait for a file (which kinds are the log's
fault alone), and why the supervisor (@gate run@) could not run the
command to its end, each with the exit function beside it; and the next
commands a stop line names, whole (@gate wait@, @status@ and @forget@
under the profile the run named; @ps@). The types the sums carry are
"AgentSessionTools.Gate.Types". A @\<Thing\>Failure@ carries the path
and why; a @\<Thing\>Problem@ is the why alone, so a sum that carries a
Problem names the file beside it.
-}
module AgentSessionTools.Gate.Failure
    ( -- * Refusals
      LaunchRefusal (..)
    , GateStillRunningData (..)
    , GateStillStartingData (..)
    , launchRefusalExit
    , NamedGateRefusal (..)
    , namedGateRefusalExit

      -- * Errors
    , GateError (..)
    , GateErrorKind (..)
    , LogUnreadableData (..)
    , RecordNotWrittenData (..)
    , logFault
    , gateErrorExit
    , SupervisorError (..)
    , supervisorErrorExit

      -- * Next commands
    , gateWaitNext
    , gateStatusNext
    , gateForgetNext
    , psNext
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure, FileProblem)
import AgentSessionTools.Gate.Types (GateName (unGateName), NamedGate, ProcessStanding)
import AgentSessionTools.Git (GitFailure)
import AgentSessionTools.GitHub.Types (NextCommand (..), Seconds)
import AgentSessionTools.Process (Pid, ProcessFailure, ProcessIdentity)
import AgentSessionTools.Profile (ProfileName (..))
import AgentSessionTools.State (StateFailure, StateProblem)


-- | Why @gate launch@ refused.
data LaunchRefusal
    = -- | A record of that name has a live supervisor.
      GateStillRunning GateStillRunningData
    | -- | The log's header names a supervisor that is live and has not
      -- written its record (none is there, or an earlier launch's is):
      -- it is still starting the gate.
      GateStillStarting GateStillStartingData
    deriving stock (Eq, Show)


-- | The running gate @launch@ found.
data GateStillRunningData = GateStillRunningData
    { name :: GateName
    -- ^ The gate's name.
    , supervisor :: ProcessIdentity
    -- ^ Its supervisor, the process found live.
    }
    deriving stock (Eq, Show)


-- | The starting gate @launch@ found: a log whose header names a live
-- supervisor that has not written its record yet.
data GateStillStartingData = GateStillStartingData
    { name :: GateName
    -- ^ The gate's name.
    , supervisor :: Pid
    -- ^ The supervisor the log's header names, found live; the header
    -- carries no start ticks, so the pid alone.
    }
    deriving stock (Eq, Show)


-- | A launch refused is refused.
launchRefusalExit :: LaunchRefusal -> Exit
launchRefusalExit _ = Refused


-- | Why a command given @NAME@ (@wait@, @log@, @forget@) refused.
data NamedGateRefusal
    = -- | No record of that name: the gate, with the record path that
      -- was read.
      NoSuchGate NamedGate
    | -- | @forget@ on a gate whose supervisor is live: the same running
      -- gate 'GateStillRunning' names for @launch@.
      StillRunning GateStillRunningData
    | -- | @forget@ on a log whose header names a live supervisor that has
      -- not written its record yet: the same starting gate
      -- 'GateStillStarting' names for @launch@; its record is to come.
      StillStarting GateStillStartingData
    deriving stock (Eq, Show)


-- | A refusal of a command given @NAME@ is refused.
namedGateRefusalExit :: NamedGateRefusal -> Exit
namedGateRefusalExit _ = Refused


-- | Why a gate command could not read, list, remove, start or wait for a
-- file.
data GateError = GateError
    { file :: FilePath
    -- ^ The file: a record, a log, the gates directory, or the
    -- supervisor's program; the path the kind's Problem lacks.
    , why :: GateErrorKind
    -- ^ Why it could not be used.
    }
    deriving stock (Eq, Show)


-- | Why the file could not be used.
data GateErrorKind
    = -- | The record is there but could not be read or decoded: why.
      RecordUnreadable StateProblem
    | -- | The log could not be read: whose, and why.
      LogUnreadable LogUnreadableData
    | -- | The log's header names another supervisor than the record does,
      -- or there is no header: whose.
      LogNotThisLaunch GateName
    | -- | The gates directory could not be listed: why.
      GatesUnlisted FileProblem
    | -- | The file is still there after its removal.
      NotRemoved
    | -- | The supervisor could not be started: why.
      SupervisorNotStarted ProcessFailure
    | -- | The supervisor wrote no record: it exited first, or the bound
      -- elapsed while it ran.
      RecordNotWritten RecordNotWrittenData
    deriving stock (Eq, Show)


-- | A log that could not be read: whose, and why.
data LogUnreadableData = LogUnreadableData
    { name :: GateName
    -- ^ The gate whose log it is.
    , problem :: FileProblem
    -- ^ Why it could not be read.
    }
    deriving stock (Eq, Show)


-- | A supervisor that wrote no record: which, whether it still runs, how
-- long @launch@ waited, and what its log ends with.
data RecordNotWrittenData = RecordNotWrittenData
    { supervisor :: ProcessIdentity
    -- ^ The supervisor @launch@ started.
    , standing :: ProcessStanding
    -- ^ Whether it was running when @launch@ gave up.
    , waited :: Seconds
    -- ^ How long @launch@ waited for the record.
    , logTail :: [Text]
    -- ^ The last 'AgentSessionTools.Gate.Types.tailLength' lines of the
    -- log, where a supervisor that stopped says why.
    }
    deriving stock (Eq, Show)


-- | Whether the kind is the log's fault alone (it could not be read, or
-- it is another launch's), which a listing lists around rather than
-- stops on.
logFault :: GateErrorKind -> Bool
logFault = \case
    RecordUnreadable _ -> False
    LogUnreadable _ -> True
    LogNotThisLaunch _ -> True
    GatesUnlisted _ -> False
    NotRemoved -> False
    SupervisorNotStarted _ -> False
    RecordNotWritten _ -> False


-- | A file still there after its removal is a write whose read-back
-- differs from the plan; every other kind is a file the tool could not
-- read, list, start or wait for.
gateErrorExit :: GateError -> Exit
gateErrorExit failure = case failure.why of
    RecordUnreadable _ -> Unreachable
    LogUnreadable _ -> Unreachable
    LogNotThisLaunch _ -> Unreachable
    GatesUnlisted _ -> Unreachable
    NotRemoved -> ReadBackDiffers
    SupervisorNotStarted _ -> Unreachable
    RecordNotWritten _ -> Unreachable


-- | Why the supervisor could not run the command to its end.
data SupervisorError
    = -- | Its own line of the process table could not be read: the
      -- file and why.
      OwnLineUnread FileFailure
    | -- | Its own line of the process table does not parse: what the
      -- parser refused.
      OwnLineUnparsed Text
    | -- | The tree state could not be read.
      TreeStateUnread GitFailure
    | -- | The log could not be appended to: the header, or the @EXIT=@
      -- line.
      LogUnappendable FileFailure
    | -- | The command could not be started.
      CommandNotStarted ProcessFailure
    | -- | The record could not be written.
      RecordUnwritable StateFailure
    deriving stock (Eq, Show)


-- | A supervisor error is a file or a program the tool could not reach.
supervisorErrorExit :: SupervisorError -> Exit
supervisorErrorExit = \case
    OwnLineUnread _ -> Unreachable
    OwnLineUnparsed _ -> Unreachable
    TreeStateUnread _ -> Unreachable
    LogUnappendable _ -> Unreachable
    CommandNotStarted _ -> Unreachable
    RecordUnwritable _ -> Unreachable


-- | Wait on the gate: @agent-session-tools gate wait NAME@, under the
-- profile when one was named.
gateWaitNext :: Maybe ProfileName -> GateName -> NextCommand
gateWaitNext profile name = gateCommandNext profile ["wait", name.unGateName]


-- | List the gates: @agent-session-tools gate status@, under the profile
-- when one was named.
gateStatusNext :: Maybe ProfileName -> NextCommand
gateStatusNext profile = gateCommandNext profile ["status"]


-- | Forget the gate: @agent-session-tools gate forget NAME@, under the
-- profile when one was named.
gateForgetNext :: Maybe ProfileName -> GateName -> NextCommand
gateForgetNext profile name = gateCommandNext profile ["forget", name.unGateName]


-- | List the processes under the checkout: @agent-session-tools ps@.
psNext :: NextCommand
psNext = NextCommand "agent-session-tools ps"


-- | A gate command as the agent runs it: the tool, @--profile NAME@ when
-- the run named one (the state dir is the profile's, so the next
-- command must name the same one), @gate@ and the words. From the
-- profile @example@ and the words @wait build@ it is
-- @agent-session-tools --profile example gate wait build@.
gateCommandNext :: Maybe ProfileName -> [Text] -> NextCommand
gateCommandNext profile words' =
    NextCommand $
        T.unwords $
            ["agent-session-tools"]
                <> maybe [] (\named -> ["--profile", named.unProfileName]) profile
                <> ["gate"]
                <> words'
