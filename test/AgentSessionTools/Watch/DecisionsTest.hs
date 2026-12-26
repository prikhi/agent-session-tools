{- | The watch's pure decisions, under the watch's own module name so
the suite may import the Internal modules (the fence admits a test
named under @AgentSessionTools.Watch@): the window's start, the
report's, and the start a poll leaves; every clause of the news
functions by one case each, and one case per clause order, each built
so the facts satisfy the clause and the one after it, so a swap changes
the answer (a conversation comment's five clauses, a review's, a line
comment's and a thread's two, the head's with the push and the count,
the required checks' with the red and newly red names and the head
move, the mergeable value's, the merge state's two with every value of
'MergeStateStatus', the pull request's state's three); the whole poll's
items in time order with their tie order and the state it leaves, the
@behind@ mark among it; the merge of held and fresh items; the wake rule by enumeration
of 'NewsEvent' under both rules, with the all-pass rule; and the wait's
next step by its clause order.
-}
module AgentSessionTools.Watch.DecisionsTest
    ( tests
    ) where

import Data.Text (Text)
import Data.Time (UTCTime (..), addUTCTime, fromGregorian)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map

import AgentSessionTools.Build
    ( branch
    , checkRun
    , closing
    , committed
    , conversationComment
    , editedComment
    , forcePushed
    , fullSha
    , jobRef
    , login
    , merging
    , pullActivity
    , reopening
    , reviewNumbered
    , thread
    , threadComment
    , utc
    )
import AgentSessionTools.GitHub.Activity
    ( Check (..)
    , Comment (..)
    , PullActivity (mergeState)
    , Requirement (..)
    , Review (..)
    , ReviewThread (..)
    )
import AgentSessionTools.GitHub.Checks (Bucket (..), CheckConclusion (..), CheckName (..), CheckRunProgress (..))
import AgentSessionTools.GitHub.Failure (ApiFailure (..))
import AgentSessionTools.GitHub.Pull (PullState (..))
import AgentSessionTools.GitHub.Types
    ( LineRef (..)
    , LineStanding (..)
    , Login
    , MergeStateStatus (..)
    , MergeableState (..)
    , PullNumber (..)
    , ReviewState (..)
    , Seconds (..)
    , ThreadResolution (..)
    , ghostLogin
    )
import AgentSessionTools.Watch.Internal.News
    ( PollFacts (..)
    , behindNews
    , checkSummary
    , checksNews
    , commentNews
    , headNews
    , lineCommentNews
    , mergeableNews
    , mergedItems
    , newsOf
    , pullStateNews
    , reviewNews
    , threadNews
    )
import AgentSessionTools.Watch.Internal.Wake
    ( WaitClock (..)
    , WaitFacts (..)
    , WatchNext (..)
    , allPassing
    , nextWatchStep
    , untilNextPoll
    , wakes
    )
import AgentSessionTools.Watch.Internal.Window (reportSince, secondBefore, windowStart)
import AgentSessionTools.Watch.State
    ( ReportedComment (..)
    , SeenCheck (..)
    , SeenThread (..)
    , WatchState (..)
    , emptyWatchState
    )
import AgentSessionTools.Watch.Types
    ( ActivityUnreadData (..)
    , CheckSummary (..)
    , CommentNews (..)
    , HeadNews (..)
    , LineNews (..)
    , NewsEvent (..)
    , NewsItem (..)
    , PullNews (..)
    , Push (..)
    , ReviewNews (..)
    , ThreadNews (..)
    , WakeRule (..)
    , kindWord
    )


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Watch decisions"
        [ testGroup "the window" windowTests
        , testGroup "a conversation comment" commentTests
        , testGroup "a review and a line comment" reviewTests
        , testGroup "a thread" threadTests
        , testGroup "the head" headTests
        , testGroup "the checks" checksTests
        , testGroup "the mergeable value" mergeTests
        , testGroup "the merge state" behindTests
        , testGroup "the pull request's state" stateTests
        , testGroup "the poll" pollTests
        , testGroup "the wake rule" wakeTests
        , testGroup "the wait's step" stepTests
        ]


-- | 'windowStart', 'reportSince' and 'secondBefore'.
windowTests :: [TestTree]
windowTests =
    [ testCase "the window starts at the saved start, else the first-poll default" $ do
        windowStart (Just $ utc 8 0) firstWindowStart Nothing @?= utc 8 0
        windowStart Nothing firstWindowStart Nothing @?= firstWindowStart
    , testCase "--since earlier than the start widens the window to it; a later --since leaves it as it is" $ do
        windowStart (Just $ utc 8 0) firstWindowStart (Just $ utc 7 0) @?= utc 7 0
        windowStart (Just $ utc 8 0) firstWindowStart (Just $ utc 9 0) @?= utc 8 0
        windowStart Nothing firstWindowStart (Just $ utc 9 0) @?= firstWindowStart
    , testCase "the report's since is the earliest start of the set; for an empty set --since, else the default" $ do
        reportSince [utc 8 0, utc 7 30] Nothing firstWindowStart @?= utc 7 30
        reportSince [utc 8 0, utc 7 30] (Just $ utc 6 0) firstWindowStart @?= utc 7 30
        reportSince [] (Just $ utc 7 0) firstWindowStart @?= utc 7 0
        reportSince [] Nothing firstWindowStart @?= firstWindowStart
    , testCase "the start a poll leaves is the whole second before it: a fraction floored, a whole second stepped" $ do
        secondBefore (UTCTime day (9 * 3600 + 0.5)) @?= UTCTime day (9 * 3600 - 1)
        secondBefore (UTCTime day (9 * 3600)) @?= UTCTime day (9 * 3600 - 1)
        secondBefore (UTCTime day 0.2) @?= UTCTime (fromGregorian 2026 12 7) (24 * 3600 - 1)
    ]
  where
    firstWindowStart = utc 1 0
    day = fromGregorian 2026 12 8


-- | 'commentNews': the five clauses and their order, with the window's
-- inclusive boundary.
commentTests :: [TestTree]
commentTests =
    [ testCase "1: reported, by a bot, updatedAt past the reported one: an edit at that time" $
        commentNews bots window (reported botOld $ utc 8 0) botEdited @?= Just (edited botEdited)
    , testCase "2: reported otherwise: a bot's comment with its updatedAt unmoved, and a human's edit, are nothing" $ do
        commentNews bots window (reported botOld $ utc 9 5) botEdited @?= Nothing
        commentNews bots window (reported humanOld $ utc 8 0) humanEdited @?= Nothing
    , testCase "3: not reported, created at or after the window: a new comment at its creation" $ do
        commentNews bots window emptyWatchState humanNew @?= Just (new humanNew)
        commentNews bots window emptyWatchState atWindow @?= Just (new atWindow)
    , testCase "4: not reported, created before the window, by a bot: an edit at its updatedAt" $
        commentNews bots window emptyWatchState botLate @?= Just (edited botLate)
    , testCase "5: not reported, created before the window, by a human: nothing" $
        commentNews bots window emptyWatchState humanLate @?= Nothing
    , testCase "the order: 1 before 3 (a reported bot's comment inside the window is an edit, not new)" $
        commentNews bots window (reported botNew $ utc 9 0) botNewEdited @?= Just (edited botNewEdited)
    , testCase "the order: 2 before 3 (a reported human's comment inside the window is nothing, not new)" $
        commentNews bots window (reported humanNew $ utc 9 10) humanNew @?= Nothing
    , testCase "the order: 3 before 4 (a bot's comment created inside the window is new, not an edit)" $
        commentNews bots window emptyWatchState botNew @?= Just (new botNew)
    ]
  where
    reported comment updatedAt = reportedComments [ReportedComment {url = comment.url, updatedAt}]
    botOld = editedComment 1 botName (utc 7 0) (utc 8 0) "Summary."
    botEdited = editedComment 1 botName (utc 7 0) (utc 9 5) "Summary, updated."
    humanOld = editedComment 2 humanName (utc 7 10) (utc 8 0) "Remark."
    humanEdited = editedComment 2 humanName (utc 7 10) (utc 9 5) "Remark, fixed."
    humanNew = conversationComment 3 humanName (utc 9 10) "Hello."
    atWindow = conversationComment 7 humanName window "At the window."
    botLate = editedComment 4 botName (utc 7 20) (utc 9 5) "Checks."
    humanLate = editedComment 5 humanName (utc 7 30) (utc 9 5) "Old."
    botNew = conversationComment 6 botName (utc 9 0) "Posted."
    botNewEdited = editedComment 6 botName (utc 9 0) (utc 9 20) "Posted, updated."
    new comment = NewsItem {at = comment.at, event = CommentAdded $ facts comment}
    edited comment = NewsItem {at = comment.updatedAt, event = CommentEdited $ facts comment}
    facts comment = CommentNews {by = comment.by, body = comment.body, url = comment.url}


-- | 'reviewNews' and 'lineCommentNews': the two clauses of each, with
-- the window's inclusive boundary.
reviewTests :: [TestTree]
reviewTests =
    [ testCase "a review not reported, submitted at or after the window: a review at its submission" $ do
        reviewNews window emptyWatchState approval @?= Just (reviewed approval)
        reviewNews window emptyWatchState atWindow @?= Just (reviewed atWindow)
    , testCase "a review reported, or one submitted before the window: nothing" $ do
        reviewNews window emptyWatchState {reviews = [approval.url]} approval @?= Nothing
        reviewNews window emptyWatchState older @?= Nothing
    , testCase "a thread's comment not reported, created at or after the window: a line comment at its site" $ do
        lineCommentNews window emptyWatchState held reply @?= Just (lined reply)
        lineCommentNews window emptyWatchState held replyAtWindow @?= Just (lined replyAtWindow)
    , testCase "a thread's comment reported, or one created before the window: nothing" $ do
        lineCommentNews window emptyWatchState {lineComments = [reply.url]} held reply @?= Nothing
        lineCommentNews window emptyWatchState held root @?= Nothing
    ]
  where
    approval = reviewNumbered 1 humanName (utc 9 15) ReviewApproved "Ship it." (fullSha "b")
    atWindow = reviewNumbered 3 humanName window ReviewCommented "At the window." (fullSha "b")
    older = reviewNumbered 2 humanName (utc 8 0) ReviewCommented "Fine." (fullSha "a")
    reviewed review =
        NewsItem
            { at = review.at
            , event = Reviewed ReviewNews {by = review.by, state = review.state, body = review.body, url = review.url}
            }
    root = threadComment 11 humanName (utc 8 0) "Rename this."
    reply = threadComment 12 humanName (utc 9 20) "Done."
    replyAtWindow = threadComment 13 humanName window "At the window."
    held = thread "src/a.hs" (OnNewLine 12) Unresolved Current $ root NE.:| [reply, replyAtWindow]
    lined comment =
        NewsItem
            { at = comment.at
            , event = LineCommented LineNews {by = comment.by, site = held.site, body = comment.body, url = comment.url}
            }


-- | 'threadNews': the two clauses.
threadTests :: [TestTree]
threadTests =
    [ testCase "1: seen unresolved, read resolved (and the other way): a change at the poll's time" $ do
        threadNews polledAt (seen Unresolved) (held $ Resolved $ Just human)
            @?= Just NewsItem {at = polledAt, event = ThreadChanged ThreadNews {site, resolution = byHuman}}
        threadNews polledAt (seen $ Resolved $ Just human) (held Unresolved)
            @?= Just NewsItem {at = polledAt, event = ThreadChanged ThreadNews {site, resolution = Unresolved}}
    , testCase "2: the resolver's login does not count, and a thread never seen is nothing, resolved or not" $ do
        threadNews polledAt (seen $ Resolved Nothing) (held $ Resolved $ Just human) @?= Nothing
        threadNews polledAt emptyWatchState (held Unresolved) @?= Nothing
        threadNews polledAt emptyWatchState (held $ Resolved $ Just human) @?= Nothing
    ]
  where
    root = threadComment 11 humanName (utc 8 40) "Rename this."
    held resolution = thread "src/a.hs" (OnNewLine 12) resolution Current $ NE.singleton root
    unresolved = held Unresolved
    site = unresolved.site
    byHuman = Resolved $ Just human
    seen resolution = emptyWatchState {threads = [SeenThread {url = root.url, resolution}]}


-- | 'headNews': the two clauses, the push and the count.
headTests :: [TestTree]
headTests =
    [ testCase "1: a head seen that differs: a plain push with the commits after it, at the new head's time" $ do
        headNews polledAt (seenHead a) (at b [committed a (utc 8 5), committed b (utc 8 20)])
            @?= Just (moved (utc 8 20) HeadNews {from = a, to = b, push = PlainPush $ Just 1})
        pushOf (headNews polledAt (seenHead a) (at c threeCommits)) >>= (@?= PlainPush (Just 2))
    , testCase "the count is Nothing when the window lacks either head's item; the poll's time without the new one" $ do
        headNews polledAt (seenHead a) (at b [committed b (utc 8 20)])
            @?= Just (moved (utc 8 20) HeadNews {from = a, to = b, push = PlainPush Nothing})
        headNews polledAt (seenHead a) (at b [committed a (utc 8 5)])
            @?= Just (moved polledAt HeadNews {from = a, to = b, push = PlainPush Nothing})
        headNews polledAt (seenHead a) (at b [])
            @?= Just (moved polledAt HeadNews {from = a, to = b, push = PlainPush Nothing})
    , testCase "a force push ending at the head now names its pusher and counts nothing, even with both items held" $ do
        headNews
            polledAt
            (seenHead a)
            (at b [committed a (utc 8 5), committed b (utc 8 20), forcePushed humanName (utc 8 25) a b])
            @?= Just (moved (utc 8 20) HeadNews {from = a, to = b, push = ForcedBy human})
        pushOf (headNews polledAt (seenHead a) (at b [forcePushed humanName (utc 8 25) a c]))
            >>= (@?= PlainPush Nothing)
    , testCase "two force pushes ending at the head now: the newest one's pusher" $
        pushOf
            ( headNews
                polledAt
                (seenHead a)
                (at b [forcePushed botName (utc 8 25) a b, forcePushed humanName (utc 8 26) c b])
            )
            >>= (@?= ForcedBy human)
    , testCase "2: the same head, or none seen: nothing" $ do
        headNews polledAt (seenHead b) (at b [committed b (utc 8 20)]) @?= Nothing
        headNews polledAt emptyWatchState (at b [committed b (utc 8 20)]) @?= Nothing
    ]
  where
    a = fullSha "a"
    b = fullSha "b"
    c = fullSha "c"
    threeCommits = [committed a (utc 8 5), committed b (utc 8 20), committed c (utc 8 30)]
    seenHead sha = emptyWatchState {headSha = Just sha}
    at sha timeline = pullActivity 7 Open sha Mergeable [] [] [] timeline []
    moved time move = NewsItem {at = time, event = HeadMoved move}
    pushOf = \case
        Just NewsItem {event = HeadMoved move} -> pure move.push
        other -> assertFailure $ "expected a head move, got " <> show other


-- | 'checksNews' and 'checkSummary': the two clauses, the red and the
-- newly red names, the head move.
checksTests :: [TestTree]
checksTests =
    [ testCase "1: nothing seen and a required check now, or the facts changed: the summary at the poll's time" $ do
        checksNews polledAt emptyWatchState (onHead b [green])
            @?= Just NewsItem {at = polledAt, event = ChecksChanged $ summaryOf [(Pass, 1)] [] []}
        checksNews polledAt (seenChecks [green]) (onHead b [red])
            @?= Just NewsItem {at = polledAt, event = ChecksChanged $ summaryOf [(Fail, 1)] [name] [name]}
    , testCase "1: a standing red beside another check's change: the summary with the standing one not newly red" $
        checksNews polledAt (seenChecks [red]) (onHead b [red, docsRed])
            @?= Just NewsItem {at = polledAt, event = ChecksChanged $ summaryOf [(Fail, 2)] [name, docsName] [docsName]}
    , testCase "1: the head moved: the same names and facts are news again, every red on the new head newly red" $ do
        checksNews polledAt (seenChecks [red]) {headSha = Just a} (onHead b [red])
            @?= Just NewsItem {at = polledAt, event = ChecksChanged $ summaryOf [(Fail, 1)] [name] [name]}
        checksNews polledAt (seenChecks [red]) {headSha = Just b} (onHead b [red]) @?= Nothing
    , testCase "2: the same names and facts, in any order, or an optional check alone: nothing" $ do
        checksNews polledAt (seenChecks [green]) (onHead b [green]) @?= Nothing
        checksNews polledAt (seenChecks [green, docs]) (onHead b [docs, green]) @?= Nothing
        checksNews polledAt emptyWatchState (onHead b [optional]) @?= Nothing
    , testCase "the summary: a bucket per required check with its count, the red names in the rollup's order" $ do
        checkSummary [] (seenOf [green, red, docs]) @?= summaryOf [(Pass, 2), (Fail, 1)] [name] [name]
        checkSummary [] [] @?= summaryOf [] [] []
    , testCase "a cancelled required check is red, as a failed one is" $ do
        checkSummary [] (seenOf [cancelled]) @?= summaryOf [(Cancel, 1)] [name] [name]
        wakes DecisionsOnly (ChecksChanged $ summaryOf [(Cancel, 1)] [name] [name]) @?= True
    , testCase "newly red: a red check not red when last seen; a standing red is red but not newly red" $ do
        checkSummary (seenOf [red]) (seenOf [red]) @?= summaryOf [(Fail, 1)] [name] []
        checkSummary (seenOf [red, docs]) (seenOf [red, docsRed])
            @?= summaryOf [(Fail, 2)] [name, CheckName "docs"] [CheckName "docs"]
        checkSummary (seenOf [green]) (seenOf [red]) @?= summaryOf [(Fail, 1)] [name] [name]
    ]
  where
    name = CheckName "check"
    docsName = CheckName "docs"
    a = fullSha "a"
    b = fullSha "b"
    onHead sha = pullActivity 7 Open sha Mergeable [] [] [] []
    green = checkRun "check" Required (CompletedWith ConclusionSuccess) (Just $ jobRef 100000000204 10000000200 1)
    red = checkRun "check" Required (CompletedWith ConclusionFailure) (Just $ jobRef 100000000204 10000000200 2)
    cancelled = checkRun "check" Required (CompletedWith ConclusionCancelled) Nothing
    docs = checkRun "docs" Required (CompletedWith ConclusionSuccess) Nothing
    docsRed = checkRun "docs" Required (CompletedWith ConclusionFailure) Nothing
    optional = checkRun "lint" Optional (CompletedWith ConclusionFailure) Nothing
    seenChecks checks = emptyWatchState {checks = seenOf checks}
    seenOf checks = [SeenCheck {name = check.name, facts = check.facts} | check <- checks]
    summaryOf counts redNames newlyRed = CheckSummary {byBucket = Map.fromList counts, red = redNames, newlyRed}


-- | 'mergeableNews': the two clauses.
mergeTests :: [TestTree]
mergeTests =
    [ testCase "1: a known value with none seen, or differing from the seen one: the value at the poll's time" $ do
        mergeableNews polledAt emptyWatchState Mergeable
            @?= Just NewsItem {at = polledAt, event = MergeableChanged Mergeable}
        mergeableNews polledAt (seenMergeable Mergeable) Conflicting
            @?= Just NewsItem {at = polledAt, event = MergeableChanged Conflicting}
    , testCase "2: the seen value again, or UNKNOWN whatever is seen: nothing" $ do
        mergeableNews polledAt (seenMergeable Mergeable) Mergeable @?= Nothing
        mergeableNews polledAt emptyWatchState MergeableUnknown @?= Nothing
        mergeableNews polledAt (seenMergeable Conflicting) MergeableUnknown @?= Nothing
    ]
  where
    seenMergeable value = emptyWatchState {mergeable = Just value}


-- | 'behindNews': the two clauses, every merge state through it by
-- enumeration of 'MergeStateStatus'.
behindTests :: [TestTree]
behindTests =
    [ testCase "1: BEHIND with no head reported, or another head: the base it is behind, at the poll's time" $ do
        behindNews polledAt emptyWatchState (behindAt b) @?= Just behindItem
        behindNews polledAt (reportedAt a) (behindAt b) @?= Just behindItem
    , testCase "2: BEHIND at the head already reported: nothing" $
        behindNews polledAt (reportedAt b) (behindAt b) @?= Nothing
    , testCase "every merge state but BEHIND is nothing, UNKNOWN and DIRTY among them, by enumeration" $
        [ (value, behindNews polledAt emptyWatchState $ (at b) {mergeState = value})
        | value <- [minBound .. maxBound]
        ]
            @?= [(value, if value == MergeBehind then Just behindItem else Nothing) | value <- [minBound .. maxBound]]
    ]
  where
    a = fullSha "a"
    b = fullSha "b"
    at sha = pullActivity 7 Open sha Mergeable [] [] [] [] []
    behindAt sha = (at sha) {mergeState = MergeBehind}
    reportedAt sha = emptyWatchState {behindReportedHead = Just sha}
    behindItem = NewsItem {at = polledAt, event = PullBehind $ branch "main"}


-- | 'pullStateNews': the three clauses.
stateTests :: [TestTree]
stateTests =
    [ testCase "1: open seen, closed read: closed by the newest closing's login at its time; merged, reopened" $ do
        pullStateNews polledAt (seenState Open) (inState Closed [closing humanName (utc 9 5)])
            @?= Just NewsItem {at = utc 9 5, event = PullClosed human}
        pullStateNews polledAt (seenState Open) (inState Merged [merging humanName (utc 9 10)])
            @?= Just NewsItem {at = utc 9 10, event = PullMerged human}
        pullStateNews polledAt (seenState Closed) (inState Open [reopening humanName (utc 9 12)])
            @?= Just NewsItem {at = utc 9 12, event = PullReopened human}
        pullStateNews polledAt (seenState Open) (inState Closed twoClosings)
            @?= Just NewsItem {at = utc 9 5, event = PullClosed human}
    , testCase "1: the timeline holds no such item: the ghost login at the poll's time" $
        pullStateNews polledAt (seenState Open) (inState Closed [])
            @?= Just NewsItem {at = polledAt, event = PullClosed ghostLogin}
    , testCase "2: nothing seen, read closed or merged with its item in the window: the closing from that item" $ do
        pullStateNews polledAt emptyWatchState (inState Merged [merging humanName (utc 9 10)])
            @?= Just NewsItem {at = utc 9 10, event = PullMerged human}
        pullStateNews polledAt emptyWatchState (inState Closed [closing humanName (utc 9 5)])
            @?= Just NewsItem {at = utc 9 5, event = PullClosed human}
    , testCase "2: nothing seen and no item in the window, or read open: nothing, saved silently" $ do
        pullStateNews polledAt emptyWatchState (inState Merged []) @?= Nothing
        pullStateNews polledAt emptyWatchState (inState Closed []) @?= Nothing
        pullStateNews polledAt emptyWatchState (inState Open [reopening humanName (utc 9 12)]) @?= Nothing
    , testCase "3: the same state: nothing, even with a closing item in the window" $
        pullStateNews polledAt (seenState Closed) (inState Closed [closing humanName (utc 9 5)]) @?= Nothing
    ]
  where
    seenState state = emptyWatchState {pullState = Just state}
    inState state timeline = pullActivity 7 state (fullSha "b") Mergeable [] [] [] timeline []
    -- Two closings, the human's the newer.
    twoClosings = [closing botName (utc 9 1), closing humanName (utc 9 5)]


-- | 'newsOf': the items in time order with their tie order, the state
-- the poll leaves; and 'mergedItems'.
pollTests :: [TestTree]
pollTests =
    [ testCase "items at one time keep the kinds' order: thread, head, checks, mergeable, behind, closed" $ do
        let (news, _) = newsOf bots seen poll
        map (\item -> (item.at, kindWord item.event)) news.items
            @?= [ (utc 8 50, "comment")
                , (polledAt, "thread")
                , (polledAt, "head")
                , (polledAt, "checks")
                , (polledAt, "mergeable")
                , (polledAt, "behind")
                , (polledAt, "closed")
                ]
        (news.number, news.title) @?= (PullNumber 7, "Pull request 7")
    , testCase "the items are in time order across the kinds: a head's commit dated before a comment comes first" $ do
        let (news, _) = newsOf bots seen poll {activity = withCommit}
        map (\item -> (item.at, kindWord item.event)) news.items
            @?= [ (utc 8 45, "head")
                , (utc 8 50, "comment")
                , (polledAt, "thread")
                , (polledAt, "checks")
                , (polledAt, "mergeable")
                , (polledAt, "closed")
                ]
    , testCase "the state left: the reported marks added, the baselines seen, UNKNOWN keeps the seen value" $ do
        let (_, next) = newsOf bots seen poll
        map (\mark -> (mark.url, mark.updatedAt)) next.comments @?= [(comment.url, utc 8 50)]
        next.reviews @?= []
        next.lineComments @?= []
        map (.resolution) next.threads @?= [Resolved $ Just human]
        (next.headSha, next.pullState) @?= (Just $ fullSha "b", Just Closed)
        map (.name) next.checks @?= [CheckName "check"]
        next.mergeable @?= Just Conflicting
        (next.since, seen.since) @?= (Just $ utc 8 0, Just $ utc 8 0)
        let (_, unknown) = newsOf bots seen poll {activity = activityWith Closed MergeableUnknown []}
        unknown.mergeable @?= Just Mergeable
    , testCase "the behind mark: the head read when a behind item is reported, the saved mark kept otherwise" $ do
        let (_, reported) = newsOf bots seen poll
        reported.behindReportedHead @?= Just (fullSha "b")
        let (news, unreported) = newsOf bots seen poll {activity = activityWith Closed MergeableUnknown []}
        [() | NewsItem {event = PullBehind _} <- news.items] @?= []
        unreported.behindReportedHead @?= Just (fullSha "a")
    , testCase "the held items and a poll's fresh ones merge in time order, a held item first on a tie" $ do
        let held = [itemAt (utc 9 0) "held", itemAt (utc 9 5) "held later"]
            fresh = [itemAt (utc 8 50) "fresh earlier", itemAt (utc 9 0) "fresh"]
        map bodyOf (mergedItems held fresh) @?= ["fresh earlier", "held", "fresh", "held later"]
    ]
  where
    comment = conversationComment 1 humanName (utc 8 50) "Hi."
    root = threadComment 11 humanName (utc 7 40) "Rename this."
    resolved = thread "src/a.hs" (OnNewLine 12) (Resolved $ Just human) Current $ NE.singleton root
    green = checkRun "check" Required (CompletedWith ConclusionSuccess) Nothing
    activityWith state mergeable timeline =
        pullActivity 7 state (fullSha "b") mergeable [comment] [] [resolved] timeline [green]
    withCommit = activityWith Closed Conflicting [committed (fullSha "b") (utc 8 45)]
    -- Behind its base at the new head: the tie order's behind item; the
    -- pull request closed and conflicting only for the tie order.
    behind = (activityWith Closed Conflicting []) {mergeState = MergeBehind}
    poll = PollFacts {number = PullNumber 7, activity = behind, polledAt, windowStart = window}
    seen =
        emptyWatchState
            { since = Just $ utc 8 0
            , pullState = Just Open
            , threads = [SeenThread {url = root.url, resolution = Unresolved}]
            , headSha = Just $ fullSha "a"
            , mergeable = Just Mergeable
            , behindReportedHead = Just $ fullSha "a"
            }
    itemAt time body = NewsItem {at = time, event = CommentAdded CommentNews {by = human, body, url = comment.url}}
    bodyOf item = case item.event of
        CommentAdded facts -> facts.body
        other -> "not a comment: " <> kindWord other


-- | 'wakes': every constructor under both rules; 'allPassing'.
wakeTests :: [TestTree]
wakeTests =
    [ testGroup
        "under decisions, each constructor's answer"
        [testCase name $ wakes DecisionsOnly event @?= expected | (name, event, expected) <- table]
    , testGroup
        "under all, every one wakes"
        [testCase name $ wakes EveryEvent event @?= True | (name, event, _) <- table]
    , testCase "a review wakes on approved or changes requested alone, by enumeration of ReviewState" $
        map (wakes DecisionsOnly . Reviewed . reviewIn) [minBound .. maxBound]
            @?= [False, False, True, True, False]
    , testCase "the checks wake when every required check passes or skips (at least one), as checks status reads" $ do
        allPassing (summaryOf [(Pass, 2)] [] []) @?= True
        allPassing (summaryOf [(Pass, 1), (Skipping, 1)] [] []) @?= True
        allPassing (summaryOf [(Skipping, 1)] [] []) @?= True
        allPassing (summaryOf [(Pass, 1), (Pending, 1)] [] []) @?= False
        allPassing (summaryOf [(Pass, 1), (Fail, 1)] [CheckName "build"] []) @?= False
        allPassing (summaryOf [] [] []) @?= False
        wakes DecisionsOnly (ChecksChanged $ summaryOf [(Pass, 1), (Skipping, 1)] [] []) @?= True
    , testCase "the checks wake on a newly red check, not on a standing red beside another change" $ do
        wakes DecisionsOnly (ChecksChanged $ summaryOf [(Pass, 1), (Fail, 1)] [CheckName "build"] [CheckName "build"])
            @?= True
        wakes DecisionsOnly (ChecksChanged $ summaryOf [(Pass, 1), (Fail, 1)] [CheckName "build"] []) @?= False
        wakes DecisionsOnly (ChecksChanged $ summaryOf [(Pending, 1), (Fail, 1)] [CheckName "build"] []) @?= False
    ]
  where
    table =
        [ ("CommentAdded", CommentAdded commentFacts, False)
        , ("CommentEdited", CommentEdited commentFacts, False)
        , ("Reviewed approved", Reviewed $ reviewIn ReviewApproved, True)
        , ("Reviewed commented", Reviewed $ reviewIn ReviewCommented, False)
        , ("LineCommented", LineCommented LineNews {by = human, site, body = "x", url = root.url}, False)
        , ("ThreadChanged", ThreadChanged ThreadNews {site, resolution = Unresolved}, False)
        , ("HeadMoved", HeadMoved plainMove, False)
        , ("ChecksChanged all pass", ChecksChanged $ summaryOf [(Pass, 1)] [] [], True)
        , ("ChecksChanged pending", ChecksChanged $ summaryOf [(Pending, 1)] [] [], False)
        , ("ChecksChanged newly red", ChecksChanged $ summaryOf [(Fail, 1)] [buildName] [buildName], True)
        , ("MergeableChanged Conflicting", MergeableChanged Conflicting, True)
        , ("MergeableChanged Mergeable", MergeableChanged Mergeable, False)
        , ("MergeableChanged MergeableUnknown", MergeableChanged MergeableUnknown, False)
        , ("PullBehind", PullBehind $ branch "main", True)
        , ("PullClosed", PullClosed human, True)
        , ("PullMerged", PullMerged human, True)
        , ("PullReopened", PullReopened human, False)
        ]
    buildName = CheckName "build"
    commentFacts = CommentNews {by = human, body = "x", url = root.url}
    plainMove = HeadNews {from = fullSha "a", to = fullSha "b", push = PlainPush Nothing}
    root = threadComment 11 humanName (utc 8 40) "Rename this."
    unresolved = thread "src/a.hs" (OnNewLine 12) Unresolved Current $ NE.singleton root
    site = unresolved.site
    summaryOf counts redNames newlyRed = CheckSummary {byBucket = Map.fromList counts, red = redNames, newlyRed}


-- | 'nextWatchStep': the five clauses and their order, a failed read
-- carried as a unit (the step carries it whole); and 'untilNextPoll',
-- the wait before the next poll.
stepTests :: [TestTree]
stepTests =
    [ testCase "1: an item woke the wait: report, even at the bound and with nothing open (before both clauses)" $ do
        nextWatchStep (facts began True True) @?= ReportWoke
        nextWatchStep (facts (addUTCTime 180 began) True False) @?= ReportWoke
        nextWatchStep (facts (addUTCTime 180 began) True True) {failedRead = Just unreadOne} @?= ReportWoke
    , testCase "2: no watched pull request is open: report, even before the bound (before the bound clause)" $ do
        nextWatchStep (facts began False False) @?= ReportNothingOpen
        nextWatchStep (facts (addUTCTime 180 began) False False) @?= ReportNothingOpen
    , testCase "2, with a read failed: never taken for a close, so nothing read open beside it waits on" $ do
        nextWatchStep (facts began False False) {failedRead = Just unreadOne} @?= PollAfter 60
        nextWatchStep (facts (addUTCTime 180 began) False False) {failedRead = Just unreadOne}
            @?= ReportFailedRead unreadOne
    , testCase "3: the bound reached with a read failed: end with that failure, not the bound's report" $ do
        nextWatchStep (facts (addUTCTime 180 began) False True) {failedRead = Just unreadOne}
            @?= ReportFailedRead unreadOne
        nextWatchStep (facts (addUTCTime 181 began) False True) {failedRead = Just unreadOne}
            @?= ReportFailedRead unreadOne
    , testCase "4: the time waited reached the bound: report on the bound" $ do
        nextWatchStep (facts (addUTCTime 180 began) False True) @?= ReportBound
        nextWatchStep (facts (addUTCTime 181 began) False True) @?= ReportBound
    , testCase "5: else poll again after the interval, or after what is left to the bound when that is shorter" $ do
        nextWatchStep (facts began False True) @?= PollAfter 60
        nextWatchStep (facts (addUTCTime 120 began) False True) @?= PollAfter 60
        nextWatchStep (facts (addUTCTime 121 began) False True) @?= PollAfter 59
        nextWatchStep (facts began False True) {clock = (clockAt began) {bound = Seconds 30}} @?= PollAfter 30
        nextWatchStep (facts (addUTCTime 121 began) False True) {failedRead = Just unreadOne} @?= PollAfter 59
    , testCase "a first step after the wait began still waits: the remainder, never a report at once" $
        let late = addUTCTime 1 began
         in nextWatchStep (facts late False True) {clock = (clockAt late) {bound = Seconds 60}} @?= PollAfter 59
    , testCase "untilNextPoll: the interval, else the remainder to the bound, none at or past it" $ do
        untilNextPoll (clockAt began) @?= Just 60
        untilNextPoll (clockAt $ addUTCTime 121 began) @?= Just 59
        untilNextPoll (clockAt $ addUTCTime 180 began) @?= Nothing
        untilNextPoll (clockAt $ addUTCTime 181 began) @?= Nothing
    ]
  where
    began = utc 9 0
    facts :: UTCTime -> Bool -> Bool -> WaitFacts
    facts time woke anyOpen =
        WaitFacts {clock = clockAt time, woke, anyOpen, failedRead = Nothing}
    clockAt time = WaitClock {bound = Seconds 180, interval = Seconds 60, began, steppedAt = time}
    -- One pull request's read failed for a reason that may pass.
    unreadOne = ActivityUnreadData {number = PullNumber 9, failure = ServerError 502} NE.:| []


-- | A review by the human in the state, for the wake rule.
reviewIn :: ReviewState -> ReviewNews
reviewIn state = ReviewNews {by = human, state, body = "", url = held.url}
  where
    held = reviewNumbered 1 humanName (utc 9 0) state "" (fullSha "a")


-- | The empty state with the comments reported; built whole, since a
-- record update on @comments@ would be ambiguous (the name is a thread's
-- and an activity's too).
reportedComments :: [ReportedComment] -> WatchState
reportedComments comments =
    WatchState
        { since = Nothing
        , pullState = Nothing
        , comments
        , reviews = []
        , lineComments = []
        , threads = []
        , headSha = Nothing
        , checks = []
        , mergeable = Nothing
        , behindReportedHead = Nothing
        }


-- | The bot the tests name.
bots :: [Login]
bots = [login botName]


-- | The bot's login, as the builders take it.
botName :: Text
botName = "example-bot[bot]"


-- | The human's login, as the builders take it.
humanName :: Text
humanName = "example-user"


-- | The human's login.
human :: Login
human = login humanName


-- | The window's start the cases read with: 08:30.
window :: UTCTime
window = utc 8 30


-- | The poll's time the cases read at: 09:30.
polledAt :: UTCTime
polledAt = utc 9 30
