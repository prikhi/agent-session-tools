{- | The text helpers every renderer and reader shares: a value shown as
'Text', the first line of a text, a count with its noun, a number from
decimal digits (read as an unbounded 'Integer', then bounded by 'Int'),
an echoed line with the controls that break a line folded, bytes
decoded leniently, and a word quoted for the shell. Each has one home
here so no module spells its own.
-}
module AgentSessionTools.Text
    ( showText
    , firstLine
    , count
    , readDecimal
    , plainText
    , decodeLenient
    , quoted
    ) where

import Data.ByteString (ByteString)
import Data.Char (isControl, isDigit)
import Data.Text (Text)
import Text.Read (readMaybe)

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


-- | A path or a name in single quotes, so a space in it survives a
-- shell; a single quote inside it is written @'\\''@ (the quote closed,
-- escaped, and opened again), which sh reads as the one character. For
-- a next command the agent pastes as is. From @/a'b c@ it is
-- @'/a'\\''b c'@.
quoted :: Text -> Text
quoted word = "'" <> T.replace "'" "'\\''" word <> "'"
