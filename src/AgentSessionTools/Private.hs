{- | The private terms no text may carry: the terms of every profile on the
machine plus the one term held in code, the attribution trailer. A term
matches anywhere in a line, in any case; a term ending in @\\b@ matches
only where no letter, digit or underscore follows (a word's end). The
pure scan finds the first hit in a text (the pull pre-checks) and every
hit in a text (scan).
-}
module AgentSessionTools.Private
    ( Term
    , mkTerm
    , renderTerm
    , attributionTrailer
    , Hit (..)
    , firstHit
    , everyHit
    , within
    ) where

import Data.Char (isAlphaNum)
import Data.Maybe (listToMaybe)
import Data.Text (Text)

import Data.Text qualified as T


-- | A term to keep out of every text.
data Term = Term
    { spelling :: Text
    -- ^ As configured.
    , core :: Text
    -- ^ Case-folded, without a trailing @\\b@.
    , wordEnd :: Bool
    -- ^ Whether the term matches only at a word's end.
    }
    deriving stock (Eq, Show)


-- | Accept a non-empty term; @\\b@ may only end it.
mkTerm :: Text -> Either Text Term
mkTerm spelling
    | T.null base = Left "a private term must not be empty"
    | "\\b" `T.isInfixOf` base = Left $ "a private term may only end in \\b: " <> spelling
    | otherwise = Right Term {spelling, core = T.toCaseFold base, wordEnd}
  where
    (base, wordEnd) = maybe (spelling, False) (,True) $ T.stripSuffix "\\b" spelling


-- | The term as configured.
renderTerm :: Term -> Text
renderTerm term = term.spelling


-- | The attribution trailer's key, the one term held in code: the owner's
-- law bans the trailer whoever it names, and a session has no human
-- co-author. Spelled in pieces, so the scan over this tree does not find
-- the term in its own definition.
attributionTrailer :: Term
attributionTrailer =
    either (error . T.unpack) id $ mkTerm $ T.intercalate "-" ["Co", "Authored", "By"] <> ":"


-- | A line holding a term.
data Hit = Hit
    { line :: Int
    -- ^ The line's number, counted from 1.
    , text :: Text
    -- ^ The line.
    , term :: Term
    -- ^ The term it holds.
    }
    deriving stock (Eq, Show)


-- | The first line of the text that holds a term, with the first term it
-- holds.
firstHit :: [Term] -> Text -> Maybe Hit
firstHit terms = listToMaybe . everyHit terms


-- | Every line of the text that holds a term, once per term it holds, in
-- line order then term order.
everyHit :: [Term] -> Text -> [Hit]
everyHit terms text =
    [ Hit {line = n, text = l, term}
    | (n, l) <- zip [1 ..] $ T.lines text
    , term <- terms
    , term `within` l
    ]


-- | Whether the term occurs in the line.
within :: Term -> Text -> Bool
within term line = any ends $ drop 1 $ T.splitOn term.core folded
  where
    folded = T.toCaseFold line
    ends after = not term.wordEnd || maybe True (not . wordChar . fst) (T.uncons after)
    wordChar c = isAlphaNum c || c == '_'
