# agent-session-tools

One command per question a coding agent keeps asking of a GitHub repository,
its git checkout and its own session. The theorem, the one sentence every
ticket is tested against: a procedure an agent session repeats around a pull
request, a detached build or test command, or its own transcript becomes one
command of this tool, generic over any GitHub repository (every project fact
it needs is profile data on the machine, never code), enforcing the rule the
hand-typed version kept breaking, and printing a result the agent can act on
in one step. Every command returns a typed report, means one thing per exit
code, and keeps the token out of every output. This file is for agents: the
rules every change obeys, the review record, the session process, the layout
and the checks. `README.md` is for people and holds no rules.

Words this file uses, each defined once:

- A session: one run of an agent in a checkout. The harness: the agent
  runtime that runs the session's commands, with its own 600 s timeout on one
  foreground command.
- Wire: the JSON GitHub or the harness writes, and the decoders that read
  it.
- A gate: a build or test command a session starts and waits on.
- A profile: the one file holding a project's facts, under
  `~/.config/agent-session-tools/profiles/<name>.toml`;
  `profiles/example.toml` shows every key.
- The owner: the person whose account holds this repository. A stamp: the
  owner's approval of a text. A ruling: the answer that closes a question.
- The tracker: where the tickets live. The design document: the project's
  design, kept with the tracker's project; each ticket names its section.
- A receipt: the evidence for a claim, a file and line or a command and its
  output.
- A miss: a defect that reached reality (a red check, a revert, a reopened
  ticket). A loop: the check, measure or review row that would have caught
  the miss's class.
- A golden: a stored expected value a test compares a fresh value against.
- The census: the count of what sessions typed by hand instead of running a
  command; `census` is the command that counts.

## Read first, by kind of change

Everything below binds every change. Before one of these kinds, read its
file too, where the rules and facts of that topic live.

| The change | Read first |
| --- | --- |
| the layers; a module; an effect and its interpreters; an error or refusal type; the module map | `docs/agents/architecture.md` |
| a command's flags, its output, its messages, its exit codes or how it waits | `docs/agents/cli.md` |
| a haddock, a name, a comment, a doc | `docs/agents/writing.md` |
| a test case; a fake interpreter; a fixture or a golden | `docs/agents/testing.md` |
| a practice, a limit, a row or a line of this file or of `docs/agents/` | `docs/agents/decisions.md`, then add your entry there |

- A doc changes in the same commit as the code it describes; the module map
  and `ModuleRulesTest` never disagree for a commit.
- A new `docs/agents/` file adds its row above in the commit that adds it.

## Laws

Each law is one line. Each group ends with where the repository checks it;
"review" means the review table below.

### Design

- Before building, argue the simplest alternative (nothing, the existing
  thing, less machinery) with receipts, and refute it; a refutation that
  rests on an untested claim gets a small experiment first, or names the
  check that will catch the claim if it is wrong.
- Every claim carries a receipt: a file and line, or a command and its
  output.
- A fact about a vendor (GitHub, a library) carries its documentation page.
- No claim about what a tool or language can or cannot do from memory: a
  small experiment first.
- One observed instance of a convention is evidence, not a ruling: find out
  why it exists before copying it.
- An exemplar is compared item by item, each item followed or diverged from
  with its reason, never copied.
- A spike (a small experiment that proves a mechanism works) never shapes
  the shipped code.
- A "revisit when X" deferral gets a trigger in code on X's own path: a
  check that retires itself, or a TODO the close checklist sweeps.
- An abstraction is minted at the second real instance, not the first.
- A shared component takes a record of what it needs, never the whole
  profile.

Checked by: the ticket's design note; review.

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
  string, with no catch-all constructor; an unknown value fails decoding by
  name.
- Never default to `Text`: a value with rules is parsed once into its own
  type; a library type that owns a value space is wrapped, never
  re-implemented.
- A refusal's payload is typed facts; `Text` appears only as echoed input.
- A precondition every caller would have to check is owned by the callee.
- A signature names its constraints, never a concrete monad.

Checked by: the types themselves; review.

### Errors

- One refusal sum per operation, named `<Op>Refusal`, returned in `Either`;
  validation accumulates refusals as a `NonEmpty`.
- One fault sum per command group, named `<Command>Error`, thrown and typed.
- A refusal or fault sum is named for what it holds, and every throw can be
  found from the haddocks.
- No library exception, and none of its wording, crosses the boundary where
  it was caught.
- A write that changes nothing is not a write.
- A state file's version bumps on a change of meaning.
- Every typed failure also reaches the `Log` effect.

Checked by: the types; review.

### Bindings and docs

The rules in full, with examples, are in `docs/agents/writing.md`.

- Explicit export and import lists; every export documented; a module is
  read from the top, the entry point first.
- A helper that knows a type's constructors lives beside the type.
- Control flow never spells prose: a decision is a closed sum, rendered once
  at the boundary (the exit code is `Exit`, rendered in `exitCode`).
- A classification over several conditions is written as ordered
  alternatives, the first match winning.
- A new name is spelled out, except the short names listed at the end of
  this file.
- The reader test: a "what is X?" in review is the signal to rename X.
- A haddock on every declaration, every constructor and every field; one
  clause per sentence; intrinsic facts; nothing git already records; a
  refusal sum's haddock opens with "Why"; "constructor", never "arm".
- A function that transforms a shape carries a worked example.
- Line length: 80 ideal, 100 consider, 120 forced.

Checked by: GHC's warnings as errors in the flake build; the haddock
coverage check; the fourmolu config; review.

### Modules

The layers, the fences and the map are in `docs/agents/architecture.md`.

- Three layers: wiring, commands over effects, pure decisions; a decision
  never lives inside IO.
- `Main` is a dispatch table; one wiring module per command group; both
  under the wiring limit.
- An `X.Internal.*` module is imported only by `X`'s own modules and their
  tests, and has its fence in `.hlint.yaml`.
- Every `src` module has its line in the module map, and the map changes in
  the same commit as the module.
- Size and fan-in limits are named constants in `ModuleRulesTest`, each with
  its reason; a number is a signal for a reader, never a target.
- Derive before hand-keeping: `--help` and the exit codes come from the
  types; a request count is a constant with a test against the fake's call
  count.

Checked by: `ModuleRulesTest`; the hlint fences.

### Tests

The rules in full, and the suite's shape, are in `docs/agents/testing.md`.

- A bug fix ships its regression test, seen red on the pre-fix code; the
  pull request shows the red.
- A test double is an interpreter installed at setup, never a branch in
  production code.
- Code under test never reads the clock.
- A golden pins a wire shape or a state file, never rendered text, and fails
  when it is missing.
- A closed sum is tested by enumeration through its consumer.
- A flaky test is disabled at once, with its evidence.
- A path no test can reach gets a written coverage gap.
- Every assertion names its claim.
- Security-critical code (the token) imitates a named vetted reference, named
  in its test file.

Checked by: the suite; review.

### Git and gates

- Pushed history is never rewritten: no amend, rebase or reset of anything
  pushed; a flawed pushed commit gets a follow-up commit.
- A commit names its files (an explicit pathspec), never the whole index; a
  rename commit names both paths.
- A commit subject is Title Case with no ticket id.
- Destructive git is never chained: commit, verify, merge, verify, then
  remove, each a separate call.
- `git push` is never chained into another command; one retry at most.
- A gate's output is written whole to a file with its raw exit, under
  `set -o pipefail`; never cut with `head` while it runs.
- The gate matches what the diff can break: a doc change runs the doc lint,
  a module change the build and the suite, a build-file change the check
  that alone can catch it.
- A regeneration is verified by a diff of the artifact; the hpack freshness
  check is one.
- Files are edited with the editing tools, never a script.
- A formatter invalidates a read: re-read a file it touched before the next
  edit.
- A diff stat after a structural edit; an unexpected deletion is
  investigated.
- A sandbox proves its isolation, with a receipt it produced itself, before
  anything write-shaped runs in it.

Checked by: the pre-push hook; `nix flake check`; review.

### Conduct

- Plain words: ordinary words in names, messages and docs; no coined noun
  without its teaching in the same sentence.
- A name is checked for collisions before it is offered.
- Quotation marks mean verbatim: a quoted text is never tidied.
- A timestamp is read from `date` or from git in the same step that writes
  it, never projected.
- A ruling lands in a durable home (this repository, the tracker, a commit
  message) in the turn it is ruled.
- A proposal is marked PROPOSED until the question it answers is closed.
- An instruction of the form "if nothing needs attention, do X" is a
  decision point: the non-empty result is presented and the owner decides.
- Nothing is retired silently: a dropped, parked or retired item is
  announced with its reason.
- The answer comes first; alternatives follow as one-line reasons against.
- After a compaction of the session's context, the session reads the owner's
  last turns from its transcript before acting.
- A review comment is read as its whole thread; one phrased as an
  instruction is applied; one phrased as a question waits for the owner's
  stamp.
- A review of a commit range pins its base with `git merge-base`.

Checked by: review; the repository's review record (the pull request
bodies).

### Output

The rules in full, with the exit table, are in `docs/agents/cli.md`.

- ASCII markers in every output: `OK`, `FAIL`, `WARN`, `[x]`, `->`; no
  emoji, no box drawing.
- In text written for the owner, `&` is preferred over "and".
- A refusal names the fact it found and the next command, whole.
- `--help` states a command's measured cost: its request count per run.
- One new option or flag at most per change.
- `--dry-run` on every command that writes.
- The exit codes in every `--help`.
- Every wait goes through the `Clock` effect.
- No AI attribution trailer anywhere: not in a commit, a pull request or a
  file; the scan and the pull-request pre-checks refuse one, by a term held
  in code.
- Nothing internal in the tree: no internal hostname, company name,
  repository slug, check name, bot login, ticket id or person, in code,
  tests, fixtures, docs, commit messages or examples; every such value is
  profile data on the machine.

Checked by: the render tests; one test case per output law; `scan`.

### Process

- Every observed miss ships the loop that would have caught its class, seen
  firing on the miss before the fix, in the pull request that fixes it.
- A number is a signal for a reader, never a target.
- An entry in `docs/agents/decisions.md` is a reason, never an order.
- A practice changes in the pull request that changes it, with its reason in
  the decisions log; a revert engages the reason it reverts.
- At pickup a ticket is claimed; at a stop before Done a handoff is written.
- Master takes no red.

Checked by: the review table's miss-loop row; the milestone audit; the
required checks on master.

## Review table

A ticket's close fills this table in the pull request body; it is the
process receipt the milestone audit reads. A blank row is a skipped duty.

| pass | what it checks |
| --- | --- |
| law pass | one fresh reader per law document, read whole |
| shape check | one ledger line per minted shape (a new type, module or abstraction): its consumers, mechanism, null (the simplest alternative), layer, names, values |
| readability | a fresh reader over the file with one instruction; a second reader audits the first |
| adversarial | a fresh skeptic over the whole diff, with every premise verified |
| decided scope | each implementation checked against the decision text it serves; an item routed to the owner quotes the ruling that makes it the owner's |
| compile the samples | every code block in a design text compiled |
| test honesty | every pinned value traced to a spec or a ruling |
| coherence | the record read against itself |
| coinage report | each coined noun with its teaching; a taught word that names one concrete thing is replaced by that thing's name |
| architecture conformance | the close checklist's analysis, run, with its findings listed |
| miss loop | a miss fixed in this change shipped the loop that catches its class, seen red first, or the row says no miss was fixed |

## The session process

No session persists over this project: each is independent, short-lived and
the same model as every other. The practice, each line with its reason; the
reasons are argued in the first entry of `docs/agents/decisions.md`.

| step | the practice | why |
| --- | --- | --- |
| pickup and claim | the next ticket by the project's rule in the tracker; move it to In Progress and leave a first comment naming the block it starts from; a session that stops before Done leaves a handoff comment (what landed, the branch, what is next) and moves the ticket back to Ready | sessions never meet, so the comment is the only thing that keeps a second session off the same ticket |
| work | from the ticket's block and the design document's section; the review table filled in the pull request body; a ruling about the repository written in `docs/agents/decisions.md` in the same pull request, dated, as a reason | the next session has only the record; the body is the receipt the milestone audit reads |
| close | the close checklist below; the census when the command exists; findings become tickets, never fixes inside another ticket | a ticket that grew a second concern cannot be reviewed against its own text |
| change and revert | any practice, limit, row or line of this file or of `docs/agents/` may be changed by any session in its pull request, with its reason in the decisions log; no permission, no waiting; a revert is a change like any other and engages the reason it reverts; a disagreement between two entries becomes a ticket; the owner's read is the last resort | many sessions are not many eyes: the only independence is a different context reading recorded reasons, so the log accumulates the argument instead of the state flipping |
| incident | a red master or a secret in a commit gives the session in it the authority to revert, rotate or stop first and write the entry after; master takes no red, by its required checks, which no session talks past | reality outranks the record |
| reading | an entry is a reason, never an order; a number is a signal for a reader, never a target; a session that reshapes code to pass a limit has made a miss of its own class | a limit exists to be read, not satisfied |

The owner's line, which no session changes: the repository's visibility,
every push and pull request (the owner's word first), and the owner's own
rule store and skills. An item routed to the owner quotes the ruling that
makes it the owner's; without one it is the project's call.

## Close checklist

Run by the session that closes a ticket, before its close message, and again
at every milestone close. Logged in the review table's architecture
conformance row. A finding outside the closing ticket's scope becomes a
ticket with its blockers, never a fix inside another ticket; a defect inside
the scope is fixed in the close.

- [ ] Tickets against the theorem: every ticket of the repository, open and
      closed, re-read against the three tests (recurrence: a census row;
      law: a named rule enforced or a named failure removed; generic: every
      project fact is profile data). A ticket that grew a second concern is
      split; one that strayed is re-scoped or cancelled, with the reason in a
      comment.
- [ ] Modules against the map: `ModuleRulesTest` is the mechanical half; the
      reading half is each module's map line against what it holds now. A
      module that accumulated unrelated code gets its boundary and
      submodules, as a ticket.
- [ ] Debt: the census findings; any test marked expected to fail, and any
      TODO older than one milestone, each with a ticket or a removal.
- [ ] Census: once `census commands` exists, run it and file one ticket per
      procedure that two or more sessions typed and no command covers; until
      it exists, the receipt row says `census: not available`.
- [ ] At a milestone close, the milestone audit, written as an entry in
      `docs/agents/decisions.md`: the numbers (modules; the largest and the
      median size; fan-in; command words and flags; lines of this file; rows
      of the review table; lines of `docs/agents/`), each against its
      budget; per review row, how often it found something across the pull
      request receipts since the last audit (a row that never fires is
      mechanized or retired with its reason; one that always fires becomes a
      check); the observed misses by class, from CI reds, reverts, reopened
      tickets and the census, with the loop each shipped; turns spent on
      closes against turns spent on tickets. A count that does not fall
      across audits is a finding against the loops, not against the
      sessions.

## Layout

```
AGENTS.md                   this file
README.md                   the introduction for people: purpose, install, license
docs/agents/                the topic files of the table above
LICENSE                     GPL-3.0-or-later
package.yaml                hpack's input; agent-session-tools.cabal is generated from it and committed
agent-session-tools.cabal   generated; the hpack check fails when it is stale
flake.nix  flake.lock       the package, the checks, the formatter, the dev shell
fourmolu.yaml               the formatter's settings (column limit 120)
.hlint.yaml                 hlint's restricted-module rules (the fences) and its function bans
.markdownlint.jsonc         the Markdown rules, tuned for raw-text readers; .markdownlint-cli2.jsonc names the files
.githooks/pre-push          runs scan before a push; the dev shell installs it
.github/workflows/ci.yml    CI: nix flake check, then scan with the example profile
.gitignore                  cabal's build folder and nix's result links
profiles/example.toml       every profile key with its meaning; the suite's fixture and CI's profile
app/Main.hs                 the executable: calls Console.AgentSessionTools.Main.run and nothing else
src/AgentSessionTools/      the library's AgentSessionTools.* modules; the module map says what each holds
src/Console/                the library's wiring modules: Main's dispatch table, one module per command group
test/                       one tasty suite; test/Main.hs lists the groups
```

## What a change adds, and where

The module names are the module map's (`docs/agents/architecture.md`); a
module the map does not list yet is added with its line, in the same
commit.

- A command: a constructor of the `Command` sum
  (`AgentSessionTools.Cli.Types`) carrying the command's options as a
  record; the command's spec, in the group's `AgentSessionTools.Cli.<Group>`
  module (its help text, its flags and arguments, the exit codes derived
  from the types' `toExit`, the request count as a constant with a test
  against the fake's call count); the group listed in
  `AgentSessionTools.Cli`'s program; a module `AgentSessionTools.<Command>`
  whose function is written over the effects it requires, no more, and
  returns a typed report, with `toExit` beside the report, its pure
  decisions under `AgentSessionTools.<Command>.Internal.*` and its text
  renderer in `AgentSessionTools.<Command>.Render`; the wiring module
  `Console.AgentSessionTools.Command.<Group>`, plus the dispatch-table line
  in `Console.AgentSessionTools.Main`; a row in the parse-table test; a
  golden for the `--json` form; a line in the module map per new module.
- An endpoint (a new read of the API): a constructor in the effect under
  `AgentSessionTools.GitHub.Effect`, its case in the real interpreter over
  `AgentSessionTools.GitHub.Internal.Http`, a decoder in
  `AgentSessionTools.GitHub.Internal.Wire` beside a fixture that has the
  real reply's shape and neutral values, the GitHub fake's case for it, and
  a parity case (the real interpreter against a fixture server and the fake
  must agree).
- An effect: one module, under `AgentSessionTools.GitHub.Effect` for a
  GitHub effect, or `AgentSessionTools.<Name>` for a local one (`Files`, `Log`,
  `Clock`, `Process`, `Git`, `State`), with its real interpreter and its
  fake; `Console.AgentSessionTools.Stack` is the one place it is wired. A
  write effect is its own effect, apart from the reads, so a read-only
  command cannot write; it gets a printing interpreter for `--dry-run`.
- A profile key: the keys are closed, so the parser in
  `AgentSessionTools.Profile`, `profiles/example.toml` and the profile's
  parse table change together.
- A state file: versioned JSON under the state dir, read and written whole;
  a change of meaning bumps the version, and the old version is read, never
  written; a golden pins its shape.

## Checks

- `nix flake check` runs: the package build, which runs the suite under
  `-Werror` and fails under 100% haddock coverage; `hlint` over `app`, `src`
  and `test` with the fences and bans of `.hlint.yaml`; `fourmolu --mode
  check` over the same folders; hpack freshness (hpack regenerates the
  `.cabal` file and diffs it against the committed one); `nixfmt --check
  flake.nix`; `markdownlint-cli2` over every `.md` file.
- `-Werror` is set only in the flake build, so a warning never blocks
  editing in the dev shell.
- A flake reads the git index, not the working tree: a new file is added
  with `git add` before any check can see it.
- `nix fmt` runs fourmolu and nixfmt in place.
- The dev loop: `nix develop` (its hook points `core.hooksPath` at
  `.githooks` inside a checkout), then `cabal build all --enable-tests`,
  then `cabal test`; `hpack` after a change to `package.yaml`; `hlint app
  src test`; `markdownlint-cli2` for the docs.
- The pre-push hook (`.githooks/pre-push`) runs `scan` (the private-terms
  scan over the working tree and the commits about to leave) and refuses the
  push when it exits nonzero: through `cabal run` inside the dev shell, else
  through `nix run .#agent-session-tools`.
- CI (`.github/workflows/ci.yml`) runs on a push to master and on a pull
  request: `nix flake check -L`, then `scan --profile example` with
  `profiles/example.toml` copied to the profile folder. Master takes no red
  by these checks.

## Short names

A new name is spelled out, except these: `argv`, `cwd`, `pid`, `cli`, `url`,
`http`, `json`, `jsonl`, `toml`, `sha`, `api`, `io`; `pull` (the design's own
type names: `PullRequest`, `PullNumber`); `dir` (the design's keys: `log-dir`,
`projects-dir`, `state dir`); `spec` (the ticket's word for a command's
definition); and the command words `pr`, `ps`, `gh`.

## Language and extensions

`GHC2024`, with four default extensions set once in `package.yaml`:
`DuplicateRecordFields`, `OverloadedRecordDot`, `NoFieldSelectors` and
`OverloadedStrings`. A newtype's accessor is reached as `x.unFoo`. The
warning set is `-Wall`, `-Wcompat`, `-Wincomplete-record-updates`,
`-Wincomplete-uni-patterns`, `-Wredundant-constraints`,
`-Wmissing-export-lists`, `-Wunused-packages` and `-Winvalid-haddock` (with
`-haddock`, so a haddock on a let or where binding is seen); they are errors
in the flake build.
