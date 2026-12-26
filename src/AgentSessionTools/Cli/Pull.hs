{- | The @pr@ group's specs: @open@, @ready@, @body@, @files@ and
@update@, each with its help, its exit list and its request count (both
in "AgentSessionTools.Cli.Internal.PullCounts", re-exported here); each
command's words as one text ('openCommand', 'readyCommand',
'bodyCommand', 'filesCommand', 'updateCommand'; 'openCommandWords', the
words of @pr open@ as a list); and the state files @open@ and @body@,
and @update@, keep, as the helps name them ('pullStateFileHelp',
'updateStateFileHelp'). The choices here: @--title@ parses at the
command line (one line, trimmed, not empty: 'parseTitle' is the rule);
@N@ goes through the shared pull number argument, and @update@'s
@N...@ are its rest argument, as @watch@'s are; @FILE@ is @body@'s
second positional, and @--current@ its other form, which posts nothing,
so with @--dry-run@ it is a usage error ('bodySource' refuses it). The
command lines as they are read, and their setters, are
"AgentSessionTools.Cli.Internal.PullLine".
-}
module AgentSessionTools.Cli.Pull
    ( pr
    , openCommandWords
    , openCommand
    , readyCommand
    , bodyCommand
    , filesCommand
    , updateCommand
    , openRequests
    , readyRequests
    , bodyRequests
    , bodyCurrentRequests
    , filesRequests
    , updateRequests
    , pullStateFileHelp
    , updateStateFileHelp
    , openExitHelp
    , readyExitHelp
    , bodyExitHelp
    , filesExitHelp
    , updateExitHelp
    ) where

import Data.Bifunctor (first)
import Data.Text (Text)
import System.Console.CmdArgs.Explicit (Arg (..))

import Data.Text qualified as T

import AgentSessionTools.Cli.Internal.PullCounts
    ( bodyCurrentRequests
    , bodyExitHelp
    , bodyRequests
    , filesExitHelp
    , filesRequests
    , openExitHelp
    , openRequests
    , readyExitHelp
    , readyRequests
    , updateExitHelp
    , updateRequests
    )
import AgentSessionTools.Cli.Internal.PullLine
    ( BodyLine (..)
    , FilesLine (..)
    , OpenLine (..)
    , ReadyLine (..)
    , UpdateLine (..)
    , bodyNumbered
    , bodySource
    , filesNumbered
    , readyNumbered
    , updateNumbered
    , withBase
    , withBodyDryRun
    , withBodyFile
    , withCurrent
    , withDraft
    , withOpenBody
    , withOpenDryRun
    , withReadyDryRun
    , withTitle
    , withUpdateDryRun
    )
import AgentSessionTools.Cli.Internal.PullNumber (numberArgument, numberOf, parsePullNumberRaw)
import AgentSessionTools.Cli.Internal.Spec (Node, Parse, Spec (..), group, leaf, nonEmptyText, switch, valued)
import AgentSessionTools.Cli.Types
    ( BodyOptions (..)
    , Command (..)
    , FilesOptions (..)
    , OpenOptions (..)
    , ReadyOptions (..)
    , UpdateOptions (..)
    )
import AgentSessionTools.GitHub.Effect.Pulls (getPullRequests)
import AgentSessionTools.GitHub.Pull (Title, parseTitle)
import AgentSessionTools.GitHub.Types (Branch, Readiness (..), parseBranch)
import AgentSessionTools.GitHub.Write (WriteMode (..))
import AgentSessionTools.Pull.Types (bodyLimit, currentBodyShown)
import AgentSessionTools.Pull.Update.Types (gainedShown)


-- | @pr@: the five commands.
pr :: Node
pr =
    group
        prWord
        ( "A pull request opened, marked ready or given a new body only after the pre-checks (for open and body: "
            <> "no private term of any profile and no attribution trailer in the text, the body's size, its "
            <> "paragraphs one line each; for open, also the branch pushed and no scratch file (a session's own "
            <> "draft, named by the profile's [scratch] patterns) added; for ready: ours, and a draft) and read "
            <> "back after the write; the file list past "
            <> "gh pr view's 100-file "
            <> "cut; the base merged into a pull request's branch, and the branch pushed, only after what the base "
            <> "gained and the commits to push were shown. "
            <> "Typical use: pr open "
            <> "--title T --body FILE after the push; pr ready N when a draft is ready for review; pr body N "
            <> "--current then pr body N FILE to replace a body; pr files N before writing a body that lists the "
            <> "files; pr update N, twice, when watch prints a behind or a CONFLICTING item. One command's flags: "
            <> "pr COMMAND --help."
        )
        "give a command (open, ready, body, files, update)"
        [open, ready, body, files, update]


-- | The group's word.
prWord :: String
prWord = "pr"


-- | @open@'s words as the command line spells them, @pr open@: the one
-- source for the usage stop the wiring raises when @open@ has no base
-- (its @baseRequired@, whose error takes the words as a list) and for
-- 'openCommand'.
openCommandWords :: [String]
openCommandWords = [prWord, openWord]


-- | @open@'s word.
openWord :: String
openWord = "open"


-- | @pr open@ as one text, the form the stop lines name a command in.
openCommand :: Text
openCommand = T.pack $ unwords openCommandWords


-- | @pr ready@ as one text, the form the stop lines name a command in.
readyCommand :: Text
readyCommand = prCommand readyWord


-- | @pr body@ as one text, the form the stop lines name a command in.
bodyCommand :: Text
bodyCommand = prCommand bodyWord


-- | @pr files@ as one text, the form the stop lines name a command in.
filesCommand :: Text
filesCommand = prCommand filesWord


-- | A leaf's words as the command line spells them, @pr@ then the word,
-- as one text. From @ready@ it is @pr ready@.
prCommand :: String -> Text
prCommand word = T.pack $ unwords [prWord, word]


-- | @ready@'s word.
readyWord :: String
readyWord = "ready"


-- | @body@'s word.
bodyWord :: String
bodyWord = "body"


-- | @files@'s word.
filesWord :: String
filesWord = "files"


-- | @pr update@ as one text, the form the stop lines name a command in.
updateCommand :: Text
updateCommand = prCommand updateWord


-- | @update@'s word.
updateWord :: String
updateWord = "update"


-- | @pr open --title T --body FILE [--base B] [--draft] [--dry-run]@.
open :: Node
open =
    leaf
        Spec
            { name = openWord
            , help =
                "Run it after the push, with the body in a file, to open a pull request from the current branch "
                    <> "into B (the profile's [repository] default-base without --base); --title and --body are "
                    <> "required. Before anything is sent: the title and the body are scanned for every profile's "
                    <> "private terms, the attribution trailer and the attribution line (both built into the "
                    <> "tool); the body as sent is checked against "
                    <> "the limit of "
                    <> show bodyLimit
                    <> " characters (as community captures of GitHub's refusal spell it; no page states it) and "
                    <> "its paragraphs must be one line each (GitHub keeps line breaks: its page Basic writing and "
                    <> "formatting syntax, Line breaks), where a paragraph is a plain line after a plain line, a "
                    <> "list item or a quote, and lines in fenced code, lists, tables, headings, quotes, HTML, "
                    <> "rules and indented code are exempt; HEAD must be on a branch that origin has at HEAD's "
                    <> "commit; no pull request may be open from that branch into B; and no file the branch adds "
                    <> "against its merge base with origin/B may have a name matching a pattern of the profile's "
                    <> "[scratch] table (a scratch file: a session's own draft, named by a shell glob over the "
                    <> "file's own name such as msg*.txt; the next command then takes each such file out of the "
                    <> "index, keeping it on disk, and that removal is then committed and pushed); with such "
                    <> "patterns and no merge base with origin/B here it refuses before anything is sent, the next "
                    <> "command fetching B into origin/B and deepening the history: run it, then open again. When "
                    <> "the fetch fails with couldn't find remote ref, origin has no branch B: check B's name (git "
                    <> "ls-remote --heads origin) and fix --base or the profile's default-base, or push B first. "
                    <> "The other cases (a clone still shallow after the fetch, a branch with no history shared "
                    <> "with B, whose way out is a merge, a push, then the open again) are in the README's scan "
                    <> "section. Every refusal prints at once, then the next command when one exists. The base is "
                    <> "GitHub's to refuse (a 422 at the post, which the dry run cannot see), except a base with no "
                    <> "merge base here under scratch patterns, refused before anything is sent. Prints "
                    <> "OK with the number, "
                    <> "draft or ready, the head's "
                    <> "commit, the base and the url; the body GitHub holds is saved in the state file for pr "
                    <> "body. The body is normalized before it is sent: CR and CRLF line ends become LF, the "
                    <> "spaces and tabs ending each line and the blank lines at both ends are dropped; an empty "
                    <> "body is allowed. --dry-run runs every pre-check, sends nothing and reports the request "
                    <> "(the text form on the line after the verdict, the JSON form in its request field). The "
                    <> "request count per run below is the listing of open pull requests from the branch, the "
                    <> "post and the read-back."
            , exits = openExitHelp
            , requests = openRequests
            , stateFiles = pullStateFileHelp
            , start = OpenLine {title = Nothing, bodyFile = Nothing, base = Nothing, readiness = Ready, mode = Post}
            , flags =
                [ valued
                    ["title"]
                    "T"
                    "The title: one line, not empty; the space around it is dropped"
                    parseTitleFlag
                    withTitle
                , valued
                    ["body"]
                    "FILE"
                    ( "The file holding the body, as UTF-8, at the path given (relative to the current directory); "
                        <> "an empty body is allowed"
                    )
                    parseFileFlag
                    withOpenBody
                , valued
                    ["base"]
                    "B"
                    "The branch to merge into; the profile's [repository] default-base without it"
                    parseBranchFlag
                    withBase
                , switch ["draft"] "Open it as a draft" withDraft
                , switch ["dry-run"] "Run the pre-checks and report the request instead of posting it" withOpenDryRun
                ]
            , arguments = ([], Nothing)
            , finish = \_ line -> do
                title <- maybe (Left "give --title T, the pull request's title") Right line.title
                bodyFile <- maybe (Left "give --body FILE, the file holding the body") Right line.bodyFile
                Right $
                    PullOpen
                        OpenOptions {title, bodyFile, base = line.base, readiness = line.readiness, mode = line.mode}
            }


-- | @pr ready N [--dry-run]@.
ready :: Node
ready =
    leaf
        Spec
            { name = readyWord
            , help =
                "Run it when a draft of yours is ready for review, on pull request N. N must be among the "
                    <> "logged-in user's open pull requests (one search) and a draft; then the draft flag is cleared "
                    <> "(GraphQL's markPullRequestReadyForReview) and the pull request is read back as open and ready. "
                    <> "Prints OK with the number, ready, the head's commit, the base and the url. --dry-run runs the "
                    <> "pre-checks, sends nothing and reports the mutation (the text form on the line after the "
                    <> "verdict, the JSON form in its request field). The request count per run below is the search "
                    <> "(one page of 100 open pull requests of yours; each further 100 adds one), the mutation and the "
                    <> "read-back."
            , exits = readyExitHelp
            , requests = readyRequests
            , stateFiles = "none"
            , start = ReadyLine {number = Nothing, mode = Post}
            , flags =
                [switch ["dry-run"] "Run the pre-checks and report the mutation instead of posting it" withReadyDryRun]
            , arguments = ([numberArgument readyNumbered], Nothing)
            , finish = \_ line ->
                (\number -> PullReady ReadyOptions {number, mode = line.mode}) <$> numberOf line.number
            }


-- | @pr body N (FILE | --current) [--dry-run]@.
body :: Node
body =
    leaf
        Spec
            { name = bodyWord
            , help =
                "Run it to replace the body of pull request N with FILE's, after pr body N --current has read the "
                    <> "body GitHub holds. With no body read yet, or GitHub's body not the one last read (another "
                    <> "writer changed it), it refuses and names --current as the next command, so nothing is "
                    <> "overwritten under another writer. FILE or --current, one of them. FILE is read at the path "
                    <> "given (relative to the current directory), scanned and checked as pr open's body is (the "
                    <> "private terms, the attribution terms, the size, the wrapped paragraphs) and normalized as "
                    <> "pr open's is; a file empty once normalized is refused (an empty body is allowed at pr open "
                    <> "alone); a body equal to GitHub's after that is reported unchanged and nothing is sent. Else "
                    <> "the body is posted, read back and compared with what the write planned (the state, head, "
                    <> "base, title, body and readiness it expects to read back), and GitHub's body is saved. "
                    <> "Prints OK with the number, draft or ready, the head's commit, the base and the url. "
                    <> "--current reads GitHub's body, saves it and prints it as an indented block, cut at "
                    <> show currentBodyShown
                    <> " characters on a line boundary, then one line naming the lines left out; the whole body "
                    <> "is in "
                    <> pullStateFileHelp
                    <> " and under --json. --dry-run runs every pre-check, sends nothing and "
                    <> "reports the request (the text form on the line after the verdict, the JSON form in its "
                    <> "request field). The request count per run below is the read, the replace and the read-back; "
                    <> show getPullRequests
                    <> " when the body is unchanged, and "
                    <> show bodyCurrentRequests
                    <> " under --current."
            , exits = bodyExitHelp
            , requests = bodyRequests
            , stateFiles = pullStateFileHelp
            , start = BodyLine {number = Nothing, file = Nothing, current = False, mode = Post}
            , flags =
                [ switch
                    ["current"]
                    "Read the body GitHub holds, print it and save it, instead of replacing it"
                    withCurrent
                , switch ["dry-run"] "Run the pre-checks and report the request instead of posting it" withBodyDryRun
                ]
            , arguments = ([numberArgument bodyNumbered, fileArgument withBodyFile], Nothing)
            , finish = \_ line -> do
                number <- numberOf line.number
                source <- bodySource line
                Right $ PullBody BodyOptions {number, source}
            }


-- | @pr files N@.
files :: Node
files =
    leaf
        Spec
            { name = filesWord
            , help =
                "Run it before writing a body that lists the files of pull request N: every file it changes, past "
                    <> "the 100-file cut of gh pr view --json files, one line each with its status (added, removed, "
                    <> "modified, renamed, copied, changed, unchanged; under --json the status is spelled FileAdded, "
                    <> "FileRemoved and so on), the lines it added and deleted, and its path; the verdict counts the "
                    <> "files and sums the lines. One request per 100 files."
            , exits = filesExitHelp
            , requests = filesRequests
            , stateFiles = "none"
            , start = FilesLine {number = Nothing}
            , flags = []
            , arguments = ([numberArgument filesNumbered], Nothing)
            , finish = \_ line -> (\number -> PullFiles FilesOptions {number}) <$> numberOf line.number
            }


-- | @pr update [N...]@.
update :: Node
update =
    leaf
        Spec
            { name = updateWord
            , help =
                "Run it when watch prints a behind or a CONFLICTING item, on pull requests N... (none given: the "
                    <> "signed-in user's open pull requests of this repository), to bring each one's base into its "
                    <> "branch by a local merge in its own worktree, run twice: the first call, which prints what the "
                    <> "base gained and the commits to push, merges and pushes nothing; the second merges and pushes. "
                    <> "A pull request not open is refused first. Then GitHub's merge state is read, and a pull "
                    <> "request whose merge state is neither BEHIND nor DIRTY (in conflict with the base) is skipped: "
                    <> "GitHub reads it as not behind, or, at UNKNOWN, cannot determine it yet (call again later). "
                    <> "Over the pull requests left, every pre-check runs before any write and every refusal prints "
                    <> "at once: the head in this repository, a worktree here with the head branch checked out, and "
                    <> "that worktree with no tracked change and no merge or cherry-pick in progress. Then one git "
                    <> "fetch --no-tags of every base and head branch left, each into origin/<branch> by an explicit "
                    <> "refspec, so a single-branch clone's origin/<branch> moves as well, with git's own terminal "
                    <> "prompt off (ssh or an askpass program may still prompt). In each worktree: with no merge "
                    <> "base with origin/<base> it stops, its line naming the fetch that deepens a shallow clone; "
                    <> "with HEAD holding both origin/<base> and origin/<head> and at origin/<head>, it is up to "
                    <> "date here. Else, unless the state file holds the two tips the fetch read (origin/<base> and "
                    <> "origin/<head>) and the worktree's HEAD, it prints what the base gained since the merge base "
                    <> "and saves it with the tips and HEAD, merging and pushing nothing: the commits on HEAD that "
                    <> "origin/<head> lacks (which the push sends), origin/<head>'s commits HEAD lacks, the base's "
                    <> "commits HEAD lacks (first parent, newest first), every file the base changed, each marked "
                    <> "when the branch (HEAD or origin/<head>) changed it too and when the profile's [repository] "
                    <> "rule-paths names it, and the definitions the base added or changed in the files the "
                    <> "profile's [repository] definitions name (a definition the base removed is not listed; a "
                    <> "removal alone marks the nearest definition above it; without either key the report says that "
                    <> "check did not run). The printed lists of what the base gained are cut at "
                    <> show gainedShown
                    <> " characters on a line boundary over every pull request: each one's head part (its rule "
                    <> "files, the files both sides changed and the commits to push or merge first) prints whole "
                    <> "first, the rest after; the lines left out are in the state file, and a pull request whose "
                    <> "head part does not fit is not saved and is shown again. Read it, then run the next command, "
                    <> "pr update N...: with the same tips and HEAD it merges origin/<head> first when HEAD lacks "
                    <> "it, then origin/<base> (git merge --ff --commit --no-squash --no-edit, the hooks run), reads "
                    <> "each merge commit's message back for every profile's private terms and the attribution terms "
                    <> "(a hit stops that pull request before its push), and pushes the branch, never forced, the "
                    <> "pre-push hook run; a base or a HEAD that moved since is shown again, never merged or pushed "
                    <> "unread. A merge that stops on a conflict names the unmerged paths and leaves the merge in "
                    <> "progress, never pushed: resolve each path, git -C <worktree> add -- <path> and git -C "
                    <> "<worktree> commit --no-edit end the merge, and pr update N then shows what is left and the "
                    <> "commits to push; or git -C <worktree> merge --abort; the line prints each command whole. "
                    <> "After a push the next command is watch N --wait, when no show or missing merge base comes "
                    <> "first. One line per pull request: updated, up to date, skipped with the state, shown, a "
                    <> "conflict with its paths, a merge declined or a push refused with git's output, a term in a "
                    <> "merge commit, or no merge base. Nothing posts through GitHub's API; the push is git's. "
                    <> "--dry-run runs every read, the fetch (it writes the remote-tracking refs alone) and every "
                    <> "pre-check, then merges nothing, pushes nothing and saves no state file: the report names each "
                    <> "show it would print and each merge and push it would make. The request count per run below "
                    <> "is one pull request named, merged and pushed: its read, the fetch and the push; a skipped one "
                    <> "costs its read alone, a shown one its read and the fetch; each further one adds its read "
                    <> "and, when pushed, its push; under --dry-run the push makes no request; none named adds 1 per "
                    <> "100 open pull requests."
            , exits = updateExitHelp
            , requests = updateRequests
            , stateFiles = updateStateFileHelp
            , start = UpdateLine {numbers = [], mode = Post}
            , flags =
                [ switch
                    ["dry-run"]
                    ( "Run the reads, the fetch and the pre-checks and report the merges and pushes instead of "
                        <> "making them"
                    )
                    withUpdateDryRun
                ]
            , arguments = ([], Just numbersArgument)
            , finish = \_ line -> Right $ PullUpdate UpdateOptions {numbers = line.numbers, mode = line.mode}
            }
  where
    numbersArgument =
        Arg
            { argValue = \raw line -> (`updateNumbered` line) <$> parsePullNumberRaw raw
            , argType = "[N...]"
            , argRequire = False
            }


-- | The state file @open@ and @body@ keep, as the help names it; the
-- suite ties it to the path rule 'AgentSessionTools.Pull.State.pullStateFile'.
pullStateFileHelp :: String
pullStateFileHelp = "pulls/<pr>.json"


-- | The state file @update@ keeps, as the help names it; the suite ties
-- it to the path rule 'AgentSessionTools.Pull.State.updateStateFile'.
updateStateFileHelp :: String
updateStateFileHelp = "updates/<pr>.json"


-- | @T@ through 'parseTitle'; refused in the parser's words.
parseTitleFlag :: Parse Title
parseTitleFlag = first T.unpack . parseTitle . T.pack


-- | @B@ through 'parseBranch'; refused in the parser's words.
parseBranchFlag :: Parse Branch
parseBranchFlag = first T.unpack . parseBranch . T.pack


-- | @FILE@: a path, not empty.
parseFileFlag :: Parse FilePath
parseFileFlag = fmap T.unpack . nonEmptyText


-- | @FILE@: the file holding the new body, through 'parseFileFlag', set
-- into the command's line by the function given; shown as @[FILE]@,
-- since @--current@ is the other form; a refusal names @FILE@, the
-- positional's own word, whereas a flag's refusal is prefixed with the
-- flag's name by the spec.
fileArgument :: (FilePath -> b -> b) -> Arg b
fileArgument set =
    Arg
        { argValue = \raw line -> (`set` line) <$> first (const noFile) (parseFileFlag raw)
        , argType = "[FILE]"
        , argRequire = False
        }
  where
    noFile = "FILE is the file holding the new body, not an empty name"
