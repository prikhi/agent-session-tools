{- | The text of a conversation's pieces, shared by the renderers that
print them (@threads@ and @watch@): a comment as its author line and its
body's lines, a thread's site as words, a resolution as words, and a
time at a fixed width. The tool's own words are ASCII; a login, a path
and a body, which it echoes, keep their characters, a control that would
break a line shown as @?@ ('plainText'). A body is split on its
newlines, a carriage return ending a line dropped (the entry "A body's
lines are split on the newline, a carriage return before it dropped" in
@docs/agents/decisions.md@).
-}
module AgentSessionTools.Render.Conversation
    ( commentLines
    , authorLine
    , bodyLines
    , wholeSeconds
    , siteWords
    , resolutionWords
    ) where

import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (UTCTime, defaultTimeLocale, formatTime)

import Data.Text qualified as T

import AgentSessionTools.GitHub.Activity (Comment (..))
import AgentSessionTools.GitHub.Types
    ( CommentSite (..)
    , LineRef (..)
    , Login (unLogin)
    , Path (unPath)
    , ThreadResolution (..)
    )
import AgentSessionTools.Text (plainText, showText)


-- | A comment as its lines: its author line, then its body's lines. From
-- a comment by @example-user@ at 2026-12-08T09:00:00Z saying @Done.@ the
-- lines are @  example-user 2026-12-08T09:00:00Z@ and @    Done.@.
commentLines :: Comment -> [Text]
commentLines comment = authorLine comment.by comment.at : bodyLines comment.body


-- | An author line: two spaces, the login (echoed, so folded), then the
-- time through 'wholeSeconds'. From @example-user@ at
-- 2026-12-08T09:00:00Z it is @  example-user 2026-12-08T09:00:00Z@.
authorLine :: Login -> UTCTime -> Text
authorLine author at = "  " <> plainText author.unLogin <> " " <> wholeSeconds at


-- | A time in ISO 8601 UTC with @Z@ at a fixed width: whole seconds, a
-- fraction of a second dropped, so the lines keep one column (the entry
-- "A body's lines are split on the newline, a carriage return before it
-- dropped" in @docs/agents/decisions.md@, its paragraph on the author
-- line's time). From 2026-12-08T10:00:00.5 UTC it is
-- @2026-12-08T10:00:00Z@.
wholeSeconds :: UTCTime -> Text
wholeSeconds = T.pack . formatTime defaultTimeLocale "%Y-%m-%dT%H:%M:%SZ"


-- | A body's lines, each indented four spaces: the body split on the
-- newline, a carriage return ending a line dropped (many bodies arrive
-- with a @\\r@ before each @\\n@: the entry "A body's lines are split on
-- the newline, a carriage return before it dropped" in
-- @docs/agents/decisions.md@), then each line folded as an echoed line
-- is; an empty line stays empty, so no line ends in spaces. From
-- @"first\\r\\nsecond"@ the lines are @    first@ and @    second@; from
-- @"a\\n\\nb"@ they are @    a@, the empty line and @    b@; an empty
-- body has none.
bodyLines :: Text -> [Text]
bodyLines body =
    [indented $ plainText $ fromMaybe line $ T.stripSuffix "\r" line | line <- T.lines body]
  where
    indented line
        | T.null line = line
        | otherwise = "    " <> line


-- | A site as @path:line@ for a line of the new side, @path:line (old
-- side)@ for one of the old, @path@ for the whole file and @path:?@ for
-- a line GitHub does not name; the path is echoed, so folded.
siteWords :: CommentSite -> Text
siteWords site =
    plainText site.path.unPath <> case site.line of
        OnNewLine number -> ":" <> showText number
        OnOldLine number -> ":" <> showText number <> " (old side)"
        OnFile -> ""
        OnUnknownLine -> ":?"


-- | A resolution as words: @resolved by \<login\>@ (the login echoed, so
-- folded) when GitHub names the resolver, @resolved@ when it names none,
-- @unresolved@.
resolutionWords :: ThreadResolution -> Text
resolutionWords = \case
    Resolved (Just resolver) -> "resolved by " <> plainText resolver.unLogin
    Resolved Nothing -> "resolved"
    Unresolved -> "unresolved"
