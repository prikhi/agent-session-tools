{- | The text helpers every renderer and reader shares: a value shown as
'Text', the first line of a text, a count with its noun, and a text
folded onto printable ASCII. Each has one home here so no module spells
its own.
-}
module AgentSessionTools.Text
    ( showText
    , firstLine
    , count
    , plainAscii
    ) where

import Data.Text (Text)

import Data.Text qualified as T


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


-- | The text with every character outside printable ASCII (space to
-- tilde) and the newline replaced by @?@, so a line the tool echoes but
-- did not write (a log's tail, a process's argv) stays within the
-- character set every output keeps; a report's JSON form keeps the text
-- exact. From @"a\\x2022b"@ (a bullet between two letters) it is @"a?b"@.
plainAscii :: Text -> Text
plainAscii = T.map $ \character ->
    if character == '\n' || (character >= ' ' && character <= '~') then character else '?'
