{- | The decisions of @diagram render@
("AgentSessionTools.Diagram.Internal.Prepare"), named under @Diagram.@ so
the Internal-module fence admits its imports: where the init line comes
from, clause by clause (a leading empty line skipped, a leading line of
blanks skipped, the line's leading blanks dropped, the prefix, a CRLF
line end, only the first non-blank line read, a line starting
@%%{ init:@ with a space, a source with no non-blank line, an empty
source, a byte that is not UTF-8), a front-matter line, and a
byte-order mark; the prepared bytes, a byte-order mark dropped under the
profile's line; the refusals; the image's path (an extension replaced,
one added); the working files' paths (in @diagrams@, each named by the
canonical path, the prepared source ending @.mmd@, two sources of one
name in two directories apart); the settings file's text (the golden
@diagram-puppeteer.json@: the file puppeteer reads is a wire shape);
the renderer's argv; the read-back at zero bytes and above; and the
stderr's tail (over 20 lines, exactly 20, fewer, an empty stderr, the
three line ends).
-}
module AgentSessionTools.Diagram.DecisionsTest
    ( tests
    ) where

import Data.Aeson (Value, decodeStrict)
import Data.ByteString (ByteString)
import Data.Text (Text)
import System.FilePath (takeExtension)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Assert (assertRight)
import AgentSessionTools.Diagram (DiagramError (..), InitLine (..), RenderRefusal (..), RenderedData (..), tailLength)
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
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Process (Argv (..))
import AgentSessionTools.Profile (InitDirective, Puppeteer (..), initLinePrefix, parseInitDirective)
import AgentSessionTools.State (StateDir (..))


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Diagram decisions"
        [ testCase "the init line's prefix is Mermaid's directive, %%{init:" $ initLinePrefix @?= "%%{init:"
        , testCase "where the init line comes from, clause by clause: the first non-blank line, its blanks dropped" $
            mapM_
                (\(claim, source, expected) -> assertEqual claim expected $ initLineOf source)
                [ ("an init line first is the source's", "%%{init: {}}%%\ngraph TD\n", InSource)
                , ("a leading empty line is skipped", "\n\n%%{init: {}}%%\ngraph TD\n", InSource)
                , ("a leading line of blanks is skipped", "  \t\n%%{init: {}}%%\n", InSource)
                , ("the line's leading blanks are dropped", "   \t%%{init: {}}%%\n", InSource)
                , ("a CRLF line end is read by the one line-end rule, textLines", "\r\n%%{init: {}}%%\r\n", InSource)
                , ("another first line is the profile's", "graph TD\n%%{init: {}}%%\n", FromProfile)
                , ("a space inside the directive is not the prefix", "%%{ init: {}}%%\n", FromProfile)
                , ("a source with no non-blank line is the profile's", " \n\t\n", FromProfile)
                , ("an empty source is the profile's", "", FromProfile)
                ,
                    ( "a byte that is not UTF-8 is read leniently, not refused: a non-blank first line, so the init"
                        <> " line on line two is never read"
                    , "\xff\n%%{init: {}}%%\n"
                    , FromProfile
                    )
                ]
        , testCase "a front-matter line first, --- with its blanks dropped, is the source's own style" $
            mapM_
                (\(claim, source, expected) -> assertEqual claim expected $ initLineOf source)
                [ ("a front-matter line first is the source's own style", "---\nconfig: {}\n---\n", InSource)
                , ("an indented front-matter line with trailing blanks", "\n  ---  \ngraph TD\n", InSource)
                , ("four dashes are no front matter", "----\ngraph TD\n", FromProfile)
                ]
        , testCase "a byte-order mark is dropped before the source's first line is read" $
            mapM_
                (\(claim, source, expected) -> assertEqual claim expected $ initLineOf source)
                [ ("a mark before the init line is dropped", "\xEF\xBB\xBF%%{init: {}}%%\ngraph TD\n", InSource)
                , ("a mark, a blank line, then the init line", "\xEF\xBB\xBF\n%%{init: {}}%%\n", InSource)
                ]
        , testCase "a byte-order mark is dropped from the prepared bytes when the profile's line is prepended" $
            assertEqual
                "the profile's line takes the text's start, so the source's mark is dropped after it"
                "%%{init: {}}%%\ngraph TD\n"
                (preparedBytes emptyDirective FromProfile "\xEF\xBB\xBFgraph TD\n")
        , testCase "the refusals: OUT that is SRC's own path, as equalFilePath compares them, then OUT -; none else" $
            mapM_
                (\(claim, source, image, expected) -> assertEqual claim expected $ renderRefusals source image)
                [ ("OUT that is SRC's own path", "flow.mmd", "flow.mmd", [OutputIsSource "flow.mmd"])
                , ("OUT that is SRC's own path, spelled ./", "flow.mmd", "./flow.mmd", [OutputIsSource "./flow.mmd"])
                , ("OUT -, the renderer's standard output", "flow.mmd", "-", [OutputIsStandardOutput])
                , ("SRC and OUT both -: two refusals, in order", "-", "-", [OutputIsSource "-", OutputIsStandardOutput])
                , ("OUT elsewhere: none", "flow.mmd", "flow.png", [])
                ]
        , testCase "a Markdown source's prepared copy ends .mmd, so the renderer reads it as a Mermaid definition" $
            takeExtension (preparedSourcePath (StateDir "/s") "/w/docs/flow.md") @?= ".mmd"
        , testCase "two sources of one file name in two directories: two prepared copies, each named by its path" $ do
            assertEqual
                "the copy of /w/a/flow.mmd is its canonical path's key, then .mmd"
                "/s/diagrams/-w-a-flow.mmd.mmd"
                (preparedSourcePath (StateDir "/s") "/w/a/flow.mmd")
            assertEqual
                "the copy of /w/b/flow.mmd is its own"
                "/s/diagrams/-w-b-flow.mmd.mmd"
                (preparedSourcePath (StateDir "/s") "/w/b/flow.mmd")
            assertEqual
                "flow.md and flow.mmd of one directory share no copy"
                "/s/diagrams/-w-flow.md.mmd"
                (preparedSourcePath (StateDir "/s") "/w/flow.md")
        , testCase "the prepared bytes: the profile's line and a newline before the source, or the source alone" $ do
            preparedBytes emptyDirective FromProfile "graph TD\n" @?= "%%{init: {}}%%\ngraph TD\n"
            preparedBytes emptyDirective InSource "%%{init: x}%%\ngraph TD\n" @?= "%%{init: x}%%\ngraph TD\n"
            assertEqual
                "the source's bytes are kept as read, a byte that is not UTF-8 among them"
                "%%{init: {}}%%\n\xff\r\n"
                (preparedBytes emptyDirective FromProfile "\xff\r\n")
        , testCase "the image's path: -o OUT as given, else the source's extension replaced by .png, or one added" $
            mapM_
                (\(claim, source, given, expected) -> assertEqual claim expected $ outputPath source given)
                [ ("the extension replaced", "docs/flow.mmd", Nothing, "docs/flow.png")
                , ("the last extension alone replaced", "flow.v2.md", Nothing, "flow.v2.png")
                , ("an extension added where there is none", "docs/flow", Nothing, "docs/flow.png")
                , ("a dot in a directory's name is no extension", "a.b/flow", Nothing, "a.b/flow.png")
                , ("OUT as given", "docs/flow.mmd", Just "out/chart.svg", "out/chart.svg")
                ]
        , testCase "the working files' paths: in diagrams under the state dir, each named by SRC's canonical path" $ do
            scratchDirectory (StateDir "/s") @?= "/s/diagrams"
            assertEqual
                "the prepared source is the canonical path's key, then .mmd"
                "/s/diagrams/-w-docs-flow.mmd.mmd"
                (preparedSourcePath (StateDir "/s") "/w/docs/flow.mmd")
            assertEqual
                "the settings file is the same key, then .puppeteer.json"
                "/s/diagrams/-w-docs-flow.mmd.puppeteer.json"
                (settingsFilePath (StateDir "/s") "/w/docs/flow.mmd")
        , testCase "the settings file is puppeteer's own JSON keys, headless and args, from the profile" $ do
            let settings =
                    settingsFileBytes
                        Puppeteer
                            { headless = "new"
                            , args = ["--no-sandbox", "--password-store=basic", "--use-mock-keychain"]
                            }
            value <- assertRight $ maybe (Left settings) Right (decodeStrict settings :: Maybe Value)
            assertGolden "diagram-puppeteer.json" value
        , testCase "the renderer's argv: the profile's program and arguments, then -i, -o and -p, each a word" $ do
            let rendererArguments = ["shell", "nixpkgs#mermaid-cli", "-c", "mmdc"]
            rendererArgv (Argv "nix" rendererArguments) "/s/p/a b.mmd" "o.png" "/s/c.json"
                @?= Argv "nix" (rendererArguments <> ["-i", "/s/p/a b.mmd", "-o", "o.png", "-p", "/s/c.json"])
        , testCase "the read-back: zero bytes is an empty image; one byte and more is the image with its size" $ do
            readBack "f.png" "" @?= Left (OutputEmpty "f.png")
            readBack "f.png" "x" @?= Right RenderedData {output = "f.png", bytes = 1}
            readBack "f.png" "abc" @?= Right RenderedData {output = "f.png", bytes = 3}
        , testCase "the stderr's tail: the last 20 lines, oldest first, split at LF, CRLF and a lone CR" $ do
            tailLength @?= 20
            assertEqual "of 25 lines, the last 20" (map numbered [6 .. 25]) (stderrTail $ joined [1 .. 25])
            assertEqual "of 21 lines, the last 20" (map numbered [2 .. 21]) (stderrTail $ joined [1 .. 21])
            assertEqual "of exactly 20 lines, every one" (map numbered [1 .. 20]) (stderrTail $ joined [1 .. 20])
            assertEqual "of fewer, every one" (map numbered [1 .. 3]) (stderrTail $ joined [1 .. 3])
            assertEqual "of an empty stderr, none" [] (stderrTail "")
            assertEqual "each line end: LF, CRLF and a lone CR" ["a", "b", "c"] (stderrTail "a\r\nb\rc\n")
        ]


-- | A stderr line by its number.
numbered :: Int -> Text
numbered number = "line " <> T.pack (show number)


-- | The numbered lines, each ending in a newline, as bytes.
joined :: [Int] -> ByteString
joined = TE.encodeUtf8 . T.unlines . map numbered


-- | The profile's init directive @%%{init: {}}%%@, through its parser.
emptyDirective :: InitDirective
emptyDirective = either (error . T.unpack) id $ parseInitDirective "%%{init: {}}%%"
