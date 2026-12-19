{- | The watch's pure decisions, under the watch's own module name so
the suite may import the Internal modules (the fence admits a test
named under @AgentSessionTools.Watch@): every clause of the news
functions by one case each, and one case per clause order, each built
so the facts satisfy the clause and the one after it, so a swap changes
the answer (a conversation comment's five clauses, a review's, a line
comment's and a thread's two, the head's with the push and the count,
the required checks', the mergeable value's, the pull request's state's
three); the whole poll's items in time order with their tie order and
the state it leaves; the wake rule by enumeration of 'NewsEvent' under
both rules; and the wait's next step by its clause order.
-}
module AgentSessionTools.Watch.DecisionsTest
    ( tests
    ) where

import Data.Text (Text)
import Data.Time (UTCTime, addUTCTime)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map

import AgentSessionTools.Build
    ( checkRun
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
    , Requirement (..)
    , Review (..)
    , ReviewThread (..)
    )
import AgentSessionTools.GitHub.Checks (Bucket (..), CheckConclusion (..), CheckName (..), CheckRunProgress (..))
import AgentSessionTools.GitHub.Pull (PullState (..))
import AgentSessionTools.GitHub.Types
    ( LineRef (..)
    , LineStanding (..)
    , Login
    , MergeableState (..)
    , PullNumber (..)
    , ReviewState (..)
    , Seconds (..)
    , ThreadResolution (..)
    , ghostLogin
    )
import AgentSessionTools.Watch.Internal.News
    ( PollFacts (..)
    , checkSummary
    , checksNews
    , commentNews
    , headNews
    , lineCommentNews
    , mergeNews
    , newsOf
    , pullStateNews
    , reviewNews
    , threadNews
    )
import AgentSessionTools.Watch.Internal.Wake (WatchNext (..), nextWatchStep, wakes)
import AgentSessionTools.Watch.State
    ( SavedCheck (..)
    , SeenComment (..)
    , SeenThread (..)
    , WatchState (..)
    , emptyWatchState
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
    , WakeRule (..)
    )


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Watch decisions"
        [ testGroup "a conversation comment" commentTests
        , testGroup "a review and a line comment" reviewTests
        , testGroup "a thread" threadTests
        , testGroup "the head" headTests
        , testGroup "the checks" checksTests
        , testGroup "the mergeable value" mergeTests
        , testGroup "the pull request's state" stateTests
        , testGroup "the poll" pollTests
        , testGroup "the wake rule" wakeTests
        , testGroup "the wait's step" stepTests
        ]


-- | 'commentNews': the five clauses, each with its mark, and their order.
commentTests :: [TestTree]
commentTests =
    [ testCase "1: saved, by a bot, updatedAt past the saved one: an edit at that time, the mark moved" $
        commentNews bots window (seen botOld $ utc 8 0) botEdited
            @?= (Just $ edited botEdited, SeenComment {url = botEdited.url, updatedAt = utc 9 5})
    , testCase "2: saved otherwise: a bot's comment with its updatedAt unmoved, and a human's edit, are nothing" $ do
        fst (commentNews bots window (seen botOld $ utc 9 5) botEdited) @?= Nothing
        fst (commentNews bots window (seen humanOld $ utc 8 0) humanEdited) @?= Nothing
        snd (commentNews bots window (seen humanOld $ utc 8 0) humanEdited)
            @?= SeenComment {url = humanEdited.url, updatedAt = utc 9 5}
    , testCase "3: not saved, created at or after the window: a new comment at its creation" $
        fst (commentNews bots window emptyWatchState humanNew) @?= Just (new humanNew)
    , testCase "4: not saved, created before the window, by a bot: an edit at its updatedAt" $
        fst (commentNews bots window emptyWatchState botLate) @?= Just (edited botLate)
    , testCase "5: not saved, created before the window, by a human: nothing, the mark made" $
        commentNews bots window emptyWatchState humanLate
            @?= (Nothing, SeenComment {url = humanLate.url, updatedAt = utc 9 5})
    , testCase "the order: 1 before 3 (a saved bot's comment inside the window is an edit, not new)" $
        fst (commentNews bots window (seen botNew $ utc 9 0) botNewEdited) @?= Just (edited botNewEdited)
    , testCase "the order: 2 before 3 (a saved human's comment inside the window is nothing, not new)" $
        fst (commentNews bots window (seen humanNew $ utc 9 10) humanNew) @?= Nothing
    , testCase "the order: 3 before 4 (a bot's comment created inside the window is new, not an edit)" $
        fst (commentNews bots window emptyWatchState botNew) @?= Just (new botNew)
    ]
  where
    seen held updatedAt = savedComments [SeenComment {url = held.url, updatedAt}]
    botOld = editedComment 1 bot (utc 7 0) (utc 8 0) "Summary."
    botEdited = editedComment 1 bot (utc 7 0) (utc 9 5) "Summary, updated."
    humanOld = editedComment 2 humanName (utc 7 10) (utc 8 0) "Remark."
    humanEdited = editedComment 2 humanName (utc 7 10) (utc 9 5) "Remark, fixed."
    humanNew = conversationComment 3 humanName (utc 9 10) "Hello."
    botLate = editedComment 4 bot (utc 7 20) (utc 9 5) "Checks."
    humanLate = editedComment 5 humanName (utc 7 30) (utc 9 5) "Old."
    botNew = conversationComment 6 bot (utc 9 0) "Posted."
    botNewEdited = editedComment 6 bot (utc 9 0) (utc 9 20) "Posted, updated."
    new held = News {seenAt = held.at, event = NewComment $ facts held}
    edited held = News {seenAt = held.updatedAt, event = CommentEdited $ facts held}
    facts held = CommentNews {by = held.by, body = held.body, url = held.url}


-- | 'reviewNews' and 'lineCommentNews': the two clauses of each.
reviewTests :: [TestTree]
reviewTests =
    [ testCase "a review not saved, submitted at or after the window: a review at its submission" $
        reviewNews window emptyWatchState approval
            @?= Just
                News
                    { seenAt = utc 9 15
                    , event =
                        Reviewed
                            ReviewNews
                                { by = approval.by
                                , state = ReviewApproved
                                , body = approval.body
                                , url = approval.url
                                }
                    }
    , testCase "a review saved, or one submitted before the window: nothing" $ do
        reviewNews window emptyWatchState {reviews = [approval.url]} approval @?= Nothing
        reviewNews window emptyWatchState older @?= Nothing
    , testCase "a thread's comment not saved, created at or after the window: a line comment at its thread's site" $
        lineCommentNews window emptyWatchState held reply
            @?= Just
                News
                    { seenAt = utc 9 20
                    , event =
                        LineCommented LineNews {by = reply.by, site = held.site, body = reply.body, url = reply.url}
                    }
    , testCase "a thread's comment saved, or one created before the window: nothing" $ do
        lineCommentNews window emptyWatchState {lineComments = [reply.url]} held reply @?= Nothing
        lineCommentNews window emptyWatchState held root @?= Nothing
    ]
  where
    approval = reviewNumbered 1 humanName (utc 9 15) ReviewApproved "Ship it." (fullSha "b")
    older = reviewNumbered 2 humanName (utc 8 0) ReviewCommented "Fine." (fullSha "a")
    root = threadComment 11 humanName (utc 8 0) "Rename this."
    reply = threadComment 12 humanName (utc 9 20) "Done."
    held = thread "src/a.hs" (OnNewLine 12) Unresolved Current $ root NE.:| [reply]


-- | 'threadNews': the two clauses.
threadTests :: [TestTree]
threadTests =
    [ testCase "1: saved unresolved, read resolved (and the other way): a change at the poll's time" $ do
        threadNews polledAt (saved Unresolved) (held $ Resolved $ Just human)
            @?= Just News {seenAt = polledAt, event = ThreadChanged ThreadNews {site, resolution = byHuman}}
        threadNews polledAt (saved $ Resolved $ Just human) (held Unresolved)
            @?= Just News {seenAt = polledAt, event = ThreadChanged ThreadNews {site, resolution = Unresolved}}
    , testCase "2: the resolver's login does not count, and a thread not saved is nothing" $ do
        threadNews polledAt (saved $ Resolved Nothing) (held $ Resolved $ Just human) @?= Nothing
        threadNews polledAt emptyWatchState (held Unresolved) @?= Nothing
    ]
  where
    root = threadComment 11 humanName (utc 8 40) "Rename this."
    held resolution = thread "src/a.hs" (OnNewLine 12) resolution Current $ NE.singleton root
    open = held Unresolved
    site = open.site
    byHuman = Resolved $ Just human
    saved resolution = emptyWatchState {threads = [SeenThread {url = root.url, resolution}]}


-- | 'headNews': the two clauses, the push and the count.
headTests :: [TestTree]
headTests =
    [ testCase "1: a head saved that differs: a plain push with the commits after it, at the new head's time" $ do
        headNews polledAt (savedHead a) (at b [committed a (utc 8 5), committed b (utc 8 20)])
            @?= Just (moved (utc 8 20) HeadNews {from = a, to = b, commits = Just 1, push = PlainPush})
        fmap
            ((.commits) . moveOf)
            (headNews polledAt (savedHead a) (at c threeCommits))
            @?= Just (Just 2)
    , testCase "the count is Nothing when the window lacks either head's item; the poll's time without the new one" $ do
        headNews polledAt (savedHead a) (at b [committed b (utc 8 20)])
            @?= Just (moved (utc 8 20) HeadNews {from = a, to = b, commits = Nothing, push = PlainPush})
        headNews polledAt (savedHead a) (at b [])
            @?= Just (moved polledAt HeadNews {from = a, to = b, commits = Nothing, push = PlainPush})
    , testCase "a force push ending at the head now names its pusher and counts nothing, even with both items held" $ do
        headNews
            polledAt
            (savedHead a)
            (at b [committed a (utc 8 5), committed b (utc 8 20), forcePushed humanName (utc 8 25) a b])
            @?= Just (moved (utc 8 20) HeadNews {from = a, to = b, commits = Nothing, push = ForcedBy human})
        fmap ((.push) . moveOf) (headNews polledAt (savedHead a) (at b [forcePushed humanName (utc 8 25) a c]))
            @?= Just PlainPush
    , testCase "2: the same head, or none saved: nothing" $ do
        headNews polledAt (savedHead b) (at b [committed b (utc 8 20)]) @?= Nothing
        headNews polledAt emptyWatchState (at b [committed b (utc 8 20)]) @?= Nothing
    ]
  where
    a = fullSha "a"
    b = fullSha "b"
    c = fullSha "c"
    threeCommits = [committed a (utc 8 5), committed b (utc 8 20), committed c (utc 8 30)]
    savedHead sha = emptyWatchState {headSha = Just sha}
    at sha timeline = pullActivity 7 Open sha Mergeable [] [] [] timeline []
    moved seenAt move = News {seenAt, event = HeadMoved move}
    moveOf item = case item.event of
        HeadMoved move -> move
        other -> error $ "not a head move: " <> show other


-- | 'checksNews' and 'checkSummary': the two clauses.
checksTests :: [TestTree]
checksTests =
    [ testCase "1: nothing saved and a required check now, or the facts changed: the summary at the poll's time" $ do
        checksNews polledAt emptyWatchState [green]
            @?= Just News {seenAt = polledAt, event = ChecksChanged $ summaryOf [(Pass, 1)] []}
        checksNews polledAt (savedChecks [green]) [red]
            @?= Just News {seenAt = polledAt, event = ChecksChanged $ summaryOf [(Fail, 1)] [CheckName "check"]}
    , testCase "2: the same names and facts, in any order, or an optional check alone: nothing" $ do
        checksNews polledAt (savedChecks [green]) [green] @?= Nothing
        checksNews polledAt (savedChecks [green, docs]) [docs, green] @?= Nothing
        checksNews polledAt emptyWatchState [optional] @?= Nothing
    , testCase "the summary: a bucket per required check with its count, the red names in the rollup's order" $ do
        checkSummary (savedOf [green, red, docs])
            @?= CheckSummary {byBucket = Map.fromList [(Pass, 2), (Fail, 1)], red = [CheckName "check"]}
        checkSummary [] @?= CheckSummary {byBucket = Map.empty, red = []}
    ]
  where
    green = checkRun "check" Required (CompletedWith ConclusionSuccess) (Just $ jobRef 100000000204 10000000200 1)
    red = checkRun "check" Required (CompletedWith ConclusionFailure) (Just $ jobRef 100000000204 10000000200 2)
    docs = checkRun "docs" Required (CompletedWith ConclusionSuccess) Nothing
    optional = checkRun "lint" Optional (CompletedWith ConclusionFailure) Nothing
    savedChecks checks = emptyWatchState {checks = savedOf checks}
    savedOf checks = [SavedCheck {name = check.name, facts = check.facts} | check <- checks]
    summaryOf counts red' = CheckSummary {byBucket = Map.fromList counts, red = red'}


-- | 'mergeNews': the two clauses.
mergeTests :: [TestTree]
mergeTests =
    [ testCase "1: a known value with none saved, or differing from the saved one: the value at the poll's time" $ do
        mergeNews polledAt emptyWatchState Mergeable @?= Just News {seenAt = polledAt, event = MergeChanged Mergeable}
        mergeNews polledAt (savedMergeable Mergeable) Conflicting
            @?= Just News {seenAt = polledAt, event = MergeChanged Conflicting}
    , testCase "2: the saved value again, or UNKNOWN whatever is saved: nothing" $ do
        mergeNews polledAt (savedMergeable Mergeable) Mergeable @?= Nothing
        mergeNews polledAt emptyWatchState MergeableUnknown @?= Nothing
        mergeNews polledAt (savedMergeable Conflicting) MergeableUnknown @?= Nothing
    ]
  where
    savedMergeable value = emptyWatchState {mergeable = Just value}


-- | 'pullStateNews': the three clauses.
stateTests :: [TestTree]
stateTests =
    [ testCase "1: open saved, closed read: closed by the newest closing's login at its time; merged, reopened" $ do
        pullStateNews polledAt (savedState Open) (inState Closed [closing humanName (utc 9 5)])
            @?= Just News {seenAt = utc 9 5, event = PullClosed human}
        pullStateNews polledAt (savedState Open) (inState Merged [merging humanName (utc 9 10)])
            @?= Just News {seenAt = utc 9 10, event = PullMerged human}
        pullStateNews polledAt (savedState Closed) (inState Open [reopening humanName (utc 9 12)])
            @?= Just News {seenAt = utc 9 12, event = PullReopened human}
        pullStateNews polledAt (savedState Open) (inState Closed [closing bot (utc 9 1), closing humanName (utc 9 5)])
            @?= Just News {seenAt = utc 9 5, event = PullClosed human}
    , testCase "1: the window holds no such item: the ghost login at the poll's time (the coverage gap's path)" $
        pullStateNews polledAt (savedState Open) (inState Closed [])
            @?= Just News {seenAt = polledAt, event = PullClosed ghostLogin}
    , testCase "2: nothing saved: nothing, whatever the state and the timeline" $
        pullStateNews polledAt emptyWatchState (inState Merged [merging humanName (utc 9 10)]) @?= Nothing
    , testCase "3: the same state: nothing, even with a closing item in the window" $
        pullStateNews polledAt (savedState Closed) (inState Closed [closing humanName (utc 9 5)]) @?= Nothing
    ]
  where
    savedState state = emptyWatchState {pullState = Just state}
    inState state timeline = pullActivity 7 state (fullSha "b") Mergeable [] [] [] timeline []


-- | 'newsOf': the items in time order with their tie order, and the
-- state the poll leaves.
pollTests :: [TestTree]
pollTests =
    [ testCase "items at one time keep the kinds' order: thread, head, checks, mergeable, closed; earlier first" $ do
        let (news, _) = newsOf bots poll saved
        map (\item -> (item.seenAt, kindWord item.event)) news.items
            @?= [ (utc 8 50, "comment")
                , (polledAt, "thread")
                , (polledAt, "head")
                , (polledAt, "checks")
                , (polledAt, "mergeable")
                , (polledAt, "closed")
                ]
        (news.number, news.title) @?= (PullNumber 7, "Pull request 7")
    , testCase "the state left: the marks replaced or added, the head and facts saved, UNKNOWN keeps the saved" $ do
        let (_, next) = newsOf bots poll saved
        map (\held -> (held.url, held.updatedAt)) next.comments @?= [(comment.url, utc 8 50)]
        next.reviews @?= []
        next.lineComments @?= [root.url]
        map (.resolution) next.threads @?= [Resolved $ Just human]
        (next.headSha, next.pullState) @?= (Just $ fullSha "b", Just Closed)
        map (.name) next.checks @?= [CheckName "check"]
        next.mergeable @?= Just Conflicting
        (next.since, saved.since) @?= (Just $ utc 8 0, Just $ utc 8 0)
        let (_, unknown) = newsOf bots poll {activity = activityWith MergeableUnknown} saved
        unknown.mergeable @?= Just Mergeable
    ]
  where
    comment = conversationComment 1 humanName (utc 8 50) "Hi."
    root = threadComment 11 humanName (utc 7 40) "Rename this."
    resolved = thread "src/a.hs" (OnNewLine 12) (Resolved $ Just human) Current $ NE.singleton root
    green = checkRun "check" Required (CompletedWith ConclusionSuccess) Nothing
    activityWith mergeable = pullActivity 7 Closed (fullSha "b") mergeable [comment] [] [resolved] [] [green]
    poll = PollFacts {number = PullNumber 7, activity = activityWith Conflicting, polledAt, window}
    saved =
        emptyWatchState
            { since = Just $ utc 8 0
            , pullState = Just Open
            , threads = [SeenThread {url = root.url, resolution = Unresolved}]
            , headSha = Just $ fullSha "a"
            , mergeable = Just Mergeable
            }


-- | 'wakes': every constructor under both rules.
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
    , testCase "the checks wake when every required check passes (at least one) or any is red, by the summary" $ do
        wakes DecisionsOnly (ChecksChanged $ summaryOf [(Pass, 2)] []) @?= True
        wakes DecisionsOnly (ChecksChanged $ summaryOf [(Pass, 1), (Pending, 1)] []) @?= False
        wakes DecisionsOnly (ChecksChanged $ summaryOf [(Pass, 1), (Fail, 1)] [CheckName "build"]) @?= True
        wakes DecisionsOnly (ChecksChanged $ summaryOf [(Pass, 1), (Skipping, 1)] []) @?= False
        wakes DecisionsOnly (ChecksChanged $ summaryOf [] []) @?= False
    ]
  where
    table =
        [ ("NewComment", NewComment commentFacts, False)
        , ("CommentEdited", CommentEdited commentFacts, False)
        , ("Reviewed approved", Reviewed $ reviewIn ReviewApproved, True)
        , ("Reviewed commented", Reviewed $ reviewIn ReviewCommented, False)
        , ("LineCommented", LineCommented LineNews {by = human, site, body = "x", url = root.url}, False)
        , ("ThreadChanged", ThreadChanged ThreadNews {site, resolution = Unresolved}, False)
        , ("HeadMoved", HeadMoved plainMove, False)
        , ("ChecksChanged all pass", ChecksChanged $ summaryOf [(Pass, 1)] [], True)
        , ("ChecksChanged pending", ChecksChanged $ summaryOf [(Pending, 1)] [], False)
        , ("MergeChanged Conflicting", MergeChanged Conflicting, True)
        , ("MergeChanged Mergeable", MergeChanged Mergeable, False)
        , ("MergeChanged MergeableUnknown", MergeChanged MergeableUnknown, False)
        , ("PullClosed", PullClosed human, True)
        , ("PullMerged", PullMerged human, True)
        , ("PullReopened", PullReopened human, False)
        ]
    commentFacts = CommentNews {by = human, body = "x", url = root.url}
    plainMove = HeadNews {from = fullSha "a", to = fullSha "b", commits = Nothing, push = PlainPush}
    root = threadComment 11 humanName (utc 8 40) "Rename this."
    open = thread "src/a.hs" (OnNewLine 12) Unresolved Current $ NE.singleton root
    site = open.site
    summaryOf counts red = CheckSummary {byBucket = Map.fromList counts, red}


-- | 'nextWatchStep': the three clauses and their order.
stepTests :: [TestTree]
stepTests =
    [ testCase "1: an item woke the wait: report, even at the bound (before the bound clause)" $ do
        nextWatchStep bound poll began began True @?= ReportWoke
        nextWatchStep bound poll began (addUTCTime 180 began) True @?= ReportWoke
    , testCase "2: the time waited plus one interval would pass the bound: report on the bound" $ do
        nextWatchStep bound poll began (addUTCTime 180 began) False @?= ReportBound
        nextWatchStep bound poll began (addUTCTime 121 began) False @?= ReportBound
    , testCase "3: else poll again after the interval; one interval ending at the bound is still polled" $ do
        nextWatchStep bound poll began began False @?= PollWatchAfter 60
        nextWatchStep bound poll began (addUTCTime 120 began) False @?= PollWatchAfter 60
    ]
  where
    bound = Seconds 180
    poll = Seconds 60
    began = utc 9 0


-- | The kind of an item as a word, for a compact listing.
kindWord :: NewsEvent -> String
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


-- | A review by the human in the state, for the wake rule.
reviewIn :: ReviewState -> ReviewNews
reviewIn state = ReviewNews {by = human, state, body = "", url = held.url}
  where
    held = reviewNumbered 1 humanName (utc 9 0) state "" (fullSha "a")


-- | The empty state with the comments reported: built whole, since the
-- field's name is a review thread's too.
savedComments :: [SeenComment] -> WatchState
savedComments comments =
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
        }


-- | The bot the tests name.
bots :: [Login]
bots = [login bot]


-- | The bot's login, as the builders take it.
bot :: Text
bot = "example-bot[bot]"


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
