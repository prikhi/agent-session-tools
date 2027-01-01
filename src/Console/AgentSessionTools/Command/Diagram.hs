{- | The wiring for @diagram render@: the checkout and the profile in use
(@--profile@, else the one matching the checkout's origin), its
@[diagram]@ table and the state dir, then the render under the local
stack (no token, no GitHub client), print, exit. A missing table, a
source that could not be read, a working file not written, a renderer
not started or an image absent, unread or empty after the renderer's
zero exit stops the run with its stop line and exit, through 'orStop';
an OUT that is SRC's own path or @-@ stops it with its stop lines,
through 'orStops'.
-}
module Console.AgentSessionTools.Command.Diagram
    ( runRender
    ) where

import Effectful (liftIO)

import AgentSessionTools.Cli.Diagram (renderCommand)
import AgentSessionTools.Cli.Types (Shared)
import AgentSessionTools.Diagram
    ( RenderInput (..)
    , RenderOptions
    , diagramErrorExit
    , render
    , renderExit
    , renderRefusalExit
    , scratchDirectory
    )
import AgentSessionTools.Profile (profileErrorExit)
import AgentSessionTools.Render (diagramRefusalStops, diagramStop, profileStop, renderDiagram)
import Console.AgentSessionTools.Finish (finish, orStop, orStops)
import Console.AgentSessionTools.Print (printReport)
import Console.AgentSessionTools.Setup (Located (..), diagramTableRequired, located)
import Console.AgentSessionTools.Stack (runLocal)


-- | Run @diagram render@: the profile's @[diagram]@ table required, the
-- render under the local stack; exit 0 on an image read back, 1 on a
-- renderer that exited nonzero, 3 on a refusal.
runRender :: Shared -> RenderOptions -> IO ()
runRender shared options = runLocal $ do
    -- TODO: the render needs a checkout, for the state dir's key and the
    -- profile in use. When the census shows renders typed outside a
    -- checkout, let it run without one (the Doubts of the diagram render
    -- entry in docs/agents/decisions.md).
    here <- located renderCommand shared
    table <- orStop (profileStop renderCommand) profileErrorExit $ diagramTableRequired here
    report <-
        render RenderInput {options, table, stateDir = here.stateDir}
            >>= orStop (diagramStop renderCommand $ scratchDirectory here.stateDir) diagramErrorExit
            >>= orStops (diagramRefusalStops renderCommand) renderRefusalExit
    liftIO $ printReport shared renderDiagram report
    liftIO $ finish $ renderExit report
