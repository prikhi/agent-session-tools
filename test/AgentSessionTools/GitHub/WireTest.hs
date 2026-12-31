{- | Decoding GitHub's replies (recorded from public reads and made
neutral, in @test/fixtures/github/@) and encoding what the tool sends it:
each decoder on its fixture, each refusal beside an edited copy of the
fixture that passes (the positive control: the same case made valid,
proving the check can pass); the conversation read's reply, composed
from the activity decoders, with the sort its conversation gets; the
checks read's reply and the head checks it builds; the REST Actions
replies (a job, a run, the two page objects, a job's log) and the bucket
every vendor value falls in, each enum enumerated through 'bucketOf' and
its REST spelling through its parser. Each fixture's derivation is in
the haddock of the group that reads it.
-}
module AgentSessionTools.GitHub.WireTest
    ( tests
    ) where

import Data.Aeson (Value, eitherDecode, object, (.:), (.=))
import Data.Aeson.Types (Parser, parseEither)
import Data.Foldable (toList)
import Data.List (isInfixOf, sort, (!?))
import Data.Text (Text)
import Data.Time (UTCTime (..), fromGregorian)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

import Data.Aeson qualified as Aeson
import Data.Aeson.KeyMap qualified as KeyMap
import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertLeft, assertRight)
import AgentSessionTools.Build
    ( branch
    , codedError
    , comment
    , fullSha
    , login
    , nodeId
    , rejectedWrite
    , review
    , thread
    , title
    , utc
    )
import AgentSessionTools.Fixture (atData, fixtureFile)
import AgentSessionTools.GitHub.Activity
    ( Check (..)
    , Comment (..)
    , Conversation (..)
    , HeadChecks (..)
    , HeadRepository (..)
    , PullBranches (..)
    , Requirement (..)
    , Review (..)
    , ReviewThread (..)
    )
import AgentSessionTools.GitHub.Checks
    ( Bucket (..)
    , CheckConclusion (..)
    , CheckFacts (..)
    , CheckName (..)
    , CheckRunFacts (..)
    , CheckRunProgress (..)
    , CheckStatus (..)
    , CommitStatus (..)
    , JobId (..)
    , JobName (..)
    , JobRef (..)
    , RunAttempt (..)
    , RunId (..)
    , StepName (..)
    , WorkflowId (..)
    , allPass
    , bucketOf
    , checkConclusionRestName
    , checkStatusRestName
    , isConcluded
    , isRed
    , isStopped
    , jobBehind
    , parseCheckConclusionRest
    , parseCheckStatusRest
    )
import AgentSessionTools.GitHub.Failure (RejectedCode (..), RejectedError (..))
import AgentSessionTools.GitHub.Internal.Http.Paging (Connection (..))
import AgentSessionTools.GitHub.Internal.Wire
    ( SearchPage (..)
    , decodeIssue
    , decodeMessage
    , decodeNodeId
    , decodePull
    , decodePullFile
    , decodePullSummary
    , decodePullWithMerge
    , decodeReadyAnswer
    , decodeRejectedWrite
    , decodeSearchPage
    , encodeNewPull
    , encodeReplacedBody
    , readyMutation
    )
import AgentSessionTools.GitHub.Internal.Wire.Activity (PullFacts (..), atPullRequest, decodeReviewThread)
import AgentSessionTools.GitHub.Internal.Wire.Branches (decodeBranchesReply)
import AgentSessionTools.GitHub.Internal.Wire.Checks (ChecksReply (..), decodeChecksReply, headChecksOf)
import AgentSessionTools.GitHub.Internal.Wire.Conversation
    ( ConversationReply (..)
    , conversationOf
    , decodeConversationReply
    )
import AgentSessionTools.GitHub.Internal.Wire.Runs
    ( decodeJob
    , decodeJobLog
    , decodeRunJobsPage
    , decodeWorkflowRun
    , decodeWorkflowRunsPage
    )
import AgentSessionTools.GitHub.Issue (Issue (..))
import AgentSessionTools.GitHub.Pull
    ( FileStatus (..)
    , NewPull (..)
    , PullFile (..)
    , PullHead (..)
    , PullHeadRepository (..)
    , PullMergeState (..)
    , PullRequest (..)
    , PullState (..)
    , PullSummary (..)
    , PullWithMerge (..)
    , Title (unTitle)
    , fileStatusName
    , parseFileStatus
    , parseTitle
    )
import AgentSessionTools.GitHub.Runs (Job (..), JobLog (..), Runner (..), Step (..), WorkflowRun (..))
import AgentSessionTools.GitHub.Types
    ( LineRef (..)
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
    , apiPath
    , parseNodeId
    , parseRepository
    , parseSha
    )


-- | The groups.
tests :: TestTree
tests =
    testGroup
        "Wire"
        [ pulls
        , summaries
        , files
        , writes
        , conversation
        , checksReply
        , branchesReply
        , runs
        , buckets
        ]


pulls :: TestTree
pulls =
    testGroup
        "pull requests"
        [ testCase "an open pull request: open, mergeable, ready, its author, head branch and commit, base, title, body and url" $ do
            pull <- decodeFile "pull-open.json" decodePull
            pull.number @?= PullNumber 5821
            pull.state @?= Open
            pull.mergeable @?= Mergeable
            pull.readiness @?= Ready
            pull.author @?= login "example-user"
            pull.head @?= PullHead {branch = branch "feature-2", sha = commitId "7e90da431fd478e63a28b6d55c5e77f44a110f86"}
            pull.base @?= branch "main"
            (pull.title, pull.body) @?= ("A title.", "A body.")
            pull.url @?= Url "https://github.test/example-org/example-repo/pull/5821"
        , testCase "a draft is Draft; a merged one is Merged, its mergeable null read as not computed" $ do
            draft <- decodeFile "pull-draft.json" decodePull
            (draft.number, draft.readiness) @?= (PullNumber 5721, Draft)
            merged <- decodeFile "pull.json" decodePull
            (merged.number, merged.state, merged.mergeable) @?= (PullNumber 5714, Merged, MergeableUnknown)
        , testCase "mergeable false is Conflicting; a null body reads as empty; closed without merged_at is Closed" $ do
            conflicted <- editFile "pull-open.json" [] $ KeyMap.insert "mergeable" (Aeson.Bool False)
            assertRight (parseEither decodePull conflicted) >>= (@?= Conflicting) . (.mergeable)
            nobody <- editFile "pull-open.json" [] $ KeyMap.insert "body" Aeson.Null
            assertRight (parseEither decodePull nobody) >>= (@?= "") . (.body)
            closed <- editFile "pull-open.json" [] $ KeyMap.insert "state" "closed"
            assertRight (parseEither decodePull closed) >>= (@?= Closed) . (.state)
        , testCase "open and merged at once, an unknown state, a short commit id and a branch with a space are refused by name" $ do
            bad <- editFile "pull-open.json" [] $ KeyMap.insert "merged_at" "2026-12-10T00:00:00Z"
            failsNaming "open and merged" decodePull bad
            half <- editFile "pull-open.json" [] $ KeyMap.insert "state" "half"
            failsNaming "state: unknown value" decodePull half
            short <- editFile "pull-open.json" ["head"] $ KeyMap.insert "sha" "abc"
            failsNaming "sha: not a full commit id" decodePull short
            spaced <- editFile "pull-open.json" ["base"] $ KeyMap.insert "ref" "two words"
            failsNaming "ref: not a branch name" decodePull spaced
        , testCase
            ( "the merge read: closed unmerged, a merged reply with no merge_commit_sha refused, a null head repository"
                <> " gone, the head in the base's repository, a fork's head"
            )
            $ do
                closed <- editFile "pull-open.json" [] $ KeyMap.insert "state" "closed"
                assertRight (parseEither decodePullWithMerge closed) >>= (@?= MergeStateClosed) . (.merge)
                noCommit <- editFile "pull-merged.json" [] $ KeyMap.delete "merge_commit_sha"
                failsNaming "merge_commit_sha" decodePullWithMerge noCommit
                gone <- editFile "pull-merged.json" ["head"] $ KeyMap.insert "repo" Aeson.Null
                assertRight (parseEither decodePullWithMerge gone) >>= (@?= HeadForkGone) . (.headRepository)
                merged <- decodeFile "pull-merged.json" decodePullWithMerge
                merged.headRepository @?= HeadInBase
                forked <- decodeFile "pull.json" decodePullWithMerge
                forked.headRepository
                    @?= either (error . T.unpack) HeadInFork (parseRepository "example-user/example-repo")
        , testCase "an issue's null body reads as empty" $ do
            nobody <- editFile "issue.json" [] $ KeyMap.insert "body" Aeson.Null
            assertRight (parseEither decodeIssue nobody) >>= (@?= "") . (.body)
        , testCase "the node id, which the ready mutation takes, through its parser; an empty one is refused" $ do
            decodeFile "pull-draft.json" decodeNodeId >>= (@?= nodeId "NODE_c172bd1550")
            parseNodeId "" @?= Left "not a node id: it is empty"
            blank <- editFile "pull-draft.json" [] $ KeyMap.insert "node_id" ""
            failsNaming "node_id: not a node id" decodeNodeId blank
        ]


summaries :: TestTree
summaries =
    testGroup
        "search items"
        [ testCase
            "a search's page: the matches stated, complete, and the item's number, title, merged state, readiness, author, url and update time"
            $ do
                page <- decodeFile "search-issues.json" $ decodeSearchPage decodePullSummary
                (page.totalCount, page.incomplete) @?= (1, False)
                item <- case page.items of
                    [one] -> pure one
                    other -> assertFailure $ "expected one item, got " <> show (length other)
                item.number @?= PullNumber 5811
                item.nodeId @?= nodeId "NODE_a617902b55"
                item.title @?= "A title."
                item.state @?= Merged
                item.readiness @?= Ready
                item.author @?= login "example-user"
                item.url @?= Url "https://github.test/example-org/example-repo/pull/5811"
                item.updatedAt @?= UTCTime (fromGregorian 2026 12 11) (5 * 3600 + 40 * 60 + 59)
        , testCase "an open item is Open; an item with no pull_request object is an issue and fails by name" $ do
            open <- editItem $ KeyMap.insert "state" "open" . KeyMap.insert "pull_request" (object ["merged_at" .= Aeson.Null])
            assertRight (parseEither decodePullSummary open) >>= (@?= Open) . (.state)
            issue <- editItem $ KeyMap.delete "pull_request"
            failsNaming "pull_request" decodePullSummary issue
        ]
  where
    editItem change = do
        value <- assertRight . eitherDecode =<< fixtureFile "github/search-issues.json"
        case value of
            Aeson.Object page
                | Just (Aeson.Array items) <- KeyMap.lookup "items" page
                , Aeson.Object item : _ <- toList items ->
                    pure $ Aeson.Object $ change item
            _ -> assertFailure "the search fixture has no item"


files :: TestTree
files =
    testGroup
        "files"
        [ testCase "each file's path, status, and its lines added and deleted" $ do
            got <- decodeFile "pull-files.json" $ arrayOf decodePullFile
            got
                @?= [ PullFile {path = Path "src/Example/Added.hs", status = FileAdded, additions = 3, deletions = 0}
                    , PullFile
                        { path = Path "src/Example/Changed.hs"
                        , status = FileModified
                        , additions = 1
                        , deletions = 1
                        }
                    , PullFile
                        { path = Path "src/Example/Moved.hs"
                        , status = FileRenamed
                        , additions = 0
                        , deletions = 0
                        }
                    ]
        , testCase "every status round-trips through the vendor's spelling; an unknown one fails by name" $ do
            [status | status <- [minBound .. maxBound], parseFileStatus (fileStatusName status) /= Just status] @?= []
            exploded <- editFile "pull-files.json" [] id >>= firstOf (KeyMap.insert "status" "exploded")
            failsNaming "status: unknown value" decodePullFile exploded
        ]


-- | The writes' encoders and decoders. The fixture @rejected-write.json@
-- is derived from no capture: it is written in the shape the page
-- "Troubleshooting the REST API" documents for a 422 (a @message@, an
-- @errors@ array whose entries carry a @code@), with the per-entry
-- @message@, @field@ and @resource@ as captures by the community show
-- them, its values neutral. The fixture @challenged-401.json@ is a
-- capture: the body of the 401 GitHub answered to a placeholder token's
-- @gh api -i /user@ (read 2026-12-30), its shape, GitHub's own message
-- and the status as text kept as sent, and the documentation URL's host
-- neutralized as @rejected-write.json@'s is, since no fixture holds an
-- actual host (the testing page).
writes :: TestTree
writes =
    testGroup
        "writes"
        [ testCase "a new pull request: the head branch of the same repository, the base, the title and body, the draft flag" $ do
            let new readiness =
                    NewPull {head = branch "topic", base = branch "main", title = title "T", body = "B", readiness}
                expected draft =
                    object
                        [ "head" .= ("topic" :: Text)
                        , "base" .= ("main" :: Text)
                        , "title" .= ("T" :: Text)
                        , "body" .= ("B" :: Text)
                        , "draft" .= draft
                        ]
            encodeNewPull (new Draft) @?= expected True
            encodeNewPull (new Ready) @?= expected False
        , testCase
            "ready: the smallest mutation, and its reply (the mutation's documented payload, GraphQL reference, markPullRequestReadyForReview) read as the readiness after"
            $ do
                assertContains "markPullRequestReadyForReview(input: {pullRequestId: $id})" readyMutation
                assertContains "isDraft" readyMutation
                decodeFile "ready-answer.json" decodeReadyAnswer >>= (@?= Ready)
                stillDraft <-
                    editFile "ready-answer.json" ["markPullRequestReadyForReview", "pullRequest"] $
                        KeyMap.insert "isDraft" (Aeson.Bool True)
                parseEither decodeReadyAnswer stillDraft @?= Right Draft
        , testCase "a title: stripped of the space around it, one line, not empty; the parser is the rule" $ do
            fmap (.unTitle) (parseTitle "  A title. ") @?= Right "A title."
            parseTitle "Two\nlines" @?= Left "not a title (one line): Two\nlines"
            parseTitle "A return\r" @?= Left "not a title (one line): A return\r"
            parseTitle "   " @?= Left "not a title: it is empty"
        , testCase "a replaced body: the body alone, so the PATCH changes nothing else" $
            encodeReplacedBody "A new body." @?= object ["body" .= ("A new body." :: Text)]
        , testCase
            ( "a rejected write (the troubleshooting page's 422 shape: the message, each error's code): each"
                <> " error's own message, field and resource kept where present, nothing composed"
            )
            $ do
                let path = apiPath ["repos", "example-org", "example-repo", "pulls"]
                got <- decodeFile "rejected-write.json" $ decodeRejectedWrite path 422
                got
                    @?= rejectedWrite
                        path
                        422
                        "Validation Failed"
                        [ (codedError CodeCustom)
                            { message = Just "A pull request already exists for example-org:feature-2."
                            , resource = Just "PullRequest"
                            }
                        , (codedError CodeMissingField) {field = Just "head", resource = Just "PullRequest"}
                        ]
                bare <- editFile "rejected-write.json" [] $ KeyMap.delete "errors"
                parseEither (decodeRejectedWrite path 422) bare
                    @?= Right (rejectedWrite path 422 "Validation Failed" [])
                silent <- editFile "rejected-write.json" [] $ KeyMap.delete "message"
                failsNaming "message" (decodeRejectedWrite path 422) silent
                -- A code the page does not list fails by name: the vendor enum has no catch-all.
                let unlisted =
                        object
                            [ "message" .= ("Validation Failed" :: Text)
                            , "errors" .= [object ["code" .= ("exploded" :: Text)]]
                            ]
                failsNaming "code: unknown value \"exploded\"" (decodeRejectedWrite path 422) unlisted
        , testCase
            ( "a refusal's words, the captured 401's body: its message as sent; the same body without a message"
                <> " fails naming it"
            )
            $ do
                decodeFile "challenged-401.json" decodeMessage >>= (@?= "Bad credentials")
                silent <- editFile "challenged-401.json" [] $ KeyMap.delete "message"
                failsNaming "message" decodeMessage silent
        ]


-- | The conversation reply: its three connections, the sort its
-- conversation gets, a thread's resolver, a missing connection refused
-- by name; the fixtures are the activity captures with the timeline and
-- the checks (the @commits@ object) removed, the pull request's facts
-- kept, which the conversation decoder does not read; every
-- conversation fixture carries @mergeStateStatus@ @CLEAN@, the full one
-- included, where @activity-full.json@, its source, carries @BLOCKED@;
-- their @headRefName@ and @isCrossRepository@ are the activity
-- fixtures', derived as the header of "AgentSessionTools.GitHub.ActivityTest"
-- says. Every thread node of the
-- captures carries @resolvedBy@ (a @{login}@ object, or @null@), which
-- the thread decoder reads into the resolution (GitHub's GraphQL
-- reference, the object @PullRequestReviewThread@ on
-- @docs.github.com/en/graphql/reference/pulls@: @resolvedBy (User)@,
-- nullable, "The user who resolved this thread.").
conversation :: TestTree
conversation =
    testGroup
        "the conversation reply"
        [ testCase "the three connections on one page each: six comments, nineteen reviews, six threads" $ do
            reply <- decodeFile "conversation.json" $ atData decodeConversationReply
            (reply.comments.totalCount, reply.comments.hasNextPage, length reply.comments.nodes) @?= (6, False, 6)
            (reply.reviews.totalCount, reply.reviews.hasNextPage, length reply.reviews.nodes) @?= (19, False, 19)
            (reply.reviewThreads.totalCount, length reply.reviewThreads.nodes) @?= (6, 6)
        , testCase "a resolved thread carries its resolver's login inside Resolved; an unresolved one nothing" $ do
            reply <- decodeFile "conversation.json" $ atData decodeConversationReply
            map (.resolution) reply.reviewThreads.nodes
                @?= replicate 4 (Resolved $ Just $ login "example-bot[bot]") <> replicate 2 Unresolved
        , testCase "a resolved thread whose resolvedBy is null (the account gone) is Resolved by no one" $ do
            node <- threadNode "conversation.json" 0
            gone <-
                assertRight $
                    parseEither decodeReviewThread $
                        Aeson.Object $
                            KeyMap.insert "resolvedBy" Aeson.Null node
            gone.resolution @?= Resolved Nothing
        , testCase "isResolved false is Unresolved whatever resolvedBy says: the login is not read" $ do
            node <- threadNode "conversation.json" 0
            KeyMap.lookup "resolvedBy" node @?= Just (object ["login" .= ("example-bot[bot]" :: Text)])
            unresolved <-
                assertRight $
                    parseEither decodeReviewThread $
                        Aeson.Object $
                            KeyMap.insert "isResolved" (Aeson.Bool False) node
            unresolved.resolution @?= Unresolved
        , testCase "the comments come out oldest first by creation; the reviews and the threads, held so, as read" $ do
            reply <- decodeFile "conversation.json" $ atData decodeConversationReply
            let held = conversationOf reply.comments.nodes reply.reviews.nodes reply.reviewThreads.nodes
            map (.at) held.comments @?= sort (map (.at) reply.comments.nodes)
            sort (map (.url) held.comments) @?= sort (map (.url) reply.comments.nodes)
            (held.reviews, held.reviewThreads) @?= (reply.reviews.nodes, reply.reviewThreads.nodes)
        , testCase "a page held newest first comes out oldest first; two created together keep the page's order" $ do
            let newestFirst = [comment "example-user" (utc hour 0) (T.pack $ show hour) | hour <- [12, 11, 10 :: Int]]
                sameInstant = [comment "example-user" (utc 9 0) "a", comment "example-reviewer" (utc 9 0) "b"]
            map (.body) (conversationOf newestFirst [] []).comments @?= ["10", "11", "12"]
            map (.body) (conversationOf sameInstant [] []).comments @?= ["a", "b"]
        , testCase
            ( "reviews and threads held out of order come out oldest first too: the threads by their root;"
                <> " two created together keep the page's order"
            )
            $ do
                let reviewAt hour = reviewWith hour (T.pack $ show hour)
                    reviewWith hour body =
                        review "example-reviewer" (utc hour 0) ReviewCommented body (fullSha "a")
                    threadAt hour minute = threadWith hour minute (T.pack $ show hour <> ":" <> show minute)
                    threadWith hour minute body =
                        thread "src/a.hs" OnFile Unresolved Current $
                            NE.singleton $
                                comment "example-user" (utc hour minute) body
                    rootBody held = (NE.head held.comments).body
                    -- The tied pairs carry distinct bodies, so a reversed tie order is seen.
                    tiedThreads = [threadWith 9 0 "first", threadWith 9 0 "second", threadAt 8 0]
                    tiedReviews = [reviewWith 9 "first", reviewWith 9 "second", reviewAt 8]
                map (.body) (conversationOf [] (map reviewAt [12, 10, 11]) []).reviews @?= ["10", "11", "12"]
                map rootBody (conversationOf [] [] [threadAt 12 0, threadAt 10 0, threadAt 11 0]).reviewThreads
                    @?= ["10:0", "11:0", "12:0"]
                -- The sort is stable: two whose roots were created together keep the page's order.
                map rootBody (conversationOf [] [] tiedThreads).reviewThreads @?= ["8:0", "first", "second"]
                map (.body) (conversationOf [] tiedReviews []).reviews @?= ["8", "first", "second"]
        , testCase "a reply missing one of the three connections fails naming it" $ do
            noReviews <- editFile "conversation.json" ["data", "repository", "pullRequest"] $ KeyMap.delete "reviews"
            failsNaming "reviews" (atData decodeConversationReply) noReviews
        ]


-- | The branches reply: the pull request's facts with no connection. The
-- fixture (@pull-branches.json@) is derived from the checks reply's
-- shape (@checks-reply.json@): its facts alone, its @commits@ object
-- left out as the read's flags leave every connection out, and two
-- values changed to a behind branch's: the merge state @BEHIND@ and
-- @mergeable@ @MERGEABLE@ (the source's @UNKNOWN@).
branchesReply :: TestTree
branchesReply =
    testGroup
        "the branches reply"
        [ testCase "the state, the head branch and its commit, the head's repository, the base and the merge state" $ do
            found <- decodeFile "pull-branches.json" $ atData decodeBranchesReply
            found
                @?= PullBranches
                    { state = Open
                    , head = PullHead {branch = branch "topic", sha = headOfFixture}
                    , headRepository = HeadInThisRepository
                    , base = branch "main"
                    , mergeState = MergeBehind
                    }
        , testCase "a head in another repository; a reply without headRefName or isCrossRepository fails naming it" $ do
            let at = ["data", "repository", "pullRequest"]
            forked <- editFile "pull-branches.json" at $ KeyMap.insert "isCrossRepository" (Aeson.Bool True)
            ((.headRepository) <$> parseEither (atData decodeBranchesReply) forked) @?= Right HeadInAnotherRepository
            editFile "pull-branches.json" at (KeyMap.delete "headRefName")
                >>= failsNaming "headRefName" (atData decodeBranchesReply)
            editFile "pull-branches.json" at (KeyMap.delete "isCrossRepository")
                >>= failsNaming "isCrossRepository" (atData decodeBranchesReply)
        ]
  where
    headOfFixture = either (error . T.unpack) id $ parseSha "20e4cdf1a8545b17192cbf8363c43700e5db2565"


-- | The checks reply: the facts and the rollup's six contexts, and the
-- head checks built from them. The fixture (@checks-reply.json@) is
-- derived from the activity captures' shape: the pull request's facts
-- and its @commits@ object alone, holding six contexts (three required
-- check runs: success, failure, in progress; an optional skipped one; an
-- app's check run with no workflow run; a required status context with
-- no target url), @mergeable@ @UNKNOWN@ and @mergeStateStatus@
-- @UNKNOWN@ (the merge state's enum: "The state cannot currently be
-- determined.").
checksReply :: TestTree
checksReply =
    testGroup
        "the checks reply"
        [ testCase "the facts and the six contexts on one page: names, requirements, the app check's missing job" $ do
            reply <- decodeFile "checks-reply.json" $ atData decodeChecksReply
            (reply.pull.base, reply.pull.mergeable, reply.pull.mergeState)
                @?= (branch "main", MergeableUnknown, MergeUnknown)
            (reply.checks.totalCount, reply.checks.hasNextPage, length reply.checks.nodes) @?= (6, False, 6)
            map (.name) reply.checks.nodes
                @?= map
                    CheckName
                    ["check", "Build (fast, p0:2)", "docs", "lint (optional)", "code-scan", "external-gate"]
            map (.requirement) reply.checks.nodes @?= [Required, Required, Required, Optional, Optional, Required]
            map (fmap (.jobId) . jobBehind . (.facts)) reply.checks.nodes
                @?= [ Just (JobId 100000000204)
                    , Just (JobId 100000000201)
                    , Just (JobId 100000000211)
                    , Just (JobId 100000000221)
                    , Nothing
                    , Nothing
                    ]
            map (.url) (drop 5 reply.checks.nodes) @?= [Nothing]
        , testCase "the head checks: the head, the base, the mergeable state and every check in the rollup's order" $ do
            reply <- decodeFile "checks-reply.json" $ atData decodeChecksReply
            let held = headChecksOf reply.pull reply.checks.nodes
            held.headSha @?= commitId "20e4cdf1a8545b17192cbf8363c43700e5db2565"
            (held.base, held.mergeable, length held.checks) @?= (branch "main", MergeableUnknown, 6)
            map (bucketOf . (.facts)) held.checks @?= [Pass, Fail, Pending, Skipping, Pass, Pass]
        , testCase "a reply missing the commits object fails naming it" $ do
            noCommits <- editFile "checks-reply.json" ["data", "repository", "pullRequest"] $ KeyMap.delete "commits"
            failsNaming "commits" (atData decodeChecksReply) noCommits
        ]


-- | The REST Actions replies: a job, a run, the page objects and a log.
-- The fixtures (@job-failed.json@, @job-skipped.json@, @run.json@,
-- @run-attempt-2.json@, @run-jobs.json@, @workflow-runs.json@) are
-- synthetic replies in the captured shape of the REST reference's
-- objects with neutral values: a self-hosted failed job whose step
-- numbers skip as GitHub's do, a skipped job with its runner fields
-- null, a run at attempt 1 and at 2, a run of four jobs (the job that
-- picks the matrix, two matrix jobs, a job a GitHub-hosted runner took)
-- and three completed runs on the base branch. The logs
-- (@job-log-failed.txt@, @job-log-cancelled.txt@) are synthetic too:
-- the byte order mark, timestamped lines, the runner lines a
-- self-hosted log carries, one @##[error]@ line each;
-- @blob-not-found.xml@ is the storage's 404 body with made-up ids.
runs :: TestTree
runs =
    testGroup
        "workflow runs"
        [ testCase "a failed self-hosted job: its ids, progress, steps in order and runner" $ do
            job <- decodeFile "job-failed.json" decodeJob
            (job.jobId, job.name, job.runId, job.attempt)
                @?= (JobId 100000000201, JobName "Build (fast, p0:2)", RunId 10000000200, RunAttempt 1)
            job.progress @?= CompletedWith ConclusionFailure
            length job.steps @?= 11
            map (.progress) (take 8 job.steps)
                @?= replicate 5 (CompletedWith ConclusionSuccess)
                    <> [CompletedWith ConclusionFailure]
                    <> replicate 2 (CompletedWith ConclusionSkipped)
            (job.steps !! 5).name @?= StepName "Run the tests"
            job.runner @?= Runner {name = Just "example-runner", labels = ["example-large"]}
        , testCase "a skipped job: no step, no runner name, its labels still present" $ do
            job <- decodeFile "job-skipped.json" decodeJob
            (job.progress, job.steps) @?= (CompletedWith ConclusionSkipped, [])
            job.runner @?= Runner {name = Nothing, labels = ["example-large"]}
        , testCase "a REST status or conclusion the tool does not know, and completed with none, fail by name" $ do
            exploded <- editFile "job-failed.json" [] $ KeyMap.insert "status" "exploded"
            failsNaming "status: unknown value" decodeJob exploded
            stale <- editFile "job-failed.json" [] $ KeyMap.insert "conclusion" "stale"
            assertRight (parseEither decodeJob stale) >>= (@?= CompletedWith ConclusionStale) . (.progress)
            none <- editFile "job-failed.json" [] $ KeyMap.insert "conclusion" Aeson.Null
            failsNaming "conclusion" decodeJob none
        , testCase "a run at attempt 1, completed; the same run at attempt 2, in progress" $ do
            run <- decodeFile "run.json" decodeWorkflowRun
            (run.runId, run.attempt, run.workflowId) @?= (RunId 10000000200, RunAttempt 1, WorkflowId 4000001)
            run.progress @?= CompletedWith ConclusionFailure
            again <- decodeFile "run-attempt-2.json" decodeWorkflowRun
            (again.runId, again.attempt) @?= (RunId 10000000200, RunAttempt 2)
            again.progress @?= NotCompleted CheckInProgress
        , testCase "a run's jobs page: the four jobs under jobs, in order; the workflow's runs page: three, newest first" $ do
            jobs <- decodeFile "run-jobs.json" decodeRunJobsPage
            map (.name) jobs @?= map JobName ["Build (fast)", "Build (fast, p0:2)", "Build (fast, p1:2)", "check"]
            listed <- decodeFile "workflow-runs.json" decodeWorkflowRunsPage
            map (.runId) listed @?= map RunId [10000000300, 10000000290, 10000000280]
            map (.progress) listed
                @?= [CompletedWith ConclusionSuccess, CompletedWith ConclusionSuccess, CompletedWith ConclusionFailure]
        , testCase "a log: the byte order mark gone, 45 lines whole with their timestamps, the error line at 30" $ do
            held <- decodeJobLog <$> fixtureFile "github/job-log-failed.txt"
            length held.lines @?= 45
            map (T.take 5) (take 1 held.lines) @?= ["2026-"]
            held.lines !! 29 @?= "2026-12-08T08:05:40.0000000Z ##[error]Process completed with exit code 3."
            cancelled <- decodeJobLog <$> fixtureFile "github/job-log-cancelled.txt"
            length cancelled.lines @?= 20
            filter (T.isInfixOf "##[error]") cancelled.lines
                @?= ["2026-12-08T09:02:30.0000000Z ##[error]The operation was canceled."]
        , testCase "a log's carriage returns before a newline are dropped; an invalid byte reads as U+FFFD" $ do
            let decoded' = decodeJobLog "\xEF\xBB\xBF\&a\r\nb\xff\n"
            decoded'.lines @?= ["a", "b\xfffd"]
        ]


-- | The bucket every vendor value falls in, by enumeration through
-- 'bucketOf', and the REST spellings through their parsers.
buckets :: TestTree
buckets =
    testGroup
        "buckets and REST spellings"
        [ testCase "every check conclusion through bucketOf, as the Bucket haddock sorts it" $ do
            let table =
                    [ (ConclusionActionRequired, Fail)
                    , (ConclusionTimedOut, Cancel)
                    , (ConclusionCancelled, Cancel)
                    , (ConclusionFailure, Fail)
                    , (ConclusionSuccess, Pass)
                    , (ConclusionNeutral, Skipping)
                    , (ConclusionSkipped, Skipping)
                    , (ConclusionStartupFailure, Cancel)
                    , (ConclusionStale, Cancel)
                    ]
            map fst table @?= [minBound .. maxBound]
            map (checkRun . CompletedWith . fst) table @?= map snd table
        , testCase "every status short of completed is Pending; every commit status through bucketOf" $ do
            map (checkRun . NotCompleted) [minBound .. maxBound] @?= replicate 6 Pending
            let table =
                    [ (StatusExpected, Pending)
                    , (StatusError, Fail)
                    , (StatusFailure, Fail)
                    , (StatusPending, Pending)
                    , (StatusSuccess, Pass)
                    ]
            map fst table @?= [minBound .. maxBound]
            map (bucketOf . FromStatusContext . fst) table @?= map snd table
        , testCase "a red check is Fail or Cancel, a concluded one Pass, Fail or Cancel, by enumeration of Bucket" $ do
            map isRed [minBound .. maxBound] @?= [False, True, True, False, False]
            map isConcluded [minBound .. maxBound] @?= [True, True, True, False, False]
        , testCase "allPass: at least one bucket, none pending, none red; a skipping one passes" $ do
            [bucket | bucket <- [minBound .. maxBound], allPass [bucket]] @?= [Pass, Skipping]
            allPass [Pass, Skipping] @?= True
            allPass [Pass, Pending] @?= False
            allPass [Skipping, Cancel] @?= False
            allPass [] @?= False
        , testCase "a stopped conclusion is one of the Cancel bucket's four, by enumeration of CheckConclusion" $ do
            let table =
                    [ (ConclusionActionRequired, False)
                    , (ConclusionTimedOut, True)
                    , (ConclusionCancelled, True)
                    , (ConclusionFailure, False)
                    , (ConclusionSuccess, False)
                    , (ConclusionNeutral, False)
                    , (ConclusionSkipped, False)
                    , (ConclusionStartupFailure, True)
                    , (ConclusionStale, True)
                    ]
            map fst table @?= [minBound .. maxBound]
            map (isStopped . fst) table @?= map snd table
            [conclusion | conclusion <- [minBound .. maxBound], isStopped conclusion]
                @?= [conclusion | conclusion <- [minBound .. maxBound], checkRun (CompletedWith conclusion) == Cancel]
        , testCase "the REST spellings round-trip through their parsers; each is the GraphQL spelling in lowercase" $ do
            [held | held <- [minBound .. maxBound], parseCheckStatusRest (checkStatusRestName held) /= Just held]
                @?= []
            [c | c <- [minBound .. maxBound], parseCheckConclusionRest (checkConclusionRestName c) /= Just c] @?= []
            checkStatusRestName CheckInProgress @?= "in_progress"
            checkConclusionRestName ConclusionTimedOut @?= "timed_out"
            parseCheckConclusionRest "FAILURE" @?= Nothing
        ]
  where
    checkRun progress = bucketOf $ FromCheckRun CheckRunFacts {progress, job = Nothing}


commitId :: Text -> Sha
commitId = either (error . T.unpack) id . parseSha


arrayOf :: (Value -> Parser a) -> Value -> Parser [a]
arrayOf decode = Aeson.withArray "array" $ traverse decode . toList


-- | A fixture under @github/@, decoded.
decodeFile :: FilePath -> (Value -> Parser a) -> IO a
decodeFile name decode = do
    value <- assertRight . eitherDecode =<< fixtureFile ("github/" <> name)
    assertRight $ parseEither decode value


-- | A fixture under @github/@ with one object inside it (at the key path)
-- changed.
editFile :: FilePath -> [Aeson.Key] -> (Aeson.Object -> Aeson.Object) -> IO Value
editFile name keys change = do
    value <- assertRight . eitherDecode =<< fixtureFile ("github/" <> name)
    pure $ go keys value
  where
    go [] (Aeson.Object held) = Aeson.Object $ change held
    go (key : rest) (Aeson.Object held) =
        Aeson.Object $ maybe held (\inner -> KeyMap.insert key (go rest inner) held) $ KeyMap.lookup key held
    go _ other = other


-- | One thread node of a fixture, by its index under
-- @data.repository.pullRequest.reviewThreads.nodes@.
threadNode :: FilePath -> Int -> IO Aeson.Object
threadNode name index = do
    value <- assertRight . eitherDecode =<< fixtureFile ("github/" <> name)
    nodes <- assertRight $ parseEither (atData $ atPullRequest (.: "reviewThreads")) value
    case parseEither (Aeson.withObject "reviewThreads" (.: "nodes")) nodes of
        Right (Aeson.Array held) | Just (Aeson.Object node) <- toList held !? index -> pure node
        other -> assertFailure $ "no thread node " <> show index <> ": " <> show other


-- | An array fixture's first object, changed.
firstOf :: (Aeson.Object -> Aeson.Object) -> Value -> IO Value
firstOf change = \case
    Aeson.Array items -> case toList items of
        Aeson.Object held : _ -> pure $ Aeson.Object $ change held
        _ -> assertFailure "the first entry is not an object"
    _ -> assertFailure "not an array"


-- | The decoder fails, naming the fragment.
failsNaming :: (Show a) => String -> (Value -> Parser a) -> Value -> IO ()
failsNaming fragment decode value = do
    failure <- assertLeft $ parseEither decode value
    if fragment `isInfixOf` failure
        then pure ()
        else assertFailure $ "expected " <> show fragment <> " in " <> show failure
