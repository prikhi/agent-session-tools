{- | The @diagram render@ text and stop line: the report as text
('renderDiagram': the image's path and size under @OK@, or the renderer's
exit under @FAIL@ with its stderr's last lines, either with a @WARN@
line when the profile's init line was prepended), and, in the one stop-line
form of "AgentSessionTools.Render.Stop", why the command stopped
('diagramStop').
-}
module AgentSessionTools.Diagram.Render
    ( renderDiagram
    , diagramStop
    ) where

import Data.Text (Text)

import Data.Text qualified as T

import AgentSessionTools.Diagram
    ( DiagramError (..)
    , InitLine (..)
    , RenderOutcome (..)
    , RenderReport (..)
    , RenderedData (..)
    , RendererFailedData (..)
    )
import AgentSessionTools.Files (FileFailure (..), describeFileProblem)
import AgentSessionTools.GitHub.Types (NonZeroExit (..))
import AgentSessionTools.Process (ProcessFailure (..), ProgramNotStartedData (..), describeProcessFailure)
import AgentSessionTools.Render.Stop (Stop (..))
import AgentSessionTools.Text (plainText, showText)


-- | The report as text. A rendered image: the verdict line @OK: rendered
-- OUT BYTES B@. A renderer that exited nonzero: the verdict line @FAIL:
-- the renderer exited CODE on SRC@, then the stderr's last lines, each
-- indented by two spaces. Under either verdict line, @WARN: init line
-- from the profile@ when the profile's line was prepended, since the
-- renderer read the source with it. The paths and the stderr's lines are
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
-- scratch file unwritten (its path), the renderer not started (its
-- program, the profile's @[diagram] renderer@ to fix), or the image
-- absent, unread or empty after the renderer's zero exit (its path; the
-- why names the scratch dir, where the prepared source and the puppeteer
-- config stay for a run by hand). From an empty @flow.png@ under the
-- scratch dir @/s/diagrams@ the line reads @agent-session-tools: diagram
-- render: the renderer exited 0 and left an empty image (flow.png); the
-- prepared source and the puppeteer config are under /s/diagrams for a
-- run by hand.@
diagramStop :: Text -> FilePath -> DiagramError -> Stop
diagramStop command scratch = \case
    SourceUnread failure -> fileStop "the source could not be read" failure ""
    ScratchUnwritten failure -> fileStop "a scratch file could not be written" failure ""
    RendererNotStarted failure ->
        Stop
            { command
            , what = "the renderer could not be started"
            , site = T.pack $ programOf failure
            , why = describeProcessFailure failure <> "; the profile's [diagram] renderer names it"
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
    byHand = "the prepared source and the puppeteer config are under " <> T.pack scratch <> " for a run by hand"
    programOf = \case
        ProgramNotFound program -> program
        ProgramNotStarted notStarted -> notStarted.program
        LogFileUnopened _ -> "the renderer"
        ChildIdentityUnread _ -> "the renderer"
