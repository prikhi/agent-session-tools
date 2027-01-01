{- | The shared text helpers: a value shown as 'Text', the first line of
a text, a text's lines under the one line-end rule ('textLines'), the
last lines of a list of lines as a caller split them ('lastLines'), a count with
its noun, a number from decimal digits (read as an
unbounded 'Integer', refused when it does not fit an 'Int'), an echoed
line with each control that would break it folded to @?@, bytes decoded
leniently, bytes decoded strictly as UTF-8 with the offset where they
stop being UTF-8 ('decodeUtf8Text', for a file the call names whose text
the tool checks), whether bytes are a binary file's (a NUL in the first
'binaryWindow' bytes, 'isBinary'), a word quoted for the shell, rows of
cells in aligned columns ('aligned', each column padded as its
'Padding' says), and the one Markdown code-fence rule ('CodeFence',
'fenceOf', 'closesFence': the CommonMark spec's; a code fence, apart
from the hlint fences of @.hlint.yaml@). Each has one home here so no
module spells its own; 'aligned' is the home of the rows-of-cells form
alone, and a renderer that pads its columns one by one keeps its own
padding.
-}
module AgentSessionTools.Text
    ( showText
    , firstLine
    , textLines
    , lastLines
    , count
    , readDecimal
    , plainText
    , decodeLenient
    , DecodedText (..)
    , decodeUtf8Text
    , isBinary
    , quoted
    , Padding (..)
    , aligned
    , CodeFence
    , fenceMark
    , fenceInfo
    , FenceMark (..)
    , fenceOf
    , closesFence
    ) where

import Control.Monad (guard)
import Data.ByteString (ByteString)
import Data.Char (isControl, isDigit)
import Data.List (transpose)
import Data.Text (Text)
import Text.Read (readMaybe)

import Data.ByteString qualified as BS
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Data.Text.Encoding.Error qualified as TE


-- | A value's 'show' as text: @showText (3 :: Int)@ is @"3"@.
showText :: (Show a) => a -> Text
showText = T.pack . show


-- | The first line of a text, stripped of surrounding space: from
-- @"git version 2.49.0\\nmore"@ it is @"git version 2.49.0"@.
firstLine :: Text -> Text
firstLine = T.strip . T.takeWhile (/= '\n')


-- | A text's lines, the line endings dropped: a line feed, a carriage
-- return followed by one, or a lone carriage return (the CommonMark
-- spec, 0.31.2, section 2.1, the three line endings). The one rule for
-- every line the tool reads for its content (a body's wrap check and
-- its normalization, a script, a fenced block, a hint); a line keeps
-- its blanks. From @"a\\r\\nb\\rc\\n"@ the lines are @["a", "b", "c"]@;
-- from @""@, none.
textLines :: Text -> [Text]
textLines = T.lines . T.replace "\r" "\n" . T.replace "\r\n" "\n"


-- | The last lines of a list of lines, as many as the count asks, oldest
-- first, the lines as the caller split them; every line when there are
-- fewer. From 2 and @["a", "b", "c"]@ they are @["b", "c"]@; from 2 and
-- @["a"]@, @["a"]@.
lastLines :: Int -> [Text] -> [Text]
lastLines wanted lines' = drop (length lines' - wanted) lines'


-- | A count with its noun: @1 file@, @2 files@.
count :: Int -> Text -> Text
count number noun = showText number <> " " <> noun <> (if number == 1 then "" else "s")


-- | The number a text of decimal digits alone spells, when it fits an
-- 'Int': the digits are read as an unbounded 'Integer' first, since a
-- read at 'Int' wraps a number past its range ('readMaybe' reads
-- @18446744073709551616@, 2^64, as 0); a sign, a space or a letter is
-- refused. From @"255"@ it is 255; @""@, @"-1"@, @" 3"@, @"3a"@ and
-- @"18446744073709551616"@ are 'Nothing'.
readDecimal :: Text -> Maybe Int
readDecimal digits
    | not (T.null digits) && T.all isDigit digits
    , Just number <- unbounded
    , number <= fromIntegral (maxBound :: Int) =
        Just $ fromIntegral number
    | otherwise = Nothing
  where
    unbounded = readMaybe (T.unpack digits) :: Maybe Integer


-- | A line the tool echoes but did not write (a log's line, a dirty-tree
-- row, a process's argv, a path), with each character that would break
-- the line folded to @?@: every control but the tab ('isControl': C0, DEL
-- and the C1 controls, the newline among them), the line separator
-- (U+2028) and the paragraph separator (U+2029). The tab stays; an
-- indented line keeps its shape. Printable text stays as it is, ASCII or
-- not; so does the U+FFFD a lenient decode leaves. A log, the one echo
-- that is many lines, is folded line by line; its own newlines stay. A
-- report's JSON form keeps the text exact. From @"a\\tb\\rc\\x2022d"@ it
-- is @"a\\tb?c\\x2022d"@.
plainText :: Text -> Text
plainText = T.map $ \character -> if breaksLine character then '?' else character
  where
    breaksLine character =
        character /= '\t' && (isControl character || character `elem` ['\x2028', '\x2029'])


-- | Bytes read as UTF-8, an invalid sequence replaced by U+FFFD rather
-- than refused, for what the tool reads but did not write (a log, a
-- process-table line, a program's output). From @"a\\xffb"@ it is
-- @"a\\xfffdb"@.
decodeLenient :: ByteString -> Text
decodeLenient = TE.decodeUtf8With TE.lenientDecode


-- | A file's bytes once decoded strictly: the text, or where the bytes
-- stop being UTF-8.
data DecodedText
    = -- | The file as text.
      Decoded Text
    | -- | The file is not UTF-8: the offset in bytes where the valid
      -- prefix ends.
      NotUtf8At Int
    deriving stock (Eq, Show)


-- | A file's bytes as text: UTF-8, strictly, through text's
-- 'TE.decodeUtf8''; an invalid sequence, or a multi-byte sequence the
-- file ends in the middle of, is 'NotUtf8At' the offset in bytes where
-- the valid prefix ends ('TE.validateUtf8Chunk': the length of the
-- longest prefix that is valid UTF-8), never replaced. From @"a\\xffb"@
-- it is @NotUtf8At 1@; from @"caf\\xc3\\xa9"@, @Decoded "caf\\x00e9"@.
decodeUtf8Text :: ByteString -> DecodedText
decodeUtf8Text bytes = case TE.decodeUtf8' bytes of
    Right text -> Decoded text
    Left _ -> NotUtf8At $ fst $ TE.validateUtf8Chunk bytes


-- | Whether the bytes are a binary file's: a NUL byte in the first
-- 'binaryWindow' bytes. From @"a\\0b"@ it is 'True'; from plain text,
-- 'False'.
isBinary :: ByteString -> Bool
isBinary = BS.elem 0 . BS.take binaryWindow


-- | How many leading bytes decide whether a file is binary: 8000, git's
-- own rule (@FIRST_FEW_BYTES@ in @xdiff-interface.c@, which
-- @buffer_is_binary@ applies).
binaryWindow :: Int
binaryWindow = 8000


-- | A path or a name in single quotes, so a space in it survives a
-- shell; a single quote inside it is written @'\\''@ (the quote closed,
-- escaped, and opened again), which sh reads as the one character. For
-- a next command the agent pastes as is. From @/a'b c@ it is
-- @'/a'\\''b c'@.
quoted :: Text -> Text
quoted word = "'" <> T.replace "'" "'\\''" word <> "'"


-- | How a column's cells are padded.
data Padding
    = -- | Padded on the right to the column's width.
      PadRight
    | -- | Padded on the left to the column's width.
      PadLeft
    | -- | Left as it is.
      NoPad


-- | Rows in aligned columns: each row becomes one line, its cells joined
-- by two spaces; each column is as wide as its widest cell, and each
-- cell is padded as its column's 'Padding' says. A row keeps only as
-- many cells as there are paddings, the cells after them dropped; a row
-- shorter than the others ends at its last cell. From the paddings
-- @[PadRight, PadLeft]@ over the rows @[["a", "1"], ["bb", "10"]]@ the
-- lines are @a    1@ and @bb  10@.
aligned :: [Padding] -> [[Text]] -> [Text]
aligned paddings rows = map layout rows
  where
    widths = map (maximum . map T.length) $ transpose rows
    layout cells = T.intercalate "  " $ zipWith3 pad paddings widths cells
    pad padding width cell = case padding of
        PadRight -> T.justifyLeft width ' ' cell
        PadLeft -> T.justifyRight width ' ' cell
        NoPad -> cell


-- | A Markdown code fence, as the CommonMark spec reads one (0.31.2,
-- section 4.5, Fenced code blocks): at least three backticks or at
-- least three tildes, "preceded by up to three spaces of indentation",
-- with the rest of the line its info string, "trimmed of leading and
-- trailing spaces or tabs". Built by 'fenceOf' alone (neither its
-- constructor nor its fields are exported, so no record update builds
-- one either), so every value is a fence some line opened; read
-- through 'fenceMark' and 'fenceInfo', its width observed through
-- 'closesFence'.
data CodeFence = CodeFence
    { mark :: FenceMark
    -- ^ The fence's character.
    , width :: Int
    -- ^ How many of them: three or more.
    , info :: Text
    -- ^ The info string; empty when the line holds none.
    }
    deriving stock (Eq, Show)


-- | The fence's character.
fenceMark :: CodeFence -> FenceMark
fenceMark fence = fence.mark


-- | The fence's info string; empty when the line held none.
fenceInfo :: CodeFence -> Text
fenceInfo fence = fence.info


-- | The character a code fence is made of.
data FenceMark
    = -- | @`@.
      Backtick
    | -- | @~@.
      Tilde
    deriving stock (Eq, Show, Bounded, Enum)


-- | The code fence a line is, when it is one. Not a fence: four or
-- more spaces of indent, a tab in the indent, fewer than three marks,
-- or a backtick fence whose info string holds a backtick (the spec:
-- "it may not contain any backtick characters"). From @```sh@ it is a
-- backtick fence of width 3 with the info @sh@; from @  ~~~~@, a tilde
-- fence of width 4 with no info; from @    ```@ (four spaces), @``@
-- and @``` a`b@, 'Nothing'.
fenceOf :: Text -> Maybe CodeFence
fenceOf line = do
    let (indent, unindented) = T.span (== ' ') line
    guard $ T.length indent <= 3
    (first, _) <- T.uncons unindented
    mark <- markOf first
    let (marks, rest) = T.span (== first) unindented
        info = T.dropAround (\character -> character == ' ' || character == '\t') rest
    guard $ T.length marks >= 3
    guard $ mark /= Backtick || not ('`' `T.elem` info)
    pure CodeFence {mark, width = T.length marks, info}
  where
    markOf = \case
        '`' -> Just Backtick
        '~' -> Just Tilde
        _ -> Nothing


-- | Whether a line closes the block the fence opened: a fence "of the
-- same type as the code block began with", "with at least as many
-- backticks or tildes as the opening code fence", which "may be
-- followed only by spaces or tabs" (so a line with an info string
-- closes nothing). From the opening @````@, the line @```@ does not
-- close and @`````@ does; from @```@, @~~~@ and @```sh@ do not.
closesFence :: CodeFence -> Text -> Bool
closesFence open line = case fenceOf line of
    Just closing -> closing.mark == open.mark && closing.width >= open.width && T.null closing.info
    Nothing -> False
