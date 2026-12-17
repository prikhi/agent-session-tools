{- | What @gate launch@ decides: the supervisor's argv, whether a record
of the name refuses the launch, and the next step while it waits for
the record the supervisor writes. Pure; the reads and the start are in
"AgentSessionTools.Gate".
-}
module AgentSessionTools.Gate.Internal.Launch
    ( supervisorArgv
    , launchRefusal
    , startingRefusal
    , RecordWaitNext (..)
    , recordWaitStep
    , recordPollInterval
    ) where

import Data.Time (NominalDiffTime, UTCTime, diffUTCTime)

import Data.Text qualified as T

import AgentSessionTools.Gate.Failure (GateStillRunningData (..), GateStillStartingData (..), LaunchRefusal (..))
import AgentSessionTools.Gate.Types (GateName (unGateName), Launched (..), ProcessStanding (..))
import AgentSessionTools.GitHub.Types (Seconds (..))
import AgentSessionTools.Process (Argv (..), Pid, ProcessIdentity)
import AgentSessionTools.Profile (ProfileName (..))


-- | The supervisor's argv: this executable by its own path, the profile
-- when one was named, then @gate run NAME -- CMD ARGS...@. From
-- @\/opt\/bin\/agent-session-tools@, profile @example@, gate @build@ and
-- the command @make check@ the argv is that path with the arguments
-- @--profile example gate run build -- make check@.
supervisorArgv :: FilePath -> Maybe ProfileName -> GateName -> Argv -> Argv
supervisorArgv executable profile name command =
    Argv
        { program = executable
        , arguments =
            maybe [] (\named -> ["--profile", named.unProfileName]) profile
                <> ["gate", "run", name.unGateName, "--", T.pack command.program]
                <> command.arguments
        }


-- | Why the record of the name refuses a launch, if it does: its
-- supervisor is live. A record whose supervisor is gone (the gate ended,
-- or vanished) refuses nothing and is replaced.
launchRefusal :: Launched -> ProcessStanding -> Maybe LaunchRefusal
launchRefusal record = \case
    Live -> Just $ GateStillRunning GateStillRunningData {name = record.name, supervisor = record.supervisor}
    Gone -> Nothing


-- | Why a log left with no record refuses a launch, if it does: the
-- supervisor its header names is live, so it is still starting the gate
-- and will write the record. A gone one refuses nothing: the log is
-- replaced.
startingRefusal :: GateName -> Pid -> ProcessStanding -> Maybe LaunchRefusal
startingRefusal name supervisor = \case
    Live -> Just $ GateStillStarting GateStillStartingData {name, supervisor}
    Gone -> Nothing


-- | What @launch@ does after a read while it waits for the record.
data RecordWaitNext
    = -- | The supervisor wrote its record: the launch is done.
      RecordFound Launched
    | -- | No record yet, the supervisor live, the bound not reached: wait
      -- the poll interval and read again.
      PollRecordAgain
    | -- | No record, and none will come: the supervisor is gone, or the
      -- bound elapsed while it ran.
      GiveUp
    deriving stock (Eq, Show)


-- | The next step, the first clause that fits winning: a record whose
-- supervisor is the one @launch@ started is found (a record of the same
-- name from an earlier launch is not); the supervisor gone gives up; the
-- bound elapsed gives up; else poll again. From the started identity,
-- a bound of 540 s, a wait begun at 08:00:00, now 08:00:01, the
-- supervisor live and an old launch's record the step is to poll again.
recordWaitStep
    :: ProcessIdentity -> Seconds -> UTCTime -> UTCTime -> ProcessStanding -> Maybe Launched -> RecordWaitNext
recordWaitStep started bound began now supervisorStanding record
    | Just found <- record, found.supervisor == started = RecordFound found
    | supervisorStanding == Gone = GiveUp
    | diffUTCTime now began >= fromIntegral bound.unSeconds = GiveUp
    | otherwise = PollRecordAgain


-- | How long @launch@ waits between reads for the record: a fifth of a
-- second, short against the supervisor's work before it writes (a
-- @git status@ and a start) and long enough that a wait of the bound
-- reads the disk a few thousand times, not a million.
recordPollInterval :: NominalDiffTime
recordPollInterval = 0.2
