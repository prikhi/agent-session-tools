{- | What @watch@ decides from one poll of one pull request: which of its
facts are news against the state saved, and the state the poll leaves
('newsOf'); one function per kind of news, each a classification as
ordered alternatives, the first clause that fits winning (a
conversation comment, a review, a line comment, a thread, the head, the
required checks, the mergeable value, the pull request's state). Pure;
the reads are in "AgentSessionTools.Watch", which polls and holds.
-}
module AgentSessionTools.Watch.Internal.News
    ( PollFacts (..)
    , newsOf
    , commentNews
    , reviewNews
    , lineCommentNews
    , threadNews
    , headNews
    , checksNews
    , mergeNews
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
    , TimelineEvent (..)
    , TimelineItem (..)
    )
import AgentSessionTools.GitHub.Checks (bucketOf, isRed)
import AgentSessionTools.GitHub.Pull (PullState (..))
import AgentSessionTools.GitHub.Types
    ( Login
    , MergeableState (..)
    , PullNumber
    , ThreadResolution (..)
    , Url
    , ghostLogin
    )
import AgentSessionTools.Watch.State
    ( SavedCheck (..)
    , SeenComment (..)
    , SeenThread (..)
    , WatchState (..)
    , commentSeenAt
    , lineCommentReported
    , reviewReported
    , threadResolutionSaved
    )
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
    )


-- | What one poll of one pull request saw.
data PollFacts = PollFacts
    { number :: PullNumber
    -- ^ The pull request's number.
    , activity :: PullActivity
    -- ^ What the activity read answered, its comments and timeline
    -- already cut at the window.
    , polledAt :: UTCTime
    -- ^ When the poll started: the time of an item GitHub does not date.
    , window :: UTCTime
    -- ^ The window's start the read was made with.
    }
    deriving stock (Eq, Show)


-- | The pull request's news from the poll against the state saved, and
-- the state the poll leaves: every comment, review, thread, head, check
-- and value seen is marked, the poll's start left for the caller to set
-- ('AgentSessionTools.Watch.State.withSince'). The items are in time
-- order, ties in the order of the kinds below. From a poll whose one new
-- comment at 09:10 is by a login not in the bots, against the empty
-- state, the news is that one comment and the state holds its url with
-- its @updatedAt@, the head, the required checks, the known mergeable
-- value and the pull request's state.
newsOf :: [Login] -> PollFacts -> WatchState -> (PullNews, WatchState)
newsOf bots poll saved = (PullNews {number = poll.number, title = activity.title, items}, next)
  where
    activity = poll.activity
    commentResults = map (commentNews bots poll.window saved) activity.comments
    threadComments = [(thread, comment) | thread <- activity.reviewThreads, comment <- NE.toList thread.comments]
    items =
        sortOn (.seenAt) $
            mapMaybe fst commentResults
                <> mapMaybe (reviewNews poll.window saved) activity.reviews
                <> mapMaybe (uncurry $ lineCommentNews poll.window saved) threadComments
                <> mapMaybe (threadNews poll.polledAt saved) activity.reviewThreads
                <> maybeToList (headNews poll.polledAt saved activity)
                <> maybeToList (checksNews poll.polledAt saved activity.checks)
                <> maybeToList (mergeNews poll.polledAt saved activity.mergeable)
                <> maybeToList (pullStateNews poll.polledAt saved activity)
    next =
        WatchState
            { since = saved.since
            , pullState = Just activity.state
            , comments = replacing (.url) (map snd commentResults) saved.comments
            , reviews = adding (map (.url) activity.reviews) saved.reviews
            , lineComments = adding (map ((.url) . snd) threadComments) saved.lineComments
            , threads = replacing (.url) (map seenThread activity.reviewThreads) saved.threads
            , headSha = Just activity.headSha
            , checks = requiredFacts activity.checks
            , mergeable = case activity.mergeable of
                MergeableUnknown -> saved.mergeable
                known -> Just known
            }
    seenThread thread = SeenThread {url = rootUrl thread, resolution = thread.resolution}


-- | A conversation comment as news, with its mark; the clauses in order,
-- the first that fits winning: its url saved, by a bot, its @updatedAt@
-- past the saved one, an edit at that time; its url saved otherwise,
-- nothing (a human's edit is never news); its url not saved and created
-- at or after the window, a new comment at its creation; its url not
-- saved, created before the window, by a bot, an edit (the bot's comment
-- was created before the window and edited inside it); else nothing. In
-- every clause the url is marked with the comment's @updatedAt@. From a
-- bot's comment saved at 08:00 and seen with @updatedAt@ 09:00, an edit
-- at 09:00 and the mark 09:00.
commentNews :: [Login] -> UTCTime -> WatchState -> Comment -> (Maybe News, SeenComment)
commentNews bots window saved comment = (news, SeenComment {url = comment.url, updatedAt = comment.updatedAt})
  where
    news = case commentSeenAt comment.url saved of
        Just seenAt
            | comment.by `elem` bots, comment.updatedAt > seenAt -> Just $ newsAt comment.updatedAt CommentEdited
            | otherwise -> Nothing
        Nothing
            | comment.at >= window -> Just $ newsAt comment.at NewComment
            | comment.by `elem` bots -> Just $ newsAt comment.updatedAt CommentEdited
            | otherwise -> Nothing
    newsAt seenAt make =
        News {seenAt, event = make CommentNews {by = comment.by, body = comment.body, url = comment.url}}


-- | A review as news; the clauses in order: its url not saved and
-- submitted at or after the window, a review at its submission; else
-- nothing. The url is marked either way by the caller. From a review
-- submitted at 09:00 inside a window from 08:00, not yet saved, a review
-- at 09:00.
reviewNews :: UTCTime -> WatchState -> Review -> Maybe News
reviewNews window saved review
    | not (reviewReported review.url saved)
    , review.at >= window =
        Just News {seenAt = review.at, event = Reviewed facts}
    | otherwise = Nothing
  where
    facts = ReviewNews {by = review.by, state = review.state, body = review.body, url = review.url}


-- | A thread's comment as news; the clauses in order: its url not saved
-- and created at or after the window, a line comment at its creation,
-- sited where its thread is; else nothing. The url is marked either way
-- by the caller. From a reply created at 09:00 inside a window from
-- 08:00 on a thread at @src/a.hs@ line 12, a line comment there at 09:00.
lineCommentNews :: UTCTime -> WatchState -> ReviewThread -> Comment -> Maybe News
lineCommentNews window saved thread comment
    | not (lineCommentReported comment.url saved)
    , comment.at >= window =
        Just News {seenAt = comment.at, event = LineCommented facts}
    | otherwise = Nothing
  where
    facts = LineNews {by = comment.by, site = thread.site, body = comment.body, url = comment.url}


-- | A thread as news, by its root comment's url; the clauses in order: a
-- resolution saved for it that differs from the thread's now by
-- constructor (resolved against unresolved; the resolver's login does
-- not count), a change at the poll's time, since GitHub dates no
-- resolution in what the query reads; else nothing. The resolution is
-- saved either way by the caller. From a thread saved unresolved and
-- read resolved, a change at the poll's time.
threadNews :: UTCTime -> WatchState -> ReviewThread -> Maybe News
threadNews polledAt saved thread = case threadResolutionSaved (rootUrl thread) saved of
    Just before
        | marked before /= marked thread.resolution ->
            Just
                News
                    { seenAt = polledAt
                    , event = ThreadChanged ThreadNews {site = thread.site, resolution = thread.resolution}
                    }
    _ -> Nothing
  where
    marked = (/= Unresolved)


-- | The head as news; the clauses in order: a head saved that differs
-- from the head now, a move from the saved one to it; else nothing. The
-- move's time is the new head's own commit item's committed date when
-- the timeline holds it, else the poll's. The push is a force push by
-- its actor when a force-push item ends at the head now, with no commit
-- count; else a plain push whose count is 'Just' the commit items after
-- the saved head's own when the timeline holds both heads' own items,
-- else 'Nothing' (the items are windowed by committed date, so a commit
-- made before the window and pushed inside it is absent). From a head
-- saved as @a@, read as @b@, with the timeline holding @a@ then @b@
-- committed at 09:00, a plain push of 1 commit at 09:00.
headNews :: UTCTime -> WatchState -> PullActivity -> Maybe News
headNews polledAt saved activity = case saved.headSha of
    Just before
        | before /= now ->
            Just
                News
                    { seenAt = maybe polledAt (.at) $ find ((== Committed now) . (.event)) activity.timeline
                    , event = HeadMoved HeadNews {from = before, to = now, commits = commitsAfter before, push}
                    }
    _ -> Nothing
  where
    now = activity.headSha
    push = case [force.by | item <- activity.timeline, ForcePushed force <- [item.event], force.to == now] of
        [] -> PlainPush
        pushers -> ForcedBy $ last pushers
    commitShas = [sha | item <- activity.timeline, Committed sha <- [item.event]]
    commitsAfter before = case (push, break (== before) commitShas) of
        (ForcedBy _, _) -> Nothing
        (PlainPush, (_, _ : after)) | now `elem` after -> Just $ length after
        (PlainPush, _) -> Nothing


-- | The required checks as news; the clauses in order: the required
-- checks' names and facts now differ from those saved (nothing saved and
-- a required check now included; the order does not count), the summary
-- at the poll's time; else nothing. The required facts are saved either
-- way by the caller; an optional check is never saved and never news.
-- From one required check saved as passed and read as failed, a summary
-- of one failed check, red, at the poll's time.
checksNews :: UTCTime -> WatchState -> [Check] -> Maybe News
checksNews polledAt saved checks
    | byName required /= byName saved.checks =
        Just News {seenAt = polledAt, event = ChecksChanged $ checkSummary required}
    | otherwise = Nothing
  where
    required = requiredFacts checks
    byName = sortOn (.name)


-- | The summary of the required checks: each one's bucket counted, and
-- the names whose bucket is red, in the rollup's order. From a passed
-- and a failed check, one in each bucket and the failed one red.
checkSummary :: [SavedCheck] -> CheckSummary
checkSummary required =
    CheckSummary
        { byBucket = Map.fromListWith (+) [(bucketOf check.facts, 1) | check <- required]
        , red = [check.name | check <- required, isRed $ bucketOf check.facts]
        }


-- | The mergeable value as news; the clauses in order: the value read is
-- known (@MERGEABLE@ or @CONFLICTING@) and differs from the value saved,
-- or none is saved, the value at the poll's time; else nothing (an
-- @UNKNOWN@ read decides nothing: GitHub computes it lazily, and a read
-- does not settle it). The caller saves a known value and keeps the
-- saved one under @UNKNOWN@. From nothing saved and @MERGEABLE@ read, the
-- value; from @MERGEABLE@ saved and @UNKNOWN@ read, nothing.
mergeNews :: UTCTime -> WatchState -> MergeableState -> Maybe News
mergeNews polledAt saved = \case
    MergeableUnknown -> Nothing
    known
        | Just known /= saved.mergeable -> Just News {seenAt = polledAt, event = MergeChanged known}
        | otherwise -> Nothing


-- | The pull request's state as news; the clauses in order: a state
-- saved that differs from the state now, the closing (@CLOSED@), the
-- merging (@MERGED@) or the reopening (@OPEN@) by the login of the newest
-- matching timeline item in the window, at that item's time, or by the
-- @ghost@ login at the poll's time when the window holds no such item;
-- nothing saved, nothing (the state is saved by the caller); else
-- nothing. From @OPEN@ saved and @MERGED@ read with a merging by
-- @example-user@ at 09:00 in the window, a merge by that login at 09:00.
pullStateNews :: UTCTime -> WatchState -> PullActivity -> Maybe News
pullStateNews polledAt saved activity = case saved.pullState of
    Just before
        | before /= activity.state -> Just $ case activity.state of
            Closed -> newest PullClosed [(item.at, by) | item <- activity.timeline, ClosedBy by <- [item.event]]
            Merged -> newest PullMerged [(item.at, by) | item <- activity.timeline, MergedBy by <- [item.event]]
            Open -> newest PullReopened [(item.at, by) | item <- activity.timeline, ReopenedBy by <- [item.event]]
    _ -> Nothing
  where
    newest make = \case
        [] -> News {seenAt = polledAt, event = make ghostLogin}
        matches -> let (at, by) = last matches in News {seenAt = at, event = make by}


-- | The required checks as saved: each name with its facts, in the
-- rollup's order.
requiredFacts :: [Check] -> [SavedCheck]
requiredFacts checks =
    [SavedCheck {name = check.name, facts = check.facts} | check <- checks, check.requirement == Required]


-- | A thread's one handle: its root comment's url.
rootUrl :: ReviewThread -> Url
rootUrl thread = (NE.head thread.comments).url


-- | The entries with the new ones replacing the old of the same key, the
-- old order kept, and the rest appended. From @[a1, b1]@ and new
-- @[b2, c1]@ keyed by letter, @[a1, b2, c1]@.
replacing :: (Eq key) => (a -> key) -> [a] -> [a] -> [a]
replacing key new old = map (\entry -> fromMaybe entry $ find ((== key entry) . key) new) old <> added
  where
    added = filter (\entry -> key entry `notElem` map key old) new


-- | The urls with the new ones not already there appended, in order.
adding :: [Url] -> [Url] -> [Url]
adding new old = old <> [url | url <- new, url `notElem` old]
