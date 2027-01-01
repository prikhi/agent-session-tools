{- | What @gate wait@ and @gate status@ decide from what they read:
whether an identity names a live process, from its line of the process
table (by identity, or by pid alone for a log's header); a gate's
liveness, from the supervisor's standing and the log's header and last
line, or from the record's exit when the log has no @EXIT@ line or
cannot be used; the log's tail and last line; the seconds elapsed; and
whether a wait polls again or reports. Pure; the shared reads are in
"AgentSessionTools.Gate.Internal.Read".
-}
module AgentSessionTools.Gate.Internal.Wait
    ( standing
    , pidStanding
    , livenessOf
    , livenessFromExited
    , livenessWithoutLog
    , lastLine
    , logTail
    , elapsedSince
    , WaitNext (..)
    , nextWaitStep
    ) where

import Data.ByteString (ByteString)
import Data.Text (Text)
import Data.Time (NominalDiffTime, UTCTime, diffUTCTime)

import Data.Text qualified as T

import AgentSessionTools.Files (FileFailure)
import AgentSessionTools.Gate.Failure (GateErrorKind (..))
import AgentSessionTools.Gate.Internal.Run (HeaderLine (..), parseExitLine, parseHeaderLine)
import AgentSessionTools.Gate.Types (Exited (..), GateName, Liveness (..), ProcessStanding (..), tailLength)
import AgentSessionTools.GitHub.Types (Seconds (..), parseNonZeroExit)
import AgentSessionTools.Process.Identity (Pid, ProcessIdentity (..), parseProcessIdentity, startTicksField)
import AgentSessionTools.Text (decodeLenient, firstLine, lastLines)


-- | Whether the identity names a live process, from the read of its
-- line of the process table: live when the line is there and its start
-- ticks are the identity's; gone when the read failed (no such process),
-- the ticks differ (the pid was reused) or the line does not parse. From
-- ticks 12345 and a line whose field 22 is @12345@ the process is live.
standing :: ProcessIdentity -> Either FileFailure ByteString -> ProcessStanding
standing identity = \case
    Right line
        | startTicksField (decodeLenient line) == Right identity.startTicks -> Live
    _ -> Gone


-- | Whether a pid alone names a live process, from the read of its line
-- of the process table: live when the line is there and parses; gone
-- when the read failed or the line does not parse. A reused pid reads
-- as live, since there are no start ticks to compare: the log's header
-- carries the supervisor's pid alone. From a line whose field 1 is @7@
-- and field 22 @12345@ the process is live.
pidStanding :: Either FileFailure ByteString -> ProcessStanding
pidStanding = \case
    Right line
        | Right _ <- parseProcessIdentity (decodeLenient line) -> Live
    _ -> Gone


-- | A gate's liveness from the log and the supervisor's standing, the
-- first clause that fits winning: a log whose header is missing or names
-- another supervisor pid is not this launch's (the gate named); a last
-- line @EXIT=\<n\>@ with a nonzero n is failed with n; @EXIT=0@ is
-- passed; no @EXIT=@ line with the supervisor live is running, and with
-- it gone, vanished.
-- From supervisor 7 live and a log of the header for pid 7, @hello@ and
-- @EXIT=3@ the gate failed with 3.
livenessOf :: GateName -> Pid -> ProcessStanding -> Text -> Either GateErrorKind Liveness
livenessOf name supervisor supervisorStanding logText
    | fmap (.supervisorPid) (parseHeaderLine $ firstLine logText) /= Just supervisor = Left $ LogNotThisLaunch name
    | otherwise = Right $ fromExitLine (parseExitLine $ lastLine logText) supervisorStanding
  where
    -- Over the pair (the exit line's code, the standing), in order; the
    -- EXIT line carries 0 to 255, so a code that is not nonzero is 0.
    fromExitLine (Just code) _ | Just failed <- parseNonZeroExit code = Failed failed
    fromExitLine (Just _) _ = Passed
    fromExitLine Nothing Live = Running
    fromExitLine Nothing Gone = Vanished


-- | A gate's liveness from the exit its record holds, for a gate whose
-- supervisor is gone and whose log has no @EXIT=@ line: the record is
-- the typed source of the exit, so an exit of 0 is passed and 1 to 255
-- is failed with it; no exit, or one outside what the supervisor writes
-- (a record from an older tool), is vanished. From a record exited 3
-- the gate failed with 3.
livenessFromExited :: Maybe Exited -> Liveness
livenessFromExited = \case
    Just exited
        | exited.code == 0 -> Passed
        | Just code <- parseNonZeroExit exited.code -> Failed code
    _ -> Vanished


-- | A gate's liveness when its log cannot be used (missing, unreadable,
-- or another launch's), from the supervisor's standing and the exit the
-- record holds: a live supervisor is running; a gone one is read from
-- the record as 'livenessFromExited' reads it. From a gone supervisor
-- and a record exited 0 the gate passed.
livenessWithoutLog :: ProcessStanding -> Maybe Exited -> Liveness
livenessWithoutLog supervisorStanding exited = case supervisorStanding of
    Live -> Running
    Gone -> livenessFromExited exited


-- | The log's last line, or the empty text for an empty log. From
-- @"a\\nb\\n"@ it is @b@.
lastLine :: Text -> Text
lastLine logText = case reverse $ T.lines logText of
    line : _ -> line
    [] -> ""


-- | The last 'tailLength' lines of the log ('lastLines' over the log's
-- lines split at each newline), so a red is readable without a second
-- command. From a log of 25 lines, lines 6 to 25.
logTail :: Text -> [Text]
logTail = lastLines tailLength . T.lines


-- | The whole seconds from one time to a later one: from 08:00:00 to
-- 08:00:12.9 it is 12.
elapsedSince :: UTCTime -> UTCTime -> Seconds
elapsedSince from to = Seconds $ floor $ diffUTCTime to from


-- | What a wait does after a read.
data WaitNext
    = -- | Print the report: the gate ended, or the bound elapsed.
      ReportNow
    | -- | Wait this long and read again: the poll interval, or what is
      -- left to the bound when that is shorter.
      PollAfter NominalDiffTime
    deriving stock (Eq, Show)


-- | The wait's next step, the first clause that fits winning: a running
-- gate before the bound polls again, after the poll interval or the
-- time left to the bound, whichever is shorter; anything else reports.
-- From a bound of 540 s, a poll of 15 s, a wait begun at 08:00:00, now
-- 08:08:50 and a running gate the step is to poll after 10 s; at
-- 08:09:00 it is to report.
nextWaitStep :: Seconds -> Seconds -> UTCTime -> UTCTime -> Liveness -> WaitNext
nextWaitStep bound poll began now liveness
    | liveness == Running && remaining > 0 = PollAfter $ min (fromIntegral poll.unSeconds) remaining
    | otherwise = ReportNow
  where
    remaining = fromIntegral bound.unSeconds - diffUTCTime now began
