{- | The transcript's pure decisions, under the transcript's own module
name so the suite may import the Internal modules (the fence admits a
test named under @AgentSessionTools.Transcript@): the session
reference's clauses and the path rules' examples; each channel's rule
by one case per clause, and one per clause order where a swap would
change the answer (of the user rule's five clauses only the compaction
clause before the human clause is observable, through a compact summary
built with a human origin, a record the harness has not been seen to
write; the tool-result, meta and slash clauses answer the same in
either order, as do the attachment's two and the enqueue's two, which
both answer 'Nothing'); a record's turn with its role in a queued
message; a channel's word and JSON form; one turn per message across
channels (an attachment within the window and at its boundary in either
order, a user record delivered as the next turn however long after and
to the latest earlier enqueue, never within one channel, the text
compared exact, every kept turn searched, each role's partner by
enumeration against each channel); the sort; the flags' cut. Then the
usage: each message counted once with the last record's usage, the
records left out, the one-hour tier summed, the sums per model and
their merge, the price by kind and its half-even rounding at the
microdollar, the rows' order. The variants are built whole, never by a
record update: the record types share the fields @at@ and @origin@.
-}
module AgentSessionTools.Transcript.DecisionsTest
    ( tests
    ) where

import Data.Aeson (toJSON)
import Data.Text (Text)
import Data.Time (UTCTime, addUTCTime)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.Map.Strict qualified as Map

import AgentSessionTools.Assert (assertContains, assertLeft)
import AgentSessionTools.Build (clock, microdollars, modelName, modelPrices, tokens, transcriptPrices, turnAt)
import AgentSessionTools.Transcript.Internal.Turns
    ( Candidate (..)
    , QueueRole (..)
    , attachmentTurnText
    , boundTurns
    , enqueueTurnText
    , harnessTags
    , oneTurnPerMessage
    , sameMessageWindow
    , slashCommandTags
    , turnOf
    , userTurnText
    , usersTurns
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
    , MessageId (..)
    , QueueOperationData (..)
    , Record (..)
    , UserData (..)
    )
import AgentSessionTools.Transcript.Types
    ( Channel (..)
    , ModelUsage (..)
    , SessionId (..)
    , SessionRef (..)
    , Tokens (..)
    , Turn (..)
    , TurnCount (..)
    , channelWord
    , metaFileOf
    , parseSessionRef
    , sessionFileName
    , sessionIdOf
    , subagentsDirOf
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
        , testGroup "a channel's word" channelTests
        , testGroup "one turn per message" joinTests
        , testGroup "the sort and the flags" boundTests
        , testGroup "the usage sums" sumTests
        , testGroup "the price" priceTests
        ]


-- | 'parseSessionRef', and the path rules beside 'SessionRef'.
referenceTests :: [TestTree]
referenceTests =
    [ testCase "the path rules: the jsonl's name, the subagents dir, the meta file, the id from a path or as named" $ do
        sessionFileName (SessionId "s") @?= "s.jsonl"
        subagentsDirOf "/p/d/s.jsonl" @?= "/p/d/s/subagents"
        metaFileOf "/p/d/s/subagents/agent-1.jsonl" @?= "/p/d/s/subagents/agent-1.meta.json"
        sessionIdOf (ById $ SessionId "s") @?= SessionId "s"
        sessionIdOf (ByPath "/p/d/s.jsonl") @?= SessionId "s"
    , testCase "an empty text is refused naming SESSION" $
        assertContains "SESSION" =<< assertLeft (parseSessionRef "")
    , testCase "a text holding a slash, or ending in .jsonl, is a path; else an id, its form unchecked" $ do
        parseSessionRef "a/b" @?= Right (ByPath "a/b")
        parseSessionRef "/srv/example/s.jsonl" @?= Right (ByPath "/srv/example/s.jsonl")
        parseSessionRef "b.jsonl" @?= Right (ByPath "b.jsonl")
        parseSessionRef "example-session" @?= Right (ById $ SessionId "example-session")
        parseSessionRef "a.json" @?= Right (ById $ SessionId "a.json")
    , testCase "a text holding .jsonl without ending in it is an id: the rule is the suffix" $
        parseSessionRef "a.jsonl.bak" @?= Right (ById $ SessionId "a.jsonl.bak")
    ]


-- | 'userTurnText', one case per clause: a tool result is not a turn;
-- a line the harness wrote in the user's role (meta) is not; a
-- compaction's summary is not; one of human origin is; one opening
-- with a slash command's tag is. And the one observable order, the
-- summary clause before the human clause.
userTests :: [TestTree]
userTests =
    [ testCase "a tool result is no turn, even of human origin" $
        userTurnText (toolResultUser (Just "human") "x") @?= Nothing
    , testCase "a line the harness wrote in the user's role is no turn, even of human origin" $
        userTurnText (metaUser (Just "human") "x") @?= Nothing
    , testCase "a compaction's summary is no turn, even of human origin (the summary clause before the human clause)" $
        userTurnText (summaryUser (Just "human") "x") @?= Nothing
    , testCase "a record of human origin is a turn, with its text; one of human origin with no text is none" $ do
        userTurnText (humanUser "x") @?= Just "x"
        userTurnText (userOf False False False (Just "human") Nothing) @?= Nothing
    , testCase "a record with no origin whose text opens with a slash command's tag is a turn" $ do
        userTurnText (plainUser "<command-name>/clear</command-name>") @?= Just "<command-name>/clear</command-name>"
        userTurnText (plainUser "<command-message>x</command-message>") @?= Just "<command-message>x</command-message>"
        slashCommandTags @?= ["<command-message>", "<command-name>"]
    , testCase "a line the harness wrote in the user's role opening with a slash command's tag is no turn" $
        userTurnText (metaUser Nothing "<command-name>/clear</command-name>") @?= Nothing
    , testCase
        "no origin with a tag past the text's opening, the interruption marker, or a peer's text: no turn"
        $ do
            userTurnText (plainUser "[Request interrupted by user]") @?= Nothing
            userTurnText (plainUser "x <command-name>/clear</command-name>") @?= Nothing
            userTurnText (userOf False False False (Just "peer") (Just "x")) @?= Nothing
    ]


-- | 'attachmentTurnText', one case per clause (its two refusing clauses
-- answer the same in either order).
attachmentTests :: [TestTree]
attachmentTests =
    [ testCase "a queued command of human origin is a turn, with its prompt" $
        attachmentTurnText (attachmentOf "queued_command" (Just "human") (Just "x")) @?= Just "x"
    , testCase "another attachment kind is no turn, even of human origin" $
        attachmentTurnText (attachmentOf "total_tokens_reminder" (Just "human") (Just "x")) @?= Nothing
    , testCase "a queued command of another origin, or of none, is no turn" $ do
        attachmentTurnText (attachmentOf "queued_command" (Just "task-notification") (Just "x")) @?= Nothing
        attachmentTurnText (attachmentOf "queued_command" (Just "peer") (Just "x")) @?= Nothing
        attachmentTurnText (attachmentOf "queued_command" Nothing (Just "x")) @?= Nothing
    , testCase "a queued command of human origin with no prompt is no turn" $
        attachmentTurnText (attachmentOf "queued_command" (Just "human") Nothing) @?= Nothing
    ]


-- | 'enqueueTurnText', one case per clause (its two refusing clauses
-- answer the same in either order).
enqueueTests :: [TestTree]
enqueueTests =
    [ testCase "an enqueue with a plain content is a turn, with it" $
        enqueueTurnText (queueOf "enqueue" (Just "x")) @?= Just "x"
    , testCase
        "an enqueue opening with each harness tag is no turn, by enumeration; two tags end before an attribute"
        $ do
            harnessTags @?= ["<task-notification>", "<agent-message", "<cross-session-message"]
            mapM_
                (\tag -> assertEqual (show tag) Nothing $ enqueueTurnText $ queueOf "enqueue" $ Just $ tag <> " x")
                harnessTags
            enqueueTurnText (queueOf "enqueue" (Just "<agent-message from=\"agent-1\">x</agent-message>")) @?= Nothing
    , testCase "another operation is no turn, even with a plain content" $ do
        enqueueTurnText (queueOf "dequeue" Nothing) @?= Nothing
        enqueueTurnText (queueOf "remove" (Just "x")) @?= Nothing
    , testCase "an enqueue with no content is no turn; one with a tag past its opening is a turn" $ do
        enqueueTurnText (queueOf "enqueue" Nothing) @?= Nothing
        enqueueTurnText (queueOf "enqueue" (Just "x <task-notification>")) @?= Just "x <task-notification>"
    ]


-- | 'turnOf'.
turnTests :: [TestTree]
turnTests =
    [ testCase "a record of each channel is a turn in that channel at its time, with its role in a queued message" $ do
        turnOf (UserRecord $ humanUser "x") @?= Just (Candidate (turnAt start [Typed] "x") NotQueued)
        turnOf (UserRecord $ (humanUser "x") {promptSource = Just "typed"})
            @?= Just (Candidate (turnAt start [Typed] "x") NotQueued)
        turnOf (UserRecord $ queuedUser "x") @?= Just (Candidate (turnAt start [Typed] "x") DeliveredAsTurn)
        turnOf (AttachmentRecord $ attachmentOf "queued_command" (Just "human") (Just "x"))
            @?= Just (Candidate (turnAt start [QueuedCommand] "x") DeliveredAsAttachment)
        turnOf (QueueOperationRecord $ queueOf "enqueue" (Just "x"))
            @?= Just (Candidate (turnAt start [QueueOperation] "x") Enqueued)
    , testCase "a record without a timestamp is no turn" $
        turnOf (UserRecord $ humanUserAt Nothing "x") @?= Nothing
    , testCase "an assistant record and any other kind are no turn" $ do
        turnOf (assistantOf (Just "msg_1") (Just "model-x") (Just $ tokens 1 1 1 1)) @?= Nothing
        turnOf (Other "mode") @?= Nothing
    ]


-- | 'channelWord' and the JSON form, by enumeration of 'Channel'.
channelTests :: [TestTree]
channelTests =
    [ testCase "each channel's word is the harness's own: user, queued_command, enqueue, by enumeration" $
        map channelWord [minBound .. maxBound] @?= ["user", "queued_command", "enqueue"]
    , testCase "a channel's JSON form is its word, so --json and the text form agree, by enumeration" $
        map toJSON [minBound .. maxBound :: Channel] @?= map (toJSON . channelWord) [minBound .. maxBound]
    ]


-- | 'oneTurnPerMessage' over candidates already in time order.
joinTests :: [TestTree]
joinTests =
    [ testCase
        "an attachment of equal text within the window joins its enqueue: one turn at the earliest time, both channels"
        $ oneTurnPerMessage [enqueue start "x", attached (later 1) "x"]
            @?= [turnAt start [QueueOperation, QueuedCommand] "x"]
    , testCase "the attachment's window is inclusive: exactly two seconds apart is one turn; three apart is two" $ do
        sameMessageWindow @?= 2
        oneTurnPerMessage [enqueue start "x", attached (later 2) "x"]
            @?= [turnAt start [QueueOperation, QueuedCommand] "x"]
        oneTurnPerMessage [enqueue start "x", attached (later 3) "x"]
            @?= [turnAt start [QueueOperation] "x", turnAt (later 3) [QueuedCommand] "x"]
    , testCase "an enqueue written a moment after its attachment joins it too: the attachment pair is order-free" $ do
        oneTurnPerMessage [attached start "x", enqueue (later 0.5) "x"]
            @?= [turnAt start [QueuedCommand, QueueOperation] "x"]
        oneTurnPerMessage [attached start "x", enqueue (later 3) "x"]
            @?= [turnAt start [QueuedCommand] "x", turnAt (later 3) [QueueOperation] "x"]
    , testCase "a user record delivered as the next turn joins its enqueue however long after: sixty seconds is one" $
        oneTurnPerMessage [enqueue start "x", queued (later 60) "x"] @?= [turnAt start [QueueOperation, Typed] "x"]
    , testCase "the attachment pair's boundary holds attachment-first too: an enqueue exactly two seconds after joins" $
        oneTurnPerMessage [attached start "x", enqueue (later 2) "x"]
            @?= [turnAt start [QueuedCommand, QueueOperation] "x"]
    , testCase "a user record the user typed never joins, even with an enqueue's text one second before" $
        oneTurnPerMessage [enqueue start "x", typed (later 1) "x"]
            @?= [turnAt start [QueueOperation] "x", turnAt (later 1) [Typed] "x"]
    , testCase
        "a queued user record joins only an enqueue; after an attachment or a typed record it is its own turn"
        $ do
            oneTurnPerMessage [attached start "x", queued (later 60) "x"]
                @?= [turnAt start [QueuedCommand] "x", turnAt (later 60) [Typed] "x"]
            oneTurnPerMessage [typed start "x", queued (later 60) "x"]
                @?= [turnAt start [Typed] "x", turnAt (later 60) [Typed] "x"]
    , testCase "a user record the queue delivered joins the latest earlier enqueue of its text, not the earliest" $
        oneTurnPerMessage [enqueue start "x", enqueue (later 1) "x", queued (later 60) "x"]
            @?= [turnAt start [QueueOperation] "x", turnAt (later 1) [QueueOperation, Typed] "x"]
    , testCase "each role's partner, by enumeration of QueueRole against each kept channel: three pairs join" $
        [ (role, channel)
        | role <- [minBound .. maxBound]
        , channel <- [minBound .. maxBound]
        , joinsEarlier role channel
        ]
            @?= [(Enqueued, QueuedCommand), (DeliveredAsTurn, QueueOperation), (DeliveredAsAttachment, QueueOperation)]
    , testCase "the same text twice in one channel within the window stays two turns: the join is across channels" $
        oneTurnPerMessage [enqueue start "x", enqueue (later 1) "x"]
            @?= [turnAt start [QueueOperation] "x", turnAt (later 1) [QueueOperation] "x"]
    , testCase "different texts within the window stay two turns: by a letter, a space or case" $ do
        oneTurnPerMessage [enqueue start "x", attached (later 1) "y"]
            @?= [turnAt start [QueueOperation] "x", turnAt (later 1) [QueuedCommand] "y"]
        oneTurnPerMessage [enqueue start "x", attached (later 1) "x "]
            @?= [turnAt start [QueueOperation] "x", turnAt (later 1) [QueuedCommand] "x "]
        oneTurnPerMessage [enqueue start "x", attached (later 1) "X"]
            @?= [turnAt start [QueueOperation] "x", turnAt (later 1) [QueuedCommand] "X"]
    , testCase "every kept turn is searched: a second message between an enqueue and its delivery does not hide it" $
        oneTurnPerMessage [enqueue start "x", enqueue (later 0.5) "y", attached (later 1) "x"]
            @?= [turnAt start [QueueOperation, QueuedCommand] "x", turnAt (later 0.5) [QueueOperation] "y"]
    , testCase "three channels are one turn in time order; a third, in a channel already seen, stays its own turn" $ do
        oneTurnPerMessage [enqueue start "x", attached (later 1) "x", queued (later 60) "x"]
            @?= [turnAt start [QueueOperation, QueuedCommand, Typed] "x"]
        oneTurnPerMessage [enqueue start "x", attached (later 1) "x", enqueue (later 1.5) "x"]
            @?= [turnAt start [QueueOperation, QueuedCommand] "x", turnAt (later 1.5) [QueueOperation] "x"]
    ]
  where
    -- Whether a record of the role, one second after a kept turn of the
    -- same text in the channel, joins it (one turn comes out, not two).
    joinsEarlier role channel =
        length (oneTurnPerMessage [Candidate (turnAt start [channel] "x") NotQueued, inRole role (later 1) "x"]) == 1
    inRole role at text = Candidate (turnAt at [channelOf role] text) role
    channelOf = \case
        NotQueued -> Typed
        Enqueued -> QueueOperation
        DeliveredAsTurn -> Typed
        DeliveredAsAttachment -> QueuedCommand


-- | 'usersTurns' and 'boundTurns'.
boundTests :: [TestTree]
boundTests =
    [ testCase "the user's turns come out sorted by time whatever the file order" $
        map (.at) (usersTurns [UserRecord $ humanUserAt (Just $ later 60) "b", UserRecord $ humanUser "a"])
            @?= [start, later 60]
    , testCase "--since keeps the turns at or after its time, the boundary included" $
        boundTurns (Just $ later 600) Nothing three @?= drop 1 three
    , testCase "--last keeps the newest so many; more than there are keeps every one" $ do
        boundTurns Nothing (Just $ TurnCount 1) three @?= drop 2 three
        boundTurns Nothing (Just $ TurnCount 5) three @?= three
    , testCase "both together keep the newest so many of those at or after the time; neither keeps every one" $ do
        boundTurns (Just $ later 600) (Just $ TurnCount 1) three @?= drop 2 three
        boundTurns Nothing Nothing three @?= three
    ]
  where
    three = [turnAt start [Typed] "a", turnAt (later 600) [Typed] "b", turnAt (later 1200) [Typed] "c"]


-- | 'tokensByModel' and 'mergeSums'.
sumTests :: [TestTree]
sumTests =
    [ testCase "two records of one message: the last record's usage is kept, not the first's" $
        tokensByModel
            [ assistantOf (Just "msg_1") (Just "model-x") (Just $ tokens 10 500 8000 4)
            , assistantOf (Just "msg_1") (Just "model-x") (Just $ tokens 10 500 8000 348)
            ]
            @?= sums [(modelName "model-x", tokens 10 500 8000 348)] 0 0
    , testCase "the last record is kept even when its output is the smaller: the rule is the last, not the largest" $
        tokensByModel
            [ assistantOf (Just "msg_1") (Just "model-x") (Just $ tokens 10 500 8000 348)
            , assistantOf (Just "msg_1") (Just "model-x") (Just $ tokens 10 500 8000 4)
            ]
            @?= sums [(modelName "model-x", tokens 10 500 8000 4)] 0 0
    , testCase "a record without a usage, an id or a model is left out, not summed; every other kind is neither" $ do
        tokensByModel [assistantOf (Just "msg_1") (Just "model-x") Nothing] @?= sums [] 1 0
        tokensByModel [assistantOf Nothing (Just "model-x") (Just $ tokens 1 1 1 1)] @?= sums [] 1 0
        tokensByModel [assistantOf (Just "msg_1") Nothing (Just $ tokens 1 1 1 1)] @?= sums [] 1 0
        tokensByModel
            [ UserRecord $ humanUser "x"
            , AttachmentRecord $ attachmentOf "queued_command" (Just "human") (Just "x")
            , QueueOperationRecord $ queueOf "enqueue" (Just "x")
            , Other "mode"
            ]
            @?= sums [] 0 0
    , testCase "two messages of one model are summed; two models are two entries" $
        tokensByModel
            [ assistantOf (Just "msg_1") (Just "model-x") (Just $ tokens 1 2 3 4)
            , assistantOf (Just "msg_2") (Just "model-x") (Just $ tokens 10 20 30 40)
            , assistantOf (Just "msg_3") (Just "model-y") (Just $ tokens 100 200 300 400)
            ]
            @?= sums [(modelName "model-x", tokens 11 22 33 44), (modelName "model-y", tokens 100 200 300 400)] 0 0
    , testCase "the one-hour tier is summed over the messages, each counted once with its last record's count" $
        tokensByModel
            [ assistantWithTier "msg_1" 5
            , assistantWithTier "msg_1" 7
            , assistantWithTier "msg_2" 3
            ]
            @?= sums [(modelName "model-x", tokens 2 2 2 2)] 0 10
    , testCase "the merge sums each model across the files, and adds up the left out and the one-hour tier" $
        mergeSums
            [ sums [(modelName "model-x", tokens 100 0 0 0)] 1 300
            , sums [(modelName "model-x", tokens 10 0 0 0), (modelName "model-y", tokens 1 0 0 0)] 0 40
            ]
            @?= sums [(modelName "model-x", tokens 110 0 0 0), (modelName "model-y", tokens 1 0 0 0)] 1 340
    , testCase "two counts add by kind" $
        addTokens (tokens 1 2 3 4) (tokens 10 20 30 40) @?= tokens 11 22 33 44
    ]
  where
    -- The sums of the rows, with the count left out and the one-hour
    -- tier's count, in that order.
    sums rows leftOut cacheWriteOneHour = TokenSums {byModel = Map.fromList rows, leftOut, cacheWriteOneHour}


-- | 'priceOf' and 'pricedModels'.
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
    , testCase "the rounding is once over the sum, not per kind: two halves of a microdollar make one, not zero" $
        priceOf (Map.fromList [(modelName "x", modelPrices 0.5 0 0 0.5)]) (modelName "x") (tokens 1 0 0 1)
            @?= Just (microdollars 1)
    , testCase "a model with tokens and no price row has no cost" $
        priceOf transcriptPrices (modelName "claude-example-mini") (tokens 1 0 0 0) @?= Nothing
    , testCase "a model with no tokens at all costs 0, with a price row or without one (the synthetic's zeros)" $ do
        priceOf transcriptPrices (modelName "<synthetic>") (tokens 0 0 0 0) @?= Just (microdollars 0)
        priceOf transcriptPrices (modelName "claude-example-5") (tokens 0 0 0 0) @?= Just (microdollars 0)
    , testCase "the rows come in model name order, each priced at its own row" $ do
        let prices = Map.fromList [(modelName "x", modelPrices 1 0 0 0), (modelName "y", modelPrices 2 0 0 0)]
        map (\row -> (row.model, row.cost)) (pricedModels prices unordered)
            @?= [(modelName "x", Just $ microdollars 1), (modelName "y", Just $ microdollars 2)]
    ]
  where
    unordered = Map.fromList [(modelName "y", tokens 1 0 0 0), (modelName "x", tokens 1 0 0 0)]


-- | A user record at 'start': whether a tool result, whether a line the
-- harness wrote in the user's role, whether a compaction's summary; its
-- origin and its text; no @promptSource@.
userOf :: Bool -> Bool -> Bool -> Maybe Text -> Maybe Text -> UserData
userOf isToolResult isMeta isCompactSummary origin text =
    UserData {at = Just start, isMeta, isCompactSummary, isToolResult, origin, promptSource = Nothing, text}


-- | A tool result's user record with the origin and the text, at 'start'.
toolResultUser :: Maybe Text -> Text -> UserData
toolResultUser origin text = userOf True False False origin (Just text)


-- | A line the harness wrote in the user's role (meta) with the origin
-- and the text, at 'start'.
metaUser :: Maybe Text -> Text -> UserData
metaUser origin text = userOf False True False origin (Just text)


-- | A compaction's summary with the origin and the text, at 'start'.
summaryUser :: Maybe Text -> Text -> UserData
summaryUser origin text = userOf False False True origin (Just text)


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
        , promptSource = Nothing
        , text = Just text
        }


-- | A user record of human origin written as the queue delivered it
-- (@promptSource@ @queued@), with the text, at 'start'.
queuedUser :: Text -> UserData
queuedUser text =
    UserData
        { at = Just start
        , isMeta = False
        , isCompactSummary = False
        , isToolResult = False
        , origin = Just "human"
        , promptSource = Just "queued"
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


-- | An assistant record with the message id, the model and the usage,
-- and no one-hour tier.
assistantOf :: Maybe Text -> Maybe Text -> Maybe Tokens -> Record
assistantOf messageId model usage =
    AssistantRecord
        AssistantData
            { at = Just start
            , messageId = MessageId <$> messageId
            , model = modelName <$> model
            , usage
            , cacheWriteOneHour = 0
            }


-- | An assistant record of the message id and model @model-x@ with a
-- usage of ones and the one-hour tier's count.
assistantWithTier :: Text -> Int -> Record
assistantWithTier messageId cacheWriteOneHour =
    AssistantRecord
        AssistantData
            { at = Just start
            , messageId = Just $ MessageId messageId
            , model = Just $ modelName "model-x"
            , usage = Just $ tokens 1 1 1 1
            , cacheWriteOneHour
            }


-- | A turn the user typed, at the time: its message's only record.
typed :: UTCTime -> Text -> Candidate
typed at text = Candidate (turnAt at [Typed] text) NotQueued


-- | A queued message delivered as the next user turn, at the time.
queued :: UTCTime -> Text -> Candidate
queued at text = Candidate (turnAt at [Typed] text) DeliveredAsTurn


-- | An enqueue, at the time: the message as it entered the queue.
enqueue :: UTCTime -> Text -> Candidate
enqueue at text = Candidate (turnAt at [QueueOperation] text) Enqueued


-- | A queued message delivered as an attachment, at the time.
attached :: UTCTime -> Text -> Candidate
attached at text = Candidate (turnAt at [QueuedCommand] text) DeliveredAsAttachment


-- | 09:00:00 on 'clock''s day, 2026-12-08.
start :: UTCTime
start = clock 9 0 0


-- | So many seconds after 'start'.
later :: Double -> UTCTime
later seconds = addUTCTime (realToFrac seconds) start
