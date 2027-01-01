{- | What @diagram render@ decides before and after the renderer runs:
what it refuses before any read ('outputRefusal': an OUT of @-@) and
after SRC and OUT are resolved ('sourceRefusal': an OUT whose canonical
path is SRC's); where the source's init line comes from ('initLineOf':
its first non-blank line, a byte-order mark and its leading whitespace
dropped, starting with 'initLinePrefix', Mermaid's init directive, or
opening front matter whose block holds a @config:@ line at its top
level); the prepared source's bytes ('preparedBytes': the profile's
directive before the source, or after its front matter); the image's
path ('outputPath') and whether a refusal has a next command, the call
without @-o@ ('defaultOutputRerun'); the working files under the state
dir ('scratchDirectory', 'workingFileKey': a digest of the source's
canonical path, the file name of that path before it where the name
fits, 'preparedSourcePath', 'settingsFilePath', 'workingFilesFor'); the
settings file's text ('settingsFileBytes'); the renderer's argv
('rendererArgv'); the image as read back ('readBack': its size, or an
error at zero bytes); and the renderer's stderr's last lines
('stderrTail', at most 'tailLength').
-}
module AgentSessionTools.Diagram.Internal.Prepare
    ( outputRefusal
    , sourceRefusal
    , ResolvedPath (..)
    , initLineOf
    , preparedBytes
    , outputPath
    , defaultOutputRerun
    , scratchDirectory
    , workingFileKey
    , preparedSourcePath
    , settingsFilePath
    , workingFilesFor
    , settingsFileBytes
    , rendererArgv
    , readBack
    , stderrTail
    ) where

import Crypto.Hash (MD5 (..), hashWith)
import Data.Aeson (encode, object, (.=))
import Data.ByteString (ByteString)
import Data.Char (isSpace)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import System.FilePath (replaceExtension, takeFileName, (</>))

import Data.ByteString qualified as BS
import Data.ByteString.Lazy qualified as LBS
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Diagram.Types
    ( DiagramError (..)
    , InitLine (..)
    , OutputEmptyData (..)
    , OutputIsSourceData (..)
    , RenderRefusal (..)
    , RenderedData (..)
    , WorkingFiles (..)
    , tailLength
    )
import AgentSessionTools.Files (nameLengthMax, temporarySuffix)
import AgentSessionTools.Process (Argv (..))
import AgentSessionTools.Profile (InitDirective, Puppeteer (..), initDirectiveText, initLinePrefix)
import AgentSessionTools.State (StateDir, stateFilePath)
import AgentSessionTools.Text (decodeLenient, lastLines, textLines)


-- | What a render refuses before any read, from SRC and the image's
-- path, each as given: the image path @-@, which the renderer reads as
-- its standard output. From @flow.mmd@ and @-@ it is
-- 'OutputIsStandardOutput' naming @flow.mmd@; from @flow.mmd@ and
-- @flow.png@, none.
outputRefusal :: FilePath -> FilePath -> Maybe RenderRefusal
outputRefusal source image
    | image == standardOutput = Just $ OutputIsStandardOutput source
    | otherwise = Nothing
  where
    standardOutput = "-"


-- | What a render refuses after SRC and the image's path are resolved,
-- from each path as given and as its canonical path: an image path whose
-- canonical path is SRC's, so the renderer would write over the source,
-- whichever spelling reached it (an absolute path, a @..@, a symbolic
-- link; a hard link is a canonical path of its own and passes). From
-- @flow.mmd@ and @/w/flow.mmd@, both resolved to @/w/flow.mmd@, it is
-- 'OutputIsSource'; from @flow.mmd@ and @flow.png@, none.
sourceRefusal :: ResolvedPath -> ResolvedPath -> Maybe RenderRefusal
sourceRefusal source image
    -- TODO: a hard link to SRC has a canonical path of its own, so an OUT
    -- hard-linked to SRC passes and the renderer writes over the source.
    -- When a friction line records such an overwrite, hold the two files'
    -- identities (device and inode, a status read the Files effect would
    -- gain) against each other (the Doubts of the diagram render entry in
    -- docs/agents/decisions.md).
    | source.canonical == image.canonical = Just $ OutputIsSource same
    | otherwise = Nothing
  where
    same = OutputIsSourceData {source = source.given, output = image.given, canonical = source.canonical}


-- | A path as the call gave it and as it resolved.
data ResolvedPath = ResolvedPath
    { given :: FilePath
    -- ^ The path as the call gave it.
    , canonical :: FilePath
    -- ^ Its canonical path, symbolic links resolved, as the @Files@ effect's
    -- @canonicalPath@ read it.
    }
    deriving stock (Eq, Show)


-- | Where the source's init line comes from: its first non-blank line (a
-- blank line is empty or whitespace alone), with a byte-order mark at the
-- text's start and the line's leading whitespace dropped, is 'InSource'
-- when it starts with 'initLinePrefix' (Mermaid's init directive), or
-- when it opens front matter (a line that is @---@ with its blanks
-- dropped, up to the next such line) whose block holds a line starting
-- @config:@ at column zero, the block's top level (Mermaid's per-diagram
-- configuration is a top-level key of the block; an indented @config:@ is
-- a nested key); every other source is 'FromProfile': a front matter with
-- no top-level @config:@ line (a @title:@ alone, an indented @config:@), a
-- block with no closing line, and a source with no non-blank line among
-- them. The bytes are decoded leniently for this check alone. From
-- @"\\n  %%{init: {}}%%\\ngraph TD"@ and from
-- @"---\\nconfig: {}\\n---\\ngraph TD"@ it is 'InSource'; from
-- @"---\\ntitle: T\\n---\\ngraph TD"@, @"---\\ntitle: T\\n  config: {}\\n---\\n"@,
-- @"graph TD"@ and @"%%{ init: {}}%%"@, 'FromProfile'.
initLineOf :: ByteString -> InitLine
initLineOf bytes = case dropWhile isBlank $ lineTexts bytes of
    line : _ -> ownStyle $ T.dropWhile isSpace line
    [] -> FromProfile
  where
    ownStyle line
        -- TODO: Mermaid's tolerance of whitespace inside the directive
        -- (%%{ init:) is not read, so such a source gets the profile's
        -- line too. When a session records in a friction line what such
        -- a source renders, amend this clause and the Doubts of the
        -- diagram render entry in docs/agents/decisions.md.
        | initLinePrefix `T.isPrefixOf` line = InSource
        | any holdsConfig $ frontMatterOf bytes = InSource
        | otherwise = FromProfile
    holdsConfig frontMatter = any (T.isPrefixOf configKey) frontMatter.block
    configKey = "config:"


-- | The prepared source's bytes, from the profile's init directive, where
-- the source's init line comes from and the source's bytes as read:
-- under 'FromProfile', the directive's text as UTF-8 and a newline, after
-- the closing line of the source's front matter where it opens with one
-- (a @title:@ alone), a newline first where that line has no line end,
-- else before the source, a byte-order mark at the source's start then
-- dropped, since the directive takes the text's start and a mark after it
-- is no mark; the source alone under 'InSource'. From the directive
-- @%%{init: {}}%%@, 'FromProfile' and @graph TD@ they are
-- @%%{init: {}}%%\\ngraph TD@; from @---\\ntitle: T\\n---\\ngraph TD@,
-- @---\\ntitle: T\\n---\\n%%{init: {}}%%\\ngraph TD@.
preparedBytes :: InitDirective -> InitLine -> ByteString -> ByteString
preparedBytes directive = \case
    InSource -> id
    FromProfile -> \source -> case frontMatterOf source of
        Just frontMatter ->
            let (opening, rest) = BS.splitAt frontMatter.through source
             in opening <> lineEndAfter opening <> prefix <> rest
        Nothing -> prefix <> fromMaybe source (BS.stripPrefix byteOrderMark source)
  where
    prefix = TE.encodeUtf8 $ initDirectiveText directive <> "\n"
    byteOrderMark = "\xEF\xBB\xBF"
    lineEndAfter opening
        | "\n" `BS.isSuffixOf` opening || "\r" `BS.isSuffixOf` opening = ""
        | otherwise = "\n"


-- | A source's front matter, where its first non-blank line opens one and
-- a later line closes it.
data FrontMatter = FrontMatter
    { block :: [Text]
    -- ^ The block's lines between the opening and the closing line, each
    -- decoded leniently, its line end dropped.
    , through :: Int
    -- ^ The source's length in bytes up to and including the closing line
    -- and its line end.
    }


-- | The source's front matter: its first non-blank line a fence (a line
-- that is @---@ with its blanks dropped), up to the next fence line; none
-- where the first non-blank line is no fence or no line closes the block.
-- From @"---\\ntitle: T\\n---\\ngraph TD\\n"@ it is the block
-- @["title: T"]@ through 17 bytes; from @"---\\ntitle: T\\n"@, none.
frontMatterOf :: ByteString -> Maybe FrontMatter
frontMatterOf bytes = case span (isBlank . snd) $ zip (sourceLines bytes) (lineTexts bytes) of
    (leading, opening : afterOpening)
        | fence $ snd opening
        , (block, closing : _) <- break (fence . snd) afterOpening ->
            Just
                FrontMatter
                    { block = map snd block
                    , through = sum $ map (BS.length . fst) $ leading <> [opening] <> block <> [closing]
                    }
    _ -> Nothing
  where
    fence line = T.strip line == "---"


-- | The source's lines as bytes, each with its line end (a newline, a
-- carriage return and a newline, or a lone carriage return), the last
-- without one where the source does not end in one: the one line-end rule
-- of 'textLines', kept in bytes so a place in the lines is a place in the
-- source. From @"a\\r\\nb\\rc"@ they are @["a\\r\\n", "b\\r", "c"]@.
sourceLines :: ByteString -> [ByteString]
sourceLines bytes
    | BS.null bytes = []
    | otherwise = line : sourceLines rest
  where
    (content, afterContent) = BS.break (\byte -> byte == 10 || byte == 13) bytes
    endLength
        | "\r\n" `BS.isPrefixOf` afterContent = 2
        | BS.null afterContent = 0
        | otherwise = 1
    (line, rest) = BS.splitAt (BS.length content + endLength) bytes


-- | The source's lines as text: each of 'sourceLines' decoded leniently,
-- its line end dropped, and a byte-order mark dropped from the first, at
-- the text's start. From @"\\xEF\\xBB\\xBFa\\r\\nb"@ they are
-- @["a", "b"]@.
lineTexts :: ByteString -> [Text]
lineTexts bytes = case map (T.dropWhileEnd (`elem` ['\n', '\r']) . decodeLenient) $ sourceLines bytes of
    first : rest -> fromMaybe first (T.stripPrefix "\xFEFF" first) : rest
    [] -> []


-- | Whether a line is blank: empty, or whitespace alone.
isBlank :: Text -> Bool
isBlank = T.all isSpace


-- | The image's path: @-o OUT@ as given, else the source's path with its
-- extension replaced by @.png@ (one added where it has none). From
-- @docs/flow.mmd@ and no @OUT@ it is @docs/flow.png@; from @flow@,
-- @flow.png@; from any source and @out.svg@, @out.svg@.
outputPath :: FilePath -> Maybe FilePath -> FilePath
outputPath source = \case
    Just given -> given
    Nothing -> replaceExtension source "png"


-- | The source a refusal's next command, the call without @-o@, names,
-- so it takes the default image path ('outputPath' with no @-o@): SRC
-- itself, as given, where that default is not SRC's own path; none, so no
-- next command, for a source whose name ends in @.png@, whose default is
-- itself. From @docs/flow.mmd@ it is @docs/flow.mmd@; from @pic.png@,
-- none.
defaultOutputRerun :: FilePath -> Maybe FilePath
defaultOutputRerun source
    | outputPath source Nothing == source = Nothing
    | otherwise = Just source


-- | The scratch dir: @diagrams@ under the state dir, which holds the
-- working files, a prepared source and a settings file per source, each
-- written over by that source's next render and none read by the tool.
-- From the state dir @/s@ it is @/s/diagrams@.
scratchDirectory :: StateDir -> FilePath
scratchDirectory stateDir = stateFilePath stateDir "diagrams"


-- | The working files' key, from SRC's canonical path: the MD5 digest of
-- the path's text as UTF-8 bytes, as 32 lowercase hex characters
-- (@crypton@'s 'hashWith' 'MD5', the digest's 'Show' text), preceded by
-- the file name of that path and @-@ when the longest name a working file
-- takes, @\<name\>-\<digest\>.puppeteer.json@ with 'temporarySuffix' after
-- it, counted in UTF-8 bytes, is at most 'nameLengthMax'; else the digest
-- alone. So each canonical path whose bytes are UTF-8 has one key, a
-- collision of the digest aside (a byte that is not UTF-8 reaches the
-- path's text as a surrogate escape, which @T.pack@ folds to U+FFFD, so
-- two such paths can share a key), and no working file's name, nor its
-- temporary's, passes the file system's limit. From @/w/docs/flow.mmd@ it
-- is @flow.mmd-a7d5928cab0e445a286eafae93ceac50@, the digest
-- @printf %s /w/docs/flow.mmd | md5sum@ prints; a file name past 203
-- bytes gives the digest alone.
workingFileKey :: FilePath -> FilePath
workingFileKey canonical
    | byteLength (named <> settingsSuffix <> temporarySuffix) <= nameLengthMax = named
    | otherwise = digest
  where
    named = takeFileName canonical <> "-" <> digest
    -- TODO: the digest reads the path's text, so two paths differing only
    -- in a byte that is not UTF-8 share a key. When a friction line names
    -- such a source, digest the path's own bytes (System.OsPath's
    -- encodeWith under a round-tripping encoding) (the Doubts of the
    -- diagram render entry in docs/agents/decisions.md).
    digest = show $ hashWith MD5 $ TE.encodeUtf8 $ T.pack canonical
    byteLength = BS.length . TE.encodeUtf8 . T.pack


-- | Where the prepared source is written: in the scratch dir, named by
-- the working files' key ('workingFileKey'), then @.mmd@, so the renderer
-- reads every source as a Mermaid definition and never as Markdown (its
-- help, @mmdc -h@ of mermaid-cli 12.2.0: "Files ending in .md will be
-- treated as Markdown"). From the state dir @/s@ and the key @k@ it is
-- @/s/diagrams/k.mmd@.
preparedSourcePath :: StateDir -> FilePath -> FilePath
preparedSourcePath stateDir key = scratchDirectory stateDir </> key <> preparedSuffix


-- | Where the settings file is written: in the scratch dir, named by the
-- working files' key, then @.puppeteer.json@. From the state dir @/s@ and
-- the key @k@ it is @/s/diagrams/k.puppeteer.json@.
settingsFilePath :: StateDir -> FilePath -> FilePath
settingsFilePath stateDir key = scratchDirectory stateDir </> key <> settingsSuffix


-- | The two working files of the source at a canonical path, under the
-- state dir: 'preparedSourcePath' and 'settingsFilePath' over its
-- 'workingFileKey'. From the state dir @/s@ and @/w/docs/flow.mmd@ they
-- are @/s/diagrams/flow.mmd-a7d5928cab0e445a286eafae93ceac50.mmd@ and the
-- same key then @.puppeteer.json@.
workingFilesFor :: StateDir -> FilePath -> WorkingFiles
workingFilesFor stateDir canonical =
    WorkingFiles {preparedSource = preparedSourcePath stateDir key, settingsFile = settingsFilePath stateDir key}
  where
    key = workingFileKey canonical


-- | What the prepared source's name adds to the key: @.mmd@.
preparedSuffix :: FilePath
preparedSuffix = ".mmd"


-- | What the settings file's name adds to the key: @.puppeteer.json@, the
-- longer of the two suffixes.
settingsSuffix :: FilePath
settingsSuffix = ".puppeteer.json"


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


-- | The image as read back after the renderer's zero exit, from the
-- render's working files, the image's path and its bytes: its size, or
-- 'OutputEmpty' at zero bytes. From @f.png@ and three bytes it is
-- @f.png@ at 3 bytes; from no bytes, the error naming @f.png@ and the
-- working files.
readBack :: WorkingFiles -> FilePath -> ByteString -> Either DiagramError RenderedData
readBack workingFiles image imageBytes
    | BS.null imageBytes = Left $ OutputEmpty OutputEmptyData {image, workingFiles}
    | otherwise = Right RenderedData {output = image, bytes = BS.length imageBytes}


-- | The last 'tailLength' lines of the renderer's stderr, oldest first,
-- decoded leniently and split on the one line-end rule ('textLines').
-- From 25 lines it is the last 20; from an empty stderr, none.
stderrTail :: ByteString -> [Text]
stderrTail = lastLines tailLength . textLines . decodeLenient
