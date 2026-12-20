{- | Which lines of a body continue the line before them: GitHub renders
a newline in a pull request body as a line break ("Basic writing and
formatting syntax", Line breaks), so a wrapped paragraph posts ragged.
'continuationLines' is conservative: it never flags a line in fenced
code, one that starts a Markdown block or one indented as code, the
blocks as the GitHub Flavored Markdown Spec (github.github.com/gfm/,
0.29-gfm) defines them, 'kind' naming each section; it does flag a
plain line after a list item or a quote. Pure. Why no Markdown parser:
the entry "The wrapped-paragraph refusal is added, lifted from the client's rule".
-}
module AgentSessionTools.Pull.Internal.Wrap
    ( continuationLines
    ) where

import Data.Char (isDigit, isSpace)
import Data.Text (Text)

import Data.Text qualified as T


-- | What a line is, for the check.
data LineKind
    = -- | Nothing but space.
      Blank
    | -- | A fence that opens or closes code.
      Fence
    | -- | Code, a heading, a table row, HTML or a rule: anything may
      -- follow it on its own line.
      Standalone
    | -- | A list item or a quote: a plain line after it continues it.
      Opener
    | -- | Plain text.
      Prose


-- | The numbers, counted from 1, of the lines that continue the line
-- before them (the continuation lines, not the lines they continue): a
-- prose line after a prose line, or after a list item or a quote. The
-- lines are split as 'AgentSessionTools.Pull.Internal.Prechecks.normalizeBody'
-- splits them, a @\\r\\n@ and a lone @\\r@ each a line end, so a body
-- wrapped with carriage returns is as wrapped as one with newlines.
-- From @"one\\ntwo\\n\\nthree"@ the lines are @[2]@; from
-- @"one\\n\\ntwo"@, none; from @"one\\rtwo"@, @[2]@.
continuationLines :: Text -> [Int]
continuationLines body = go False Blank $ zip [1 ..] $ T.lines lineEndsAsSent
  where
    lineEndsAsSent = T.replace "\r" "\n" $ T.replace "\r\n" "\n" body
    -- The loop carries whether a fence is open and the kind of the line
    -- before (Blank at the start).
    go :: Bool -> LineKind -> [(Int, Text)] -> [Int]
    go _ _ [] = []
    go fenced previous ((number, line) : rest)
        | Fence <- found = go (not fenced) Blank rest
        | fenced = go fenced Blank rest
        | Prose <- found, continues previous = number : go fenced Prose rest
        | otherwise = go fenced found rest
      where
        found = kind line
    continues = \case
        Prose -> True
        Opener -> True
        Blank -> False
        Fence -> False
        Standalone -> False


-- | One line's kind, by the first rule that fits, each a section of the
-- GFM spec: blank; code by its indent in columns (Indented code
-- blocks, with a tab reaching the next 'tabStop'); a fence (Fenced
-- code blocks); a heading, a table row or HTML by its first character
-- (ATX headings, Tables, HTML blocks); a rule (Thematic breaks: three
-- or more of one of @-@, @*@, @_@, spaces between allowed); a list item
-- (List items: @-@, @*@, @+@, a number with @.@ or @)@, the marker
-- followed by a space, by a tab (Tabs: a tab after the marker behaves
-- as spaces to the next tab stop) or by nothing, an empty item) or a
-- quote (Block quotes); else prose. From @" \\tcode"@ it is
-- 'Standalone'; from @"   code"@, 'Prose'; from @"-\\tfoo"@ and from
-- @"-"@, 'Opener'.
kind :: Text -> LineKind
kind line
    | T.all isSpace line = Blank
    | indent >= codeIndent = Standalone
    | any (`T.isPrefixOf` stripped) ["```", "~~~"] = Fence
    | any (`T.isPrefixOf` stripped) ["#", "|", "<"] = Standalone
    | isRule = Standalone
    | T.isPrefixOf ">" stripped || listItem = Opener
    | otherwise = Prose
  where
    -- The leading spaces and tabs as columns: a space is one, a tab
    -- reaches the next tab stop.
    indent = foldl' column 0 $ T.unpack $ T.takeWhile (`elem` [' ', '\t']) line
    column used ' ' = used + 1
    column used _ = (used `div` tabStop + 1) * tabStop
    stripped = T.stripStart line
    isRule = T.length compact >= 3 && any (\mark -> T.all (== mark) compact) ['-', '*', '_']
    compact = T.filter (not . isSpace) stripped
    -- A list item: a bullet, or a number with its delimiter, then the
    -- marker's spacing.
    listItem = any bulleted ["-", "*", "+"] || numbered
    bulleted mark = maybe False spaced $ T.stripPrefix mark stripped
    numbered =
        let (digits, after) = T.span isDigit stripped
         in not (T.null digits) && any (\mark -> maybe False spaced $ T.stripPrefix mark after) [".", ")"]
    -- What follows a marker: a space, a tab, or nothing (an empty item).
    spaced after = maybe True ((`elem` [' ', '\t']) . fst) $ T.uncons after


-- | The indent at which a line is code: four columns (the GFM spec, 4.4
-- Indented code blocks: "indented four or more spaces").
codeIndent :: Int
codeIndent = 4


-- | The columns a tab reaches in block structure: the next multiple of
-- four (the GFM spec, 2.2 Tabs: "tabs behave as if they were replaced
-- by spaces with a tab stop of 4 characters").
tabStop :: Int
tabStop = 4
