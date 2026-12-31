{- | The @diagram render@ types: what the command takes ('RenderOptions':
the source and, when given, the output); where the source's init line
came from ('InitLine'); the report ('RenderReport', its outcome
'RenderOutcome': the image rendered and read back, or the renderer's
nonzero exit with its stderr's last lines) with its exit function
'renderExit' beside it; and why the command stopped ('DiagramError')
with 'diagramErrorExit'.
-}
module AgentSessionTools.Diagram.Types
    ( RenderOptions (..)
    , InitLine (..)
    , RenderReport (..)
    , RenderOutcome (..)
    , RenderedData (..)
    , RendererFailedData (..)
    , renderExit
    , DiagramError (..)
    , diagramErrorExit
    ) where

import Data.Aeson (ToJSON)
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
    -- with its extension replaced by @.png@.
    }
    deriving stock (Eq, Show)


-- | Where the rendered source's init line came from.
data InitLine
    = -- | The source's first non-blank line is an init line: nothing was
      -- prepended.
      InSource
    | -- | The profile's @[diagram] init@ line was prepended, so the text
      -- form says the owner's style was applied.
      FromProfile
    deriving stock (Eq, Show, Bounded, Enum, Generic)


instance ToJSON InitLine


-- | The @diagram render@ report: the source as given, where its init
-- line came from, and what the renderer did.
data RenderReport = RenderReport
    { source :: FilePath
    -- ^ @SRC@, as given.
    , initLine :: InitLine
    -- ^ Whether the source carried its init line or the profile's was
    -- prepended.
    , outcome :: RenderOutcome
    -- ^ The image read back, or the renderer's failure.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON RenderReport


-- | What the renderer did with the prepared source.
data RenderOutcome
    = -- | The renderer exited 0 and the image was read back, not empty.
      Rendered RenderedData
    | -- | The renderer exited nonzero: the diagram's own fault, such as a
      -- syntax error.
      RendererFailed RendererFailedData
    deriving stock (Eq, Show, Generic)


instance ToJSON RenderOutcome


-- | The image the renderer wrote, as read back.
data RenderedData = RenderedData
    { output :: FilePath
    -- ^ The image's path: @-o OUT@, else the source's path with its
    -- extension replaced by @.png@.
    , bytes :: Int
    -- ^ The image's size in bytes, as read back; never zero here.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON RenderedData


-- | The renderer's nonzero exit and the last lines of its stderr, so a
-- syntax error is readable without a second command.
data RendererFailedData = RendererFailedData
    { exitCode :: NonZeroExit
    -- ^ The renderer's exit code.
    , stderrTail :: [Text]
    -- ^ The last lines of its stderr (at most 20), oldest first, decoded
    -- leniently.
    }
    deriving stock (Eq, Show, Generic)


instance ToJSON RendererFailedData


-- | A rendered image is 'Done'; a renderer that exited nonzero is
-- 'SubjectFailed', the diagram being what to fix.
renderExit :: RenderReport -> Exit
renderExit report = case report.outcome of
    Rendered _ -> Done
    RendererFailed _ -> SubjectFailed


-- | Why @diagram render@ stopped: a read or a write it could not make,
-- or an image the renderer did not leave.
data DiagramError
    = -- | @SRC@ could not be read.
      SourceUnread FileFailure
    | -- | The prepared source or the puppeteer config could not be
      -- written under the scratch dir.
      ScratchUnwritten FileFailure
    | -- | The profile's renderer could not be started (not found, or not
      -- started for another reason).
      RendererNotStarted ProcessFailure
    | -- | The renderer exited 0 and the image could not be read back (not
      -- there among the reasons).
      OutputUnread FileFailure
    | -- | The renderer exited 0 and the image is empty; its path.
      OutputEmpty FilePath
    deriving stock (Eq, Show)


-- | A source that is not there is 'UsageError', a path the call named;
-- a source otherwise unread, a scratch file not written and a renderer
-- not started are 'Unreachable'; an image absent, unread or empty after
-- the renderer's zero exit is 'ReadBackDiffers'.
diagramErrorExit :: DiagramError -> Exit
diagramErrorExit = \case
    SourceUnread failure
        | failure.problem == Missing -> UsageError
        | otherwise -> Unreachable
    ScratchUnwritten _ -> Unreachable
    RendererNotStarted _ -> Unreachable
    OutputUnread _ -> ReadBackDiffers
    OutputEmpty _ -> ReadBackDiffers
