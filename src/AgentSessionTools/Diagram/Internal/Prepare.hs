{- | What @diagram render@ decides before and after the renderer runs:
what it refuses before any write ('renderRefusals': an OUT that is
SRC's own path, or @-@); where the source's init line comes from ('initLineOf': its first
non-blank line, a byte-order mark and its leading whitespace dropped,
starting with the profile's 'initLinePrefix' or opening front matter);
the prepared
source's bytes ('preparedBytes'); the image's path ('outputPath'); the
paths of the working files under the state dir ('scratchDirectory',
'preparedSourcePath', 'settingsFilePath': each named by SRC's
canonical path, the prepared source a Mermaid definition); the
settings file's text ('settingsFileBytes'); the renderer's argv
('rendererArgv'); the image as read back ('readBack': its size, or an
error at zero bytes); and the renderer's stderr's last lines
('stderrTail', at most 'tailLength').
-}
module AgentSessionTools.Diagram.Internal.Prepare
    ( renderRefusals
    , initLineOf
    , preparedBytes
    , outputPath
    , scratchDirectory
    , preparedSourcePath
    , settingsFilePath
    , settingsFileBytes
    , rendererArgv
    , readBack
    , stderrTail
    ) where

import Data.Aeson (encode, object, (.=))
import Data.ByteString (ByteString)
import Data.Char (isSpace)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import System.FilePath (equalFilePath, replaceExtension, (</>))

import Data.ByteString qualified as BS
import Data.ByteString.Lazy qualified as LBS
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Diagram.Types
    ( DiagramError (..)
    , InitLine (..)
    , RenderRefusal (..)
    , RenderedData (..)
    , tailLength
    )
import AgentSessionTools.Process (Argv (..))
import AgentSessionTools.Profile (InitDirective, Puppeteer (..), initDirectiveText, initLinePrefix)
import AgentSessionTools.State (StateDir, checkoutKey, stateFilePath)
import AgentSessionTools.Text (decodeLenient, lastLines, textLines)


-- | What a render refuses before any write, from SRC and the image's
-- path, in this order: an image path that is SRC's own, as filepath's
-- 'equalFilePath' compares two paths (normalised, no link followed: the
-- filepath package's System.FilePath page), and the image path @-@, which
-- the renderer reads as its standard output. From @flow.mmd@ and
-- @flow.mmd@ it is 'OutputIsSource'; from @flow.mmd@ and @-@,
-- 'OutputIsStandardOutput'; from @flow.mmd@ and @flow.png@, none.
renderRefusals :: FilePath -> FilePath -> [RenderRefusal]
renderRefusals source image =
    [OutputIsSource image | equalFilePath source image]
        <> [OutputIsStandardOutput | image == standardOutput]
  where
    standardOutput = "-"


-- | Where the source's init line comes from: its first non-blank line (a
-- blank line is empty or whitespace alone), with a byte-order mark at the
-- text's start and the line's leading whitespace dropped, is 'InSource'
-- when it starts with 'initLinePrefix' (Mermaid's init directive) or is
-- @---@ (the opening of front matter, Mermaid's own per-diagram
-- configuration); every other source is 'FromProfile', a source with no
-- non-blank line included. The bytes are decoded leniently for this
-- check alone. From @"\\n  %%{init: {}}%%\\ngraph TD"@ and from
-- @"---\\nconfig: {}\\n---\\ngraph TD"@ it is 'InSource'; from @"graph
-- TD"@ and from @"%%{ init: {}}%%"@, 'FromProfile'.
initLineOf :: ByteString -> InitLine
initLineOf bytes = case dropWhile blank $ textLines $ withoutMark $ decodeLenient bytes of
    line : _ -> ownStyle $ T.dropWhile isSpace line
    [] -> FromProfile
  where
    blank = T.all isSpace
    withoutMark text = fromMaybe text $ T.stripPrefix byteOrderMark text
    byteOrderMark = "\xFEFF"
    ownStyle line
        | initLinePrefix `T.isPrefixOf` line = InSource
        | T.stripEnd line == frontMatterLine = InSource
        | otherwise = FromProfile
    frontMatterLine = "---"


-- | The prepared source's bytes, from the profile's init directive, where
-- the source's init line comes from and the source's bytes as read: the
-- directive's text as UTF-8, a newline, then the source, under
-- 'FromProfile'; the source alone under 'InSource'. A byte-order mark at
-- the source's start is dropped under 'FromProfile', since the directive
-- takes the text's start and a mark after it is no mark. From the
-- directive @%%{init: {}}%%@, 'FromProfile' and @graph TD@ they are
-- @%%{init: {}}%%\\ngraph TD@.
preparedBytes :: InitDirective -> InitLine -> ByteString -> ByteString
preparedBytes directive = \case
    InSource -> id
    FromProfile -> \source -> prefix <> fromMaybe source (BS.stripPrefix byteOrderMark source)
  where
    prefix = TE.encodeUtf8 $ initDirectiveText directive <> "\n"
    byteOrderMark = "\xEF\xBB\xBF"


-- | The image's path: @-o OUT@ as given, else the source's path with its
-- extension replaced by @.png@ (one added where it has none). From
-- @docs/flow.mmd@ and no @OUT@ it is @docs/flow.png@; from @flow@,
-- @flow.png@; from any source and @out.svg@, @out.svg@.
outputPath :: FilePath -> Maybe FilePath -> FilePath
outputPath source = \case
    Just given -> given
    Nothing -> replaceExtension source "png"


-- | The scratch dir: @diagrams@ under the state dir, which holds the
-- working files, a prepared source and a settings file per source, each
-- written over by that source's next render and none read by the tool.
-- From the state dir @/s@ it is @/s/diagrams@.
scratchDirectory :: StateDir -> FilePath
scratchDirectory stateDir = stateFilePath stateDir "diagrams"


-- | Where the prepared source is written: in the scratch dir, named by
-- SRC's canonical path with every @/@ as @-@ ('checkoutKey'), so two
-- sources share no working file, then @.mmd@, so the renderer reads every
-- source as a Mermaid definition and never as Markdown (its help, @mmdc
-- -h@ of mermaid-cli 12.2.0: "Files ending in .md will be treated as
-- Markdown"). From the state dir @/s@ and the canonical path
-- @/w/docs/flow.md@ it is @/s/diagrams/-w-docs-flow.md.mmd@.
preparedSourcePath :: StateDir -> FilePath -> FilePath
preparedSourcePath stateDir canonical = scratchDirectory stateDir </> checkoutKey canonical <> ".mmd"


-- | Where the settings file is written: in the scratch dir, named by
-- SRC's canonical path as the prepared source is, then
-- @.puppeteer.json@. From the state dir @/s@ and the canonical path
-- @/w/docs/flow.md@ it is @/s/diagrams/-w-docs-flow.md.puppeteer.json@.
settingsFilePath :: StateDir -> FilePath -> FilePath
settingsFilePath stateDir canonical = scratchDirectory stateDir </> checkoutKey canonical <> ".puppeteer.json"


-- | The settings file's text: a JSON object with puppeteer's own launch
-- keys, @headless@ and @args@ (puppeteer's LaunchOptions page,
-- pptr.dev/api/puppeteer.launchoptions, puppeteer 26.3.0), from the
-- profile's values; the renderer's wire shape, not the profile's. From
-- @headless = "new"@ and @args = ["--no-sandbox"]@ it is
-- @{"args":["--no-sandbox"],"headless":"new"}@.
settingsFileBytes :: Puppeteer -> ByteString
settingsFileBytes settings =
    LBS.toStrict $ encode $ object ["headless" .= settings.headless, "args" .= settings.args]


-- | The renderer's argv: the profile's program and arguments, then @-i@
-- the prepared source, @-o@ the image and @-p@ the settings file, each
-- its own word, the renderer's own flags (@mmdc -h@ of mermaid-cli
-- 12.2.0: @-i@ the input file, @-o@ the output file, @-p@ the JSON
-- configuration file for puppeteer). From @mmdc@, @/s/f.mmd@, @f.png@
-- and @/s/f.json@ it is @mmdc -i /s/f.mmd -o f.png -p /s/f.json@.
rendererArgv :: Argv -> FilePath -> FilePath -> FilePath -> Argv
rendererArgv renderer prepared image settings =
    Argv
        { program = renderer.program
        , arguments = renderer.arguments <> ["-i", T.pack prepared, "-o", T.pack image, "-p", T.pack settings]
        }


-- | The image as read back after the renderer's zero exit, from its path
-- and its bytes: its size, or 'OutputEmpty' at zero bytes. From
-- @f.png@ and three bytes it is @f.png@ at 3 bytes; from no bytes, the
-- error naming @f.png@.
readBack :: FilePath -> ByteString -> Either DiagramError RenderedData
readBack image imageBytes
    | BS.null imageBytes = Left $ OutputEmpty image
    | otherwise = Right RenderedData {output = image, bytes = BS.length imageBytes}


-- | The last 'tailLength' lines of the renderer's stderr, oldest first,
-- decoded leniently and split on the one line-end rule ('textLines').
-- From 25 lines it is the last 20; from an empty stderr, none.
stderrTail :: ByteString -> [Text]
stderrTail = lastLines tailLength . textLines . decodeLenient
