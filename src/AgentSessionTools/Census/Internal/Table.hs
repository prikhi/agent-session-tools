{- | The procedure table: the generic rows in code and the whole table a
census matches against. The generic rows ('genericRows') are the
commands any project's sessions type by hand: the gh reads and writes,
the gate launches and waits, git, jq, heredocs, process reads and the
other shell commands, each a 'TableRow' built into the tool
('BuiltInRow': its class, 'GenericClass', and the tool command that
covers it when one does). The whole table ('wholeTable') is the
generic rows, then the profile's rows as 'Project', then one derived
'Project' row named @notes-root@ whose pattern is the profile's notes
root taken literally, when the profile has a @[census]@ table; a
profile row named like a generic row or like @notes-root@ is refused
('TableProblem'). A row's pattern is regex-tdfa syntax compiled as the
profile's rows are (case-sensitive; @^@ and @$@ match at every line
boundary of a multi-line command, and a negated class stops at a
newline: @Text.Regex.TDFA.Common@'s @defaultCompOpt@).
-}
module AgentSessionTools.Census.Internal.Table
    ( TableRow (..)
    , RowSource (..)
    , BuiltInRow (..)
    , GenericClass (..)
    , rowClass
    , rowCover
    , genericRows
    , wholeTable
    , notesRootRow
    , notesRootName
    ) where

import Data.List.NonEmpty (nonEmpty)
import Data.Text (Text)

import Data.Map.Strict qualified as Map
import Data.Text qualified as T

import AgentSessionTools.Census.Failure (TableProblem (..))
import AgentSessionTools.Census.Types (CoveringCommand (..), ProcedureClass (..))
import AgentSessionTools.Profile
    ( CensusProfile (..)
    , NotesRoot (..)
    , Pattern
    , Procedure (..)
    , ProcedureName (..)
    , literalPattern
    , parsePattern
    )


-- | One row of the table.
data TableRow = TableRow
    { procedure :: ProcedureName
    -- ^ The row's name, as the table spells it.
    , source :: RowSource
    -- ^ Where the row comes from, which fixes its class and its
    -- covering command.
    , rowPattern :: Pattern
    -- ^ What a command of the procedure looks like.
    }
    deriving stock (Eq, Show)


-- | Where a row comes from.
data RowSource
    = -- | A generic row, built into the tool.
      BuiltIn BuiltInRow
    | -- | A row of the profile's @[census.procedures]@, or the derived
      -- @notes-root@ row: class 'Project', covered by no command.
      FromProfile
    deriving stock (Eq, Show)


-- | What a generic row, built into the tool, says of itself.
data BuiltInRow = BuiltInRow
    { genericClass :: GenericClass
    -- ^ A shell row or a GitHub row.
    , coveredBy :: Maybe CoveringCommand
    -- ^ The tool command that covers the row's first alternative, when
    -- one does. A cover is per row: a command the pattern also matches
    -- that the tool command does not do reads as covered too, and the
    -- close judges it.
    }
    deriving stock (Eq, Show)


-- | The class a generic row gives: the two generic classes.
data GenericClass
    = -- | 'GenericShell'.
      Shell
    | -- | 'GenericGitHub'.
      GitHub
    deriving stock (Eq, Show, Bounded, Enum)


-- | A row's class from its source: a generic shell row is
-- 'GenericShell', a generic GitHub row 'GenericGitHub', a profile's
-- row 'Project'. No row is 'OneOff' (the class of a text no row
-- matches).
rowClass :: RowSource -> ProcedureClass
rowClass = \case
    BuiltIn builtInRow -> case builtInRow.genericClass of
        Shell -> GenericShell
        GitHub -> GenericGitHub
    FromProfile -> Project


-- | The tool command that covers a row's procedure, when one does; a
-- profile's row has none.
rowCover :: RowSource -> Maybe CoveringCommand
rowCover = \case
    BuiltIn builtInRow -> builtInRow.coveredBy
    FromProfile -> Nothing


-- | The whole table: the generic rows; then, when the profile has a
-- @[census]@ table, its rows as 'Project' in name order and the derived
-- 'notesRootRow'. The profile rows named like a generic row, or like
-- the derived row, are 'ProcedureNamesTaken' together, in name order.
-- From a profile row @make-check@ and the root @/srv/notes@ the table
-- ends @make-check@, @notes-root@; from no @[census]@ table it is the
-- generic rows alone; from the profile rows @git-push@ and
-- @notes-root@, the problem naming both.
wholeTable :: Maybe CensusProfile -> Either TableProblem [TableRow]
wholeTable = \case
    Nothing -> Right genericRows
    Just census -> case nonEmpty [name | name <- Map.keys census.procedures, name `elem` taken] of
        Just names -> Left $ ProcedureNamesTaken names
        Nothing ->
            Right $
                genericRows
                    <> [ TableRow {procedure, source = FromProfile, rowPattern = row.commandPattern}
                       | (procedure, row) <- Map.toList census.procedures
                       ]
                    <> [notesRootRow census.notesRoot]
  where
    taken = notesRootName : map (.procedure) genericRows


-- | The derived row: named 'notesRootName', of source 'FromProfile',
-- its pattern the root's path taken literally ('literalPattern'), so a
-- command naming a path under the notes root counts as a project
-- procedure (the run notes are the project's own layout). From the
-- root @/srv/a.b@ the pattern's source is @/srv/a\.b@.
notesRootRow :: NotesRoot -> TableRow
notesRootRow root =
    TableRow
        { procedure = notesRootName
        , source = FromProfile
        , rowPattern = literalPattern $ T.pack root.unNotesRoot
        }


-- | The derived row's name: @notes-root@, the profile key it is built
-- from.
notesRootName :: ProcedureName
notesRootName = ProcedureName "notes-root"


-- | The generic rows: the commands any project's sessions type by hand,
-- none naming an organization, a repository, an owner's tool or a
-- private path; the GitHub rows first, then the shell rows. Each
-- names the tool command that covers it when one does: a cover says
-- the command does what the row's first alternative types by hand, so
-- a session runs it instead; a row with none (a gh read of a pull
-- request; a comment, a review, a merge or a close made through
-- @gh pr@; a git command other than a commit, jq, a heredoc, a loop and
-- the rest) is still typed by hand.
genericRows :: [TableRow]
genericRows =
    [ generic "gh-bot-comment-poll" GitHub (Just WatchCover) "gh api [^|]*issues/[0-9]+/comments|[a-z0-9-]+\\[bot\\]"
    , generic "gh-review-threads" GitHub (Just ThreadsCover) "pulls/[0-9]+/(comments|reviews)|reviewThreads|isResolved"
    , generic
        "gh-ci-status-poll"
        GitHub
        (Just ChecksStatusCover)
        "gh pr checks|gh run (view|list|watch)|actions/runs|check-runs"
    , generic "gh-ci-failed-log" GitHub (Just ChecksClassifyCover) "--log-failed|actions/jobs/[0-9]+"
    , generic "gh-ci-rerun" GitHub (Just ChecksRerunCover) "gh run rerun"
    , generic "gh-pr-files-paginate" GitHub (Just PrFilesCover) "pulls/[0-9]+/files|gh pr (view|diff)[^|]*files"
    , generic "gh-pr-open-edit" GitHub (Just PrOpenCover) "gh pr (create|edit|ready)"
    , generic "gh-pr-review-merge" GitHub Nothing "gh pr (comment|review|merge|close)"
    , generic "gh-pr-read" GitHub Nothing $
        "gh pr (view|list|diff|status)|gh api [^ ]*pulls/[0-9]+[\"' ]"
            <> "|gh api [^ ]*pulls/[0-9]+$"
    , generic "detached-gate-launch" Shell (Just GateLaunchCover) "setsid nohup|nohup "
    , generic "exit-marker-wait" Shell (Just GateWaitCover) "(until|while) [^;]*EXIT="
    , generic "bounded-poll-loop" Shell Nothing "(^ *|[;&|] *)(until|while) |for i in \\$\\(seq|for _ in \\$\\(seq"
    , generic "timestamp-read" Shell Nothing "(^ *|[;&|(] *)date( |;|$|'|\")"
    , generic "git-merge-resolve" Shell Nothing $
        "MERGE_HEAD|diff-filter=U|--ours|--theirs|git merge |git rebase"
            <> "|zdiff3|conflict"
    , generic "git-commit" Shell (Just CommitCover) "git commit"
    , generic "git-push" Shell Nothing "git push"
    , generic "git-stage-hunk" Shell Nothing "apply --cached|add -p|add --patch|git add -N"
    , generic "git-read" Shell Nothing $
        "git (-C [^ ]+ )?(status|log|diff|show|rev-parse|branch|fetch|grep|blame|ls-files|"
            <> "merge-base|rev-list|worktree|describe|remote|cat-file|ls-tree)"
    , generic "sandboxed-home-test" Shell Nothing "HOME=/tmp|HOME=\\$T|export HOME="
    , generic "spike-scratch-dir" Shell Nothing "mktemp -d|git init -q /tmp"
    , generic "transcript-jsonl-mining" Shell (Just TranscriptUsageCover) "\\.jsonl"
    , generic "tool-results-read" Shell Nothing "tool-results/"
    , generic "python-inline" Shell Nothing "python3"
    , generic "notify-send" Shell Nothing "notify-send"
    , generic "mermaid-render" Shell (Just DiagramRenderCover) "mmdc"
    , generic "curl-external" Shell Nothing "curl [^|]*https://"
    , generic "process-inspect" Shell (Just PsCover) "pgrep|ps -o|ps -p|/proc/[0-9]|ss -ltn|kill -0"
    , generic "heredoc-write" Shell Nothing "cat > [^ ]+ <<|cat <<|tee [^ ]+ <<"
    , generic "tmp-log-tail" Shell Nothing "/tmp/[^ ]*\\.log"
    , generic "code-search-read" Shell Nothing $
        "(^ *|[;&|] *)(rg|grep|sed|cat|head|tail|awk|wc|ls|find|cut"
            <> "|sort|uniq|diff|fd|comm) "
    , generic "memory-file-maintenance" Shell Nothing "\\.claude/projects/[^ ]*/memory/|MEMORY\\.md"
    , generic "claude-hooks" Shell Nothing "\\.claude/hooks/"
    , generic "nix-shell-tool" Shell Nothing "nix shell nixpkgs#"
    , generic "hspec-eval-comment" Shell Nothing "\\$> hspec"
    , generic "nix-develop-wrapper" Shell Nothing "nix develop"
    , generic "git-write-ops" Shell Nothing $
        "git (-C [^ ]+ )?(add|rm|mv|stash|checkout|restore|reset|switch"
            <> "|cherry-pick|revert|clean) "
    , generic "git-fixup-autosquash" Shell Nothing "--fixup|autosquash"
    , generic "jq-json" Shell Nothing "(^ *|[;&|] *)jq "
    , generic "shell-for-loop" Shell Nothing "(^ *|[;&|] *)for [A-Za-z_]+ in "
    , generic "tmux-send-keys" Shell Nothing "tmux (send-keys|capture-pane|new-session|list)"
    ]


-- | A generic row from its name, its class, its covering command and
-- its pattern's text.
generic :: Text -> GenericClass -> Maybe CoveringCommand -> Text -> TableRow
generic name genericClass coveredBy patternText =
    TableRow
        { procedure = ProcedureName name
        , source = BuiltIn BuiltInRow {genericClass, coveredBy}
        , rowPattern = builtIn patternText
        }


-- | A pattern from a text spelled as a literal in this module,
-- compiled as the profile's rows are; a text regex-tdfa refuses is a
-- defect of this module, never a call's, and the suite compiles every
-- generic row.
builtIn :: Text -> Pattern
builtIn patternText =
    either (error . T.unpack . ("a built-in census pattern does not compile: " <>)) id $ parsePattern patternText
