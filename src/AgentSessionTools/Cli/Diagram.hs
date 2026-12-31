{- | The @diagram@ group's spec: its one command, @render@, with its
summary, its help, its exit list and its request count (none), and the
command's text a stop line prints ('renderCommand'). The choices here:
@SRC@ is a positional argument, a path not empty, refused in the tool's
words at the spec's finish step (the line's end) when missing; @-o OUT@,
also spelled @--output OUT@, is a path not empty.
-}
module AgentSessionTools.Cli.Diagram
    ( diagram
    , renderRequests
    , renderExitHelp
    , renderCommand
    ) where

import Data.Bifunctor (first)
import Data.Text (Text)
import System.Console.CmdArgs.Explicit (Arg (..))

import Data.Text qualified as T

import AgentSessionTools.Cli.Internal.Spec (Node, Parse, Spec (..), group, leaf, nonEmptyText, valued)
import AgentSessionTools.Cli.Types (Command (..))
import AgentSessionTools.Diagram.Types (RenderOptions (..))
import AgentSessionTools.Exit (Exit (..))


-- | @diagram@: its one command.
diagram :: Node
diagram =
    group
        diagramWord
        "Render Mermaid diagrams in the owner's style"
        ( "Diagrams: a Mermaid source rendered as the owner's style (the profile's [diagram] table holds the "
            <> "renderer, the init line and the puppeteer settings), the image read back. Run it inside a "
            <> "checkout: the profile is the one whose origin matches the checkout's, or the one --profile NAME "
            <> "names. One command's flags: diagram COMMAND --help."
        )
        "give a command (render)"
        [renderNode]


-- | The @render@ command line so far: @SRC@ and @-o OUT@, once read.
data RenderLine = RenderLine
    { source :: Maybe FilePath
    -- ^ @SRC@, once read.
    , output :: Maybe FilePath
    -- ^ @-o OUT@, once read.
    }


-- | @diagram render SRC [-o OUT]@.
renderNode :: Node
renderNode =
    leaf
        Spec
            { name = renderWord
            , summary = "Render a Mermaid source in the owner's style; read the image back"
            , help =
                "Run it before a diagram is uploaded to a tracker or a document. SRC is a Mermaid source, a path "
                    <> "from the current directory. When SRC's first non-blank line does not start with %%{init:, "
                    <> "the profile's [diagram] init line (the owner's style) is prepended, and a WARN line says "
                    <> "so. The prepared source and the profile's puppeteer config are written under the scratch "
                    <> "dir (State files, below), and the profile's [diagram] renderer (mmdc on the PATH when the "
                    <> "key is absent) runs on them with -i, -o and -p, never through a shell. OUT is read back "
                    <> "after the renderer's zero exit: OK names it and its size; a nonzero exit prints FAIL and "
                    <> "the last 20 lines of the renderer's stderr. Exits 2 when SRC is not there or the profile has "
                    <> "no [diagram] table; 6 when SRC could not be read, a scratch file not written, or the "
                    <> "renderer not started. --profile NAME names the profile, else the checkout's is used."
            , exits = renderExitHelp
            , requests = renderRequests
            , stateFiles =
                "none; the scratch dir <state dir>/diagrams (the state dir doctor's state dir line prints) holds "
                    <> "the prepared source and the puppeteer config, written over by each run, so a render can be "
                    <> "run again by hand"
            , start = RenderLine {source = Nothing, output = Nothing}
            , flags =
                [ valued
                    ["output", "o"]
                    "OUT"
                    "The image's path, from the current directory; else SRC with its extension replaced by .png"
                    (parsePath "OUT is the image's path, not an empty name")
                    (\output line -> RenderLine {source = line.source, output = Just output})
                ]
            , arguments = ([sourceArgument], Nothing)
            , finish = \_ line -> do
                source <- maybe (Left "give SRC, the Mermaid source's path") Right line.source
                Right $ DiagramRender RenderOptions {source, output = line.output}
            }


-- | @SRC@, a path not empty, set into the line. Not required at cmdargs'
-- level, so the line's end names what is missing in the tool's words.
sourceArgument :: Arg RenderLine
sourceArgument =
    Arg
        { argValue = \raw line ->
            (\source -> RenderLine {source = Just source, output = line.output})
                <$> parsePath "SRC is the Mermaid source's path, not an empty name" raw
        , argType = "SRC"
        , argRequire = False
        }


-- | A path, refused when empty in the words given.
parsePath :: String -> Parse FilePath
parsePath refusal raw = first (const refusal) $ T.unpack <$> nonEmptyText raw


-- | The group's word.
diagramWord :: String
diagramWord = "diagram"


-- | @render@'s word.
renderWord :: String
renderWord = "render"


-- | @diagram render@ as one text, as the stop lines print a command's
-- name.
renderCommand :: Text
renderCommand = T.pack $ unwords [diagramWord, renderWord]


-- | The requests one @render@ run makes: none, since the renderer runs
-- on this machine.
renderRequests :: Int
renderRequests = 0


-- | @render@'s exits beyond 2 and 6 (which every command shares) with
-- what each means here: the one list, which
-- 'AgentSessionTools.Diagram.Types.renderExit' and
-- 'AgentSessionTools.Diagram.Types.diagramErrorExit' map a report or an
-- error to. Exit 2 is also 'diagramErrorExit''s for a source not there,
-- beside a profile without a [diagram] table; 6 is a source the disk
-- would not read, a scratch file not written or a renderer not started.
renderExitHelp :: [(Exit, String)]
renderExitHelp =
    [ (Done, "rendered: OUT written by the renderer and read back, its size printed")
    ,
        ( SubjectFailed
        , "the renderer exited nonzero (the diagram's own fault; the last 20 lines of its stderr are printed)"
        )
    , (ReadBackDiffers, "the renderer exited 0 and OUT is absent, empty or could not be read back")
    ]
