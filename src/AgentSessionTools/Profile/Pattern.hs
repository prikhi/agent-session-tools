{- | A profile's regular expression: 'Pattern' (regex-tdfa syntax),
compiled once from its source as written ('parsePattern') or from a
text taken literally ('literalPattern'), equal when the sources are; it
answers its source ('patternSource'), whether it matches
('patternMatches') and where its first match starts
('patternMatchStart'), and, inside, how many groups it has; and a
pattern with a group ('GroupedPattern', whose parser beside it, the one
way in, refuses one with none, and which answers the pattern inside,
'groupedPattern'), which answers what its first group captured
('patternGroup'). Re-exported by
"AgentSessionTools.Profile.Types" beside the tables that hold one.
-}
module AgentSessionTools.Profile.Pattern
    ( Pattern
    , parsePattern
    , literalPattern
    , patternSource
    , patternMatches
    , patternMatchStart
    , GroupedPattern
    , parseGroupedPattern
    , groupedPattern
    , patternGroup
    ) where

import Data.Array (bounds)
import Data.Bifunctor (first)
import Data.Text (Text)
import Text.Regex.TDFA (Regex, defaultCompOpt, defaultExecOpt, match, matchOnceText, matchTest)
import Text.Regex.TDFA.Common (Regex (regex_groups))

import Data.Text qualified as T
import Text.Regex.TDFA.Text qualified as Regex


-- | A regular expression (regex-tdfa syntax), compiled once when built;
-- equal when the sources are, since every pattern is compiled with
-- regex-tdfa's default options ('parsePattern').
data Pattern = Pattern
    { source :: Text
    -- ^ As written.
    , compiled :: Regex
    -- ^ The compiled form every query runs ('patternMatches',
    -- 'patternMatchStart', 'patternGroup' and 'patternGroupCount').
    }


-- | Equal when the sources are.
instance Eq Pattern where
    first' == second = first'.source == second.source


-- | The source, as a constructor call.
instance Show Pattern where
    show held = "Pattern " <> show held.source


-- | A pattern from its source, compiled with regex-tdfa's defaults
-- (@Text.Regex.TDFA.Common@'s @defaultCompOpt@: case-sensitive,
-- @multiline@ on, so @^@ and @$@ match at every line boundary of a
-- multi-line text, and @.@ and a negated class stop at a newline); the
-- error says what regex-tdfa refused.
parsePattern :: Text -> Either Text Pattern
parsePattern source =
    first (\why -> "not a regex: " <> T.pack why) $
        Pattern source <$> Regex.compile defaultCompOpt defaultExecOpt source


-- | A pattern matching a text literally: each of regex-tdfa's special
-- characters (@\\ ^ $ . | ? * + ( ) [ ] { }@) gets a backslash before
-- it, and the escaped text is the source, compiled as 'parsePattern'
-- compiles one. The compile cannot refuse an escaped text (every
-- special character is escaped), so the refusal is unreachable. From
-- @/srv/a.b+c@ the source is @/srv/a\\.b\\+c@, which matches
-- @ls /srv/a.b+c/run@ and not @ls /srv/aXb+c/run@.
literalPattern :: Text -> Pattern
literalPattern text =
    either (error . T.unpack . ("a literal pattern does not compile: " <>)) id $ parsePattern escaped
  where
    escaped = T.concatMap escapedCharacter text
    escapedCharacter character
        | character `elem` specials = T.pack ['\\', character]
        | otherwise = T.singleton character
    specials = "\\^$.|?*+()[]{}" :: String


-- | The pattern as written.
patternSource :: Pattern -> Text
patternSource held = held.source


-- | Whether the pattern matches anywhere in the text.
patternMatches :: Pattern -> Text -> Bool
patternMatches held = matchTest held.compiled


-- | Where the pattern's first match starts in the text: the offset in
-- characters, from 0, of the leftmost match; 'Nothing' when it matches
-- nowhere. From the pattern @b+@ over @aabba@ it is @Just 2@; over
-- @aaa@, 'Nothing'.
patternMatchStart :: Pattern -> Text -> Maybe Int
patternMatchStart held text = (\(before, _, _) -> T.length before) <$> matchOnceText held.compiled text


-- | How many groups the pattern has, from regex-tdfa's compiled form
-- (@Text.Regex.TDFA.Common@'s 'Regex', its @regex_groups@ array, which
-- runs from 1 to the last group, so the count is its upper bound). From
-- @b(c+)@ it is 1; from @FAIL@, 0.
patternGroupCount :: Pattern -> Int
patternGroupCount held = snd $ bounds $ regex_groups held.compiled


-- | A pattern with at least one group, as 'parseGroupedPattern', the one
-- way in, admits it, so its first group is there to read; equal when
-- the sources are.
newtype GroupedPattern = GroupedPattern {unGroupedPattern :: Pattern}
    deriving stock (Eq, Show)


-- | A grouped pattern from its source: 'parsePattern', then the refusal
-- of a pattern with no group. From @^ +(.*): FAIL@ it is that pattern;
-- @FAIL@ is refused, since nothing in it captures.
parseGroupedPattern :: Text -> Either Text GroupedPattern
parseGroupedPattern source = do
    held <- parsePattern source
    if patternGroupCount held == 0
        then Left "give a regex with a group for the test's name, which this one lacks"
        else Right $ GroupedPattern held


-- | The pattern inside, as 'parseGroupedPattern' admitted it: with a
-- group.
groupedPattern :: GroupedPattern -> Pattern
groupedPattern held = held.unGroupedPattern


-- | What the pattern's first group captured at its first match in the
-- text; 'Nothing' when it matches nowhere (regex-tdfa's 'match' at the
-- @(Text, Text, Text, [Text])@ instance of @RegexContext@: the text
-- before the match, the match, the text after it, and the groups in
-- order). From the pattern
-- @^[[:space:]]+(.*[^[:space:]]):[[:space:]]+FAIL( \\([0-9.]+s\\))?$@ over
-- @  a: b:   FAIL (0.02s)@ the group is @a: b@; over
-- @Test suite x: FAIL@ and over @  a: FAIL b:   OK (0.02s)@, 'Nothing'.
patternGroup :: GroupedPattern -> Text -> Maybe Text
patternGroup held text = case match held.unGroupedPattern.compiled text :: (Text, Text, Text, [Text]) of
    (_, _, _, group : _) -> Just group
    _ -> Nothing
