{- | The @transcript@ commands on the fakes, through their public surface
alone (the pure decisions are "AgentSessionTools.Transcript.DecisionsTest"
and the decoders "AgentSessionTools.Transcript.WireTest", both inside
the fence). The world's disk holds the fixtures under
@test/fixtures/transcript/@ as the harness lays a session out:

- the session's jsonl in a directory beneath the fake projects dir;
- a second directory beneath it, sorted before that one, holding
  another session (so the search by id passes a directory without the
  session);
- the subagents dir beside the jsonl with an old-form subagent file (as
  harness 2.1.220 wrote them: one message whose usage drifts from a
  stream-start record, output 4, to its final one, output 348) with its
  meta file, and a new-form subagent file (as 2.1.337 writes them: its
  brief's @origin.kind@ is @coordinator@, a key no decoder reads yet;
  its one message holds 40 one-hour cache-write tokens) with no meta.

The fixtures' derivation: the harness's hooks page documents a
transcript's location (@transcript_path@, a jsonl under the projects
dir, "written asynchronously and may lag": <https://code.claude.com/docs/en/hooks>,
Common input fields) and no page documents the record shapes, and a
real transcript holds private text, so the fixtures were written, never
captured, from reading real transcripts: the record kinds, each kind's
keys and shapes, and the three channels' field combinations are kept,
and every value is neutral (@example-session@, @example-branch@,
@/srv/example/...@, small counts); an id a record names but no line
carries (@uuid-0006@, @uuid-0023@, @uuid-0025@) is kept as the harness
writes it, and no decoder reads it; the popAll carries an empty
content, as the harness writes it. The user's records are out of time
order (line 3, an enqueue at 09:05, before line 4, the typed turn at
09:00; line 13, a user record at 09:07:01, before line 14, its enqueue
at 09:06:30; line 19, a turn at 09:20, before lines 20 and 21, at 09:12
and 09:15), so the sort is exercised. The main file holds:

- one record of every user kind read: the typed turn; the queued
  message's delivery as the next user turn (@promptSource@ @queued@,
  31.2 s after its enqueue, past the attachment window); a skill slash
  command with its origin and one with none, as harness 2.1.220 wrote
  them (the version decides whether an origin is written); a builtin
  @/clear@; the local command's stdout and caveat; a system reminder; a
  task notification; a subagent's report; the compact summary; a tool
  result; the interruption marker;
- the attachment kinds: a human queued command (1.4 s after its
  enqueue), a task notification's, a subagent's, a total-tokens
  reminder;
- the queue operations: the user's enqueues, a task notification's, a
  dequeue, a removal with its reason, a popAll with an empty content;
- assistant records: three of one message with identical usage, a
  second message whose one-hour cache tier holds 300 tokens, a
  synthetic model with zero usage, a null model with null usage;
- other kinds: last-prompt, mode, api-request, file-history-snapshot,
  system.

Cases:

- @usage@ by id and by path: the report against the sums computed by
  hand and its golden (the JSON cost is USD to six places, as 'Cost'
  says; the tests spell it in microdollars, the text in cents), the
  subagent's last-record usage counted, the synthetic model's zero row
  at cost 0, the null-model record counted as left out, the one-hour
  tier summed over the main file and the subagent that carries it, the
  description on one subagent and none on the other, the costs at the
  Build module's @transcriptPrices@; the id under two directories read
  from the first in name order; an id under no dir, a path that is not
  there, a projects dir that cannot be listed, a line that does not
  decode (naming the line) and a partial last line, a session with no
  assistant record, a subagents dir absent, one that cannot be listed,
  a file under it that is not a jsonl, a subagent jsonl that cannot be
  read or does not decode (naming it), a meta that cannot be read
  (naming it) and one that does not decode (no description);
- @turns@: the seven turns listed by hand and their golden (a time's
  JSON form is aeson's, the fraction trimmed of its trailing zeros,
  @09:05:00.1Z@, where the text form prints three places), the sort,
  each queued message once with both channels; @--since@ at the
  boundary, @--last@, both;
- the exit lists tied both ways, the exits of every error constructor,
  the request counts pinned at 0;
- the text forms: the verdict words, the one-hour WARN line and its
  absence at 0, the aligned columns, the WARN row, the cost summed in
  microdollars over the session's rows alone (a subagent's rows are in
  them already), the cents half-even from the microdollar, the fold over
  a model's name and a description, the fold over a turn holding a tab,
  a control and a @\\r\\n@ (the channels print through 'channelWord').

Coverage gaps: the wiring's two lines
("Console.AgentSessionTools.Command.Transcript": the @[transcript]@
table required through @transcriptTableRequired@, and the stops'
printing through @transcriptStop@ and @orStop@) are outside the suite's
reach, as every wiring module is; the close's three live runs are their
receipt (a profile without @[transcript]@ stops naming @projects-dir,
prices@; an id not found stops naming the projects dir; a projects dir
that is not there stops with exit 6).
-}
module AgentSessionTools.TranscriptTest
    ( tests
    ) where

import Data.List (nub)
import Data.Time (UTCTime, addUTCTime)
import Data.Word (Word8)
import Effectful (runPureEff)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, testCase, (@?=))

import Data.ByteString qualified as BS
import Data.ByteString.Lazy qualified as LBS
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertContains, assertLeft, assertRight, assertVerdictAscii)
import AgentSessionTools.Build
    ( clock
    , exampleSession
    , microdollars
    , modelName
    , projectsDir
    , sessionFile
    , subagentsDir
    , tokens
    , transcriptPrices
    , turnAt
    )
import AgentSessionTools.Cli.Transcript (turnsExitHelp, turnsRequests, usageExitHelp, usageRequests)
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake (World (..), emptyWorld, isGitHubCall, runFake, runFilesFake)
import AgentSessionTools.Files (FileProblem (..))
import AgentSessionTools.Fixture (fixtureFile)
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Profile (ProjectsDir (..))
import AgentSessionTools.Render (renderTurns, renderUsage)
import AgentSessionTools.Transcript (TurnsInput (..), UsageInput (..), turns, usage)
import AgentSessionTools.Transcript.Failure
    ( LineNotUtf8Data (..)
    , LineUndecodableData (..)
    , ProjectsDirUnlistedData (..)
    , SubagentsDirUnlistedData (..)
    , TranscriptError (..)
    , TranscriptFileKind (..)
    , TranscriptProblem (..)
    , TranscriptUnreadableData (..)
    , transcriptErrorExit
    )
import AgentSessionTools.Transcript.Types
    ( Channel (..)
    , ModelUsage (..)
    , SessionId (..)
    , SessionRef (..)
    , SubagentName (..)
    , SubagentUsage (..)
    , Turn (..)
    , TurnCount (..)
    , TurnsReport (..)
    , UsageReport (..)
    , turnsExit
    , usageExit
    )


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Transcript"
        [ testGroup "usage" usageTests
        , testGroup "turns" turnsTests
        , testGroup "the text" textTests
        ]


-- | @transcript usage@.
usageTests :: [TestTree]
usageTests =
    [ testCase "by id: the sums by hand over the main file and both subagents, the costs at the prices; its golden" $ do
        report <- assertRight . runUsage (ById exampleSession) =<< fixtureWorld
        report.session @?= exampleSession
        report.file @?= sessionFile
        report.byModel @?= sessionRows
        report.subagents @?= subagentRows
        report.leftOut @?= 1
        -- 300 in the main file's second message and 40 in the new-form subagent's.
        report.cacheWriteOneHour @?= 340
        exitCode (usageExit report) @?= exitCode Done
        assertGolden "transcript-usage.json" report
    , testCase "by path: the same report, the session named by the jsonl's base name" $ do
        report <- assertRight . runUsage (ByPath sessionFile) =<< fixtureWorld
        (report.session, report.file, report.byModel) @?= (exampleSession, sessionFile, sessionRows)
    , testCase "an id under two directories is read from the first in name order" $ do
        world <- fixtureWorld
        let twin = otherProjectDir <> "/example-session.jsonl"
            twinned = world {disk = Map.insert twin "{\"type\":\"mode\"}\n" world.disk}
        report <- assertRight $ runUsage (ById exampleSession) twinned
        (report.file, report.byModel) @?= (twin, [])
    , testCase "an id under no directory is not found, a usage error (exit 2); a path with nothing at it too" $ do
        world <- fixtureWorld
        runUsage missingId world @?= Left (TranscriptNotFound missingId)
        runUsage missingPath world @?= Left (TranscriptNotFound missingPath)
        exitCode (transcriptErrorExit $ TranscriptNotFound missingId) @?= exitCode UsageError
        exitCode (transcriptErrorExit $ TranscriptNotFound missingPath) @?= exitCode UsageError
    , testCase "a projects dir that is not there cannot be listed: its own error, naming the dir (exit 6)" $ do
        let failure = ProjectsDirUnlisted ProjectsDirUnlistedData {dir = projectsDir, problem = Missing}
        runUsage (ById exampleSession) emptyWorld @?= Left failure
        exitCode (transcriptErrorExit failure) @?= exitCode Unreachable
    , testCase "a line that is not JSON stops the read naming its number; a partial last line names the last" $ do
        world <- fixtureWorld
        let lines' = BS.split newline $ world.disk Map.! sessionFile
            broken = BS.intercalate "\n" $ take 2 lines' <> ["not json"] <> drop 3 lines'
            partial = BS.intercalate "\n" $ take 4 lines' <> [BS.take 20 $ lines' !! 4]
        third <- assertLeft $ runUsage (ById exampleSession) world {disk = Map.insert sessionFile broken world.disk}
        lineOf third @?= Just (sessionFile, SessionJsonl, 3)
        fifth <- assertLeft $ runUsage (ById exampleSession) world {disk = Map.insert sessionFile partial world.disk}
        lineOf fifth @?= Just (sessionFile, SessionJsonl, 5)
    , testCase "a session with no subagents dir has no subagents and the main file's sums alone" $ do
        world <- fixtureWorld
        report <- assertRight $ runUsage (ById exampleSession) $ mainFileAlone world
        report.subagents @?= []
        -- In model-name order: < sorts before c.
        map (.model) report.byModel @?= [modelName "<synthetic>", modelName "claude-example-5"]
        map (.tokens) report.byModel @?= [tokens 0 0 0 0, tokens 150 3000 50000 600]
    , testCase "a session with no assistant record has no model row and costs nothing; the report is done (exit 0)" $ do
        world <- fixtureWorld
        let noAssistant = world {disk = Map.singleton sessionFile "{\"type\":\"mode\"}\n"}
        report <- assertRight $ runUsage (ById exampleSession) noAssistant
        (report.byModel, report.subagents, report.leftOut) @?= ([], [], 0)
        exitCode (usageExit report) @?= exitCode Done
        T.lines (renderUsage report)
            @?= [ "OK: example-session 0.00 USD, 0 models, 0 subagents"
                , "model  input  cache write  cache read  output  cost"
                , "subagents:"
                ]
    , testCase "a subagent jsonl that does not decode stops the read naming that file and its line" $ do
        world <- fixtureWorld
        let broken = world {disk = Map.insert oldSubagentFile "{\"type\":\"user\"}\nnope\n" world.disk}
        failure <- assertLeft $ runUsage (ById exampleSession) broken
        lineOf failure @?= Just (oldSubagentFile, SubagentJsonl, 2)
    , testCase "a jsonl that is there and cannot be read stops the read naming it as the session's jsonl (exit 6)" $ do
        world <- fixtureWorld
        let failure = TranscriptUnreadable $ unreadable SessionJsonl sessionFile NoPermission
        runUsage (ById exampleSession) world {readRefused = refuse sessionFile} @?= Left failure
        exitCode (transcriptErrorExit failure) @?= exitCode Unreachable
    , testCase "a subagents dir that cannot be listed is its own error naming it; a jsonl under it names its kind" $ do
        world <- fixtureWorld
        runUsage (ById exampleSession) world {readRefused = refuse subagentsDir}
            @?= Left (SubagentsDirUnlisted SubagentsDirUnlistedData {dir = subagentsDir, problem = NoPermission})
        runUsage (ById exampleSession) world {readRefused = refuse oldSubagentFile}
            @?= Left (TranscriptUnreadable $ unreadable SubagentJsonl oldSubagentFile NoPermission)
        -- A dir the disk refuses to list is the stop even when nothing is
        -- known under it: the listing's refusal is read, not a stat first.
        runUsage (ById exampleSession) (mainFileAlone world) {readRefused = refuse subagentsDir}
            @?= Left (SubagentsDirUnlisted SubagentsDirUnlistedData {dir = subagentsDir, problem = NoPermission})
    , testCase "a file under the subagents dir that is not a jsonl is not a subagent: the report is unchanged" $ do
        world <- fixtureWorld
        plain <- assertRight $ runUsage (ById exampleSession) world
        withNotes <- assertRight $ runUsage (ById exampleSession) world {disk = Map.insert notesFile "notes" world.disk}
        withNotes @?= plain
    , testCase "a subagent's record without a usage counts as left out with the main file's" $ do
        world <- fixtureWorld
        let nullUsage =
                "{\"type\":\"assistant\",\"message\":{\"id\":\"msg_agent_0003\",\"model\":null,\"usage\":null}}\n"
            appended = world {disk = Map.adjust (<> nullUsage) newSubagentFile world.disk}
        report <- assertRight $ runUsage (ById exampleSession) appended
        report.leftOut @?= 2
    , testCase "an unreadable meta stops the read naming it; one that does not decode yields no description" $ do
        world <- fixtureWorld
        runUsage (ById exampleSession) world {readRefused = refuse oldSubagentMeta}
            @?= Left (TranscriptUnreadable $ unreadable SubagentMeta oldSubagentMeta NoPermission)
        let undecodableMeta = world {disk = Map.insert oldSubagentMeta "nope" world.disk}
        report <- assertRight $ runUsage (ById exampleSession) undecodableMeta
        map (.description) report.subagents @?= [Nothing, Nothing]
    , testCase "the exits the usage reports produce are exactly its help's list; no GitHub call, as its count says" $ do
        world <- fixtureWorld
        report <- assertRight $ runUsage (ById exampleSession) world
        -- The report as read and one emptied: the exit is one constant, whatever the report holds.
        nub [usageExit report, usageExit report {subagents = []}] @?= map fst usageExitHelp
        let (_, _, calls) = runPureEff $ runFake world $ runFilesFake $ usage $ usageInput $ ById exampleSession
        length (filter isGitHubCall calls) @?= usageRequests
    , testCase "every error's exit, by enumeration: not found is 2; the two dirs and every unreadable file are 6" $
        mapM_
            (\(failure, expected) -> assertEqual (show failure) (exitCode expected) $ exitOf failure)
            [ (TranscriptNotFound missingId, UsageError)
            , (TranscriptNotFound missingPath, UsageError)
            , (ProjectsDirUnlisted ProjectsDirUnlistedData {dir = projectsDir, problem = NoPermission}, Unreachable)
            , (SubagentsDirUnlisted subagentsDirRefused, Unreachable)
            , (TranscriptUnreadable $ unreadable SessionJsonl sessionFile NoPermission, Unreachable)
            , (TranscriptUnreadable $ undecodable SubagentJsonl oldSubagentFile NoRecord, Unreachable)
            , (TranscriptUnreadable $ undecodable SessionJsonl sessionFile notUtf8, Unreachable)
            , (TranscriptUnreadable $ undecodable SessionJsonl sessionFile undecodableLine, Unreachable)
            ]
    ]
  where
    missingId = ById $ SessionId "no-such-session"
    missingPath = ByPath "/srv/example/not-there.jsonl"
    notUtf8 = LineNotUtf8 LineNotUtf8Data {line = 1, offset = 2}
    undecodableLine = LineUndecodable LineUndecodableData {line = 1, why = "why"}
    subagentsDirRefused = SubagentsDirUnlistedData {dir = subagentsDir, problem = NoPermission}
    exitOf = exitCode . transcriptErrorExit


-- | @transcript turns@.
turnsTests :: [TestTree]
turnsTests =
    [ testCase "the user's seven turns by hand, in time order, each queued message once with both channels; golden" $ do
        report <- assertRight . runTurns Nothing Nothing =<< fixtureWorld
        (report.session, report.file, report.found) @?= (exampleSession, sessionFile, 7)
        report.turns @?= everyTurn
        exitCode (turnsExit report) @?= exitCode Done
        assertGolden "transcript-turns.json" report
    , testCase "--since keeps the turns at or after its time, the boundary included; found counts them all" $ do
        report <- assertRight . runTurns (Just $ clock 9 10 0) Nothing =<< fixtureWorld
        (map (.at) report.turns, report.found) @?= (map (.at) $ drop 3 everyTurn, 7)
    , testCase "--last keeps the newest so many in time order; more than there are keeps every one" $ do
        world <- fixtureWorld
        twoNewest <- assertRight $ runTurns Nothing (Just $ TurnCount 2) world
        map (.at) twoNewest.turns @?= map (.at) (drop 5 everyTurn)
        every <- assertRight $ runTurns Nothing (Just $ TurnCount 99) world
        length every.turns @?= 7
    , testCase "--since and --last together keep the newest so many of those at or after the time" $ do
        report <- assertRight . runTurns (Just $ clock 9 10 0) (Just $ TurnCount 1) =<< fixtureWorld
        map (.at) report.turns @?= [clock 9 20 0]
    , testCase "an id under no directory, and a jsonl that does not decode, fail as usage's do" $ do
        world <- fixtureWorld
        let missing = ById $ SessionId "no-such-session"
        runTurnsOf missing world @?= Left (TranscriptNotFound missing)
        let nonsense = world {disk = Map.insert sessionFile "nope\n" world.disk}
        failure <- assertLeft $ runTurnsOf (ById exampleSession) nonsense
        lineOf failure @?= Just (sessionFile, SessionJsonl, 1)
    , testCase "the exits the turns reports produce are exactly its help's list; no GitHub call, as its count says" $ do
        world <- fixtureWorld
        report <- assertRight $ runTurns Nothing Nothing world
        -- The report as read and one emptied: the exit is one constant, whatever the report holds.
        nub [turnsExit report, turnsExit report {turns = []}] @?= map fst turnsExitHelp
        let (_, _, calls) = runPureEff $ runFake world $ runFilesFake $ turns $ turnsInput Nothing Nothing
        length (filter isGitHubCall calls) @?= turnsRequests
    ]


-- | The text forms.
textTests :: [TestTree]
textTests =
    [ testCase "usage: WARN with the cost, the model and subagent counts, the unpriced and the left out counted" $ do
        report <- assertRight . runUsage (ById exampleSession) =<< fixtureWorld
        let text = renderUsage report
        assertVerdictAscii text
        T.lines text
            @?= [ "WARN: example-session 0.05 USD, 3 models (1 without a price row), 2 subagents,"
                    <> " 1 record left out"
                , "WARN: 340 one-hour cache-write tokens priced at the five-minute rate"
                , "model                  input  cache write  cache read  output  cost"
                , "<synthetic>                0            0           0       0  0.00"
                , "claude-example-5         160         3500       58000     948  0.05"
                , "claude-example-mini       20          100        1000      50  WARN no price row"
                , "subagents:"
                , "agent-0123456789abcdef0 \"example lane\""
                , "  claude-example-5        10          500        8000     348  0.01"
                , "agent-0123456789abcdef1"
                , "  claude-example-mini     20          100        1000      50  WARN no price row"
                ]
    , testCase "usage: OK when every model with tokens has a row; the zero-token model at 0.00; left out counted" $ do
        world <- fixtureWorld
        report <- assertRight $ runUsage (ById exampleSession) $ mainFileAlone world
        take 4 (T.lines $ renderUsage report)
            @?= [ "OK: example-session 0.04 USD, 2 models, 0 subagents, 1 record left out"
                , "WARN: 300 one-hour cache-write tokens priced at the five-minute rate"
                , "model             input  cache write  cache read  output  cost"
                , "<synthetic>           0            0           0       0  0.00"
                ]
        -- The one-hour line is keyed to its own count: none at 0, whatever is left out.
        T.lines (renderUsage (handMade [priced "x" 0] []) {leftOut = 1})
            @?= [ "OK: example-session 0.00 USD, 1 model, 0 subagents, 1 record left out"
                , "model  input  cache write  cache read  output  cost"
                , "x          1            0           0       0  0.00"
                , "subagents:"
                ]
    , testCase "usage: the verdict's cost sums the microdollars, rounded once: two costs of 0.004 USD print 0.01" $
        take 1 (T.lines $ renderUsage $ handMade [priced "x" 4000, priced "y" 4000] [])
            @?= ["OK: example-session 0.01 USD, 2 models, 0 subagents"]
    , testCase "usage: the verdict's cost is the session's rows' alone; a subagent's row is in them already" $ do
        let subagent =
                SubagentUsage
                    { name = SubagentName "agent-0123456789abcdef0"
                    , description = Nothing
                    , byModel = [priced "x" 4000]
                    }
        take 1 (T.lines $ renderUsage $ handMade [priced "x" 4000] [subagent])
            @?= ["OK: example-session 0.00 USD, 1 model, 1 subagent"]
    , testCase "usage: a cost prints to the cent, half-even from the microdollar, two places always" $
        map (T.takeWhileEnd (/= ' ')) (take 6 $ drop 2 $ T.lines $ renderUsage $ handMade cents [])
            @?= ["3.70", "0.04", "0.06", "0.02", "0.00", "12.34"]
    , testCase "usage: a control in a model's name or a subagent's description is shown as ?, since each is echoed" $ do
        let subagent =
                SubagentUsage
                    { name = SubagentName "agent-0123456789abcdef0"
                    , description = Just "c\ad"
                    , byModel = [priced "x" 0]
                    }
        drop 1 (T.lines $ renderUsage $ handMade [priced "a\rb" 0] [subagent])
            @?= [ "model  input  cache write  cache read  output  cost"
                , "a?b        1            0           0       0  0.00"
                , "subagents:"
                , "agent-0123456789abcdef0 \"c?d\""
                , "  x        1            0           0       0  0.00"
                ]
    , testCase "turns: the verdict with the counts, then per turn its time and channels and its text indented" $ do
        report <- assertRight . runTurns (Just $ clock 9 5 0) Nothing =<< fixtureWorld
        let text = renderTurns report
        assertVerdictAscii text
        take 5 (T.lines text)
            @?= [ "OK: 7 turns of example-session, 6 shown"
                , "2026-12-08T09:05:00.100Z enqueue, queued_command"
                , "    Also check the example log."
                , "2026-12-08T09:06:30.000Z enqueue, user"
                , "    Then stop."
                ]
    , testCase "turns: the text folds as a body's: the tab kept, a control ?, a CRLF two lines, no ? for the CR" $ do
        report <- assertRight . runTurns Nothing (Just $ TurnCount 1) =<< fixtureWorld
        T.lines (renderTurns report)
            @?= [ "OK: 7 turns of example-session, 1 shown"
                , "2026-12-08T09:20:00.000Z user"
                , "    Line one"
                , "    Line\ttwo?bell"
                ]
        assertContains "Line one\r\nLine\ttwo\a" $ T.concat $ map (.text) report.turns
    ]
  where
    -- A usage report built by hand, for the session with no file read.
    handMade byModel subagents =
        UsageReport
            { session = exampleSession
            , file = sessionFile
            , byModel
            , subagents
            , leftOut = 0
            , cacheWriteOneHour = 0
            }
    -- A model row of 1 input token at the cost in microdollars.
    priced name cost = ModelUsage {model = modelName name, tokens = tokens 1 0 0 0, cost = Just $ microdollars cost}
    -- Six rows whose costs round to the cent each way: down, a half to
    -- even (0.045 to 0.04, 0.055 to 0.06, 0.015 to 0.02), nothing, and
    -- a large one.
    cents =
        [ priced "a" 3702701
        , priced "b" 45000
        , priced "c" 55000
        , priced "d" 15000
        , priced "e" 0
        , priced "f" 12345000
        ]


-- | The session's rows by hand: the synthetic model's zeros, which cost
-- 0 with no row; the main file's @claude-example-5@ messages (100,
-- 2000, 30000, 400 once over three records, then 50, 1000, 20000, 200)
-- with the old-form subagent's (10, 500, 8000, 348: the last record's
-- output), at 3, 3.75, 0.3 and 15 USD per million; the new-form
-- subagent's @claude-example-mini@, with tokens and no row, so no cost.
sessionRows :: [ModelUsage]
sessionRows =
    [ ModelUsage {model = modelName "<synthetic>", tokens = tokens 0 0 0 0, cost = Just $ microdollars 0}
    , ModelUsage
        { model = modelName "claude-example-5"
        , tokens = tokens 160 3500 58000 948
        , cost = Just $ microdollars 45225
        }
    , ModelUsage {model = modelName "claude-example-mini", tokens = tokens 20 100 1000 50, cost = Nothing}
    ]


-- | The subagents' rows by hand: the old-form subagent with its meta's
-- description, the new-form one with none.
subagentRows :: [SubagentUsage]
subagentRows =
    [ SubagentUsage
        { name = SubagentName "agent-0123456789abcdef0"
        , description = Just "example lane"
        , byModel = [ModelUsage {model = modelName "claude-example-5", tokens = tokens 10 500 8000 348, cost = oldCost}]
        }
    , SubagentUsage
        { name = SubagentName "agent-0123456789abcdef1"
        , description = Nothing
        , byModel = [ModelUsage {model = modelName "claude-example-mini", tokens = tokens 20 100 1000 50, cost = noRow}]
        }
    ]
  where
    -- 10 at 3, 500 at 3.75, 8000 at 0.3 and 348 at 15 USD per million: 9525 microdollars.
    oldCost = Just $ microdollars 9525
    -- A model with tokens and no price row.
    noRow = Nothing


-- | The user's turns by hand, in time order: the typed one; the queued
-- message as its enqueue and its attachment, 1.4 s apart (within the
-- attachment's window); the second as its enqueue and its user record,
-- written as the queue delivered it (@promptSource@ @queued@), 31.2 s
-- apart (a user record joins its enqueue with no window); the skill
-- slash command with its origin; the one without, under 2.1.220; the
-- builtin @/clear@; the typed one holding a CRLF, a tab and a bell.
-- Nothing else: the tool result, the stdout, the caveat, the reminder,
-- the task notification, the subagent's report, the compact summary and
-- the interruption marker are not the user's.
everyTurn :: [Turn]
everyTurn =
    [ turnAt (clock 9 0 0) [Typed] "Start the example run."
    , turnAt (addUTCTime 0.1 $ clock 9 5 0) [QueueOperation, QueuedCommand] "Also check the example log."
    , turnAt (clock 9 6 30) [QueueOperation, Typed] "Then stop."
    , turnAt (clock 9 10 0) [Typed] $
        "<command-message>example-skill is running</command-message>\n<command-name>/example-skill</command-name>\n"
            <> "<command-args>run it</command-args>"
    , turnAt (clock 9 12 0) [Typed] $
        "<command-message>example-skill is running</command-message>\n"
            <> "<command-name>/example-skill</command-name>"
    , turnAt (clock 9 15 0) [Typed] $
        "<command-name>/clear</command-name>\n<command-message>clear</command-message>\n"
            <> "<command-args></command-args>"
    , turnAt (clock 9 20 0) [Typed] "Line one\r\nLine\ttwo\abell"
    ]


-- | The fake disk: the fixture session in its directory beneath the
-- projects dir, a directory sorted before it holding another session
-- (so the search by id passes a directory that lists but lacks the
-- session), and the subagents dir with the two subagent files and the
-- one meta.
fixtureWorld :: IO World
fixtureWorld = do
    session <- fixture "example-session.jsonl"
    oldSubagent <- fixture "example-session/subagents/agent-0123456789abcdef0.jsonl"
    oldMeta <- fixture "example-session/subagents/agent-0123456789abcdef0.meta.json"
    newSubagent <- fixture "example-session/subagents/agent-0123456789abcdef1.jsonl"
    pure
        emptyWorld
            { disk =
                Map.fromList
                    [ (sessionFile, session)
                    , (oldSubagentFile, oldSubagent)
                    , (oldSubagentMeta, oldMeta)
                    , (newSubagentFile, newSubagent)
                    , (otherProjectDir <> "/other-session.jsonl", "{\"type\":\"mode\"}\n")
                    ]
            }
  where
    fixture name = LBS.toStrict <$> fixtureFile ("transcript/" <> name)


-- | The world with the session's jsonl alone on its disk: no subagents
-- dir.
mainFileAlone :: World -> World
mainFileAlone world = world {disk = Map.filterWithKey (\path _ -> path == sessionFile) world.disk}


-- | A directory beneath the projects dir sorted before the session's,
-- holding another session.
otherProjectDir :: FilePath
otherProjectDir = projectsDir.unProjectsDir <> "/-srv-another-repo"


-- | The old-form subagent's jsonl.
oldSubagentFile :: FilePath
oldSubagentFile = subagentsDir <> "/agent-0123456789abcdef0.jsonl"


-- | The old-form subagent's meta.
oldSubagentMeta :: FilePath
oldSubagentMeta = subagentsDir <> "/agent-0123456789abcdef0.meta.json"


-- | The new-form subagent's jsonl.
newSubagentFile :: FilePath
newSubagentFile = subagentsDir <> "/agent-0123456789abcdef1.jsonl"


-- | A file under the subagents dir that is not a jsonl.
notesFile :: FilePath
notesFile = subagentsDir <> "/notes.txt"


-- | The newline byte, which the line cases split the fixture on.
newline :: Word8
newline = 10


-- | @usage@'s input for the session as named, under the fake projects
-- dir at the Build module's prices.
usageInput :: SessionRef -> UsageInput
usageInput reference = UsageInput {projectsDir, prices = transcriptPrices, session = reference}


-- | @turns@'s input for the session by id, under the fake projects dir,
-- with the flags' values.
turnsInput :: Maybe UTCTime -> Maybe TurnCount -> TurnsInput
turnsInput since limit = TurnsInput {projectsDir, session = ById exampleSession, since, last = limit}


-- | @usage@ on the world.
runUsage :: SessionRef -> World -> Either TranscriptError UsageReport
runUsage reference world =
    let (got, _, _) = runPureEff $ runFake world $ runFilesFake $ usage $ usageInput reference in got


-- | @turns@ on the world, by id, with the flags' values.
runTurns :: Maybe UTCTime -> Maybe TurnCount -> World -> Either TranscriptError TurnsReport
runTurns since limit world =
    let (got, _, _) = runPureEff $ runFake world $ runFilesFake $ turns $ turnsInput since limit in got


-- | @turns@ on the world for the session as named, with no flag.
runTurnsOf :: SessionRef -> World -> Either TranscriptError TurnsReport
runTurnsOf reference world =
    let input = TurnsInput {projectsDir, session = reference, since = Nothing, last = Nothing}
        (got, _, _) = runPureEff $ runFake world $ runFilesFake $ turns input
     in got


-- | The path, which of the session's files it is, and the line an
-- unreadable error names, when it names a line.
lineOf :: TranscriptError -> Maybe (FilePath, TranscriptFileKind, Int)
lineOf = \case
    TranscriptUnreadable failure
        | LineUndecodable undecodableLine <- failure.problem -> Just (failure.path, failure.kind, undecodableLine.line)
    _ -> Nothing


-- | The unreadable data for a path of the kind the disk refused.
unreadable :: TranscriptFileKind -> FilePath -> FileProblem -> TranscriptUnreadableData
unreadable kind path problem = TranscriptUnreadableData {path, kind, problem = FileUnreadable problem}


-- | The unreadable data for a path of the kind that does not decode.
undecodable :: TranscriptFileKind -> FilePath -> TranscriptProblem -> TranscriptUnreadableData
undecodable kind path problem = TranscriptUnreadableData {path, kind, problem}


-- | A disk that refuses to read or list the one path.
refuse :: FilePath -> FilePath -> Maybe FileProblem
refuse refused candidate = if candidate == refused then Just NoPermission else Nothing
