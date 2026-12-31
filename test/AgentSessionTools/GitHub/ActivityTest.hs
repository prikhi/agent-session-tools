{- | The activity query and its decoders over the captured replies
(@test/fixtures/github/activity-*.json@), each refusal beside an edited
node that passes; the vendor enums through their spellings; the window
cut; and, through the fixture server, the paging of one connection on
its cursor with the first page's count checked, the comments read short
at the window, and the GraphQL error classification. A decoder takes the
answer's @data@, as the request path hands it over. The captures held
none of @mergeStateStatus@, @headRefName@ and @isCrossRepository@: each
pull request object carries the three with neutral values
(@mergeStateStatus@ @BLOCKED@ in the full reply, @CLEAN@ in the others,
beside their @MERGEABLE@), their shape the run's introspection of
@PullRequest@'s fields (a non-null @MergeStateStatus@, a string of the
vendor's enum, as a live read of the field showed; a non-null @String@;
a non-null @Boolean@; the query's haddock). Every thread node of the
captures carries @resolvedBy@ (a @{login}@ object, or @null@), which
the thread decoder, 'decodeReviewThread', reads with @isResolved@ into
the thread's @ThreadResolution@, resolved by that login or by none, or
unresolved (GitHub's GraphQL reference, the object
@PullRequestReviewThread@ on @docs.github.com/en/graphql/reference/pulls@:
@resolvedBy (User)@, nullable, "The user who resolved this thread.").
-}
module AgentSessionTools.GitHub.ActivityTest
    ( tests
    ) where

import Control.Monad ((>=>))
import Data.Aeson (Key, Object, Value (..), eitherDecode, object, toJSON, (.=))
import Data.Aeson.Types (Parser, parseEither)
import Data.Foldable (toList)
import Data.List (isInfixOf, sort)
import Data.Text (Text)
import Data.Time (UTCTime (..), fromGregorian)
import Effectful (Eff, IOE, runEff)
import Network.HTTP.Types (status200)
import Network.Wai (Response)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

import Data.Aeson qualified as Aeson
import Data.Aeson.Key qualified as Key
import Data.Aeson.KeyMap qualified as KeyMap
import Data.ByteString.Lazy qualified as LBS
import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertLeft, assertRight)
import AgentSessionTools.Build (branch, login, repository, utc)
import AgentSessionTools.Clock (Clock)
import AgentSessionTools.Fake (runClockFake, runLogCollect)
import AgentSessionTools.Fixture
    ( Handler
    , Recorded (..)
    , fixtureFile
    , fixtureStart
    , jsonReply
    , testClient
    , withFixture
    )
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
import AgentSessionTools.GitHub.Checks
    ( CheckConclusion (..)
    , CheckFacts (..)
    , CheckName (..)
    , CheckRunFacts (..)
    , CheckRunProgress (..)
    , CheckStatus (..)
    , CommitStatus (..)
    , JobId (..)
    , JobRef (..)
    , RunAttempt (..)
    , RunId (..)
    , checkConclusionName
    , checkStatusName
    , commitStatusName
    , parseCheckConclusion
    , parseCheckStatus
    , parseCommitStatus
    )
import AgentSessionTools.GitHub.Client (Client)
import AgentSessionTools.GitHub.Effect.Activity (getActivity, getActivityRequests, runActivityGitHub)
import AgentSessionTools.GitHub.Effect.Pulls qualified as Pulls
import AgentSessionTools.GitHub.Failure
    ( ApiFailure (..)
    , Challenge (..)
    , ChallengeReply (..)
    , EntryCounts (..)
    , PagingProblem (..)
    )
import AgentSessionTools.GitHub.Internal.Activity.Query
    ( ActivityConnection (..)
    , ActivityPage (..)
    , ActivityRead (..)
    , PageAfterData (..)
    , activityQuery
    , activityVariables
    )
import AgentSessionTools.GitHub.Internal.Http.Paging (Connection (..), WindowCut (..))
import AgentSessionTools.GitHub.Internal.Wire.Activity
    ( ActivityReply (..)
    , PullFacts (..)
    , cutAtWindow
    , decodeActivityReply
    , decodeCheck
    , decodeComment
    , decodeReview
    , decodeReviewThread
    , decodeTimelineItem
    , decodeTimelinePage
    , progressOf
    )
import AgentSessionTools.GitHub.Pull (PullState (..))
import AgentSessionTools.GitHub.Types
    ( CommentSite (..)
    , LineRef (..)
    , LineStanding (..)
    , MergeStateStatus (..)
    , MergeableState (..)
    , Path (..)
    , PullNumber (..)
    , Readiness (..)
    , ReviewState (..)
    , Sha
    , ThreadResolution (..)
    , Url (..)
    , ghostLogin
    , mergeStateStatusName
    , mergeableStateName
    , parseMergeStateStatus
    , parseMergeableState
    , parseReviewState
    , parseSha
    , reviewStateName
    )
import AgentSessionTools.Log (Log)


-- | The groups.
tests :: TestTree
tests =
    testGroup
        "Activity"
        [ query
        , decoders
        , refusals
        , enums
        , window
        , paging
        , errors
        ]


query :: TestTree
query =
    testGroup
        "the query"
        [ testCase
            ( "the facts with the merge state, the head branch and whether it is a fork's; each connection on its"
                <> " own cursor behind its flag; the comments newest first; since nullable"
            )
            $ mapM_
                (`assertContains` activityQuery)
                [ "$number: Int!, $since: DateTime, $commentsAfter: String"
                , "title state isDraft headRefName headRefOid isCrossRepository baseRefName mergeable"
                    <> " mergeStateStatus url"
                , "comments(first: 100, after: $commentsAfter, orderBy: {field: UPDATED_AT, direction: DESC})"
                , "@include(if: $readComments)"
                , "states: [COMMENTED, APPROVED, CHANGES_REQUESTED, DISMISSED]"
                , "reviewThreads(first: 100, after: $threadsAfter) @include(if: $readThreads)"
                , "timelineItems(first: 100, after: $timelineAfter, since: $since, itemTypes: [PULL_REQUEST_COMMIT"
                , "filteredCount pageInfo { hasNextPage endCursor }"
                , "commits(last: 1) @include(if: $readChecks)"
                , "contexts(first: 100, after: $checksAfter)"
                , "isRequired(pullRequestNumber: $number) checkSuite { workflowRun { databaseId runAttempt } }"
                , "context state targetUrl isRequired(pullRequestNumber: $number)"
                ]
        , testCase "every actor site asks __typename beside login: the three author sites, the four actor sites" $ do
            T.count "author { __typename login }" activityQuery @?= 3
            T.count "actor { __typename login }" activityQuery @?= 4
        , testCase "the variables: the first page reads every connection; a later page reads one from its cursor" $ do
            let facts =
                    [ "owner" .= ("example-org" :: Text)
                    , "name" .= ("example-repo" :: Text)
                    , "number" .= (7 :: Int)
                    , "since" .= fixtureStart
                    ]
                cursors = ["commentsAfter", "reviewsAfter", "threadsAfter", "timelineAfter", "checksAfter"]
                flags = ["readComments", "readReviews", "readThreads", "readTimeline", "readChecks"]
            activityVariables repository (PullNumber 7) (WholeActivity fixtureStart) FirstPage
                @?= KeyMap.fromList (facts <> [(key, Null) | key <- cursors] <> [(key, Bool True) | key <- flags])
            activityVariables
                repository
                (PullNumber 7)
                (WholeActivity fixtureStart)
                (PageAfter PageAfterData {connection = TimelineConnection, cursor = "c1"})
                @?= KeyMap.fromList
                    ( facts
                        <> [(key, if key == "timelineAfter" then String "c1" else Null) | key <- cursors]
                        <> [(key, Bool $ key == "readTimeline") | key <- flags]
                    )
        , testCase
            ( "the conversation's variables: since null; comments, reviews and threads read, the other"
                <> " two not"
            )
            $ do
                let facts =
                        [ "owner" .= ("example-org" :: Text)
                        , "name" .= ("example-repo" :: Text)
                        , "number" .= (7 :: Int)
                        , ("since", Null)
                        ]
                    cursors = ["commentsAfter", "reviewsAfter", "threadsAfter", "timelineAfter", "checksAfter"]
                    conversationFlags = ["readComments", "readReviews", "readThreads"]
                    flagValues =
                        [ (key, Bool $ key `elem` conversationFlags)
                        | key <- conversationFlags <> ["readTimeline", "readChecks"]
                        ]
                activityVariables repository (PullNumber 7) ConversationOnly FirstPage
                    @?= KeyMap.fromList (facts <> [(key, Null) | key <- cursors] <> flagValues)
                activityVariables
                    repository
                    (PullNumber 7)
                    ConversationOnly
                    (PageAfter PageAfterData {connection = CommentsConnection, cursor = "c1"})
                    @?= KeyMap.fromList
                        ( facts
                            <> [(key, if key == "commentsAfter" then String "c1" else Null) | key <- cursors]
                            <> [(key, Bool $ key == "readComments") | (key, _) <- flagValues]
                        )
        ]


decoders :: TestTree
decoders =
    testGroup
        "the captured replies"
        [ testCase "the pull request's facts: title, open, ready, head, base, mergeable, merge state, url" $ do
            reply <- fullReply
            reply.pull
                @?= PullFacts
                    { title = "A title."
                    , state = Open
                    , readiness = Ready
                    , headSha = sha "10e4cdf1a8545b17192cbf8363c43700e5db2564"
                    , base = branch "master"
                    , mergeable = Mergeable
                    , mergeState = MergeBlocked
                    , url = Url pullUrl
                    }
        , testCase "the comments: six, newest first by update time, on one page; the first one whole" $ do
            reply <- fullReply
            let page = reply.comments
            (page.totalCount, page.hasNextPage, length page.nodes) @?= (6, False, 6)
            descending (map (.updatedAt) page.nodes) @?= True
            take 1 page.nodes
                @?= [ Comment
                        { by = login "example-bot[bot]"
                        , at = moment 2026 12 8 18 19 40
                        , updatedAt = moment 2026 12 16 22 47 36
                        , body = "A comment."
                        , url = Url $ pullUrl <> "#issuecomment-1000000001"
                        }
                    ]
        , testCase "the reviews: nineteen submitted, oldest first; the first whole; one dismissed; none pending" $ do
            reply <- fullReply
            let reviews = reply.reviews.nodes
            (reply.reviews.totalCount, length reviews) @?= (19, 19)
            ascending (map (.at) reviews) @?= True
            take 1 reviews
                @?= [ Review
                        { by = login "example-reviewer"
                        , at = moment 2026 11 12 23 16 20
                        , state = ReviewCommented
                        , body = "A review."
                        , commit = sha "b15668eb9b4be840cc838d9e3e772dcb09d9fe3f"
                        , url = Url $ pullUrl <> "#pullrequestreview-1000000007"
                        }
                    ]
            [r.at | r <- reviews, r.state == ReviewDismissed] @?= [moment 2026 11 13 0 15 0]
            [r.at | r <- reviews, r.state == ReviewPending] @?= []
        , testCase "six threads; the first resolved, outdated at its original line; the last current" $ do
            reply <- fullReply
            (reply.reviewThreads.totalCount, length reply.reviewThreads.nodes) @?= (6, 6)
            first <- firstOf reply.reviewThreads.nodes
            first.site @?= CommentSite {path = Path "src/Example/File1.hs", line = OnNewLine 45}
            (first.resolution, first.standing) @?= (Resolved $ Just $ login "example-bot[bot]", Outdated)
            NE.head first.comments
                @?= Comment
                    { by = login "example-reviewer"
                    , at = moment 2026 11 12 23 16 20
                    , updatedAt = moment 2026 11 12 23 16 20
                    , body = "A comment."
                    , url = Url $ pullUrl <> "#discussion_r1000000026"
                    }
            map (.at) (NE.tail first.comments) @?= [moment 2026 12 8 18 13 27]
            final <- lastOf reply.reviewThreads.nodes
            final.site @?= CommentSite {path = Path "src/Example/File1.hs", line = OnNewLine 67}
            (final.resolution, final.standing) @?= (Unresolved, Current)
            length final.comments @?= 3
        , testCase "the timeline: nineteen force pushes and twenty-four commits, oldest first; the ends whole" $ do
            reply <- fullReply
            let items = reply.timeline.nodes
            (reply.timeline.totalCount, reply.timeline.hasNextPage, length items) @?= (43, False, 43)
            ascending (map (.at) items) @?= True
            length [() | TimelineItem {event = ForcePushed _} <- items] @?= 19
            length [() | TimelineItem {event = Committed _} <- items] @?= 24
            first <- firstOf items
            first
                @?= TimelineItem
                    { at = moment 2026 11 12 16 14 49
                    , event =
                        ForcePushed
                            ForcePush
                                { by = login "example-user"
                                , from = sha "d28a6ec0c2276e0c73a6a188300c343bc1b73943"
                                , to = sha "56354ba3692747b96ff65cb77974570789967753"
                                }
                    }
            final <- lastOf items
            final @?= TimelineItem {at = moment 2026 12 16 22 10 46, event = Committed reply.pull.headSha}
        , testCase "the checks: eighty runs and two statuses; a run in progress with its job; the required ones" $ do
            reply <- fullReply
            let checks = reply.checks.nodes
                actions = repoUrl <> "/actions/runs/"
            (reply.checks.totalCount, reply.checks.hasNextPage, length checks) @?= (82, False, 82)
            let inProgress = CheckRunFacts (NotCompleted CheckInProgress) $ Just $ job 100000000044 10000000045
                skipped = CheckRunFacts (CompletedWith ConclusionSkipped) $ Just $ job 100000000046 10000000047
            take 2 checks
                @?= [ Check
                        { name = CheckName "build"
                        , facts = FromCheckRun inProgress
                        , requirement = Optional
                        , url = Just $ Url $ actions <> "10000000045/job/100000000044"
                        }
                    , Check
                        { name = CheckName "test (ubuntu)"
                        , facts = FromCheckRun skipped
                        , requirement = Optional
                        , url = Just $ Url $ actions <> "10000000047/job/100000000046"
                        }
                    ]
            length [() | c <- checks, c.requirement == Required] @?= 15
            let status name = Check (CheckName name) (FromStatusContext StatusSuccess) Required
            [c | c <- checks, FromStatusContext _ <- [c.facts]]
                @?= [status "check-73" $ Just $ Url $ actions <> "10000000057", status "check-74" Nothing]
            let progress = [run.progress | c <- checks, FromCheckRun run <- [c.facts]]
            length (filter (== CompletedWith ConclusionSkipped) progress) @?= 30
            length (filter (== CompletedWith ConclusionSuccess) progress) @?= 47
            length (filter (== NotCompleted CheckInProgress) progress) @?= 2
            length (filter (== NotCompleted CheckQueued) progress) @?= 1
        , testCase "the empty reply: no comment, review, thread, timeline item or check, the rollup null" $ do
            reply <- decodeFixture "activity-empty.json" decodeActivityReply
            reply.pull.headSha @?= sha "4717dfbd8086e62289b0009e7bfef97b0649b717"
            (reply.pull.base, reply.pull.mergeable) @?= (branch "main", Mergeable)
            reply.pull.url @?= Url (repoUrl <> "/pull/71")
            (reply.comments.nodes, reply.comments.totalCount, reply.comments.hasNextPage) @?= ([], 0, False)
            (reply.reviews.nodes, reply.reviewThreads.nodes, reply.timeline.nodes) @?= ([], [], [])
            reply.checks @?= Connection {nodes = [], hasNextPage = False, endCursor = Nothing, totalCount = 0}
        , testCase "a later page of the timeline decodes the one connection; its count: the items past the cursor" $ do
            page <- decodeFixture "activity-paged-2.json" decodeTimelinePage
            (length page.nodes, page.hasNextPage, page.endCursor, page.totalCount) @?= (42, False, Just "CURSOR_11", 42)
        ]


refusals :: TestTree
refusals =
    testGroup
        "refusals, each beside a node that passes"
        [ testCase "a check run completed with no conclusion, or not completed with one, is refused; unknowns too" $ do
            run <- fullData >>= checkNode 1
            assertRight (parseEither decodeCheck run) >>= (@?= CheckName "test (ubuntu)") . (.name)
            let set k v = edit (KeyMap.insert k v) run
            failsNaming "conclusion: none, yet the status is COMPLETED" decodeCheck $ set "conclusion" Null
            failsNaming "conclusion: set, yet the status is QUEUED" decodeCheck $ set "status" "QUEUED"
            failsNaming "status: unknown value \"DONE\"" decodeCheck $ set "status" "DONE"
            failsNaming "conclusion: unknown value \"FINE\"" decodeCheck $ set "conclusion" "FINE"
            failsNaming "__typename: unknown value \"Deployment\"" decodeCheck $ set "__typename" "Deployment"
            status <- fullData >>= checkNode 80
            failsNaming "state: unknown value \"GREEN\"" decodeCheck $ edit (KeyMap.insert "state" "GREEN") status
        , testCase "a check run with no workflow run behind it has no job; one whose run has no database id fails" $ do
            run <- fullData >>= checkNode 0
            let withRun workflowRun = edit (KeyMap.insert "checkSuite" $ object ["workflowRun" .= workflowRun]) run
            noRun <- assertRight $ parseEither decodeCheck $ withRun Null
            noRun.facts @?= FromCheckRun (CheckRunFacts (NotCompleted CheckInProgress) Nothing)
            failsNaming "databaseId" decodeCheck $ withRun $ object ["databaseId" .= Null, "runAttempt" .= (1 :: Int)]
        , testCase "a thread's resolution is its flag and resolver; no comment, or comments past its page, refused" $ do
            thread <- fullData >>= threadNode 0
            assertRight (parseEither decodeReviewThread thread)
                >>= (@?= Resolved (Just $ login "example-bot[bot]")) . (.resolution)
            unresolved <- assertRight $ parseEither decodeReviewThread $ edit (KeyMap.insert "isResolved" $ Bool False) thread
            unresolved.resolution @?= Unresolved
            let emptied = KeyMap.insert "nodes" (toJSON ([] :: [Value])) . KeyMap.insert "totalCount" (Number 0)
            failsNaming "comments: none" decodeReviewThread $ editIn ["comments"] emptied thread
            failsNaming "comments: GitHub stated 5, the page holds 2" decodeReviewThread $
                editIn ["comments"] (KeyMap.insert "totalCount" $ Number 5) thread
        , testCase "sites: a file-level thread is OnFile; the left side OnOldLine; no line named OnUnknownLine" $ do
            thread <- fullData >>= threadNode 5
            let siteOf change = (.site.line) <$> assertRight (parseEither decodeReviewThread $ edit change thread)
            siteOf id >>= (@?= OnNewLine 67)
            siteOf (KeyMap.insert "subjectType" "FILE") >>= (@?= OnFile)
            siteOf (KeyMap.insert "diffSide" "LEFT") >>= (@?= OnOldLine 67)
            siteOf (KeyMap.insert "line" Null) >>= (@?= OnNewLine 67)
            siteOf (KeyMap.insert "line" Null . KeyMap.insert "originalLine" Null) >>= (@?= OnUnknownLine)
            failsNaming "diffSide: unknown value \"MIDDLE\"" decodeReviewThread $
                edit (KeyMap.insert "diffSide" "MIDDLE") thread
            failsNaming "subjectType: unknown value \"HUNK\"" decodeReviewThread $
                edit (KeyMap.insert "subjectType" "HUNK") thread
        , testCase "a deleted account's null author reads as the ghost login; an empty login is refused" $ do
            comment <- fullData >>= at (pullPath <> ["comments"]) >>= nodeAt 0
            ghost <- assertRight $ parseEither decodeComment $ edit (KeyMap.insert "author" Null) comment
            ghost.by @?= ghostLogin
            ghostLogin @?= login "ghost"
            let nobody = object ["login" .= ("" :: Text)]
            failsNaming "login: not a login" decodeComment $ edit (KeyMap.insert "author" nobody) comment
        , testCase "a Bot actor's bare login gains the [bot] suffix the web and REST spell; a User's stays as sent" $ do
            comment <- fullData >>= at (pullPath <> ["comments"]) >>= nodeAt 0
            let actor typename name = object ["__typename" .= (typename :: Text), "login" .= (name :: Text)]
                byActor who = (.by) <$> assertRight (parseEither decodeComment $ withAuthor who)
                withAuthor who = edit (KeyMap.insert "author" who) comment
            byActor (actor "Bot" "example-bot") >>= (@?= login "example-bot[bot]")
            byActor (actor "Bot" "example-bot[bot]") >>= (@?= login "example-bot[bot]")
            byActor (actor "User" "example-user") >>= (@?= login "example-user")
            byActor (object ["login" .= ("example-bot" :: Text)]) >>= (@?= login "example-bot")
        , testCase "a timeline item of an unknown type, or a force push whose before commit is gone, fails by name" $ do
            push <- fullData >>= at (pullPath <> ["timelineItems"]) >>= nodeAt 0
            let as typename = edit (KeyMap.insert "__typename" typename)
            failsNaming "__typename: unknown value \"LabeledEvent\"" decodeTimelineItem $ as "LabeledEvent" push
            failsNaming "beforeCommit" decodeTimelineItem $ edit (KeyMap.insert "beforeCommit" Null) push
            closed <- assertRight $ parseEither decodeTimelineItem $ as "ClosedEvent" push
            closed.event @?= ClosedBy (login "example-user")
            merged <- assertRight $ parseEither decodeTimelineItem $ as "MergedEvent" push
            merged.event @?= MergedBy (login "example-user")
            let byNobody = as "ReopenedEvent" $ edit (KeyMap.insert "actor" Null) push
            reopened <- assertRight $ parseEither decodeTimelineItem byNobody
            reopened.event @?= ReopenedBy ghostLogin
        , testCase "a review with no submission time, or no commit, or an unknown state fails by name" $ do
            review <- fullData >>= at (pullPath <> ["reviews"]) >>= nodeAt 0
            failsNaming "submittedAt" decodeReview $ edit (KeyMap.insert "submittedAt" Null) review
            failsNaming "commit" decodeReview $ edit (KeyMap.insert "commit" Null) review
            failsNaming "state: unknown value \"LIKED\"" decodeReview $ edit (KeyMap.insert "state" "LIKED") review
        , testCase "the pull request's state and mergeable value from the vendor's spellings; another one fails" $ do
            full <- fullData
            let withState s = editPull [] (KeyMap.insert "state" s) full
                stateOf s = (.pull.state) <$> assertRight (parseEither decodeActivityReply $ withState s)
            stateOf "CLOSED" >>= (@?= Closed)
            stateOf "MERGED" >>= (@?= Merged)
            failsNaming "state: unknown value \"HALF\"" decodeActivityReply $ withState "HALF"
            failsNaming "mergeable: unknown value \"MAYBE\"" decodeActivityReply $
                editPull [] (KeyMap.insert "mergeable" "MAYBE") full
        , testCase "the merge state from the vendor's spelling, BEHIND among them; another one, or none, fails" $ do
            full <- fullData
            let withMergeState s = editPull [] (KeyMap.insert "mergeStateStatus" s) full
                mergeStateOf s = (.pull.mergeState) <$> assertRight (parseEither decodeActivityReply $ withMergeState s)
            mergeStateOf "BEHIND" >>= (@?= MergeBehind)
            mergeStateOf "DIRTY" >>= (@?= MergeDirty)
            failsNaming "mergeStateStatus: unknown value \"AHEAD\"" decodeActivityReply $ withMergeState "AHEAD"
            failsNaming "mergeStateStatus" decodeActivityReply $ editPull [] (KeyMap.delete "mergeStateStatus") full
            failsNaming "mergeStateStatus" decodeActivityReply $ withMergeState Null
        , testCase "a reply with two head commits is refused; a null pull request fails naming it" $ do
            full <- fullData
            one <- at (pullPath <> ["commits"]) full >>= nodeAt 0
            failsNaming "commits: expected the one head commit, got 2" decodeActivityReply $
                editPull ["commits"] (KeyMap.insert "nodes" $ toJSON [one, one]) full
            failsNaming "pullRequest" decodeActivityReply $ object ["repository" .= object ["pullRequest" .= Null]]
        ]


enums :: TestTree
enums =
    testGroup
        "the vendor enums"
        [ testCase "every value round-trips through its spelling; an unknown spelling is Nothing" $ do
            roundTrips reviewStateName parseReviewState
            roundTrips checkStatusName parseCheckStatus
            roundTrips checkConclusionName parseCheckConclusion
            roundTrips commitStatusName parseCommitStatus
            roundTrips mergeableStateName parseMergeableState
            roundTrips mergeStateStatusName parseMergeStateStatus
        , testCase
            "the merge state's eight spellings are the vendor enum's values, DRAFT among them though deprecated"
            $
            -- The enum's introspection lists DIRTY, UNKNOWN, BLOCKED, BEHIND,
            -- DRAFT (deprecated), UNSTABLE, HAS_HOOKS and CLEAN.
            sort (map mergeStateStatusName [minBound .. maxBound])
                @?= ["BEHIND", "BLOCKED", "CLEAN", "DIRTY", "DRAFT", "HAS_HOOKS", "UNKNOWN", "UNSTABLE"]
        , testCase "a check run's progress: COMPLETED needs a conclusion and every other status refuses one" $ do
            [s | s <- [minBound .. maxBound], progressOf s Nothing /= Right (NotCompleted s)] @?= [CheckCompleted]
            let refused s = Left $ "conclusion: set, yet the status is " <> T.unpack (checkStatusName s)
            [s | s <- [minBound .. maxBound], progressOf s (Just ConclusionSuccess) /= refused s] @?= [CheckCompleted]
            progressOf CheckCompleted (Just ConclusionFailure) @?= Right (CompletedWith ConclusionFailure)
            progressOf CheckCompleted Nothing @?= Left "conclusion: none, yet the status is COMPLETED"
        ]
  where
    roundTrips :: (Bounded a, Enum a, Eq a, Show a) => (a -> Text) -> (Text -> Maybe a) -> IO ()
    roundTrips spell parse = do
        [v | v <- [minBound .. maxBound], parse (spell v) /= Just v] @?= []
        parse "EXPLODED" @?= Nothing


window :: TestTree
window =
    testGroup
        "the window"
        [ testCase "the comments updated at or after the start are kept; the first older one reads the page short" $ do
            let page = [stamp 12, stamp 11, stamp 10, stamp 9, stamp 8]
            cutAtWindow (utc 10 0) page @?= ReadShort (take 3 page)
            cutAtWindow (utc 8 0) page @?= AllWithin page
            cutAtWindow (utc 13 0) page @?= ReadShort []
            cutAtWindow (utc 10 0) [] @?= AllWithin []
        ]
  where
    stamp hour =
        Comment
            { by = login "example-user"
            , at = utc 1 0
            , updatedAt = utc hour 0
            , body = "A comment."
            , url = Url pullUrl
            }


paging :: TestTree
paging =
    testGroup
        "paging through the server"
        [ testCase "a timeline past one page is followed on its cursor, the other connections left out; 2 requests" $ do
            page1 <- gh "activity-paged-1.json"
            page2 <- gh "activity-paged-2.json"
            let handler r = pure $ case cursorOf "timelineAfter" r of
                    Just "CURSOR_9" -> ok page2
                    _ -> ok page1
            (result, seen) <- viaServer handler $ readOne (PullNumber 110860) fixtureStart
            activity <- assertRight result
            length activity.timeline @?= 142
            (length activity.comments, length activity.reviews) @?= (8, 3)
            (length activity.reviewThreads, length activity.checks) @?= (4, 83)
            fmap (.event) (lastOf' activity.timeline) @?= Just (Committed activity.headSha)
            length seen @?= getActivityRequests + 1
            map readFlags seen
                @?= [["readChecks", "readComments", "readReviews", "readThreads", "readTimeline"], ["readTimeline"]]
            map (cursorOf "timelineAfter") seen @?= [Nothing, Just "CURSOR_9"]
        , testCase "a first page stating more items than the pages hold is PagingBroken" $ do
            page1 <- fixtureValue "activity-paged-1.json"
            page2 <- gh "activity-paged-2.json"
            let lying = Aeson.encode $ editReply ["timelineItems"] (KeyMap.insert "filteredCount" $ Number 143) page1
                handler r = pure $ case cursorOf "timelineAfter" r of
                    Just "CURSOR_9" -> ok page2
                    _ -> ok lying
            (result, _) <- viaServer handler $ readOne (PullNumber 110860) fixtureStart
            result @?= Left (PagingBroken $ CountMismatch EntryCounts {stated = 143, collected = 142})
        , testCase "comments read short at the window are neither paged on nor checked; all within, both happen" $ do
            full <- fixtureValue "activity-full.json"
            let nextPage = object ["hasNextPage" .= True, "endCursor" .= ("C1" :: Text)]
                more total = KeyMap.insert "totalCount" (Number total) . KeyMap.insert "pageInfo" nextPage
                handler total r = pure $ case cursorOf "commentsAfter" r of
                    Just "C1" -> ok $ commentsReply [olderComment] 7
                    _ -> ok $ Aeson.encode $ editReply ["comments"] (more total) full
                readWith since total = viaServer (handler total) $ readOne (PullNumber 102190) since
            (short, seenShort) <- readWith (utc 0 0) 7
            fmap (map (.updatedAt) . (.comments)) short
                @?= Right [moment 2026 12 16 22 47 36, moment 2026 12 16 22 47 19, moment 2026 12 9 20 7 46]
            length seenShort @?= 1
            (whole, seenWhole) <- readWith fixtureStart 7
            fmap (length . (.comments)) whole @?= Right 7
            map (cursorOf "commentsAfter") seenWhole @?= [Nothing, Just "C1"]
            (lied, _) <- readWith fixtureStart 8
            lied @?= Left (PagingBroken $ CountMismatch EntryCounts {stated = 8, collected = 7})
        ]


errors :: TestTree
errors =
    testGroup
        "errors through the server"
        [ testCase
            ( "a null pull request with NOT_FOUND is NotFound at the pull request's path; FORBIDDEN is Challenged,"
                <> " carrying the error's message"
            )
            $ do
                let gone = graphqlError (Just "NOT_FOUND") "Could not resolve to a PullRequest with the number of 13."
                    refused = Challenged Challenge {how = GraphQLForbidden, said = Just "Resource not accessible"}
                answering gone >>= (@?= Left (NotFound $ Pulls.pullPath repository $ PullNumber 13))
                answering (graphqlError (Just "FORBIDDEN") "Resource not accessible") >>= (@?= Left refused)
                answering (graphqlError Nothing "Something went wrong")
                    >>= (@?= Left (GraphQLErrors ["Something went wrong"]))
        , testCase "a null pull request with no error is Undecodable, naming it" $ do
            let nothing = object ["data" .= object ["repository" .= object ["pullRequest" .= Null]]]
            failure <- answering (Aeson.encode nothing) >>= assertLeft
            case failure of
                Undecodable why -> assertContains "pullRequest" why
                other -> assertFailure $ "expected Undecodable, got " <> show other
        ]
  where
    answering body = fst <$> viaServer (\_ -> pure $ ok body) (readOne (PullNumber 13) fixtureStart)


-- | One activity read through the real interpreter.
readOne :: PullNumber -> UTCTime -> Client -> Eff '[Clock, Log, IOE] (Either ApiFailure PullActivity)
readOne number since client = runActivityGitHub client $ getActivity repository number since


-- | A GraphQL reply with the pull request @null@ and one error, typed or
-- not, as GitHub writes it.
graphqlError :: Maybe Text -> Text -> LBS.ByteString
graphqlError errorType message =
    Aeson.encode $
        object
            [ "data" .= object ["repository" .= object ["pullRequest" .= Null]]
            , "errors" .= [object $ ["message" .= message, "path" .= ["repository" :: Text, "pullRequest"]] <> typed]
            ]
  where
    typed = maybe [] (\kind -> ["type" .= kind]) errorType


-- | A page of the comments alone under the pull request, with no next page.
commentsReply :: [Value] -> Int -> LBS.ByteString
commentsReply nodes total =
    Aeson.encode $
        object
            [ "data"
                .= object
                    [ "repository"
                        .= object
                            [ "pullRequest"
                                .= object
                                    [ "comments"
                                        .= object
                                            [ "totalCount" .= total
                                            , "pageInfo" .= object ["hasNextPage" .= False, "endCursor" .= Null]
                                            , "nodes" .= nodes
                                            ]
                                    ]
                            ]
                    ]
            ]


-- | A comment older than every one in the full reply.
olderComment :: Value
olderComment =
    object
        [ "author" .= object ["login" .= ("example-reviewer" :: Text)]
        , "createdAt" .= moment 2026 10 1 12 0 0
        , "updatedAt" .= moment 2026 10 1 12 0 0
        , "body" .= ("A comment." :: Text)
        , "url" .= (pullUrl <> "#issuecomment-1000000099")
        ]


-- | The full reply, decoded.
fullReply :: IO ActivityReply
fullReply = decodeFixture "activity-full.json" decodeActivityReply


-- | The full reply's @data@.
fullData :: IO Value
fullData = fixtureValue "activity-full.json" >>= at ["data"]


-- | A fixture under @github/@: its @data@, decoded.
decodeFixture :: FilePath -> (Value -> Parser a) -> IO a
decodeFixture name decode = fixtureValue name >>= at ["data"] >>= assertRight . parseEither decode


-- | A fixture under @github/@, as JSON, whole.
fixtureValue :: FilePath -> IO Value
fixtureValue name = assertRight . eitherDecode =<< gh name


-- | A fixture under @github/@, raw.
gh :: FilePath -> IO LBS.ByteString
gh name = fixtureFile $ "github/" <> name


-- | The key path to the pull request object under a reply's @data@.
pullPath :: [Key]
pullPath = ["repository", "pullRequest"]


-- | The @n@-th node of the head commit's rollup contexts, under @data@.
checkNode :: Int -> Value -> IO Value
checkNode n =
    at (pullPath <> ["commits"])
        >=> nodeAt 0
        >=> at ["commit", "statusCheckRollup", "contexts"]
        >=> nodeAt n


-- | The @n@-th review thread, under @data@.
threadNode :: Int -> Value -> IO Value
threadNode n = at (pullPath <> ["reviewThreads"]) >=> nodeAt n


-- | The value at the key path, which must exist.
at :: [Key] -> Value -> IO Value
at [] value = pure value
at (k : rest) (Object o) = maybe (assertFailure $ "no key " <> show k) (at rest) $ KeyMap.lookup k o
at (k : _) other = assertFailure $ "no object to hold " <> show k <> ": " <> take 80 (show other)


-- | The @n@-th of a connection's @nodes@.
nodeAt :: Int -> Value -> IO Value
nodeAt n value =
    at ["nodes"] value >>= \case
        Array nodes | node : _ <- drop n (toList nodes) -> pure node
        _ -> assertFailure $ "no node " <> show n


-- | An object, changed.
edit :: (Object -> Object) -> Value -> Value
edit = editIn []


-- | The object at the key path, changed; a step not there leaves the value.
editIn :: [Key] -> (Object -> Object) -> Value -> Value
editIn [] change (Object o) = Object $ change o
editIn (k : rest) change (Object o) =
    Object $ maybe o (\v -> KeyMap.insert k (editIn rest change v) o) $ KeyMap.lookup k o
editIn _ _ other = other


-- | The object at the key path under a @data@ value's pull request, changed.
editPull :: [Key] -> (Object -> Object) -> Value -> Value
editPull keys = editIn (pullPath <> keys)


-- | The object at the key path under a whole reply's pull request, changed.
editReply :: [Key] -> (Object -> Object) -> Value -> Value
editReply keys = editIn (["data"] <> pullPath <> keys)


-- | A connection's cursor variable in a recorded GraphQL request.
cursorOf :: Key -> Recorded -> Maybe Text
cursorOf key request = case variablesOf request of
    Just variables | Just (String cursor) <- KeyMap.lookup key variables -> Just cursor
    _ -> Nothing


-- | The read flags set in a recorded GraphQL request, in name order.
readFlags :: Recorded -> [Text]
readFlags request = case variablesOf request of
    Just variables -> sort [Key.toText k | (k, Bool True) <- KeyMap.toList variables, isFlag k]
    Nothing -> []
  where
    isFlag k = "read" `T.isPrefixOf` Key.toText k


-- | The variables of a recorded GraphQL request.
variablesOf :: Recorded -> Maybe Object
variablesOf request = case Aeson.decode request.body of
    Just (Object o) | Just (Object variables) <- KeyMap.lookup "variables" o -> Just variables
    _ -> Nothing


-- | A program's result through the real interpreter on a local server, on
-- the fake clock, and the requests the server saw.
viaServer :: Handler -> (Client -> Eff '[Clock, Log, IOE] a) -> IO (a, [Recorded])
viaServer handler program =
    withFixture handler $ \port seen -> do
        client <- testClient port
        ((a, _), _) <- runEff $ runLogCollect $ runClockFake fixtureStart $ program client
        (a,) <$> seen


-- | 200 with a JSON body.
ok :: LBS.ByteString -> Response
ok = jsonReply status200 []


-- | The decoder fails, naming the fragment.
failsNaming :: (Show a) => String -> (Value -> Parser a) -> Value -> IO ()
failsNaming fragment decode value = do
    failure <- assertLeft $ parseEither decode value
    if fragment `isInfixOf` failure
        then pure ()
        else assertFailure $ "expected " <> show fragment <> " in " <> show failure


-- | The first entry, or a failure.
firstOf :: [a] -> IO a
firstOf = \case
    x : _ -> pure x
    [] -> assertFailure "no first entry"


-- | The last entry, or a failure.
lastOf :: [a] -> IO a
lastOf = maybe (assertFailure "no last entry") pure . lastOf'


-- | The last entry, if any.
lastOf' :: [a] -> Maybe a
lastOf' = \case
    [] -> Nothing
    xs -> Just $ last xs


-- | Non-increasing.
descending :: (Ord a) => [a] -> Bool
descending xs = and $ zipWith (>=) xs (drop 1 xs)


-- | Non-decreasing.
ascending :: (Ord a) => [a] -> Bool
ascending xs = and $ zipWith (<=) xs (drop 1 xs)


-- | A UTC time from its parts.
moment :: Integer -> Int -> Int -> Int -> Int -> Int -> UTCTime
moment year month day hour minute second =
    UTCTime (fromGregorian year month day) (fromIntegral $ hour * 3600 + minute * 60 + second)


-- | A full commit id, or an error.
sha :: Text -> Sha
sha = either (error . T.unpack) id . parseSha


-- | A job on the rollup from its own id and its run's, on the first attempt.
job :: Int -> Int -> JobRef
job jobId runId = JobRef {jobId = JobId jobId, runId = RunId runId, attempt = RunAttempt 1}


-- | The fixtures' repository on the web.
repoUrl :: Text
repoUrl = "https://github.test/example-org/example-repo"


-- | The full reply's pull request on the web.
pullUrl :: Text
pullUrl = repoUrl <> "/pull/102190"
