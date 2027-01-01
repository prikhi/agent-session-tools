{- | @agent-session-tools diagram render@: a Mermaid source rendered with
the profile's init line when it carries no style of its own, and the
image read back. A call whose OUT is @-@ is refused before any read;
else the source is read whole and the canonical paths of SRC and OUT
read, and an OUT whose canonical path is SRC's is refused; the
profile's init line is added to the prepared source, before the source
or after its front matter, when the source's first non-blank line is
neither an init line nor the opening of front matter holding a
@config:@ line at its top level; the prepared source and the settings
file (the profile's puppeteer settings), each keyed by a digest of the
source's canonical path, the file name of that path before it where the
name fits, are written under the state dir's scratch dir through the
'Files' effect; the profile's renderer runs on them as an argv through the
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
    , OutputIsSourceData (..)
    , renderRefusalExit
    , DiagramError (..)
    , WorkingFiles (..)
    , OutputUnreadData (..)
    , OutputEmptyData (..)
    , diagramErrorExit

      -- * The scratch dir
    , scratchDirectory
    , preparedSourcePath
    , settingsFilePath
    ) where

import Control.Monad.Trans.Except (ExceptT (..), except, runExceptT)
import Data.Bifunctor (first)
import Effectful (Eff, (:>))

import AgentSessionTools.Diagram.Internal.Prepare
    ( ResolvedPath (..)
    , initLineOf
    , outputPath
    , outputRefusal
    , preparedBytes
    , preparedSourcePath
    , readBack
    , rendererArgv
    , scratchDirectory
    , settingsFileBytes
    , settingsFilePath
    , sourceRefusal
    , stderrTail
    , workingFilesFor
    )
import AgentSessionTools.Diagram.Types
    ( DiagramError (..)
    , InitLine (..)
    , OutputEmptyData (..)
    , OutputIsSourceData (..)
    , OutputUnreadData (..)
    , RenderOptions (..)
    , RenderOutcome (..)
    , RenderRefusal (..)
    , RenderReport (..)
    , RenderedData (..)
    , RendererFailedData (..)
    , WorkingFiles (..)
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


-- | Render the source: refuse an OUT of @-@ before any read; read the
-- source and the canonical paths of SRC and OUT, and refuse an OUT whose
-- canonical path is SRC's; write the prepared source and the settings
-- file under the scratch dir, run the renderer, and read the image back
-- after its zero exit; a nonzero exit is the report's 'RendererFailed',
-- with its stderr's last lines. A 'RenderRefusal' before any write; a
-- 'DiagramError' when the source could not be read, OUT's path could not
-- be resolved, a working file could not be written, the renderer could
-- not be started, or the image is absent, unread or empty after the zero
-- exit.
render
    :: (Files :> es, Process :> es)
    => RenderInput
    -> Eff es (Either DiagramError (Either RenderRefusal RenderReport))
render input = case outputRefusal source image of
    Just refusal -> pure $ Right $ Left refusal
    Nothing -> runExceptT $ do
        sourceBytes <- ExceptT $ first SourceUnread <$> readBytes source
        sourceCanonical <- ExceptT $ first SourceUnread <$> canonicalPath source
        imageCanonical <- ExceptT $ first OutputUnresolved <$> canonicalPath image
        case sourceRefusal (ResolvedPath source sourceCanonical) (ResolvedPath image imageCanonical) of
            Just refusal -> pure $ Left refusal
            Nothing -> Right <$> written sourceBytes sourceCanonical
  where
    source = input.options.source
    image = outputPath source input.options.output
    written sourceBytes canonical = do
        let initLineSource = initLineOf sourceBytes
            workingFiles = workingFilesFor input.stateDir canonical
            prepared = workingFiles.preparedSource
            settings = workingFiles.settingsFile
        ExceptT $
            first WorkingFileUnwritten
                <$> writeBytes prepared (preparedBytes input.table.initLine initLineSource sourceBytes)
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
                let unread failure = OutputUnread OutputUnreadData {failure, workingFiles}
                imageBytes <- ExceptT $ first unread <$> readBytes image
                Rendered <$> except (readBack workingFiles image imageBytes)
        pure RenderReport {source, initLine = initLineSource, outcome}
