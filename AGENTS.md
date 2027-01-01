# agent-session-tools

A Haskell command-line tool: one command for each question a coding agent
keeps asking about a GitHub repository, its git checkout, or its own session.
The theorem is the one sentence every ticket is tested against; its three
tests carry the names the close checklist uses (recurrence, generic, law):
a procedure an agent session repeats around a GitHub repository, its git
checkout, or its own session (recurrence) becomes one command of this
tool, generic over any GitHub repository (generic: every project fact it
needs is profile data on the machine, never code), enforcing the rule that
the hand-typed version kept breaking (law), and printing a result the
agent can act on in one step. Every command returns a typed report, means
one thing per exit code, and keeps the token out of every output. This
file is for agents: the rules every change obeys, the layout and the
checks; the review table, the session process and the close checklist are
`docs/agents/process.md`, read at pickup and at close, and the pickup rule
itself is the tracker's project description, for the tickets; a session
whose work is an issue takes its issue as `docs/agents/process.md` says
(The two queues); a change with neither ticket nor issue takes the owner's
word (a kickoff instruction or a later turn of the owner's: the Words
list, A run) as its pickup rule. `README.md` is for people and holds no
rules.

Words these docs use, each defined once:

- A session: one agent's time in a checkout, from its first message to
  its last. A run: a session's work on one ticket, on one issue, on one
  bundled pull request (several tickets' work in one pull request), or on
  a change with neither ticket nor issue (for example a process change).
  A change with neither takes the owner's word as its pickup rule, in the
  place of the tracker's project description: a kickoff instruction (the
  owner's text that starts the session) or a later turn of the owner's.
  That word also takes the place of the declaration of what the change
  adds, which a ticket's block is for a ticket (A ticket's block, below).
  A run goes from pickup to one of its ends: Done (a tracker state,
  listed in the Process law below; for an issue or a change with
  neither, the merge); a handoff; or a hold's stop (a stop under an owner's hold on the push or
  the merge, or a doubt's stop short of the merge for a doubt the session
  cannot test, where the work stays claimed: the stops table and the
  owner's line of `docs/agents/process.md`). A hold's stop ends the run,
  unless the owner's later turn to that session lifts the hold or settles
  the doubt: the same run then goes on to its close. Which tier of the
  review table each kind of run fills is the Review table section of
  `docs/agents/process.md`. "Run" said of a command (a command's run, its
  requests per run, the pushes of a `pr update` run) keeps its plain
  sense, one invocation of the command, as "scratch" keeps its plain
  sense below. The harness: the agent runtime that runs the session's
  commands, with a 600 s timeout on one foreground command (the harness's
  Bash tool documents its `timeout` parameter as at most 600000 ms for a
  foreground command).
- Wire: the JSON that GitHub or the harness writes, and the decoders that
  read it. A shape: a value's structure, its fields and their types; a wire
  shape is the JSON's.
- A gate: a build or test command a session starts and waits on; detached:
  started as a child in its own process session, so it outlives the
  harness's 600 s foreground command. The gate log dir: the directory a
  checkout's gate logs live in, the profile's `[gate] log-dir` plus
  `agent-session-tools/<profile>/<checkout-key>/`, built by `logDirectory`.
- The supervisor: the detached `gate run` process that `gate launch` starts;
  it runs the gate's command, writes the record and ends the log with the
  `EXIT=<code>` line. The record: a gate's launch record, the state file
  `gates/<name>.json`, which the supervisor writes and every gate command
  reads.
- A gate's liveness: whether it is running, passed, failed or vanished, as
  `gate wait` and `gate status` read it (the type `Liveness`). Vanished: its
  supervisor gone with no `EXIT=` line in the log and no exit in the record.
- A process's standing: whether it is live or gone, read from its line of
  the process table, `/proc/<pid>/stat` (the type `ProcessStanding`); the
  supervisor's standing feeds the gate's liveness.
- A profile: the one file holding a project's facts, under
  `$XDG_CONFIG_HOME/agent-session-tools/profiles/<name>.toml` (`~/.config`
  when `$XDG_CONFIG_HOME` is unset or not an absolute path), picked by the
  checkout's origin URL or by `--profile NAME`; `profiles/example.toml`
  shows every key.
- The token: the GitHub token gh holds, read by running gh, used in one
  header, never printed.
- The owner: the person whose account holds this repository. A ruling: the
  answer that closes a question.
- The client: the owner's tool this code was extracted from (the entry
  "What the first build lifted from the client this code was extracted
  from, and what it wrote fresh" in `docs/agents/decisions.md`), never the
  HTTP `Client` (`AgentSessionTools.GitHub.Client`).
- The tracker: where the tickets live; the project's sessions' harness
  connects to it, and the tree never names it (the Output group). The
  design document: the
  project's design, kept with the tracker's project; each ticket names its
  section; its history page: a page beside it holding each shipped command's
  section as it stood when the command shipped, with the shared sections
  (the theorem, the laws, the process, the module map, the profile) staying
  in the live design.
- The two queues: the tracker's tickets and this repository's issues. The
  project's sessions, whose harness reaches the tracker, work from the
  tickets; the owner's own sessions, run outside the project with no
  tracker, work from the issues. A session works from one queue, or from
  the owner's word (the Words list, A run) for a change with neither
  ticket nor issue; and the owner's word may give any session a second
  run, which takes the work it names, else the next work of the
  session's own queue (the row `one run per session` of
  `docs/agents/process.md`); the
  claim rule (`docs/agents/process.md`, The two queues) keeps the two
  queues off one piece of work.
- A ticket's block: the code block in the ticket that declares what the
  ticket adds. A sweep ticket's lines stand as its block (a ticket titled
  `Sweep: <kind>`, which the filing rule of the close checklist in
  `docs/agents/process.md` fills, one fix per line), and so do a `Sweep:`
  issue's (the readings table under The two queues of that page); a
  change with neither ticket nor issue has no block: the owner's word
  takes the place of the declaration of what the change adds (A run,
  above).
- The transcript: the log the harness keeps of a session, outside the tree.
  The run notes: the session's own record of a run, kept outside the tree
  (its log with time stamps, the briefs, the readers' reports, the gate
  logs, the friction list), in a directory `<run>-run-notes` under a
  notes root (the profile's `[census] notes-root`, where the profile has
  one; else a directory of the session's own). `<run>` is the ticket's id
  (for a bundled pull request, the lowest ticket id of the bundle), else
  the name of the work's branch (the branch table of
  `docs/agents/process.md`), each `/` in it read as `-`; a second session on
  one machine that finds `<run>-run-notes` already there, left by an
  earlier session, takes the next free number, `<run>-run-notes-2`, then
  `-3`; a session that takes a handoff is such a session, since the
  stopped session's notes are the stopped session's own: on the same
  machine it reads that directory, and it writes its own under the next
  free number. The
  session names them by that directory's name, never a path: for a
  ticket, on the ticket alone, in its first comment (for a bundled pull
  request, on the ticket whose id names them), its close comment (the
  close checklist's posts item), its handoff comment (the per-queue table
  under The two queues) and the comment the stops table names for a
  hold's stop, a doubt's stop among them (each in
  `docs/agents/process.md`), since the name holds the ticket's id, which
  no commit carries; for an issue or a change with neither, in the pull
  request body and in the message of each commit that carries the last
  commit message's items (the items the message of a run's last commit
  holds, listed in the handoff under The two queues of
  `docs/agents/process.md`, the run notes' name among them): the
  handoff's commit, a stop's commit, and the per-lane commit a session
  makes after a lane where no remaining-context figure prints (the
  figure the harness or a hook prints: the context floor row of that
  page); a session that takes a handoff names its
  own `-2` directory the same way, beside the earlier name.
- The friction list: the run's lines on where a page failed it (left the
  session unsure, wrong or improvising), `friction.md` under the run
  notes, written as it happens; the close checklist's time table item in
  `docs/agents/process.md` says what a line holds and where the list is
  posted.
- A scratch file: a session's own draft (a commit message, a patch, a
  review's diff) that a branch must not add, and the only kind of file
  `pr finish` copies aside before it removes a merged pull request's
  linked worktree (untracked, or ignored and named by a pattern); any
  other untracked file there refuses the finish. A scratch pattern: a shell
  glob over a file's own name (its base name, the last path component), in
  the profile's `[scratch]` table, that names such files. "Scratch file"
  and "scratch pattern" are the profile's terms; "scratch" before any
  other noun (a scratch repository, a scratch config) keeps its plain
  sense, a throwaway, whoever's it is.
- A transcript record: one line of the transcript's jsonl, a JSON object
  with a `type` (never the gate's record above). The user: the person
  typing to the session, whose records the harness marks `human`. A turn:
  one message of the user's to the session, as `transcript turns` prints
  it. A channel: one of the three record kinds the harness writes a
  user's message in: a user record, a queued-command attachment, an
  enqueue. A subagent: an agent the session delegated to, whose
  transcript lies under the session's `subagents/` dir.
- The durable homes: this repository, a commit message and the pull
  request body, for every queue, and the tracker for a ticket, where a
  ruling lands and a run resumes from; an issue itself carries its body,
  the assignment, the fixed comments and the labels alone (the fixed
  texts table of `docs/agents/process.md`, The two queues); the run
  notes, named as the Words list says above, hold the rest, on the
  machine that wrote them. This item is the one home of a commit
  message's rules, which are three pointers: the subject bullet of the
  Git and gates group below; the nothing-internal bullet of the Output
  group; and, for the terms a message may not carry, the `commit` bullet
  under Writes of `docs/agents/cli.md`, which says what `commit`
  refuses, the terms' own text living in `AgentSessionTools.Private` as
  the Output law says.
- A receipt: the evidence for a claim, a file and line or a command and its
  output.
- A miss: a defect that reached reality (a red check, a revert, a reopened
  ticket). A loop: the check, measure or review row that would have caught
  the miss's class (every miss of the same kind, not this one alone).
- A golden: a stored expected value a test compares a fresh value against.
- A refusal: a command declining before any write, returned, exit 3, the
  caller's to fix. A rejection: GitHub's own refusal of a write it was
  sent (`Rejected`, a 409 or a 422). It exits 3, as a refusal does, since
  nothing was written. A rejection of a later write of a run that wrote
  already exits 5 (`pr finish`'s later issue: the exit table's rows 3 and 5); what else exits 3 is the row for exit 3 of the exit table
  of `docs/agents/cli.md` (Exit codes). A failure: a read or a write the
  tool could not make, returned in `Either` and rendered once by the wiring. The stop line: the
  stderr line a command prints when it refuses or errors, in the one form
  every command uses, one line per refusal when a command refuses on
  several pre-checks, and one per path when an error names several paths
  (`scan`), with the next command on its own line after the last when
  there is one.
- A state file: a versioned JSON file under the state dir
  (`$XDG_STATE_HOME/agent-session-tools/<profile>/<checkout-key>/`, the
  path in `docs/agents/cli.md`), one per command subject.
- A milestone: a group of tickets with a progress figure in the tracker;
  the ticket close that brings that figure to 100% is the milestone's
  close and runs the theorem read (the item Tickets against the theorem
  of the close checklist in `docs/agents/process.md`).
- The audit: the read a project session runs at the close of the Debt
  cadence's run (the Debt cadence paragraph of the close checklist in
  `docs/agents/process.md`), written as an entry in
  `docs/agents/decisions.md`. It reads three sources. The counts (the
  numbers bullet of the audit item, the tracker's counts among them)
  are read at the audit and held against the previous audit's entry;
  the filed and the closed counts among them span the window since
  the last audit. The receipts (the pull request bodies and the close
  comments) cover that window. The third is the tracker beyond its
  counts (that item's tracker bullet: the tracker's project, which the
  sessions own), read at that run's close: as it stands, for the
  triage of its Planned tickets and the read of its pickup rule, and
  through its history, for that bullet's two reads of the past
  (whether each pickup drew the ticket the order gave, and how long
  the oldest Ready ticket of each milestone the pickup draws from has
  waited). The audit reads the tracker so at that close and at no
  other, since it holds its reads against the previous audit's entry,
  over a window that starts there, which a close between audits does
  not have. So a count a loop should bring down that does not fall
  across audits, or a state the tracker read finds, shows a loop that
  does not catch its class; the audit item names the counts a loop
  should bring down, and the audit reads every other number as that
  item's bullet for it says. Its window and what
  it holds are the audit item of the close checklist in
  `docs/agents/process.md`, and a session that reads the readings table
  there (a session whose work is an issue, or a change with neither
  ticket nor issue) runs none.
- The census: the count of what sessions typed by hand instead of running a
  command; the command group `census` counts it. The procedure table: the
  generic rows built into the tool, the profile's `[census.procedures]`
  rows and one row for the profile's notes root (`[census] notes-root`,
  the directory holding every run's notes). A procedure: one row of that
  table, a command sessions type by hand again and again, named as the
  table spells it. `census commands` matches every Bash command of the
  sessions' transcripts against the table and prints one report row per
  procedure, ranked by how many distinct sessions typed it, each row
  naming the tool command that covers it when one does. `census scripts`
  reads, under the notes root, the script files (by the name's ending
  or by the execute bit), whether or not a procedure row matches
  them, and the fenced shell blocks of Markdown files, only those whose body a
  procedure row matches. It prints one report row each with its class:
  `Project` when a profile row or the notes-root row matches it, else
  `GenericGitHub` when a GitHub row does, else `GenericShell` when a
  shell row does, else `OneOff`, which only a script file can be, since
  a block no row matches is not listed (this `class` is a census word,
  not the class of a miss above).
- The rollup: GitHub's word for the set of checks on a commit (the
  `statusCheckRollup`), one entry per check run or status context.
- A bucket: the tool's reading of one check, gh's word for it: `Pass`,
  `Fail`, `Cancel`, `Pending` or `Skipping`, every vendor status and
  conclusion landing in exactly one (the type `Bucket`); a `Fail` or a
  `Cancel` on a required check is a red check.
- A window: the span of time a read covers; the activity read's comments and
  timeline items since a moment.
- News: what `watch` reports of a pull request, one item per change, of the
  kinds the type `NewsEvent` lists, each printed once. A wake: a news item
  that ends a wait, under the rule `--wake` names (the type `WakeRule`).
  Held: the news a wait found that did not wake it, kept unprinted and
  printed with the report that ends the wait, on the wake, on the bound,
  or when a poll whose every read answered finds no watched pull request
  open; a wait that ends with a failed read prints none, and a later call
  reads the pull requests again from the state saved before.
- A mark: the watch state's record that an item was reported (a
  conversation comment's url with the `updatedAt` it was reported with; a
  review's or a line comment's url; the head the last `behind` item was
  reported at), written when the item is reported and
  never otherwise, so each item prints once. A baseline: what the watch
  state last saw of a pull request (its state, the threads' resolutions,
  the head, the required checks' facts, the known mergeable value),
  taken at every poll that read the pull request and written to the file
  at the end of a run that ended without a failed read, since a change
  against it is the news.
- The conversation: a pull request's review threads, submitted reviews and
  conversation comments, whole (the type `Conversation`). The conversation
  read: the activity query with the timeline and the checks left out and no
  window. A conversation comment: a comment on the pull request itself, not
  in a review thread (GitHub's Conversation tab).
- A fence: an hlint rule in `.hlint.yaml` naming which modules may import a
  module tree (`X.Internal.*` from `X`'s own modules only).
- The wiring: the `Console.*` modules, which call the parser, load the
  profile and the token, install the interpreters once, print and exit; no
  decisions.

## Read first, by kind of change

Everything below binds every change. Before a change of one of these kinds,
read its file too, where the rules and facts of that topic live.

| The change | Read first | Paths that mark the kind |
| --- | --- | --- |
| the layers; a module; an effect and its interpreters; a failure, error or refusal type (its shape's rules are the Errors group of the Laws below, with the Types group's line on a refusal's payload and the Bindings and docs group's line on a refusal sum's haddock; the rule for an error or a refusal type's exit function, its name, its place and its tie to the help's list, is the Exits bullet of `docs/agents/architecture.md`); a module's header | `docs/agents/architecture.md` | `src/`, `app/`, `.hlint.yaml`, `test/ModuleRulesTest.hs`, `docs/agents/architecture.md` |
| a command's flags, its output, its messages, its exit codes, how it waits, a write, or a state file | `docs/agents/cli.md` | `src/`, `app/`, `docs/use/`, `README.md`, `profiles/`, `.githooks/`, `.github/`, `docs/agents/cli.md` |
| a haddock, a name, a comment, a doc | `docs/agents/writing.md` | every path |
| a test case; a fake interpreter; a fixture or a golden | `docs/agents/testing.md` | `test/`, `.hlint.yaml`, `profiles/`, `README.md`, `docs/use/`, `package.yaml`, `flake.nix`, `docs/agents/testing.md` |
| starting or closing a run: the pickup and the handoff, the review round, the pull request body, the close | `docs/agents/process.md` | every change |
| a brief: the text a session hands an agent it delegates to, a builder lane (which edits the tree) or a reader (which reviews it) | `docs/agents/briefs.md` | this file, `docs/agents/briefs.md`, `docs/agents/process.md` |
| a practice, a limit, a row or a line of this file or of `docs/agents/` | `docs/agents/decisions.md`, then add your entry there | this file, `docs/agents/` |

A session reads first the pages of the kinds its change is (the first
column). It also reads first every page whose paths cell the paths it
will edit touch. Every run also reads `docs/agents/process.md` at pickup
and at close, and `docs/agents/briefs.md` before its first lane or review
round. The law pass is the review row of fresh readers over the law
documents (a page of the Read first column, and this file), each reading
its document or documents against the diff, the delta or the decision
text. How many readers each review round starts, and over which
documents, is the law pass row of the matrix: the table after the review
table in the Review table section of `docs/agents/process.md`, with one
row per review row and one column per context, then a last column
saying which readers each row starts. A context is the kind of review
round a row's trigger is read in: round one of a ticket run, round one
of a sweep run, a re-pass over a fix's delta, the design round of a
feature issue, and a pull request carrying a decisions entry alone. The
tiers paragraph of that section teaches the two runs (a change with
neither ticket nor issue being a ticket run), and its re-pass and
design round paragraphs teach the other two. The law pass derives its
documents from the third column of the Read first table (its paths
column): a document is read in the law
pass when the round's paths touch its paths cell, each round's paths
being named in its cell of the matrix's law pass row. So a
`src/` change has the cli page read whether or not it touches a command.
The list is derived from this table at the round's start, never kept by
hand. A gap found mid-round, a page whose law reaches the diff through a
path its paths cell does not name (the law pass row of the Review table
section), is a Read-first table change in the same pull request, the
documents derived again from the amended table, never a document added
by hand. The every-round set is in every round's list: this file (every
change binds to the laws), `docs/agents/writing.md` (a change adds
words), `docs/agents/process.md` (every change has a pull request body
and a close) and `docs/agents/decisions.md` (every change engages the
log; its reader reads the log by heading, as the law pass row of the
review table in `docs/agents/process.md` says). A path in no row but the
every-round rows (the writing row's every path, the process row's every
change) adds no document beyond the every-round set. Each topic page's own
path marks its row. A path outside `src/`, `app/` and `test/` marks a
page for what it holds: `.hlint.yaml` the fences (architecture) and the
hlint run the suite's checks take (testing), `profiles/` the example
profile, the suite's fixture (testing) and every key a command reads
(cli), and `.githooks/` the pre-push hook's `scan` (cli);
`test/ModuleRulesTest.hs`, inside `test/`, marks architecture too, since
it holds the module rules. `docs/use/` marks cli, since its pages show a
command's output, exits and workflow to the sessions that use it, and
testing, since the suite reads them (the files the suite reads:
`docs/agents/testing.md`, The suite, as it is); `README.md` marks cli,
since its command table says what each command answers and where to read
on, one row per top-level command of the program's help
(`programCommands`), and testing, since the suite reads it (the same
list). `AGENTS.md` and `docs/agents/process.md` mark the briefs
page, since its templates quote this file's laws and the process page's
rules. `.github/` marks cli, since CI runs `scan`. `package.yaml` and
`flake.nix` mark testing, since the testing page holds the suite's stanza
and the flake check's file set; the `.cabal` file and `flake.lock` mark
no page, since they are built from those two and the Checks section of
this file, read every round, governs them.

- A doc changes in the same commit as the code it describes; a module's
  header (its first line is its entry in the map, the grep in
  `docs/agents/architecture.md`) says what the module holds now.
- A new `docs/agents/` file adds its row above, with its paths cell, in the
  commit that adds it.

## Laws

Each law is one bullet. Each group ends with where the repository checks it;
"review" means the review table in `docs/agents/process.md`.

### Design

- Before building, argue for the simplest alternative (nothing, the existing
  thing, less machinery) with receipts, then refute it; a refutation that
  rests on an untested claim gets a small experiment first, or names the
  check that will catch the claim if it is wrong.
- Every claim carries a receipt: a file and line, or a command and its
  output.
- A fact about a vendor (GitHub, a library) carries its documentation page.
- No claim about what a tool or language can or cannot do from memory: a
  small experiment first.
- One observed instance of a convention is evidence, not a ruling: find out
  why it exists before copying it.
- An exemplar (an existing piece of code taken as the model) is compared
  item by item, each item followed or diverged from with its reason, never
  copied.
- A spike (a small experiment that proves a mechanism works) is thrown
  away; the shipped code never descends from it.
- A "revisit when X" deferral gets a trigger in code on X's own path: a
  check that fails once X is true, so the deferral is revisited, or a TODO
  the close checklist's Debt item reads.
- An abstraction is introduced at the second real instance, not the first.
- A shared component takes a record of what it needs, never the whole
  profile.
- For every parse or decode in the ticket's block, the block names the
  library that owns it, with that library's edge cases read, before a
  hand-written one is allowed (`Data.Text.Read.decimal` at a fixed-width
  type wraps on overflow, 2^64 reading as 0; the tree's
  `AgentSessionTools.Text.readDecimal`, a hand parse to `Integer` with a
  bound check, is the first instance: the library was read for that edge
  and refused); "no library does this" is a claim and gets the dependency
  read as its receipt.

Checked by: the decided-scope row of the review table (the decision text
the change serves); review.

### Types

- Invalid states are unrepresentable: the type of a value admits only the
  values that are right.
- State is a named sum; absent data is a `Maybe`.
- A constructor with more than one field carries a named record.
- A field that every constructor carries in the same role is lifted out of
  the sum into the containing record.
- A newtype is a record with a named accessor.
- A tuple past three fields, or with a repeated type, becomes a record.
- One source: nothing is stored that another value already determines.
- A vendor enum carries the vendor's values, decoded from the vendor's
  string, with no catch-all constructor; an unknown value is a decoding
  failure that names it.
- Never default to `Text`: a value with rules is parsed once into its own
  type; a library type that already models the value (a URL, a time) is
  wrapped, never re-implemented.
- A refusal's payload is typed facts; `Text` appears only as echoed input.
- A precondition every caller would have to check is owned by the callee.
- A signature names its constraints, never a concrete monad.

Checked by: the types themselves; review.

### Errors

- A failure is returned in `Either`, never thrown: an effect's operation
  answers `Either <Failure> a`, a command answers `Either <Command>Error
  Report`, and the wiring renders the failure once, as the stop line and the
  exit.
- One failure sum per effect, named `<Effect>Failure`, its constructors
  naming the operation and why (`GitFailure`, `GitPushFailure`,
  `GitWorktreeFailure`, `FileFailure`, `ProcessFailure`; `ApiFailure` for the GitHub effects);
  a problem below
  the effect (the transport, the paging, the file system) is its own sum,
  named `<Thing>Problem`, wrapped by the failure.
- One error sum per command, named `<Command>Error`, wrapping the failures
  of the reads the command makes, and any fault only the command can see,
  known after those reads or, where the fact it is checked against lives
  in the command alone, before them. A fault known after the reads:
  `ScanError` wraps the git and file failures of its reads, and adds one
  profile fault only the scan can see, an allow entry naming a path that
  is not a tracked file the scan reads. A fault known before them: the
  census's `TableProblem`, a profile row named like a generic row, the
  generic rows' names being known nowhere else (the entry "What review
  round two found in the census commands"). A read the wiring makes
  before the command has its own (`ProfileError`, `TokenError`,
  `CommandLineError`).
- One refusal sum per command's pre-check, named `<Op>Refusal`, returned
  in `Either`; validation accumulates refusals as a `NonEmpty`.
- A failure, error or refusal sum is named for what it holds, and a
  function's haddock names the sum it returns.
- No library exception, and none of its wording, crosses the boundary where
  it was caught.
- A write whose content equals what is there already is not a write: it is
  skipped and reported as unchanged, not posted, not read back; a write the
  subject's state forbids (`pr ready` on a pull request already ready) is a
  pre-check refusal, not an unchanged write.
- A state file's version bumps on a change of meaning.
- Every typed failure reaches stderr once: through `Log`, or as the stop
  line.

Checked by: the types; review.

### Bindings and docs

The rules in full, with examples, are in `docs/agents/writing.md`.

- Explicit export and import lists; every export documented; a module is
  read from the top, the entry point first.
- A helper that knows a type's constructors lives beside the type.
- Control flow never spells prose: a decision is a closed sum, rendered once
  at the boundary. `Exit` is the closed exit sum; each report, refusal and
  error type carries an exit function into it, named `<report>Exit` beside
  the report (`doctorExit`); `exitCode` turns it into the process code in
  one place.
- A classification over several conditions is written as ordered
  alternatives, the first match winning.
- A new name is spelled out, except the short names listed under Short names
  below.
- The reader test: a "what is X?" in review is the signal to rename X.
- A haddock on every declaration, every constructor and every field; one
  clause per sentence; intrinsic facts (what the value is, not how it is
  used); nothing git already records (history, ticket id, date, author); a
  refusal sum's haddock opens with "Why"; "constructor", never "arm".
- A function that transforms a shape carries a worked example.
- This file and the topic files of `docs/agents/` other than `decisions.md`
  carry no date: when a thing happened or was decided belongs in a
  decisions entry, since a dated law page is a second record of what the
  entry already dates; a date inside an example value is an example, not
  a record.
- Line length, for code: 80 ideal, 100 consider, 120 forced; a line past
  120 fails `ModuleRulesTest`.

Checked by: GHC's warnings as errors in the flake build; the haddock
coverage check; the fourmolu config; review.

### Modules

The layers, the fences and the map (a grep over the headers' first lines;
a header's first line is its map entry) are in `docs/agents/architecture.md`.

- Three layers: wiring, commands over effects, pure decisions; a decision
  never lives inside IO.
- `Main` is a dispatch table that hands each command to its command
  wiring module (the command wiring modules: every
  `Console.AgentSessionTools.Command.*` module, one per command group or
  lone command, `scan` sharing `doctor`'s); `Main` and each command
  wiring module stay under the wiring limit (a named constant in
  `ModuleRulesTest`).
- An `X.Internal.*` module is imported only by `X`'s own modules, and by a
  test only when the test's module name sits under `X`; it has its fence
  (the hlint rule naming who may import it) in `.hlint.yaml`.
- Every `src` module opens with a header haddock whose first line is its
  map entry; the header changes in the same commit as the module.
- Size and fan-in limits are named constants in `ModuleRulesTest`, each with
  its reason; the size limit binds `src` modules only, and the test tree
  carries none.
- Derive before hand-keeping: `--help` is built from the command's spec; the
  exit codes it lists are one list per command in the command's spec
  module, or in its group's counts module, which the spec module
  re-exports, tied to the report's exit function by tests (the help to the
  list, and the reports' exits to it); a state file a help names is tied
  by a test to the function that builds its path; a request count (API
  requests per run) is a constant with a test against the call count in
  the fakes' logs (a call through `GitHub.Client`, or a program run that
  itself asks GitHub).

Checked by: `ModuleRulesTest`; the hlint fences; the command groups' tests
for the ties.

### Tests

The rules in full, and the suite's shape, are in `docs/agents/testing.md`.

- A bug fix ships its regression test, seen red on the pre-fix code; the
  pull request shows the red.
- A test double is an interpreter installed at setup, never a branch in
  production code.
- Code under test never reads the clock.
- A golden pins a wire shape or a state file, never rendered text; a missing
  golden fails the test and is never written silently.
- A closed sum is tested by enumeration through its consumer (every
  constructor through the function that consumes it, each with its expected
  value).
- A flaky test is disabled at once, with its evidence.
- A path no test can reach gets a written coverage gap (a note in the test
  file naming the path and why).
- Every assertion names its claim.
- Security-critical code (the token) imitates a trusted implementation,
  named in its test file (the token code follows gh's).

Checked by: the suite; review.

### Git and gates

- Pushed history is never rewritten: no amend, rebase or reset of anything
  pushed; a flawed pushed commit gets a follow-up commit. An unpushed
  commit is left free: the amend of an unpushed merge commit (step 5 of
  the conflict steps, the numbered list at the end of the merge-from-base
  bullet below), and the rewording of the commits `pr update`'s check
  names, which the command makes no push for (the attribution bullet of
  the Output group). The "never a bare `git commit --amend`" of
  `commit`'s help and of the `commit` bullet of `docs/agents/cli.md`
  speaks of a commit `commit` made (the recovery after
  `commit`'s exit 5), so this law and that line do not conflict.
- A commit names its files (an explicit pathspec), never the whole index; a
  rename commit names both paths. Three exceptions take no pathspec.
  The first is the commit that ends a merge, since git refuses a partial
  commit during a merge (one reader's spike: `git commit -m Merge -- a.txt`
  during a merge printed `fatal: cannot do a partial commit during a
  merge.`), so `git status --short` is read before it and only the merge's
  own files are staged. The second is the handoff's empty commit (below),
  which holds no file to name. The third is the amend of an unpushed
  merge commit at step 5 of the conflict steps below: the index holds the
  mended files alone first, so the form with no pathspec carries nothing
  foreign. A session's commit of its own work (a lane's
  diff it commits, the handoff's commit of what landed) goes through
  the tool's own `commit` where the installed tool has it (`agent-session-tools
  commit --help` exits 0 there), `agent-session-tools commit
  --message-file <file> -- <paths>`, which stages a new named path
  itself, commits by pathspec and refuses what a commit by path
  cannot do (what it stages, refuses and reads back: the `commit`
  bullet under Writes of `docs/agents/cli.md`, its one home); where
  the installed tool lacks it, by hand, `git add -- <each new file>`
  first, then `git commit -F <file> -- <paths>`; a handoff makes one
  commit: of what landed, through `commit` as above, or, when the
  session changed no file of its own, an empty commit, which stays
  git's: `git commit --allow-empty --only -m <the message>` (the
  handoff under The two queues of `docs/agents/process.md` gives both
  forms).
- A commit subject is Title Case with no ticket id.
- Destructive git is never chained: commit, verify, merge, verify, then
  remove the branch or worktree, each a separate call; a merged pull
  request's worktree and branch go through `pr finish N` where the
  installed tool has it (`agent-session-tools pr finish --help` exits 0
  there), its two checks (the commit GitHub put on the base is on
  `origin/<base>`; the local branch holds no commit the pull request's
  head lacks) being the verify this bullet asks for.
- `git push` is never chained into another command; one retry at most.
- A gate's output is written whole to a file with its raw exit, under
  `set -o pipefail`; never cut with `head` while it runs.
- The gate matches what the diff can break: a doc change runs the doc lint,
  and a page the suite reads runs the suite too; a module change the build
  and the suite; a build-file change the check that alone can catch it.
- A regeneration is verified by a diff of the artifact; one such check is
  hpack freshness (Checks, below).
- Files of the tree are edited with the harness's edit tools, never sed
  or a script; a file under the run notes (a brief) may be generated, as
  the opening of `docs/agents/briefs.md` says.
- A formatter invalidates a read: re-read a file it touched before the next
  edit.
- A diff stat is read after a structural edit; an unexpected deletion is
  investigated.
- A merge from the base runs through `pr update` for an open pull
  request the command acts on: which states it acts on, skips or
  refuses is the `pr update` bullet under Writes of
  `docs/agents/cli.md`, the one home of that list, which this item
  points at. The command acts on a branch a worktree of the
  repository holds (`git worktree list` lists them, the main checkout
  among them) with no tracked change there: the session's own tracked
  changes are committed first, a lane's diff the session holds among
  them, its new files included (`commit` stages them), so the lane's
  commit comes before the update; a `git status --short` row the
  session did not make is another hand's, and the session makes the
  dirty-tree stop (the stops table of `docs/agents/process.md`), as
  the `pickup and claim` row of the session process in that page makes
  it for a status row found at pickup, never a commit or a stash of that
  row. The invocation is `agent-session-tools pr update N`: the first
  call shows what the base gained, and a later call merges
  `origin/<head>` (the pull request's branch as the remote holds it),
  then the base, and pushes after a clean merge (when a call shows
  and when it merges: that bullet); the command's own line says which
  it did. A refusal the command prints names a state the session
  clears, then the command is called again (what each state means:
  that bullet; a refusal prints no next line, so the clearing is the
  session's own): a tracked change of the session's own is committed,
  as above; a branch no worktree holds is checked out as the hand
  path's steps 1 and 2 below do it, the fetch of `origin/<head>`
  first, since the command refuses before its own fetch; a merge in
  progress that is this session's own conflict stop is finished by
  the conflict steps below; a merge or a cherry-pick in progress that
  the session did not start is another hand's, the dirty-tree stop's,
  as a `git status --short` row the session did not make is. A pull
  request skipped as `UNKNOWN` waits for a later call, as that bullet
  says; a branch the
  command reports up to date needs no merge. A merge the command does
  not make is made by hand, by the numbered steps below, the hand
  path: for a branch with no open pull request, or for a pull request
  the command skips by a state other than `UNKNOWN`. The hand path's
  step 4 says whether the base has moved past the branch; when it has
  not, the path ends at step 4, unless step 3 made a merge commit. The
  steps run in the order below, named here as the hand path's step N:
  its steps 1 and 2 in the checkout (the fetch is the repository's, and
  step 2 makes or finds the worktree), and its steps 3 to 9 in the
  worktree that then holds the branch (`git -C <worktree>` where the
  shell is elsewhere). Before step 1 the session commits its own tracked
  changes, a lane's diff among them, in the worktree that holds them, as
  under the command. `<base>` is the
  pull request's base (`gh pr view N --json baseRefName`), else the
  profile's `default-base`, else, where the profile names none, the
  remote's default branch, read as the `scan` paragraph of
  `docs/agents/cli.md` names the read (`git ls-remote --symref origin
  HEAD` names it), since a single-branch clone has no `origin/HEAD`.
  The steps:
  1. the fetch by explicit refspec, `git fetch origin
     '+refs/heads/<base>:refs/remotes/origin/<base>'`, so a
     single-branch clone's `origin/<base>` moves too (the form the
     `pr update` bullet and the printed fetch of `docs/agents/cli.md`
     use), and for a pull request's branch `origin/<head>` fetched
     the same way, so step 2 has the ref to start the local branch
     from;
  2. the checkout, where no worktree holds the branch yet: where a
     local branch `<head>` exists (`git branch --list <head>` prints
     it), `git checkout <head>`, or `git worktree add <path> <head>`
     for a worktree of its own; where none exists, the local branch
     is started at the fetched ref, `git checkout -b <head>
     origin/<head>`, or `git worktree add <path> -b <head>
     origin/<head>` for a worktree of its own (git-checkout(1),
     git-worktree(1)), since git guesses a local branch from a remote
     one only through the clone's fetch refspec, which in a
     single-branch clone names the base alone (readers' spikes and
     this lane's, git 2.49.0: after the fetch, `git checkout <head>`
     printed `error: pathspec '<head>' did not match any file(s)
     known to git`, exit 1, and `git worktree add <path> <head>`
     printed `fatal: invalid reference: <head>`, exit 128, where the
     two `-b` forms exited 0);
  3. for a pull request's branch, `git merge origin/<head>` where it
     holds commits `HEAD` lacks (`git log HEAD..origin/<head>` prints
     them), as the command does; a merge that stops on a conflict
     takes the conflict steps below, as step 5's does;
  4. the first direction's read (below), `git log <merge
     base>..origin/<base>` (`git merge-base HEAD origin/<base>` gives
     the merge base): nothing printed means the base has not moved,
     so step 5 is skipped; the path then goes on at step 6 where step
     3 made a merge commit, which is gated and pushed as any merge
     is, and ends here, with nothing to push, where it did not;
  5. `git merge origin/<base>`; a merge that stops on a conflict
     takes the conflict steps 1 to 5 below, which commit the merge,
     count the markers and mend them. Once every count reads zero or
     is the known false hit, read in place, the hand path resumes at
     the step after
     the one that stopped (step 4 after a conflict at step 3, step 6
     after one at step 5). The push then comes after steps 6 to 8, as
     the hand path's step 9, which is the conflict step 6;
  6. the second direction's read, `git diff origin/<base> HEAD`;
  7. the gate: the one the bullet "The gate matches what the diff can
     break" names, over the files the merge brought (`git diff
     --name-only HEAD^1 HEAD`);
  8. a change needed by the gate or by either direction's read (steps
     4 and 6), in a commit of its own, named in that commit's
     message: the merge commit itself is git's own, with git's merge
     message, and stages only the merge's own files (the pathspec
     bullet above); step 7's gate then runs again, over that commit's
     files, before the push, since a fix no gate read would reach the
     push unchecked;
  9. the push, `git push origin <head>`, never forced.

  Under `pr update` the two reads are the session's too, each run in
  the worktree that holds the branch: the first direction in the
  command's show, the second after its merge, in `git diff
  origin/<base> HEAD`; after a clean merge the command pushed, the
  gate runs after that push, over the files the merge brought, as for
  any change the tree took, since the command ran no gate (after a
  conflict stop the gate runs before the call that pushes: below); a
  change needed then goes in a commit of its own after that push,
  named in its message, gated again as the hand path's step 8 says,
  and is pushed by `git push origin <head>` from that worktree, since
  the command skips a pull request no longer behind its base. A merge
  by hand and a merge the command makes are each read both ways: what
  of theirs breaks ours, and what our branch added that their new
  code should now use. A clean merge needs no marker count under
  either path, since git writes a marker only where a merge stops on
  a conflict. A merge that stops on a conflict takes the conflict
  steps (the numbered list below, its steps named here as the
  conflict step N), the markers counted by grep, never eyeballed,
  every command run in the worktree that holds the branch. Under `pr
  update`, the session resolves each path and commits the merge with
  the two git commands that pull request's line of the report prints
  (`git -C <worktree> add -- <paths>`, then `git -C <worktree> commit
  --no-edit`), which is the conflict step 1; the count (the conflict
  steps 2 to 5) runs over that merge commit alone, the one that
  stopped (of `origin/<head>` or of the base), since a merge the
  command made clean before it, where it made one, is committed with
  no marker; then the gate runs over the resolved merge (the hand
  path's step 7, over that merge commit's files), and a change it
  needs goes in a commit of its own, gated again, as the hand path's
  step 8 says, all before the call that pushes, since a merge whose
  gate read red is not pushed red; then `pr update N` called again
  shows what is left to merge and the commits to push, and the call
  after it merges the rest and pushes, which is the conflict step 6.
  By hand, the conflict is resolved and committed the same way (`git
  add -- <paths>`, then `git commit --no-edit`), which is the conflict
  step 1, and the conflict steps 2 to 5 count the markers and mend
  them. Once every count reads zero or is the known false hit, read in
  place, the hand
  path resumes at the step after the one that stopped (its step 4
  after a conflict at step 3, its step 6 after one at step 5). The
  push then comes after steps 6 to 8, as the hand path's step 9, which
  is the conflict step 6.
  The conflict steps, in this order:
  1. the merge is committed (the commit that ends a merge, the first
     exception of the pathspec bullet above, which takes no pathspec);
  2. each file the merge commit touched and still holds is listed:
     `git diff --name-only --diff-filter=d HEAD^1 HEAD` lists them
     once the merge commit exists, the files it deleted left out,
     since grep on a missing file exits 2 with no count;
  3. each listed file is counted,
     `grep -c -E '^(<<<<<<< |=======$|>>>>>>> )' <file>`, the count
     read, never the exit (grep exits 1 at a count of zero); a
     Markdown underline of exactly seven `=` is a known false hit;
  4. a count above zero is read in place (the same pattern with
     `-n`);
  5. a marker found is mended by an amend of that unpushed merge:
     `git status --short` is read first, and a staged file that is
     not a mended one is taken out of the index by path (`git restore
     --staged -- <file>`), so only the mended files are staged, then
     `git add -- <the mended files>`, then `git commit --amend
     --no-edit` (the third exception of the pathspec bullet above, and
     an unpushed commit, which the first bullet of this law leaves
     free);
     then the list of step 2 is run again on the amended merge and
     every file it lists is counted again;
  6. the merge is pushed only after every count reads zero or is the
     known false hit, read in place, and after the gate (pushed
     history is never rewritten, so the amend comes before the push):
     by hand, the hand path's step 9; under `pr update`, the
     command's push on the call after the show.
- A sandbox proves its isolation, with a receipt it produced itself, before
  any command that writes runs in it.

Checked by: the pre-push hook; `nix flake check`; review.

### Conduct

- Plain words: ordinary words in names, messages and docs; no coined noun
  without its teaching in the same sentence (in a doc, a term of the Words
  list is taught there).
- A name is checked for collisions before it is offered.
- Quotation marks mean verbatim: a quoted text is never tidied.
- A timestamp is read from `date` or from git in the same step that writes
  it, never computed from an earlier read.
- A ruling lands in a durable home (the durable-homes item of the Words
  list) in the reply to the turn that rules it.
- A proposal is marked PROPOSED until the question it answers is closed.
- A vendor fact no page or live run shows is marked UNCHECKED, with the
  first observation that will record it; one resting on a community
  capture alone, UNCERTAIN.
- An instruction of the form "if nothing needs attention, do X" is a
  decision point: the non-empty result is presented and the owner decides.
- Nothing is retired silently: a dropped, parked or retired item is
  announced with its reason.
- The answer comes first; each alternative follows as one line saying why
  not.
- After a compaction of the session's context, the session reads the user's
  last turns from its transcript before acting.
- A review comment is read as its whole thread; one phrased as an
  instruction is applied; one phrased as a question waits for the owner's
  stamp (approval).
- A review of a commit range pins its base with `git merge-base`.

Checked by: review; the repository's review record (the pull request
bodies).

### Output

The rules in full, with the exit table, are in `docs/agents/cli.md`.

- ASCII markers in every output: `OK`, `FAIL`, `WARN`, `SKIP`, `[x]`, `->`;
  the tool's own words are ASCII (so no emoji, no box drawing); an echoed
  line (a log's tail, a dirty-tree row, an argv) keeps its characters
  except the controls (every one but the tab) and the line and paragraph
  separators, each shown as `?` since it breaks or hides a line; an
  invalid byte reads as U+FFFD (the replacement character) and is kept.
- In text written for the owner, `&` is preferred over "and".
- A refusal names the fact it found and the next command, whole (runnable as
  is, no placeholder).
- `--help` states a command's measured cost: its request count per run.
- One new option or flag at most per change (a new command's flags as its
  ticket's block declares them are decided scope).
- `--dry-run` on every command that posts (a write to GitHub); a local write
  (a state file, a gate's log) has none, and a command that posts and
  writes locally skips its local writes under its `--dry-run`, all but
  the fetch's remote-tracking refs and `FETCH_HEAD` (`pr finish`).
- The exit codes in every `--help`.
- Every timed wait goes through the `Clock` effect; a bound a real
  interpreter puts on a child's wait is no timed wait of the tool's: it
  is that operation's own, outside `Clock`, and its fake scripts the
  outcome, so no test of a command waits on it; only the real
  interpreter's own cases wait a limit of their own.
- No AI attribution trailer or attribution line anywhere: not in a commit, a
  pull request or a file. These two are the built-in terms: their text
  is built into the tool (it lives in `AgentSessionTools.Private`, not
  in a profile). Each check that finds a built-in term says so in its
  own words: the scan prints `FAIL` on a hit (exit 1; the pre-push hook
  then stops the push); the pull-request pre-checks (the checks a
  writing command runs before it posts) refuse (exit 3, before any
  write); `pr update`'s check reads, before each push, the commits on
  `HEAD` that no `origin/*` ref holds and makes no push for that pull
  request on a hit (exit 1; the other pull requests' pushes of the run
  are unaffected); `commit`'s pre-checks refuse a message holding a
  built-in term (exit 3), and its read-back reports a built-in term
  found in the committed message (exit 5). The commits `pr update`'s
  check names are reworded by hand, and this law names no way to reword
  them. What the terms line (the line `pr update` prints naming the
  commits holding a term) names, and why it names no amend, is the `pr
  update` bullet of `docs/agents/cli.md`, their one home. An allow
  entry, a `[[private.allow]]` table of the profile in use, allows one
  of the terms that profile's `[private] terms` key lists, in the
  tracked files it names, for the scan alone. No entry can allow a built-in term.
- Nothing internal in the tree: no internal hostname, company name,
  repository `owner/name`, check name, bot login, ticket id or person, in code,
  tests, fixtures, docs, commit messages or examples; every such value is
  profile data on the machine; a value the repository already makes
  public (the README's Install section, the package file's author field)
  is not internal, and a `docs/use/` page's quoted output may carry the
  repository's name, its owner's login and its check names.

Checked by: the render tests; one test case per output law; `scan`.

### Process

- Every observed miss ships the loop that would have caught its class, seen
  firing on the miss before the fix, in the pull request that fixes it.
- A number is a signal for a reader, never a target.
- An entry in `docs/agents/decisions.md` is a reason, never an order.
- A practice changes in the pull request that changes it, with its reason in
  the decisions log; a revert engages the reason it reverts, and so does a
  change that does a thing an entry refused.
- At pickup the session claims its work, in this order: for an issue,
  the issue the work is, by the claim rule; for a ticket, each open,
  unassigned issue the ticket overlaps, by the claim rule, then the
  ticket; for a change with neither, each open, unassigned issue the
  change overlaps, by the claim rule. At a stop before Done or the
  merge the session makes the stop the stops table gives for it, the
  work staying claimed under a hold or a doubt;
  the claim rule, the handoff and the stops are `docs/agents/process.md`'s
  (The two queues; the stops table and the owner's line of the session
  process); the tracker's states are listed here alone: Planned (a
  ticket not yet Ready: a command ticket filed on one session's
  receipt, short of the two sessions its recurrence test asks, its
  trigger a second session's receipt, written on it at the filing; or
  a ticket that waits on another named trigger; a trigger is a fact
  written on the ticket with the outcome its arrival brings, promote
  or cancel; any session takes it through the Planned triage of the
  audit item in `docs/agents/process.md` at a later filing that brings
  its trigger, at a close that touches it or at the audit, the triage
  promoting it to Ready once its block passes the theorem read and,
  where a trigger is written on it, one that promotes has arrived),
  Ready, In Progress,
  Done, and the duplicate and cancelled states a pickup or a close
  marks.
- A list the pages enumerate (a run's ends, the stops, the fixed texts,
  the review rows per context (a column of the matrix, taught under the
  Read first table), what a last commit message carries, the
  body's sections among them) lives in one place; every other place points
  at it by its page and its name and carries none of its items, with two
  exceptions: (a) a template slot that must carry its home's text, since a
  reader receives the template alone, carries it verbatim with a pointer
  at the home, and the coherence row reads the two as equal; (b) a
  definition restated (a word of the Words list defined again, the
  nothing-internal list, the output markers, the exits, the dev loop, the
  git isolation recipe, a law restated on a topic page) stands on any page
  until the ticket "The Topic Pages' Definitions Point At The Words List"
  lands. The pages are `AGENTS.md` and `docs/agents/`, except the
  decisions log; an entry and a pull request body name the items they
  record, as records of a change, not homes.
- Master takes no red: a red required check never merges.

Checked by: the review table's miss-loop row, and its coherence row for
the one-home law line; the audit; the required checks on master.

## Layout

```
AGENTS.md                   this file
README.md                   the introduction for people: purpose, the command table, install, license
docs/agents/                the topic files of the table above
docs/use/                   the pages for a session using the tool, not changing it: gate-and-ps.md (one session with real output, the rules a session needs, where the files are); threads-checks-and-watch.md (one session on a staged pull request, the wake rules, the classes, the next command after each verdict); scan.md (the way out when scan finds no merge base)
LICENSE                     GPL-3.0-or-later
package.yaml                hpack's input; agent-session-tools.cabal is generated from it and committed
agent-session-tools.cabal   generated; the hpack check fails when it is stale
flake.nix  flake.lock       the package, the checks, the formatter, the dev shell
fourmolu.yaml               the formatter's settings (column limit 120)
.hlint.yaml                 hlint's restricted-module rules (the fences) and its function bans
.markdownlint.jsonc         the Markdown rules, tuned for raw-text readers; .markdownlint-cli2.jsonc names the files
.githooks/pre-push          runs scan before a push; the dev shell installs it
.github/workflows/ci.yml    CI: nix flake check, then scan with the example profile
.gitignore                  cabal's build directory and nix's result links
profiles/example.toml       every profile key with its meaning; the suite's fixture and CI's profile
app/Main.hs                 the executable: calls Console.AgentSessionTools.Main.run and nothing else
src/AgentSessionTools/      the library's AgentSessionTools.* modules; each module's header says what it holds
src/Console/                the library's wiring modules: Main's dispatch table, one module per command group
test/                       one tasty suite; test/Main.hs lists the groups
test/ModuleRulesTest.hs     the module rules: the headers, the fences, the limits
test/fixtures/github/       GitHub replies with neutral values, captured, derived or written in a documented shape
                            (docs/agents/testing.md), one or more per decoder; the fixture server serves them
test/fixtures/transcript/   the harness's transcript shapes with neutral values, written from a reading of real files, never captured
                            (docs/agents/testing.md; the derivations in the header of the test that reads each:
                            AgentSessionTools.TranscriptTest, AgentSessionTools.CensusTest)
test/golden/                the stored JSON form of each report and each state file, which the suite compares and never writes
```

## What a change adds, and where

The module names are the tree's; the map is the headers' first lines
(`docs/agents/architecture.md`, The map). `agent-session-tools --help`
lists the commands; a command's module is `AgentSessionTools.<Command>`.
A group takes one of two forms: a group whose leaves share their reads
keeps one module under the group's name (`checks`, `gate`, `transcript`);
a group whose leaves are each a command over effects of their own gets
one module per leaf under `AgentSessionTools.<Group>.` (the group's
module word spelled out where its command word is a short name: `pr`'s
leaves are under `Pull`).

- A command, one artifact per line:
  - a constructor of the `Command` sum (`AgentSessionTools.Cli.Types`)
    carrying the command's options as a record;
  - the command's cmdargs spec in the group's `AgentSessionTools.Cli.<Group>`
    module: its summary (the one line a listing, the program's help or its
    group's, shows after its word), its help text, its flags and
    arguments, its exit list, tied to
    the report's exit function by tests, the request count (API requests
    per run) as a constant with a test against the fakes' call count (a
    group may keep a command's help text, and its exit lists and counts,
    in `Cli.Internal.*` modules the spec module imports or re-exports, as
    `pr`'s `Cli.Internal.PullUpdate` and `Cli.Internal.PullCounts`, and a
    leaf's whole spec and its line in a `Cli.Internal.*` module the
    group's spec module lists, as `pr finish`'s `Cli.Internal.PullFinish`);
  - the group listed in `AgentSessionTools.Cli`'s program (the cmdargs
    program);
  - a module `AgentSessionTools.<Command>` (for such a group, one per leaf
    under `AgentSessionTools.<Group>.`) whose function is written over
    the effects it requires, no more, and returns a typed report, with the
    exit function `<report>Exit` beside the report, its pure decisions under
    `AgentSessionTools.<Command>.Internal.*` (a helper over one type's
    constructors lives beside the type instead, even when it decides; the
    Bindings and docs law above) and its text renderer in
    `AgentSessionTools.<Command>.Render`, with its stop builders beside
    it, composed by `AgentSessionTools.Render`;
  - the command wiring module `Console.AgentSessionTools.Command.<Group>`,
    plus the dispatch-table line in `Console.AgentSessionTools.Main`;
  - a row in the parse table (`AgentSessionTools.CliTest`); a golden for the
    `--json` form; a header haddock per new module, its first line the
    module's map entry;
  - for a new top-level command, a row in the README's command table
    (the command, the question it answers, where to read on), which
    `CliTest`'s README case holds to the program's top-level commands
    (`programCommands`);
  - for a command with a `docs/use/` page, its word's row in `pageTable`
    (`AgentSessionTools.Page.Internal.Table`) and the page line in its
    help (`pageLine`), which `Page.DecisionsTest` ties to the page's file
    and its headings.
- An endpoint (a new read of the API): a constructor in one of the effects
  under `AgentSessionTools.GitHub.Effect.*` (`Pulls`, `Activity`), or a new
  one; its case in the real interpreter over
  `AgentSessionTools.GitHub.Internal.Http`; a decoder in
  `AgentSessionTools.GitHub.Internal.Wire` beside a fixture that has the
  real reply's shape and neutral values; the GitHub fake's case for it
  (`test/AgentSessionTools/GitHub/Fake.hs`); and a parity case (the real
  interpreter against the fixture server and the fake must agree).
- An effect: one module, under `AgentSessionTools.GitHub.Effect` for a
  GitHub effect, or `AgentSessionTools.<Name>` for a local one (`Files`, `Log`,
  `Clock`, `Process`, `Git`, and the git effects beside `Git` under
  `AgentSessionTools.Git.`: `GitPush` in `Git.Push`, `GitWorktree` in
  `Git.Worktree`; `State` is a codec over `Files`, not an
  effect), with its real interpreter and its fake;
  `Console.AgentSessionTools.Stack` is the one place it is wired. An
  effect's operations and its real interpreter may sit in two modules
  when the size limit asks it, the interpreter's module re-exporting the
  operations (`AgentSessionTools.Git.Effect` and `AgentSessionTools.Git`).
  A posting effect (a write to GitHub) is its own effect, apart from the
  reads, so a command that only reads GitHub cannot post; it gets an
  interpreter for `--dry-run` that posts nothing, and the report carries
  the request. The push through git is one: `GitPush`, in
  `AgentSessionTools.Git.Push`, run over `Process`. A
  local effect (`Files`, `Process`, `Git`, and `GitWorktree` in
  `AgentSessionTools.Git.Worktree`, which holds the git work of `pr
  finish`'s close-out of a merged pull request in this checkout and runs
  over `Process` as `GitPush` does) holds its reads and its writes
  together.
- A profile key: the keys are closed, so the table parser in
  `AgentSessionTools.Profile.Internal.Toml` (toml-parser's `ParseTable`), the
  record in `AgentSessionTools.Profile.Types`, `profiles/example.toml` and
  `ProfileTest`'s first case (the example profile parses to every key's
  value) change together.
- A state file: versioned JSON under the state dir, read and written whole
  through `AgentSessionTools.State`'s codec; the old version is read, never
  written; a golden pins its shape.

## Checks

- `nix flake check` runs: the package build, which runs the suite under
  `-Werror` and fails when haddock coverage is below 100%; `hlint` over `app`, `src`
  and `test` with the fences and bans of `.hlint.yaml`; `fourmolu --mode
  check` over the same directories; hpack freshness (hpack regenerates the
  `.cabal` file and diffs it against the committed one); `nixfmt --check
  flake.nix`; `markdownlint-cli2` over every `.md` file.
- `-Werror` is set only in the flake build, so a warning never blocks
  editing in the dev shell.
- A flake's source is the files git tracks, read as they are on disk: an
  unstaged edit of a tracked file is seen; a new file is not until
  `git add`.
- `nix fmt` runs fourmolu and nixfmt in place.
- The dev loop: `nix develop` (its hook points `core.hooksPath` at
  `.githooks` inside this checkout only, and only when the value differs),
  then `cabal build all --enable-tests`, then `cabal test`; the session
  runs `hpack` before `nix fmt` and before the gate whenever it changed
  `package.yaml` or added, removed or renamed a file under its globs, or a
  merge brought such a change (the `.cabal` file lists each module by
  name, so a removed or renamed one leaves a stale line; fourmolu reads a
  module's extensions from its component, so `nix fmt` refuses a module
  `hpack` has not seen); `hlint app src test`; `markdownlint-cli2` for
  the docs. A builder lane whose write set is Markdown files alone (the
  pages of `AGENTS.md` and `docs/agents/`, `docs/use/`, `README.md` and
  the decisions log's entries) runs `markdownlint-cli2` as its dev loop,
  and also the build and the suite when its write set holds a `docs/use/`
  page or `README.md`, which the suite reads (the files the suite reads:
  `docs/agents/testing.md`, The suite, as it is). Every such lane also
  runs `hpack`, and reads the `.cabal` diff, whenever it adds,
  removes or renames a file under `package.yaml`'s globs, since the
  `extra-doc-files` key lists `AGENTS.md` and `docs/agents/*.md` and the
  `data-files` key `docs/use/*.md`, and the `.cabal` file names each
  page. The flake check whole stays its gate, as
  every lane's; every other lane keeps the whole loop.
- The pre-push hook (`.githooks/pre-push`) runs `scan` (the private-terms
  scan over the tracked files and the commits about to leave, their messages
  and their added lines, and, when the profile in use has a scratch
  pattern, the scratch-file check over the files the branch adds) and
  refuses the push when it exits nonzero: through `cabal run` inside the
  dev shell, else through `nix run .#agent-session-tools`.
- CI (`.github/workflows/ci.yml`) runs on a push to master and on a pull
  request: `nix flake check -L`, then `scan --profile example` with
  `profiles/example.toml` copied to the profiles directory. Master takes no red
  by these checks.

## Short names

A new name is spelled out, except these: `argv`, `cwd`, `pid`, `cli`, `url`,
`http`, `json`, `jsonl`, `toml`, `sha`, `api`, `io`; `proc`, `stat`, `fd`,
`cmdline` (the kernel's own names under `/proc`); `id` (GitHub's own key,
as the `/proc` names are the kernel's: `JobId`, `RunId`, `WorkflowId`);
`ci` (the workflow file's own name, `.github/workflows/ci.yml`); `tcp` (a
protocol name, beside `http`); `rest` (the API style's name, beside `api`);
`utf8` (the encoding's registered name, beside `tcp`); `pull` (the design's own
type names: `PullRequest`, `PullNumber`); `dir` (the design's keys `log-dir`
and `projects-dir`, and the state dir, the Words list's phrase for where the
state files live); `ref` (git's own word for a name that points at
a commit, as `sha` is, in `BaseRef`; the tree's two other refs take the
same word for a name that points at a thing of the tool's: `SessionRef`,
how the command line names a session, and `JobRef`, the job behind a
check); `meta` (the harness's own names, its file `<agent>.meta.json`
and its record key `isMeta`, as the `/proc` names are the kernel's);
`spec` (the ticket's word for a command's definition); the command words
`pr`, `ps`; `cd` (the shell's own command word: the `cd` line `pr finish`
prints); and `gh`, the CLI the tool runs.

## Language and extensions

`GHC2024`, with four default extensions set once in `package.yaml`:
`DuplicateRecordFields`, `OverloadedRecordDot`, `NoFieldSelectors` and
`OverloadedStrings`. A newtype's accessor is reached as `x.unFoo`. The
warning set is `-Wall`, `-Wcompat`, `-Wincomplete-record-updates`,
`-Wincomplete-uni-patterns`, `-Wredundant-constraints`,
`-Wmissing-export-lists`, `-Wunused-packages` and `-Winvalid-haddock` (with
`-haddock`, so a haddock on a let or where binding is seen); they are errors
in the flake build.
