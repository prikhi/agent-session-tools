{- | The text of every report and every stop line, composed: the
per-command renderers ("AgentSessionTools.Doctor.Render",
"AgentSessionTools.Scan.Render", "AgentSessionTools.Gate.Render",
"AgentSessionTools.Ps.Render", "AgentSessionTools.Threads.Render",
"AgentSessionTools.Checks.Render", "AgentSessionTools.Watch.Render",
"AgentSessionTools.Pull.Render", "AgentSessionTools.Pull.Update.Render",
"AgentSessionTools.Transcript.Render",
"AgentSessionTools.Census.Render", "AgentSessionTools.Commit.Render"),
the stop lines ("AgentSessionTools.Render.Stop" and, for the @checks@,
@pr@, @transcript@, @census@ and @commit@ commands,
"AgentSessionTools.Render.Stop.Checks",
"AgentSessionTools.Render.Stop.Pull",
"AgentSessionTools.Render.Stop.PullUpdate",
"AgentSessionTools.Render.Stop.Transcript",
"AgentSessionTools.Render.Stop.Census" and
"AgentSessionTools.Render.Stop.Commit") and the JSON form of a report
('encodeReport', the typed report through aeson's generic encoding, so
every echoed text stays exact), all re-exported here, so the wiring
imports one module.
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
    , renderWatch
    , renderPullOpen
    , renderPullReady
    , renderPullBody
    , renderPullBodyCurrent
    , renderPullFiles
    , renderPullUpdate
    , renderPullUpdateUnsaved
    , renderUsage
    , renderTurns
    , renderScripts
    , renderCommands
    , renderCommit
    , encodeReport

      -- * Stop lines
    , Stop (..)
    , renderStop
    , renderStops
    , usageStop
    , profileStop
    , checkoutStop
    , scanStops
    , psStop
    , threadsStop
    , tokenStop
    , gateErrorStop
    , supervisorErrorStop
    , launchRefusalStop
    , namedGateRefusalStop
    , checksStatusStop
    , checksClassifyStop
    , checksRerunStop
    , checksRerunRefusalStop
    , watchStop
    , pullStop
    , pullOpenRefusalStop
    , pullReadyRefusalStop
    , pullBodyRefusalStop
    , pullUpdateStop
    , pullUpdateRefusalStops
    , transcriptStop
    , scriptsStop
    , commandsStop
    , commitStop
    , commitRefusalStops
    ) where

import Data.Aeson (ToJSON, encode)
import Data.Text (Text)

import Data.ByteString.Lazy qualified as LBS
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Census.Render (renderCommands, renderScripts)
import AgentSessionTools.Checks.Render (renderChecksClassify, renderChecksRerun, renderChecksStatus)
import AgentSessionTools.Commit.Render (renderCommit)
import AgentSessionTools.Doctor.Render (renderDoctor)
import AgentSessionTools.Gate.Render (renderForgotten, renderGateLog, renderGateStatus, renderLaunched, renderWaited)
import AgentSessionTools.Ps.Render (renderPs)
import AgentSessionTools.Pull.Render
    ( renderPullBody
    , renderPullBodyCurrent
    , renderPullFiles
    , renderPullOpen
    , renderPullReady
    )
import AgentSessionTools.Pull.Update.Render (renderPullUpdate, renderPullUpdateUnsaved)
import AgentSessionTools.Render.Stop
    ( Stop (..)
    , checkoutStop
    , gateErrorStop
    , launchRefusalStop
    , namedGateRefusalStop
    , profileStop
    , psStop
    , renderStop
    , renderStops
    , scanStops
    , supervisorErrorStop
    , threadsStop
    , tokenStop
    , usageStop
    , watchStop
    )
import AgentSessionTools.Render.Stop.Census (commandsStop, scriptsStop)
import AgentSessionTools.Render.Stop.Checks
    ( checksClassifyStop
    , checksRerunRefusalStop
    , checksRerunStop
    , checksStatusStop
    )
import AgentSessionTools.Render.Stop.Commit (commitRefusalStops, commitStop)
import AgentSessionTools.Render.Stop.Pull
    ( pullBodyRefusalStop
    , pullOpenRefusalStop
    , pullReadyRefusalStop
    , pullStop
    )
import AgentSessionTools.Render.Stop.PullUpdate (pullUpdateRefusalStops, pullUpdateStop)
import AgentSessionTools.Render.Stop.Transcript (transcriptStop)
import AgentSessionTools.Scan.Render (renderScan)
import AgentSessionTools.Threads.Render (renderThreads)
import AgentSessionTools.Transcript.Render (renderTurns, renderUsage)
import AgentSessionTools.Watch.Render (renderWatch)


-- | The typed report as JSON, one line.
encodeReport :: (ToJSON a) => a -> Text
encodeReport report = TE.decodeUtf8 (LBS.toStrict $ encode report) <> "\n"
