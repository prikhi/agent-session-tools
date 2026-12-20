{- | Which lines of a body continue the line before them: GitHub renders
a newline in a pull request body as a line break ("Basic writing and
formatting syntax", Line breaks: in issues, pull requests and
discussions a line break is rendered where it is written), so a
paragraph wrapped at a width shows as ragged short lines.
'continuationLines' is conservative: it never flags a line in fenced
code, a line that starts a Markdown block (a list item, a quote, a
heading, a table row, HTML, a rule) or a line indented four spaces or
more (code). It does flag a plain line after a list item or a quote, as
continuing it. The block rules copy the GitHub Flavored Markdown Spec
(github.github.com/gfm/, 0.29-gfm): Indented code blocks ('codeIndent'
= 4; a tab counts to a tab stop of 4, the spec's Tabs section), Fenced
code blocks, ATX headings, Thematic breaks, HTML blocks, Tables, Block
quotes, List items. The Markdown parsers on Hackage (@commonmark@'s
@Commonmark.Blocks@, @cmark@) were read and refused: a block parser is
a dependency of its own for a conservative six-kind line classifier;
the entry "The wrapped-paragraph refusal is added, lifted from the
client's rule" in @docs/agents/decisions.md@. Pure; the pre-checks of
"AgentSessionTools.Pull.Internal.Prechecks" call it.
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


-- | One line's kind, by the first rule that fits: blank; code by its
-- indent (four spaces or a tab); a fence; a heading, a table row or
-- HTML by its first character; a rule (three or more of one of @-@,
-- @*@, @_@, spaces between allowed); a list item (@-@, @*@, @+@, a
-- number with @.@ or @)@) or a quote; else prose.
kind :: Text -> LineKind
kind line
    | T.all isSpace line = Blank
    | indent >= codeIndent || "\t" `T.isPrefixOf` line = Standalone
    | any (`T.isPrefixOf` stripped) ["```", "~~~"] = Fence
    | any (`T.isPrefixOf` stripped) ["#", "|", "<"] = Standalone
    | isRule = Standalone
    | any (`T.isPrefixOf` stripped) ["- ", "* ", "+ ", ">"] || numbered = Opener
    | otherwise = Prose
  where
    indent = T.length $ T.takeWhile (== ' ') line
    stripped = T.stripStart line
    isRule = T.length compact >= 3 && any (\mark -> T.all (== mark) compact) ['-', '*', '_']
    compact = T.filter (not . isSpace) stripped
    numbered =
        let (digits, after) = T.span isDigit stripped
         in not (T.null digits) && any (`T.isPrefixOf` after) [". ", ") "]


-- | The indent at which a line is code: four spaces (the GFM spec, 4.4
-- Indented code blocks: "indented four or more spaces").
codeIndent :: Int
codeIndent = 4
