{- | The census's pure decisions, under the census's own module name so
the suite may import the Internal modules (the fence admits a test
named under @AgentSessionTools.Census@). Four groups:

- the table: the generic rows (the 40 pinned verbatim: name, class,
  covering command and pattern source, which also compiles every one),
  the whole table with and without a profile, the derived notes-root
  row, a profile row named like a generic row refused (every generic
  name, and two names at once);
- the class and the match: the class by enumeration of
  'ProcedureClass' through 'classOf' and the order of its clauses; the
  match that gives a command every row it matches; the rows ported
  from the shell script outside this tree that took the commands
  census by hand, whose @\\n@ alternative became @^@, which matches at
  every line start under the default options, followed by an indent
  where the row's pattern allows one;
- the commands: the credential filter in each letter case over the
  command's text alone; the kept commands and the dropped count; the
  table over commands (the ranking by sessions, then commands, then
  name, pinned by rows whose two keys disagree; the zero rows; the
  unmatched count) and the samples' rule with literal distances; a
  detached launch past the 400th character of a multi-line command
  counted;
- the scripts: the root's kind by enumeration of 'PathKind' through
  'dirRoot' (a trailing slash or @/.@ dropped); the script rules by
  enumeration of 'PathKind' through 'isScriptFile', the extensions,
  the hints (a carriage return dropped, trailing blanks kept), the
  fenced blocks (the tags, the indent up to three spaces, a longer
  closing code fence, a tilde code fence, a tagged line inside a
  block, the unterminated block, the lines, CRLF and CR-only line
  ends, each clause of the code-fence rule, a tab in the indent and a
  tab ending the tag among them), the one line-end splitter over its
  three endings, which blocks count, the run dir, the walk's name
  rules and the checkout rule with the root's exemption, and the
  counts per class and per run dir (the tie-break pinned with a tie).
-}
module AgentSessionTools.Census.DecisionsTest
    ( tests
    ) where

import Data.Text (Text)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (assertBool, assertEqual, testCase, (@?=))

import Data.List.NonEmpty qualified as NE
import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Assert (assertRight)
import AgentSessionTools.Build (censusProfile, notesRoot)
import AgentSessionTools.Census.Failure (RootSource (..), RootUnreadableData (..), ScriptsError (..), TableProblem (..))
import AgentSessionTools.Census.Internal.Classify (classOf, matchingRows)
import AgentSessionTools.Census.Internal.Commands
    ( CommandWithSession (..)
    , Tabulated (..)
    , credentialTerms
    , keptCommands
    , looksLikeCredential
    , nearStart
    , sampleCount
    , samplesOf
    , tabulate
    )
import AgentSessionTools.Census.Internal.Scripts
    ( CodeBlock (..)
    , blockCounts
    , blockHint
    , classCounts
    , dirRoot
    , fencedBlocks
    , fileHint
    , hintLength
    , isMarkdown
    , isScriptFile
    , neverScriptExtensions
    , passesOverAsCheckout
    , runDirCounts
    , runDirOf
    , scriptExtensions
    , shellTags
    , skipsByName
    )
import AgentSessionTools.Census.Internal.Table
    ( BuiltInRow (..)
    , GenericClass (..)
    , RowSource (..)
    , TableRow (..)
    , genericRows
    , notesRootName
    , notesRootRow
    , rowClass
    , rowCover
    , wholeTable
    )
import AgentSessionTools.Census.Types
    ( ClassCount (..)
    , CoveringCommand (..)
    , ProcedureClass (..)
    , ProcedureRow (..)
    , RunDirCount (..)
    , ScriptKind (..)
    , ScriptRow (..)
    )
import AgentSessionTools.Files (FileFailure (..), FileProblem (..), PathKind (..))
import AgentSessionTools.Private (renderTerm)
import AgentSessionTools.Profile
    ( CensusProfile (..)
    , NotesRoot (..)
    , Pattern
    , Procedure (..)
    , ProcedureName (..)
    , parsePattern
    , patternMatches
    , patternSource
    )
import AgentSessionTools.Text (FenceMark, closesFence, fenceInfo, fenceMark, fenceOf, textLines)
import AgentSessionTools.Transcript.Types (BashCommand (..), CommandSource (..), SessionCommands (..), SessionId (..))


-- | The checks.
tests :: TestTree
tests =
    testGroup
        "Census decisions"
        [ testGroup "the table" tableTests
        , testGroup "the class and the match" classTests
        , testGroup "the commands" commandTests
        , testGroup "the scripts" scriptTests
        ]


-- | The generic rows and the whole table.
tableTests :: [TestTree]
tableTests =
    [ testCase "the 40 generic rows verbatim: name, class, covering command and pattern source, in order" $
        -- Reading each source forces its compile, so a source regex-tdfa refuses fails here.
        map rowFacts genericRows @?= genericRowFacts
    , testCase "the table without a profile is the generic rows; with one, its rows as Project, then notes-root" $ do
        wholeTable Nothing @?= Right genericRows
        table <- assertRight $ wholeTable $ Just censusProfile
        length table @?= length genericRows + 2
        map (.procedure) (drop (length genericRows) table) @?= [ProcedureName "make-check", notesRootName]
        map (rowClass . (.source)) (drop (length genericRows) table) @?= [Project, Project]
        map (rowCover . (.source)) (drop (length genericRows) table) @?= [Nothing, Nothing]
        patternSource (notesRootRow notesRoot).rowPattern @?= "/srv/example/notes"
    , testCase "the notes-root row matches its path literally: a dot and a plus escaped; a near miss not" $ do
        let row = notesRootRow $ NotesRoot "/srv/a.b+c"
        patternSource row.rowPattern @?= "/srv/a\\.b\\+c"
        patternMatches row.rowPattern "ls /srv/a.b+c/run" @?= True
        patternMatches row.rowPattern "ls /srv/aXb+c/run" @?= False
        patternMatches row.rowPattern "ls /srv/a.bc/run" @?= False
    , testCase
        ( "a profile row named like a generic row, or notes-root, is refused by name, two such rows together in "
            <> "name order; another name joins"
        )
        $ do
            wholeTable (Just $ profileWith ["git-push"]) @?= Left (taken ["git-push"])
            wholeTable (Just $ profileWith ["notes-root"]) @?= Left (taken ["notes-root"])
            wholeTable (Just $ profileWith ["notes-root", "git-push"]) @?= Left (taken ["git-push", "notes-root"])
            joined <- assertRight $ wholeTable $ Just $ profileWith ["git-push-all"]
            map (.procedure) (drop (length genericRows) joined)
                @?= [ProcedureName "git-push-all", ProcedureName "make-check", notesRootName]
    , testCase "every generic row's name is refused as a profile row's, each through the table" $
        mapM_
            ( \row ->
                assertEqual (T.unpack row.procedure.unProcedureName) (Left $ ProcedureNamesTaken $ pure row.procedure) $
                    wholeTable $
                        Just $
                            profileWith [row.procedure.unProcedureName]
            )
            genericRows
    ]
  where
    profileWith names =
        censusProfile
            { procedures =
                foldr (\name -> Map.insert (ProcedureName name) gitStatus) censusProfile.procedures names
            }
    gitStatus = Procedure {commandPattern = compiled "git status", logic = "f"}
    taken = ProcedureNamesTaken . NE.fromList . map ProcedureName


-- | What the pin of a generic row holds.
data RowFact = RowFact
    { name :: Text
    -- ^ The row's name.
    , procedureClass :: ProcedureClass
    -- ^ The class its source gives.
    , coveredBy :: Maybe CoveringCommand
    -- ^ The tool command that covers it, when one does.
    , patternText :: Text
    -- ^ Its pattern's source.
    }
    deriving stock (Eq, Show)


-- | A table row's facts, as 'genericRowFacts' pins them.
rowFacts :: TableRow -> RowFact
rowFacts row =
    RowFact
        { name = row.procedure.unProcedureName
        , procedureClass = rowClass row.source
        , coveredBy = rowCover row.source
        , patternText = patternSource row.rowPattern
        }


-- | A pinned row from its four facts.
fact :: Text -> ProcedureClass -> Maybe CoveringCommand -> Text -> RowFact
fact name procedureClass coveredBy patternText = RowFact {name, procedureClass, coveredBy, patternText}


-- | The 40 generic rows as the entry "One procedure table serves both
-- census commands, and a class is read Project, then GitHub, then
-- shell, then one-off" in @docs/agents/decisions.md@ records them, with
-- the covers the entry "What review round one found in the census
-- commands" gives, the split and the cover edits of the entry "What
-- review round two found in the census commands", and the bot-comment
-- row's @watch@ cover of the entry "A one-line-fixes sweep: sixty-one
-- lines, fifty-six applied by three lanes, twenty-three sites widened,
-- five left out": the nine GitHub
-- rows, then the thirty-one shell rows, each with its class, the tool
-- command that covers it and its pattern's source.
genericRowFacts :: [RowFact]
genericRowFacts =
    [ fact
        "gh-bot-comment-poll"
        GenericGitHub
        (Just WatchCover)
        "gh api [^|]*issues/[0-9]+/comments|[a-z0-9-]+\\[bot\\]"
    , fact
        "gh-review-threads"
        GenericGitHub
        (Just ThreadsCover)
        "pulls/[0-9]+/(comments|reviews)|reviewThreads|isResolved"
    , fact
        "gh-ci-status-poll"
        GenericGitHub
        (Just ChecksStatusCover)
        "gh pr checks|gh run (view|list|watch)|actions/runs|check-runs"
    , fact "gh-ci-failed-log" GenericGitHub (Just ChecksClassifyCover) "--log-failed|actions/jobs/[0-9]+"
    , fact "gh-ci-rerun" GenericGitHub (Just ChecksRerunCover) "gh run rerun"
    , fact "gh-pr-files-paginate" GenericGitHub (Just PrFilesCover) "pulls/[0-9]+/files|gh pr (view|diff)[^|]*files"
    , fact "gh-pr-open-edit" GenericGitHub (Just PrOpenCover) "gh pr (create|edit|ready)"
    , fact "gh-pr-review-merge" GenericGitHub Nothing "gh pr (comment|review|merge|close)"
    , fact
        "gh-pr-read"
        GenericGitHub
        Nothing
        "gh pr (view|list|diff|status)|gh api [^ ]*pulls/[0-9]+[\"' ]|gh api [^ ]*pulls/[0-9]+$"
    , fact "detached-gate-launch" GenericShell (Just GateLaunchCover) "setsid nohup|nohup "
    , fact "exit-marker-wait" GenericShell (Just GateWaitCover) "(until|while) [^;]*EXIT="
    , fact "bounded-poll-loop" GenericShell Nothing "(^ *|[;&|] *)(until|while) |for i in \\$\\(seq|for _ in \\$\\(seq"
    , fact "timestamp-read" GenericShell Nothing "(^ *|[;&|(] *)date( |;|$|'|\")"
    , fact
        "git-merge-resolve"
        GenericShell
        Nothing
        "MERGE_HEAD|diff-filter=U|--ours|--theirs|git merge |git rebase|zdiff3|conflict"
    , fact "git-commit" GenericShell (Just CommitCover) "git commit"
    , fact "git-push" GenericShell Nothing "git push"
    , fact "git-stage-hunk" GenericShell Nothing "apply --cached|add -p|add --patch|git add -N"
    , fact "git-read" GenericShell Nothing $
        "git (-C [^ ]+ )?(status|log|diff|show|rev-parse|branch|fetch|grep|blame|ls-files|"
            <> "merge-base|rev-list|worktree|describe|remote|cat-file|ls-tree)"
    , fact "sandboxed-home-test" GenericShell Nothing "HOME=/tmp|HOME=\\$T|export HOME="
    , fact "spike-scratch-dir" GenericShell Nothing "mktemp -d|git init -q /tmp"
    , fact "transcript-jsonl-mining" GenericShell (Just TranscriptUsageCover) "\\.jsonl"
    , fact "tool-results-read" GenericShell Nothing "tool-results/"
    , fact "python-inline" GenericShell Nothing "python3"
    , fact "notify-send" GenericShell Nothing "notify-send"
    , fact "mermaid-render" GenericShell (Just DiagramRenderCover) "mmdc"
    , fact "curl-external" GenericShell Nothing "curl [^|]*https://"
    , fact "process-inspect" GenericShell (Just PsCover) "pgrep|ps -o|ps -p|/proc/[0-9]|ss -ltn|kill -0"
    , fact "heredoc-write" GenericShell Nothing "cat > [^ ]+ <<|cat <<|tee [^ ]+ <<"
    , fact "tmp-log-tail" GenericShell Nothing "/tmp/[^ ]*\\.log"
    , fact
        "code-search-read"
        GenericShell
        Nothing
        "(^ *|[;&|] *)(rg|grep|sed|cat|head|tail|awk|wc|ls|find|cut|sort|uniq|diff|fd|comm) "
    , fact "memory-file-maintenance" GenericShell Nothing "\\.claude/projects/[^ ]*/memory/|MEMORY\\.md"
    , fact "claude-hooks" GenericShell Nothing "\\.claude/hooks/"
    , fact "nix-shell-tool" GenericShell Nothing "nix shell nixpkgs#"
    , fact "hspec-eval-comment" GenericShell Nothing "\\$> hspec"
    , fact "nix-develop-wrapper" GenericShell Nothing "nix develop"
    , fact
        "git-write-ops"
        GenericShell
        Nothing
        "git (-C [^ ]+ )?(add|rm|mv|stash|checkout|restore|reset|switch|cherry-pick|revert|clean) "
    , fact "git-fixup-autosquash" GenericShell Nothing "--fixup|autosquash"
    , fact "jq-json" GenericShell Nothing "(^ *|[;&|] *)jq "
    , fact "shell-for-loop" GenericShell Nothing "(^ *|[;&|] *)for [A-Za-z_]+ in "
    , fact "tmux-send-keys" GenericShell Nothing "tmux (send-keys|capture-pane|new-session|list)"
    ]


-- | 'classOf' and 'matchingRows'.
classTests :: [TestTree]
classTests =
    [ testCase "every class through classOf, by enumeration: a text matched by rows of that class alone, or by none" $
        mapM_
            (\(wanted, text) -> assertEqual (T.unpack text) wanted $ classOf table text)
            [ (GenericShell, "git push origin HEAD")
            , (GenericGitHub, "gh pr checks 7")
            , (Project, "make check")
            , (OneOff, "echo nothing")
            ]
    , testCase
        ( "rowClass and rowCover over every row source: each GenericClass gives its class and its cover; "
            <> "FromProfile gives Project and no cover"
        )
        $ do
            map (rowClass . BuiltIn . builtIn) [minBound .. maxBound] @?= [GenericShell, GenericGitHub]
            rowClass FromProfile @?= Project
            rowCover (BuiltIn $ builtIn Shell) @?= Just PsCover
            rowCover FromProfile @?= Nothing
    , testCase "the order of the clauses: Project over GitHub over shell, pinned by texts two classes match" $ do
        classOf table "gh pr checks 7 && make check" @?= Project
        classOf table "git push && make check" @?= Project
        classOf table "git push && gh pr checks 7" @?= GenericGitHub
    , testCase "a chained command counts for every row matching it, in the table's order; no row when none matches" $ do
        map (.procedure.unProcedureName) (matchingRows table "git status && git push && make check")
            @?= ["git-push", "git-read", "make-check"]
        matchingRows table "echo nothing" @?= []
    , testCase
        ( "a ported row matches after any newline: its \\n alternative became ^, which fires at every line start; "
            <> "jq-json allows an indent too"
        )
        $ do
            let jq = rowNamed "jq-json"
                forLoop = rowNamed "shell-for-loop"
            patternMatches jq "x\njq ." @?= True
            -- jq-json's pattern is (^ *|[;&|] *)jq : the ` *` after the ^ admits the indent, not the ^ itself.
            patternMatches jq "x\n  jq ." @?= True
            patternMatches jq "a | jq ." @?= True
            patternMatches jq "xjq ." @?= False
            patternMatches forLoop "set -e\nfor name in a b; do echo $name; done" @?= True
    , testCase "a negated class stops at a newline: an until whose EXIT= sits on a later line does not match" $ do
        let wait = rowNamed "exit-marker-wait"
        patternMatches wait "until grep -q EXIT= log; do sleep 1; done" @?= True
        patternMatches wait "until false\ndo grep EXIT= log; done" @?= False
    ]
  where
    table = tableWith $ Just censusProfile
    rowNamed name =
        case [row.rowPattern | row <- genericRows, row.procedure == ProcedureName name] of
            [rowPattern] -> rowPattern
            _ -> error $ "no generic row named " <> T.unpack name
    builtIn genericClass = BuiltInRow {genericClass, coveredBy = Just PsCover}


-- | The credential filter, the kept commands, the table over them and
-- the samples.
commandTests :: [TestTree]
commandTests =
    [ testCase
        ( "a command holding one of the seven words (token, secret, password, authorization, apikey, api_key, "
            <> "api-key), in any letter case, looks like a credential; one holding none does not"
        )
        $ do
            mapM_
                (\text -> assertEqual (T.unpack text) True $ looksLikeCredential text)
                [ "GH_TOKEN=x gh pr view 7"
                , "echo $secret"
                , "read PASSWORD"
                , "curl -H 'Authorization: Bearer x'"
                , "export API_KEY=1"
                , "export api-key=1"
                , "export ApiKey=1"
                , "git status\ncat token.txt"
                , "jq .usage.output_tokens x.json"
                ]
            mapM_
                (\text -> assertEqual (T.unpack text) False $ looksLikeCredential text)
                ["git status", "ls /srv/example/notes", "make check", "echo api key"]
            map renderTerm credentialTerms
                @?= ["token", "secret", "password", "authorization", "apikey", "api_key", "api-key"]
    , testCase "the kept commands carry their session in order; the dropped are counted, not kept" $ do
        let (kept, dropped) =
                keptCommands [sessionOf "a" [main' "git status", main' "GH_TOKEN=x gh pr view 7", sub "git push"]]
        map (.command.text) kept @?= ["git status", "git push"]
        map (.session) kept @?= [SessionId "a", SessionId "a"]
        dropped @?= 1
    , testCase "the filter reads the command's text alone: a session id holding a credential word drops nothing" $ do
        let (kept, dropped) = keptCommands [sessionOf "token-session" [main' "git status"]]
        map (.command.text) kept @?= ["git status"]
        dropped @?= 0
    , testCase "the ranking: sessions, then commands, then the name; the zero rows kept; the unmatched counted" $ do
        let kept =
                [ held "a" "git push"
                , held "b" "git push"
                , held "c" "git status"
                , held "c" "git status && git push"
                , held "c" "git log"
                , held "c" "git diff"
                , held "d" "echo nothing"
                , held "e" "make check"
                ]
            tabulated = tabulate table kept
        -- git-push has more sessions (3) and fewer commands (3) than git-read (1 session, 4 commands): the
        -- sessions key decides, where a commands-first ranking would put git-read on top; make-check (1, 1)
        -- ranks below git-read (1, 4) by commands.
        take 4 (map (\row -> (row.procedure.unProcedureName, row.sessions, row.commands)) tabulated.rows)
            @?= [("git-push", 3, 3), ("git-read", 1, 4), ("make-check", 1, 1), ("bounded-poll-loop", 0, 0)]
        length tabulated.rows @?= length genericRows + 2
        length [() | row <- tabulated.rows, row.commands == 0] @?= length genericRows + 2 - 3
        tabulated.unmatched @?= 1
        -- A row carries its covering command, a profile's row none.
        map (.coveredBy) (take 3 tabulated.rows) @?= [Nothing, Nothing, Nothing]
        [row.coveredBy | row <- tabulated.rows, row.procedure == ProcedureName "detached-gate-launch"]
            @?= [Just GateLaunchCover]
    , testCase "the ranking's second key: of two rows with one session each, the one with more commands first" $ do
        let tabulated = tabulate table [held "a" "git status", held "a" "git log", held "a" "git push"]
        take 2 (map (\row -> (row.procedure.unProcedureName, row.sessions, row.commands)) tabulated.rows)
            @?= [("git-read", 1, 2), ("git-push", 1, 1)]
    , testCase
        ( "the samples: a match starting within the first 80 characters, then a match in the session's jsonl over "
            <> "a subagent's, then the shorter; at most one per session"
        )
        $ do
            -- 78 x's then a space: the match starts at index 79 (the 80th character), near; 79 x's: at index 80,
            -- late. The near one is the longer, so the distance decides, not the length.
            let near = T.replicate 78 "x" <> " git status --short"
                far = T.replicate 79 "x" <> " git status"
                matched =
                    [ typed "a" FromSessionJsonl far
                    , typed "a" FromSubagentJsonl "git status --short"
                    , typed "a" FromSubagentJsonl "git status -s"
                    , typed "b" FromSubagentJsonl "git log"
                    , typed "b" FromSessionJsonl "git log -3"
                    , typed "c" FromSessionJsonl "git diff"
                    , typed "d" FromSessionJsonl near
                    ]
            nearStart @?= 80
            -- Four sessions, one sample each at most, two kept: the two shortest near matches from a session's
            -- jsonl, c's then b's.
            samplesOf (rowPatternNamed "git-read") matched @?= ["git diff", "git log -3"]
            sampleCount @?= 2
            -- Session d's near match outranks session a's far one, though a's is from the session's jsonl too.
            samplesOf (rowPatternNamed "git-read") [typed "a" FromSessionJsonl far, typed "d" FromSessionJsonl near]
                @?= [near, far]
            -- Session a alone: its match from the session's jsonl is far from the start, so its two near subagent
            -- matches win, the shorter first, and one per session keeps that one.
            samplesOf (rowPatternNamed "git-read") (take 3 matched) @?= ["git status -s"]
    , testCase "a detached launch past the 400th character of a multi-line command is counted" $ do
        let launch =
                T.replicate 9 "printf '%s\\n' 'example gate line' >> /tmp/example-gate.out\n"
                    <> "setsid nohup sh -c 'true' &"
        assertBool "the launch sits past the 400th character" $ T.length (fst $ T.breakOn "setsid" launch) > 400
        map (.procedure.unProcedureName) (matchingRows table launch) @?= ["detached-gate-launch"]
    ]
  where
    table = tableWith $ Just censusProfile
    sessionOf name commands = SessionCommands {session = SessionId name, commands}
    main' text = BashCommand {text, source = FromSessionJsonl}
    sub text = BashCommand {text, source = FromSubagentJsonl}
    held name text = CommandWithSession {session = SessionId name, command = main' text}
    typed name source text = CommandWithSession {session = SessionId name, command = BashCommand {text, source}}
    rowPatternNamed name =
        case [row.rowPattern | row <- genericRows, row.procedure == ProcedureName name] of
            [rowPattern] -> rowPattern
            _ -> error $ "no generic row named " <> T.unpack name


-- | The script rules.
scriptTests :: [TestTree]
scriptTests =
    [ testCase
        ( "a DIR through dirRoot, by enumeration of PathKind: a directory is the root; another kind, or nothing "
            <> "there, DirNotFound; a refusal RootUnreadable"
        )
        $ do
            mapM_
                (\(kind, expected) -> assertEqual (show kind) expected $ dirRoot "/n" $ Right kind)
                [ (DirectoryPath, Right "/n")
                , (LinkPath, Left $ DirNotFound "/n")
                , (ExecutablePath, Left $ DirNotFound "/n")
                , (PlainPath, Left $ DirNotFound "/n")
                , (OtherPath, Left $ DirNotFound "/n")
                ]
            dirRoot "/n" (Left FileFailure {path = "/n", problem = Missing}) @?= Left (DirNotFound "/n")
            let refused = FileFailure {path = "/n", problem = NoPermission}
            dirRoot "/n" (Left refused)
                @?= Left (RootUnreadable RootUnreadableData {source = RootFromDir, root = "/n", failure = refused})
    , testCase "dirRoot drops a trailing slash, /. or // from the root it answers; DirNotFound keeps DIR as typed" $ do
        mapM_
            (\dir -> assertEqual dir (Right "/n") $ dirRoot dir $ Right DirectoryPath)
            ["/n/", "/n/.", "/n//", "/n/./"]
        dirRoot "/n/" (Right LinkPath) @?= Left (DirNotFound "/n/")
        -- The kind is read at the root without the slash, so the failure's path is the root's: the stop then says
        -- the root itself could not be read, not a path under it.
        let refused = FileFailure {path = "/n", problem = NoPermission}
        dirRoot "/n/" (Left refused)
            @?= Left (RootUnreadable RootUnreadableData {source = RootFromDir, root = "/n", failure = refused})
    , testCase
        ( "a script by kind and name, by enumeration of PathKind: never a link, a directory or another kind; the "
            <> "execute bit decides a bare name"
        )
        $ do
            mapM_
                (\(kind, expected) -> assertEqual (show kind) expected $ isScriptFile "tool" kind)
                [ (ExecutablePath, True)
                , (PlainPath, False)
                , (DirectoryPath, False)
                , (LinkPath, False)
                , (OtherPath, False)
                ]
            mapM_
                (\extension -> assertEqual extension True $ isScriptFile ("a" <> extension) PlainPath)
                scriptExtensions
            mapM_
                (\extension -> assertEqual extension False $ isScriptFile ("a" <> extension) ExecutablePath)
                neverScriptExtensions
            isScriptFile "hooks/pre-commit.sample" ExecutablePath @?= False
            -- The kind decides before the name: a link, a directory or a named pipe called a.sh is no script.
            mapM_
                (\kind -> assertEqual (show kind) False $ isScriptFile "a.sh" kind)
                [LinkPath, DirectoryPath, OtherPath]
    , testCase
        "a file's hint skips a shebang, comments, blank lines, set -, import, from, a docstring and cd; cut to 90"
        $ do
            fileHint
                ( "#!/bin/sh\n# a comment\n\nset -eu\nimport os\nfrom x import y\n\"\"\"doc\"\"\"\ncd /tmp\n"
                    <> "  echo top\nmore\n"
                )
                @?= "  echo top"
            fileHint "# only comments\n" @?= ""
            fileHint "" @?= ""
            fileHint (T.replicate 100 "x") @?= T.replicate hintLength "x"
            hintLength @?= 90
    , testCase "a hint drops the carriage return ending a CRLF line, as a body's line does; its trailing blanks stay" $
        do
            fileHint "git push\r\nmore\r\n" @?= "git push"
            blockHint "# a comment\r\ngit push\r\n" @?= "git push"
            -- The line is kept as the file spells it: the blanks before the line end are the line's.
            fileHint "echo a  \r\n" @?= "echo a  "
            blockHint "echo a \t\n" @?= "echo a \t"
    , testCase "a block's hint skips blank lines and lines opening # or //, cut to 90 characters" $ do
        blockHint "\n# a comment\n  // another\n$ nohup sleep 1 &\n" @?= "$ nohup sleep 1 &"
        blockHint "# only\n" @?= ""
        blockHint (T.replicate 100 "y") @?= T.replicate hintLength "y"
    , testCase "the fenced blocks: the line, the tag's first word, an indent, a longer fence; an open block dropped" $
        fencedBlocks
            ( T.unlines
                [ "# Notes"
                , "```sh"
                , "echo a"
                , "```"
                , ""
                , "  ````bash extra"
                , "  echo b"
                , "  ````"
                , "```"
                , "raw"
                , "```"
                , "```sh"
                , "open"
                ]
            )
            @?= [ CodeBlock {line = 2, tag = "sh", body = "echo a\n"}
                , CodeBlock {line = 6, tag = "bash", body = "  echo b\n"}
                , CodeBlock {line = 9, tag = "", body = "raw\n"}
                ]
    , testCase
        ( "one code-fence rule: a tilde fence opens a block; a narrower fence, another character or a tagged line "
            <> "closes none"
        )
        $ do
            fencedBlocks (T.unlines ["~~~sh", "echo a", "~~~"])
                @?= [CodeBlock {line = 1, tag = "sh", body = "echo a\n"}]
            fencedBlocks (T.unlines ["````", "```", "echo a", "````"]) @?= [untagged "```\necho a\n"]
            fencedBlocks (T.unlines ["```", "~~~", "echo a", "```"]) @?= [untagged "~~~\necho a\n"]
            fencedBlocks (T.unlines ["```", "echo a", "```sh", "echo b", "```"])
                @?= [untagged "echo a\n```sh\necho b\n"]
    , testCase
        ( "each clause of the code-fence rule: three marks at least, up to three spaces of indent and no tab in it, "
            <> "a closing fence's trailing blanks trimmed, a backtick barred from a backtick fence's info string "
            <> "alone, a tab ending the tag"
        )
        $ do
            -- Two marks make no fence.
            fencedBlocks (T.unlines ["``", "echo a", "``"]) @?= []
            -- Three spaces of indent still open a fence; four are code, not a fence.
            fencedBlocks (T.unlines ["   ```sh", "echo a", "   ```"])
                @?= [CodeBlock {line = 1, tag = "sh", body = "echo a\n"}]
            fencedBlocks (T.unlines ["    ```", "echo a", "    ```"]) @?= []
            -- A tab in the indent is indented code, not a fence (the spec, 2.2 Tabs: a tab reaches the fourth
            -- column), wherever it sits among the spaces.
            fencedBlocks (T.unlines ["\t```", "echo a", "\t```"]) @?= []
            mapM_
                (\line -> assertEqual (T.unpack line) Nothing $ fenceOf line)
                ["\t```", " \t```", "\t ```"]
            -- A tab after the tag ends it, as a space does.
            fencedBlocks (T.unlines ["```sh\tx", "echo a", "```"])
                @?= [CodeBlock {line = 1, tag = "sh", body = "echo a\n"}]
            -- A closing fence followed by spaces or tabs closes.
            fencedBlocks (T.unlines ["```", "echo a", "```  \t"]) @?= [untagged "echo a\n"]
            -- A backtick in the info string bars a backtick fence, not a tilde fence.
            fencedBlocks (T.unlines ["``` a`b", "echo a", "```"]) @?= []
            fencedBlocks (T.unlines ["~~~ a`b", "echo a", "~~~"])
                @?= [CodeBlock {line = 1, tag = "a`b", body = "echo a\n"}]
    , testCase "a code fence's info string is trimmed of leading and trailing spaces or tabs; each mark opens one" $ do
        fmap fenceInfo (fenceOf "```  sh \t") @?= Just "sh"
        -- The width is observed through closesFence alone: a four-mark fence closes at four, not at three.
        fmap (`closesFence` "```") (fenceOf "````") @?= Just False
        fmap (`closesFence` "````") (fenceOf "````") @?= Just True
        map (fmap fenceMark . fenceOf) ["```", "~~~"] @?= map Just [minBound .. maxBound :: FenceMark]
    , testCase "the one line-end splitter: a line feed, a carriage return before one, or a lone carriage return" $ do
        textLines "a\r\nb\rc\n" @?= ["a", "b", "c"]
        textLines "a\n\nb" @?= ["a", "", "b"]
        textLines "" @?= []
    , testCase "a Markdown file with CRLF line ends: the fences are read and the body's lines lose their return" $
        fencedBlocks "# Notes\r\n```sh\r\ngit push origin HEAD\r\n```\r\n"
            @?= [CodeBlock {line = 2, tag = "sh", body = "git push origin HEAD\n"}]
    , testCase "a Markdown file with CR-only line ends: a lone carriage return ends a line, so its block is found" $
        fencedBlocks "# Notes\r```sh\rgit push origin HEAD\r```\r"
            @?= [CodeBlock {line = 2, tag = "sh", body = "git push origin HEAD\n"}]
    , testCase "no fence, or a fence never closed, is no block" $ do
        fencedBlocks "no fence\n" @?= []
        fencedBlocks "```\n" @?= []
    , testCase "a block counts under a shell tag or none when a row matches its body; another tag or no match, not" $ do
        let table = tableWith Nothing
            block tag body = CodeBlock {line = 1, tag, body}
        mapM_ (\tag -> assertEqual (T.unpack tag) True $ blockCounts table $ block tag "git push\n") $ "" : shellTags
        blockCounts table (block "haskell" "git push\n") @?= False
        blockCounts table (block "sh" "echo nothing\n") @?= False
        shellTags @?= ["sh", "bash", "shell", "zsh", "console"]
    , testCase "the run dir is the first segment under the root; none for a file directly under it" $ do
        runDirOf "run-a/x/a.sh" @?= Just "run-a"
        runDirOf "run-a/a.sh" @?= Just "run-a"
        runDirOf "top.sh" @?= Nothing
    , testCase
        "the walk's name rules: .git never entered, a skip-dirs pattern over the name, a checkout below the root alone"
        $ do
            skipsByName [] ".git" @?= True
            skipsByName [] "run-a" @?= False
            skipsByName [snapshot] "notes-snapshot-1" @?= True
            skipsByName [snapshot] "notes" @?= False
            passesOverAsCheckout "run-a/repo" ["a.sh", ".git"] @?= True
            passesOverAsCheckout "run-a/repo" ["a.sh"] @?= False
            -- The root itself (the empty path under the root) is walked whatever it holds.
            passesOverAsCheckout "" ["a.sh", ".git"] @?= False
            isMarkdown "notes.md" @?= True
            isMarkdown "notes.txt" @?= False
    , testCase
        "the counts per class, every class once, in the sum's order; per run dir, most first, a tie by name, root first"
        $ do
            let rows =
                    [ scriptRow "/n/run-b/a.sh" (Just "run-b") Project
                    , scriptRow "/n/run-a/b.sh" (Just "run-a") Project
                    , scriptRow "/n/c.sh" Nothing OneOff
                    ]
            classCounts rows
                @?= [ ClassCount {scriptClass = GenericShell, count = 0}
                    , ClassCount {scriptClass = GenericGitHub, count = 0}
                    , ClassCount {scriptClass = Project, count = 2}
                    , ClassCount {scriptClass = OneOff, count = 1}
                    ]
            classCounts [] @?= [ClassCount {scriptClass, count = 0} | scriptClass <- [minBound .. maxBound]]
            -- All three at one row: the root (Nothing) sorts before any name, then run-a before run-b.
            runDirCounts rows
                @?= [ RunDirCount {runDir = Nothing, count = 1}
                    , RunDirCount {runDir = Just "run-a", count = 1}
                    , RunDirCount {runDir = Just "run-b", count = 1}
                    ]
            runDirCounts (rows <> [scriptRow "/n/run-b/d.sh" (Just "run-b") OneOff])
                @?= [ RunDirCount {runDir = Just "run-b", count = 2}
                    , RunDirCount {runDir = Nothing, count = 1}
                    , RunDirCount {runDir = Just "run-a", count = 1}
                    ]
    ]
  where
    snapshot = compiled "snapshot"
    scriptRow file runDir scriptClass = ScriptRow {file, runDir, scriptClass, hint = "", kind = WholeFile}
    untagged body = CodeBlock {line = 1, tag = "", body}


-- | The whole table over the profile, which the tests' own profile
-- never refuses.
tableWith :: Maybe CensusProfile -> [TableRow]
tableWith census = either (error . show) id $ wholeTable census


-- | A pattern from the test's own literal.
compiled :: Text -> Pattern
compiled = either (error . T.unpack) id . parsePattern
