{- | The @diagram render@ text and stop lines: the report as text
('renderDiagram': on the @OK@ verdict line the image's path and size,
or on the @FAIL@ verdict line the renderer's exit; then a @WARN@ line
when the profile's init line was prepended; then, after a @FAIL@, the
stderr's last lines), and, in the one stop-line form of
"AgentSessionTools.Render.Stop", why the command refused
('diagramRefusalStops', with its next command where one exists) or
stopped ('diagramStop').
-}
module AgentSessionTools.Diagram.Render
    ( renderDiagram
    , diagramStop
    , diagramRefusalStops
    ) where

import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Diagram
    ( DiagramError (..)
    , InitLine (..)
    , OutputEmptyData (..)
    , OutputIsSourceData (..)
    , OutputUnreadData (..)
    , RenderOutcome (..)
    , RenderRefusal (..)
    , RenderReport (..)
    , RenderedData (..)
    , RendererFailedData (..)
    , WorkingFiles (..)
    )
import AgentSessionTools.Diagram.Internal.Prepare (defaultOutputRerun)
import AgentSessionTools.Files (FileFailure (..), describeFileProblem)
import AgentSessionTools.GitHub.Types (NextCommand (..), NonZeroExit (..))
import AgentSessionTools.Process (Argv (..), describeProcessFailure)
import AgentSessionTools.Profile (ProfileName (..), defaultRenderer)
import AgentSessionTools.Render.Stop (Stop (..))
import AgentSessionTools.Text (plainText, quoted, showText)


-- | The report as text. A rendered image: the verdict line @OK: rendered
-- OUT BYTES B@. A renderer that exited nonzero: the verdict line @FAIL:
-- the renderer exited CODE on SRC@. Right after either verdict line,
-- @WARN: init line from the profile@ when the profile's line was
-- prepended, since the renderer read the source with it; then, after a
-- @FAIL@, the stderr's last lines, each indented by two spaces. The paths and the stderr's lines are
-- echoed lines, each control that would break a line shown as @?@. From
-- @flow.png@ at 2048 bytes with the profile's line prepended the text is
-- @OK: rendered flow.png 2048 B@, then @WARN: init line from the
-- profile@.
renderDiagram :: RenderReport -> Text
renderDiagram report = T.unlines $ case report.outcome of
    Rendered rendered ->
        ("OK: rendered " <> plainText (T.pack rendered.output) <> " " <> showText rendered.bytes <> " B")
            : initLineWarning
    RendererFailed failed ->
        ( "FAIL: the renderer exited "
            <> showText failed.exitCode.unNonZeroExit
            <> " on "
            <> plainText (T.pack report.source)
        )
            : initLineWarning
                <> map (("  " <>) . plainText) failed.stderrTail
  where
    initLineWarning = ["WARN: init line from the profile" | report.initLine == FromProfile]


-- | Why @diagram render@ stopped, for the command's text, the renderer's
-- program (the profile argv's first word) and the scratch dir, with no
-- next command: the source unread (its path the site), OUT's path
-- unresolved (its path), a working file unwritten (its path), the
-- renderer not run (its program the site, its why the failure's own
-- line, which tells a missing program from one that could not start, and
-- the profile key that sets the program), or the image absent, unread or
-- empty after the renderer's zero exit (its path; the why names the
-- scratch dir, where the prepared source and the settings file stay for
-- a run by hand). From an empty @flow.png@ under the scratch dir
-- @/s/diagrams@ the line reads @agent-session-tools: diagram render: the
-- renderer exited 0 and left an empty image (flow.png); the prepared
-- source and the settings file are under /s/diagrams for a run by
-- hand.@
diagramStop :: Text -> FilePath -> FilePath -> DiagramError -> Stop
diagramStop command program scratch = \case
    SourceUnread failure -> fileStop "the source could not be read" failure ""
    OutputUnresolved failure -> fileStop "OUT's path could not be resolved to be held against SRC's" failure ""
    WorkingFileUnwritten failure -> fileStop "the prepared source or the settings file could not be written" failure ""
    RendererNotStarted failure ->
        Stop
            { command
            , what = "the renderer did not run"
            , site = T.pack program
            , why =
                describeProcessFailure failure
                    <> "; the profile's [diagram] renderer key sets the program, "
                    <> T.pack defaultRenderer.program
                    <> " when the key is absent"
            , next = Nothing
            }
    OutputUnread unread ->
        fileStop "the renderer exited 0 and its image could not be read back" unread.failure $
            "; " <> byHand unread.workingFiles
    OutputEmpty empty ->
        Stop
            { command
            , what = "the renderer exited 0 and left an empty image"
            , site = T.pack empty.image
            , why = byHand empty.workingFiles
            , next = Nothing
            }
  where
    fileStop what failure tailWords =
        Stop
            { command
            , what
            , site = T.pack failure.path
            , why = describeFileProblem failure.problem <> tailWords
            , next = Nothing
            }
    byHand files =
        "the prepared source and the settings file are under "
            <> T.pack scratch
            <> " for a run by hand: "
            <> T.pack files.preparedSource
            <> " and "
            <> T.pack files.settingsFile


-- | Why @diagram render@ refused before any write, one stop line per
-- refusal, for the command's text and the profile the call named: an OUT
-- whose canonical path is SRC's (OUT as given the site, the shared path
-- in the why), and an OUT given as @-@ (the word @-@ the site). Each
-- takes the call without @-o@ as its next command, the default image
-- path taken, where that path is not SRC's own ('defaultOutputRerun'),
-- under the profile the call named, each word quoted; else none. From
-- the source @docs/flow.mmd@ and OUT @-@, with no profile named, the
-- lines read @agent-session-tools: diagram render: OUT is - (-); the
-- renderer reads - as its standard output and leaves no image to read
-- back; give -o OUT naming a file elsewhere.@, then @next:
-- agent-session-tools diagram render 'docs/flow.mmd'@.
diagramRefusalStops :: Text -> Maybe ProfileName -> NonEmpty RenderRefusal -> NonEmpty Stop
diagramRefusalStops command profile = fmap $ \case
    OutputIsSource same ->
        refusal
            same.source
            "OUT is SRC's own path"
            (T.pack same.output)
            ( "OUT and SRC both resolve to "
                <> T.pack same.canonical
                <> ", so the renderer would write the image over the source"
            )
    OutputIsStandardOutput source ->
        refusal source "OUT is -" "-" "the renderer reads - as its standard output and leaves no image to read back"
  where
    refusal source what site why =
        Stop
            { command
            , what
            , site
            , why = why <> "; give -o OUT naming a file elsewhere"
            , next = rerun <$> defaultOutputRerun source
            }
    rerun source =
        NextCommand $
            T.unwords $
                ["agent-session-tools"]
                    <> maybe [] (\named -> ["--profile", quoted named.unProfileName]) profile
                    <> [command, quoted $ T.pack source]
