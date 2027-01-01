{- | The @diagram render@ types: what the command takes ('RenderOptions':
the source and, when given, the output); where the source's init line
came from ('InitLine'); the report ('RenderReport', its outcome
'RenderOutcome': the image rendered and read back, or the renderer's
nonzero exit with its stderr's last 'tailLength' lines) with its exit
function 'renderExit' beside it; why the command refused before any
write ('RenderRefusal') with 'renderRefusalExit'; and why it stopped
('DiagramError') with 'diagramErrorExit'.
-}
module AgentSessionTools.Diagram.Types
    ( RenderOptions (..)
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
    ) where

import Data.Aeson (ToJSON)
import Data.List.NonEmpty (NonEmpty)
import Data.Text (Text)
import GHC.Generics (Generic)

import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Files (FileFailure (..), FileProblem (..))
import AgentSessionTools.GitHub.Types (NonZeroExit)
import AgentSessionTools.Process (ProcessFailure)


-- | What @diagram render@ takes: @SRC@ and @-o OUT@, each as given
-- (relative to the working directory, or absolute).
data RenderOptions = RenderOptions
    { source :: FilePath
    -- ^ @SRC@: the Mermaid source to render.
    , output :: Maybe FilePath
    -- ^ @-o OUT@: where the image goes; without it, the source's path
    -- with its extension replaced by @.png@, or @.png@ added where it has
    -- none.
    }
    deriving stock (Eq, Show)


-- | Where the rendered source's init line came from.
data InitLine
    = -- | The source's first non-blank line is an init line or opens front
      -- matter (@---@): the source carries its own style, and nothing was
      -- prepended.
      InSource
    | -- | The source's first non-blank line is neither, so the profile's
      -- @[diagram] init@ line was prepended.
      FromProfile
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON InitLine


-- | The @diagram render@ report: the source as given, where its init
-- line came from, and what the renderer did.
data RenderReport = RenderReport
    { source :: FilePath
    -- ^ @SRC@, as given.
    , initLine :: InitLine
    -- ^ Whether the source carried its own style or the profile's init
    -- line was prepended.
    , outcome :: RenderOutcome
    -- ^ The image read back, or the renderer's failure.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON RenderReport


-- | What the renderer did with the prepared source.
data RenderOutcome
    = -- | The renderer exited 0 and the image was read back, not empty.
      Rendered RenderedData
    | -- | The renderer exited nonzero: a fault in the diagram, in the
      -- renderer or in its browser.
      RendererFailed RendererFailedData
    deriving stock (Eq, Show, Generic)


instance ToJSON RenderOutcome


-- | The image the renderer wrote, as read back.
data RenderedData = RenderedData
    { output :: FilePath
    -- ^ The image's path: @-o OUT@, else the source's path with its
    -- extension replaced by @.png@, or @.png@ added where it has none.
    , bytes :: Int
    -- ^ The image's size in bytes, as read back; never zero, since the
    -- read-back refuses an empty image before it builds this record, its
    -- one builder.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON RenderedData


-- | The renderer's nonzero exit and the last lines of its stderr, so a
-- syntax error is readable without a second command.
data RendererFailedData = RendererFailedData
    { exitCode :: NonZeroExit
    -- ^ The renderer's exit code.
    , stderrTail :: [Text]
    -- ^ The last lines of its stderr, oldest first, decoded leniently: at
    -- most 'tailLength', the bound its one builder keeps.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON RendererFailedData


-- | How many of the renderer's last stderr lines a failure keeps: 20,
-- enough for a syntax error's message and the lines around it. It agrees
-- with the gate's log tail ('AgentSessionTools.Gate.Types.tailLength') on
-- 20, two decisions that happen to meet.
tailLength :: Int
tailLength = 20


-- | A rendered image is 'Done'; a renderer that exited nonzero is
-- 'SubjectFailed', its stderr's tail saying what to fix.
renderExit :: RenderReport -> Exit
renderExit report = case report.outcome of
    Rendered _ -> Done
    RendererFailed _ -> SubjectFailed


-- | Why @diagram render@ refused before any write.
data RenderRefusal
    = -- | OUT is SRC's own path, so the renderer would write the image over
      -- the source; the path as given.
      OutputIsSource FilePath
    | -- | OUT is @-@, which the renderer reads as its standard output (its
      -- help, @mmdc -h@ of mermaid-cli 12.2.0), so no image file would be
      -- left to read back.
      OutputIsStandardOutput
    deriving stock (Eq, Show)


-- | Every refusal comes before any write.
renderRefusalExit :: NonEmpty RenderRefusal -> Exit
renderRefusalExit _ = Refused


-- | Why @diagram render@ stopped: a read or a write it could not make,
-- or an image the renderer did not leave.
data DiagramError
    = -- | @SRC@ could not be read, or its canonical path could not be read
      -- after it.
      SourceUnread FileFailure
    | -- | The prepared source or the settings file could not be written
      -- under the scratch dir.
      WorkingFileUnwritten FileFailure
    | -- | The profile's renderer could not be started (not found, or not
      -- started for another reason).
      RendererNotStarted ProcessFailure
    | -- | The renderer exited 0 and the image could not be read back:
      -- absent, or unreadable.
      OutputUnread FileFailure
    | -- | The renderer exited 0 and the image is empty; its path.
      OutputEmpty FilePath
    deriving stock (Eq, Show)


-- | A source that is not there is 'UsageError', a path the call named;
-- a source otherwise unread, a working file not written and a renderer
-- not started are 'Unreachable'; an image absent, unread or empty after
-- the renderer's zero exit is 'ReadBackDiffers'.
diagramErrorExit :: DiagramError -> Exit
diagramErrorExit = \case
    SourceUnread failure
        | failure.problem == Missing -> UsageError
        | otherwise -> Unreachable
    WorkingFileUnwritten _ -> Unreachable
    RendererNotStarted _ -> Unreachable
    OutputUnread _ -> ReadBackDiffers
    OutputEmpty _ -> ReadBackDiffers
