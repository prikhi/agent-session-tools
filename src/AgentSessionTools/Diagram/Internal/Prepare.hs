{- | What @diagram render@ decides before and after the renderer runs:
where the source's init line comes from ('initLineOf': its first
non-blank line, its leading blanks dropped, starting with
@%%{init:@), the prepared source's bytes ('preparedBytes'), the
image's path ('outputPath'), the scratch paths under the state dir
('scratchDirectory', 'puppeteerConfigPath', 'preparedSourcePath'), the
puppeteer config's text ('puppeteerConfig'), the renderer's argv
('rendererArgv'), the image as read back ('readBack': its size, or an
error at zero bytes) and the last lines of the renderer's stderr
('stderrTail', at most 'tailLength').
-}
module AgentSessionTools.Diagram.Internal.Prepare
    ( initLineOf
    , initLinePrefix
    , preparedBytes
    , outputPath
    , scratchDirectory
    , puppeteerConfigPath
    , preparedSourcePath
    , puppeteerConfig
    , rendererArgv
    , readBack
    , stderrTail
    , tailLength
    ) where

import Data.Aeson (encode, object, (.=))
import Data.ByteString (ByteString)
import Data.Char (isSpace)
import Data.Text (Text)
import System.FilePath (replaceExtension, takeFileName, (</>))

import Data.ByteString qualified as BS
import Data.ByteString.Lazy qualified as LBS
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Diagram.Types (DiagramError (..), InitLine (..), RenderedData (..))
import AgentSessionTools.Process (Argv (..))
import AgentSessionTools.Profile (Puppeteer (..))
import AgentSessionTools.State (StateDir, stateFilePath)
import AgentSessionTools.Text (decodeLenient, textLines)


-- | Where the source's init line comes from: its first non-blank line
-- (a blank line is empty or whitespace alone), its leading blanks
-- dropped, starting with 'initLinePrefix' is 'InSource'; any other
-- source, one with no non-blank line among them, is 'FromProfile'. The
-- bytes are decoded leniently for this check alone. From
-- @"\\n  %%{init: {}}%%\\ngraph TD"@ it is 'InSource'; from @"graph
-- TD"@ and from @"%%{ init: {}}%%"@, 'FromProfile'.
initLineOf :: ByteString -> InitLine
initLineOf bytes = case dropWhile blank $ textLines $ decodeLenient bytes of
    line : _
        | initLinePrefix `T.isPrefixOf` T.dropWhile isSpace line -> InSource
    _ -> FromProfile
  where
    blank = T.all isSpace


-- | The text an init line starts with: @%%{init:@, Mermaid's directive
-- that sets the diagram's configuration.
initLinePrefix :: Text
initLinePrefix = "%%{init:"


-- | The prepared source's bytes, from the profile's init line, where the
-- source's init line comes from and the source's bytes as read: the
-- init line as UTF-8, a newline, then the source, under 'FromProfile';
-- the source alone under 'InSource'. From the init line @%%{init: {}}%%@,
-- 'FromProfile' and @graph TD@ they are @%%{init: {}}%%\\ngraph TD@.
preparedBytes :: Text -> InitLine -> ByteString -> ByteString
preparedBytes profileLine = \case
    InSource -> id
    FromProfile -> (TE.encodeUtf8 (profileLine <> "\n") <>)


-- | The image's path: @-o OUT@ as given, else the source's path with its
-- extension replaced by @.png@ (one added where it has none). From
-- @docs/flow.mmd@ and no @OUT@ it is @docs/flow.png@; from @flow@,
-- @flow.png@; from any source and @out.svg@, @out.svg@.
outputPath :: FilePath -> Maybe FilePath -> FilePath
outputPath source = \case
    Just given -> given
    Nothing -> replaceExtension source "png"


-- | The scratch dir: @diagrams@ under the state dir, which holds the
-- puppeteer config and the prepared source, written over by each run and
-- never read by the tool. From the state dir @/s@ it is @/s/diagrams@.
scratchDirectory :: StateDir -> FilePath
scratchDirectory stateDir = stateFilePath stateDir "diagrams"


-- | Where the puppeteer config is written: @puppeteer.json@ in the
-- scratch dir. From the state dir @/s@ it is @/s/diagrams/puppeteer.json@.
puppeteerConfigPath :: StateDir -> FilePath
puppeteerConfigPath stateDir = scratchDirectory stateDir </> "puppeteer.json"


-- | Where the prepared source is written: the source's own file name
-- under @prepared@ in the scratch dir, its extension kept, since the
-- renderer reads the source's kind from it. From the state dir @/s@ and
-- the source @docs/flow.mmd@ it is @/s/diagrams/prepared/flow.mmd@.
preparedSourcePath :: StateDir -> FilePath -> FilePath
preparedSourcePath stateDir source = scratchDirectory stateDir </> "prepared" </> takeFileName source


-- | The puppeteer config's text: a JSON object with puppeteer's own
-- keys, @headless@ and @args@, from the profile's values; the renderer's
-- wire shape, not the profile's. From @headless = "new"@ and @args =
-- ["--no-sandbox"]@ it is @{"args":["--no-sandbox"],"headless":"new"}@.
puppeteerConfig :: Puppeteer -> ByteString
puppeteerConfig settings =
    LBS.toStrict $ encode $ object ["headless" .= settings.headless, "args" .= settings.args]


-- | The renderer's argv: the profile's program and arguments, then @-i@
-- the prepared source, @-o@ the image and @-p@ the puppeteer config,
-- each its own word. From @mmdc@, @/s/p/f.mmd@, @f.png@ and @/s/c.json@
-- it is @mmdc -i /s/p/f.mmd -o f.png -p /s/c.json@.
rendererArgv :: Argv -> FilePath -> FilePath -> FilePath -> Argv
rendererArgv renderer prepared image config =
    Argv
        { program = renderer.program
        , arguments = renderer.arguments <> ["-i", T.pack prepared, "-o", T.pack image, "-p", T.pack config]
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
-- decoded leniently and split on the one line-end rule. From 25 lines it
-- is the last 20; from an empty stderr, none.
stderrTail :: ByteString -> [Text]
stderrTail bytes = drop (length lines' - tailLength) lines'
  where
    lines' = textLines $ decodeLenient bytes


-- | How many of the renderer's last stderr lines a failure keeps: 20,
-- enough for a syntax error's message and the lines around it.
tailLength :: Int
tailLength = 20
