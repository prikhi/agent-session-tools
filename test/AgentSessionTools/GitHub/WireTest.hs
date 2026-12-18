{- | Decoding GitHub's replies (recorded from public reads and made
neutral, in @test/fixtures/github/@) and encoding what the tool sends it:
each decoder on its fixture, each refusal beside an edited copy of the
fixture that passes (the positive control: the same case made valid,
proving the check can pass); and the conversation read's reply, composed
from the activity decoders, with the sort its conversation gets.
-}
module AgentSessionTools.GitHub.WireTest
    ( tests
    ) where

import Data.Aeson (Value, eitherDecode, object, (.=))
import Data.Aeson.Types (Parser, parseEither)
import Data.Foldable (toList)
import Data.List (isInfixOf, sort)
import Data.Text (Text)
import Data.Time (UTCTime (..), fromGregorian)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertFailure, testCase, (@?=))

import Data.Aeson qualified as Aeson
import Data.Aeson.KeyMap qualified as KeyMap
import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertLeft, assertRight)
import AgentSessionTools.Build (branch, comment, fullSha, login, review, thread, utc)
import AgentSessionTools.Fixture (atData, fixtureFile)
import AgentSessionTools.GitHub.Activity (Comment (..), Conversation (..), Review (..), ReviewThread (..))
import AgentSessionTools.GitHub.Internal.Http.Paging (Connection (..))
import AgentSessionTools.GitHub.Internal.Wire
    ( SearchPage (..)
    , decodeNodeId
    , decodePull
    , decodePullFile
    , decodePullSummary
    , decodeReadyAnswer
    , decodeSearchPage
    , encodeNewPull
    , readyMutation
    )
import AgentSessionTools.GitHub.Internal.Wire.Conversation
    ( ConversationReply (..)
    , conversationOf
    , decodeConversationReply
    )
import AgentSessionTools.GitHub.Pull
    ( FileStatus (..)
    , NewPull (..)
    , PullFile (..)
    , PullHead (..)
    , PullRequest (..)
    , PullState (..)
    , PullSummary (..)
    , fileStatusName
    , parseFileStatus
    )
import AgentSessionTools.GitHub.Types
    ( LineRef (..)
    , LineStanding (..)
    , MergeableState (..)
    , Path (..)
    , PullNumber (..)
    , Readiness (..)
    , ReviewState (..)
    , Sha
    , ThreadResolution (..)
    , Url (..)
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
        , testCase "the node id, which the ready mutation takes" $
            decodeFile "pull-draft.json" decodeNodeId >>= (@?= "NODE_c172bd1550")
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
        [ testCase "each file's path and status" $ do
            got <- decodeFile "pull-files.json" $ arrayOf decodePullFile
            got
                @?= [ PullFile {path = Path "src/Example/Added.hs", status = FileAdded}
                    , PullFile {path = Path "src/Example/Changed.hs", status = FileModified}
                    , PullFile {path = Path "src/Example/Moved.hs", status = FileRenamed}
                    ]
        , testCase "every status round-trips through the vendor's spelling; an unknown one fails by name" $ do
            [status | status <- [minBound .. maxBound], parseFileStatus (fileStatusName status) /= Just status] @?= []
            exploded <- editFile "pull-files.json" [] id >>= firstOf (KeyMap.insert "status" "exploded")
            failsNaming "status: unknown value" decodePullFile exploded
        ]


writes :: TestTree
writes =
    testGroup
        "writes"
        [ testCase "a new pull request: the head branch of the same repository, the base, the title and body, the draft flag" $ do
            let new readiness = NewPull {head = branch "topic", base = branch "main", title = "T", body = "B", readiness}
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
        ]


-- | The conversation reply: its three connections, the sort its
-- conversation gets, a missing connection refused by name; the fixtures
-- are the activity captures with the timeline and the checks (the
-- @commits@ object) removed.
conversation :: TestTree
conversation =
    testGroup
        "the conversation reply"
        [ testCase "the three connections on one page each: six comments, nineteen reviews, six threads" $ do
            reply <- decodeFile "conversation.json" $ atData decodeConversationReply
            (reply.comments.totalCount, reply.comments.hasNextPage, length reply.comments.nodes) @?= (6, False, 6)
            (reply.reviews.totalCount, reply.reviews.hasNextPage, length reply.reviews.nodes) @?= (19, False, 19)
            (reply.reviewThreads.totalCount, length reply.reviewThreads.nodes) @?= (6, 6)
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
