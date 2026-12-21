# agent-session-tools

A Haskell command-line tool: one command for each question a coding agent
keeps asking about a GitHub repository, its git checkout, or its own session.
The theorem, the one sentence every ticket is tested against, its three
tests labelled as the close checklist names them: a procedure an agent
session repeats around a pull request, a detached build or test command, or
its own transcript (recurrence) becomes one command of this tool, generic
over any GitHub repository (generic: every project fact it needs is profile
data on the machine, never code), enforcing the rule that the hand-typed
version kept breaking (law), and printing a result the agent can act on in
one step. Every command returns a typed report, means one thing per exit
code, and keeps the token out of every output. This file is for agents: the
rules every change obeys, the review table, the session process, the layout
and the checks. `README.md` is for people and holds no rules.

Words these docs use, each defined once:

- A session: one agent's time in a checkout, from its first message to
  its last. A run: a session's work on one ticket, or one bundled pull
  request (several tickets' work in one pull request), from pickup to
  Done or to a handoff; a ticket run fills the whole review table, a sweep
  run (one sweep ticket's lines as one pull request) fills its sweep tier,
  and a bundled pull request is a ticket run unless every ticket in it is
  a sweep ticket. The harness: the agent runtime that runs the
  session's commands, with a 600 s timeout on one foreground command (the
  harness's Bash tool documents its `timeout` parameter as at most 600000
  ms for a foreground command).
- Wire: the JSON that GitHub or the harness writes, and the decoders that
  read it. A shape: a value's structure, its fields and their types; a wire
  shape is the JSON's.
- A gate: a build or test command a session starts and waits on; detached:
  started as a child in its own process session, so it outlives the
  harness's 600 s foreground command.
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
  `~/.config/agent-session-tools/profiles/<name>.toml`, picked by the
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
- The tracker: where the tickets live; the session's harness connects to it,
  and the tree never names it (the Output group). The design document: the
  project's design, kept with the tracker's project; each ticket names its
  section; its history page: a page beside it holding each shipped command's
  section as it stood when the command shipped, with the shared sections
  (the theorem, the laws, the process, the module map, the profile) staying
  in the live design.
- A ticket's block: the code block in the ticket that declares what the
  ticket adds.
- The transcript: the log the harness keeps of a session, outside the tree.
  The run notes: the session's own record of a run, kept outside the tree
  (its log with time stamps, the readers' reports, the gate logs); the
  session names their path in the ticket's first comment.
- A transcript record: one line of the transcript's jsonl, a JSON object
  with a `type` (never the gate's record above). The user: the person
  typing to the session, whose records the harness marks `human`. A turn:
  one message of the user's to the session, as `transcript turns` prints
  it. A channel: one of the three record kinds the harness writes a
  user's message in: a user record, a queued-command attachment, an
  enqueue. A subagent: an agent the session delegated to, whose
  transcript lies under the session's `subagents/` dir.
- The durable homes: this repository, the tracker and a commit message,
  where a ruling lands and a run resumes from; the run notes named in the
  ticket hold the rest, on the machine that wrote them.
- A receipt: the evidence for a claim, a file and line or a command and its
  output.
- A miss: a defect that reached reality (a red check, a revert, a reopened
  ticket). A loop: the check, measure or review row that would have caught
  the miss's class (every miss of the same kind, not this one alone).
- A golden: a stored expected value a test compares a fresh value against.
- A refusal: a command declining before any write, returned, exit 3, the
  caller's to fix. A rejection: GitHub's own refusal of a write it was
  sent (`Rejected`, a 409 or a 422), exit 3 as a refusal is, since nothing
  was written. A failure: a read or a write the tool could not make,
  returned in `Either` and rendered once by the wiring. The stop line: the
  stderr line a command prints when it refuses or errors, in the one form
  every command uses, one line per refusal when a command refuses on
  several pre-checks, with the next command on its own line after the last
  when there is one.
- A state file: a versioned JSON file under the state dir
  (`$XDG_STATE_HOME/agent-session-tools/<profile>/<checkout-key>/`, the
  path in `docs/agents/cli.md`), one per command subject.
- A milestone: a group of tickets with a progress figure in the tracker;
  the ticket close that brings that figure to 100% is the milestone's
  close and runs the audit.
- The census: the count of what sessions typed by hand instead of running a
  command; `census` will be the command group that counts (`census
  commands`, `census scripts`), once its tickets land.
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
  Held: the news a wait found that did not wake it, kept with the window
  unmoved and printed with the report that ends the wait, on the wake, on
  the bound, or when no watched pull request is open.
- A mark: the watch state's record that an item was reported (a
  conversation comment's url with the `updatedAt` it was reported with; a
  review's or a line comment's url), written when the item is reported and
  never otherwise, so each item prints once. A baseline: what the watch
  state last saw of a pull request (its state, the threads' resolutions,
  the head, the required checks' facts, the known mergeable value),
  written at every poll, since a change against it is the news.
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

| The change | Read first |
| --- | --- |
| the layers; a module; an effect and its interpreters; a failure, error or refusal type; a module's header | `docs/agents/architecture.md` |
| a command's flags, its output, its messages, its exit codes, how it waits, a write, or a state file | `docs/agents/cli.md` |
| a haddock, a name, a comment, a doc | `docs/agents/writing.md` |
| a test case; a fake interpreter; a fixture or a golden | `docs/agents/testing.md` |
| a practice, a limit, a row or a line of this file or of `docs/agents/` | `docs/agents/decisions.md`, then add your entry there |

- A doc changes in the same commit as the code it describes; a module's
  header (its first line is its entry in the map, the grep in
  `docs/agents/architecture.md`) says what the module holds now.
- A new `docs/agents/` file adds its row above in the commit that adds it.

## Laws

Each law is one bullet. Each group ends with where the repository checks it;
"review" means the review table below.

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

Checked by: the ticket's block and the design document's section (while
the command is unshipped; the tree's record and the decisions log after);
review.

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
  naming the operation and why (`GitFailure`, `FileFailure`,
  `ProcessFailure`; `ApiFailure` for the GitHub effects); a problem below
  the effect (the transport, the paging, the file system) is its own sum,
  named `<Thing>Problem`, wrapped by the failure.
- One error sum per command, named `<Command>Error`, wrapping the failures
  of the reads the command makes (`ScanError`); a read the wiring makes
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
- Line length: 80 ideal, 100 consider, 120 forced; a line past 120 fails
  `ModuleRulesTest`.

Checked by: GHC's warnings as errors in the flake build; the haddock
coverage check; the fourmolu config; review.

### Modules

The layers, the fences and the map (a grep over the headers' first lines;
a header's first line is its map entry) are in `docs/agents/architecture.md`.

- Three layers: wiring, commands over effects, pure decisions; a decision
  never lives inside IO.
- `Main` is a dispatch table; one wiring module per command group; both
  under the wiring limit (a named constant in `ModuleRulesTest`).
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
  module, tied to the report's exit function by tests (the help to the
  list, and the reports' exits to it); a request count (API requests per
  run) is a constant with a test against the call count in the fakes' logs
  (a call through `GitHub.Client`, or a program run that itself asks
  GitHub).

Checked by: `ModuleRulesTest`; the hlint fences.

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
  pushed; a flawed pushed commit gets a follow-up commit.
- A commit names its files (an explicit pathspec), never the whole index; a
  rename commit names both paths.
- A commit subject is Title Case with no ticket id.
- Destructive git is never chained: commit, verify, merge, verify, then
  remove the branch or worktree, each a separate call.
- `git push` is never chained into another command; one retry at most.
- A gate's output is written whole to a file with its raw exit, under
  `set -o pipefail`; never cut with `head` while it runs.
- The gate matches what the diff can break: a doc change runs the doc lint,
  a module change the build and the suite, a build-file change the check
  that alone can catch it.
- A regeneration is verified by a diff of the artifact; one such check is
  hpack freshness (Checks, below).
- Files are edited with the harness's edit tools, never sed or a script.
- A formatter invalidates a read: re-read a file it touched before the next
  edit.
- A diff stat is read after a structural edit; an unexpected deletion is
  investigated.
- A sandbox proves its isolation, with a receipt it produced itself, before
  any command that writes runs in it.

Checked by: the pre-push hook; `nix flake check`; review.

### Conduct

- Plain words: ordinary words in names, messages and docs; no coined noun
  without its teaching in the same sentence.
- A name is checked for collisions before it is offered.
- Quotation marks mean verbatim: a quoted text is never tidied.
- A timestamp is read from `date` or from git in the same step that writes
  it, never computed from an earlier read.
- A ruling lands in a durable home (the Words list) in the reply to the
  turn that rules it.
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
- After a compaction of the session's context, the session reads the owner's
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
  (a state file, a gate's log) has none.
- The exit codes in every `--help`.
- Every wait goes through the `Clock` effect.
- No AI attribution trailer or attribution line anywhere: not in a commit, a
  pull request or a file; the scan and the pull-request pre-checks (the
  checks a writing command runs before it posts) refuse both, by terms held
  in code (their text lives in `AgentSessionTools.Private`, not in a
  profile).
- Nothing internal in the tree: no internal hostname, company name,
  repository `owner/name`, check name, bot login, ticket id or person, in code,
  tests, fixtures, docs, commit messages or examples; every such value is
  profile data on the machine.

Checked by: the render tests; one test case per output law; `scan`.

### Process

- Every observed miss ships the loop that would have caught its class, seen
  firing on the miss before the fix, in the pull request that fixes it.
- A number is a signal for a reader, never a target.
- An entry in `docs/agents/decisions.md` is a reason, never an order.
- A practice changes in the pull request that changes it, with its reason in
  the decisions log; a revert engages the reason it reverts, and so does a
  change that does a thing an entry refused.
- At pickup a ticket is claimed; at a stop before Done (the tracker's states:
  Ready, In Progress, Done) a handoff is written.
- Master takes no red: a red required check never merges.

Checked by: the review table's miss-loop row; the milestone audit; the
required checks on master.

## Review table

A ticket's close fills this table in the pull request body; it is the
process receipt the milestone audit reads. A blank row is a skipped duty;
a cell states a count, or a skip with its reason, since the audit counts
cells (a "ran" with no number is blank to it).

A reader (the fresh agent a row starts) or a builder (an agent given one
ticket's build) writes its whole report to a file of its own outside the
tree and returns at most twenty lines, since every returned line stays in
the asking session's context for the rest of the run (the entry "A close
has a time table, a reader files its own report, a parse names its
library, and a run gets its own session" in `docs/agents/decisions.md`).
The session that asked reads the twenty lines in the report's place; it
opens the file only when it must decide what to do with a finding and the
twenty lines do not say enough. The whole report is kept; the asking
session's context is not where it lives. Before the asking session sends a
finding's fix to a place in the tree (a help, a page, the README, a
module), it greps `docs/agents/decisions.md` for that place (the command's
name, the file's path, the word for the place: help, page, README,
module); a fix an entry refused
is made with a new entry that engages the refusal's reason (the Process
law's revert clause), never by the choice of place alone.

| pass | what it checks |
| --- | --- |
| law pass | one fresh reader (an agent with no context of the change) per law document, the list taken from `ls AGENTS.md docs/agents/*.md` when the round starts, never kept by hand; each read whole, except `decisions.md`, read by heading: its reader holds the change (its diff) against every entry's Refused and Doubts lines and against the entries whose titles name the places the change touches; its finding is a reason handed to the asking session, not a block |
| shape check | one line in the pull request body per new shape (a new type, module or abstraction): its consumers, mechanism, null (the simplest alternative), layer, names, the constants it pins |
| readability | a fresh reader over each changed file with one instruction; a second reader audits the first; a changed command's `--help`, as rendered, is a changed file to this row, and its reader reads the command's `docs/use/` page with it (one page may serve several commands; where none exists, the finding goes on the page's ticket, filed if none); a "the help does not say" finding is the page's unless it names a flag, an argument's form, an exit, the next command, the request count, a state file or the line that says when to run the command; a help names its page in one line |
| adversarial | a fresh skeptic over the whole diff, with every premise verified |
| decided scope | each implementation checked against the decision text it serves (the ticket's block, the design document's section while its command is unshipped, the decisions log and the tree's helps after); an item routed to the owner quotes the ruling that makes it the owner's |
| compile the samples | every code block in the ticket's block or, while its command is unshipped, the design document's section compiled |
| test honesty | every pinned value traced to a specification (the design document while its command is unshipped, the decisions log after, or a vendor's documentation page) or a ruling |
| coherence | the written record (this file, `docs/agents/`, the pull request body) read for contradictions between its parts |
| coinage report | each coined noun with its teaching; a taught word that names one concrete thing is replaced by that thing's name |
| architecture conformance | the close checklist's analysis, run, with its findings listed |
| miss loop | a miss fixed in this change shipped the loop that catches its class, seen red first, or the row says no miss was fixed (a count of zero) |

Two tiers of run fill the table; the tier is read at pickup from the
ticket, and the first comment names it. A ticket run (every ticket that is
not a sweep ticket: a command, a shape, a page, a split, a process change)
runs every row. A sweep run (one sweep ticket's lines as one pull request;
the filing rule in the close checklist says what a sweep ticket holds) runs
each row as the second column says, and writes "sweep: no trigger" where
the row has none:

| row | in a sweep run |
| --- | --- |
| law pass | over the law documents whose places the diff touches: the diff's paths and the identifiers and key words it changes, grepped against `AGENTS.md` and `docs/agents/*.md`, one reader per document hit (the list derived, never typed) |
| shape check | only when a type, module or abstraction is new |
| readability | one reader per touched file group (a command group's modules, or one directory under `src/` or `test/`), no auditor (the entry below engages the refusal the readers' entry made) |
| adversarial | always |
| decided scope | each fix against the sweep line it serves |
| compile the samples | only when a line names a code block |
| test honesty | always |
| coherence | only when `AGENTS.md` or `docs/agents/` changes |
| coinage report | only when a noun is new |
| architecture conformance | the close checklist, run whole as at every close, with the modules-against-headers read over the touched modules alone |
| miss loop | always |

The reason is the entry "Two run tiers, a filing rule for small findings,
the theorem read at milestone closes, and a shipped design section stops
being patched" in `docs/agents/decisions.md`: the full table on a one-line
fix costs a session what the fix is not worth, and the rows that found
behaviour in the ticket runs (adversarial, test honesty, the law passes)
are the ones a sweep keeps whole or scopes to the diff's documents.

## The session process

There is no persistent session over this project: each is independent,
short-lived and the same model as every other (the same language model, with
the same priors); within a session, a review's readers run on a model other
than the builder's where the harness offers one (the entry "A review's
readers run on a model other than the builder's"). The practice follows,
each line with its reason; the reasons are argued in the first entry of
`docs/agents/decisions.md`.

| step | the practice | why |
| --- | --- | --- |
| pickup and claim | the next ticket by the project's rule in the tracker; move it to In Progress and leave a first comment naming the block it starts from and the run notes' path; a session that stops before Done leaves a handoff comment (what landed, the branch, what is next), adds the label `Handed off` and leaves the ticket In Progress; the pickup takes such a ticket first (the ticket with the earliest handoff comment, with the tickets that comment names as sharing its branch) and removes the label | sessions never meet, so the comment is the only thing that keeps a second session off the same ticket; In Progress says the work is started and the label says a session may take it, so neither the state nor the queue lies |
| work | from the ticket's block and the design document's section (while the command is unshipped; the tree's record and the decisions log after); the review table filled in the pull request body; a ruling about the repository written in `docs/agents/decisions.md` in the same pull request, dated, as a reason | the next session has only the record; the body and the close comment are the receipts the milestone audit reads |
| close | the close checklist below; the census when the command exists; findings become tickets or sweep lines (the filing rule in the close checklist), never fixes inside another ticket; a command's or a shape's design section, once its pull request merges, moves to the design's history page, one line at its place in the live design naming the pull request, so the live design holds the theorem, the laws, the process and the blocks not yet shipped, and the tree (the helps, `docs/agents/`, the decisions log) is a shipped command's record | a ticket that grew a second concern cannot be reviewed against its own text; a small fix as a line stays reviewable against that line without a session-sized ticket; a design section kept live after its command shipped is a second record that lags the first and is read by every session that does not need it |
| one run per session | a session runs one ticket's work (or one sweep ticket's: its lines as one pull request, reviewed at the sweep tier of the review table) from pickup to Done or to a handoff, then ends; the next pickup is a new session | the context a finished run leaves behind is sent again on every model call of the next one, and a run that resumes from the durable homes (the Words list) proves those homes are enough; a run started inside the previous run's context skips that proof |
| change and revert | any practice, limit, row or line of this file or of `docs/agents/` may be changed by any session in its pull request, with its reason in the decisions log; no permission, no waiting; a revert is a change like any other and engages the reason it reverts; a disagreement between two entries becomes a ticket; the owner's read is the last resort | many sessions are not many eyes: the only independence is a different context reading recorded reasons, so the log accumulates the argument instead of the state flipping |
| incident | a red master or a secret in a commit gives the session in it the authority to revert, rotate or stop first and write the entry after; master takes no red, by its required checks, which no session talks past | reality outranks the record |
| reading | an entry is a reason, never an order; a number is a signal for a reader, never a target; a session that reshapes code to pass a limit has made a miss of its own class | a limit exists to be read, not satisfied |

The owner's line, which no session changes: the repository's visibility,
and the owner's own rule store and skills. The push, the pull request
(ready, not draft) and the merge are the session's once the required
check is green and the review table in the pull request body has no blank
row; the owner reads after the fact (the owner's ruling at the gate
ticket's start, the entry "The push, the pull request and the merge are
the session's on green" in `docs/agents/decisions.md`). An item routed to
the owner quotes the ruling that makes it the owner's; without one it is
the project's call.

## Close checklist

Run by the session that closes a ticket, a sweep run's close included,
before its close comment (the session's last comment on the ticket); at
the ticket close that brings a milestone to 100%, the theorem read and the
audit item below run in the same close. The checklist is logged in the
review table's architecture conformance row. A finding outside the closing
ticket's scope becomes a ticket with its blockers, never a fix inside
another ticket; a defect inside the scope is fixed in the close. The filing
rule: a finding that needs a decision, a test of its own (a behaviour fix
always does, seen red first) or a page is a ticket; a finding whose fix is
one line (wording included), one header or one export is a line appended
to the description of the Ready sweep ticket of its kind in the Debt
milestone (the kinds: headers, exports, wording, other one-line fixes; the
line names the file, the fix, the law it serves and the ticket whose close
found it), never a ticket of its own; when no sweep ticket of that kind is
Ready, the close files one (title `Sweep: <kind>`, the finding its first
line); a sweep ticket In Progress takes no new lines. The Debt milestone
is drawn on the pickup's cadence (two ticket runs, then one run from the
Debt milestone; the tracker's pickup rule states it): the fullest sweep
ticket as a sweep run, else the milestone's lowest Ready ticket at the
tier its kind says (a page or a split is a ticket run). A sweep ticket's
lines are fixed in its sweep run, never inside a ticket run that happens
to touch their files. A ticket filed before this rule stays a ticket in
the Debt milestone until that cadence takes it or a close folds it into a
sweep ticket as a line, the ticket marked a duplicate.

- [ ] Tickets against the theorem, at a milestone close and at a sweep
      run's close: every ticket of the repository, open and closed, re-read
      against the three tests
      (recurrence: a census row; law: a named rule enforced or a named
      failure removed; generic: every project fact is profile data). A
      ticket that grew a second concern is split; one that strayed is
      re-scoped or cancelled, with the reason in a comment. A sweep ticket
      is judged by its lines, each naming the law its fix serves. At a
      ticket close, each ticket the close files, and each whose scope it
      changes, is judged the same way as it is written.
- [ ] Modules against their headers: `ModuleRulesTest` is the mechanical
      half (every module has one); the reading half is each module's header
      against what it holds now. A
      module that accumulated unrelated code gets its boundary and
      submodules, as a ticket.
- [ ] Debt: the census findings; any test marked expected to fail, and any
      TODO older than one milestone, each with a ticket or a removal.
- [ ] The design: when this close ships a command or a shape, its section
      in the design document moves to the design's history page, one line
      at its place naming this pull request; a section for a command not
      yet shipped is patched as before.
- [ ] The time table: from the session's transcript, one row per stage
      (the kickoff: the session's reads and its spike before the first
      build; each build lane: a builder's build; the review round: the
      readers' passes over the build, one per review row; each fix lane: a
      builder's pass over the round's findings; the re-pass: the round run
      again over the fixes; the check to green: from the last commit to the pull
      request's required check reading green) with its wall time, and one
      named change for the next ticket under it, kept with the run notes
      and posted in the ticket's close comment; the milestone audit reads
      the body and the close comment. A close without the table is not a
      close.
- [ ] Census: once `census commands` exists, run it and file one ticket per
      procedure that two or more sessions typed and no command covers; until
      it exists, the architecture conformance row says
      `census: not available`.
- [ ] The milestone: the closing ticket's milestone and its progress, read
      in the tracker at every ticket close; at 100% this close is the
      milestone's close and runs the theorem read and the audit below in
      the same close (the first audit was missed for want of this read:
      the entry "The first milestone audit, one ticket late").
- [ ] At a milestone close, the milestone audit, written as an entry in
      `docs/agents/decisions.md`; a count that does not fall across audits is
      a finding against the loops, not against the sessions. The audit
      holds:
  - the numbers: the module count and the median size (counted, no
    budget: a signal), the largest size against the size limit, fan-in
    against its limit, command words and flags against their budgets (each
    limit and budget a named constant in `ModuleRulesTest`); lines of this
    file; rows of the review table; lines of the four topic files in
    `docs/agents/`, not `decisions.md` (append-only and read by heading;
    its measures are entries per pull request and whether a superseding
    entry names the one it supersedes); the budgets for these three were
    set by the first audit's entry and are re-read by the next;
  - per review row, how often it found something across the pull request
    receipts since the last audit: a row that never fires is mechanized or
    retired with its reason; one that always fires becomes a check;
  - the observed misses by class, from CI reds, reverts, reopened tickets
    and the census, with the loop each shipped;
  - wall time spent on closes against wall time spent on tickets, from
    the time tables (no record counts turns).

## Layout

```
AGENTS.md                   this file
README.md                   the introduction for people: purpose, install, license
docs/agents/                the topic files of the table above
docs/use/                   the pages for a session using the tool, not changing it: gate-and-ps.md (one session with real output, the rules a session needs, where the files are)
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
                            (docs/agents/testing.md; the derivation in AgentSessionTools.TranscriptTest's header)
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
    module: its help text, its flags and arguments, its exit list, tied to
    the report's exit function by tests, the request count (API requests
    per run) as a constant with a test against the fakes' call count;
  - the group listed in `AgentSessionTools.Cli`'s program (the cmdargs
    program);
  - a module `AgentSessionTools.<Command>` (for such a group, one per leaf
    under `AgentSessionTools.<Group>.`) whose function is written over
    the effects it requires, no more, and returns a typed report, with the
    exit function `<report>Exit` beside the report, its pure decisions under
    `AgentSessionTools.<Command>.Internal.*` (a helper over one type's
    constructors lives beside the type instead, even when it decides; the
    Bindings and docs law above) and its text renderer in
    `AgentSessionTools.<Command>.Render`, composed by
    `AgentSessionTools.Render`;
  - the wiring module `Console.AgentSessionTools.Command.<Group>`, plus the
    dispatch-table line in `Console.AgentSessionTools.Main`;
  - a row in the parse table (`AgentSessionTools.CliTest`); a golden for the
    `--json` form; a header haddock per new module, its first line the
    module's map entry.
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
  `Clock`, `Process`, `Git`; `State` is a codec over `Files`, not an
  effect), with its real interpreter and its fake;
  `Console.AgentSessionTools.Stack` is the one place it is wired. A posting
  effect (a write to GitHub) is its own effect, apart from the reads, so a
  command that only reads GitHub cannot post; it gets an interpreter for
  `--dry-run` that posts nothing, and the report carries the request. A
  local effect (`Files`, `Process`) holds its reads and its writes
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
  then `cabal build all --enable-tests`, then `cabal test`; `hpack` after a
  change to `package.yaml`; `hlint app src test`; `markdownlint-cli2` for
  the docs.
- The pre-push hook (`.githooks/pre-push`) runs `scan` (the private-terms
  scan over the tracked files and the commits about to leave: their messages
  and their added lines) and refuses the push when it exits nonzero: through
  `cabal run` inside the dev shell, else through
  `nix run .#agent-session-tools`.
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
type names: `PullRequest`, `PullNumber`); `dir` (the design's keys: `log-dir`,
`projects-dir`, `state dir`); `ref` (git's own word for a name that points at
a commit, as `sha` is, in `BaseRef`; the tree's two other refs take the
same word for a name that points at a thing of the tool's: `SessionRef`,
how the command line names a session, and `JobRef`, the job behind a
check); `meta` (the harness's own names, its file `<agent>.meta.json`
and its record key `isMeta`, as the `/proc` names are the kernel's);
`spec` (the ticket's word for a command's definition); the command words
`pr`, `ps`; and `gh`, the CLI the tool runs.

## Language and extensions

`GHC2024`, with four default extensions set once in `package.yaml`:
`DuplicateRecordFields`, `OverloadedRecordDot`, `NoFieldSelectors` and
`OverloadedStrings`. A newtype's accessor is reached as `x.unFoo`. The
warning set is `-Wall`, `-Wcompat`, `-Wincomplete-record-updates`,
`-Wincomplete-uni-patterns`, `-Wredundant-constraints`,
`-Wmissing-export-lists`, `-Wunused-packages` and `-Winvalid-haddock` (with
`-haddock`, so a haddock on a let or where binding is seen); they are errors
in the flake build.
