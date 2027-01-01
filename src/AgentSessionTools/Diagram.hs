{- | @agent-session-tools diagram render@: a Mermaid source rendered with
the profile's init line when it carries no style of its own, and the
image read back. A call whose OUT is SRC's own path or @-@ is refused
before any read or write; else the source is read whole and its
canonical path read; the profile's init line is prepended when the
source's first non-blank line is neither an init line nor the opening
of front matter; the prepared source and the settings file (the
profile's puppeteer settings), each named by the source's canonical
path, are written under the state dir's scratch dir through the 'Files'
effect; the profile's renderer runs on them as an argv through the
'Process' effect, never a shell; after its zero exit the image is read
back, its size the receipt. The decisions (the refusals, where the init
line comes from, the prepared bytes, the paths, the settings file's
text, the argv, the read-back and the stderr's tail) are in
"AgentSessionTools.Diagram.Internal.Prepare"; the report, the refusal
and the error, with their exit functions, in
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
    , tailLength
    , renderExit
    , RenderRefusal (..)
    , renderRefusalExit
    , DiagramError (..)
    , diagramErrorExit

      -- * The scratch dir
    , scratchDirectory
    ) where

import Control.Monad.Trans.Except (ExceptT (..), except, runExceptT)
import Data.Bifunctor (first)
import Data.List.NonEmpty (NonEmpty, nonEmpty)
import Effectful (Eff, (:>))

import AgentSessionTools.Diagram.Internal.Prepare
    ( initLineOf
    , outputPath
    , preparedBytes
    , preparedSourcePath
    , readBack
    , renderRefusals
    , rendererArgv
    , scratchDirectory
    , settingsFileBytes
    , settingsFilePath
    , stderrTail
    )
import AgentSessionTools.Diagram.Types
    ( DiagramError (..)
    , InitLine (..)
    , RenderOptions (..)
    , RenderOutcome (..)
    , RenderRefusal (..)
    , RenderReport (..)
    , RenderedData (..)
    , RendererFailedData (..)
    , diagramErrorExit
    , renderExit
    , renderRefusalExit
    , tailLength
    )
import AgentSessionTools.Files (Files, canonicalPath, readBytes, writeBytes)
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


-- | Render the source: refuse an OUT that is SRC's own path or @-@
-- before any read, then read the source and its canonical path, write
-- the prepared source and the settings file under the scratch dir, run
-- the renderer, and read the image back after its zero exit; a nonzero
-- exit is the report's 'RendererFailed', with its stderr's last lines.
-- Every 'RenderRefusal' at once; a 'DiagramError' when the source could
-- not be read, a working file could not be written, the renderer could
-- not be started, or the image is absent, unread or empty after the zero
-- exit.
render
    :: (Files :> es, Process :> es)
    => RenderInput
    -> Eff es (Either DiagramError (Either (NonEmpty RenderRefusal) RenderReport))
render input = case nonEmpty (renderRefusals source image) of
    Just refusals -> pure $ Right $ Left refusals
    Nothing -> fmap Right <$> rendered
  where
    source = input.options.source
    image = outputPath source input.options.output
    rendered = runExceptT $ do
        sourceBytes <- ExceptT $ first SourceUnread <$> readBytes source
        canonical <- ExceptT $ first SourceUnread <$> canonicalPath source
        let initLine = initLineOf sourceBytes
            prepared = preparedSourcePath input.stateDir canonical
            settings = settingsFilePath input.stateDir canonical
        ExceptT $
            first WorkingFileUnwritten <$> writeBytes prepared (preparedBytes input.table.initLine initLine sourceBytes)
        ExceptT $ first WorkingFileUnwritten <$> writeBytes settings (settingsFileBytes input.table.puppeteer)
        -- TODO: the renderer runs with no bound. When a friction line or a
        -- transcript turn records a render the harness's timeout ended,
        -- give the run a bound (the Doubts of the diagram render entry in
        -- docs/agents/decisions.md).
        let argv = rendererArgv input.table.renderer prepared image settings
        finished <- ExceptT $ first RendererNotStarted <$> runProgram argv
        outcome <- case finished.exit of
            ExitedNonZero code ->
                pure $ RendererFailed RendererFailedData {exitCode = code, stderrTail = stderrTail finished.stderr}
            -- TODO: the read-back proves a file is at OUT, not that this run
            -- wrote it. When an image reported OK is found by eye not to show
            -- the source as edited (a stale image, recorded in a friction
            -- line), hold OUT's modification time against the run's start
            -- through Files (the same Doubts).
            ExitedZero -> do
                imageBytes <- ExceptT $ first OutputUnread <$> readBytes image
                Rendered <$> except (readBack image imageBytes)
        pure RenderReport {source, initLine, outcome}
