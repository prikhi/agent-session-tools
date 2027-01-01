{- | The @census@ commands on the fakes, through their public surface
alone (the pure decisions are "AgentSessionTools.Census.DecisionsTest",
inside the fence; the Bash-command decoder's cases are in
"AgentSessionTools.Transcript.WireTest"). Two worlds:

- the notes world, a fake disk under the Build module's @notesRoot@:
  @top.sh@ directly under the root; @run-a/@ with a detached-launch
  script that also runs the profile's @make check@, a poll script, a
  Markdown file whose blocks are tagged @sh@, @haskell@, none, @bash@
  and @console@ with one left open, a script whose name matches the
  profile's @skip-dirs@ pattern (a file is never skipped by name), a
  checkout (@repo/.git@), a snapshot directory the profile's
  @skip-dirs@ passes over, a link to @run-b@ and a link named
  @linked.md@ to the Markdown file; @run-b/@ with an executable
  @check@ with no extension, a plain @.py@, an executable @.json@, an
  executable binary, a named pipe called @notes.sh@ and a named pipe
  called @pipe.md@ (named like a Markdown file the walk would read);
  and a @.git@ directly under the root;
- the sessions world, the transcript fixtures under
  @test/fixtures/transcript/@ laid out as the harness lays them out:
  the census session's jsonl and its one subagent jsonl beside the
  example session's; under a directory sorted before theirs, another
  session holding one @git status@, an executable jsonl holding one
  @git log@, an empty jsonl, a link named like a jsonl and a named pipe
  named like a jsonl; a non-jsonl under a project dir; directly under
  the projects dir, a stray file, an executable, a named pipe and a
  link to a project dir; and a directory named like a jsonl under a
  project dir.

The census fixture's derivation, as the entry "A fixture is written
from real files where no page documents the shapes and a capture would
hold private text" in @docs/agents/decisions.md@ says: no page
documents the record shapes, and a real transcript holds private text,
so the file was written from reading real transcripts' keys and shapes,
never a value: an assistant record's @message.content@ is always an
array; a @tool_use@ block carries @type@, @id@, @name@ and @input@; a
@Bash@ input carries @command@ and @description@, sometimes @timeout@
and @run_in_background@; a @Write@ input carries @file_path@ and
@content@; a @Read@ input @file_path@; a tool result is a user record
holding a @tool_result@ block. Every value is neutral
(@census-session@, @example-branch@, @/srv/example/...@, an
@example-value@ behind a token variable). The main file holds: a typed
turn; a Bash @git status --short@; a multi-line Bash command past 400
characters whose @setsid nohup@ line comes last (a launch past the
400th character, which a cut to 400 characters before matching would
miss, with a @description@, a @timeout@ and @run_in_background@); a
Bash @gh pr view 7@ behind a token variable (a
command the @gh-pr-read@ row would match, were it not dropped); a
@Read@ tool use; a @Write@ tool use whose content holds @nohup@; a
Bash @for@ loop; a Bash @ls@ under the notes root; a text block; a
system record. The subagent file holds a Bash @git status --short@ and
a Bash @make check@ with a @tail@.

Cases:

- @scripts@ over the notes world (the rows in walk order, the class
  and run dir counts, the golden @census-scripts.json@); under a named
  @DIR@, with and without a trailing slash and with a trailing @/.@,
  the profile's table in use; without a @[census]@ table (the generic
  rows alone, no Project, the snapshot walked); @DirNotFound@ for
  nothing, a file, a link, a link with a trailing slash and a link
  with a trailing @/.@ (exit 2); @RootUnreadable@ for the profile's
  root that cannot be listed, a script whose read is refused, a @DIR@
  whose kind read is refused (with and without a trailing slash, the
  root named), a directory under the root that cannot be listed, an
  entry whose kind read is refused and a read refused under a named
  @DIR@ (exit 6); a profile row named like a generic row refused
  before the root is read (exit 2); a file gone since the listing left
  out; a script with CRLF line ends classed as its LF twin is; what
  the walk never lists (the pipe named like a Markdown file among
  them: the fake's read of a path of another kind fails, so a walk
  that read it would stop);
- @commands@ by id (the rows by hand, the golden
  @census-commands.json@), the detached launch past the 400th
  character, by path, with no @SESSION@ (every session under the
  projects dir, a row typed in three sessions, the executable jsonl
  read, the empty jsonl passed over and counted, at one and at two
  such files, the other entries passed over; the commands' sources),
  one session named twice read once, two files of one id read as two
  sessions, the credential drop, a profile row named like a generic
  row refused before any session is looked up (2), an empty jsonl
  named on the command line (6), an empty subagent jsonl stopping the
  bare run (6: only a session's own jsonl is passed over), a session
  not found (2), a projects dir not there (6), a line that does not
  decode (6, the line named), a directory under the projects dir that
  cannot be listed, an entry directly under the projects dir or one
  named like a jsonl whose kind cannot be read, and a session jsonl
  that cannot be read (6), the errors' exits by enumeration;
- each help's exit list equals the exits the reports produce, the
  request counts pinned at 0, the text forms (with and without the
  profile's table; an empty hint's marker; the commands verdict's
  empty-file clause at one and at two files) and the stop lines.

Coverage gaps: the wiring's lines
("Console.AgentSessionTools.Command.Census": the @[census]@ table
required through @censusTableRequired@ when no @DIR@ is given, the
@[transcript]@ table through @transcriptTableRequired@, the table
handed through as @census = here.entry.profile.census@ under a named
@DIR@ and for @commands@, and the stops' printing through @orStops@,
the profile's file handed to the stop builders as @profileFile here@)
are outside the suite's reach, as every wiring module is; the close's
live runs are their receipt (@census scripts@ with no @DIR@ under a
profile without @[census]@ stops naming @notes-root, procedures,
skip-dirs@; @census commands@ under a profile without @[transcript]@
stops naming @projects-dir, prices@; @census scripts DIR@ under a
profile with a @[census]@ row shows Project rows and under one without
shows none, with the WARN verdict; under a profile whose
@[census.procedures]@ holds a row named @git-push@, each command
stops with one line naming @<profiles dir>/<profile>.toml@ as the
file to edit). One path of the walk has no case:
an entry gone between the listing and its kind read, which the walk
passes over. The fake reads a kind from the entry the listing came
from, so no world lists an entry without a kind. A @Missing@ refusal
of the fake's disk models a different case, a file gone between its
kind read and its read; that case has its test.
-}
module AgentSessionTools.CensusTest
    ( tests
    ) where

import Data.ByteString (ByteString)
import Data.List (nub)
import Effectful (Eff, runPureEff)
import Effectful.State.Static.Local (State)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertBool, assertEqual, assertFailure, testCase, (@?=))

import Data.ByteString.Lazy qualified as LBS
import Data.List qualified as List
import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE

import AgentSessionTools.Assert (assertContains, assertLeft, assertNotContains, assertRight, assertVerdictAscii)
import AgentSessionTools.Build
    ( censusProfile
    , censusSession
    , censusSessionFile
    , censusSubagentFile
    , notesRoot
    , projectDir
    , projectsDir
    , sessionFile
    , subagentsDir
    )
import AgentSessionTools.Census.Commands (CommandsInput (..), commands)
import AgentSessionTools.Census.Failure
    ( CommandsError (..)
    , RootSource (..)
    , RootUnreadableData (..)
    , ScriptsError (..)
    , TableProblem (..)
    , commandsErrorExit
    , scriptsErrorExit
    , tableProblemExit
    )
import AgentSessionTools.Census.Scripts (DirNamedData (..), ScriptsInput (..), scripts)
import AgentSessionTools.Census.Types
    ( ClassCount (..)
    , CommandsReport (..)
    , CoveringCommand (..)
    , ProcedureClass (..)
    , ProcedureRow (..)
    , ProfileTable (..)
    , RunDirCount (..)
    , ScriptKind (..)
    , ScriptRow (..)
    , ScriptsReport (..)
    , commandsExit
    , scriptsExit
    )
import AgentSessionTools.Cli.Census (commandsExitHelp, commandsRequests, scriptsExitHelp, scriptsRequests)
import AgentSessionTools.Exit (Exit (..), exitCode)
import AgentSessionTools.Fake (FakeCall, World (..), emptyWorld, isGitHubCall, runFake, runFilesFake)
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), Files)
import AgentSessionTools.Fixture (fixtureFile)
import AgentSessionTools.Golden (assertGolden)
import AgentSessionTools.Profile
    ( CensusProfile (..)
    , NotesRoot (..)
    , Procedure (..)
    , ProcedureName (..)
    , ProjectsDir (..)
    , parsePattern
    )
import AgentSessionTools.Render (commandsStops, renderCommands, renderScripts, renderStops, scriptsStops)
import AgentSessionTools.Transcript (sessionCommands)
import AgentSessionTools.Transcript.Failure
    ( LineUndecodableData (..)
    , ProjectsDirUnlistedData (..)
    , ProjectsPathUnreadData (..)
    , SubagentsDirUnlistedData (..)
    , TranscriptError (..)
    , TranscriptFileKind (..)
    , TranscriptProblem (..)
    , TranscriptUnreadableData (..)
    )
import AgentSessionTools.Transcript.Types
    ( BashCommand (..)
    , CommandSource (..)
    , CommandsRead (..)
    , SessionCommands (..)
    , SessionId (..)
    , SessionRef (..)
    )


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Census"
        [ testGroup "scripts" scriptsTests
        , testGroup "commands" commandsTests
        , testGroup "the text and the stops" textTests
        ]


-- | @census scripts@.
scriptsTests :: [TestTree]
scriptsTests =
    [ testCase
        ( "the notes world: the rows in walk order and the counts per class and per run dir equal the hand-written "
            <> "lists and the golden"
        )
        $ do
            report <- assertRight $ runScripts (ProfileNotesRoot censusProfile) notesWorld
            report.root @?= notesRoot.unNotesRoot
            report.profileTable @?= ProfileTableUsed
            report.rows @?= everyRow
            report.byClass
                @?= [ ClassCount {scriptClass = GenericShell, count = 3}
                    , ClassCount {scriptClass = GenericGitHub, count = 1}
                    , ClassCount {scriptClass = Project, count = 3}
                    , ClassCount {scriptClass = OneOff, count = 2}
                    ]
            report.byRunDir
                @?= [ RunDirCount {runDir = Just "run-a", count = 6}
                    , RunDirCount {runDir = Just "run-b", count = 2}
                    , RunDirCount {runDir = Nothing, count = 1}
                    ]
            exitCode (scriptsExit report) @?= exitCode Done
            assertGolden "census-scripts.json" report
    , testCase
        ( "a DIR named that is a directory gives the same rows with the profile's table in use, with or without a "
            <> "trailing slash or a trailing /."
        )
        $ do
            named <- assertRight $ runScripts (dirNamed root) notesWorld
            named.rows @?= everyRow
            named.root @?= root
            named.profileTable @?= ProfileTableUsed
            slashed <- assertRight $ runScripts (dirNamed $ root <> "/") notesWorld
            slashed.rows @?= everyRow
            slashed.root @?= root
            dotted <- assertRight $ runScripts (dirNamed $ root <> "/.") notesWorld
            dotted.rows @?= everyRow
            dotted.root @?= root
    , testCase
        "a DIR with nothing there, a file, a link, a link with a trailing slash or with a trailing /.: DirNotFound, 2"
        $ do
            runScripts (dirNamed "/srv/example/none") notesWorld @?= Left (DirNotFound "/srv/example/none")
            runScripts (dirNamed topScript) notesWorld @?= Left (DirNotFound topScript)
            runScripts (dirNamed link) notesWorld @?= Left (DirNotFound link)
            -- The kind is read with the slash or the dot dropped, so the stat never follows the link (the fake
            -- follows one when a slash or a dot is left on, as the real disk does); DirNotFound keeps DIR as typed.
            runScripts (dirNamed $ link <> "/") notesWorld @?= Left (DirNotFound $ link <> "/")
            runScripts (dirNamed $ link <> "/.") notesWorld @?= Left (DirNotFound $ link <> "/.")
            exitCode (scriptsErrorExit $ DirNotFound link) @?= exitCode UsageError
    , testCase
        ( "without a [census] table the generic rows alone class the files: no Project; the snapshot walked; the "
            <> "report says NoProfileTable"
        )
        $ do
            report <- assertRight $ runScripts (DirNamed DirNamedData {dir = root, census = Nothing}) notesWorld
            report.profileTable @?= NoProfileTable
            -- In walk order: the snapshot directory sorts before notes.md (- before .).
            map (\row -> (row.file, row.scriptClass)) report.rows
                @?= [ (gateScript, GenericShell)
                    , (snapshotScript, OneOff)
                    , (notesFile, GenericGitHub)
                    , (notesFile, GenericShell)
                    , (notesFile, GenericShell)
                    , (pollScript, GenericShell)
                    , (skipNamedScript, OneOff)
                    , (checkScript, OneOff)
                    , (plainScript, OneOff)
                    , (topScript, OneOff)
                    ]
            -- Every class is listed, the Project class at 0.
            report.byClass
                @?= [ ClassCount {scriptClass = GenericShell, count = 4}
                    , ClassCount {scriptClass = GenericGitHub, count = 1}
                    , ClassCount {scriptClass = Project, count = 0}
                    , ClassCount {scriptClass = OneOff, count = 5}
                    ]
    , testCase
        ( "the profile's root that cannot be listed, or a script under it whose read is refused (its kind read "
            <> "answers): RootUnreadable, 6"
        )
        $ do
            let failure = fromProfile root
            runScripts (ProfileNotesRoot censusProfile) notesWorld {readRefused = refuse root} @?= Left failure
            exitCode (scriptsErrorExit failure) @?= exitCode Unreachable
            runScripts (ProfileNotesRoot censusProfile) notesWorld {readRefused = refuse pollScript}
                @?= Left (fromProfile pollScript)
    , testCase
        ( "a DIR whose kind read is refused is RootUnreadable from DIR (6), not DirNotFound (2), the root named "
            <> "with or without a trailing slash"
        )
        $ do
            let failure = RootUnreadable RootUnreadableData {source = RootFromDir, root, failure = refusedAt root}
            runScripts (dirNamed root) notesWorld {kindRefused = refuse root} @?= Left failure
            runScripts (dirNamed $ root <> "/") notesWorld {kindRefused = refuse root} @?= Left failure
            exitCode (scriptsErrorExit failure) @?= exitCode Unreachable
    , testCase
        ( "a directory under the root that cannot be listed, or an entry whose kind read is refused, is "
            <> "RootUnreadable naming it, 6"
        )
        $ do
            let runDir = root <> "/run-b"
            runScripts (ProfileNotesRoot censusProfile) notesWorld {readRefused = refuse runDir}
                @?= Left (fromProfile runDir)
            runScripts (ProfileNotesRoot censusProfile) notesWorld {kindRefused = refuse runDir}
                @?= Left (fromProfile runDir)
    , testCase "a read refused under a named DIR is RootUnreadable from DIR, naming the path under it" $
        runScripts (dirNamed root) notesWorld {readRefused = refuse pollScript}
            @?= Left (RootUnreadable RootUnreadableData {source = RootFromDir, root, failure = refusedAt pollScript})
    , testCase
        ( "a profile row named like a generic row, or notes-root, is refused before the root is read: "
            <> "ProcedureNamesTaken, 2, where the root's error would otherwise come first"
        )
        $ do
            let failure = ScriptsTableProblem $ taken ["git-push"]
            -- An empty world has no root to list; a DIR with nothing there would be DirNotFound.
            runScripts (ProfileNotesRoot $ profileWith "git-push") emptyWorld @?= Left failure
            runScripts
                (DirNamed DirNamedData {dir = "/srv/example/none", census = Just $ profileWith "notes-root"})
                notesWorld
                @?= Left (ScriptsTableProblem $ taken ["notes-root"])
            exitCode (scriptsErrorExit failure) @?= exitCode UsageError
            exitCode (tableProblemExit $ taken ["git-push"]) @?= exitCode UsageError
    , testCase "a script that reads as Missing (gone between the listing and its read) is left out" $ do
        let gone candidate = if candidate == pollScript then Just Missing else Nothing
            world = notesWorld {readRefused = gone}
        report <- assertRight $ runScripts (ProfileNotesRoot censusProfile) world
        map (.file) report.rows @?= filter (/= pollScript) (map (.file) everyRow)
    , testCase "a script with CRLF line ends is classed as its LF twin is: a row's pattern ending in $ matches it" $ do
        let crlfScript = "/n/crlf.sh"
            lfScript = "/n/lf.sh"
            world =
                emptyWorld
                    { disk =
                        Map.fromList
                            [ (crlfScript, "gh api repos/example-org/example-repo/pulls/7\r\ndate\r\n")
                            , (lfScript, "gh api repos/example-org/example-repo/pulls/7\ndate\n")
                            ]
                    }
        report <- assertRight $ runScripts (DirNamed DirNamedData {dir = "/n", census = Nothing}) world
        -- gh-pr-read's last alternative and timestamp-read's pattern end in $, which matches before a line feed
        -- alone: classed on its raw text, with a return before each line feed, the CRLF file matched neither.
        map (\row -> (row.file, row.scriptClass, row.hint)) report.rows
            @?= [ (crlfScript, GenericGitHub, "gh api repos/example-org/example-repo/pulls/7")
                , (lfScript, GenericGitHub, "gh api repos/example-org/example-repo/pulls/7")
                ]
    , testCase
        ( "the walk never lists .git, a checkout, a link's target, a link named like a Markdown file, a skipped "
            <> "name, a binary, a .json file, a pipe, a pipe named like a Markdown file"
        )
        $ do
            report <- assertRight $ runScripts (ProfileNotesRoot censusProfile) notesWorld
            let files = map (.file) report.rows
            -- The fake's read of a pipe fails, so a walk that read the one named like a Markdown file would stop
            -- here, not list it.
            mapM_
                (\never -> assertBool never $ never `notElem` files)
                [gitHook, checkoutScript, snapshotScript, linkedMarkdown, binary, dataFile, pipe, pipeMarkdown]
            -- Following the link would list run-b's rows under it too (the fake lists and reads through a link, as
            -- the disk does).
            assertBool "no row lies under the link" $ not $ any ((link <> "/") `List.isPrefixOf`) files
    , testCase
        ( "every exit a scripts report produces is in its help's exit list, and only those; no GitHub call, as its "
            <> "request count (0) says"
        )
        $ do
            report <- assertRight $ runScripts (ProfileNotesRoot censusProfile) notesWorld
            -- A full and an empty report both exit Done, the help's only exit.
            let emptied =
                    ScriptsReport
                        { root = report.root
                        , profileTable = report.profileTable
                        , rows = []
                        , byClass = []
                        , byRunDir = []
                        }
            nub [scriptsExit report, scriptsExit emptied] @?= map fst scriptsExitHelp
            let (_, _, calls) =
                    runPureEff $ runFake notesWorld $ runFilesFake $ scripts $ ProfileNotesRoot censusProfile
            length (filter isGitHubCall calls) @?= scriptsRequests
    ]
  where
    dirNamed dir = DirNamed DirNamedData {dir, census = Just censusProfile}
    refusedAt path = FileFailure {path, problem = NoPermission}
    fromProfile path = RootUnreadable RootUnreadableData {source = RootFromProfile, root, failure = refusedAt path}
    taken = ProcedureNamesTaken . NE.fromList . map ProcedureName


-- | @census commands@.
commandsTests :: [TestTree]
commandsTests =
    [ testCase
        ( "by id: the fixture session gives six kept commands, one dropped, none unmatched; the rows equal the "
            <> "hand-written table and the golden"
        )
        $ do
            report <- assertRight . runCommands [ById censusSession] =<< sessionsWorld
            (report.sessions, report.commands, report.dropped, report.unmatched) @?= (1, 6, 1, 0)
            report.profileTable @?= ProfileTableUsed
            take (length matchedRows) report.rows @?= matchedRows
            length report.rows @?= length matchedRows + length zeroRows
            map (\row -> (row.procedure.unProcedureName, row.procedureClass, row.coveredBy)) (zeroRowsOf report)
                @?= zeroRows
            mapM_
                (\row -> assertEqual (T.unpack row.procedure.unProcedureName) (0, 0, []) (counts row))
                (zeroRowsOf report)
            exitCode (commandsExit report) @?= exitCode Done
            assertGolden "census-commands.json" report
    , testCase "a detached launch past the 400th character of a multi-line command is counted, its sample whole" $ do
        report <- assertRight . runCommands [ById censusSession] =<< sessionsWorld
        detached <- maybe (fail "no detached-gate-launch row") pure $ rowNamed "detached-gate-launch" report
        (detached.sessions, detached.commands) @?= (1, 1)
        sample <- case detached.samples of
            [held] -> pure held
            other -> fail $ "expected one sample, got " <> show other
        sample @?= longLaunch
        assertBool "the launch sits past the 400th character" $ T.length (fst $ T.breakOn "setsid" sample) > 400
        assertBool "the sample is kept whole" $ T.length sample > 400
    , testCase "by path: the same counts and matched rows, the session named by the jsonl's base name" $ do
        report <- assertRight . runCommands [ByPath censusSessionFile] =<< sessionsWorld
        (report.sessions, report.commands, take (length matchedRows) report.rows) @?= (1, 6, matchedRows)
    , testCase
        ( "no SESSION: every jsonl under every project dir, an executable one included, a row typed in three "
            <> "sessions; a stray file, a non-jsonl, a linked project dir, a directory, a link and a pipe named like "
            <> "a jsonl, and an executable and a pipe under the projects dir are passed over"
        )
        $ do
            report <- assertRight . runCommands [] =<< sessionsWorld
            -- The example session's two commands (true, in its jsonl and a subagent's) match no row; the other
            -- session's git status and the executable jsonl's git log match git-read; the census session's as by
            -- id. Reading the stray file, the non-jsonl, the pipe or the directory named like a jsonl would stop
            -- the run (none is a transcript); following the linked project dir or the link named like a jsonl
            -- would raise the session count above 4; passing the executable jsonl over would lower it.
            (report.sessions, report.commands, report.dropped, report.unmatched) @?= (4, 10, 1, 2)
            map (\row -> (row.procedure.unProcedureName, row.sessions, row.commands)) (take 3 report.rows)
                @?= [("git-read", 3, 4), ("code-search-read", 1, 2), ("bounded-poll-loop", 1, 1)]
    , testCase "no SESSION: a row three sessions typed counts each session once, by its own id, whatever it typed" $ do
        report <- assertRight . runCommands [] =<< sessionsWorld
        -- Keyed by one id for every file, git-read would count one session for its four commands.
        fmap (\row -> (row.sessions, row.commands)) (rowNamed "git-read" report) @?= Just (3, 4)
    , testCase "two files of one id, named by id and by path, are two sessions: the dedupe keys on the file" $ do
        world <- sessionsWorld
        let twin = projectsDir.unProjectsDir <> "/-srv-zeta-repo/census-session.jsonl"
            twinWorld = world {disk = Map.insert twin (assistantBash "git log -1") world.disk}
        report <- assertRight $ runCommands [ById censusSession, ByPath twin] twinWorld
        (report.sessions, report.commands) @?= (2, 7)
        -- A row counts its sessions by id, so the two files of one id are one session on the row.
        fmap (\row -> (row.sessions, row.commands)) (rowNamed "git-read" report) @?= Just (1, 3)
    , testCase "the commands keep their source through the read: the session jsonl's first, then the subagents'" $ do
        world <- sessionsWorld
        found <- assertRight $ runRead (sessionCommands projectsDir [ById censusSession]) world
        map (.session) found.bySession @?= [censusSession]
        map (\command -> (command.text, command.source)) (concatMap (.commands) found.bySession)
            @?= [ ("git status --short", FromSessionJsonl)
                , (longLaunch, FromSessionJsonl)
                , ("GH_TOKEN=example-value gh pr view 7", FromSessionJsonl)
                , ("for i in $(seq 1 3); do echo $i; done", FromSessionJsonl)
                , ("ls /srv/example/notes/run-a", FromSessionJsonl)
                , ("git status --short", FromSubagentJsonl)
                , ("make check 2>&1 | tail -n 5", FromSubagentJsonl)
                ]
    , testCase "one session named twice, by id and by path, is read once: one session, its commands once" $ do
        report <- assertRight . runCommands [ById censusSession, ByPath censusSessionFile] =<< sessionsWorld
        (report.sessions, report.commands, report.dropped) @?= (1, 6, 1)
        fmap (.sessions) (rowNamed "git-read" report) @?= Just 1
        fmap (.commands) (rowNamed "git-read" report) @?= Just 2
        fmap (.samples) (rowNamed "git-read" report) @?= Just ["git status --short"]
    , testCase "a credential-looking command is dropped before analysis and only counted: never matched or sampled" $ do
        report <- assertRight . runCommands [ById censusSession] =<< sessionsWorld
        report.dropped @?= 1
        mapM_ (\row -> mapM_ (assertNotContains "GH_TOKEN") row.samples) report.rows
        -- The dropped command, gh pr view 7 behind the token variable, would match gh-pr-read.
        fmap (.commands) (rowNamed "gh-pr-read" report) @?= Just 0
    , testCase
        ( "a profile row named like a generic row is refused before any session is looked up: ProcedureNamesTaken, "
            <> "2, where a session not found would otherwise come first"
        )
        $ do
            world <- sessionsWorld
            let failure = CommandsTableProblem $ ProcedureNamesTaken $ NE.fromList [ProcedureName "git-push"]
            runCommandsWith (profileWith "git-push") [ById $ SessionId "no-such-session"] world @?= Left failure
            exitCode (commandsErrorExit failure) @?= exitCode UsageError
    , testCase "no SESSION: an empty jsonl under a project dir is passed over and counted; named, it stops, 6" $ do
        world <- sessionsWorld
        report <- assertRight $ runCommands [] world
        report.emptyFiles @?= 1
        -- A second empty jsonl: the count counts, it does not flag.
        two <- assertRight $ runCommands [] world {disk = Map.insert secondEmptySessionFile "" world.disk}
        (two.emptyFiles, two.sessions) @?= (2, 4)
        -- A named transcript holds at least its first line: the empty one is NoRecord, as transcript usage says.
        let failure = TranscriptsUnread $ TranscriptUnreadable $ noRecord emptySessionFile
        runCommands [ByPath emptySessionFile] world @?= Left failure
        exitCode (commandsErrorExit failure) @?= exitCode Unreachable
        -- Named sessions pass nothing over, so the count is 0.
        byId <- assertRight $ runCommands [ById censusSession] world
        byId.emptyFiles @?= 0
    , testCase
        ( "no SESSION: an empty subagent jsonl stops the run as NoRecord naming it, 6; only a session's own jsonl "
            <> "is passed over"
        )
        $ do
            world <- sessionsWorld
            let emptySubagent = subagentsDir <> "/agent-empty.jsonl"
                failure =
                    TranscriptsUnread $
                        TranscriptUnreadable
                            TranscriptUnreadableData {path = emptySubagent, kind = SubagentJsonl, problem = NoRecord}
            -- The file is under the example session, which the bare run reads after the other project dir's sessions:
            -- the stop names the subagent's file, the session's own commands lost with it.
            runCommands [] world {disk = Map.insert emptySubagent "" world.disk} @?= Left failure
            exitCode (commandsErrorExit failure) @?= exitCode Unreachable
    , testCase
        ( "without a [census] table the generic rows alone: no Project row, the two profile rows gone; the report "
            <> "says NoProfileTable"
        )
        $ do
            world <- sessionsWorld
            report <- assertRight $ runCommandsOn Nothing [ById censusSession] world
            report.profileTable @?= NoProfileTable
            length report.rows @?= length zeroRows + length matchedRows - 2
            [row | row <- report.rows, row.procedureClass == Project] @?= []
            -- The make check command still matches code-search-read by its `| tail -n 5`, and the ls under the
            -- notes root matches code-search-read: nothing more is unmatched.
            (report.commands, report.unmatched) @?= (6, 0)
    , testCase "a session not found is 2; a projects dir that is not there is 6; the errors' exits by enumeration" $ do
        world <- sessionsWorld
        let missing = ById $ SessionId "no-such-session"
        runCommands [missing] world @?= Left (TranscriptsUnread $ TranscriptNotFound missing)
        runCommands [] emptyWorld @?= Left (TranscriptsUnread $ ProjectsDirUnlisted $ unlisted projectsDir Missing)
        mapM_
            (\(failure, expected) -> assertEqual (show failure) (exitCode expected) $ exitOf failure)
            [ (TranscriptNotFound missing, UsageError)
            , (ProjectsDirUnlisted $ unlisted projectsDir NoPermission, Unreachable)
            , (ProjectsPathUnread ProjectsPathUnreadData {path = projectDir, problem = NoPermission}, Unreachable)
            , (SubagentsDirUnlisted SubagentsDirUnlistedData {dir = subagentsDir, problem = NoPermission}, Unreachable)
            , (TranscriptUnreadable $ unreadable SessionJsonl censusSessionFile, Unreachable)
            ]
    , testCase "a Bash block whose command is not a string stops the read naming the file and its line, exit 6" $ do
        world <- sessionsWorld
        let bad =
                "{\"type\":\"assistant\",\"message\":{\"content\":"
                    <> "[{\"type\":\"tool_use\",\"name\":\"Bash\",\"input\":{\"command\":3}}]}}\n"
            broken = world {disk = Map.adjust (<> bad) censusSubagentFile world.disk}
        failure <- assertLeft $ runCommands [ById censusSession] broken
        exitCode (commandsErrorExit failure) @?= exitCode Unreachable
        case failure of
            TranscriptsUnread (TranscriptUnreadable unread) -> do
                (unread.path, unread.kind) @?= (censusSubagentFile, SubagentJsonl)
                -- The subagent file's five lines come first, so the appended line is the sixth.
                fmap (.line) (undecodableLine unread.problem) @?= Just 6
            other -> fail $ "expected TranscriptUnreadable, got " <> show other
    , testCase
        ( "a directory under the projects dir that cannot be listed, or an entry at either level whose kind cannot "
            <> "be read, stops the default run naming it, exit 6; a session jsonl that cannot be read names itself"
        )
        $ do
            world <- sessionsWorld
            let failure = TranscriptsUnread $ projectsPathRefused projectDir
            runCommands [] world {readRefused = refuse projectDir} @?= Left failure
            exitCode (commandsErrorExit failure) @?= exitCode Unreachable
            -- The kind read of the project dir itself, an entry directly under the projects dir, refused: the same
            -- error, before its listing.
            runCommands [] world {kindRefused = refuse projectDir} @?= Left failure
            -- The kind read of an entry named like a jsonl, refused.
            runCommands [] world {kindRefused = refuse censusSessionFile}
                @?= Left (TranscriptsUnread $ projectsPathRefused censusSessionFile)
            -- A jsonl the account may not read still answers its kind, so its read is what fails.
            runCommands [] world {readRefused = refuse censusSessionFile}
                @?= Left (TranscriptsUnread $ TranscriptUnreadable $ unreadable SessionJsonl censusSessionFile)
    , testCase
        ( "every exit a commands report produces is in its help's exit list, and only those; no GitHub call, as "
            <> "its request count (0) says"
        )
        $ do
            world <- sessionsWorld
            report <- assertRight $ runCommands [ById censusSession] world
            -- A full and an empty report both exit Done, the help's only exit.
            let emptied =
                    CommandsReport
                        { sessions = 0
                        , commands = 0
                        , dropped = 0
                        , unmatched = 0
                        , emptyFiles = 0
                        , profileTable = report.profileTable
                        , rows = []
                        }
            nub [commandsExit report, commandsExit emptied] @?= map fst commandsExitHelp
            let (_, _, calls) =
                    runPureEff $ runFake world $ runFilesFake $ commands $ commandsInput [ById censusSession]
            length (filter isGitHubCall calls) @?= commandsRequests
    ]
  where
    counts row = (row.sessions, row.commands, row.samples)
    zeroRowsOf report = drop (length matchedRows) report.rows
    projectsPathRefused path = ProjectsPathUnread ProjectsPathUnreadData {path, problem = NoPermission}
    exitOf failure = exitCode $ commandsErrorExit $ TranscriptsUnread failure
    unlisted dir problem = ProjectsDirUnlistedData {dir, problem}
    unreadable kind path = TranscriptUnreadableData {path, kind, problem = FileUnreadable NoPermission}
    noRecord path = TranscriptUnreadableData {path, kind = SessionJsonl, problem = NoRecord}
    undecodableLine = \case
        LineUndecodable held -> Just held
        _ -> Nothing


-- | The text forms and the stop lines.
textTests :: [TestTree]
textTests =
    [ testCase "scripts: the verdict with the counts, the class and run dir tables aligned, then one line per row" $ do
        report <- assertRight $ runScripts (ProfileNotesRoot censusProfile) notesWorld
        let text = renderScripts report
        assertVerdictAscii text
        take 10 (T.lines text)
            @?= [ "OK: 6 script files and 3 blocks under /srv/example/notes"
                , "class          rows"
                , "GenericShell      3"
                , "GenericGitHub     1"
                , "Project           3"
                , "OneOff            2"
                , "run dir  rows"
                , "run-a       6"
                , "run-b       2"
                , "(root)      1"
                ]
        map T.words (take 3 $ drop 10 $ T.lines text)
            @?= [ ["location", "run", "dir", "class", "hint"]
                , [T.pack gateScript, "run-a", "Project"] <> T.words "setsid nohup make check > /tmp/gate.log 2>&1 &"
                , [T.pack notesFile <> ":3", "run-a", "GenericGitHub", "gh", "pr", "checks", "7"]
                ]
        T.words (last $ T.lines text) @?= [T.pack topScript, "(root)", "OneOff", "echo", "top"]
        -- One verdict, four class lines under their heading, three run dir lines under theirs, the rows'
        -- heading and nine rows.
        length (T.lines text) @?= 1 + 5 + 4 + 1 + length everyRow
    , testCase "scripts without the profile's table: the verdict opens WARN and the second line says why" $ do
        report <- assertRight $ runScripts (DirNamed DirNamedData {dir = root, census = Nothing}) notesWorld
        let text = renderScripts report
        assertVerdictAscii text
        take 2 (T.lines text)
            @?= [ "WARN: 7 script files and 3 blocks under /srv/example/notes"
                , "WARN: no [census] table in use: the profile's rows and the notes-root row are not in the table, "
                    <> "so no row is Project, and no skip-dirs pattern passed a directory over"
                ]
    , testCase "scripts: a row whose hint is empty (every line skipped) prints (none) in the hint column" $ do
        let quiet =
                ScriptRow {file = "/n/quiet.sh", runDir = Nothing, scriptClass = OneOff, hint = "", kind = WholeFile}
            report =
                ScriptsReport
                    { root = "/n"
                    , profileTable = ProfileTableUsed
                    , rows = [quiet]
                    , byClass = []
                    , byRunDir = []
                    }
        T.words (last $ T.lines $ renderScripts report) @?= ["/n/quiet.sh", "(root)", "OneOff", "(none)"]
    , testCase
        ( "commands: the verdict with the counts, one line per row in rank order with its cover, then the "
            <> "samples, cut to 200 characters, a newline shown as ?"
        )
        $ do
            report <- assertRight . runCommands [ById censusSession] =<< sessionsWorld
            let text = renderCommands report
            assertVerdictAscii text
            take 1 (T.lines text) @?= ["OK: 6 commands in 1 session, 1 dropped as credential-looking, 0 unmatched"]
            map T.words (take 5 $ drop 1 $ T.lines text)
                @?= [ ["procedure", "class", "sessions", "commands", "covered", "by"]
                    , ["code-search-read", "GenericShell", "1", "2", "(none)"]
                    , ["git-read", "GenericShell", "1", "2", "(none)"]
                    , ["bounded-poll-loop", "GenericShell", "1", "1", "(none)"]
                    , ["detached-gate-launch", "GenericShell", "1", "1", "gate", "launch"]
                    ]
            let samples = dropWhile (/= "samples:") $ T.lines text
            take 7 samples
                @?= [ "samples:"
                    , "code-search-read"
                    , "    ls /srv/example/notes/run-a"
                    , "git-read"
                    , "    git status --short"
                    , "bounded-poll-loop"
                    , "    for i in $(seq 1 3); do echo $i; done"
                    ]
            -- The detached launch's sample: its newlines print as ?, and 204 is the four-space indent plus the
            -- 200-character cut.
            detachedLine <- case dropWhile (/= "detached-gate-launch") samples of
                _ : line : _ -> pure line
                _ -> assertFailure "no detached-gate-launch sample line"
            assertContains "    set -o pipefail?printf" detachedLine
            T.length detachedLine @?= 4 + 200
            assertNotContains "\n" detachedLine
    , testCase "commands: the verdict names the empty session files passed over when there are any, one or more" $ do
        world <- sessionsWorld
        one <- assertRight $ runCommands [] world
        take 1 (T.lines $ renderCommands one)
            @?= [ "OK: 10 commands in 4 sessions, 1 dropped as credential-looking, 2 unmatched, 1 empty file "
                    <> "passed over"
                ]
        two <- assertRight $ runCommands [] world {disk = Map.insert secondEmptySessionFile "" world.disk}
        take 1 (T.lines $ renderCommands two)
            @?= [ "OK: 10 commands in 4 sessions, 1 dropped as credential-looking, 2 unmatched, 2 empty files "
                    <> "passed over"
                ]
    , testCase "commands without the profile's table: the verdict opens WARN and the second line says why" $ do
        world <- sessionsWorld
        report <- assertRight $ runCommandsOn Nothing [ById censusSession] world
        let text = renderCommands report
        assertVerdictAscii text
        take 2 (T.lines text)
            @?= [ "WARN: 6 commands in 1 session, 1 dropped as credential-looking, 0 unmatched"
                , "WARN: no [census] table in use: the profile's rows and the notes-root row are not in the table, "
                    <> "so no row is Project"
                ]
    , testCase
        ( "each stop's printed line, exactly: a DIR not found, the root or a path under it refused from each "
            <> "source, a row's name taken (one line per name), a session not found"
        )
        $ do
            renderStops (scriptsStops "census scripts" profileFile $ DirNotFound "/n")
                @?= "agent-session-tools: census scripts: no directory at DIR (/n); nothing is there, or it is not a "
                    <> "directory (a symbolic link is not followed); give a directory's path.\n"
            renderStops (scriptsStops "census scripts" profileFile $ unreadable RootFromProfile "/n/a.sh")
                @?= "agent-session-tools: census scripts: a path under the profile's [census] notes-root could not be "
                    <> "read (/n/a.sh); permission denied; check its permissions.\n"
            renderStops (scriptsStops "census scripts" profileFile $ unreadable RootFromProfile "/n")
                @?= "agent-session-tools: census scripts: the profile's [census] notes-root could not be read (/n); "
                    <> "permission denied; check its permissions.\n"
            renderStops (scriptsStops "census scripts" profileFile $ unreadable RootFromDir "/n")
                @?= "agent-session-tools: census scripts: DIR could not be read (/n); permission denied; check its "
                    <> "permissions.\n"
            renderStops (scriptsStops "census scripts" profileFile $ unreadable RootFromDir "/n/a.sh")
                @?= "agent-session-tools: census scripts: a path under DIR could not be read (/n/a.sh); permission "
                    <> "denied; check its permissions.\n"
            renderStops (scriptsStops "census scripts" profileFile $ ScriptsTableProblem $ taken ["git-push"])
                @?= "agent-session-tools: census scripts: the [census.procedures] row git-push is named like a "
                    <> "generic row or notes-root (/srv/example/profiles/example.toml); the generic rows' names, and "
                    <> "notes-root, are taken; rename the row.\n"
            -- Two taken names: one line per name, in name order, the profile's file the site of each.
            renderStops (commandsStops "census commands" profileFile projectsDir $ bothTaken ["git-push", "notes-root"])
                @?= "agent-session-tools: census commands: the [census.procedures] row git-push is named like a "
                    <> "generic row or notes-root (/srv/example/profiles/example.toml); the generic rows' names, and "
                    <> "notes-root, are taken; rename the row.\n"
                    <> "agent-session-tools: census commands: the [census.procedures] row notes-root is named like a "
                    <> "generic row or notes-root (/srv/example/profiles/example.toml); the generic rows' names, and "
                    <> "notes-root, are taken; rename the row.\n"
            renderStops (commandsStops "census commands" profileFile projectsDir $ TranscriptsUnread notFound)
                @?= "agent-session-tools: census commands: no session s (/srv/example/.claude/projects); "
                    <> "no s.jsonl in any directory beneath it; check the id, or give the jsonl's path.\n"
    ]
  where
    unreadable source path =
        RootUnreadable
            RootUnreadableData {source, root = "/n", failure = FileFailure {path, problem = NoPermission}}
    taken = ProcedureNamesTaken . NE.fromList . map ProcedureName
    bothTaken = CommandsTableProblem . taken
    notFound = TranscriptNotFound $ ById $ SessionId "s"
    -- The profile's file, which a table problem's stop names as the file to edit.
    profileFile = "/srv/example/profiles/example.toml"


-- | The notes world's root.
root :: FilePath
root = notesRoot.unNotesRoot


-- | The script directly under the root.
topScript :: FilePath
topScript = root <> "/top.sh"


-- | The detached-launch script of run-a, which also runs the profile's
-- @make check@.
gateScript :: FilePath
gateScript = root <> "/run-a/gate.sh"


-- | The Markdown file of run-a with the fenced blocks.
notesFile :: FilePath
notesFile = root <> "/run-a/notes.md"


-- | The poll script of run-a.
pollScript :: FilePath
pollScript = root <> "/run-a/poll.sh"


-- | A script of run-a whose name matches the profile's @skip-dirs@
-- pattern; that pattern applies only to directory names, so the file
-- is counted.
skipNamedScript :: FilePath
skipNamedScript = root <> "/run-a/snapshot.sh"


-- | A script inside the checkout under run-a, passed over whole.
checkoutScript :: FilePath
checkoutScript = root <> "/run-a/repo/build.sh"


-- | A script inside the snapshot directory, which the profile's
-- @skip-dirs@ passes over.
snapshotScript :: FilePath
snapshotScript = root <> "/run-a/notes-snapshot-1/old.sh"


-- | The link under run-a, pointing at run-b.
link :: FilePath
link = root <> "/run-a/latest"


-- | A link under run-a named like a Markdown file, pointing at the
-- Markdown file: a link is never read, whatever its name.
linkedMarkdown :: FilePath
linkedMarkdown = root <> "/run-a/linked.md"


-- | The executable with no extension under run-b.
checkScript :: FilePath
checkScript = root <> "/run-b/check"


-- | The plain Python file under run-b.
plainScript :: FilePath
plainScript = root <> "/run-b/plain.py"


-- | An executable JSON file under run-b, never a script by its name.
dataFile :: FilePath
dataFile = root <> "/run-b/data.json"


-- | An executable binary under run-b.
binary :: FilePath
binary = root <> "/run-b/tool"


-- | A named pipe under run-b called like a script: another kind, never
-- a row.
pipe :: FilePath
pipe = root <> "/run-b/notes.sh"


-- | A named pipe under run-b called like a Markdown file, which the
-- walk would read for its blocks were it a file: passed over by its
-- kind before any read (the fake's read of it fails).
pipeMarkdown :: FilePath
pipeMarkdown = root <> "/run-b/pipe.md"


-- | A script inside the root's own @.git@, never entered.
gitHook :: FilePath
gitHook = root <> "/.git/hooks/x.sh"


-- | The notes world: the fake disk under 'root'.
notesWorld :: World
notesWorld =
    emptyWorld
        { disk =
            Map.fromList
                [ (topScript, "#!/bin/sh\n# a comment\nset -eu\necho top\n")
                , (gateScript, "#!/usr/bin/env bash\nsetsid nohup make check > /tmp/gate.log 2>&1 &\n")
                , (notesFile, TE.encodeUtf8 notesText)
                , (pollScript, "until grep -q EXIT= /tmp/x.log; do sleep 5; done\n")
                , (skipNamedScript, "make check\n")
                , (root <> "/run-a/repo/.git/HEAD", "ref: refs/heads/main\n")
                , (checkoutScript, "make check\n")
                , (snapshotScript, "make check\n")
                , (checkScript, "#!/bin/sh\nmake check\n")
                , (plainScript, "print(\"hi\")\n")
                , (dataFile, "{}\n")
                , (binary, "\127ELF\0\0binary")
                , (gitHook, "make check\n")
                ]
        , executables = [checkScript, dataFile, binary]
        , links = Map.fromList [(link, root <> "/run-b"), (linkedMarkdown, notesFile)]
        , otherPaths = [pipe, pipeMarkdown]
        }


-- | The Markdown file's text, one line per element so the fences' lines
-- are read off: the blocks open at lines 3 (sh), 7 (haskell), 11 (no
-- tag), 16 (bash), 19 (console) and 22 (sh, never closed).
notesText :: T.Text
notesText =
    T.unlines
        [ "# Notes"
        , ""
        , "```sh"
        , "gh pr checks 7"
        , "```"
        , ""
        , "```haskell"
        , "main = pure ()"
        , "```"
        , ""
        , "```"
        , "# a comment"
        , "echo nothing"
        , "```"
        , ""
        , "```bash"
        , "git push origin HEAD"
        , "```"
        , "```console"
        , "$ nohup sleep 1 &"
        , "```"
        , "```sh"
        , "gh pr view 1"
        ]


-- | The rows by hand, in walk order: run-a's gate script (the
-- profile's row makes it Project), the three counted blocks of the
-- Markdown file, the poll script, the script named like the skip
-- pattern; run-b's executable check and plain Python file; the script
-- directly under the root.
everyRow :: [ScriptRow]
everyRow =
    [ row gateScript (Just "run-a") Project "setsid nohup make check > /tmp/gate.log 2>&1 &" WholeFile
    , row notesFile (Just "run-a") GenericGitHub "gh pr checks 7" (FencedBlock 3)
    , row notesFile (Just "run-a") GenericShell "git push origin HEAD" (FencedBlock 16)
    , row notesFile (Just "run-a") GenericShell "$ nohup sleep 1 &" (FencedBlock 19)
    , row pollScript (Just "run-a") GenericShell "until grep -q EXIT= /tmp/x.log; do sleep 5; done" WholeFile
    , row skipNamedScript (Just "run-a") Project "make check" WholeFile
    , row checkScript (Just "run-b") Project "make check" WholeFile
    , row plainScript (Just "run-b") OneOff "print(\"hi\")" WholeFile
    , row topScript Nothing OneOff "echo top" WholeFile
    ]
  where
    row file runDir scriptClass hint kind = ScriptRow {file, runDir, scriptClass, hint, kind}


-- | The multi-line launch command of the fixture, as the file spells
-- it: a @set -o pipefail@ line, seven printf lines, then the detached
-- launch past the 400th character.
longLaunch :: T.Text
longLaunch =
    T.intercalate "\n" $
        ["set -o pipefail"]
            <> [ "printf '%s\\n' 'example gate line 0" <> T.pack (show number) <> "' >> /tmp/example-gate.out"
               | number <- [1 .. 7 :: Int]
               ]
            <> ["setsid nohup sh -c 'true' > /tmp/example-gate.out 2>&1 &"]


-- | The seven rows with a command, by hand, in rank order: the two
-- rows with two commands each, then the five with one each; within
-- each group, by name; each with the tool command that covers it.
matchedRows :: [ProcedureRow]
matchedRows =
    [ matched "code-search-read" GenericShell Nothing 2 ["ls /srv/example/notes/run-a"]
    , matched "git-read" GenericShell Nothing 2 ["git status --short"]
    , matched "bounded-poll-loop" GenericShell Nothing 1 ["for i in $(seq 1 3); do echo $i; done"]
    , matched "detached-gate-launch" GenericShell (Just GateLaunchCover) 1 [longLaunch]
    , matched "make-check" Project Nothing 1 ["make check 2>&1 | tail -n 5"]
    , matched "notes-root" Project Nothing 1 ["ls /srv/example/notes/run-a"]
    , matched "shell-for-loop" GenericShell Nothing 1 ["for i in $(seq 1 3); do echo $i; done"]
    ]
  where
    matched name procedureClass coveredBy count samples =
        ProcedureRow
            { procedure = ProcedureName name
            , procedureClass
            , coveredBy
            , sessions = 1
            , commands = count
            , samples
            }


-- | The rows no command matched, by name, each with its class and its
-- covering command.
zeroRows :: [(T.Text, ProcedureClass, Maybe CoveringCommand)]
zeroRows =
    [ ("claude-hooks", GenericShell, Nothing)
    , ("curl-external", GenericShell, Nothing)
    , ("exit-marker-wait", GenericShell, Just GateWaitCover)
    , ("gh-bot-comment-poll", GenericGitHub, Just WatchCover)
    , ("gh-ci-failed-log", GenericGitHub, Just ChecksClassifyCover)
    , ("gh-ci-rerun", GenericGitHub, Just ChecksRerunCover)
    , ("gh-ci-status-poll", GenericGitHub, Just ChecksStatusCover)
    , ("gh-pr-files-paginate", GenericGitHub, Just PrFilesCover)
    , ("gh-pr-open-edit", GenericGitHub, Just PrOpenCover)
    , ("gh-pr-read", GenericGitHub, Nothing)
    , ("gh-pr-review-merge", GenericGitHub, Nothing)
    , ("gh-review-threads", GenericGitHub, Just ThreadsCover)
    , ("git-commit", GenericShell, Just CommitCover)
    , ("git-fixup-autosquash", GenericShell, Nothing)
    , ("git-merge-resolve", GenericShell, Nothing)
    , ("git-push", GenericShell, Nothing)
    , ("git-stage-hunk", GenericShell, Nothing)
    , ("git-write-ops", GenericShell, Nothing)
    , ("heredoc-write", GenericShell, Nothing)
    , ("hspec-eval-comment", GenericShell, Nothing)
    , ("jq-json", GenericShell, Nothing)
    , ("memory-file-maintenance", GenericShell, Nothing)
    , ("mermaid-render", GenericShell, Just DiagramRenderCover)
    , ("nix-develop-wrapper", GenericShell, Nothing)
    , ("nix-shell-tool", GenericShell, Nothing)
    , ("notify-send", GenericShell, Nothing)
    , ("process-inspect", GenericShell, Just PsCover)
    , ("python-inline", GenericShell, Nothing)
    , ("sandboxed-home-test", GenericShell, Nothing)
    , ("spike-scratch-dir", GenericShell, Nothing)
    , ("timestamp-read", GenericShell, Nothing)
    , ("tmp-log-tail", GenericShell, Nothing)
    , ("tmux-send-keys", GenericShell, Nothing)
    , ("tool-results-read", GenericShell, Nothing)
    , ("transcript-jsonl-mining", GenericShell, Just TranscriptUsageCover)
    ]


-- | The sessions world: the census session and the example session
-- under one project dir; under a directory sorted before it, another
-- session holding one @git status@, an executable jsonl holding one
-- @git log@, an empty jsonl, a link named like a jsonl and a named
-- pipe named like a jsonl; a non-jsonl under the project dir; directly
-- under the projects dir, a stray file, an executable, a named pipe
-- and a link to the project dir; and a directory named like a jsonl
-- under the project dir.
sessionsWorld :: IO World
sessionsWorld = do
    census <- fixture "census-session.jsonl"
    censusSubagent <- fixture "census-session/subagents/agent-0123456789abcdef2.jsonl"
    example <- fixture "example-session.jsonl"
    exampleSubagent <- fixture "example-session/subagents/agent-0123456789abcdef0.jsonl"
    pure
        emptyWorld
            { disk =
                Map.fromList
                    [ (censusSessionFile, census)
                    , (censusSubagentFile, censusSubagent)
                    , (sessionFile, example)
                    , (subagentsDir <> "/agent-0123456789abcdef0.jsonl", exampleSubagent)
                    , (otherSessionFile, "{\"type\":\"mode\"}\n" <> assistantBash "git status")
                    , (executableSessionFile, assistantBash "git log -1")
                    , (emptySessionFile, "")
                    , (projectDir <> "/notes.txt", "not a transcript")
                    , (projectDir <> "/not-a-session.jsonl/inside.txt", "a directory named like a jsonl")
                    , (projectsDir.unProjectsDir <> "/stray.txt", "not a directory")
                    , (projectsDir.unProjectsDir <> "/tool", "#!/bin/sh\n")
                    ]
            , executables = [executableSessionFile, projectsDir.unProjectsDir <> "/tool"]
            , links =
                Map.fromList
                    [ (projectsDir.unProjectsDir <> "/-srv-linked-repo", projectDir)
                    , (anotherProjectDir <> "/linked-session.jsonl", censusSessionFile)
                    ]
            , otherPaths = [anotherProjectDir <> "/pipe-session.jsonl", projectsDir.unProjectsDir <> "/pipe"]
            }
  where
    fixture name = LBS.toStrict <$> fixtureFile ("transcript/" <> name)


-- | The project dir sorted before the fixture session's.
anotherProjectDir :: FilePath
anotherProjectDir = projectsDir.unProjectsDir <> "/-srv-another-repo"


-- | The other session's jsonl, under 'anotherProjectDir': a record of
-- another type, then one @git status@.
otherSessionFile :: FilePath
otherSessionFile = anotherProjectDir <> "/other-session.jsonl"


-- | A jsonl carrying the execute bit under 'anotherProjectDir', read
-- like any other: one @git log@.
executableSessionFile :: FilePath
executableSessionFile = anotherProjectDir <> "/exec-session.jsonl"


-- | An empty jsonl under 'anotherProjectDir': the file the harness
-- makes before it writes a session's first record.
emptySessionFile :: FilePath
emptySessionFile = anotherProjectDir <> "/empty-session.jsonl"


-- | A second empty jsonl under 'anotherProjectDir', which a case adds
-- to the world: the count of the files passed over, and its plural.
secondEmptySessionFile :: FilePath
secondEmptySessionFile = anotherProjectDir <> "/empty-session-2.jsonl"


-- | One transcript line: an assistant record whose content holds one
-- @Bash@ tool use with the command.
assistantBash :: T.Text -> ByteString
assistantBash command =
    TE.encodeUtf8 $
        "{\"type\":\"assistant\",\"message\":{\"content\":[{\"type\":\"tool_use\",\"id\":\"t\",\"name\":\"Bash\","
            <> "\"input\":{\"command\":\""
            <> command
            <> "\"}}]}}\n"


-- | The Build module's @[census]@ table plus one procedure row with the
-- given name, whose pattern is @git status@.
profileWith :: T.Text -> CensusProfile
profileWith name =
    censusProfile {procedures = Map.insert (ProcedureName name) Procedure {commandPattern, logic = "f"} rows}
  where
    rows = censusProfile.procedures
    commandPattern = either (error . T.unpack) id $ parsePattern "git status"


-- | @scripts@ on the world.
runScripts :: ScriptsInput -> World -> Either ScriptsError ScriptsReport
runScripts input = runRead (scripts input)


-- | @commands@'s input for the sessions as named, under the fake
-- projects dir with the Build module's table.
commandsInput :: [SessionRef] -> CommandsInput
commandsInput sessions = CommandsInput {projectsDir, sessions, census = Just censusProfile}


-- | @commands@ on the world for the sessions as named, with the Build
-- module's table.
runCommands :: [SessionRef] -> World -> Either CommandsError CommandsReport
runCommands = runCommandsOn (Just censusProfile)


-- | @commands@ on the world for the sessions as named, with the given
-- table.
runCommandsWith :: CensusProfile -> [SessionRef] -> World -> Either CommandsError CommandsReport
runCommandsWith census = runCommandsOn (Just census)


-- | @commands@ on the world for the sessions as named, with a table or
-- none.
runCommandsOn :: Maybe CensusProfile -> [SessionRef] -> World -> Either CommandsError CommandsReport
runCommandsOn census sessions = runRead (commands CommandsInput {projectsDir, sessions, census})


-- | A read over 'Files' on the fakes, its answer alone.
runRead :: Eff '[Files, State World, State [FakeCall]] a -> World -> a
runRead program world = let (got, _, _) = runPureEff $ runFake world $ runFilesFake program in got


-- | The report's row of the name, when it has one.
rowNamed :: T.Text -> CommandsReport -> Maybe ProcedureRow
rowNamed name report = case [row | row <- report.rows, row.procedure == ProcedureName name] of
    [row] -> Just row
    _ -> Nothing


-- | A disk that refuses to read, list or read the kind of the one path.
refuse :: FilePath -> FilePath -> Maybe FileProblem
refuse refused candidate = if candidate == refused then Just NoPermission else Nothing
