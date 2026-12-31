{- | The text of the @gate@ reports: a launch's one line and its
dirty-tree warning, a wait's verdict and tail, a verdict and one line per
gate for status, the log whole, what forget removed. The tool's own words
are ASCII; a line it echoes but did not write (a tail, a last line, the
log, a dirty row, a printed path) keeps its characters; a control that
would break a line is shown as @?@, while the JSON form keeps it exact.
Each report but the log opens with its verdict.
-}
module AgentSessionTools.Gate.Render
    ( renderLaunched
    , renderWaited
    , renderGateStatus
    , renderGateLog
    , renderForgotten
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Gate.Failure (gateWaitNext)
import AgentSessionTools.Gate.Types
    ( Forgotten (..)
    , GateLogReport (..)
    , GateName (unGateName)
    , GateStatusLine (..)
    , GateStatusReport (..)
    , Launched (..)
    , Liveness (..)
    , TreeState (..)
    , Waited (..)
    )
import AgentSessionTools.Git (StatusRow (..), statusLetterChar)
import AgentSessionTools.GitHub.Types (NextCommand (..), NonZeroExit (unNonZeroExit), Seconds (..))
import AgentSessionTools.Process (Pid (unPid), ProcessIdentity (..))
import AgentSessionTools.Profile (ProfileName)
import AgentSessionTools.Text (count, plainText, showText)


-- | @launched NAME pid=N log=PATH@, N the command's pid, PATH folded as
-- an echoed line is; then, for a dirty tree, @WARN dirty tree: N rows@,
-- the first 'dirtyRowsShown' rows, and @... and N more@ when more exist.
-- A row's two status letters are git's. A renamed or copied row ends
-- with the tool's own suffix, @(from OLD)@; git's short form spells a
-- rename @XY ORIG_PATH -> PATH@ (git-status(1), Short Format). From gate
-- @build@ running as pid 70 with its log at @/tmp/build.log@ over a
-- clean tree the text is @launched build pid=70 log=/tmp/build.log@.
renderLaunched :: Launched -> Text
renderLaunched launched = T.unlines $ verdict : dirty
  where
    verdict =
        "launched "
            <> launched.name.unGateName
            <> " pid="
            <> showText launched.process.pid.unPid
            <> " log="
            <> plainText (T.pack launched.logPath)
    dirty = case launched.tree of
        Clean -> []
        Dirty rows -> warning rows : map rowLine (take dirtyRowsShown rows) <> more (length rows - dirtyRowsShown)
    warning rows = "WARN dirty tree: " <> count (length rows) "row"
    more hidden = ["... and " <> showText hidden <> " more" | hidden > 0]
    rowLine row =
        plainText $
            T.pack [statusLetterChar row.index, statusLetterChar row.workTree, ' ']
                <> T.pack row.path
                <> maybe "" (\old -> " (from " <> T.pack old <> ")") row.renamedFrom


-- | How many dirty rows a launch prints: 10, enough to see what kind of
-- change is uncommitted, where a whole listing of a large checkout
-- buries the launched line.
dirtyRowsShown :: Int
dirtyRowsShown = 10


-- | The verdict (@OK: build passed after 12 s@), then the tail's lines
-- as the log holds them (a control that would break a line is shown as
-- @?@), then for a gate still running the next command on its own line,
-- under the profile when one was named. From gate @build@ failed with 3
-- after 12 s and a tail of @hello@ the text is
-- @FAIL: build failed with exit 3 after 12 s@, then @hello@.
renderWaited :: Maybe ProfileName -> Waited -> Text
renderWaited profile waited = T.unlines $ verdict : map plainText waited.logTail <> next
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
        Running -> ""
        Passed -> ""
        Failed _ -> ""
    next = ["next: " <> (gateWaitNext profile waited.name).unNextCommand | waited.liveness == Running]


-- | The verdict, then one line per gate: the mark, the name, the
-- liveness and the log's last line (its controls folded), in columns as
-- wide as the widest mark, name and words listed, two spaces apart.
-- The verdict is from the worst liveness, running first since the
-- agent must wait: @WARN: M of N running@ when any runs,
-- @FAIL: K of N failed@ when any failed or vanished and none runs,
-- @OK: N gates@ when none runs or failed, @OK: no gates@ for none. From
-- one gate @build@ passed whose log ends @EXIT=0@ the text is
-- @OK: 1 gate@, then @OK  build  passed  EXIT=0@.
renderGateStatus :: GateStatusReport -> Text
renderGateStatus report = T.unlines $ verdict : map gateLine report.gates
  where
    verdict
        | null report.gates = "OK: no gates"
        | running > 0 = "WARN: " <> showText running <> " of " <> total <> " running"
        | failed > 0 = "FAIL: " <> showText failed <> " of " <> total <> " failed"
        | otherwise = "OK: " <> total <> (if length report.gates == 1 then " gate" else " gates")
    total = showText $ length report.gates
    running = length $ filter ((== Running) . (.liveness)) report.gates
    failed = length $ filter (isFailed . (.liveness)) report.gates
    isFailed = \case
        Running -> False
        Passed -> False
        Failed _ -> True
        Vanished -> True
    gateLine gate =
        T.justifyLeft markWidth ' ' (livenessMark gate.liveness)
            <> "  "
            <> T.justifyLeft nameWidth ' ' gate.name.unGateName
            <> "  "
            <> T.justifyLeft wordsWidth ' ' (livenessWords gate.liveness)
            <> "  "
            <> plainText gate.lastLine
    markWidth = widest $ livenessMark . (.liveness)
    nameWidth = widest (.name.unGateName)
    wordsWidth = widest $ livenessWords . (.liveness)
    widest column = maximum $ 1 : map (T.length . column) report.gates


-- | The log as it is on disk, folded line by line: a control that would
-- break a line is shown as @?@, and the log's own newlines stay. From a
-- log of @hello@ then @EXIT=0@ the text is those two lines; a @\\r@
-- inside @hello@ shows as @?@.
renderGateLog :: GateLogReport -> Text
renderGateLog gateLog = T.intercalate "\n" $ map plainText $ T.splitOn "\n" gateLog.text


-- | @OK: NAME forgotten@, then @removed PATH@ per file, the path folded
-- as an echoed line is.
renderForgotten :: Forgotten -> Text
renderForgotten forgotten = T.unlines $ verdict : map removedLine forgotten.removed
  where
    verdict = "OK: " <> forgotten.name.unGateName <> " forgotten"
    removedLine path = "removed " <> plainText (T.pack path)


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
