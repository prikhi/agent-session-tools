{- | How a mutant's text is counted and applied: how many times a text
occurs in a file's text ('occurrences', the overlapping occurrences
counted, so a text that overlaps itself is never read as one), and the
one-occurrence replacement ('applyMutant'). Pure.
-}
module AgentSessionTools.Mutate.Internal.Apply
    ( occurrences
    , applyMutant
    ) where

import Data.Text (Text)

import Data.Text qualified as T


-- | How many times the first text occurs in the second, as the file
-- holds it: every place it starts, overlapping ones each counted (each
-- suffix of the text that opens with it, through 'T.tails'; text's
-- 'T.breakOnAll' counts non-overlapping ones alone), so @aa@ in @aaa@
-- is 2 and not one occurrence whose replacement would be ambiguous.
-- From @count == 1@ in a text that holds it once it is 1; an empty
-- first text is 0, since it starts nowhere.
occurrences :: Text -> Text -> Int
occurrences from text
    | T.null from = 0
    | otherwise = length $ filter (from `T.isPrefixOf`) $ T.tails text


-- | The text with its first occurrence of the first text replaced by the
-- second: the one-occurrence replacement, for a text 'occurrences' counts
-- once. From the texts @count == 1@ and @count >= 1@ over
-- @ok = count == 1@ it is @ok = count >= 1@; a text that holds the first
-- text nowhere comes back as it is.
applyMutant :: Text -> Text -> Text -> Text
applyMutant from to text = case T.breakOn from text of
    (before, rest)
        | T.null rest -> text
        | otherwise -> before <> to <> T.drop (T.length from) rest
