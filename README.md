# agent-session-tools

A Haskell command-line tool: one command for each question a coding agent  
keeps asking about a GitHub repository, its git checkout or its own session.
Twelve commands exist today:

* `doctor`: can this machine run the tool here, one line per check: a
  profile for the checkout, gh's login, the token, the state dir, git and
  gh, and the gate log dir (where `gate`, below, keeps its logs). The
  gate log dir's line is skipped in two cases:
  - when the profile has no `[gate]` table;
  - when doctor's `state dir writable` line skips; the gate log dir's
    line then shows the state dir line's skip reason.

  The files it names:
  [docs/use/gate-and-ps.md](docs/use/gate-and-ps.md#where-the-files-are).
- `scan`: finds private terms (the names, hosts and paths the profiles list,
  plus the two AI-attribution terms built into the tool, the attribution
  trailer and the attribution line) in the tracked files, in the commit
  messages since the merge base with the default branch and in the lines
  those commits added. A profile's `[[private.allow]]` entries (each a
  `term` and its `paths`, as `profiles/example.toml` shows; a profile
  lives at `$XDG_CONFIG_HOME/agent-session-tools/profiles/<name>.toml`,
  `~/.config` by default) allow a term of that profile, such as a
  maintainer address, in the tracked files the entry names (a package
  file, say): on disk and in the lines that commits added to them. An
  entry may name a tracked symbolic link: it then allows the term in the
  lines commits added to the link, since a link's content on disk is not
  scanned. A hit in a commit message is never allowed.
  When a named file's name holds a double quote, a backslash or an ASCII
  control character, only its hits on disk are allowed. The entries apply
  only while that profile is the one in use (the one `--profile` names,
  else the one whose origin matches the checkout's). The terms still
  come from every profile. An allowed hit is not listed and does not make
  the scan exit 1; the scan prints, per entry, how many it allowed. An
  entry naming a path that is not a tracked file the scan reads (a
  submodule's path included) stops the scan with exit 2 before any file
  is read. The `pr open` and `pr body` pre-checks
  still refuse an allowed term: a posted text has no path. With a
  `[scratch]` table in the profile in use (its `patterns = [...]` list of
  shell globs over a file's own name, such as `msg*.txt` for the drafts
  of commit messages a session writes, as `profiles/example.toml`
  shows), the scan also fails on each file the branch adds since the
  merge base whose name a pattern matches, naming the file and the
  pattern. A file counts when `HEAD` holds it and the merge base does
  not, so a staged draft, or one a later commit removed, does not. A
  commit that takes the file out of the branch clears the failure (`git
  rm --cached` keeps the draft on disk). With no merge base (a base
  never fetched, a shallow clone, a mistyped `default-base`, or no shared
  history), with a `[scratch]` table or without, every commit `HEAD`
  reaches in this clone is scanned, and the verdict line ends by saying
  so, naming the base ref; under scratch patterns it adds that every
  file of `HEAD` was counted as added. A `scratch` line (a scratch file
  the branch adds) or a `commit` or `added` hit line (a hit in a commit
  message, or in a line a commit added) may then be the base's own
  history, and a shallow clone holds no
  commit past its depth, so older commits stay unread until fetched.
  When the profile sets `default-base` (the base is then a branch), the
  report's last line is the next command, the fetch `pr open` prints.
  Without it, set `default-base` in the profile's `[repository]` table
  (`git ls-remote --symref origin HEAD` names the remote's default
  branch), then scan again. The way out, in order:
  1. Run the printed fetch, then `scan` again.
  2. When the fetch fails with `couldn't find remote ref`, read `git
     ls-remote --heads origin`. When it lists no branch at all, the
     remote is empty (a repository's first push), and the lines are the
     branch's own. When it lists branches but not the base, the base's
     name is wrong: fix `default-base`, then `scan` again.
  3. When the fetch runs and the clause remains, read `git rev-parse
     --is-shallow-repository`. While it prints `true`, `origin` lacks the
     history the clone's boundary needs (a clone of a fork whose `origin`
     names the base): fetch it whole from the remote the clone's history
     came from (`git fetch --unshallow <that remote>`), then `scan` again,
     and never merge. Once it prints `false` and the clause remains, the
     branch shares no history with its base: `git merge
     --allow-unrelated-histories 'origin/<base>'` gives it a merge base,
     the merge never before the fetch, then `scan` again (for `pr open`:
     push, then open again).

  Act on a `scratch`, `commit` or `added` line only when the verdict
  names no missing merge base, or when step 2 found the remote with no
  branch at all.
- `gate`: a build or test command started detached from the session and
  waited on by its log (`gate launch NAME -- CMD ARGS...`,
  `gate wait NAME [--bound SECS]`, `gate status`, `gate log NAME`,
  `gate forget NAME`). One session with real output:
  [docs/use/gate-and-ps.md](docs/use/gate-and-ps.md#one-session-start-to-end).
- `ps`: every process whose working directory is at or under the checkout
  root, with the TCP ports it listens on, so a session sees what runs under
  its checkout before it pauses; nothing is killed. When to run it:
  [docs/use/gate-and-ps.md](docs/use/gate-and-ps.md#the-three-rules-under-a-tool-timeout).
- `threads`: prints every review thread of a pull request, whole, with
  whether it is resolved and by whom, then, after the threads, the review
  bodies and the conversation comments, so that a reply or a fix answers a
  thread's last reply, not its root. The two forms are `threads N` and
  `threads N --unresolved`, which prints only the threads not marked
  resolved (the review bodies and the conversation comments still print);
  `N` is the pull request's number.
- `checks`: the checks on a pull request's head, required ones first.
  `checks status N` answers whether the required checks pass (and nothing
  about the optional ones unless `--all` asks); `checks classify N [JOB]`
  answers why a red job is red, from its evidence (the failing step and
  its exit code, the log's last 30 lines ending at its last error line,
  the base branch's results, the results of the other jobs of the same
  matrix), with one class per job: Stopped (cancelled, timed out,
  failed at startup or stale), RunnerFailed (no step concluded), Setup
  (the failing step matches the profile's setup-steps), BaseRed (the base
  is red on the same job), Flaky (another job of the same matrix passed
  the step), Ours (the change's own failure), or Undecided (what the
  evidence lacked); and `checks rerun N JOB [--dry-run]` reruns a
  classified job once per workflow run and job name, refusing while its
  run is in progress, when its attempt moved since the classification,
  when a rerun is already recorded, or when the class forbids one. `JOB`
  is the job's name as `checks status` lists it, in single quotes for the
  shell, as the tool's own `next:` lines print it.
- `watch`: what changed on the pull requests you follow since the last
  poll, each item once: new comments, a review bot's edited comment, reviews,
  line comments, threads resolved or unresolved, the head moved, the
  required checks' summary, the mergeable value, the pull request behind
  its base (once per head, followed by the `pr update N` line, as a
  conflict is), a close, a merge, a reopen;
  a pull request's first poll prints the required checks' summary, the
  mergeable value and a `BEHIND` merge state as they stand. `watch N...` polls the pull requests
  named; `watch` alone polls your open pull requests; `watch N --since TIME`
  widens the window back to TIME, never forward; `watch N --wait` polls
  until a decision (`--wake decisions`, the default: a review approving or
  requesting changes, the required checks all passing or skipping, a check
  newly red, a conflict, the pull request behind its base, a close or a
  merge) or any item (`--wake all`),
  under a bound (`--bound SECS`, else the profile's `[watch]
  bound-seconds`), exits 0 on a wake, even when a red check woke it,
  exits 4 on the bound with the news held so far (run the printed
  `next:` line to go on), and ends at once, exit 0, when no watched pull
  request is open; a read that fails for the network, a server error, a
  search GitHub cut short or a listing that changed while read is read
  again at the next poll, and ends the wait (exit 6, its stop line saying
  what failed) only if it is still failing when the bound comes; any
  other failure ends the wait at once (exit 2 for a pull request GitHub
  does not have, else 6), as any failure of a single poll does; after a
  rate limit the request layer did not wait out, call again once the wait
  its stop line names has passed, and after exit 6 call again when what
  the stop line names is mended. Call a wait as the gate's wait is called,
  one foreground command with the tool timeout at its ceiling (600000 ms)
  and no `--bound` or one under 600 that leaves room for the last poll's
  reads (the example's 540 leaves 60 s, room for reads that answer, not
  for one that gets no reply):
  [docs/use/gate-and-ps.md](docs/use/gate-and-ps.md#the-three-rules-under-a-tool-timeout);
  for a pull request whose checks run longer, give `--bound` from 600 to
  7200 and run the call as one background command (a Bash call with
  `run_in_background`, or a REPL command with a timeout of a few seconds
  of its own, which moves it to the background), whose end the harness
  reports; its `next:` line keeps the `--bound`, so run it the same way.
- `pr`: the pull request writes, each after its pre-checks; `open`,
  `ready` and `body` post to GitHub through its API, and `update` pushes
  through git, each reading its write back after.
  `pr open --title T --body FILE [--base B] [--draft] [--dry-run]`
  opens a pull request from the current branch once the title and the
  body hold no private term or attribution line, the body is within the
  size limit with one line per paragraph, the branch is pushed at `HEAD`,
  nothing is open from it, and the branch adds no file the profile's
  `[scratch]` patterns name. Each such file gets a refusal, and the
  refusals share one next command: it takes every such file out of the
  index and keeps it on disk, and it commits nothing, so you then commit
  and push the removal. With no merge base with `origin/<base>`, `pr
  open` refuses on that, and its next command fetches the base into
  `origin/<base>` and deepens a shallow clone. That fetch mends a base
  not fetched here or a shallow clone, not a mistyped base. The other
  cases
  (a failed fetch, a clone still shallow after it, a branch with no
  history shared with its base) take the way out the `scan` entry above
  lists, a push before the second `pr open`. It answers the number, draft or ready, the head's commit, the base and
  the url. `pr ready N [--dry-run]` marks a
  draft of yours ready for review. `pr body N --current` prints the body
  GitHub holds and saves it; `pr body N FILE [--dry-run]` then replaces
  it from the file, refusing when the body moved under another writer
  since, and reporting an unchanged body without sending it. `pr files N`
  lists every file the pull request changes with its status and its lines
  added and deleted, past the 100-file cut of `gh pr view --json files` (on
  a pull request of more than 100 files, `gh pr view N --json files --jq
  '.files | length'` prints 100). Every refusal prints at once; the
  `--dry-run` of `open`, `ready` and `body` reports the exact request.
  `pr update [N...] [--dry-run]` brings each pull request's base into its
  branch (none named: your open pull requests) when GitHub reads it
  behind its base or in conflict, by a local merge in the worktree that
  has its branch checked out, never a rebase and never a force: the
  first call fetches the base and the head and prints what the base
  gained since the merge base (the commits, the files both sides
  changed, the rule files the profile's `[repository] rule-paths` name,
  and the definitions: the lines the profile's `[repository]
  definitions` patterns match per kind of file, as
  `profiles/example.toml` shows) and the commits the push would send, and
  merges and pushes nothing; the next call, with the same two tips
  fetched (`origin/<base>` and `origin/<head>`, the pull request's own
  branch as origin holds it) and the worktree's `HEAD` unmoved, merges
  `origin/<head>`, then the base, reads the message of every commit the
  push would send for the private and attribution terms, and pushes, the
  pre-push hook run. A merge git declines otherwise, or a refused push,
  prints git's output on that pull request's line, which names the next
  step. A term found holds that pull request's push: the commit stays in
  `HEAD`, every later push checks it again, the next call showing first
  when `HEAD` moved, and the line names each commit holding a term and
  the term, to be reworded by hand before calling again (a term a hook
  adds comes back until the hook is mended). What the first call prints
  is its show; a long show is cut at 20,000 characters over the run, the
  first pull request's head part (its rule files, the files both sides
  changed, the local commits the push would send and `origin/<head>`'s
  commits `HEAD` lacks) printed whole whatever its size, each later head
  part printed whole when it fits and else not printed and not saved, so
  the next call shows it again; the lines left out of a printed show are
  in the state file `updates/<pr>.json`, and under `--dry-run`, which
  saves none, in the report of `pr update N --dry-run --json`. A conflict
  stops that pull request with its paths named and the merge left in
  progress: its line gives the commands, each run in the worktree, to add
  the resolved paths and end the merge with `git commit --no-edit`, after
  which `pr update N` shows what is still to merge and the commits to
  push, and the call after that pushes, or to abort the merge. A base or
  a `HEAD` that moved since the show is shown again. `--dry-run` runs the
  reads and the fetch, and merges, pushes and saves nothing: a pull
  request no saved show matches gets its show, printed and not saved, and
  one a saved show matches is reported with each merge and push it would
  make.
- `transcript`: a session's own transcript, read from the jsonl the
  harness keeps and its subagents dir. `transcript usage SESSION` answers
  what the session cost: its tokens per model over its jsonl and every
  subagent file, each message counted once, priced from the profile's
  `[transcript.prices]` (one row per model, named as the jsonl spells it,
  with USD per million tokens as `input`, `cache-write`, `cache-read` and
  `output`, as `profiles/example.toml` shows; a model with tokens and no
  row prints WARN, and a model with no tokens costs 0 with or without a
  row), the subagents' spend beneath. `transcript turns SESSION
  [--since TIME] [--last N]` answers what you told the session: your turns
  from the three channels the harness writes them in (`user`: the user
  record you typed; `queued_command`: a message you typed while the agent
  worked, as delivered; `enqueue`: the same message as it entered the
  queue), oldest first, each message once with the channels it was seen
  in, so a session resumed after a compaction reads your last instruction
  before trusting any summary. `SESSION` is a session id or a jsonl's
  path. An id is found as `<id>.jsonl`: the directories beneath the
  profile's `projects-dir` (where the harness keeps its transcripts, one
  directory per session's start directory) are read in name order, and
  the first that holds it is the one read.
- `census`: what sessions typed by hand instead of running a command, for
  a run's close. `census commands [SESSION...]` reads every Bash tool call
  of the sessions' transcripts (each session's jsonl and every jsonl under
  its subagents dir, so a subagent's commands count under its session;
  every session beneath `projects-dir` when none is named; two names
  that locate the same jsonl path, compared as text, are read once),
  sets aside the commands that look like they carry a credential,
  matching none of them and reporting how many, and matches
  the rest, whole, against the procedure table: the generic rows built
  into the tool (the gh reads and writes, the gate launches and waits,
  git, jq, heredocs, process reads and the other shell commands), the
  profile's `[census.procedures]` rows (each a regex and the private
  file or target the procedure's logic lives in, as
  `profiles/example.toml` shows) and a row that matches the `notes-root`
  path literally; it prints one row per procedure ranked by the distinct
  sessions that typed it, with its command count, up to two sample
  commands and, when one of the tool's commands covers the procedure,
  that command's name. `census scripts [DIR]` walks `DIR`, else the
  profile's `[census] notes-root` (the directory of every run's notes),
  for the script files (by the name's ending or by the execute bit) and
  the fenced shell blocks, in Markdown files, whose body a procedure row
  matches, one row each with its run dir (the first directory under the
  root), its class
  (`Project` when a profile row or the notes-root row matches the
  content; else `GenericGitHub` when a GitHub row does; else
  `GenericShell` when a shell row does; else `OneOff`, a file only, since
  a block no row matches is not listed) and a hint (a file's first line
  that is not blank, a shebang, a `#` comment or a `set -`, `import`,
  `from`, `"""` or `cd` line; a block's first line that is not blank or
  a `#` or `//` comment; cut to 90 characters); it never follows a link,
  never enters `.git`, and passes over any directory below the root that
  holds a `.git` entry (a checkout) and the names `[census] skip-dirs`
  lists. Without a `[census]` table in use the verdict opens `WARN`,
  since no profile row, no notes-root row and no `skip-dirs` pattern
  takes part (`.git` and a checkout are still passed over). A generic
  row two or more sessions typed that names no covering command is
  a candidate the run's close judges against the theorem (the close
  checklist's Census item in
  [docs/agents/process.md](docs/agents/process.md)).
- `commit`: commits the named paths and nothing else, in place of `git
  commit`: `commit --message-file FILE PATH...`, each path a file's, a
  link's or a submodule's (never a directory or a glob), read from the
  current directory as git reads one; a directory's files are named one
  by one, a removed directory's too. `FILE` is a file on disk (`-` is a
  file named `-`, never standard input). What another session or person
  staged outside the named paths stays staged and out of the commit. The
  one exception: a named new path where git tracks a file or a link at
  one of its directories, or entries under it (a file and a directory
  swapped), takes those entries out of git's index, and the commit holds
  their removal, which the check of the commit afterwards counts as
  planned, not as a difference. A named path is committed as it is on disk, its staged and
  unstaged changes alike. A removed file is named like any other. After
  a plain `mv`, name the old path and the new: git sees a deletion and a
  new file. The deleted path of a plain `mv` or `rm` is committed only
  when it is named, and nothing warns when it is left out. Before any
  write it refuses, every refusal at once (exit 3): a message that is
  not UTF-8, empty, or holds a private term (every profile's, and the
  two attribution terms built into the tool); a merge or a cherry-pick
  in progress; a path that is absolute or climbs out of the checkout, a
  directory (a path ending in `/` or `/.` among them), a path git does
  not track and that shows no change (ignored, or not there), an
  unmerged one, one whose removal is staged while something is at its
  path (after `git rm --cached`), and one half of a rename git's status
  shows (after `git mv`, or a `mv` then `git add -N`) whose other half
  is not named. The rename refusal has one exception, for a named half
  that is the new path with a file or a link on disk there. It passes
  when the new path itself lies in the old path or is one of the old
  path's directories (a file moved into a directory at its old path, or
  a directory's one file moved to the directory's name). It passes too
  when another named path, a new file on disk, lies in the old path. When
  nothing is refused, a named path whose file on disk is the same as in
  `HEAD` is listed as unchanged: nothing of it is committed, and
  whatever of it is staged stays staged, listed under a `WARN` line;
  with every one unchanged nothing is written. It stages the untracked
  named paths, commits the named paths alone (the repository's hooks
  run) and reads the commit back: the paths it changes, its message
  checked for the terms again, and every staged path the commit left out
  (a named unchanged one among them), listed under a `WARN` line. A
  read-back that differs exits 5, the commit kept as made: a changed
  named path the commit lacks, a path it holds that was not named
  (beyond those removals), a committed path staged again after the
  commit (a hook that changed the file and staged it), or a term in the
  committed message (the line number given with a term is a line of the
  committed message). Read the commit (`git show --stat HEAD`), and
  check that `HEAD`'s sha begins with the sha the `FAIL` line prints,
  where one prints it; when it does not, `HEAD` is another commit, which
  this does not touch. To redo the commit while it is unpushed, undo it
  with `git reset --soft HEAD~1`, which leaves every path it held staged
  and the rest of the index as it was, mend what made the difference
  (the repository's hooks run again on the next commit, so a hook that
  added a path or a term is mended first), then run `commit` again with
  the paths meant; a first commit has no `HEAD~1` and is redone by hand.
  Never a bare `git commit --amend`, which commits everything staged.
  Take a term in the committed message out this way before any push,
  since the pre-push `scan` reads the messages of the commits about to
  leave.
  When git declines the stage or the commit (a hook failed, or git
  refused) it prints git's output and exits 1; the paths it staged stay
  staged. It needs no profile and no `origin` remote; `--profile NAME`
  must name a profile file, and changes nothing else about the run: the
  terms are every profile's either way.
- `mutate`: proves a test can fail: `mutate FILE` takes a TOML mutants
  file, one or more `[[mutant]]` tables with these keys:
  - `name`, the mutant's name, one safe file-name part;
  - `file`, the file, as git spells it from the checkout root;
  - `from`, the text to replace, in the file exactly once;
  - `to`, its replacement;
  - `arguments`, optional, a test filter appended to the suite command
    for that mutant;
  - `repeats`, optional, how many times its suite run is made.

  It checks every mutant against the checkout's files as they are on
  disk and refuses the run whole, exit 3, every refusal printed, when a
  pre-check fails (a text to replace absent from its file or in it more
  than once among them) or a process runs under the worktree (another
  run, or a suite a stopped run left); otherwise it runs the suite in
  a detached worktree of the checkout under the state dir, never in the
  checkout: the worktree is reset to `HEAD`, the checkout's changed
  files are copied over it, and the paths the checkout deleted or
  renamed away are removed from it; a path of another kind (a link, a
  directory or a submodule's path), a path gone since the status read,
  and a path the checkout deleted or renamed away that has a directory
  at it in the worktree are left as the reset to `HEAD` left them in
  the worktree and listed as skipped,
  each with why;
  the suite runs once with no mutant applied (its exit must be 0, else
  exit 1), and each mutant's run gets a limit of three times that run's
  wall time, at least 3 s, at which its process group is ended; the
  worktree's file is restored and read back after each run, in bytes
  and in kind, plain or executable (exit 5 when the read-back differs or
  fails, or when a file the run removes is still there). The report has
  one line per mutant: caught (the names
  of the tests that caught it print indented under its line), timed out
  (counted as caught), survived, flaky (caught in some runs of several)
  or untested (a nonzero exit with no line the profile's `failed-test`
  pattern matches, so no test is known to have run; a build failure is
  one cause), the processes a run left under the worktree, the skipped
  paths and, when any mutant survived or was flaky,
  `mutate/survivors.toml` under the gate log dir, those mutants as a
  mutants file to rerun. Exits 1 when any mutant survived, was flaky or
  was untested. It needs both tables, `[mutate]` and `[gate]`; a profile
  missing one or both stops (exit 2), naming the missing table and its
  keys. `[mutate]` holds `suite`, the argv that builds and runs the
  suite, and `failed-test`, a regex over one line of its output naming a
  failed test, its first group the name; the logs go under the gate log
  dir (`[gate] log-dir` plus
  `agent-session-tools/<profile>/<checkout-key>/`, the checkout key the
  checkout root's path with every `/` as `-`; the path `doctor`'s `gate
  log dir writable` line prints).
  Run it through `gate launch NAME -- agent-session-tools mutate FILE`
  and `gate wait NAME`: the suite runs once with no mutant applied,
  then, per mutant, as many times as its `repeats` says (once by
  default), and the worktree's first build is cold.
  The worktree is
  `<state dir>/mutate/worktree`, kept between runs for its build tree;
  `git worktree remove --force` on that path removes it.

Every command prints a typed report, gives each exit code one meaning,
and never prints the GitHub token. Agents are the readers:
the rules for changing the tool, the layout and the checks are in
[AGENTS.md](AGENTS.md); the rules for using gate and ps are in
[docs/use/gate-and-ps.md](docs/use/gate-and-ps.md); each module's header
says what it holds (the map, in
[docs/agents/architecture.md](docs/agents/architecture.md)).

## Install

With Nix (flakes enabled):

```sh
nix profile install github:prikhi/agent-session-tools
```

Then run `agent-session-tools doctor` in a checkout: it runs anywhere,
and inside a checkout it checks that checkout's profile. It names what
is missing. Every command but `doctor` runs inside a checkout. Every
command but `doctor`, `scan`, `ps` and `commit` also needs a profile:
the one whose origin matches the checkout's, or the one `--profile
NAME` names. `commit` needs no `origin` remote either.

To work on it, clone `git@github.com:prikhi/agent-session-tools.git`, enter
`nix develop`, and run `nix flake check` for every check.

## License

GPL-3.0-or-later; see [LICENSE](LICENSE).
