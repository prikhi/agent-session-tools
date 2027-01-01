{- | The text of every report and every stop line, composed: the
per-command renderers ("AgentSessionTools.Doctor.Render",
"AgentSessionTools.Scan.Render", "AgentSessionTools.Gate.Render",
"AgentSessionTools.Ps.Render", "AgentSessionTools.Threads.Render",
"AgentSessionTools.Checks.Render", "AgentSessionTools.Watch.Render",
"AgentSessionTools.Pull.Render", "AgentSessionTools.Pull.Update.Render",
"AgentSessionTools.Pull.Finish.Render",
"AgentSessionTools.Transcript.Render",
"AgentSessionTools.Census.Render", "AgentSessionTools.Commit.Render",
"AgentSessionTools.Mutate.Render", "AgentSessionTools.Page.Render",
"AgentSessionTools.Diagram.Render"),
the stop lines ("AgentSessionTools.Render.Stop" and, for @ps@, the
@checks@, @pr@, @transcript@, @census@, @commit@ and @mutate@ commands,
"AgentSessionTools.Render.Stop.Ps",
"AgentSessionTools.Render.Stop.Checks",
"AgentSessionTools.Render.Stop.Pull",
"AgentSessionTools.Render.Stop.PullUpdate",
"AgentSessionTools.Render.Stop.PullFinish",
"AgentSessionTools.Render.Stop.Transcript",
"AgentSessionTools.Render.Stop.Census",
"AgentSessionTools.Render.Stop.Commit" and
"AgentSessionTools.Render.Stop.Mutate"; and @page@'s two stop lines,
beside its report's renderer in "AgentSessionTools.Page.Render"; and
@diagram render@'s stop lines, beside its report's renderer in
"AgentSessionTools.Diagram.Render") and the JSON form of a report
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
    , renderPullFinish
    , renderUsage
    , renderTurns
    , renderScripts
    , renderCommands
    , renderCommit
    , renderMutate
    , renderPage
    , renderDiagram
    , encodeReport

      -- * Stop lines

      -- | The builders named in the plural return one stop or more (a
      -- 'NonEmpty'), several where a run has several refusals, paths or
      -- profile rows named like a generic row, one stop for each:
      -- 'scanStops', 'pullOpenRefusalStops', 'pullBodyRefusalStops',
      -- 'pullUpdateRefusalStops', 'scriptsStops', 'commandsStops',
      -- 'commitRefusalStops' and 'mutateRefusalStops'. 'renderStops'
      -- prints them in order; every other builder returns one stop.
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
    , pullOpenRefusalStops
    , pullReadyRefusalStop
    , pullBodyRefusalStops
    , pullUpdateStop
    , pullUpdateRefusalStops
    , pullFinishStop
    , pullFinishRefusalStops
    , transcriptStop
    , scriptsStops
    , commandsStops
    , commitStop
    , commitRefusalStops
    , mutateStop
    , mutateRefusalStops
    , pageRefusalStop
    , pageStop
    , diagramStop
    , diagramRefusalStops
    ) where

import Data.Aeson (ToJSON, encode)
import Data.Text (Text)

import Data.ByteString.Lazy qualified as LBS
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Census.Render (renderCommands, renderScripts)
import AgentSessionTools.Checks.Render (renderChecksClassify, renderChecksRerun, renderChecksStatus)
import AgentSessionTools.Commit.Render (renderCommit)
import AgentSessionTools.Diagram.Render (diagramRefusalStops, diagramStop, renderDiagram)
import AgentSessionTools.Doctor.Render (renderDoctor)
import AgentSessionTools.Gate.Render (renderForgotten, renderGateLog, renderGateStatus, renderLaunched, renderWaited)
import AgentSessionTools.Mutate.Render (renderMutate)
import AgentSessionTools.Page.Render (pageRefusalStop, pageStop, renderPage)
import AgentSessionTools.Ps.Render (renderPs)
import AgentSessionTools.Pull.Finish.Render (renderPullFinish)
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
    , renderStop
    , renderStops
    , scanStops
    , supervisorErrorStop
    , threadsStop
    , tokenStop
    , usageStop
    , watchStop
    )
import AgentSessionTools.Render.Stop.Census (commandsStops, scriptsStops)
import AgentSessionTools.Render.Stop.Checks
    ( checksClassifyStop
    , checksRerunRefusalStop
    , checksRerunStop
    , checksStatusStop
    )
import AgentSessionTools.Render.Stop.Commit (commitRefusalStops, commitStop)
import AgentSessionTools.Render.Stop.Mutate (mutateRefusalStops, mutateStop)
import AgentSessionTools.Render.Stop.Ps (psStop)
import AgentSessionTools.Render.Stop.Pull
    ( pullBodyRefusalStops
    , pullOpenRefusalStops
    , pullReadyRefusalStop
    , pullStop
    )
import AgentSessionTools.Render.Stop.PullFinish (pullFinishRefusalStops, pullFinishStop)
import AgentSessionTools.Render.Stop.PullUpdate (pullUpdateRefusalStops, pullUpdateStop)
import AgentSessionTools.Render.Stop.Transcript (transcriptStop)
import AgentSessionTools.Scan.Render (renderScan)
import AgentSessionTools.Threads.Render (renderThreads)
import AgentSessionTools.Transcript.Render (renderTurns, renderUsage)
import AgentSessionTools.Watch.Render (renderWatch)


-- | The typed report as JSON, one line.
encodeReport :: (ToJSON a) => a -> Text
encodeReport report = TE.decodeUtf8 (LBS.toStrict $ encode report) <> "\n"
