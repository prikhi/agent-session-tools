{- | The text of every report and every stop line: the per-command
renderers and the stop lines composed, text only. The tool's own words
are ASCII; a line it echoes but did not write (a log's tail, a process's
argv, the path and the echoed words in a stop line) keeps its characters,
a control that would break the line shown as @?@; a carriage return
ending a line of a body is dropped instead ("AgentSessionTools.Threads.Render").
A report's first line is the verdict; the lines after it are one item
each, in aligned columns, or, for a report whose items carry a body, one
block per item: a heading line, then the body's lines indented. The JSON
form of a report is the typed report itself through aeson's generic
encoding (the goldens pin it), which keeps every echoed text exact, so
nothing parses the text. The renderers live beside their commands
("AgentSessionTools.Doctor.Render", "AgentSessionTools.Scan.Render",
"AgentSessionTools.Gate.Render", "AgentSessionTools.Ps.Render",
"AgentSessionTools.Threads.Render", "AgentSessionTools.Checks.Render");
the stop lines, the one stderr line
a command prints when it refuses or errors, in the one form every command
uses, are "AgentSessionTools.Render.Stop" and, for the @checks@
commands, "AgentSessionTools.Render.Stop.Checks". All are re-exported
here, so the wiring imports one module.
-}
module AgentSessionTools.Render
    ( -- * Reports
      renderDoctor
    , renderScan
    , renderLaunched
    , renderWaited
    , renderGateStatus
    , renderGateLog
    , renderForgotten
    , renderPs
    , renderThreads
    , renderChecksStatus
    , renderChecksClassify
    , renderChecksRerun
    , encodeReport

      -- * Stop lines
    , Stop (..)
    , renderStop
    , usageStop
    , profileStop
    , checkoutStop
    , scanStop
    , psStop
    , threadsStop
    , tokenStop
    , gateErrorStop
    , supervisorErrorStop
    , launchRefusalStop
    , namedGateRefusalStop
    , checksStatusStop
    , classifyStop
    , rerunStop
    , rerunRefusalStop
    ) where

import Data.Aeson (ToJSON, encode)
import Data.Text (Text)

import Data.ByteString.Lazy qualified as LBS
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Checks.Render (renderChecksClassify, renderChecksRerun, renderChecksStatus)
import AgentSessionTools.Doctor.Render (renderDoctor)
import AgentSessionTools.Gate.Render (renderForgotten, renderGateLog, renderGateStatus, renderLaunched, renderWaited)
import AgentSessionTools.Ps.Render (renderPs)
import AgentSessionTools.Render.Stop
    ( Stop (..)
    , checkoutStop
    , gateErrorStop
    , launchRefusalStop
    , namedGateRefusalStop
    , profileStop
    , psStop
    , renderStop
    , scanStop
    , supervisorErrorStop
    , threadsStop
    , tokenStop
    , usageStop
    )
import AgentSessionTools.Render.Stop.Checks (checksStatusStop, classifyStop, rerunRefusalStop, rerunStop)
import AgentSessionTools.Scan.Render (renderScan)
import AgentSessionTools.Threads.Render (renderThreads)


-- | The typed report as JSON, one line.
encodeReport :: (ToJSON a) => a -> Text
encodeReport report = TE.decodeUtf8 (LBS.toStrict $ encode report) <> "\n"
