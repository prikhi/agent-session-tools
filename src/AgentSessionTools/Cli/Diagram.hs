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
import AgentSessionTools.Diagram.Types (RenderOptions (..), tailLength)
import AgentSessionTools.Exit (Exit (..))
import AgentSessionTools.Process (Argv (..))
import AgentSessionTools.Profile (defaultRenderer)


-- | @diagram@: its one command.
diagram :: Node
diagram =
    group
        diagramWord
        "Render Mermaid with the profile's renderer and init line"
        ( "Render a Mermaid source with the profile's renderer, init line (where the source has none) and "
            <> "puppeteer settings, and read the image back. The profile's [diagram] table holds init (the init "
            <> "line, Mermaid's init directive) and puppeteer (the puppeteer settings), both required, and renderer "
            <> "(an argv, optional: "
            <> defaultProgram
            <> " when absent). The two working files are the source with the init line added, before it or after "
            <> "its front matter, where it has none (the prepared source), which the renderer reads, and the "
            <> "puppeteer settings as the JSON file it reads (the settings file): <state dir>/diagrams/<key>.mmd "
            <> "and <state dir>/diagrams/<key>.puppeteer.json, <key> the resolved path's file name and a digest of "
            <> "that path; they stay, the same source's next render writing over them. Run it inside a checkout, "
            <> "with or without --profile NAME: the profile is the one whose origin matches the checkout's, or the "
            <> "one --profile NAME names. One command's flags: diagram COMMAND --help."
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
            , summary = "Render Mermaid, adding the profile's init line if it has none"
            , help =
                "Run it before a diagram's image is uploaded. SRC is a Mermaid definition, not Markdown; unless its "
                    <> "first non-blank line starts with %%{init: or opens front matter (a --- block) holding "
                    <> "config:, the [diagram] init line is added to the prepared source and a WARN line says so. "
                    <> "The [diagram] renderer ("
                    <> defaultProgram
                    <> " when absent) runs with -i the prepared source, -o OUT (the image; see -o) and -p the "
                    <> "settings file (two working files: diagram --help). Also exits 2 when SRC or the [diagram] "
                    <> "table is missing; 6 when SRC is there but unreadable, OUT's path unresolved, a working file "
                    <> "unwritten or the renderer not started."
            , exits = renderExitHelp
            , requests = renderRequests
            , stateFiles = "none (the working files: <state dir>/diagrams)"
            , start = RenderLine {source = Nothing, output = Nothing}
            , flags =
                [ valued
                    ["output", "o"]
                    "OUT"
                    ( "The image's path, from the current directory; else SRC with its extension replaced by .png, "
                        <> "or .png added when it has none"
                    )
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


-- | The renderer's program when the profile names none, as the helps
-- print it: the program of 'defaultRenderer'.
defaultProgram :: String
defaultProgram = defaultRenderer.program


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
-- 'AgentSessionTools.Diagram.Types.renderExit',
-- 'AgentSessionTools.Diagram.Types.renderRefusalExit' and
-- 'AgentSessionTools.Diagram.Types.diagramErrorExit' map a report, a
-- refusal or an error to. 'AgentSessionTools.Diagram.Types.diagramErrorExit'
-- lands in it at 5 alone; a missing source is its 2 and its other errors
-- its 6, OUT's path unresolved among them, which the help's own text
-- names. Exit 1's figure is 'tailLength', derived.
renderExitHelp :: [(Exit, String)]
renderExitHelp =
    [ (Done, "rendered: OUT written and read back with its size printed")
    ,
        ( SubjectFailed
        , "the renderer exited nonzero (a fault in the diagram, in the renderer or in its browser; its last "
            <> show tailLength
            <> " stderr lines are printed)"
        )
    , (Refused, "OUT is SRC's own path or - (stdout): give -o OUT naming a file elsewhere")
    , (ReadBackDiffers, "the renderer exited 0 and OUT is absent, empty or could not be read back")
    ]
