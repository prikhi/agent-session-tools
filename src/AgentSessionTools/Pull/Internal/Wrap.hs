{- | Which lines of a body continue the line before them: GitHub renders
a newline in a pull request body as a line break ("Basic writing and
formatting syntax", Line breaks: in issues, pull requests and
discussions a line break is rendered where it is written), so a
paragraph wrapped at a width shows as ragged short lines. 'wrappedLines'
is conservative: it never flags a line in fenced code, a line that
starts a Markdown block (a list item, a quote, a heading, a table row,
HTML, a rule) or a line indented four spaces or more (code), and a plain
line after a list item or a quote is read as continuing it. Pure; the
pre-checks of "AgentSessionTools.Pull.Internal.Prechecks" call it.
-}
module AgentSessionTools.Pull.Internal.Wrap
    ( wrappedLines
    ) where

import Data.Char (isDigit, isSpace)
import Data.Text (Text)

import Data.Text qualified as T


-- | What a line is, for the check.
data Kind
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
-- before them: a prose line after a prose line, or after a list item or
-- a quote; a carriage return is dropped first, so a @\\r\\n@ line end
-- hides nothing. From @"one\\ntwo\\n\\nthree"@ the lines are @[2]@;
-- from @"one\\n\\ntwo"@, none.
wrappedLines :: Text -> [Int]
wrappedLines body = go False Blank $ zip [1 ..] $ T.lines $ T.replace "\r" "" body
  where
    go _ _ [] = []
    go fenced previous ((number, line) : rest) = case kind line of
        Fence -> go (not fenced) Blank rest
        _ | fenced -> go fenced Blank rest
        Prose
            | continues previous -> number : go fenced Prose rest
        found -> go fenced found rest
    continues = \case
        Prose -> True
        Opener -> True
        _ -> False


-- | One line's kind, by the first rule that fits: blank; code by its
-- indent (four spaces or a tab); a fence; a heading, a table row or
-- HTML by its first character; a rule (three or more of one of @-@,
-- @*@, @_@, spaces between allowed); a list item (@-@, @*@, @+@, a
-- number with @.@ or @)@) or a quote; else prose.
kind :: Text -> Kind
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


-- | The indent at which a line is code: four spaces (Markdown's
-- indented code block).
codeIndent :: Int
codeIndent = 4
