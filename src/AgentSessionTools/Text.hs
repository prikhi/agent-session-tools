{- | The text helpers every renderer and reader shares: a value shown as
'Text', the first line of a text, a count with its noun, a text folded
onto printable ASCII, and bytes decoded leniently. Each has one home
here so no module spells its own.
-}
module AgentSessionTools.Text
    ( showText
    , firstLine
    , count
    , plainAscii
    , decodeLenient
    ) where

import Data.ByteString (ByteString)
import Data.Text (Text)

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


-- | The text with every character replaced by @?@ unless it is printable
-- ASCII (space to tilde) or the newline, so a line the tool echoes but
-- did not write (a log's tail, a process's argv) stays within the
-- character set every output keeps; a report's JSON form keeps the text
-- exact. From @"a\\x2022b"@ (a bullet between two letters) it is @"a?b"@.
plainAscii :: Text -> Text
plainAscii = T.map $ \character ->
    if character == '\n' || (character >= ' ' && character <= '~') then character else '?'


-- | Bytes read as UTF-8, an invalid sequence replaced by U+FFFD rather
-- than refused, for what the tool reads but did not write (a log, a
-- process-table line, a program's output). From @"a\\xffb"@ it is
-- @"a\\xfffdb"@.
decodeLenient :: ByteString -> Text
decodeLenient = TE.decodeUtf8With TE.lenientDecode
