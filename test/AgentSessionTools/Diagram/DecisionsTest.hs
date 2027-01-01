{- | The decisions of @diagram render@
("AgentSessionTools.Diagram.Internal.Prepare"), named under @Diagram.@ so
the Internal-module fence admits its imports: where the init line comes
from, clause by clause (a leading empty line skipped, a leading line of
blanks skipped, the line's leading blanks dropped, the prefix, a CRLF
line end, only the first non-blank line read, a line starting
@%%{ init:@ with a space, a source with no non-blank line, an empty
source, a byte that is not UTF-8), front matter (a block holding
@config:@ at column zero, with blanks around its fence lines; a
@title:@ alone, an indented @config:@ and one nested under another key,
a block with no closing line, a @configuration:@ key, a @config:@ line
past the block and four dashes, each no style), and a byte-order mark;
the prepared bytes (a byte-order mark dropped under the profile's line
before the source; the directive after a front matter's closing line: a
title alone, blank lines first, CRLF, a closing line with no line end, a
byte-order mark kept, a byte that is not UTF-8; and before a block with
no closing line); the refusals (an OUT of @-@ before any read; an OUT
whose canonical path is SRC's, in any spelling, after); the image's
path (an extension replaced, one added) and whether a refusal has a
next command, the call without @-o@; the working files' key (the digest
@printf %s /w/docs/flow.mmd | md5sum@ prints, which the diagram render
entry records, two sources of one name in two directories apart, two
paths differing only by @-@ against @/@ apart, the file name kept up to
203 bytes and dropped past it, counted in bytes) and their paths (in
@diagrams@, the prepared source ending @.mmd@); the settings file's text (the golden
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
import Data.List (isPrefixOf)
import Data.Text (Text)
import System.FilePath (takeExtension)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertBool, assertEqual, testCase, (@?=))

import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Assert (assertRight)
import AgentSessionTools.Diagram
    ( DiagramError (..)
    , InitLine (..)
    , OutputEmptyData (..)
    , OutputIsSourceData (..)
    , RenderRefusal (..)
    , RenderedData (..)
    , WorkingFiles (..)
    , tailLength
    )
import AgentSessionTools.Diagram.Internal.Prepare
    ( ResolvedPath (..)
    , defaultOutputRerun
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
    , workingFileKey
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
        , testCase "front matter first is the source's own style only when its block holds a config: key" $
            mapM_
                (\(claim, source, expected) -> assertEqual claim expected $ initLineOf source)
                [ ("a block holding config: is the source's own style", "---\nconfig: {}\n---\n", InSource)
                ,
                    ( "an indented config: line is a nested key, no style"
                    , "---\ntitle: T\n  config:\n    theme: dark\n---\n"
                    , FromProfile
                    )
                ,
                    ( "config: nested under another key is no style"
                    , "---\ntitle: T\nmeta:\n  config:\n    theme: dark\n---\n"
                    , FromProfile
                    )
                , ("opening and closing lines, blanks around ---", "\n  ---  \nconfig: {}\n --- \ngraph TD\n", InSource)
                , ("a block holding title: alone is the profile's", "---\ntitle: T\n---\ngraph TD\n", FromProfile)
                , ("config: with no closing line is no front matter", "---\nconfig: {}\ngraph TD\n", FromProfile)
                , ("configuration: is no config: key", "---\nconfiguration: {}\n---\n", FromProfile)
                , ("a config: line after the closing line is outside the block", "---\n---\nconfig: {}\n", FromProfile)
                , ("four dashes are no front matter", "----\nconfig: {}\n----\n", FromProfile)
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
        , testCase "the refusal before any read: OUT -, the renderer's standard output, naming SRC; none else" $ do
            outputRefusal "flow.mmd" "-" @?= Just (OutputIsStandardOutput "flow.mmd")
            outputRefusal "flow.mmd" "flow.png" @?= Nothing
        , testCase "the refusal after the reads: OUT whose canonical path is SRC's, in any spelling; none else" $
            mapM_
                (\(claim, source, image, expected) -> assertEqual claim expected $ sourceRefusal source image)
                [
                    ( "the same path as given"
                    , ResolvedPath "flow.mmd" "/w/flow.mmd"
                    , ResolvedPath "flow.mmd" "/w/flow.mmd"
                    , Just $ sameFile "flow.mmd" "flow.mmd" "/w/flow.mmd"
                    )
                ,
                    ( "an absolute OUT for a relative SRC"
                    , ResolvedPath "flow.mmd" "/w/flow.mmd"
                    , ResolvedPath "/w/flow.mmd" "/w/flow.mmd"
                    , Just $ sameFile "flow.mmd" "/w/flow.mmd" "/w/flow.mmd"
                    )
                ,
                    ( "OUT spelled ./"
                    , ResolvedPath "flow.mmd" "/w/flow.mmd"
                    , ResolvedPath "./flow.mmd" "/w/flow.mmd"
                    , Just $ sameFile "flow.mmd" "./flow.mmd" "/w/flow.mmd"
                    )
                ,
                    ( "two canonical paths apart: none"
                    , ResolvedPath "flow.mmd" "/w/flow.mmd"
                    , ResolvedPath "flow.png" "/w/flow.png"
                    , Nothing
                    )
                ]
        , testCase "a Markdown source's prepared copy ends .mmd, so the renderer reads it as a Mermaid definition" $
            takeExtension (preparedSourcePath (StateDir "/s") $ workingFileKey "/w/docs/flow.md") @?= ".mmd"
        , testCase "the working files' key: the file name, then the digest of the canonical path, one key per path" $ do
            assertEqual
                ( "the key of /w/docs/flow.mmd: its file name, -, then the MD5 digest that"
                    <> " printf %s /w/docs/flow.mmd | md5sum prints"
                )
                "flow.mmd-a7d5928cab0e445a286eafae93ceac50"
                (workingFileKey "/w/docs/flow.mmd")
            assertBool
                "two sources of one file name in two directories: two keys"
                (workingFileKey "/w/a/flow.mmd" /= workingFileKey "/w/b/flow.mmd")
            assertBool
                "two paths checkoutKey keyed alike, differing only by - against /: two keys"
                (workingFileKey "/x/a-b.mmd" /= workingFileKey "/x/a/b.mmd")
            assertBool
                "flow.md and flow.mmd of one directory: two keys"
                (workingFileKey "/w/flow.md" /= workingFileKey "/w/flow.mmd")
        , testCase "the key's bound: the file name kept up to 203 bytes, the digest alone past it, in bytes" $ do
            let kept = replicate 203 'a'
            assertBool
                "a 203-byte file name is kept before the digest"
                ((kept <> "-") `isPrefixOf` workingFileKey ("/w/" <> kept))
            assertBool "a 204-byte file name is dropped" (isDigest $ workingFileKey $ "/w/" <> replicate 204 'a')
            assertBool
                "102 two-byte characters are 204 bytes, so the name is dropped"
                (isDigest $ workingFileKey $ "/w/" <> replicate 102 '\233')
            assertBool
                "101 two-byte characters are 202 bytes, so the name is kept"
                (not $ isDigest $ workingFileKey $ "/w/" <> replicate 101 '\233')
        , testCase "the prepared bytes: the profile's line and a newline before the source, or the source alone" $ do
            preparedBytes emptyDirective FromProfile "graph TD\n" @?= "%%{init: {}}%%\ngraph TD\n"
            preparedBytes emptyDirective InSource "%%{init: x}%%\ngraph TD\n" @?= "%%{init: x}%%\ngraph TD\n"
            assertEqual
                "the source's bytes are kept as read, a byte that is not UTF-8 among them"
                "%%{init: {}}%%\n\xff\r\n"
                (preparedBytes emptyDirective FromProfile "\xff\r\n")
        , testCase "the prepared bytes of a front matter with no style: the profile's line after its closing line" $
            mapM_
                ( \(claim, source, expected) ->
                    assertEqual claim expected $ preparedBytes emptyDirective FromProfile source
                )
                [
                    ( "a title alone: the front matter, the directive and a newline, then the rest"
                    , "---\ntitle: T\n---\ngraph TD\n"
                    , "---\ntitle: T\n---\n%%{init: {}}%%\ngraph TD\n"
                    )
                ,
                    ( "blank lines before the opening line are kept before it"
                    , "\n---\ntitle: T\n---\ngraph TD\n"
                    , "\n---\ntitle: T\n---\n%%{init: {}}%%\ngraph TD\n"
                    )
                ,
                    ( "CRLF line ends: the closing line keeps its own, the directive takes a newline"
                    , "---\r\ntitle: T\r\n---\r\ngraph TD\r\n"
                    , "---\r\ntitle: T\r\n---\r\n%%{init: {}}%%\ngraph TD\r\n"
                    )
                ,
                    ( "a closing line with no line end takes a newline before the directive"
                    , "---\ntitle: T\n---"
                    , "---\ntitle: T\n---\n%%{init: {}}%%\n"
                    )
                ,
                    ( "a byte-order mark before the front matter stays at the text's start"
                    , "\xEF\xBB\xBF---\ntitle: T\n---\ngraph TD\n"
                    , "\xEF\xBB\xBF---\ntitle: T\n---\n%%{init: {}}%%\ngraph TD\n"
                    )
                ,
                    ( "a byte that is not UTF-8 in the block is kept as read"
                    , "---\ntitle: \xff\n---\ngraph TD\n"
                    , "---\ntitle: \xff\n---\n%%{init: {}}%%\ngraph TD\n"
                    )
                ,
                    ( "a block with no closing line is no front matter: the directive before it"
                    , "---\ntitle: T\ngraph TD\n"
                    , "%%{init: {}}%%\n---\ntitle: T\ngraph TD\n"
                    )
                ]
        , testCase "the image's path: -o OUT as given, else the source's extension replaced by .png, or one added" $
            mapM_
                (\(claim, source, given, expected) -> assertEqual claim expected $ outputPath source given)
                [ ("the extension replaced", "docs/flow.mmd", Nothing, "docs/flow.png")
                , ("the last extension alone replaced", "flow.v2.md", Nothing, "flow.v2.png")
                , ("an extension added where there is none", "docs/flow", Nothing, "docs/flow.png")
                , ("a dot in a directory's name is no extension", "a.b/flow", Nothing, "a.b/flow.png")
                , ("OUT as given", "docs/flow.mmd", Just "out/chart.svg", "out/chart.svg")
                ]
        , testCase "a refusal's next command names SRC where its default OUT is elsewhere; else there is none" $
            mapM_
                (\(claim, source, expected) -> assertEqual claim expected $ defaultOutputRerun source)
                [ ("a .mmd source's default OUT is a .png beside it", "docs/flow.mmd", Just "docs/flow.mmd")
                , ("a source with no extension gets .png added", "flow", Just "flow")
                , ("a .png source's default OUT is itself", "docs/pic.png", Nothing)
                ]
        , testCase "the working files' paths: in diagrams under the state dir, each named by the key" $ do
            scratchDirectory (StateDir "/s") @?= "/s/diagrams"
            assertEqual
                "the prepared source is the key, then .mmd"
                "/s/diagrams/k.mmd"
                (preparedSourcePath (StateDir "/s") "k")
            assertEqual
                "the settings file is the same key, then .puppeteer.json"
                "/s/diagrams/k.puppeteer.json"
                (settingsFilePath (StateDir "/s") "k")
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
            let files = WorkingFiles {preparedSource = "/s/d/k.mmd", settingsFile = "/s/d/k.puppeteer.json"}
            readBack files "f.png" "" @?= Left (OutputEmpty OutputEmptyData {image = "f.png", workingFiles = files})
            readBack files "f.png" "x" @?= Right RenderedData {output = "f.png", bytes = 1}
            readBack files "f.png" "abc" @?= Right RenderedData {output = "f.png", bytes = 3}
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


-- | Whether a key is the digest alone: 32 lowercase hex characters.
isDigest :: FilePath -> Bool
isDigest key = length key == 32 && all (`elem` ("0123456789abcdef" :: String)) key


-- | The refusal of an OUT whose canonical path is SRC's: SRC and OUT as
-- given, and the path they share.
sameFile :: FilePath -> FilePath -> FilePath -> RenderRefusal
sameFile source output canonical = OutputIsSource OutputIsSourceData {source, output, canonical}
