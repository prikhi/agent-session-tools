{- | What @watch@ decides from one poll of one pull request: which of its
facts ('PollFacts', what the poll saw) are news against the state saved,
and the state the poll leaves ('newsOf'); one function per kind of news
(a conversation comment, a review, a line comment, a thread, the head,
the required checks, the mergeable value, the merge state, the pull
request's state),
each a classification as ordered alternatives, the first clause that
fits winning; the required checks' summary against those seen
('checkSummary'); and the merge of a wait's held items with a poll's
('mergedItems'). Every helper that takes what was saved and what was
read takes them in that order, the old before the new. Pure.
-}
module AgentSessionTools.Watch.Internal.News
    ( PollFacts (..)
    , newsOf
    , mergedItems
    , commentNews
    , reviewNews
    , lineCommentNews
    , threadNews
    , headNews
    , checksNews
    , mergeableNews
    , behindNews
    , pullStateNews
    , checkSummary
    ) where

import Data.List (find, sortOn)
import Data.Maybe (fromMaybe, mapMaybe, maybeToList)
import Data.Time (UTCTime)

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map

import AgentSessionTools.GitHub.Activity
    ( Check (..)
    , Comment (..)
    , ForcePush (..)
    , PullActivity (..)
    , Requirement (..)
    , Review (..)
    , ReviewThread (..)
    , TimelineItem (..)
    , commitOf
    , forcePushOf
    , stateChangedBy
    )
import AgentSessionTools.GitHub.Checks (bucketOf, isRed)
import AgentSessionTools.GitHub.Pull (PullState (..))
import AgentSessionTools.GitHub.Types
    ( Login
    , MergeStateStatus (..)
    , MergeableState (..)
    , PullNumber
    , ThreadResolution (..)
    , Url
    , ghostLogin
    )
import AgentSessionTools.Watch.State
    ( ReportedComment (..)
    , SeenCheck (..)
    , SeenThread (..)
    , WatchState (..)
    , commentReportedAt
    , lineCommentReported
    , reviewReported
    , threadSeenResolution
    )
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
    )


-- | What one poll of one pull request saw.
data PollFacts = PollFacts
    { number :: PullNumber
    -- ^ The pull request's number.
    , activity :: PullActivity
    -- ^ What the activity read answered: its comments cut at the window
    -- by their @updatedAt@ (so a comment created before the window is
    -- present only when edited inside it), its timeline items cut at the
    -- window by their own time and oldest first (so the last of a kind
    -- is the newest), the rest whole.
    , polledAt :: UTCTime
    -- ^ When the poll started: the time of an item GitHub does not date.
    , windowStart :: UTCTime
    -- ^ The window's start the read was made with.
    }
    deriving stock (Eq, Show)


-- | @newsOf bots saved poll@: the pull request's news from the poll
-- against the state saved, and the state the poll leaves; the bots are
-- the logins whose edited comments count as news, the profile's
-- @[watch] bots@. The state left: the reported marks (a comment's url
-- with its @updatedAt@, a review's or a line comment's url) of every
-- comment, review and line comment this poll reports added, a comment's
-- mark replaced when it is reported again, and the head read as the
-- @behind@ mark when this poll reports a @behind@ item; the baselines (the pull
-- request's state, every thread's resolution, the head, the required
-- checks' facts, a known mergeable value) as seen now; the poll's start
-- left for the caller to set ('AgentSessionTools.Watch.State.withSince').
-- The items are in time order, ties in the order of the kinds below.
-- From a poll whose one new comment at 09:10 is by a login not in the
-- bots, against the empty state, the news is that one comment, and the
-- state holds its url with its @updatedAt@ as the one mark, with the
-- head, the required checks, the known mergeable value and the pull
-- request's state as the baselines.
newsOf :: [Login] -> WatchState -> PollFacts -> (PullNews, WatchState)
newsOf bots saved poll = (PullNews {number = poll.number, title = activity.title, items}, next)
  where
    activity = poll.activity
    commentResults = [(comment, commentNews bots poll.windowStart saved comment) | comment <- activity.comments]
    reviewResults = [(review, reviewNews poll.windowStart saved review) | review <- activity.reviews]
    threadComments = [(thread, comment) | thread <- activity.reviewThreads, comment <- NE.toList thread.comments]
    lineResults =
        [(comment, lineCommentNews poll.windowStart saved thread comment) | (thread, comment) <- threadComments]
    items =
        sortOn (.at) $
            mapMaybe snd commentResults
                <> mapMaybe snd reviewResults
                <> mapMaybe snd lineResults
                <> mapMaybe (threadNews poll.polledAt saved) activity.reviewThreads
                <> maybeToList (headNews poll.polledAt saved activity)
                <> maybeToList (checksNews poll.polledAt saved activity)
                <> maybeToList (mergeableNews poll.polledAt saved activity.mergeable)
                <> maybeToList behind
                <> maybeToList (pullStateNews poll.polledAt saved activity)
    behind = behindNews poll.polledAt saved activity
    next =
        WatchState
            { since = saved.since
            , pullState = Just activity.state
            , comments =
                replacing (.url) saved.comments $
                    mapMaybe (\(comment, news) -> markOf comment <$ news) commentResults
            , reviews = adding saved.reviews $ mapMaybe (\(review, news) -> review.url <$ news) reviewResults
            , lineComments =
                adding saved.lineComments $
                    mapMaybe (\(comment, news) -> comment.url <$ news) lineResults
            , threads = replacing (.url) saved.threads $ map seenThread activity.reviewThreads
            , headSha = Just activity.headSha
            , checks = requiredFacts activity.checks
            , mergeable = case activity.mergeable of
                MergeableUnknown -> saved.mergeable
                known -> Just known
            , behindReportedHead = maybe saved.behindReportedHead (const $ Just activity.headSha) behind
            }
    markOf comment = ReportedComment {url = comment.url, updatedAt = comment.updatedAt}
    seenThread thread = SeenThread {url = rootUrl thread, resolution = thread.resolution}


-- | The items a wait held and a poll's fresh ones as one list in time
-- order, a held item before a fresh one at a tie (the sort is stable).
-- From the held @[09:00 a]@ and the fresh @[08:50 b, 09:00 c]@ it is
-- @[08:50 b, 09:00 a, 09:00 c]@.
mergedItems :: [NewsItem] -> [NewsItem] -> [NewsItem]
mergedItems held fresh = sortOn (.at) $ held <> fresh


-- | A conversation comment as news, the first clause that fits winning:
-- its url reported, by a bot (a login in the first argument, the
-- profile's @[watch] bots@), its @updatedAt@ past the reported one: an
-- edit at that time; its url reported otherwise: nothing (a human's
-- edit is never news); its url not reported and created at or after the
-- window's start: a new comment at its creation; its url not reported,
-- created before the window, by a bot: an edit at its @updatedAt@ (the
-- read cuts the comments by @updatedAt@, so such a comment is present
-- only when edited inside the window); else nothing. The caller marks
-- the comment reported when this is news. From a bot's comment reported
-- with @updatedAt@ 08:00 and read with @updatedAt@ 09:00, an edit at
-- 09:00.
commentNews :: [Login] -> UTCTime -> WatchState -> Comment -> Maybe NewsItem
commentNews bots windowStart saved comment = case commentReportedAt comment.url saved of
    Just reportedAt
        | comment.by `elem` bots, comment.updatedAt > reportedAt -> Just $ itemAt comment.updatedAt CommentEdited
        | otherwise -> Nothing
    Nothing
        | comment.at >= windowStart -> Just $ itemAt comment.at CommentAdded
        | comment.by `elem` bots -> Just $ itemAt comment.updatedAt CommentEdited
        | otherwise -> Nothing
  where
    itemAt at make = NewsItem {at, event = make CommentNews {by = comment.by, body = comment.body, url = comment.url}}


-- | A review as news: not reported and submitted at or after the
-- window's start, a review at its submission; else nothing. The caller
-- marks it reported when this is news. From a review submitted at 09:00
-- inside a window from 08:00, not yet reported, a review at 09:00.
reviewNews :: UTCTime -> WatchState -> Review -> Maybe NewsItem
reviewNews windowStart saved review
    | not (reviewReported review.url saved)
    , review.at >= windowStart =
        Just NewsItem {at = review.at, event = Reviewed facts}
    | otherwise = Nothing
  where
    facts = ReviewNews {by = review.by, state = review.state, body = review.body, url = review.url}


-- | A thread's comment as news: not reported and created at or after the
-- window's start, a line comment at its creation, sited where its thread
-- is; else nothing. The caller marks it reported when this is news. From
-- a reply created at 09:00 inside a window from 08:00 on a thread at
-- @src/a.hs@ line 12, a line comment there at 09:00.
lineCommentNews :: UTCTime -> WatchState -> ReviewThread -> Comment -> Maybe NewsItem
lineCommentNews windowStart saved thread comment
    | not (lineCommentReported comment.url saved)
    , comment.at >= windowStart =
        Just NewsItem {at = comment.at, event = LineCommented facts}
    | otherwise = Nothing
  where
    facts = LineNews {by = comment.by, site = thread.site, body = comment.body, url = comment.url}


-- | A thread as news, by its root comment's url: a resolution seen for it
-- that differs from the thread's now by constructor (resolved against
-- unresolved; the resolver's login does not count), a change at the
-- poll's time, since GitHub dates no resolution in what the query reads;
-- a thread never seen, or seen with the same resolution, nothing. The
-- caller saves the resolution either way. From a thread seen unresolved
-- and read resolved, a change at the poll's time.
threadNews :: UTCTime -> WatchState -> ReviewThread -> Maybe NewsItem
threadNews polledAt saved thread = case threadSeenResolution (rootUrl thread) saved of
    Just before
        | resolved before /= resolved thread.resolution ->
            Just
                NewsItem
                    { at = polledAt
                    , event = ThreadChanged ThreadNews {site = thread.site, resolution = thread.resolution}
                    }
    _ -> Nothing
  where
    resolved = (/= Unresolved)


-- | The head as news: a head seen that differs from the head now, a move
-- from the seen one to it, at the new head's own commit item's committed
-- date when the timeline holds it, else the poll's time; nothing seen,
-- or the same head, nothing. The push is a force push by the actor of
-- the newest force-push item whose @to@ is the head now; else a plain
-- push whose count is 'Just' the number of commit items after the one
-- for the seen head, when the timeline holds a commit item for each
-- head, else 'Nothing' (the items are windowed by committed date, so a
-- commit made before the window and pushed inside it is absent). The
-- caller saves the head either way. From a head seen as @a@, read as
-- @b@, with the timeline holding @a@ then @b@ committed at 09:00, a plain
-- push of 1 commit at 09:00.
headNews :: UTCTime -> WatchState -> PullActivity -> Maybe NewsItem
headNews polledAt saved activity = case saved.headSha of
    Just before
        | before /= headNow ->
            Just
                NewsItem
                    { at = maybe polledAt (.at) $ find ((== Just headNow) . commitOf . (.event)) activity.timeline
                    , event = HeadMoved HeadNews {from = before, to = headNow, push = pushFrom before}
                    }
    _ -> Nothing
  where
    headNow = activity.headSha
    forcePushers = [force.by | force <- mapMaybe (forcePushOf . (.event)) activity.timeline, force.to == headNow]
    commitShas = mapMaybe (commitOf . (.event)) activity.timeline
    pushFrom before = case forcePushers of
        [] -> PlainPush $ commitCountAfter before
        pushers -> ForcedBy $ last pushers
    commitCountAfter before = case break (== before) commitShas of
        (_, _ : after) | headNow `elem` after -> Just $ length after
        _ -> Nothing


-- | The required checks as news: the required checks' names and facts
-- now differ from those seen on the same head (nothing seen, or the head
-- moved, against any required check read now counts as differing; the
-- order does not), the summary at the poll's time; else nothing. The
-- required facts are saved either way by the caller; an optional check
-- is never saved and never news. From one required check seen passed
-- and read failed on the same head, a summary of one failed check, red
-- and newly red, at the poll's time.
checksNews :: UTCTime -> WatchState -> PullActivity -> Maybe NewsItem
checksNews polledAt saved activity
    | byName required /= byName seenOnHead =
        Just NewsItem {at = polledAt, event = ChecksChanged $ checkSummary seenOnHead required}
    | otherwise = Nothing
  where
    required = requiredFacts activity.checks
    byName = sortOn (.name)
    -- The checks seen count on the head they were seen on alone: a push
    -- makes the new head's rollup a first sighting, every red on it new.
    seenOnHead = case saved.headSha of
        Just before | before /= activity.headSha -> []
        _ -> saved.checks


-- | @checkSummary seen required@: the summary of the required checks
-- now against those last seen: each one's bucket counted, the names
-- whose bucket is red, and among them the names not red among the seen
-- (every red one when none was seen), each list in the rollup's order.
-- From a passed check and a failed one seen passed, one in each bucket,
-- the failed one red and newly red.
checkSummary :: [SeenCheck] -> [SeenCheck] -> CheckSummary
checkSummary seen required =
    CheckSummary
        { byBucket = Map.fromListWith (+) [(bucketOf check.facts, 1) | check <- required]
        , red = map (.name) redNow
        , newlyRed = [check.name | check <- redNow, check.name `notElem` redBefore]
        }
  where
    redNow = filter (isRed . bucketOf . (.facts)) required
    redBefore = [check.name | check <- seen, isRed $ bucketOf check.facts]


-- | The mergeable value as news: a known value (@MERGEABLE@ or
-- @CONFLICTING@) that differs from the value seen, or none seen, the
-- value at the poll's time; else nothing (an @UNKNOWN@ read decides
-- nothing: GitHub is still computing it, @MergeableState@ on the GraphQL
-- reference's enums page, and a read does not settle it). The caller
-- saves a known value and keeps the seen one under @UNKNOWN@. From
-- nothing seen and @MERGEABLE@ read, the value; from @MERGEABLE@ seen and
-- @UNKNOWN@ read, nothing.
mergeableNews :: UTCTime -> WatchState -> MergeableState -> Maybe NewsItem
mergeableNews polledAt saved = \case
    MergeableUnknown -> Nothing
    known
        | Just known /= saved.mergeable -> Just NewsItem {at = polledAt, event = MergeableChanged known}
        | otherwise -> Nothing


-- | The merge state as news, the first clause that fits winning: @BEHIND@
-- read at a head that is not the one the last @behind@ item was reported
-- at (none reported, or another head), the base it is behind at the
-- poll's time, since GitHub dates no merge state; any other read
-- (@UNKNOWN@ among them: the state cannot currently be determined), or
-- @BEHIND@ at the head already reported, nothing. The caller marks the
-- head reported when this is news and keeps the mark otherwise. The mark
-- is per head: a pull request retargeted at another base with its head
-- unmoved gets no second item. A conflict is reported from the mergeable
-- value alone ('mergeableNews'), so @DIRTY@ is not read here. No pull
-- request state is read: whether GitHub reports @BEHIND@ on a closed one
-- is unchecked. From nothing reported and @BEHIND@ read at head @b@ on
-- base @main@, a @behind@ item naming @main@; from @b@ reported and
-- @BEHIND@ at @b@, nothing; from @b@ reported and @BEHIND@ at @c@, the
-- item again.
behindNews :: UTCTime -> WatchState -> PullActivity -> Maybe NewsItem
behindNews polledAt saved activity = case activity.mergeState of
    MergeBehind
        | saved.behindReportedHead /= Just activity.headSha ->
            Just NewsItem {at = polledAt, event = PullBehind activity.base}
    _ -> Nothing


-- | The pull request's state as news, the first clause that fits
-- winning: a state seen that differs from the state now, the closing
-- (@CLOSED@), the merging (@MERGED@) or the reopening (@OPEN@) by the
-- login of the newest matching timeline item in the window, at that
-- item's time, or by the @ghost@ login (GitHub's stand-in for a deleted
-- account, standing here for an actor the timeline does not show) at
-- the poll's time when the window holds no such item. The window starts
-- before the start of the last poll that read the pull request, so the
-- item is missing only when
-- GitHub's timeline omits it. Nothing seen, the state read @CLOSED@ or
-- @MERGED@ and the window holding the matching item: the closing or the
-- merging from that item, once (the next poll sees the state saved);
-- nothing seen otherwise, or the same state: nothing (the state is
-- saved by the caller). From @OPEN@ seen and @MERGED@ read with a
-- merging by @example-user@ at 09:00 in the window, a merge by that
-- login at 09:00.
pullStateNews :: UTCTime -> WatchState -> PullActivity -> Maybe NewsItem
pullStateNews polledAt saved activity = case saved.pullState of
    Just before
        | before /= activity.state -> Just $ fromMaybe ghostChange newest
    Just _ -> Nothing
    Nothing -> case activity.state of
        Open -> Nothing
        Closed -> newest
        Merged -> newest
  where
    changes = mapMaybe (\item -> (item.at,) <$> stateChangedBy activity.state item.event) activity.timeline
    make = case activity.state of
        Closed -> PullClosed
        Merged -> PullMerged
        Open -> PullReopened
    newest = case changes of
        [] -> Nothing
        matches -> let (at, by) = last matches in Just NewsItem {at, event = make by}
    ghostChange = NewsItem {at = polledAt, event = make ghostLogin}


-- | The required checks as seen: each name with its facts, in the
-- rollup's order; an optional check is left out. From a required check
-- @build@ passed and an optional @lint@ failed, the one entry @build@
-- with its facts.
requiredFacts :: [Check] -> [SeenCheck]
requiredFacts checks =
    [SeenCheck {name = check.name, facts = check.facts} | check <- checks, check.requirement == Required]


-- | The url that identifies a thread: its root comment's.
rootUrl :: ReviewThread -> Url
rootUrl thread = (NE.head thread.comments).url


-- | @replacing key old new@: the old entries with the new ones replacing
-- those of the same key, the old order kept, and the rest of the new
-- appended. From the old @[a1, b1]@ and the new @[b2, c1]@ keyed by
-- letter, @[a1, b2, c1]@.
replacing :: (Eq key) => (a -> key) -> [a] -> [a] -> [a]
replacing key old new = map (\entry -> fromMaybe entry $ find ((== key entry) . key) new) old <> added
  where
    added = filter (\entry -> key entry `notElem` map key old) new


-- | @adding old new@: the old urls with the new ones not already there
-- appended, in order. From the old @[a]@ and the new @[a, b]@, @[a, b]@.
adding :: [Url] -> [Url] -> [Url]
adding old new = old <> [url | url <- new, url `notElem` old]
