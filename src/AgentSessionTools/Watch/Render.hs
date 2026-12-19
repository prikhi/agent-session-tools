{- | The text of the @watch@ report: the verdict from the report's own
ending and counts, then per pull request a heading and one line per
item in time order, a body as an indented block under its line, cut at
'bodyCutLength'; after a wait that ended on its bound, the next command.
The tool's own words are ASCII; a login, a title, a path, a check's
name, a url and a body, which it echoes, keep their characters, a
control that would break a line shown as @?@ (the body's lines through
"AgentSessionTools.Render.Conversation"); the JSON form keeps them exact
and the body whole. The first line answers.
-}
module AgentSessionTools.Watch.Render
    ( renderWatch
    ) where

import Data.Text (Text)
import Data.Time.Format.ISO8601 (iso8601Show)

import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.GitHub.Checks (Bucket (..), CheckName (..))
import AgentSessionTools.GitHub.Types
    ( Login (unLogin)
    , NextCommand (..)
    , PullNumber (..)
    , Seconds (..)
    , Sha (unSha)
    , Url (unUrl)
    , mergeableStateName
    , reviewStateName
    )
import AgentSessionTools.Profile (ProfileName)
import AgentSessionTools.Render.Conversation (bodyLines, resolutionWords, siteWords, wholeSeconds)
import AgentSessionTools.Text (count, plainText, showText)
import AgentSessionTools.Watch.Types
    ( CheckSummary (..)
    , CommentNews (..)
    , HeadNews (..)
    , LineNews (..)
    , News (..)
    , NewsEvent (..)
    , PullNews (..)
    , Push (..)
    , ReviewNews (..)
    , ThreadNews (..)
    , WaitMode (..)
    , WaitSettings (..)
    , WakeRule (..)
    , WatchEnding (..)
    , WatchReport (..)
    , bodyCutLength
    , watchWaitSetNext
    )


-- | The report as text. The first line is the verdict from the report's
-- own ending and counts: @OK: 3 news items on 2 pull requests since
-- 2026-12-19T03:00:00Z@ (the time in RFC 3339, the form @--since@
-- takes); @OK: nothing new since 2026-12-19T03:00:00Z@; after a wait
-- that ended on its bound, @WARN: bound of 540 s elapsed, 2 items held,
-- nothing woke@. Then per pull request @== #N TITLE@, then one line per
-- item ('itemLines'). After a wait that ended on its bound, the next
-- command on its own line: @watch [N...] --wait@ on the numbers the call
-- named, under the profile. From a report of one new comment by
-- @example-user@ at 09:10 on pull request 7 titled @Add it@, saying
-- @Done.@, the text is @OK: 1 news item on 1 pull request since ...@,
-- @== #7 Add it@, the comment's line and @    Done.@.
renderWatch :: Maybe ProfileName -> [PullNumber] -> WaitMode -> WatchReport -> Text
renderWatch profile numbers mode report = T.unlines $ verdict : concatMap pullLines report.pulls <> nextLines
  where
    total = sum $ map (length . (.items)) report.pulls
    verdict = case report.ending of
        SinglePoll -> newsLine
        Woke -> newsLine
        BoundElapsed bound ->
            "WARN: bound of "
                <> showText bound.unSeconds
                <> " s elapsed, "
                <> count total "item"
                <> " held, nothing woke"
    newsLine
        | total == 0 = "OK: nothing new since " <> time
        | otherwise =
            "OK: "
                <> count total "news item"
                <> " on "
                <> count (length report.pulls) "pull request"
                <> " since "
                <> time
    time = T.pack $ iso8601Show report.since
    pullLines news = heading news : concatMap itemLines news.items
    heading news = "== #" <> showText news.number.unPullNumber <> " " <> plainText news.title
    nextLines = case report.ending of
        BoundElapsed _ -> ["next: " <> sameWait.unNextCommand]
        SinglePoll -> []
        Woke -> []
    sameWait = watchWaitSetNext profile numbers settings
    -- A bound elapses under a wait alone; the one poll's settings are
    -- the defaults, so the next line is whole either way.
    settings = case mode of
        WaitFor given -> given
        PollOnce -> WaitSettings {bound = Nothing, wake = DecisionsOnly}


-- | One item's lines: the time at a fixed width, the kind as one word
-- ('kindWord', in a column), then the item's facts: the login and the
-- url for a comment or an edit; the login, the state and the url for a
-- review; the login, the site and the url for a line comment; the site
-- and the resolution for a thread; @from -> to@ (seven characters each)
-- with the push's words for a head; the buckets counted and the red
-- names for the checks; the mergeable value as GitHub spells it; the
-- login for a close, a merge or a reopening. A body follows as an
-- indented block, cut at 'bodyCutLength'. From a review by
-- @example-user@ approving at 09:00 with no body, the one line
-- @2026-12-08T09:00:00Z  review     example-user  APPROVED  https://...@.
itemLines :: News -> [Text]
itemLines item = line : bodyBlock
  where
    line = wholeSeconds item.seenAt <> "  " <> T.justifyLeft kindWidth ' ' (kindWord item.event) <> "  " <> facts
    (facts, bodyBlock) = case item.event of
        NewComment comment -> (commentFacts comment, cutLines comment.body)
        CommentEdited comment -> (commentFacts comment, cutLines comment.body)
        Reviewed review ->
            ( loginWord review.by <> "  " <> reviewStateName review.state <> "  " <> urlWord review.url
            , cutLines review.body
            )
        LineCommented comment ->
            ( loginWord comment.by <> "  " <> siteWords comment.site <> "  " <> urlWord comment.url
            , cutLines comment.body
            )
        ThreadChanged thread -> (siteWords thread.site <> "  " <> resolutionWords thread.resolution, [])
        HeadMoved move -> (T.take 7 move.from.unSha <> " -> " <> T.take 7 move.to.unSha <> "  " <> pushWords move, [])
        ChecksChanged summary -> (summaryWords summary, [])
        MergeChanged value -> (mergeableStateName value, [])
        PullClosed by -> (loginWord by, [])
        PullMerged by -> (loginWord by, [])
        PullReopened by -> (loginWord by, [])
    commentFacts comment = loginWord comment.by <> "  " <> urlWord comment.url
    loginWord by = plainText by.unLogin
    urlWord url = plainText url.unUrl


-- | The kind of an item as one word.
kindWord :: NewsEvent -> Text
kindWord = \case
    NewComment _ -> "comment"
    CommentEdited _ -> "edited"
    Reviewed _ -> "review"
    LineCommented _ -> "line"
    ThreadChanged _ -> "thread"
    HeadMoved _ -> "head"
    ChecksChanged _ -> "checks"
    MergeChanged _ -> "mergeable"
    PullClosed _ -> "closed"
    PullMerged _ -> "merged"
    PullReopened _ -> "reopened"


-- | The kind column's width: the longest kind word, @mergeable@.
kindWidth :: Int
kindWidth = T.length "mergeable"


-- | How the head moved, as words: @2 commits@ or @1 commit@ after a plain
-- push whose count the timeline gave, @push@ when it did not, @force
-- push by \<login\>@ (the login echoed, so folded).
pushWords :: HeadNews -> Text
pushWords move = case move.push of
    ForcedBy by -> "force push by " <> plainText by.unLogin
    PlainPush -> maybe "push" (`count` "commit") move.commits


-- | The required checks' summary as words: each bucket present with its
-- count in the buckets' order (@pass 3 fail 1 pending 2@), then
-- @red: a, b@ when any is red; @no required check@ for an empty summary.
summaryWords :: CheckSummary -> Text
summaryWords summary
    | Map.null summary.byBucket = "no required check"
    | otherwise = T.unwords [bucketWord bucket <> " " <> showText n | (bucket, n) <- counts] <> redWords
  where
    counts = Map.toList summary.byBucket
    redWords = case summary.red of
        [] -> ""
        names -> "  red: " <> T.intercalate ", " (map (plainText . (.unCheckName)) names)
    bucketWord = \case
        Pass -> "pass"
        Fail -> "fail"
        Cancel -> "cancel"
        Pending -> "pending"
        Skipping -> "skipping"


-- | A body's lines, the body cut at 'bodyCutLength' characters with
-- @...@ when it runs past, each line through the echoed-text fold; none
-- for an empty body. From a body of 450 characters, the first 400 then
-- @...@ on the last line.
cutLines :: Text -> [Text]
cutLines body = bodyLines cut
  where
    cut
        | T.length body > bodyCutLength = T.take bodyCutLength body <> "..."
        | otherwise = body
