{- | The @transcript@ commands on the fakes, through their public surface
alone (the pure decisions are "AgentSessionTools.Transcript.DecisionsTest"
and the decoders "AgentSessionTools.Transcript.WireTest", both inside
the fence). The world's disk holds the fixtures under
@test/fixtures/transcript/@ as the harness lays a session out: the
session's jsonl in a project dir under the fake projects dir, a second
project dir sorted before it holding another session (so the search by
id passes a dir without the session), and the subagents dir beside the
jsonl with an old-form agent file (one message whose usage drifts from
a stream-start record, output 4, to its final one, output 348) with its
meta file, and a new-form agent file with no meta.

The fixtures' derivation: no page documents the harness's format and a
real transcript holds private text, so they were written, never
captured, from a census of real transcripts: the record kinds, each
kind's keys and shapes, and the three channels' field combinations are
kept, and every value is neutral (@example-session@, @example-branch@,
@/srv/example/...@, small counts). The main file holds one record of
every user kind the census names (the typed turn, the queued delivery,
a skill slash command with its origin, one without under harness
version 2.1.220, a builtin @/clear@, the local command's stdout and
caveat, a system reminder, a task notification, a peer's hand-back, the
compact summary, a tool result, the interruption marker), the
attachment kinds (a human queued command, a task notification's, a
peer's, a total-tokens reminder), the queue operations (the owner's
enqueues, a task notification's, a dequeue, a removal with its reason,
a popAll), assistant records (three of one message with identical
usage, a second message, a synthetic model with zero usage, a null
model with null usage) and other kinds (last-prompt, mode, api-request,
file-history-snapshot, system), with the owner's records out of time
order so the sort is exercised.

Cases: @usage@ by id and by path (the report against the sums computed
by hand, its golden, the subagent's last-record usage counted, the
synthetic model's zero row, the null-model record counted, the
description on one agent and none on the other, the costs at the
builders' prices), an id under no dir, a path that is not there, a
projects dir that is not there, a line that does not decode (naming
the line) and a partial last line, a subagents dir absent, a subagent
file that does not decode (naming it), a meta that cannot be read
(naming it) and one that does not decode (no description); @turns@
(the seven turns listed by hand, its golden, the sort, the queued
message once with both channels), @--since@ at the boundary, @--last@,
both; the exit lists tied both ways, the request counts pinned at 0,
and the text forms (the verdict words, the aligned columns, the WARN
row, the fold over a turn holding a tab, a control and a @\\r\\n@).

Coverage gaps: none here; the wiring's lines
("Console.AgentSessionTools.Command.Transcript") are outside the
suite's reach, as every wiring module is, and the close's live run is
their receipt.
-}
module AgentSessionTools.TranscriptTest
    ( tests
    ) where

import Data.List (nub)
import Data.Time (UTCTime, addUTCTime)
import Data.Word (Word8)
import Effectful (runPureEff)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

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
    ( LineUndecodableData (..)
    , TranscriptError (..)
    , TranscriptProblem (..)
    , TranscriptUnreadableData (..)
    , transcriptErrorExit
    )
import AgentSessionTools.Transcript.Types
    ( AgentName (..)
    , AgentUsage (..)
    , Channel (..)
    , ModelUsage (..)
    , SessionId (..)
    , SessionRef (..)
    , Turn (..)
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
    [ testCase "by id: the sums by hand over the main file and both agents, the costs at the prices; its golden" $ do
        report <- assertRight . runUsage (ById exampleSession) =<< fixtureWorld
        report.session @?= exampleSession
        report.file @?= sessionFile
        report.byModel @?= sessionRows
        report.agents @?= agentRows
        report.withoutUsage @?= 1
        exitCode (usageExit report) @?= exitCode Done
        assertGolden "transcript-usage.json" report
    , testCase "by path: the same report, the session named by the jsonl's base name" $ do
        report <- assertRight . runUsage (ByPath sessionFile) =<< fixtureWorld
        (report.session, report.file, report.byModel) @?= (exampleSession, sessionFile, sessionRows)
    , testCase "an id under no project dir is not found, the call's error (exit 2); a path with nothing at it too" $ do
        world <- fixtureWorld
        let missingId = ById $ SessionId "no-such-session"
            missingPath = ByPath "/srv/example/not-there.jsonl"
        runUsage missingId world @?= Left (TranscriptNotFound missingId)
        runUsage missingPath world @?= Left (TranscriptNotFound missingPath)
        exitCode (transcriptErrorExit $ TranscriptNotFound missingId) @?= exitCode UsageError
    , testCase "a projects dir that is not there cannot be listed: unreadable, naming the dir (exit 6)" $ do
        let failure = TranscriptUnreadable $ unreadable projectsDir.unProjectsDir Missing
        runUsage (ById exampleSession) emptyWorld @?= Left failure
        exitCode (transcriptErrorExit failure) @?= exitCode Unreachable
    , testCase "a line that is not JSON stops the read naming its number; a partial last line names the last" $ do
        world <- fixtureWorld
        let lines' = BS.split newline $ world.disk Map.! sessionFile
            broken = BS.intercalate "\n" $ take 2 lines' <> ["not json"] <> drop 3 lines'
            partial = BS.intercalate "\n" $ take 4 lines' <> [BS.take 20 $ lines' !! 4]
        third <- assertLeft $ runUsage (ById exampleSession) world {disk = Map.insert sessionFile broken world.disk}
        lineOf third @?= Just (sessionFile, 3)
        fifth <- assertLeft $ runUsage (ById exampleSession) world {disk = Map.insert sessionFile partial world.disk}
        lineOf fifth @?= Just (sessionFile, 5)
    , testCase "a session with no subagents dir has no agents and the main file's sums alone" $ do
        world <- fixtureWorld
        report <- assertRight $ runUsage (ById exampleSession) $ mainFileAlone world
        report.agents @?= []
        map (.model) report.byModel @?= [modelName "<synthetic>", modelName "claude-example-5"]
        map (.tokens) report.byModel @?= [tokens 0 0 0 0, tokens 150 3000 50000 600]
    , testCase "a subagent file that does not decode stops the read naming that file and its line" $ do
        world <- fixtureWorld
        let broken = world {disk = Map.insert oldAgentFile "{\"type\":\"user\"}\nnope\n" world.disk}
        failure <- assertLeft $ runUsage (ById exampleSession) broken
        lineOf failure @?= Just (oldAgentFile, 2)
    , testCase "a jsonl that is there and cannot be read stops the read naming it (exit 6)" $ do
        world <- fixtureWorld
        let failure = TranscriptUnreadable $ unreadable sessionFile NoPermission
        runUsage (ById exampleSession) world {readRefused = refuse sessionFile} @?= Left failure
        exitCode (transcriptErrorExit failure) @?= exitCode Unreachable
    , testCase "a subagent's record without a usage counts in the tally with the main file's" $ do
        world <- fixtureWorld
        let withoutUsage =
                "{\"type\":\"assistant\",\"message\":{\"id\":\"msg_agent_0003\",\"model\":null,\"usage\":null}}\n"
            appended = world {disk = Map.adjust (<> withoutUsage) newAgentFile world.disk}
        report <- assertRight $ runUsage (ById exampleSession) appended
        report.withoutUsage @?= 2
    , testCase "a meta that is there and cannot be read stops the read naming it; one that does not decode is none" $ do
        world <- fixtureWorld
        runUsage (ById exampleSession) world {readRefused = refuse oldAgentMeta}
            @?= Left (TranscriptUnreadable $ unreadable oldAgentMeta NoPermission)
        report <- assertRight $ runUsage (ById exampleSession) world {disk = Map.insert oldAgentMeta "nope" world.disk}
        map (.description) report.agents @?= [Nothing, Nothing]
    , testCase "the exits the usage reports produce are exactly its help's list; no GitHub call, as its count says" $ do
        world <- fixtureWorld
        report <- assertRight $ runUsage (ById exampleSession) world
        nub [usageExit report, usageExit report {agents = []}] @?= map fst usageExitHelp
        let (_, _, calls) = runPureEff $ runFake world $ runFilesFake $ usage $ usageInput $ ById exampleSession
        length (filter isGitHubCall calls) @?= usageRequests
    ]


-- | @transcript turns@.
turnsTests :: [TestTree]
turnsTests =
    [ testCase "the owner's seven turns by hand, in time order, the queued ones once with both channels; golden" $ do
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
        newest <- assertRight $ runTurns Nothing (Just 2) world
        map (.at) newest.turns @?= map (.at) (drop 5 everyTurn)
        every <- assertRight $ runTurns Nothing (Just 99) world
        length every.turns @?= 7
    , testCase "--since and --last together keep the newest so many of those at or after the time" $ do
        report <- assertRight . runTurns (Just $ clock 9 10 0) (Just 1) =<< fixtureWorld
        map (.at) report.turns @?= [clock 9 20 0]
    , testCase "an id under no project dir, and a jsonl that does not decode, fail as usage's do" $ do
        world <- fixtureWorld
        let missing = ById $ SessionId "no-such-session"
        runTurnsOf missing world @?= Left (TranscriptNotFound missing)
        let nonsense = world {disk = Map.insert sessionFile "nope\n" world.disk}
        failure <- assertLeft $ runTurnsOf (ById exampleSession) nonsense
        lineOf failure @?= Just (sessionFile, 1)
    , testCase "the exits the turns reports produce are exactly its help's list; no GitHub call, as its count says" $ do
        world <- fixtureWorld
        report <- assertRight $ runTurns Nothing Nothing world
        nub [turnsExit report, turnsExit report {turns = []}] @?= map fst turnsExitHelp
        let (_, _, calls) = runPureEff $ runFake world $ runFilesFake $ turns $ turnsInput Nothing Nothing
        length (filter isGitHubCall calls) @?= turnsRequests
    ]


-- | The text forms.
textTests :: [TestTree]
textTests =
    [ testCase "usage: WARN with the cost, the model and subagent counts, the unpriced and the unused counted" $ do
        report <- assertRight . runUsage (ById exampleSession) =<< fixtureWorld
        let text = renderUsage report
        assertVerdictAscii text
        T.lines text
            @?= [ "WARN: example-session 0.05 USD, 3 models (1 without a price row), 2 subagents,"
                    <> " 1 record without usage"
                , "model                  input  cache write  cache read  output  cost"
                , "<synthetic>                0            0           0       0  WARN no price row"
                , "claude-example-5         160         3500       58000     948  0.05"
                , "claude-example-mini       20          100        1000      50  0.00"
                , "subagents:"
                , "agent-0123456789abcdef0 \"example lane\""
                , "  claude-example-5        10          500        8000     348  0.01"
                , "agent-0123456789abcdef1"
                , "  claude-example-mini     20          100        1000      50  0.00"
                ]
    , testCase "usage: OK when every model has a price row, the costs summed; no subagent and nothing left out" $ do
        world <- fixtureWorld
        report <- assertRight $ runUsage (ById exampleSession) $ mainFileAlone world
        let priced =
                report
                    { byModel = filter ((/= modelName "<synthetic>") . (.model)) report.byModel
                    , withoutUsage = 0
                    }
        take 1 (T.lines $ renderUsage priced) @?= ["OK: example-session 0.04 USD, 1 model, 0 subagents"]
    , testCase "turns: the verdict with the counts, then per turn its time and channels and its text indented" $ do
        report <- assertRight . runTurns (Just $ clock 9 5 0) Nothing =<< fixtureWorld
        let text = renderTurns report
        assertVerdictAscii text
        take 5 (T.lines text)
            @?= [ "OK: 7 turns of example-session, 6 shown"
                , "2026-12-08T09:05:00.1Z enqueue, queued_command"
                , "    Also check the example log."
                , "2026-12-08T09:07:00Z enqueue, user"
                , "    Then stop."
                ]
    , testCase "turns: a turn's text folds as a body does: the tab kept, a control ?, a CRLF two lines, no ?" $ do
        report <- assertRight . runTurns Nothing (Just 1) =<< fixtureWorld
        T.lines (renderTurns report)
            @?= [ "OK: 7 turns of example-session, 1 shown"
                , "2026-12-08T09:20:00Z user"
                , "    Line one"
                , "    Line\ttwo?bell"
                ]
        assertContains "Line one\r\nLine\ttwo\a" $ T.concat $ map (.text) report.turns
    ]


-- | The session's rows by hand: the synthetic model's zeros with no row;
-- the main file's @claude-example-5@ messages (100, 2000, 30000, 400
-- once over three records, then 50, 1000, 20000, 200) with the
-- old-form agent's (10, 500, 8000, 348: the last record's output), at
-- 3, 3.75, 0.3 and 15 USD per million; the new-form agent's
-- @claude-example-mini@ at 1, 1.25, 0.1 and 5.
sessionRows :: [ModelUsage]
sessionRows =
    [ ModelUsage {model = modelName "<synthetic>", tokens = tokens 0 0 0 0, cost = Nothing}
    , ModelUsage
        { model = modelName "claude-example-5"
        , tokens = tokens 160 3500 58000 948
        , cost = Just $ microdollars 45225
        }
    , ModelUsage
        { model = modelName "claude-example-mini"
        , tokens = tokens 20 100 1000 50
        , cost = Just $ microdollars 495
        }
    ]


-- | The agents' rows by hand: the old-form agent with its meta's
-- description, the new-form one with none.
agentRows :: [AgentUsage]
agentRows =
    [ AgentUsage
        { agent = AgentName "agent-0123456789abcdef0"
        , description = Just "example lane"
        , byModel = [ModelUsage {model = modelName "claude-example-5", tokens = tokens 10 500 8000 348, cost = oldCost}]
        }
    , AgentUsage
        { agent = AgentName "agent-0123456789abcdef1"
        , description = Nothing
        , byModel =
            [ModelUsage {model = modelName "claude-example-mini", tokens = tokens 20 100 1000 50, cost = newCost}]
        }
    ]
  where
    -- 10 at 3, 500 at 3.75, 8000 at 0.3 and 348 at 15 USD per million: 9525 microdollars.
    oldCost = Just $ microdollars 9525
    -- 20 at 1, 100 at 1.25, 1000 at 0.1 and 50 at 5: 495 microdollars.
    newCost = Just $ microdollars 495


-- | The owner's turns by hand, in time order: the typed one; the
-- queued message as its enqueue and its attachment 1.4 s apart; the
-- second as its enqueue and its delivered user record 1.2 s apart; the
-- skill slash command with its origin; the one without, under 2.1.220;
-- the builtin @/clear@; the typed one holding a CRLF, a tab and a bell.
-- Nothing else: the tool result, the stdout, the caveat, the reminder,
-- the task notification, the peer's hand-back, the compact summary and
-- the interruption marker are not the owner's.
everyTurn :: [Turn]
everyTurn =
    [ turnAt (clock 9 0 0) [Typed] "Start the example run."
    , turnAt (addUTCTime 0.1 $ clock 9 5 0) [QueueOperation, QueuedCommand] "Also check the example log."
    , turnAt (clock 9 7 0) [QueueOperation, Typed] "Then stop."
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


-- | The fake disk: the fixture session in its project dir, a project dir
-- sorted before it holding another session (so the search by id passes
-- a dir that lists but lacks the session), and the subagents dir with
-- the two agent files and the one meta.
fixtureWorld :: IO World
fixtureWorld = do
    session <- fixture "example-session.jsonl"
    oldAgent <- fixture "example-session/subagents/agent-0123456789abcdef0.jsonl"
    oldMeta <- fixture "example-session/subagents/agent-0123456789abcdef0.meta.json"
    newAgent <- fixture "example-session/subagents/agent-0123456789abcdef1.jsonl"
    pure
        emptyWorld
            { disk =
                Map.fromList
                    [ (sessionFile, session)
                    , (oldAgentFile, oldAgent)
                    , (oldAgentMeta, oldMeta)
                    , (newAgentFile, newAgent)
                    , (otherProjectDir <> "/other-session.jsonl", "{\"type\":\"mode\"}\n")
                    ]
            }
  where
    fixture name = LBS.toStrict <$> fixtureFile ("transcript/" <> name)


-- | The world with the session's jsonl alone on its disk: no subagents
-- dir.
mainFileAlone :: World -> World
mainFileAlone world = world {disk = Map.filterWithKey (\path _ -> path == sessionFile) world.disk}


-- | A project dir sorted before the session's, holding another session.
otherProjectDir :: FilePath
otherProjectDir = projectsDir.unProjectsDir <> "/-srv-another-repo"


-- | The old-form agent's jsonl.
oldAgentFile :: FilePath
oldAgentFile = subagentsDir <> "/agent-0123456789abcdef0.jsonl"


-- | The old-form agent's meta.
oldAgentMeta :: FilePath
oldAgentMeta = subagentsDir <> "/agent-0123456789abcdef0.meta.json"


-- | The new-form agent's jsonl.
newAgentFile :: FilePath
newAgentFile = subagentsDir <> "/agent-0123456789abcdef1.jsonl"


-- | The newline byte, which the line cases split the fixture on.
newline :: Word8
newline = 10


-- | @usage@'s input for the session as named, under the fake projects
-- dir at the builders' prices.
usageInput :: SessionRef -> UsageInput
usageInput reference = UsageInput {projectsDir, prices = transcriptPrices, session = reference}


-- | @turns@'s input for the session by id, under the fake projects dir,
-- with the bounds.
turnsInput :: Maybe UTCTime -> Maybe Int -> TurnsInput
turnsInput since newest = TurnsInput {projectsDir, session = ById exampleSession, since, last = newest}


-- | @usage@ on the world.
runUsage :: SessionRef -> World -> Either TranscriptError UsageReport
runUsage reference world =
    let (got, _, _) = runPureEff $ runFake world $ runFilesFake $ usage $ usageInput reference in got


-- | @turns@ on the world, by id, with the bounds.
runTurns :: Maybe UTCTime -> Maybe Int -> World -> Either TranscriptError TurnsReport
runTurns since newest world =
    let (got, _, _) = runPureEff $ runFake world $ runFilesFake $ turns $ turnsInput since newest in got


-- | @turns@ on the world for the session as named, with no bound.
runTurnsOf :: SessionRef -> World -> Either TranscriptError TurnsReport
runTurnsOf reference world =
    let input = TurnsInput {projectsDir, session = reference, since = Nothing, last = Nothing}
        (got, _, _) = runPureEff $ runFake world $ runFilesFake $ turns input
     in got


-- | The file and line an unreadable error names, when it names a line.
lineOf :: TranscriptError -> Maybe (FilePath, Int)
lineOf = \case
    TranscriptUnreadable held | LineUndecodable undecodable <- held.problem -> Just (held.file, undecodable.line)
    _ -> Nothing


-- | The unreadable error for a path the disk refused.
unreadable :: FilePath -> FileProblem -> TranscriptUnreadableData
unreadable file problem = TranscriptUnreadableData {file, problem = FileUnreadable problem}


-- | A disk that refuses to read the one path.
refuse :: FilePath -> FilePath -> Maybe FileProblem
refuse refused candidate = if candidate == refused then Just NoPermission else Nothing
