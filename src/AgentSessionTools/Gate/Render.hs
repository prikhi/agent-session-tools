{- | The text of the @gate@ reports, composed by "AgentSessionTools.Render":
a launch's one line and its dirty-tree warning, a wait's verdict and
tail, one line per gate for status, the log whole, what forget removed.
ASCII only; the first line answers.
-}
module AgentSessionTools.Gate.Render
    ( renderLaunched
    , renderWaited
    , renderGateStatus
    , renderGateLog
    , renderForgotten
    , livenessMark
    , livenessWords
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Gate.Types
    ( Forgotten (..)
    , GateLog (..)
    , GateName (unGateName)
    , GateStatus (..)
    , GateStatusReport (..)
    , Launched (..)
    , Liveness (..)
    , TreeState (..)
    , Waited (..)
    , gateWaitNext
    )
import AgentSessionTools.Git (StatusRow (..), statusLetterChar)
import AgentSessionTools.GitHub.Types (NextCommand (..), NonZeroExit (unNonZeroExit), Seconds (..))
import AgentSessionTools.Process (Pid (..), ProcessIdentity (..))
import AgentSessionTools.Text (showText)


-- | @launched NAME pid=N log=PATH@, N the command's pid; then, for a
-- dirty tree, @WARN dirty tree@ and one line per status row in git's
-- short form. From gate @build@ running as pid 70 with its log at
-- @/tmp/build.log@ over a clean tree the text is
-- @launched build pid=70 log=/tmp/build.log@.
renderLaunched :: Launched -> Text
renderLaunched launched = T.unlines $ verdict : dirty
  where
    verdict =
        "launched "
            <> launched.name.unGateName
            <> " pid="
            <> showText launched.process.pid.unPid
            <> " log="
            <> T.pack launched.logPath
    dirty = case launched.tree of
        Clean -> []
        Dirty rows -> "WARN dirty tree" : map rowLine rows
    rowLine row =
        T.pack [statusLetterChar row.index, statusLetterChar row.workTree, ' ']
            <> T.pack row.path
            <> maybe "" (\old -> " (from " <> T.pack old <> ")") row.renamedFrom


-- | The verdict (@OK: build passed after 12 s@), then the tail's lines
-- as they are, then for a gate still running the next command on its
-- own line. From gate @build@ failed with 3 after 12 s and a tail of
-- @hello@ the text is @FAIL: build failed with exit 3 after 12 s@, then
-- @hello@.
renderWaited :: Waited -> Text
renderWaited waited = T.unlines $ verdict : waited.logTail <> next
  where
    verdict =
        livenessMark waited.liveness
            <> ": "
            <> waited.name.unGateName
            <> " "
            <> livenessWords waited.liveness
            <> " after "
            <> showText waited.elapsed.unSeconds
            <> " s"
            <> vanished
    vanished = case waited.liveness of
        Vanished -> ": its supervisor is gone and the log has no EXIT line"
        _ -> ""
    next = ["next: " <> (gateWaitNext waited.name).unNextCommand | waited.liveness == Running]


-- | One line per gate: the mark, the name, the liveness and the log's
-- last line, in aligned columns; no gates is no lines. From one gate
-- @build@ passed whose log ends @EXIT=0@ the text is
-- @OK    build  passed                EXIT=0@.
renderGateStatus :: GateStatusReport -> Text
renderGateStatus report = T.unlines $ map gateLine report.gates
  where
    gateLine gate =
        T.justifyLeft 6 ' ' (livenessMark gate.liveness)
            <> T.justifyLeft (width + 2) ' ' gate.name.unGateName
            <> T.justifyLeft 22 ' ' (livenessWords gate.liveness)
            <> gate.lastLine
    width = maximum $ 1 : map (\gate -> T.length gate.name.unGateName) report.gates


-- | The log as it is on disk.
renderGateLog :: GateLog -> Text
renderGateLog gateLog = gateLog.text


-- | @OK: NAME forgotten@, then @removed PATH@ per file.
renderForgotten :: Forgotten -> Text
renderForgotten forgotten =
    T.unlines $ ("OK: " <> forgotten.name.unGateName <> " forgotten") : map (("removed " <>) . T.pack) forgotten.removed


-- | The mark a liveness prints: running is a warning, passed is OK,
-- failed and vanished are failures.
livenessMark :: Liveness -> Text
livenessMark = \case
    Running -> "WARN"
    Passed -> "OK"
    Failed _ -> "FAIL"
    Vanished -> "FAIL"


-- | A liveness as words: @running@, @passed@, @failed with exit 3@,
-- @vanished@.
livenessWords :: Liveness -> Text
livenessWords = \case
    Running -> "running"
    Passed -> "passed"
    Failed code -> "failed with exit " <> showText code.unNonZeroExit
    Vanished -> "vanished"
