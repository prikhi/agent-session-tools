{- | The transcript's pure decisions, under the transcript's own module
name so the suite may import the Internal modules (the fence admits a
test named under @AgentSessionTools.Transcript@): the session
reference's clauses; each channel's rule by one case per clause and
one per clause order (a user record's five clauses, an attachment's two,
an enqueue's two), each built so the facts satisfy the clause and the
one after it, so a swap changes the answer; a record without a
timestamp; the dedupe across channels within the window, at its
boundary, and never within one channel; the sort; the bounds. Then the
usage: the dedupe keeping the last record, the records left out, the
sums per model and their merge, the price by kind and its half-even
rounding at the microdollar, the rows' order; and the cents. The
variants are built whole, never by a record update: the record types
share the fields @at@ and @origin@.
-}
module AgentSessionTools.Transcript.DecisionsTest
    ( tests
    ) where

import Data.Text (Text)
import Data.Time (UTCTime, addUTCTime)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.Map.Strict qualified as Map

import AgentSessionTools.Assert (assertContains, assertLeft)
import AgentSessionTools.Build (clock, microdollars, modelName, modelPrices, tokens, transcriptPrices, turnAt)
import AgentSessionTools.Transcript.Internal.Turns
    ( attachmentTurnText
    , boundTurns
    , dedupeTurns
    , dedupeWindow
    , enqueueTurnText
    , harnessTags
    , ownersTurns
    , slashCommandTags
    , turnOf
    , userTurnText
    )
import AgentSessionTools.Transcript.Internal.Usage
    ( TokenSums (..)
    , addTokens
    , mergeSums
    , priceOf
    , pricedModels
    , tokensByModel
    )
import AgentSessionTools.Transcript.Internal.Wire
    ( AssistantData (..)
    , AttachmentData (..)
    , QueueOperationData (..)
    , Record (..)
    , UserData (..)
    )
import AgentSessionTools.Transcript.Render (centsText)
import AgentSessionTools.Transcript.Types
    ( Channel (..)
    , ModelUsage (..)
    , SessionId (..)
    , SessionRef (..)
    , Tokens (..)
    , Turn (..)
    , parseSessionRef
    )


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Transcript decisions"
        [ testGroup "the session reference" referenceTests
        , testGroup "a user record" userTests
        , testGroup "an attachment" attachmentTests
        , testGroup "a queue operation" enqueueTests
        , testGroup "a record's turn" turnTests
        , testGroup "the dedupe" dedupeTests
        , testGroup "the sort and the bounds" boundTests
        , testGroup "the usage sums" sumTests
        , testGroup "the price" priceTests
        ]


-- | 'parseSessionRef'.
referenceTests :: [TestTree]
referenceTests =
    [ testCase "an empty text is refused naming SESSION" $
        assertContains "SESSION" =<< assertLeft (parseSessionRef "")
    , testCase "a text holding a slash, or ending in .jsonl, is a path; else an id, its form unchecked" $ do
        parseSessionRef "a/b" @?= Right (ByPath "a/b")
        parseSessionRef "/srv/example/s.jsonl" @?= Right (ByPath "/srv/example/s.jsonl")
        parseSessionRef "b.jsonl" @?= Right (ByPath "b.jsonl")
        parseSessionRef "example-session" @?= Right (ById $ SessionId "example-session")
        parseSessionRef "a.json" @?= Right (ById $ SessionId "a.json")
    ]


-- | 'userTurnText', one case per clause and per clause order.
userTests :: [TestTree]
userTests =
    [ testCase "a tool result is no turn, even of human origin (the first clause before the fourth)" $
        userTurnText (userOf True False False (Just "human") (Just "x")) @?= Nothing
    , testCase "a line the harness wrote in the user's role is no turn, even of human origin (the second)" $
        userTurnText (userOf False True False (Just "human") (Just "x")) @?= Nothing
    , testCase "a compaction's summary is no turn, even of human origin (the third)" $
        userTurnText (userOf False False True (Just "human") (Just "This session is being continued")) @?= Nothing
    , testCase "a record of human origin is a turn, with its text; one of human origin with no text is none" $ do
        userTurnText (humanUser "x") @?= Just "x"
        userTurnText (userOf False False False (Just "human") Nothing) @?= Nothing
    , testCase "a record with no origin whose text opens with a slash command's tag is a turn (the fifth)" $ do
        userTurnText (plainUser "<command-name>/clear</command-name>") @?= Just "<command-name>/clear</command-name>"
        userTurnText (plainUser "<command-message>x</command-message>") @?= Just "<command-message>x</command-message>"
        slashCommandTags @?= ["<command-message>", "<command-name>"]
    , testCase "a meta record opening with a slash command's tag is no turn (the second before the fifth)" $
        userTurnText (userOf False True False Nothing (Just "<command-name>/clear</command-name>")) @?= Nothing
    , testCase "a record with no origin and a plain text, the interruption marker, or a peer's text is no turn" $ do
        userTurnText (plainUser "[Request interrupted by user]") @?= Nothing
        userTurnText (plainUser "x <command-name>/clear</command-name>") @?= Nothing
        userTurnText (userOf False False False (Just "peer") (Just "x")) @?= Nothing
    ]


-- | 'attachmentTurnText', one case per clause and per clause order.
attachmentTests :: [TestTree]
attachmentTests =
    [ testCase "a queued command of human origin is a turn, with its prompt" $
        attachmentTurnText (attachmentOf "queued_command" (Just "human") (Just "x")) @?= Just "x"
    , testCase "another attachment kind is no turn, even of human origin (the kind before the origin)" $
        attachmentTurnText (attachmentOf "total_tokens_reminder" (Just "human") (Just "x")) @?= Nothing
    , testCase "a queued command of another origin, or of none, is no turn" $ do
        attachmentTurnText (attachmentOf "queued_command" (Just "task-notification") (Just "x")) @?= Nothing
        attachmentTurnText (attachmentOf "queued_command" (Just "peer") (Just "x")) @?= Nothing
        attachmentTurnText (attachmentOf "queued_command" Nothing (Just "x")) @?= Nothing
    , testCase "a queued command of human origin with no prompt is no turn" $
        attachmentTurnText (attachmentOf "queued_command" (Just "human") Nothing) @?= Nothing
    ]


-- | 'enqueueTurnText', one case per clause and per clause order.
enqueueTests :: [TestTree]
enqueueTests =
    [ testCase "an enqueue with a plain content is a turn, with it" $
        enqueueTurnText (queueOf "enqueue" (Just "x")) @?= Just "x"
    , testCase "an enqueue opening with each of the harness's tags is no turn, by enumeration of the tags" $ do
        harnessTags @?= ["<task-notification>", "<agent-message", "<cross-session-message"]
        mapM_
            (\tag -> assertEqual (show tag) Nothing $ enqueueTurnText $ queueOf "enqueue" $ Just $ tag <> " x")
            harnessTags
    , testCase "another operation is no turn, even with a plain content (the operation before the content)" $ do
        enqueueTurnText (queueOf "dequeue" Nothing) @?= Nothing
        enqueueTurnText (queueOf "remove" (Just "x")) @?= Nothing
    , testCase "an enqueue with no content is no turn; one with a tag past its opening is a turn" $ do
        enqueueTurnText (queueOf "enqueue" Nothing) @?= Nothing
        enqueueTurnText (queueOf "enqueue" (Just "x <task-notification>")) @?= Just "x <task-notification>"
    ]


-- | 'turnOf'.
turnTests :: [TestTree]
turnTests =
    [ testCase "a record of each channel is a turn in that channel at its time; one without a timestamp is none" $ do
        turnOf (UserRecord $ humanUser "x") @?= Just (turnAt start [Typed] "x")
        turnOf (AttachmentRecord $ attachmentOf "queued_command" (Just "human") (Just "x"))
            @?= Just (turnAt start [QueuedCommand] "x")
        turnOf (QueueOperationRecord $ queueOf "enqueue" (Just "x")) @?= Just (turnAt start [QueueOperation] "x")
        turnOf (UserRecord $ humanUserAt Nothing "x") @?= Nothing
    , testCase "an assistant record and any other kind are no turn" $ do
        turnOf (assistantOf (Just "m") (Just "x") (Just $ tokens 1 1 1 1)) @?= Nothing
        turnOf (Other "mode") @?= Nothing
    ]


-- | 'dedupeTurns' over turns already in time order.
dedupeTests :: [TestTree]
dedupeTests =
    [ testCase "the same text in two channels within the window is one turn at the earliest time, both channels" $
        dedupeTurns [enqueue start "x", delivered (later 1) "x"]
            @?= [turnAt start [QueueOperation, QueuedCommand] "x"]
    , testCase "the window is inclusive: exactly two seconds apart is one turn; three seconds apart is two" $ do
        dedupeWindow @?= 2
        dedupeTurns [enqueue start "x", delivered (later 2) "x"] @?= [turnAt start [QueueOperation, QueuedCommand] "x"]
        dedupeTurns [enqueue start "x", delivered (later 3) "x"] @?= [enqueue start "x", delivered (later 3) "x"]
    , testCase "the same text twice in one channel within the window stays two turns: the dedupe is across channels" $
        dedupeTurns [typed start "x", typed (later 1) "x"] @?= [typed start "x", typed (later 1) "x"]
    , testCase "different texts within the window stay two turns" $
        dedupeTurns [enqueue start "x", delivered (later 1) "y"] @?= [enqueue start "x", delivered (later 1) "y"]
    , testCase
        "three channels within the window are one turn in time order; a fourth in a channel already seen stays"
        $ do
            dedupeTurns [enqueue start "x", delivered (later 1) "x", typed (later 1.5) "x"]
                @?= [turnAt start [QueueOperation, QueuedCommand, Typed] "x"]
            dedupeTurns [enqueue start "x", delivered (later 1) "x", enqueue (later 1.5) "x"]
                @?= [turnAt start [QueueOperation, QueuedCommand] "x", enqueue (later 1.5) "x"]
    ]


-- | 'ownersTurns' and 'boundTurns'.
boundTests :: [TestTree]
boundTests =
    [ testCase "the owner's turns come out sorted by time whatever the file order" $
        map (.at) (ownersTurns [UserRecord $ humanUserAt (Just $ later 60) "b", UserRecord $ humanUser "a"])
            @?= [start, later 60]
    , testCase "--since keeps the turns at or after its time, the boundary included" $
        boundTurns (Just $ later 600) Nothing three @?= drop 1 three
    , testCase "--last keeps the newest so many; more than there are keeps every one" $ do
        boundTurns Nothing (Just 1) three @?= drop 2 three
        boundTurns Nothing (Just 5) three @?= three
    , testCase "both together keep the newest so many of those at or after the time; neither keeps every one" $ do
        boundTurns (Just $ later 600) (Just 1) three @?= drop 2 three
        boundTurns Nothing Nothing three @?= three
    ]
  where
    three = [typed start "a", typed (later 600) "b", typed (later 1200) "c"]


-- | 'tokensByModel' and 'mergeSums'.
sumTests :: [TestTree]
sumTests =
    [ testCase "two records of one message: the last record's usage is kept, not the first's" $
        tokensByModel
            [ assistantOf (Just "m") (Just "x") (Just $ tokens 10 500 8000 4)
            , assistantOf (Just "m") (Just "x") (Just $ tokens 10 500 8000 348)
            ]
            @?= TokenSums {byModel = Map.fromList [(modelName "x", tokens 10 500 8000 348)], withoutUsage = 0}
    , testCase "a record without a usage, an id or a model is counted, not summed; another kind is neither" $ do
        tokensByModel [assistantOf (Just "m") (Just "x") Nothing] @?= TokenSums {byModel = Map.empty, withoutUsage = 1}
        tokensByModel [assistantOf Nothing (Just "x") (Just $ tokens 1 1 1 1)]
            @?= TokenSums {byModel = Map.empty, withoutUsage = 1}
        tokensByModel [assistantOf (Just "m") Nothing (Just $ tokens 1 1 1 1)]
            @?= TokenSums {byModel = Map.empty, withoutUsage = 1}
        tokensByModel [UserRecord $ humanUser "x", Other "mode"] @?= TokenSums {byModel = Map.empty, withoutUsage = 0}
    , testCase "two messages of one model are summed; two models are two entries" $
        tokensByModel
            [ assistantOf (Just "m") (Just "x") (Just $ tokens 1 2 3 4)
            , assistantOf (Just "n") (Just "x") (Just $ tokens 10 20 30 40)
            , assistantOf (Just "o") (Just "y") (Just $ tokens 100 200 300 400)
            ]
            @?= TokenSums
                { byModel = Map.fromList [(modelName "x", tokens 11 22 33 44), (modelName "y", tokens 100 200 300 400)]
                , withoutUsage = 0
                }
    , testCase "the merge sums each model across the files" $
        mergeSums
            [ Map.fromList [(modelName "x", tokens 100 0 0 0)]
            , Map.fromList [(modelName "x", tokens 10 0 0 0), (modelName "y", tokens 1 0 0 0)]
            ]
            @?= Map.fromList [(modelName "x", tokens 110 0 0 0), (modelName "y", tokens 1 0 0 0)]
    , testCase "two counts add by kind" $
        addTokens (tokens 1 2 3 4) (tokens 10 20 30 40) @?= tokens 11 22 33 44
    ]


-- | 'priceOf', 'pricedModels' and 'centsText'.
priceTests :: [TestTree]
priceTests =
    [ testCase "1,234,567 input tokens at 3 USD per million are 3.703701 USD" $
        priceOf (Map.fromList [(modelName "x", modelPrices 3 0 0 0)]) (modelName "x") (tokens 1234567 0 0 0)
            @?= Just (microdollars 3703701)
    , testCase "each kind is priced at its own price: a million of one kind at prices 1, 2, 3 and 4" $ do
        let prices = Map.fromList [(modelName "x", modelPrices 1 2 3 4)]
        priceOf prices (modelName "x") (tokens 1000000 0 0 0) @?= Just (microdollars 1000000)
        priceOf prices (modelName "x") (tokens 0 1000000 0 0) @?= Just (microdollars 2000000)
        priceOf prices (modelName "x") (tokens 0 0 1000000 0) @?= Just (microdollars 3000000)
        priceOf prices (modelName "x") (tokens 0 0 0 1000000) @?= Just (microdollars 4000000)
    , testCase
        "the rounding is half-even at the microdollar: a half to 0, one and a half to 2, two and a half to 2"
        $ do
            let prices = Map.fromList [(modelName "x", modelPrices 0.5 0 0 0)]
            priceOf prices (modelName "x") (tokens 1 0 0 0) @?= Just (microdollars 0)
            priceOf prices (modelName "x") (tokens 3 0 0 0) @?= Just (microdollars 2)
            priceOf prices (modelName "x") (tokens 5 0 0 0) @?= Just (microdollars 2)
    , testCase "a model with no price row has no cost" $
        priceOf transcriptPrices (modelName "<synthetic>") (tokens 0 0 0 0) @?= Nothing
    , testCase "the rows come in model name order, each priced" $
        map
            (.model)
            (pricedModels transcriptPrices unordered)
            @?= [modelName "x", modelName "y"]
    , testCase "the cents are half-even from the microdollar, two places always" $ do
        centsText (microdollars 3702701) @?= "3.70"
        centsText (microdollars 45000) @?= "0.04"
        centsText (microdollars 55000) @?= "0.06"
        centsText (microdollars 15000) @?= "0.02"
        centsText (microdollars 0) @?= "0.00"
        centsText (microdollars 12345000) @?= "12.34"
    ]
  where
    unordered = Map.fromList [(modelName "y", tokens 1 0 0 0), (modelName "x", tokens 1 0 0 0)]


-- | A user record at 'start': whether a tool result, whether a line the
-- harness wrote in the user's role, whether a compaction's summary; its
-- origin and its text.
userOf :: Bool -> Bool -> Bool -> Maybe Text -> Maybe Text -> UserData
userOf isToolResult isMeta isCompactSummary origin text =
    UserData {at = Just start, isMeta, isCompactSummary, isToolResult, origin, text}


-- | A user record of human origin with the text, at 'start'.
humanUser :: Text -> UserData
humanUser = humanUserAt (Just start)


-- | A user record of human origin with the text, at the time, or with
-- none.
humanUserAt :: Maybe UTCTime -> Text -> UserData
humanUserAt at text =
    UserData
        { at
        , isMeta = False
        , isCompactSummary = False
        , isToolResult = False
        , origin = Just "human"
        , text = Just text
        }


-- | A user record with no origin and the text, at 'start'.
plainUser :: Text -> UserData
plainUser text = userOf False False False Nothing (Just text)


-- | An attachment of the kind, origin and prompt, at 'start'.
attachmentOf :: Text -> Maybe Text -> Maybe Text -> AttachmentData
attachmentOf kind origin prompt = AttachmentData {at = Just start, kind, origin, prompt}


-- | A queue operation with the content, at 'start'.
queueOf :: Text -> Maybe Text -> QueueOperationData
queueOf operation content = QueueOperationData {at = Just start, operation, content}


-- | An assistant record with the message id, the model and the usage.
assistantOf :: Maybe Text -> Maybe Text -> Maybe Tokens -> Record
assistantOf messageId model usage =
    AssistantRecord AssistantData {at = Just start, messageId, model = modelName <$> model, usage}


-- | A turn as typed, at the time.
typed :: UTCTime -> Text -> Turn
typed at = turnAt at [Typed]


-- | A turn as an enqueue, at the time.
enqueue :: UTCTime -> Text -> Turn
enqueue at = turnAt at [QueueOperation]


-- | A turn as a queued command delivered, at the time.
delivered :: UTCTime -> Text -> Turn
delivered at = turnAt at [QueuedCommand]


-- | 09:00:00 on the builders' day.
start :: UTCTime
start = clock 9 0 0


-- | So many seconds after 'start'.
later :: Double -> UTCTime
later seconds = addUTCTime (realToFrac seconds) start
