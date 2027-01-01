{- | The @diagram render@ text and stop lines: the report as text
('renderDiagram': on the @OK@ verdict line the image's path and size,
or on the @FAIL@ verdict line the renderer's exit; then a @WARN@ line
when the profile's init line was prepended; then, after a @FAIL@, the
stderr's last lines), and, in the one stop-line form of
"AgentSessionTools.Render.Stop", why the command refused
('diagramRefusalStops') or stopped ('diagramStop').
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
    , RenderOutcome (..)
    , RenderRefusal (..)
    , RenderReport (..)
    , RenderedData (..)
    , RendererFailedData (..)
    )
import AgentSessionTools.Files (FileFailure (..), describeFileProblem)
import AgentSessionTools.GitHub.Types (NonZeroExit (..))
import AgentSessionTools.Process (describeProcessFailure)
import AgentSessionTools.Render.Stop (Stop (..))
import AgentSessionTools.Text (plainText, showText)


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


-- | Why @diagram render@ stopped, for the command's text and the scratch
-- dir, with no next command: the source unread (its path the site), a
-- working file unwritten (its path), the renderer not run (the words
-- "the renderer" the site, its why the failure's own line, which tells a
-- missing program from one that could not start, and the profile key
-- that sets the program), or the image absent, unread or empty after the
-- renderer's zero exit (its path; the why names the scratch dir, where
-- the prepared source and the settings file stay for a run by hand).
-- From an empty @flow.png@ under the scratch dir @/s/diagrams@ the line
-- reads @agent-session-tools: diagram render: the renderer exited 0 and
-- left an empty image (flow.png); the prepared source and the settings
-- file are under /s/diagrams for a run by hand.@
diagramStop :: Text -> FilePath -> DiagramError -> Stop
diagramStop command scratch = \case
    SourceUnread failure -> fileStop "the source could not be read" failure ""
    WorkingFileUnwritten failure -> fileStop "the prepared source or the settings file could not be written" failure ""
    RendererNotStarted failure ->
        Stop
            { command
            , what = "the renderer did not run"
            , site = "the renderer"
            , why =
                describeProcessFailure failure
                    <> "; the profile's [diagram] renderer key sets the program, mmdc when the key is absent"
            , next = Nothing
            }
    OutputUnread failure ->
        fileStop "the renderer exited 0 and its image could not be read back" failure $ "; " <> byHand
    OutputEmpty image ->
        Stop
            { command
            , what = "the renderer exited 0 and left an empty image"
            , site = T.pack image
            , why = byHand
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
    byHand = "the prepared source and the settings file are under " <> T.pack scratch <> " for a run by hand"


-- | Why @diagram render@ refused before any write, one stop line per
-- refusal, none with a next command, since only the call knows where the
-- image should go: an OUT that is SRC's own path (the path the site), and
-- an OUT given as @-@. From the source and OUT @flow.mmd@ the line reads
-- @agent-session-tools: diagram render: OUT is SRC's own path
-- (flow.mmd); the renderer would write the image over the source; give
-- -o OUT naming a file elsewhere.@
diagramRefusalStops :: Text -> NonEmpty RenderRefusal -> NonEmpty Stop
diagramRefusalStops command = fmap $ \case
    OutputIsSource image ->
        refusal "OUT is SRC's own path" (T.pack image) "the renderer would write the image over the source"
    OutputIsStandardOutput ->
        refusal "OUT is -" "OUT" "the renderer reads - as its standard output and leaves no image to read back"
  where
    refusal what site why =
        Stop {command, what, site, why = why <> "; give -o OUT naming a file elsewhere", next = Nothing}
