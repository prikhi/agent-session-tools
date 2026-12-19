{- | The text of the @threads@ report: the verdict with the counts, then
each thread as its site line and its comments, then the reviews, then
the conversation comments. The tool's own words are ASCII. A body, a
path and a login, which it echoes, keep their characters; a control that
would break a line is shown as @?@; the JSON form keeps them exact. The
@?@ of a site line's @path:?@ is not a folded control: it stands for a
line GitHub does not name. The comment, site and resolution pieces are
"AgentSessionTools.Render.Conversation"'s, shared with @watch@. The
first line answers.
-}
module AgentSessionTools.Threads.Render
    ( renderThreads
    ) where

import Data.Text (Text)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.GitHub.Activity (Review (..), ReviewThread (..))
import AgentSessionTools.GitHub.Types (LineStanding (..), Sha (unSha), ThreadResolution (..), reviewStateName)
import AgentSessionTools.Render.Conversation (authorLine, bodyLines, commentLines, resolutionWords, siteWords)
import AgentSessionTools.Text (count, showText)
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


-- | A thread's site line: the path and the line as 'siteWords' spell
-- them, then @resolved by \<login\>@, @resolved@ or @unresolved@, then
-- @outdated@ when its line moved under a later push. From a current
-- thread on @src/a.hs@ line 12 resolved by @example-user@ it is
-- @src/a.hs:12 resolved by example-user@; from an unresolved outdated
-- one on the whole of @src/c.hs@, @src/c.hs unresolved outdated@.
siteLine :: ReviewThread -> Text
siteLine thread = siteWords thread.site <> " " <> resolutionWords thread.resolution <> standingWords thread.standing


-- | A standing as the words after the resolution: @ outdated@ for a line
-- that moved, nothing for one that stayed.
standingWords :: LineStanding -> Text
standingWords = \case
    Current -> ""
    Outdated -> " outdated"
