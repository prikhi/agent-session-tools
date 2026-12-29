{- | The command line: a table of argument lists and the commands they
parse to, help and version at every level, the refusals of each
validated flag and argument, a round trip from generated invocations to
arguments and back, and the laws of docs/agents/cli.md over every
command the program's help lists, read through 'parseArgv': every help
is ASCII, says what its exit codes mean, states its request count and
its state files; the exits in a help are the one list in the command's
spec module, tied to the report's exit function; every command has a
row in the parse table.
-}
module AgentSessionTools.CliTest
    ( tests
    ) where

import Control.Monad (forM_)
import Data.Char (isDigit)
import Data.List (isSuffixOf)
import Data.List.NonEmpty (NonEmpty (..))
import Data.Text (Text)
import Data.Time.Format.ISO8601 (iso8601Show)
import Hedgehog (Gen, forAll, property, (===))
import System.Exit (ExitCode (..))
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertEqual, assertFailure, testCase, (@?=))
import Test.Tasty.Hedgehog (testProperty)

import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T
import Hedgehog.Gen qualified as Gen
import Hedgehog.Range qualified as Range

import AgentSessionTools.Assert (assertContains, assertLeft, assertNotContains, assertPlainAscii)
import AgentSessionTools.Build (branch, gateName, gateNames, times, title, utc, word)
import AgentSessionTools.Census.Types (CommandsOptions (..), CoveringCommand, ScriptsOptions (..), coveringCommandWords)
import AgentSessionTools.Checks.Types (CheckScope (..), WriteMode (..), logTailLength)
import AgentSessionTools.Cli (parseArgv)
import AgentSessionTools.Cli.Census
    ( commandsCommand
    , commandsExitHelp
    , commandsRequests
    , scriptsCommand
    , scriptsExitHelp
    , scriptsRequests
    )
import AgentSessionTools.Cli.Checks
    ( checksStatusExitHelp
    , checksStatusRequests
    , classifyExitHelp
    , classifyRequests
    , rerunExitHelp
    , rerunRequests
    , rerunRequestsAtMost
    )
import AgentSessionTools.Cli.Commit (commitCommand, commitExitHelp, commitRequests)
import AgentSessionTools.Cli.Doctor (doctorExitHelp, doctorRequests, scanExitHelp, scanRequests)
import AgentSessionTools.Cli.Gate
    ( forgetExitHelp
    , gateRequests
    , launchExitHelp
    , logExitHelp
    , psExitHelp
    , psRequests
    , runExitHelp
    , statusExitHelp
    , waitExitHelp
    )
import AgentSessionTools.Cli.Mutate (mutateCommand, mutateExitHelp, mutateRequests)
import AgentSessionTools.Cli.Pull
    ( bodyCommand
    , bodyCurrentRequests
    , bodyExitHelp
    , bodyRequests
    , filesCommand
    , filesExitHelp
    , filesRequests
    , openCommand
    , openExitHelp
    , openRequests
    , readyCommand
    , readyExitHelp
    , readyRequests
    , updateCommand
    , updateExitHelp
    , updateRequests
    )
import AgentSessionTools.Cli.Threads (threadsExitHelp, threadsRequests)
import AgentSessionTools.Cli.Transcript (turnsExitHelp, turnsRequests, usageExitHelp, usageRequests)
import AgentSessionTools.Cli.Types
    ( BodyOptions (..)
    , ChecksStatusOptions (..)
    , ClassifyOptions (..)
    , Command (..)
    , CommandLineError (..)
    , FilesOptions (..)
    , GateCommandOptions (..)
    , Invocation (..)
    , OpenOptions (..)
    , Parsed (..)
    , ReadyOptions (..)
    , RerunOptions (..)
    , Shared (..)
    , ThreadsOptions (..)
    , UpdateOptions (..)
    , WaitOptions (..)
    , WatchOptions (..)
    )
import AgentSessionTools.Cli.Watch (watchExitHelp, watchRequests)
import AgentSessionTools.Commit.Types (CommitOptions (..))
import AgentSessionTools.Exit (Exit (NotFinished), exitCode)
import AgentSessionTools.Gate.Types (GateName (unGateName))
import AgentSessionTools.GitHub.Checks (JobName (..))
import AgentSessionTools.GitHub.Pull (Title (unTitle))
import AgentSessionTools.GitHub.Types (Branch (unBranch), PullNumber (..), Readiness (..), Seconds (..))
import AgentSessionTools.HelpText (commandWords, flagWords, helpOf, programCommands, programFlags)
import AgentSessionTools.Mutate (logsDirectory, worktreePath)
import AgentSessionTools.Mutate.Types (MutateOptions (..))
import AgentSessionTools.Process (Argv (..))
import AgentSessionTools.Profile (ProfileName (..))
import AgentSessionTools.Pull.Types (BodyFile (..), BodySource (..))
import AgentSessionTools.State (StateDir (..))
import AgentSessionTools.Threads (ThreadSelection (..))
import AgentSessionTools.Transcript.Types
    ( SessionId (..)
    , SessionRef (..)
    , TurnCount (..)
    , TurnsOptions (..)
    , UsageOptions (..)
    )
import AgentSessionTools.Watch.Types (WaitMode (..), WaitSettings (..), WakeRule (..), wakeRuleName)


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Cli"
        [ testGroup "parse table" $ map parsesTo table
        , testGroup "help and version" helpTests
        , testGroup "refusals" refusals
        , testProperty "an invocation rendered as arguments parses back to itself" $ property $ do
            invocation <- forAll invocations
            parseArgv (render invocation) === Right (Run invocation)
        , testCase "no command, and an unknown one, are usage errors naming the commands" $ do
            none <- assertLeft $ parseArgv []
            none.commandWords @?= []
            assertContains "doctor" $ T.pack none.problem
            unknown <- assertLeft $ parseArgv ["bogus"]
            unknown.problem
                @?= "unknown command bogus; give one of: doctor, scan, gate, ps, threads, checks, watch, pr, "
                    <> "transcript, census, commit, mutate"
            lateUnknown <- assertLeft $ parseArgv ["--json", "bogus"]
            lateUnknown.problem @?= unknown.problem
            inGroup <- assertLeft $ parseArgv ["gate", "bogus"]
            inGroup.commandWords @?= ["gate"]
            inGroup.problem @?= "unknown command bogus; give one of: launch, run, wait, status, log, forget"
        , testCase "a bad NAME is a usage error in the parser's words alone, with no wrapping around them" $ do
            usage <- assertLeft $ parseArgv ["gate", "launch", "a/b", "--", "true"]
            usage.commandWords @?= ["gate", "launch"]
            usage.problem @?= "a gate name has only letters, digits, dot, underscore and dash: a/b"
        , testGroup "laws" lawTests
        ]


-- | The laws over every command the program's help lists, each command
-- its own case.
lawTests :: [TestTree]
lawTests =
    [ testCase "every command has a row in the parse table" $
        [unwords path | path <- programCommands, path `notElem` map (commandPath . fst) table] @?= []
    , testCase "the help's command list is read (positive control: the same case made valid, so the check passes)" $ do
        commandWords
            ( "t [COMMAND] ... [OPTIONS]\n  Tools.\n\nCommands:\n  post   Post it, at length\n"
                <> "         and on.\n  list   List them\n\n  -? --help  Help\n"
            )
            @?= ["post", "list"]
        commandWords "t post [OPTIONS]\n  Post it.\n\nCommon flags:\n  -v --verbose  Log\n" @?= []
        programCommands
            @?= [["doctor"], ["scan"]]
                <> map (\commandWord -> ["gate", commandWord]) gateWords
                <> [["ps"], ["threads"]]
                <> map (\commandWord -> ["checks", commandWord]) checksWords
                <> [["watch"]]
                <> map (\commandWord -> ["pr", commandWord]) prWords
                <> map (\commandWord -> ["transcript", commandWord]) transcriptWords
                <> map (\commandWord -> ["census", commandWord]) censusWords
                <> [["commit"], ["mutate"]]
    , testCase "the help's flags are read from its flag table alone: a flag spelled in the description is not one" $ do
        flagWords
            ( "t post [OPTIONS]\n  Post it; --profile and --json go before --; every word\n"
                <> "  after -- belongs to CMD.\n\nCommon flags:\n     --profile=NAME  Use this\n"
                <> "     --json          JSON\n  -? --help          Help\n"
            )
            @?= ["profile", "json"]
        -- --bound is gate wait's and watch's, --dry-run checks rerun's and the pr writes', each counted once.
        programFlags
            @?= [ "profile"
                , "json"
                , "bound"
                , "unresolved"
                , "all"
                , "dry-run"
                , "since"
                , "wait"
                , "wake"
                , "title"
                , "body"
                , "base"
                , "draft"
                , "current"
                , "last"
                , "message-file"
                ]
    , testGroup
        "a command's help is ASCII, says what its exit codes mean, and states its request count and state files"
        [ testCase (unwords path) $ do
            help <- maybe (assertFailure "no help") pure $ helpOf path
            assertPlainAscii help
            exitProblems help @?= []
            -- cmdargs wraps the help at its own width: the check reads it as one line.
            let flat = T.unwords $ T.words help
            assertContains "Requests per run: " flat
            assertContains "State files: " flat
        | path <- programCommands
        ]
    , testCase
        ( "scan's help says the missing-merge-base clause holds with or without a [scratch] table, the fetch"
            <> " then a second scan, what to do with no default-base, the act rule and where the other cases are"
        )
        $ do
            scanHelp <- flatHelp ["scan"]
            assertContains "with a [scratch] table or without, the verdict line ends with" scanHelp
            assertContains "a fetch of that base: run it, then scan again" scanHelp
            assertContains
                "the ref is origin/HEAD and no next line prints: set default-base and run scan again"
                scanHelp
            assertContains
                "Act on a `scratch`, `commit` or `added` line only when the verdict names no missing merge base"
                scanHelp
            assertContains "lists no branch at all (a repository's first push)" scanHelp
            assertContains "when it lists branches but not the base, fix default-base, then scan again" scanHelp
            assertContains "are in the README's scan section" scanHelp
    , testCase
        ( "pr open's help says it refuses before anything is sent, what a failed fetch means, and that the"
            <> " orphan's way out ends in a push and a second open"
        )
        $ do
            openHelp <- flatHelp ["pr", "open"]
            assertContains "it refuses before anything is sent" openHelp
            assertContains
                "the fetch fails with couldn't find remote ref, origin has no branch B: check B's name"
                openHelp
            assertContains "a merge, a push, then the open again" openHelp
            assertContains "except a base with no merge base here under scratch patterns, refused before" openHelp
    , testCase "help without exit codes is found; codes pass (positive control)" $ do
        exitProblems "Check the config. Reports a challenge." @?= noCodes
        exitProblems "Do it. Exits: 0 done, 1 broken." @?= []
        exitProblems "Do it. Exits: when it fails" @?= noCodes
    , testCase "the request count in each help is the command's constant, the one checked against the fake" $ do
        requestsIn <$> helpOf ["doctor"] @?= Just doctorRequests
        requestsIn <$> helpOf ["scan"] @?= Just scanRequests
        forM_ gateWords $ \commandWord ->
            assertEqual commandWord (Just gateRequests) $ requestsIn <$> helpOf ["gate", commandWord]
        requestsIn <$> helpOf ["ps"] @?= Just psRequests
        requestsIn <$> helpOf ["threads"] @?= Just threadsRequests
        requestsIn <$> helpOf ["checks", "status"] @?= Just checksStatusRequests
        requestsIn <$> helpOf ["checks", "classify"] @?= Just classifyRequests
        requestsIn <$> helpOf ["checks", "rerun"] @?= Just rerunRequests
        (checksStatusRequests, classifyRequests, rerunRequests) @?= (1, 1, 4)
        requestsIn <$> helpOf ["watch"] @?= Just watchRequests
        watchRequests @?= 1
        requestsIn <$> helpOf ["pr", "open"] @?= Just openRequests
        requestsIn <$> helpOf ["pr", "ready"] @?= Just readyRequests
        requestsIn <$> helpOf ["pr", "body"] @?= Just bodyRequests
        requestsIn <$> helpOf ["pr", "files"] @?= Just filesRequests
        requestsIn <$> helpOf ["pr", "update"] @?= Just updateRequests
        (openRequests, readyRequests, bodyRequests, bodyCurrentRequests, updateRequests) @?= (3, 3, 3, 1, 3)
        requestsIn <$> helpOf ["transcript", "usage"] @?= Just usageRequests
        requestsIn <$> helpOf ["transcript", "turns"] @?= Just turnsRequests
        (usageRequests, turnsRequests) @?= (0, 0)
        requestsIn <$> helpOf ["census", "scripts"] @?= Just scriptsRequests
        requestsIn <$> helpOf ["census", "commands"] @?= Just commandsRequests
        (scriptsRequests, commandsRequests) @?= (0, 0)
        requestsIn <$> helpOf ["commit"] @?= Just commitRequests
        commitRequests @?= 0
        requestsIn <$> helpOf ["mutate"] @?= Just mutateRequests
        mutateRequests @?= 0
    , testCase "commit's stop lines name the command commit" $ commitCommand @?= "commit"
    , testCase "mutate's stop lines name the command mutate" $ mutateCommand @?= "mutate"
    , testCase "the stop lines' command texts are pr then the leaf's word: pr open, ready, body, files, update" $
        [openCommand, readyCommand, bodyCommand, filesCommand, updateCommand]
            @?= ["pr open", "pr ready", "pr body", "pr files", "pr update"]
    , testCase "the stop lines' command texts are census then the leaf's word: census scripts, census commands" $
        [scriptsCommand, commandsCommand] @?= ["census scripts", "census commands"]
    , testCase "the exits each help lists are the one list in the command's spec module, in order" $ do
        (helpOf ["doctor"] >>= codesIn) @?= Just (map (codeOf . fst) doctorExitHelp)
        (helpOf ["scan"] >>= codesIn) @?= Just (map (codeOf . fst) scanExitHelp)
        forM_ gateLists $ \(commandWord, list) ->
            assertEqual commandWord (Just $ map (codeOf . fst) list) $ helpOf ["gate", commandWord] >>= codesIn
        (helpOf ["ps"] >>= codesIn) @?= Just (map (codeOf . fst) psExitHelp)
        (helpOf ["threads"] >>= codesIn) @?= Just (map (codeOf . fst) threadsExitHelp)
        forM_ checksLists $ \(commandWord, list) ->
            assertEqual commandWord (Just $ map (codeOf . fst) list) $ helpOf ["checks", commandWord] >>= codesIn
        map (codeOf . fst) doctorExitHelp @?= [0, 1]
        map (codeOf . fst) scanExitHelp @?= [0, 1]
        map (codeOf . fst) psExitHelp @?= [0]
        map (codeOf . fst) threadsExitHelp @?= [0]
        map (map (codeOf . fst) . snd) gateLists @?= [[0, 3, 5], [0, 1], [0, 1, 3, 4], [0, 4], [0, 3], [0, 3, 5]]
        map (map (codeOf . fst) . snd) checksLists @?= [[0, 1, 4], [0], [0, 3, 5]]
        (helpOf ["watch"] >>= codesIn) @?= Just (map (codeOf . fst) watchExitHelp)
        map (codeOf . fst) watchExitHelp @?= [0, 4]
        forM_ prLists $ \(commandWord, list) ->
            assertEqual commandWord (Just $ map (codeOf . fst) list) $ helpOf ["pr", commandWord] >>= codesIn
        map (map (codeOf . fst) . snd) prLists @?= [[0, 3, 5], [0, 3, 5], [0, 3, 5], [0], [0, 1, 3, 5]]
        forM_ transcriptLists $ \(commandWord, list) ->
            assertEqual commandWord (Just $ map (codeOf . fst) list) $ helpOf ["transcript", commandWord] >>= codesIn
        map (map (codeOf . fst) . snd) transcriptLists @?= [[0], [0]]
        forM_ censusLists $ \(commandWord, list) ->
            assertEqual commandWord (Just $ map (codeOf . fst) list) $ helpOf ["census", commandWord] >>= codesIn
        map (map (codeOf . fst) . snd) censusLists @?= [[0], [0]]
        (helpOf ["commit"] >>= codesIn) @?= Just (map (codeOf . fst) commitExitHelp)
        map (codeOf . fst) commitExitHelp @?= [0, 1, 3, 5]
        (helpOf ["mutate"] >>= codesIn) @?= Just (map (codeOf . fst) mutateExitHelp)
        map (codeOf . fst) mutateExitHelp @?= [0, 1, 3, 5]
    , testCase "each census help opens with when to run it, names its argument's form, its exits and its cost" $ do
        groupHelp <- flatHelp ["census"]
        assertContains "The census: the commands sessions typed by hand, counted per procedure" groupHelp
        assertContains "Each row names its covering command: the command of this tool that does the procedure" groupHelp
        assertContains "census commands (every session, in one call), then census scripts (the notes root)" groupHelp
        assertContains
            "that names no covering command is a candidate for a command of this tool, judged at the run's close"
            groupHelp
        assertNotContains "worth a ticket" groupHelp
        assertContains "Run it inside a checkout: the profile is the one whose origin matches" groupHelp
        assertNotContains "where one of this tool's commands could have run" groupHelp
        scriptsHelp <- flatHelp ["census", "scripts"]
        assertContains "Run it at a run's close. Print the script files, and the fenced shell blocks" scriptsHelp
        assertContains "whose body a procedure row matches" scriptsHelp
        assertContains "under the root (DIR when given, else the profile's [census] notes-root)" scriptsHelp
        assertContains "for a block, the file and the line of its opening fence" scriptsHelp
        assertContains "the first directory under the root; none for a file directly under it" scriptsHelp
        assertContains "(none) when every line is skipped; every control character but the tab shown as ?" scriptsHelp
        -- The class sentence teaches the rows it names: the generic rows and the notes-root row.
        assertContains
            ( "The class, by the procedure table (the generic rows built into the tool, GitHub and shell, the "
                <> "profile's [census.procedures] rows and the notes-root row, which matches the profile's [census] "
                <> "notes-root path): "
            )
            scriptsHelp
        assertContains
            ( "Project when a profile row or the notes-root row matches; else GenericGitHub when a GitHub row does; "
                <> "else GenericShell when a shell row does; else OneOff, a file only (a block no row matches is not "
                <> "listed)"
            )
            scriptsHelp
        assertContains "OK, or WARN when no [census] table is in use" scriptsHelp
        assertContains "never follows a link, never enters .git, and passes over a checkout below the root" scriptsHelp
        assertContains "a directory whose name matches a [census] skip-dirs pattern" scriptsHelp
        assertContains "DIR is a directory's path" scriptsHelp
        assertContains "Exits 2 when DIR is not a directory, or a [census.procedures] row is named like" scriptsHelp
        assertContains "is named like a generic row or notes-root; exits 6" scriptsHelp
        assertContains
            "exits 6, naming the path, when the root, or a directory or a file under it, could not be read"
            scriptsHelp
        assertContains "Requests per run: 0" scriptsHelp
        assertContains "State files: none" scriptsHelp
        -- The mechanism (the extension lists, the hint's skips, the byte window, the fence tags, the hint's cut
        -- and the sample's cut) lives in docs/agents/decisions.md, not the help.
        mapM_ (`assertNotContains` scriptsHelp) [".mjs", "8000", "shebang", "console", "90 characters"]
        assertNotContains "close checklist" scriptsHelp
        commandsHelp <- flatHelp ["census", "commands"]
        assertContains "Run it at a run's close. Print one row per procedure of the procedure table" commandsHelp
        assertContains "the notes-root row: a Project row matching any command naming the profile's" commandsHelp
        assertContains "ranked by its session count, then its command count, then its name" commandsHelp
        assertContains "the command of this tool that covers it when one does, and up to two sample" commandsHelp
        assertContains "each cut and folded to one line, every control character but the tab shown as ?" commandsHelp
        assertContains "shown as ? (whole under --json)" commandsHelp
        assertContains "OK, or WARN when the profile has no [census] table" commandsHelp
        assertContains "the commands dropped as credential-looking, the commands no row matched" commandsHelp
        -- The verdict names the empty files only when there are any.
        assertContains "the commands no row matched and, when any, the empty session files passed over" commandsHelp
        assertContains "SESSION is a session id or a jsonl's path, as transcript usage takes it, zero or" commandsHelp
        assertContains "with none, every session under the profile's [transcript] projects-dir is read" commandsHelp
        assertContains "an empty jsonl passed over and counted" commandsHelp
        assertContains "a subagent's commands count under its session's id" commandsHelp
        assertContains "Exits 2 when a session is not found, or a [census.procedures] row is named like" commandsHelp
        assertContains "is named like a generic row or notes-root; exits 6" commandsHelp
        assertContains "when a dir could not be listed or a path in it read for its kind, a file could not" commandsHelp
        assertContains "holds no record (a SESSION named), or a line does not decode" commandsHelp
        assertContains "Requests per run: 0" commandsHelp
        assertContains "State files: none" commandsHelp
        -- The credential words and the sample's and the match's figures are the entries' too.
        mapM_ (`assertNotContains` commandsHelp) ["api key", "200 characters", "80 characters", "token"]
        assertNotContains "close checklist" commandsHelp
    , testCase "every command the census names as covering a procedure is a command path of the program" $
        mapM_
            (\cover -> assertEqual (T.unpack $ coveringCommandWords cover) True $ pathOf cover `elem` programCommands)
            [minBound .. maxBound :: CoveringCommand]
    , testCase "each pr help opens with when to run it, names its flags and its cost, and its state file" $ do
        prHelp <- flatHelp ["pr"]
        assertContains "pr open --title T --body FILE after the push; pr ready N when a draft is ready" prHelp
        assertContains "no private term of any profile and no attribution trailer in the text" prHelp
        assertContains "the body's size, its paragraphs one line each; for open, also the branch pushed" prHelp
        openHelp <- flatHelp ["pr", "open"]
        assertContains "Run it after the push, with the body in a file" openHelp
        assertContains "--title and --body are required" openHelp
        assertContains "limit of 65536 characters (as community captures of GitHub's refusal spell it" openHelp
        assertContains "GitHub keeps line breaks: its page Basic writing and formatting syntax, Line breaks" openHelp
        assertContains "lines in fenced code, lists, tables, headings, quotes, HTML, rules and indented code" openHelp
        assertContains "Every refusal prints at once, then the next command when one exists" openHelp
        assertContains "The base is GitHub's to refuse (a 422 at the post, which the dry run cannot see)" openHelp
        assertContains "The body is normalized before it is sent: CR and CRLF line ends become LF" openHelp
        assertContains "an empty body is allowed" openHelp
        assertContains "at the path given (relative to the current directory)" openHelp
        assertContains "--dry-run runs every pre-check, sends nothing and reports the request" openHelp
        assertContains "State files: pulls/<pr>.json" openHelp
        readyHelp <- flatHelp ["pr", "ready"]
        assertContains "Run it when a draft of yours is ready for review" readyHelp
        assertContains "one page of 100 open pull requests of yours; each further 100 adds one" readyHelp
        assertContains "or no such pull request" readyHelp
        assertContains "State files: none" readyHelp
        bodyHelp <- flatHelp ["pr", "body"]
        assertContains "after pr body N --current has read the body GitHub holds" bodyHelp
        assertContains "FILE or --current, one of them" bodyHelp
        assertContains "FILE is read at the path given (relative to the current directory)" bodyHelp
        assertContains "a file empty once normalized is refused (an empty body is allowed at pr open alone)" bodyHelp
        assertContains "reported unchanged and nothing is sent" bodyHelp
        assertContains "compared with what the write planned" bodyHelp
        assertContains "(the state, head, base, title, body and readiness it expects to read back)" bodyHelp
        assertContains "is the read, the replace and the read-back" bodyHelp
        assertContains "cut at 20000 characters on a line boundary, then one line naming the lines left out" bodyHelp
        assertContains "the whole body is in pulls/<pr>.json and under --json" bodyHelp
        assertContains "1 when the body is unchanged, and 1 under --current" bodyHelp
        assertContains "State files: pulls/<pr>.json" bodyHelp
        filesHelp <- flatHelp ["pr", "files"]
        assertContains "Run it before writing a body that lists the files of pull request N" filesHelp
        assertContains "past the 100-file cut of gh pr view --json files" filesHelp
        assertContains "under --json the status is spelled FileAdded, FileRemoved and so on" filesHelp
        assertContains "One request per 100 files" filesHelp
        assertContains "State files: none" filesHelp
        assertContains "the file list past gh pr view's 100-file cut" prHelp
    , testCase "every gate command's state file is named in its help, and gate run says it is internal" $ do
        forM_ gateWords $ \commandWord -> do
            help <- maybe (assertFailure "no help") pure $ helpOf ["gate", commandWord]
            assertContains "gates/<name>.json" $ T.unwords $ T.words help
        runHelp <- maybe (assertFailure "no help") pure $ helpOf ["gate", "run"]
        assertContains "Internal" runHelp
    , testCase
        "the gate group's help names the typical use and the per-command help, and ps's help says when to run it"
        $ do
            gateHelp <- maybe (assertFailure "no help") pure $ helpOf ["gate"]
            -- cmdargs wraps the help at its own width: the check reads it as one line.
            assertContains
                ( "Typical use: gate launch NAME -- CMD; gate wait NAME --bound 540; exit "
                    <> T.pack (show (codeOf NotFinished))
                    <> " means call wait again. One command's flags: gate COMMAND --help."
                )
                (T.unwords $ T.words gateHelp)
            psHelp <- maybe (assertFailure "no help") pure $ helpOf ["ps"]
            assertContains "Run it before a pause and at a resume; nothing is killed." $ T.unwords $ T.words psHelp
    , testCase "threads's help opens with when to run it, says what it prints, names its flag and its paged cost" $ do
        threadsHelp <- T.unwords . T.words <$> maybe (assertFailure "no help") pure (helpOf ["threads"])
        assertContains "Run it before any reply or fix on pull request N" threadsHelp
        assertContains "then its root and every reply in order; then the review bodies" threadsHelp
        assertContains "--unresolved prints only the threads not marked resolved" threadsHelp
        assertContains
            ( "Each further page of 100 threads, 100 reviews or 100 comments adds one request to the"
                <> " requests per run"
            )
            threadsHelp
        assertContains "State files: none" threadsHelp
    , testCase "each checks help opens with when to run it, names its flag and its cost, and its state file" $ do
        checksHelp <- flatHelp ["checks"]
        assertContains "checks status N after a push and before a merge; checks classify N before any rerun" checksHelp
        statusHelp <- flatHelp ["checks", "status"]
        assertContains "Run it after a push and before a merge on pull request N" statusHelp
        assertContains "--all adds the optional checks" statusHelp
        assertContains "each further 100 adds one" statusHelp
        assertContains "State files: none" statusHelp
        assertContains "a skipping required check counts as passing (the OK line reads 'pass or skip')" statusHelp
        assertContains "checks classify N after a red required check, git merge of the base" statusHelp
        classifyHelp <- flatHelp ["checks", "classify"]
        assertContains "Run it before any rerun or fix on a red check of pull request N" classifyHelp
        assertContains "in single quotes for the shell, as the tool's next: lines print it" classifyHelp
        let tailWords = "the log's last " <> T.pack (show logTailLength) <> " lines up to its last ##[error] line"
        assertContains tailWords classifyHelp
        assertContains
            "Stopped (cancelled, timed out, failed at startup or stale, which is GitHub's conclusion"
            classifyHelp
        assertContains "RunnerFailed (no step concluded), Setup (the failing step matches the profile's" classifyHelp
        assertContains "or Undecided where the evidence runs out before a clause can decide" classifyHelp
        assertContains "a rerun is allowed for Stopped, RunnerFailed, Setup and Flaky" classifyHelp
        assertContains "each red job adds 2 (its job and its log) and each distinct run adds 3 plus" classifyHelp
        assertContains "State files: checks/<pr>.json" classifyHelp
        rerunHelp <- flatHelp ["checks", "rerun"]
        assertContains "Run it once, after classify" rerunHelp
        assertContains "every 5 s for up to 30 s" rerunHelp
        assertContains "--dry-run runs every pre-check, posts nothing and records nothing; the report names" rerunHelp
        let atMost = "each further poll adds one, at most " <> T.pack (show rerunRequestsAtMost) <> " in all"
        assertContains atMost rerunHelp
        rerunRequestsAtMost @?= 9
        assertContains "State files: checks/<pr>.json" rerunHelp
    , testCase "watch's help: when to run it, the hand-offs, its kinds, flags, wake spellings, cost and state file" $ do
        watchHelp <- flatHelp ["watch"]
        assertContains "Run it after a push, before a reply, or instead of polling by hand" watchHelp
        assertContains "then threads N before a reply, checks classify N on a red check, pr update N" watchHelp
        assertContains "pr update N on a pull request behind its base or in conflict." watchHelp
        assertContains
            "a behind item and a CONFLICTING one are each followed by a next line naming pr update N"
            watchHelp
        assertNotContains "git merge" watchHelp
        assertContains "none given: the signed-in user's open pull requests of this repository" watchHelp
        assertContains "24 hours back on its first poll" watchHelp
        assertContains "the window starts at TIME when that is earlier than its own start, never later" watchHelp
        assertContains "the next plain call starts at the second before this call's last poll that read the" watchHelp
        assertContains "A pull request's first poll prints the required checks' summary, the mergeable" watchHelp
        assertContains
            "value and a BEHIND merge state as they stand (every red then newly red), so a wait on settled checks ends"
            watchHelp
        assertContains "until an item wakes it, no watched pull request is open, or the bound" watchHelp
        assertContains "a verdict first (WARN when the bound elapsed, else OK)" watchHelp
        assertContains "its kind as one word: comment (a new one), edited (a comment by one of the profile's" watchHelp
        assertContains "mergeable (MERGEABLE or CONFLICTING), behind (GitHub's merge state BEHIND, the base" watchHelp
        assertContains "once per head: a new head still behind is reported again, the same head is not" watchHelp
        assertContains "a behind item and a CONFLICTING one are each followed by a next line naming pr update" watchHelp
        assertContains "a conflict, the pull request behind its base, a close or a merge" watchHelp
        assertContains "a body as an indented block cut to 400 characters (whole under --json)" watchHelp
        assertContains "the bound (the table's bound-seconds, or --bound) elapses" watchHelp
        assertContains
            ("--wake " <> wakeRuleName DecisionsOnly <> " (the default) ends the wait on a review approving")
            watchHelp
        assertContains "the required checks all passing or skipping, a check newly red" watchHelp
        assertContains ("--wake " <> wakeRuleName EveryEvent <> " ends it on any item") watchHelp
        assertContains "news that did not wake it is held and printed with the report that ends the wait" watchHelp
        assertContains "The request count per run below is the floor: one pull request, one poll" watchHelp
        assertContains "plus 1 per further 100 comments, reviews, threads, timeline items or checks" watchHelp
        assertContains "plus 1 per 100 open pull requests when no number is given" watchHelp
        assertContains "--wait repeats the poll every poll-seconds" watchHelp
        assertContains
            "Exits: 0 the report printed (the news, nothing new, a wait its event ended, or a wait with nothing open)"
            watchHelp
        assertContains "State files: watch/<pr>.json" watchHelp
        waitHelp <- T.unwords . T.words <$> shownHelp ["watch", "--help"]
        assertContains "(exit 4 on the bound; call again); a poll that finds no watched pull request open" waitHelp
        assertContains "ends it at once, exit 0. Call it as one foreground command with your command timeout" waitHelp
        assertContains "at the ceiling (600000 ms) and a bound that leaves room for the last poll's reads" waitHelp
        assertContains "or, with --bound at or over 600, as one background command (a Bash call with" waitHelp
        assertContains "Any other failure, a rate limit the request layer did not wait out among them" waitHelp
        assertContains "ends the wait at once, exit 2 for a pull request GitHub does not have, else 6" waitHelp
        assertContains "a server error (5xx), a search GitHub cut short or a listing that changed while read" waitHelp
        assertContains "if the read is still failing when the bound comes, the wait ends with that failure" waitHelp
        assertContains "(the second before the start of the last poll that read the pull request, or 24 hours" waitHelp
        assertContains "[watch] bound-seconds, exit 4. SECS is at most 7200; from 600 up, run the call as a" waitHelp
        assertContains "is the most one foreground tool call may run under the agent's harness), with room" waitHelp
        assertContains "Without --wait it is refused as a usage error, exit 2" waitHelp
        gateWaitHelp <- T.unwords . T.words <$> shownHelp ["gate", "wait", "--help"]
        assertContains "[gate] bound-seconds, exit 4. SECS is at most 7200; from 600 up, run the call as a" gateWaitHelp
    , testCase "each transcript help opens with when to run it, names SESSION, its flags, its exits and its cost" $ do
        groupHelp <- flatHelp ["transcript"]
        assertContains "transcript usage SESSION at a run's close, for the run's cost" groupHelp
        assertContains "transcript turns SESSION --last 3 after a compaction or at a resume" groupHelp
        assertContains "Run it inside a checkout: the profile is the one whose origin matches" groupHelp
        usageHelp <- flatHelp ["transcript", "usage"]
        assertContains "Run it at a run's close, for the run's cost" usageHelp
        assertContains "each message counted once, summed per model" usageHelp
        assertContains "WARN in its place when a model with tokens has no price row" usageHelp
        assertContains "when any assistant record was left out (no message id, model or usage, so its tokens" usageHelp
        assertContains "cache-write tokens come in a five-minute tier and a one-hour tier" usageHelp
        assertContains "and the cache-write price is the five-minute tier's" usageHelp
        assertContains
            "one WARN line when the one-hour tier's tokens are not 0 (they are priced at the five-minute rate"
            usageHelp
        assertContains
            "SESSION is a session id, found as <id>.jsonl in the first directory beneath projects-dir, in name order"
            usageHelp
        assertContains "Under --json the cost is to the microdollar (six decimals)" usageHelp
        assertContains
            "A session not found exits 2; a projects dir or a subagents dir that could not be listed,"
            usageHelp
        assertContains
            "a subagents dir that could not be listed, a file that could not be read, or a line that does not decode,"
            usageHelp
        assertContains "or a line that does not decode, 6, naming the dir or the file and the line" usageHelp
        assertContains "Requests per run: 0" usageHelp
        assertContains "State files: none" usageHelp
        assertNotContains "time table" usageHelp
        turnsHelp <- flatHelp ["transcript", "turns"]
        assertContains "Run it after a compaction or at a resume, before any summary is trusted" turnsHelp
        assertContains "--last N prints the newest N turns, so the last instruction is read without" turnsHelp
        assertContains "from three channels: user, a user record (the harness's record type) of human origin" turnsHelp
        assertContains "queued_command, a queued-command attachment of human origin" turnsHelp
        assertContains "enqueue, the harness's record of a message as it entered the queue" turnsHelp
        assertContains "when the message is the user's: not a task notification, a subagent's message" turnsHelp
        assertContains "A message the harness recorded in two channels prints once, both named" turnsHelp
        assertContains
            "A session not found exits 2; a projects dir that could not be listed, a file that could not be read,"
            turnsHelp
        assertContains "a file that could not be read, or a line that does not decode, 6." turnsHelp
        assertContains "State files: none" turnsHelp
        assertNotContains "2 s" turnsHelp
        turnsFlags <- T.unwords . T.words <$> shownHelp ["transcript", "turns", "--help"]
        assertContains "--since=TIME" turnsFlags
        assertContains "Keep the turns at or after TIME: RFC 3339 with a zone, 2026-12-19T03:00:00Z or" turnsFlags
        assertContains "another form is a usage error, exit 2" turnsFlags
        assertContains "--last=N" turnsFlags
        assertContains "Keep the newest N turns, printed in time order; N is 1 or more, else a usage error" turnsFlags
    , testCase "the program's help says every command can exit 2 and 6, so a command's own list shows the others" $ do
        programHelp <- T.unwords . T.words <$> shownHelp ["--help"]
        assertContains "Every command can exit 2 (the call or the profile is what to fix) or 6" programHelp
        assertContains "a command's own list shows its other exits" programHelp
        watchSince <- T.unwords . T.words <$> shownHelp ["watch", "--help"]
        assertContains "2026-12-19T03:00:00+05:00; another form is a usage error, exit 2" watchSince
    ]
  where
    noCodes = ["its help gives no exit codes (\"Exits: N meaning, ...\")"]
    -- cmdargs wraps the help at its own width: the check reads it as one line.
    flatHelp path = T.unwords . T.words <$> maybe (assertFailure "no help") pure (helpOf path)
    -- A covering command's words as a command path, the group's word first.
    pathOf cover = words $ T.unpack $ coveringCommandWords cover
    -- A command's whole --help, its flags' lines included.
    shownHelp argv = case parseArgv argv of
        Right (ShowText text) -> pure $ T.pack text
        other -> assertFailure $ unwords argv <> ": expected text to print, got " <> show other
    gateLists =
        [ ("launch", launchExitHelp)
        , ("run", runExitHelp)
        , ("wait", waitExitHelp)
        , ("status", statusExitHelp)
        , ("log", logExitHelp)
        , ("forget", forgetExitHelp)
        ]
    checksLists = [("status", checksStatusExitHelp), ("classify", classifyExitHelp), ("rerun", rerunExitHelp)]
    prLists =
        [ ("open", openExitHelp)
        , ("ready", readyExitHelp)
        , ("body", bodyExitHelp)
        , ("files", filesExitHelp)
        , ("update", updateExitHelp)
        ]
    transcriptLists = [("usage", usageExitHelp), ("turns", turnsExitHelp)]
    censusLists = [("scripts", scriptsExitHelp), ("commands", commandsExitHelp)]


-- | The pr group's command words, in help order.
prWords :: [String]
prWords = ["open", "ready", "body", "files", "update"]


-- | The transcript group's command words, in help order.
transcriptWords :: [String]
transcriptWords = ["usage", "turns"]


-- | The census group's command words, in help order.
censusWords :: [String]
censusWords = ["scripts", "commands"]


-- | The gate group's command words, in help order.
gateWords :: [String]
gateWords = ["launch", "run", "wait", "status", "log", "forget"]


-- | The checks group's command words, in help order.
checksWords :: [String]
checksWords = ["status", "classify", "rerun"]


-- | The exit code of an exit, as the help prints it.
codeOf :: Exit -> Int
codeOf exit = case exitCode exit of
    ExitSuccess -> 0
    ExitFailure number -> number


-- | Why a command's help leaves its exit codes unsaid: no @Exits:@
-- followed by a code.
exitProblems :: Text -> [Text]
exitProblems help
    | codesAfterExits = []
    | otherwise = ["its help gives no exit codes (\"Exits: N meaning, ...\")"]
  where
    helpWords = T.words help
    codesAfterExits =
        or [isCode $ T.dropWhileEnd (== ',') code | ("Exits:", code) <- zip helpWords (drop 1 helpWords)]
    isCode code = not (T.null code) && T.all isDigit code


-- | The exit codes a help lists after @Exits:@, in order.
codesIn :: Text -> Maybe [Int]
codesIn help = case dropWhile (/= "Exits:") $ T.words help of
    [] -> Nothing
    _ : rest ->
        Just
            [ read $ T.unpack $ T.dropWhileEnd (== ',') chunk
            | chunk <- takeWhile (not . T.isSuffixOf ".") rest <> take 1 (dropWhile (not . T.isSuffixOf ".") rest)
            , T.all isDigit (T.dropWhileEnd (`elem` [',', '.']) chunk)
            , not (T.null (T.dropWhileEnd (`elem` [',', '.']) chunk))
            ]


-- | The request count a help states after @Requests per run:@.
requestsIn :: Text -> Int
requestsIn help = case dropWhile (/= "Requests") $ T.words help of
    _ : _ : _ : count : _ -> read $ T.unpack $ T.dropWhileEnd (== '.') count
    _ -> -1


-- | One row: the arguments parse to exactly this invocation.
parsesTo :: ([String], Invocation) -> TestTree
parsesTo (argv, expected) = testCase (unwords argv) $ parseArgv argv @?= Right (Run expected)


-- | The command words a row's arguments start with: the words before the
-- first flag or argument, each group's second word included;
-- a row of shared flags before the command word has none here, which
-- the every-command law reads over the rows that do.
commandPath :: [String] -> [String]
commandPath = \case
    "gate" : commandWord : _ -> ["gate", commandWord]
    "checks" : commandWord : _ -> ["checks", commandWord]
    "pr" : commandWord : _ -> ["pr", commandWord]
    "transcript" : commandWord : _ -> ["transcript", commandWord]
    "census" : commandWord : _ -> ["census", commandWord]
    commandWord : _ -> [commandWord]
    [] -> []


-- | Every command with representative arguments: long flags, @--flag=value@,
-- unique prefixes of command names, a boolean flag given a value, the
-- shared flags before the command word and between a group's word and
-- its command's, the command after @--@ with a shared flag's spelling
-- inside it.
table :: [([String], Invocation)]
table =
    [ (["doctor"], plain Doctor)
    , (["doctor", "--json"], Invocation (Shared Nothing True) Doctor)
    , (["doctor", "--profile", "example"], Invocation (Shared (Just $ ProfileName "example") False) Doctor)
    , (["doctor", "--profile=other", "--json"], Invocation (Shared (Just $ ProfileName "other") True) Doctor)
    , (["doc", "--json=no"], plain Doctor)
    , (["scan"], plain Scan)
    , (["scan", "--profile", "example", "--json"], Invocation (Shared (Just $ ProfileName "example") True) Scan)
    , (["sc", "--json"], Invocation (Shared Nothing True) Scan)
    , (["--json", "doctor"], Invocation (Shared Nothing True) Doctor)
    , (["--profile", "p", "scan", "--json"], Invocation (Shared (Just $ ProfileName "p") True) Scan)
    , (["--profile=p", "--json", "sc"], Invocation (Shared (Just $ ProfileName "p") True) Scan)
    , (["gate", "launch", "demo", "--", "sh", "-c", "exit 3"], plain $ GateLaunch $ named "demo" "sh" ["-c", "exit 3"])
    ,
        ( ["gate", "launch", "demo", "--json", "--", "make", "check", "--json"]
        , Invocation (Shared Nothing True) $ GateLaunch $ named "demo" "make" ["check", "--json"]
        )
    , (["gate", "run", "demo", "--", "true"], plain $ GateRun $ named "demo" "true" [])
    , (["gate", "wait", "demo"], plain $ GateWait WaitOptions {name = gateName "demo", bound = Nothing})
    ,
        ( ["gate", "wait", "demo", "--bound", "30"]
        , plain $ GateWait WaitOptions {name = gateName "demo", bound = Just $ Seconds 30}
        )
    ,
        ( ["gate", "wait", "--bound=5", "demo"]
        , plain $ GateWait WaitOptions {name = gateName "demo", bound = Just $ Seconds 5}
        )
    ,
        ( ["gate", "wait", "demo", "--bound", "600"]
        , plain $ GateWait WaitOptions {name = gateName "demo", bound = Just $ Seconds 600}
        )
    ,
        ( ["gate", "wait", "demo", "--bound", "7200"]
        , plain $ GateWait WaitOptions {name = gateName "demo", bound = Just $ Seconds 7200}
        )
    , (["gate", "status"], plain GateStatus)
    , (["gate", "status", "--json"], Invocation (Shared Nothing True) GateStatus)
    , (["gate", "log", "demo"], plain $ GateLog $ gateName "demo")
    , (["gate", "forget", "demo"], plain $ GateForget $ gateName "demo")
    ,
        ( ["--profile", "p", "gate", "wait", "demo"]
        , Invocation (Shared (Just $ ProfileName "p") False) $ GateWait $ waitFor "demo"
        )
    , (["gate", "--json", "status"], Invocation (Shared Nothing True) GateStatus)
    , (["ga", "wa", "demo"], plain $ GateWait $ waitFor "demo")
    , (["ps"], plain Ps)
    , (["ps", "--json"], Invocation (Shared Nothing True) Ps)
    , (["--profile", "p", "ps"], Invocation (Shared (Just $ ProfileName "p") False) Ps)
    , (["threads", "7"], plain $ Threads $ threadsOf 7 EveryThread)
    , (["threads", "7", "--unresolved"], plain $ Threads $ threadsOf 7 UnresolvedThreads)
    , (["threads", "--unresolved", "7"], plain $ Threads $ threadsOf 7 UnresolvedThreads)
    , (["threads", "7", "--unresolved=no"], plain $ Threads $ threadsOf 7 EveryThread)
    ,
        ( ["--profile", "p", "--json", "threads", "7"]
        , Invocation (Shared (Just $ ProfileName "p") True) $ Threads $ threadsOf 7 EveryThread
        )
    , (["thr", "102190", "--json"], Invocation (Shared Nothing True) $ Threads $ threadsOf 102190 EveryThread)
    , (["checks", "status", "7"], plain $ ChecksStatus $ statusOf 7 RequiredOnly)
    , (["checks", "status", "7", "--all"], plain $ ChecksStatus $ statusOf 7 EveryCheck)
    , (["checks", "status", "--all", "7"], plain $ ChecksStatus $ statusOf 7 EveryCheck)
    , (["checks", "status", "7", "--all=no"], plain $ ChecksStatus $ statusOf 7 RequiredOnly)
    , (["checks", "classify", "7"], plain $ ChecksClassify ClassifyOptions {number = PullNumber 7, job = Nothing})
    ,
        ( ["checks", "classify", "7", "build (ubuntu)"]
        , plain $ ChecksClassify ClassifyOptions {number = PullNumber 7, job = Just $ JobName "build (ubuntu)"}
        )
    , (["checks", "rerun", "7", "check"], plain $ ChecksRerun $ rerunOf 7 "check" Post)
    , (["checks", "rerun", "7", "check", "--dry-run"], plain $ ChecksRerun $ rerunOf 7 "check" DryRun)
    ,
        ( ["checks", "rerun", "--dry-run", "7", "Build (fast, p0:2)"]
        , plain $ ChecksRerun $ rerunOf 7 "Build (fast, p0:2)" DryRun
        )
    ,
        ( ["--profile", "p", "--json", "checks", "status", "7"]
        , Invocation (Shared (Just $ ProfileName "p") True) $ ChecksStatus $ statusOf 7 RequiredOnly
        )
    , (["che", "cl", "7"], plain $ ChecksClassify ClassifyOptions {number = PullNumber 7, job = Nothing})
    , (["watch"], plain $ Watch $ watchOf [] Nothing PollOnce)
    , (["watch", "4"], plain $ Watch $ watchOf [4] Nothing PollOnce)
    , (["watch", "4", "7", "9"], plain $ Watch $ watchOf [4, 7, 9] Nothing PollOnce)
    , (["watch", "4", "--since", "2026-12-08T03:00:00Z"], plain $ Watch $ watchOf [4] (Just $ utc 3 0) PollOnce)
    , (["watch", "4", "--since=2026-12-08T08:00:00+05:00"], plain $ Watch $ watchOf [4] (Just $ utc 3 0) PollOnce)
    , (["watch", "4", "--wait"], plain $ Watch $ watchOf [4] Nothing $ waitWith Nothing DecisionsOnly)
    ,
        ( ["watch", "4", "--wait", "--bound", "30"]
        , plain $ Watch $ watchOf [4] Nothing $ waitWith (Just $ Seconds 30) DecisionsOnly
        )
    ,
        ( ["watch", "4", "--wait", "--bound", "3600"]
        , plain $ Watch $ watchOf [4] Nothing $ waitWith (Just $ Seconds 3600) DecisionsOnly
        )
    , (["watch", "--wait", "--wake", "all", "4"], plain $ Watch $ watchOf [4] Nothing $ waitWith Nothing EveryEvent)
    ,
        ( ["watch", "4", "--wait", "--wake=decisions"]
        , plain $ Watch $ watchOf [4] Nothing $ waitWith Nothing DecisionsOnly
        )
    ,
        ( ["--profile", "p", "--json", "watch"]
        , Invocation (Shared (Just $ ProfileName "p") True) $ Watch $ watchOf [] Nothing PollOnce
        )
    , (["wat", "4", "--wait=no"], plain $ Watch $ watchOf [4] Nothing PollOnce)
    , (["pr", "open", "--title", "T", "--body", "b.md"], plain $ PullOpen $ openOf "T" "b.md" Nothing Ready Post)
    ,
        ( ["pr", "open", "--title=T", "--body=b.md", "--base", "main", "--draft", "--dry-run"]
        , plain $ PullOpen $ openOf "T" "b.md" (Just "main") Draft DryRun
        )
    , (["pr", "open", "--body", "b.md", "--title", " T "], plain $ PullOpen $ openOf "T" "b.md" Nothing Ready Post)
    , (["pr", "ready", "7"], plain $ PullReady ReadyOptions {number = PullNumber 7, mode = Post})
    , (["pr", "ready", "7", "--dry-run"], plain $ PullReady ReadyOptions {number = PullNumber 7, mode = DryRun})
    , (["pr", "body", "7", "b.md"], plain $ PullBody $ bodyOf 7 $ FromFile BodyFile {path = "b.md", mode = Post})
    ,
        ( ["pr", "body", "7", "b.md", "--dry-run"]
        , plain $ PullBody $ bodyOf 7 $ FromFile BodyFile {path = "b.md", mode = DryRun}
        )
    , (["pr", "body", "7", "--current"], plain $ PullBody $ bodyOf 7 CurrentBody)
    , (["pr", "files", "7"], plain $ PullFiles FilesOptions {number = PullNumber 7})
    , (["pr", "update"], plain $ PullUpdate UpdateOptions {numbers = [], mode = Post})
    ,
        ( ["pr", "update", "9", "7"]
        , plain $ PullUpdate UpdateOptions {numbers = [PullNumber 9, PullNumber 7], mode = Post}
        )
    , (["pr", "update", "7", "--dry-run"], plain $ PullUpdate UpdateOptions {numbers = [PullNumber 7], mode = DryRun})
    ,
        ( ["--profile", "p", "--json", "pr", "files", "7"]
        , Invocation (Shared (Just $ ProfileName "p") True) $ PullFiles FilesOptions {number = PullNumber 7}
        )
    , (["transcript", "usage", "example-session"], plain $ TranscriptUsage $ UsageOptions $ byId "example-session")
    , (["transcript", "usage", "a/b.jsonl"], plain $ TranscriptUsage $ UsageOptions $ ByPath "a/b.jsonl")
    ,
        ( ["transcript", "usage", "b.jsonl", "--json"]
        , Invocation (Shared Nothing True) $ TranscriptUsage $ UsageOptions $ ByPath "b.jsonl"
        )
    , (["transcript", "turns", "example-session"], plain $ TranscriptTurns $ turnsOf "example-session" Nothing Nothing)
    ,
        ( ["transcript", "turns", "--last", "3", "example-session"]
        , plain $ TranscriptTurns $ turnsOf "example-session" Nothing (Just 3)
        )
    , -- The one --since row: the flag reaches the shared parse (the offset form read as UTC); the forms' proof
      -- is the watch rows'.

        ( ["transcript", "turns", "example-session", "--since=2026-12-08T08:00:00+05:00", "--last=1"]
        , plain $ TranscriptTurns $ turnsOf "example-session" (Just $ utc 3 0) (Just 1)
        )
    ,
        ( ["--profile", "p", "--json", "transcript", "usage", "example-session"]
        , Invocation (Shared (Just $ ProfileName "p") True) $ TranscriptUsage $ UsageOptions $ byId "example-session"
        )
    , (["tr", "tu", "example-session"], plain $ TranscriptTurns $ turnsOf "example-session" Nothing Nothing)
    , (["census", "scripts"], plain $ CensusScripts ScriptsOptions {dir = Nothing})
    , (["census", "scripts", "/srv/notes"], plain $ CensusScripts ScriptsOptions {dir = Just "/srv/notes"})
    ,
        ( ["census", "scripts", "--json", "notes"]
        , Invocation (Shared Nothing True) $ CensusScripts ScriptsOptions {dir = Just "notes"}
        )
    , (["census", "commands"], plain $ CensusCommands CommandsOptions {sessions = []})
    ,
        ( ["census", "commands", "example-session"]
        , plain $ CensusCommands CommandsOptions {sessions = [byId "example-session"]}
        )
    ,
        ( ["census", "commands", "example-session", "a/b.jsonl"]
        , plain $ CensusCommands CommandsOptions {sessions = [byId "example-session", ByPath "a/b.jsonl"]}
        )
    ,
        ( ["--profile", "p", "--json", "census", "commands", "example-session"]
        , Invocation (Shared (Just $ ProfileName "p") True) $ CensusCommands $ sessionsOf [byId "example-session"]
        )
    , (["ce", "sc"], plain $ CensusScripts ScriptsOptions {dir = Nothing})
    , (["ce", "co", "b.jsonl"], plain $ CensusCommands CommandsOptions {sessions = [ByPath "b.jsonl"]})
    ,
        ( ["commit", "--message-file", "msg.txt", "a.txt", "sub/b.txt"]
        , plain $ CommitPaths CommitOptions {messageFile = "msg.txt", paths = "a.txt" :| ["sub/b.txt"]}
        )
    , -- cmdargs ends the flags at --, so a word after it that begins with - is a path.

        ( ["commit", "--message-file", "msg.txt", "--", "-odd.txt", "--json"]
        , plain $ CommitPaths CommitOptions {messageFile = "msg.txt", paths = "-odd.txt" :| ["--json"]}
        )
    ,
        ( ["--profile", "p", "--json", "commit", "a.txt", "--message-file", "/tmp/m"]
        , Invocation (Shared (Just $ ProfileName "p") True) $
            CommitPaths CommitOptions {messageFile = "/tmp/m", paths = "a.txt" :| []}
        )
    , (["com", "--message-file", "m", "a"], plain $ CommitPaths CommitOptions {messageFile = "m", paths = "a" :| []})
    , (["mutate", "mutants.toml"], plain $ Mutate MutateOptions {mutantsFile = "mutants.toml"})
    ,
        ( ["mutate", "--json", "/tmp/m.toml"]
        , Invocation (Shared Nothing True) $ Mutate MutateOptions {mutantsFile = "/tmp/m.toml"}
        )
    ,
        ( ["--profile", "p", "--json", "mutate", "m.toml"]
        , Invocation (Shared (Just $ ProfileName "p") True) $ Mutate MutateOptions {mutantsFile = "m.toml"}
        )
    , (["mu", "m.toml"], plain $ Mutate MutateOptions {mutantsFile = "m.toml"})
    ]
  where
    plain = Invocation (Shared Nothing False)
    byId = ById . SessionId
    sessionsOf sessions = CommandsOptions {sessions}
    turnsOf session since limit = TurnsOptions {session = byId session, since, last = TurnCount <$> limit}
    openOf titleText bodyFile base readiness mode =
        OpenOptions {title = title titleText, bodyFile, base = branch <$> base, readiness, mode}
    bodyOf number source = BodyOptions {number = PullNumber number, source}
    watchOf numbers since mode = WatchOptions {numbers = map PullNumber numbers, since, mode}
    waitWith bound wake = WaitFor WaitSettings {bound, wake}
    named name program arguments = GateCommandOptions {name = gateName name, command = Argv {program, arguments}}
    waitFor name = WaitOptions {name = gateName name, bound = Nothing}
    threadsOf number selection = ThreadsOptions {number = PullNumber number, selection}
    statusOf number scope = ChecksStatusOptions {number = PullNumber number, scope}
    rerunOf number job mode = RerunOptions {number = PullNumber number, job = JobName job, mode}


-- | Every mode, the program included: @--help@ and @-?@ print help and
-- @--version@ prints the version, never a usage error.
helpTests :: [TestTree]
helpTests =
    [ testCase (unwords $ path <> [flag]) $ case parseArgv (path <> [flag]) of
        Right (ShowText _) -> pure ()
        other -> assertFailure $ "expected text to print, got " <> show other
    | path <- modePaths
    , flag <- ["--help", "-?", "--version"]
    ]
        <> [ testCase "the program's help lists its commands; a command's help its flags" $ do
                text <- shown ["--help"]
                mapM_
                    (`assertContains` text)
                    [ "doctor"
                    , "scan"
                    , "gate"
                    , "ps"
                    , "threads"
                    , "checks"
                    , "watch"
                    , "pr"
                    , "transcript"
                    , "census"
                    , "mutate"
                    ]
                mutateHelp <- T.unwords . T.words <$> shown ["mutate", "--help"]
                mapM_ (`assertContains` mutateHelp) ["--profile=NAME", "--json", "FILE"]
                -- The help's worktree and logs paths are the builders', so neither can drift from the code.
                assertContains (T.pack $ worktreePath $ StateDir "<state dir>") mutateHelp
                assertContains (T.pack (logsDirectory "<gate log dir>") <> "/") mutateHelp
                turnsHelp <- shown ["transcript", "turns", "--help"]
                mapM_ (`assertContains` turnsHelp) ["SESSION", "--since=TIME", "--last=N"]
                scriptsHelp <- shown ["census", "scripts", "--help"]
                mapM_ (`assertContains` scriptsHelp) ["--profile=NAME", "--json", "[DIR]"]
                commandsHelp <- shown ["census", "commands", "--help"]
                mapM_ (`assertContains` commandsHelp) ["--profile=NAME", "--json", "[SESSION...]"]
                usageHelp <- shown ["transcript", "usage", "--help"]
                mapM_ (`assertContains` usageHelp) ["--profile=NAME", "--json", "SESSION"]
                openHelp <- shown ["pr", "open", "--help"]
                mapM_ (`assertContains` openHelp) ["--title=T", "--body=FILE", "--base=B", "--draft", "--dry-run"]
                bodyHelp <- shown ["pr", "body", "--help"]
                mapM_ (`assertContains` bodyHelp) [" N [FILE]", "--current", "--dry-run"]
                watchHelp <- shown ["watch", "--help"]
                mapM_ (`assertContains` watchHelp) ["[N...]", "--since=TIME", "--wait", "--bound=SECS", "--wake=RULE"]
                rerunHelp <- shown ["checks", "rerun", "--help"]
                mapM_ (`assertContains` rerunHelp) ["--profile=NAME", "--json", "--dry-run", " N", " JOB"]
                assertNotContains "[JOB]" rerunHelp
                classifyHelp <- shown ["checks", "classify", "--help"]
                assertContains " N [JOB]" classifyHelp
                statusHelp <- shown ["checks", "status", "--help"]
                mapM_ (`assertContains` statusHelp) ["--all", " N"]
                doctorHelp <- shown ["doctor", "--help"]
                mapM_ (`assertContains` doctorHelp) ["--profile=NAME", "--json"]
                waitHelp <- shown ["gate", "wait", "--help"]
                mapM_ (`assertContains` waitHelp) ["--profile=NAME", "--json", "--bound=SECS", "NAME"]
                launchHelp <- shown ["gate", "launch", "--help"]
                mapM_ (`assertContains` launchHelp) ["NAME", "-- CMD ARGS..."]
                threadsHelp <- shown ["threads", "--help"]
                mapM_ (`assertContains` threadsHelp) ["--profile=NAME", "--json", "--unresolved", " N"]
           , testCase "gate launch's help says the shared flags go before --, the rest is CMD's, names its wait" $ do
                launchHelp <- T.unwords . T.words <$> shown ["gate", "launch", "--help"]
                assertContains "--profile and --json go before --" launchHelp
                assertContains "every word after -- belongs to CMD" launchHelp
                assertContains "wait up to the profile's bound-seconds for its record" launchHelp
           , testCase "--version is the tool's name and version at every level" $
                forM_ modePaths $ \path -> do
                    text <- shown $ path <> ["--version"]
                    assertContains "agent-session-tools 0." text
           ]
  where
    shown argv = case parseArgv argv of
        Right (ShowText text) -> pure $ T.pack text
        other -> assertFailure $ unwords argv <> ": expected text to print, got " <> show other


-- | The words that lead to each mode.
modePaths :: [[String]]
modePaths =
    [[], ["doctor"], ["scan"], ["gate"]]
        <> map (\commandWord -> ["gate", commandWord]) gateWords
        <> [["ps"], ["threads"], ["checks"]]
        <> map (\commandWord -> ["checks", commandWord]) checksWords
        <> [["watch"], ["pr"]]
        <> map (\commandWord -> ["pr", commandWord]) prWords
        <> [["transcript"]]
        <> map (\commandWord -> ["transcript", commandWord]) transcriptWords
        <> [["census"]]
        <> map (\commandWord -> ["census", commandWord]) censusWords
        <> [["commit"], ["mutate"]]


-- | Each validated flag and argument refuses a bad value, naming it;
-- each row's positive control is in the table above.
refusals :: [TestTree]
refusals =
    [ refused "--profile not empty" "--profile" ["doctor", "--profile", ""] ["doctor"]
    , refused "--profile needs a value" "--profile" ["scan", "--profile"] ["scan"]
    , refused "a boolean flag's value" "--json" ["doctor", "--json=maybe"] ["doctor"]
    , refused "doctor takes no argument" "extra" ["doctor", "extra"] ["doctor"]
    , refused "scan takes no argument" "extra" ["scan", "--json", "extra"] ["scan"]
    , refused "an unknown flag" "--bogus" ["doctor", "--bogus"] ["doctor"]
    , refused "a gate name with a slash" "letters, digits" ["gate", "launch", "a/b", "--", "true"] ["gate", "launch"]
    , refused "a gate name that is .." "not .." ["gate", "wait", ".."] ["gate", "wait"]
    , refused "launch needs NAME" "NAME" ["gate", "launch"] ["gate", "launch"]
    , refused "launch needs the command after --" "--" ["gate", "launch", "demo"] ["gate", "launch"]
    , refused "run needs the command after --" "--" ["gate", "run", "demo", "--"] ["gate", "run"]
    , refused "wait needs NAME" "NAME" ["gate", "wait"] ["gate", "wait"]
    , refused "log needs NAME" "NAME" ["gate", "log", "--json"] ["gate", "log"]
    , refused "forget needs NAME" "NAME" ["gate", "forget"] ["gate", "forget"]
    , refused "--bound over 7200 s" "at most 7200 s" ["gate", "wait", "demo", "--bound", "7201"] ["gate", "wait"]
    , refused "--bound zero" "--bound" ["gate", "wait", "demo", "--bound", "0"] ["gate", "wait"]
    , refused "--bound not a number" "--bound" ["gate", "wait", "demo", "--bound", "soon"] ["gate", "wait"]
    , refused "--bound empty" "--bound: give a value, not an empty one" ["gate", "wait", "demo", "--bound="] gateWait
    , refused "status takes no argument" "extra" ["gate", "status", "extra"] ["gate", "status"]
    , refused "gate needs a command" "launch" ["gate"] ["gate"]
    , refused "ps takes no argument" "extra" ["ps", "extra"] ["ps"]
    , refused "threads needs N" "give N, the pull request's number" ["threads"] ["threads"]
    , refused
        "threads 0 names no pull request"
        "N is a pull request's number, 1 or more, not 0"
        ["threads", "0"]
        ["threads"]
    , refused
        "threads x is no number"
        "N is a pull request's number, 1 or more, not x"
        ["threads", "x"]
        ["threads"]
    , refused
        "threads -1 is negative"
        "N is a pull request's number, 1 or more, not -1"
        ["threads", "--", "-1"]
        ["threads"]
    , refused "threads takes one N" "8" ["threads", "7", "8"] ["threads"]
    , refused "--unresolved takes yes or no" "--unresolved" ["threads", "7", "--unresolved=maybe"] ["threads"]
    , refused "checks needs a command" "status" ["checks"] ["checks"]
    , refused "checks status needs N" "give N, the pull request's number" ["checks", "status"] ["checks", "status"]
    , refused "checks status 0 names no pull request" "N is a pull request's number" ["checks", "status", "0"] status'
    , refused "checks status takes one N" "8" ["checks", "status", "7", "8"] status'
    , refused "--all takes yes or no" "--all" ["checks", "status", "7", "--all=maybe"] status'
    , refused "checks classify needs N" "give N, the pull request's number" ["checks", "classify"] classify'
    , refused
        "checks classify refuses an empty JOB"
        "JOB is the job's name"
        ["checks", "classify", "7", ""]
        ["checks", "classify"]
    , refused "checks classify takes one JOB" "other" ["checks", "classify", "7", "check", "other"] classify'
    , refused "checks rerun needs N" "give N, the pull request's number" ["checks", "rerun"] rerun'
    , refused
        "checks rerun needs JOB"
        "give JOB, the job's name as checks status lists it"
        ["checks", "rerun", "7"]
        ["checks", "rerun"]
    , refused "checks rerun refuses an empty JOB" "JOB is the job's name" ["checks", "rerun", "7", ""] rerun'
    , refused "--dry-run takes yes or no" "--dry-run" ["checks", "rerun", "7", "check", "--dry-run=maybe"] rerun'
    , refused "watch 0 names no pull request" "N is a pull request's number, 1 or more, not 0" ["watch", "0"] watch'
    , refused "watch x is no number" "N is a pull request's number, 1 or more, not x" ["watch", "4", "x"] watch'
    , refused "--since needs a zone" "TIME is RFC 3339 with a zone" ["watch", "--since", "2026-12-08T03:00:00"] watch'
    , refused "--since refuses a bare date" "--since: TIME is RFC 3339" ["watch", "--since", "2026-12-08"] watch'
    , refused "--since empty" "--since" ["watch", "--since="] watch'
    , refused "--bound over 7200 s" "at most 7200 s" ["watch", "4", "--wait", "--bound", "7201"] watch'
    , refused "--bound not a number" "--bound" ["watch", "4", "--wait", "--bound", "soon"] watch'
    , refused
        "--wake refuses a third spelling"
        "RULE is decisions or all, not x"
        ["watch", "4", "--wait", "--wake", "x"]
        watch'
    , refused "--bound without --wait names --wait" "--bound needs --wait: add it" ["watch", "--bound", "30"] watch'
    , refused "--wake without --wait names --wait" "--wake needs --wait: add it" ["watch", "4", "--wake", "all"] watch'
    , refused
        "--bound and --wake without --wait name both and --wait"
        "--bound and --wake need --wait: add it"
        ["watch", "4", "--bound", "30", "--wake", "all"]
        watch'
    , refused "--wait takes yes or no" "--wait" ["watch", "4", "--wait=maybe"] watch'
    , refused "pr needs a command" "open" ["pr"] ["pr"]
    , refused "pr open needs --title" "give --title T" ["pr", "open", "--body", "b.md"] open'
    , refused "pr open needs --body" "give --body FILE" ["pr", "open", "--title", "T"] open'
    , refused
        "a two-line title names --title"
        "--title: not a title (one line)"
        ["pr", "open", "--title", "a\nb", "--body", "b"]
        open'
    , refused
        "an empty title names --title"
        "--title: not a title: it is empty"
        ["pr", "open", "--title", " ", "--body", "b"]
        open'
    , refused "p is ambiguous between ps and pr, in the help's order" "ambiguous command p; it begins ps, pr" ["p"] []
    , refused "an empty --body names it" "--body: give a value" ["pr", "open", "--title", "T", "--body", ""] open'
    , refused
        "--base with a space names it"
        "--base: not a branch name"
        ["pr", "open", "--title", "T", "--body", "b", "--base", "a b"]
        open'
    , refused "pr ready needs N" "give N, the pull request's number" ["pr", "ready"] ["pr", "ready"]
    , refused "pr body needs N" "give N, the pull request's number" ["pr", "body"] body'
    , refused
        "pr body needs FILE or --current"
        "give FILE, the file holding the new body, or --current"
        ["pr", "body", "7"]
        body'
    , refused
        "pr body refuses FILE with --current"
        "give FILE or --current, not both"
        ["pr", "body", "7", "b.md", "--current"]
        body'
    , refused
        "pr body refuses --current with --dry-run"
        "--current posts nothing: drop --dry-run"
        ["pr", "body", "7", "--current", "--dry-run"]
        body'
    , refused "pr body refuses an empty FILE" "FILE is the file holding the new body" ["pr", "body", "7", ""] body'
    , refused "pr files needs N" "give N, the pull request's number" ["pr", "files"] ["pr", "files"]
    , refused "pr files takes one N" "8" ["pr", "files", "7", "8"] ["pr", "files"]
    , refused
        "pr update's N is a pull request number"
        "N is a pull request's number, 1 or more, not x"
        ["pr", "update", "7", "x"]
        ["pr", "update"]
    , refused "transcript needs a command" "usage" ["transcript"] ["transcript"]
    , refused
        "transcript usage needs SESSION"
        "give SESSION, a session id or a jsonl's path"
        ["transcript", "usage"]
        usage'
    , refused "transcript usage refuses an empty SESSION" "SESSION is a session id" ["transcript", "usage", ""] usage'
    , refused "transcript usage takes one SESSION" "other" ["transcript", "usage", "s", "other"] usage'
    , refused "transcript turns needs SESSION" "give SESSION" ["transcript", "turns", "--last", "3"] turns'
    , refused
        "--last 0 names --last"
        "--last: N is a whole number of 1 or more, not 0"
        ["transcript", "turns", "s", "--last", "0"]
        turns'
    , refused
        "--last x names --last"
        "--last: N is a whole number of 1 or more, not x"
        ["transcript", "turns", "s", "--last", "x"]
        turns'
    , refused "--last empty" "--last: N is a whole number" ["transcript", "turns", "s", "--last="] turns'
    , refused
        "--last with a space is no number, in the same words (readDecimal, not a bare read)"
        "--last: N is a whole number of 1 or more, not  3"
        ["transcript", "turns", "s", "--last", " 3"]
        turns'
    , refused
        "--last past the Int bound names the bound, not the whole-number rule"
        "--last: N is at most 9223372036854775807, not 99999999999999999999"
        ["transcript", "turns", "s", "--last", "99999999999999999999"]
        turns'
    , refused
        "t is ambiguous between threads and transcript, in the help's order"
        "ambiguous command t; it begins threads, transcript"
        ["t"]
        []
    , -- The one --since refusal row: the flag is named; the forms' proof is the watch rows'.
      refused
        "--since names --since"
        "--since: TIME is RFC 3339 with a zone"
        ["transcript", "turns", "s", "--since", "x"]
        turns'
    , refused "census needs a command" "scripts" ["census"] ["census"]
    , refused
        "census scripts refuses an empty DIR"
        "DIR is a directory's path, not an empty name"
        ["census", "scripts", ""]
        scripts'
    , refused "census scripts takes one DIR" "other" ["census", "scripts", "/n", "other"] scripts'
    , refused "census commands refuses an empty SESSION" "SESSION is a session id" ["census", "commands", ""] commands'
    , refused
        "c is ambiguous between checks, census and commit, in the help's order"
        "ambiguous command c; it begins checks, census, commit"
        ["c"]
        []
    , refused "commit needs --message-file" "give --message-file FILE" ["commit", "a.txt"] ["commit"]
    , refused "commit needs a PATH" "give one or more PATH" ["commit", "--message-file", "m"] ["commit"]
    , refused
        "commit refuses an empty PATH"
        "a path, not an empty name"
        ["commit", "--message-file", "m", ""]
        ["commit"]
    , refused
        "commit refuses an empty --message-file"
        "--message-file: a path, not an empty name"
        ["commit", "--message-file", "", "a.txt"]
        ["commit"]
    , refused "mutate needs FILE" "give FILE, the mutants file" ["mutate"] ["mutate"]
    , refused "mutate refuses an empty FILE" "FILE is the mutants file's path, not an empty" ["mutate", ""] ["mutate"]
    , refused "mutate takes one FILE" "other" ["mutate", "m.toml", "other"] ["mutate"]
    ]
  where
    usage' = ["transcript", "usage"]
    turns' = ["transcript", "turns"]
    scripts' = ["census", "scripts"]
    commands' = ["census", "commands"]
    open' = ["pr", "open"]
    body' = ["pr", "body"]
    gateWait = ["gate", "wait"]
    watch' = ["watch"]
    status' = ["checks", "status"]
    classify' = ["checks", "classify"]
    rerun' = ["checks", "rerun"]


-- | The arguments are a usage error whose problem names the fragment and
-- whose words are the command's.
refused :: String -> Text -> [String] -> [String] -> TestTree
refused name fragment argv words' = testCase name $ do
    usage <- assertLeft $ parseArgv argv
    assertContains fragment $ T.pack usage.problem
    usage.commandWords @?= words'


-- | Generated invocations, within what the command line can say.
invocations :: Gen Invocation
invocations = do
    command <-
        Gen.choice
            [ pure Doctor
            , pure Scan
            , GateLaunch <$> gateCommand
            , GateRun <$> gateCommand
            , GateWait <$> (WaitOptions <$> gateNames <*> Gen.maybe (Seconds <$> Gen.int (Range.linear 1 7200)))
            , pure GateStatus
            , GateLog <$> gateNames
            , GateForget <$> gateNames
            , pure Ps
            , Threads <$> threadsOptions
            , ChecksStatus <$> (ChecksStatusOptions <$> numbers <*> Gen.element [minBound .. maxBound])
            , ChecksClassify <$> (ClassifyOptions <$> numbers <*> Gen.maybe jobNames)
            , ChecksRerun <$> (RerunOptions <$> numbers <*> jobNames <*> Gen.element [minBound .. maxBound])
            , Watch <$> watchOptions
            , PullOpen <$> openOptions
            , PullReady <$> (ReadyOptions <$> numbers <*> Gen.element [minBound .. maxBound])
            , PullBody <$> (BodyOptions <$> numbers <*> bodySources)
            , PullFiles . FilesOptions <$> numbers
            , PullUpdate
                <$> (UpdateOptions <$> Gen.list (Range.linear 0 3) numbers <*> Gen.element [minBound .. maxBound])
            , TranscriptUsage . UsageOptions <$> sessionRefs
            , TranscriptTurns <$> (TurnsOptions <$> sessionRefs <*> Gen.maybe times <*> Gen.maybe turnCounts)
            , CensusScripts . ScriptsOptions <$> Gen.maybe word
            , CensusCommands . CommandsOptions <$> Gen.list (Range.linear 0 3) sessionRefs
            , CommitPaths <$> (CommitOptions <$> word <*> Gen.nonEmpty (Range.linear 1 3) word)
            , Mutate . MutateOptions <$> word
            ]
    profile <- Gen.maybe $ ProfileName . T.pack <$> word
    json <- Gen.bool
    pure Invocation {shared = Shared {profile, json}, command}
  where
    watchOptions = do
        watched <- Gen.list (Range.linear 0 3) numbers
        since <- Gen.maybe times
        mode <- Gen.choice [pure PollOnce, WaitFor <$> waitSettings]
        pure WatchOptions {numbers = watched, since, mode}
    waitSettings = do
        bound <- Gen.maybe $ Seconds <$> Gen.int (Range.linear 1 7200)
        wake <- Gen.element [minBound .. maxBound]
        pure WaitSettings {bound, wake}
    gateCommand = do
        name <- gateNames
        program <- word
        arguments <- Gen.list (Range.linear 0 3) (T.pack <$> word)
        pure GateCommandOptions {name, command = Argv {program, arguments}}
    threadsOptions = do
        number <- numbers
        selection <- Gen.element [minBound .. maxBound]
        pure ThreadsOptions {number, selection}
    numbers = PullNumber <$> Gen.int (Range.linear 1 999999)
    -- A job name as the rollup shows it: a word, or two words with a
    -- matrix suffix, which the shell passes as one argument.
    jobNames = JobName . T.pack <$> Gen.choice [word, (\base inner -> base <> " (" <> inner <> ")") <$> word <*> word]
    -- A title of one or two words, which parses back to itself; a body
    -- file and a base as words.
    openOptions = do
        titleText <- title . T.pack <$> Gen.choice [word, (\first' second -> first' <> " " <> second) <$> word <*> word]
        bodyFile <- word
        base <- Gen.maybe $ branch . T.pack <$> word
        readiness <- Gen.element [minBound .. maxBound]
        mode <- Gen.element [minBound .. maxBound]
        pure OpenOptions {title = titleText, bodyFile, base, readiness, mode}
    bodySources =
        Gen.choice
            [ (\path mode -> FromFile BodyFile {path, mode}) <$> word <*> Gen.element [minBound .. maxBound]
            , pure CurrentBody
            ]
    -- A session id is a word not ending in .jsonl (which would read as
    -- a path); a path is a word under a word, or a word with the
    -- extension.
    sessionRefs =
        Gen.choice
            [ ById . SessionId . T.pack <$> Gen.filter (not . (".jsonl" `isSuffixOf`)) word
            , ByPath
                <$> Gen.choice
                    [ (\above below -> above <> "/" <> below <> ".jsonl") <$> word <*> word
                    , (<> ".jsonl") <$> word
                    ]
            ]
    turnCounts = TurnCount <$> Gen.int (Range.linear 1 999)


-- | The arguments that say this invocation, flags in their long form,
-- the shared flags before the command word: every word after @--@
-- belongs to a gate's command, or to @commit@'s paths.
render :: Invocation -> [String]
render invocation =
    maybe [] (\profile -> ["--profile", T.unpack profile.unProfileName]) invocation.shared.profile
        <> ["--json" | invocation.shared.json]
        <> commandArguments invocation.command
  where
    commandArguments = \case
        Doctor -> ["doctor"]
        Scan -> ["scan"]
        GateLaunch options -> ["gate", "launch"] <> withCommand options
        GateRun options -> ["gate", "run"] <> withCommand options
        GateWait options ->
            ["gate", "wait", T.unpack options.name.unGateName]
                <> maybe [] (\bound -> ["--bound", show bound.unSeconds]) options.bound
        GateStatus -> ["gate", "status"]
        GateLog name -> ["gate", "log", T.unpack name.unGateName]
        GateForget name -> ["gate", "forget", T.unpack name.unGateName]
        Ps -> ["ps"]
        Threads options ->
            ["threads", show options.number.unPullNumber] <> ["--unresolved" | options.selection == UnresolvedThreads]
        ChecksStatus options ->
            ["checks", "status", show options.number.unPullNumber] <> ["--all" | options.scope == EveryCheck]
        ChecksClassify options ->
            ["checks", "classify", show options.number.unPullNumber]
                <> maybe [] (\job -> [T.unpack job.unJobName]) options.job
        ChecksRerun options ->
            ["checks", "rerun", show options.number.unPullNumber, T.unpack options.job.unJobName]
                <> ["--dry-run" | options.mode == DryRun]
        Watch options ->
            ["watch"]
                <> map (show . (.unPullNumber)) options.numbers
                <> maybe [] (\since -> ["--since", iso8601Show since]) options.since
                <> case options.mode of
                    PollOnce -> []
                    WaitFor settings ->
                        ["--wait"]
                            <> maybe [] (\bound -> ["--bound", show bound.unSeconds]) settings.bound
                            <> ["--wake", T.unpack $ wakeRuleName settings.wake]
        PullOpen options ->
            ["pr", "open", "--title", T.unpack options.title.unTitle, "--body", options.bodyFile]
                <> maybe [] (\base -> ["--base", T.unpack base.unBranch]) options.base
                <> ["--draft" | options.readiness == Draft]
                <> ["--dry-run" | options.mode == DryRun]
        PullReady options -> ["pr", "ready", show options.number.unPullNumber] <> ["--dry-run" | options.mode == DryRun]
        PullBody options ->
            ["pr", "body", show options.number.unPullNumber] <> case options.source of
                FromFile held -> [held.path] <> ["--dry-run" | held.mode == DryRun]
                CurrentBody -> ["--current"]
        PullFiles options -> ["pr", "files", show options.number.unPullNumber]
        PullUpdate options ->
            ["pr", "update"] <> map (show . (.unPullNumber)) options.numbers <> ["--dry-run" | options.mode == DryRun]
        TranscriptUsage options -> ["transcript", "usage", sessionWord options.session]
        TranscriptTurns options ->
            ["transcript", "turns", sessionWord options.session]
                <> maybe [] (\since -> ["--since", iso8601Show since]) options.since
                <> maybe [] (\limit -> ["--last", show limit.unTurnCount]) options.last
        CensusScripts options -> ["census", "scripts"] <> maybe [] pure options.dir
        CensusCommands options -> ["census", "commands"] <> map sessionWord options.sessions
        CommitPaths options -> ["commit", "--message-file", options.messageFile, "--"] <> NE.toList options.paths
        Mutate options -> ["mutate", options.mutantsFile]
    withCommand options =
        [T.unpack options.name.unGateName, "--", options.command.program] <> map T.unpack options.command.arguments
    sessionWord = \case
        ById session -> T.unpack session.unSessionId
        ByPath path -> path
