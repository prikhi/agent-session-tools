{- | The text of the @threads@ report: the verdict with the counts, then
each thread as its site line and its comments, then the reviews, then
the conversation comments. The tool's own words are ASCII; a body, a
path and a login, which it echoes, keep their characters, a control that
would break a line shown as @?@, while the JSON form keeps them exact. A
body is split on its newlines, a carriage return ending a line dropped,
so a body posted through GitHub's web form (which sends CRLF line ends)
prints without a @?@ at each line's end. The first line answers.
-}
module AgentSessionTools.Threads.Render
    ( renderThreads
    ) where

import Data.Maybe (fromMaybe)
import Data.Text (Text)
import Data.Time (UTCTime)
import Data.Time.Format.ISO8601 (iso8601Show)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.GitHub.Activity (Comment (..), Review (..), ReviewThread (..))
import AgentSessionTools.GitHub.Types
    ( CommentSite (..)
    , LineRef (..)
    , LineStanding (..)
    , Login (unLogin)
    , Path (..)
    , Sha (unSha)
    , ThreadResolution (..)
    , reviewStateName
    )
import AgentSessionTools.Text (count, plainText, showText)
import AgentSessionTools.Threads (ThreadsReport (..))


-- | The verdict (@3 threads, 2 unresolved; 2 reviews; 3 comments@), then
-- one block per thread kept: its site line, then its root and every
-- reply, each as an author line and its body's lines; then @reviews:@
-- with one review each as its author line (the state and the commit's
-- first seven digits after the time) and its body's lines; then
-- @comments:@ in the comment form; a section with nothing says @none@ on
-- its heading's line. From a report of one unresolved thread on
-- @src/a.hs@ line 12 whose root by @example-user@ at 2026-12-08T09:00:00Z
-- says @Rename this.@, with no review and no comment, the text is
-- @1 thread, 1 unresolved; 0 reviews; 0 comments@, @src/a.hs:12
-- unresolved@, @  example-user 2026-12-08T09:00:00Z@, @    Rename this.@,
-- @reviews: none@ and @comments: none@.
renderThreads :: ThreadsReport -> Text
renderThreads report =
    T.unlines $
        verdict
            : concatMap threadLines report.threads
                <> section "reviews:" (concatMap reviewLines report.reviews)
                <> section "comments:" (concatMap commentLines report.comments)
  where
    verdict =
        count (length report.threads) "thread"
            <> ", "
            <> showText (length $ filter ((== Unresolved) . (.resolution)) report.threads)
            <> " unresolved; "
            <> count (length report.reviews) "review"
            <> "; "
            <> count (length report.comments) "comment"
    section heading = \case
        [] -> [heading <> " none"]
        body -> heading : body
    threadLines thread = siteLine thread : concatMap commentLines (NE.toList thread.comments)
    reviewLines review =
        authorLine review.by review.at (" " <> reviewStateName review.state <> " on " <> T.take 7 review.commit.unSha)
            : bodyLines review.body
    commentLines comment = authorLine comment.by comment.at "" : bodyLines comment.body


-- | A thread's site line: the path and the line as 'siteWords' spell
-- them, then @resolved@ or @unresolved@, then @outdated@ when its line
-- moved under a later push. From a resolved current thread on @src/a.hs@
-- line 12 it is @src/a.hs:12 resolved@; from an unresolved outdated one
-- on the whole of @src/c.hs@, @src/c.hs unresolved outdated@.
siteLine :: ReviewThread -> Text
siteLine thread =
    plainText (siteWords thread.site) <> " " <> resolutionWord thread.resolution <> standingWords thread.standing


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


-- | A resolution as a word.
resolutionWord :: ThreadResolution -> Text
resolutionWord = \case
    Resolved -> "resolved"
    Unresolved -> "unresolved"


-- | A standing as the words after the resolution: @ outdated@ for a line
-- that moved, nothing for one that stayed.
standingWords :: LineStanding -> Text
standingWords = \case
    Current -> ""
    Outdated -> " outdated"


-- | An author line: two spaces, the login (echoed, so folded), the time
-- in ISO 8601 UTC with @Z@, and a tail (a review's state and commit, or
-- nothing).
authorLine :: Login -> UTCTime -> Text -> Text
authorLine author at rest = "  " <> plainText author.unLogin <> " " <> T.pack (iso8601Show at) <> rest


-- | A body's lines, each indented four spaces: the body split on the
-- newline, a carriage return ending a line dropped (GitHub's web form
-- posts CRLF line ends), then each line through the echoed-text fold;
-- an empty line stays empty, with no indent to trail. From
-- @"first\\r\\nsecond"@ the lines are @    first@ and @    second@; from
-- @"a\\n\\nb"@ they are @    a@, the empty line and @    b@; an empty
-- body has none.
bodyLines :: Text -> [Text]
bodyLines body = [indented $ plainText $ fromMaybe line $ T.stripSuffix "\r" line | line <- T.lines body]
  where
    indented line
        | T.null line = line
        | otherwise = "    " <> line
