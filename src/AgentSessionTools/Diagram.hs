{- | @agent-session-tools diagram render@: a Mermaid source rendered as
the owner's style, and the image read back. The source is read whole;
the profile's @[diagram] init@ line is prepended when the source has
none; the prepared source and the profile's puppeteer config are
written under the state dir's scratch dir through the 'Files' effect;
the profile's renderer runs on them as an argv through the 'Process'
effect, never a shell; after its zero exit the image is read back, its
size the receipt. The decisions (where the init line comes from, the
prepared bytes, the paths, the config's text, the argv, the read-back
and the stderr's tail) are in "AgentSessionTools.Diagram.Internal.Prepare";
the report and the error, with their exit functions, in
"AgentSessionTools.Diagram.Types".
-}
module AgentSessionTools.Diagram
    ( -- * Running the render
      RenderInput (..)
    , render

      -- * The report
    , RenderOptions (..)
    , InitLine (..)
    , RenderReport (..)
    , RenderOutcome (..)
    , RenderedData (..)
    , RendererFailedData (..)
    , renderExit
    , DiagramError (..)
    , diagramErrorExit

      -- * The scratch dir
    , scratchDirectory
    ) where

import Control.Monad.Trans.Except (ExceptT (..), except, runExceptT)
import Data.Bifunctor (first)
import Effectful (Eff, (:>))

import AgentSessionTools.Diagram.Internal.Prepare
    ( initLineOf
    , outputPath
    , preparedBytes
    , preparedSourcePath
    , puppeteerConfig
    , puppeteerConfigPath
    , readBack
    , rendererArgv
    , scratchDirectory
    , stderrTail
    )
import AgentSessionTools.Diagram.Types
    ( DiagramError (..)
    , InitLine (..)
    , RenderOptions (..)
    , RenderOutcome (..)
    , RenderReport (..)
    , RenderedData (..)
    , RendererFailedData (..)
    , diagramErrorExit
    , renderExit
    )
import AgentSessionTools.Files (Files, readBytes, writeBytes)
import AgentSessionTools.Process (Finished (..), Process, ProgramExit (..), runProgram)
import AgentSessionTools.Profile (DiagramProfile (..))
import AgentSessionTools.State (StateDir)


-- | What @diagram render@ reads, writes and runs.
data RenderInput = RenderInput
    { options :: RenderOptions
    -- ^ The source and, when given, the image's path, as the call gave
    -- them.
    , table :: DiagramProfile
    -- ^ The profile's @[diagram]@ table: the renderer, the init line and
    -- the puppeteer settings.
    , stateDir :: StateDir
    -- ^ The checkout's state dir, under which the scratch dir lies.
    }
    deriving stock (Eq, Show)


-- | Render the source: read it, write the prepared source and the
-- puppeteer config under the scratch dir, run the renderer, and read the
-- image back after its zero exit; a nonzero exit is the report's
-- 'RendererFailed', with its stderr's last lines. A 'DiagramError' when
-- the source could not be read, a scratch file could not be written,
-- the renderer could not be started, or the image is absent, unread or
-- empty after the zero exit.
render :: (Files :> es, Process :> es) => RenderInput -> Eff es (Either DiagramError RenderReport)
render input = runExceptT $ do
    sourceBytes <- ExceptT $ first SourceUnread <$> readBytes source
    let initLine = initLineOf sourceBytes
    ExceptT $ first ScratchUnwritten <$> writeBytes prepared (preparedBytes input.table.initLine initLine sourceBytes)
    ExceptT $ first ScratchUnwritten <$> writeBytes config (puppeteerConfig input.table.puppeteer)
    finished <- ExceptT $ first RendererNotStarted <$> runProgram argv
    outcome <- case finished.exit of
        ExitedNonZero code ->
            pure $ RendererFailed RendererFailedData {exitCode = code, stderrTail = stderrTail finished.stderr}
        ExitedZero -> do
            imageBytes <- ExceptT $ first OutputUnread <$> readBytes image
            Rendered <$> except (readBack image imageBytes)
    pure RenderReport {source, initLine, outcome}
  where
    source = input.options.source
    image = outputPath source input.options.output
    prepared = preparedSourcePath input.stateDir source
    config = puppeteerConfigPath input.stateDir
    argv = rendererArgv input.table.renderer prepared image config
