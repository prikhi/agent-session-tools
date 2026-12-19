{- | The text of the @threads@ report: the verdict with the counts, then
each thread as its site line and its comments, then the reviews, then
the conversation comments. The tool's own words are ASCII. A body, a
path and a login, which it echoes, keep their characters; a control that
would break a line is shown as @?@; the JSON form keeps them exact. The
@?@ of a site line's @path:?@ is not a folded control: it stands for a
line GitHub does not name. A body is split on its newlines. A carriage
return ending a line is dropped: many bodies arrive with a @\\r@ before
each @\\n@ (the entry "A body's lines are split on the newline, a
carriage return before it dropped" in @docs/agents/decisions.md@). The
first line answers.
-}
module AgentSessionTools.Threads.Render
    ( renderThreads
    ) where

import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (UTCTime, defaultTimeLocale, formatTime)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.GitHub.Activity (Comment (..), Review (..), ReviewThread (..))
import AgentSessionTools.GitHub.Types
    ( CommentSite (..)
    , LineRef (..)
    , LineStanding (..)
    , Login (unLogin)
    , Path (unPath)
    , Sha (unSha)
    , ThreadResolution (..)
    , reviewStateName
    )
import AgentSessionTools.Text (count, plainText, showText)
import AgentSessionTools.Threads (ThreadsReport (..))


-- | The verdict (@3 threads, 2 unresolved; 2 reviews; 3 comments@), then
-- one block per thread kept: its site line, then its root and every
-- reply, each as an author line and its body's lines; then @reviews:@
-- with one review each as its author line, then its state, then @on@
-- and the first seven characters of its commit's sha, all on one line,
-- then its body's lines; then @comments:@, each as an author line and
-- its body's lines; a section
-- with nothing says @none@ on its heading's line. From a report of one
-- unresolved thread on @src/a.hs@ line 12 whose root by @example-user@
-- at 2026-12-08T09:00:00Z says @Rename this.@, with no review and no
-- comment, the text is @1 thread, 1 unresolved; 0 reviews; 0 comments@,
-- @src/a.hs:12 unresolved@, @  example-user 2026-12-08T09:00:00Z@,
-- @    Rename this.@, @reviews: none@ and @comments: none@.
renderThreads :: ThreadsReport -> Text
renderThreads report =
    T.unlines $
        verdict
            : concatMap threadLines report.reviewThreads
                <> section "reviews:" (concatMap reviewLines report.reviews)
                <> section "comments:" (concatMap commentLines report.comments)
  where
    verdict =
        count (length report.reviewThreads) "thread"
            <> ", "
            <> showText (length $ filter ((== Unresolved) . (.resolution)) report.reviewThreads)
            <> " unresolved; "
            <> count (length report.reviews) "review"
            <> "; "
            <> count (length report.comments) "comment"
    section heading = \case
        [] -> [heading <> " none"]
        rows -> heading : rows
    threadLines thread = siteLine thread : concatMap commentLines (NE.toList thread.comments)
    reviewLines review = reviewLine review : bodyLines review.body
    reviewLine review =
        authorLine review.by review.at
            <> " "
            <> reviewStateName review.state
            <> " on "
            <> T.take 7 review.commit.unSha
    commentLines comment = authorLine comment.by comment.at : bodyLines comment.body


-- | A thread's site line: the path and the line as 'siteWords' spell
-- them, then @resolved by \<login\>@, @resolved@ or @unresolved@, then
-- @outdated@ when its line moved under a later push. From a current
-- thread on @src/a.hs@ line 12 resolved by @example-user@ it is
-- @src/a.hs:12 resolved by example-user@; from an unresolved outdated
-- one on the whole of @src/c.hs@, @src/c.hs unresolved outdated@.
siteLine :: ReviewThread -> Text
siteLine thread =
    plainText (siteWords thread.site)
        <> " "
        <> resolutionWord thread.resolution
        <> standingWords thread.standing


-- | A site as @path:line@ for a line of the new side, @path:line (old
-- side)@ for one of the old, @path@ for the whole file and @path:?@ for
-- a line GitHub does not name.
siteWords :: CommentSite -> Text
siteWords site =
    site.path.unPath <> case site.line of
        OnNewLine number -> ":" <> showText number
        OnOldLine number -> ":" <> showText number <> " (old side)"
        OnFile -> ""
        OnUnknownLine -> ":?"


-- | A resolution as words: @resolved by \<login\>@ (the login echoed, so
-- folded) when GitHub names the resolver, @resolved@ when it names none,
-- @unresolved@.
resolutionWord :: ThreadResolution -> Text
resolutionWord = \case
    Resolved (Just resolver) -> "resolved by " <> plainText resolver.unLogin
    Resolved Nothing -> "resolved"
    Unresolved -> "unresolved"


-- | A standing as the words after the resolution: @ outdated@ for a line
-- that moved, nothing for one that stayed.
standingWords :: LineStanding -> Text
standingWords = \case
    Current -> ""
    Outdated -> " outdated"


-- | An author line: two spaces, the login (echoed, so folded), then the
-- time through 'wholeSeconds'. From @example-user@ at
-- 2026-12-08T09:00:00Z it is @  example-user 2026-12-08T09:00:00Z@.
authorLine :: Login -> UTCTime -> Text
authorLine author at = "  " <> plainText author.unLogin <> " " <> wholeSeconds at


-- | A time in ISO 8601 UTC with @Z@ at a fixed width: whole seconds, a
-- fraction of a second dropped, so the author lines keep one column (the
-- entry "A body's lines are split on the newline, a carriage return
-- before it dropped" in @docs/agents/decisions.md@, its paragraph on the
-- author line's time). From 2026-12-08T10:00:00.5 UTC it is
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
