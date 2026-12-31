{- | The text of the @watch@ report: the verdict from the report's own
ending ('WatchEnding') and counts, then per pull request a heading and
one line per item in time order, a body as an indented block under its
line, cut at 'bodyCutLength', and the next command after an item that
names it (@pr update N@ after a @behind@ item or a @mergeable@ item
reading @CONFLICTING@, @pr finish N@ after a @merged@ item); after a wait
that ended on its bound, the
next command. The tool's own words are ASCII; a login, a title, a path,
a check's name, a url and a body, which it echoes, keep their characters,
folded by 'plainText' (a control that would break a line is shown as
@?@), a body's lines through 'bodyLines'; the JSON form keeps them exact
and the body whole. The first line is the verdict.
-}
module AgentSessionTools.Watch.Render
    ( renderWatch
    ) where

import Data.Text (Text)

import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.GitHub.Checks (CheckName (..), bucketWord)
import AgentSessionTools.GitHub.Types
    ( Branch (unBranch)
    , Login (unLogin)
    , MergeableState (..)
    , NextCommand (..)
    , PullNumber (..)
    , Seconds (..)
    , Sha (unSha)
    , Url (unUrl)
    , mergeableStateName
    , reviewStateName
    )
import AgentSessionTools.Profile (ProfileName)
import AgentSessionTools.Pull.Failure (pullFinishNext, pullUpdateNext)
import AgentSessionTools.Render.Conversation (bodyLines, resolutionWords, siteWords, wholeSeconds)
import AgentSessionTools.Text (count, plainText, showText)
import AgentSessionTools.Watch.Types
    ( CheckSummary (..)
    , CommentNews (..)
    , HeadNews (..)
    , LineNews (..)
    , NewsEvent (..)
    , NewsItem (..)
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
    , kindWord
    , watchWaitSetNext
    )


-- | The report as text. The first line is the verdict from the report's
-- own ending and counts: @OK: 3 items on 2 pull requests since
-- 2026-12-19T03:00:00Z@ (the time at whole seconds, a form @--since@
-- takes); @OK: nothing new since 2026-12-19T03:00:00Z@; after a wait
-- with nothing open, the same line then @; no watched pull request is
-- open@; after a wait that ended on its bound, @WARN: bound of 540 s
-- elapsed, 2 items held, nothing woke@. Then per pull request @== #N
-- TITLE@, then one line per item ('itemLines'), the kind column as wide
-- as the longest kind word in the report, each @behind@ item and each
-- @mergeable@ item reading @CONFLICTING@ followed by its own next line,
-- @pr update N@ under the profile, and each @merged@ item by @pr finish
-- N@ ('itemNext'). After a wait that ended on its bound, the next command
-- on its own line resumes the same wait: @watch [N...] --wait@ on the
-- numbers the call named, with the call's @--bound@ and @--wake all@ when
-- it gave them, under the profile ('watchWaitSetNext'). From a report of
-- one new comment by @example-user@ at 09:10 on pull request 7 titled
-- @Add it@, saying @Done.@, the text is @OK: 1 item on 1 pull request
-- since ...@,
-- @== #7 Add it@, the comment's line and @    Done.@.
renderWatch :: Maybe ProfileName -> [PullNumber] -> WaitMode -> WatchReport -> Text
renderWatch profile numbers mode report = T.unlines $ verdict : concatMap pullLines report.pulls <> nextLines
  where
    total = sum $ map (length . (.items)) report.pulls
    verdict = case report.ending of
        SinglePoll -> newsLine
        Woke -> newsLine
        NothingOpen -> newsLine <> "; no watched pull request is open"
        BoundElapsed bound ->
            "WARN: bound of "
                <> showText bound.unSeconds
                <> " s elapsed, "
                <> count total "item"
                <> " held, nothing woke"
    newsLine
        | total == 0 = "OK: nothing new since " <> time
        | otherwise =
            "OK: " <> count total "item" <> " on " <> count (length report.pulls) "pull request" <> " since " <> time
    time = wholeSeconds report.since
    kindWidth = maximum $ 1 : [T.length $ kindWord item.event | news <- report.pulls, item <- news.items]
    pullLines news = heading news : concatMap (\item -> itemLines kindWidth item <> itemNextLines news item) news.items
    itemNextLines news item = ["next: " <> next.unNextCommand | Just next <- [itemNext profile news.number item.event]]
    heading news = "== #" <> showText news.number.unPullNumber <> " " <> plainText news.title
    nextLines = case report.ending of
        BoundElapsed _ -> ["next: " <> sameWait.unNextCommand]
        SinglePoll -> []
        Woke -> []
        NothingOpen -> []
    sameWait = watchWaitSetNext profile numbers settings
    -- A single poll never ends on a bound, so the 'PollOnce' settings
    -- below are never printed; they only make 'settings' total.
    settings = case mode of
        WaitFor given -> given
        PollOnce -> WaitSettings {bound = Nothing, wake = DecisionsOnly}


-- | One item's lines: the time at a fixed width, the kind as one word
-- ('kindWord', in a column of the width given), then the item's facts:
-- the login and the url for a comment or an edit; the login, the state
-- and the url for a review; the login, the site and the url for a line
-- comment; the site and the resolution for a thread; @from -> to@ (seven
-- characters each) with the push's words for a head; the buckets
-- counted and the red names for the checks; the mergeable value as
-- GitHub spells it; the base for a @behind@ item; the login for a close,
-- a merge or a reopening. A
-- body follows as an indented block, cut at 'bodyCutLength'. From a
-- review by @example-user@ approving at 09:00 with no body, in a column
-- of 9, the one line is
-- @2026-12-08T09:00:00Z  review     example-user  APPROVED  https://...@.
itemLines :: Int -> NewsItem -> [Text]
itemLines kindWidth item = line : bodyBlock
  where
    line = wholeSeconds item.at <> "  " <> T.justifyLeft kindWidth ' ' (kindWord item.event) <> "  " <> facts
    (facts, bodyBlock) = case item.event of
        CommentAdded comment -> (commentFacts comment, cutLines comment.body)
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
        HeadMoved move ->
            (T.take 7 move.from.unSha <> " -> " <> T.take 7 move.to.unSha <> "  " <> pushWords move.push, [])
        ChecksChanged summary -> (summaryWords summary, [])
        MergeableChanged value -> (mergeableStateName value, [])
        PullBehind base -> (plainText base.unBranch, [])
        PullClosed by -> (loginWord by, [])
        PullMerged by -> (loginWord by, [])
        PullReopened by -> (loginWord by, [])
    commentFacts comment = loginWord comment.by <> "  " <> urlWord comment.url
    loginWord by = plainText by.unLogin
    urlWord url = plainText url.unUrl


-- | The next command an item names: for a @behind@ item, and for a
-- @mergeable@ item reading @CONFLICTING@, @pr update N@ under the profile
-- ('pullUpdateNext'), which brings the base into the branch; for a
-- @merged@ item, @pr finish N@ under the profile ('pullFinishNext'),
-- which closes the merged pull request out in this checkout; for any
-- other item, none. From pull request 7, no profile and a @behind@ item,
-- @agent-session-tools pr update 7@; from a @merged@ item,
-- @agent-session-tools pr finish 7@.
itemNext :: Maybe ProfileName -> PullNumber -> NewsEvent -> Maybe NextCommand
itemNext profile number = \case
    PullBehind _ -> Just $ pullUpdateNext profile number
    MergeableChanged Conflicting -> Just $ pullUpdateNext profile number
    MergeableChanged Mergeable -> Nothing
    MergeableChanged MergeableUnknown -> Nothing
    CommentAdded _ -> Nothing
    CommentEdited _ -> Nothing
    Reviewed _ -> Nothing
    LineCommented _ -> Nothing
    ThreadChanged _ -> Nothing
    HeadMoved _ -> Nothing
    ChecksChanged _ -> Nothing
    PullClosed _ -> Nothing
    PullMerged _ -> Just $ pullFinishNext profile number
    PullReopened _ -> Nothing


-- | How the head moved, as words: @2 commits@ or @1 commit@ after a plain
-- push whose count GitHub's timeline gave, @push@ when it did not,
-- @force push by \<login\>@ (the login echoed, so folded).
pushWords :: Push -> Text
pushWords = \case
    ForcedBy by -> "force push by " <> plainText by.unLogin
    PlainPush counted -> maybe "push" (`count` "commit") counted


-- | The required checks' summary as words: each bucket present with its
-- count in the constructors' order (@pass 3 fail 1 pending 2@), then
-- @red: a, b@ when any is red and @new red: b@ when any was not red
-- before; @no required check@ for an empty summary.
summaryWords :: CheckSummary -> Text
summaryWords summary
    | Map.null summary.byBucket = "no required check"
    | otherwise = T.unwords [bucketWord bucket <> " " <> showText tally | (bucket, tally) <- counts] <> redWords
  where
    counts = Map.toList summary.byBucket
    redWords = names "  red: " summary.red <> names "  new red: " summary.newlyRed
    names label = \case
        [] -> ""
        listed -> label <> T.intercalate ", " (map (plainText . (.unCheckName)) listed)


-- | A body's lines, the body cut at 'bodyCutLength' characters with
-- @...@ appended to the cut text before it is split into lines, each
-- line through the echoed-text fold; the line ends are normalized (each
-- @\\r\\n@ to @\\n@, the line ends kept) before the count, so a cut never
-- lands on the carriage return of a line end; none for an empty body.
-- From a body of 450 characters on one line, the first 400 then @...@.
cutLines :: Text -> [Text]
cutLines body = bodyLines cut
  where
    unified = T.replace "\r\n" "\n" body
    cut
        | T.length unified > bodyCutLength = T.take bodyCutLength unified <> "..."
        | otherwise = unified
