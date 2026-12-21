{- | The private terms: the terms of every profile on the machine plus the
terms built into the tool, the attribution trailer and the attribution
line. No posted text may carry a term. No commit message may carry one
either. No tracked file may carry one, except a profile's term in the
files its allow entry names. A term matches anywhere in a line, in any
letter case; a term ending in @\\b@ matches only where no letter, digit
or underscore follows (a word's end). 'matchesAlike' says whether two
terms match the same lines, however spelled; 'isHeld' whether a term is
one built into the tool. 'everyTerm' is the union a scan runs with; the
pure scan finds the first hit in a text and every hit in a text.
-}
module AgentSessionTools.Private
    ( Term
    , parseTerm
    , renderTerm
    , attributionTrailer
    , attributionLine
    , heldTerms
    , isHeld
    , everyTerm
    , matchesAlike
    , Hit (..)
    , firstHit
    , everyHit
    , within
    ) where

import Data.Aeson (ToJSON (..))
import Data.Char (isAlphaNum)
import Data.List (nub)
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


-- | The term as configured, a string.
instance ToJSON Term where
    toJSON term = toJSON term.spelling


-- | A term from its spelling: not empty, and @\\b@ may only end it.
parseTerm :: Text -> Either Text Term
parseTerm spelling
    | T.null base = Left "a private term must not be empty"
    | "\\b" `T.isInfixOf` base = Left $ "a private term may only end in \\b: " <> spelling
    | otherwise = Right Term {spelling, core = T.toCaseFold base, wordEnd}
  where
    (base, wordEnd) = maybe (spelling, False) (,True) $ T.stripSuffix "\\b" spelling


-- | The term as configured.
renderTerm :: Term -> Text
renderTerm term = term.spelling


-- | The attribution trailer's key, built into the tool: the project bans
-- the trailer whoever it names, and a session has no human co-author.
-- Spelled in pieces, so the scan over this tree does not find the term
-- in its own definition.
attributionTrailer :: Term
attributionTrailer = heldTerm $ T.intercalate "-" ["Co", "Authored", "By"] <> ":"


-- | The attribution line's phrase, built into the tool: the line an agent
-- harness writes into a commit body or a pull request body to name the
-- model, which the project bans as it bans the trailer. Spelled in
-- pieces, so the scan over this tree does not find the phrase in its own
-- definition.
attributionLine :: Term
attributionLine = heldTerm $ T.unwords ["Generated", "with", T.concat ["Cl", "aude"]]


-- | A term built into the tool; its spelling is the tool's, so a refusal
-- is a bug.
heldTerm :: Text -> Term
heldTerm spelling = either (error . T.unpack) id $ parseTerm spelling


-- | The held terms: the ones built into the tool, read from no profile.
-- Every scan runs with them.
heldTerms :: [Term]
heldTerms = [attributionTrailer, attributionLine]


-- | Whether the term is held, that is, built into the tool ('heldTerms'),
-- in any letter case and with the same word end ('matchesAlike').
isHeld :: Term -> Bool
isHeld term = any (matchesAlike term) heldTerms


-- | The union of the term lists plus the terms built into the tool, a
-- repeated spelling kept once: from @[[a, b], [b, c]]@ the terms are the
-- built-in ones, then @a@, @b@, @c@; @Host@ and @hOST@ both stay.
everyTerm :: [[Term]] -> [Term]
everyTerm lists = nub $ heldTerms <> concat lists


-- | Whether two terms match the same lines: the same case-folded text and
-- the same word end, however each is spelled. @Host@ and @hOST@ match
-- alike; @host@ and @host\\b@ do not. '==' compares the spelling too, so
-- two spellings of one term are unequal under it. An allow entry allows a
-- hit only when the entry's term matches the hit's term alike.
matchesAlike :: Term -> Term -> Bool
matchesAlike one other = one.core == other.core && one.wordEnd == other.wordEnd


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
    [ Hit {line = number, text = lineText, term}
    | (number, lineText) <- zip [1 ..] $ T.lines text
    , term <- terms
    , term `within` lineText
    ]


-- | Whether the term occurs in the line.
within :: Term -> Text -> Bool
within term line = any ends $ drop 1 $ T.splitOn term.core folded
  where
    folded = T.toCaseFold line
    ends after = not term.wordEnd || maybe True (not . wordChar . fst) (T.uncons after)
    wordChar c = isAlphaNum c || c == '_'
