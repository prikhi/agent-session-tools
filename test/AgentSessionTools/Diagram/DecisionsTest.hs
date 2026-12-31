{- | The decisions of @diagram render@
("AgentSessionTools.Diagram.Internal.Prepare"), named under @Diagram.@ so
the Internal-module fence admits its imports: where the init line comes
from, clause by clause (a leading blank line skipped, a line of blanks
skipped, leading blanks dropped, the prefix, only the first non-blank
line read, a source with no non-blank line, a line starting
@%%{ init:@ with a space); the prepared bytes; the image's path (an
extension replaced, one added); the scratch paths; the puppeteer
config's text (the golden @diagram-puppeteer.json@: the file puppeteer
reads is a wire shape); the renderer's argv; the read-back at zero bytes
and above; and the stderr's tail (over 20 lines, exactly 20, fewer, an
empty stderr, each line end).
-}
module AgentSessionTools.Diagram.DecisionsTest
    ( tests
    ) where

import Data.Aeson (Value, decodeStrict)
import Data.ByteString (ByteString)
import Data.Text (Text)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Assert (assertRight)
import AgentSessionTools.Diagram (DiagramError (..), InitLine (..), RenderedData (..))
import AgentSessionTools.Diagram.Internal.Prepare
    ( initLineOf
    , initLinePrefix
    , outputPath
    , preparedBytes
    , preparedSourcePath
    , puppeteerConfig
    , puppeteerConfigPath
    , readBack
    , rendererArgv
    , scratchDirectory
    , stderrTail
    , tailLength
    )
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Process (Argv (..))
import AgentSessionTools.Profile (Puppeteer (..))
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
                , ("a line ending CRLF is read by the one line-end rule", "\r\n%%{init: {}}%%\r\n", InSource)
                , ("another first line is the profile's", "graph TD\n%%{init: {}}%%\n", FromProfile)
                , ("a space inside the directive is not the prefix", "%%{ init: {}}%%\n", FromProfile)
                , ("a source with no non-blank line is the profile's", " \n\t\n", FromProfile)
                , ("an empty source is the profile's", "", FromProfile)
                , ("a byte that is not UTF-8 is read leniently, not refused", "\xff\n%%{init: {}}%%\n", FromProfile)
                ]
        , testCase "the prepared bytes: the profile's line and a newline before the source, or the source alone" $ do
            preparedBytes "%%{init: {}}%%" FromProfile "graph TD\n" @?= "%%{init: {}}%%\ngraph TD\n"
            preparedBytes "%%{init: {}}%%" InSource "%%{init: x}%%\ngraph TD\n" @?= "%%{init: x}%%\ngraph TD\n"
            assertEqual
                "the source's bytes are kept as read, a byte that is not UTF-8 among them"
                "l\n\xff\r\n"
                (preparedBytes "l" FromProfile "\xff\r\n")
        , testCase "the image's path: -o OUT as given, else the source's extension replaced by .png, or one added" $
            mapM_
                (\(claim, source, given, expected) -> assertEqual claim expected $ outputPath source given)
                [ ("the extension replaced", "docs/flow.mmd", Nothing, "docs/flow.png")
                , ("the last extension alone replaced", "flow.v2.md", Nothing, "flow.v2.png")
                , ("an extension added where there is none", "docs/flow", Nothing, "docs/flow.png")
                , ("a dot in a directory's name is no extension", "a.b/flow", Nothing, "a.b/flow.png")
                , ("OUT as given", "docs/flow.mmd", Just "out/chart.svg", "out/chart.svg")
                ]
        , testCase "the scratch paths: diagrams under the state dir, the config and the prepared source in it" $ do
            scratchDirectory (StateDir "/s") @?= "/s/diagrams"
            puppeteerConfigPath (StateDir "/s") @?= "/s/diagrams/puppeteer.json"
            assertEqual
                "the prepared source keeps the source's own file name and extension"
                "/s/diagrams/prepared/flow.md"
                (preparedSourcePath (StateDir "/s") "docs/flow.md")
        , testCase "the puppeteer config is puppeteer's own JSON keys, headless and args, from the profile" $ do
            let config =
                    puppeteerConfig
                        Puppeteer
                            { headless = "new"
                            , args = ["--no-sandbox", "--password-store=basic", "--use-mock-keychain"]
                            }
            value <- assertRight $ maybe (Left config) Right (decodeStrict config :: Maybe Value)
            assertGolden "diagram-puppeteer.json" value
        , testCase "the renderer's argv: the profile's program and arguments, then -i, -o and -p, each a word" $ do
            let rendererArguments = ["shell", "nixpkgs#mermaid-cli", "-c", "mmdc"]
            rendererArgv (Argv "nix" rendererArguments) "/s/p/a b.mmd" "o.png" "/s/c.json"
                @?= Argv "nix" (rendererArguments <> ["-i", "/s/p/a b.mmd", "-o", "o.png", "-p", "/s/c.json"])
        , testCase "the read-back: zero bytes is an empty image; one byte and more is the image with its size" $ do
            readBack "f.png" "" @?= Left (OutputEmpty "f.png")
            readBack "f.png" "x" @?= Right RenderedData {output = "f.png", bytes = 1}
            readBack "f.png" "abc" @?= Right RenderedData {output = "f.png", bytes = 3}
        , testCase "the stderr's tail: the last 20 lines, oldest first, over each line end" $ do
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
