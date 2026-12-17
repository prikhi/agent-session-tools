{- | The two text helpers every renderer and reader shares: a value shown
as 'Text', and the first line of a text. Each has one home here so no
module spells its own.
-}
module AgentSessionTools.Text
    ( showText
    , firstLine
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
