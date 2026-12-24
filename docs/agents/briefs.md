# Briefs: what starts a builder lane or a reader (read AGENTS.md and docs/agents/process.md first)

A brief is the text a session hands an agent it delegates to; the agent
with its work is a lane. A builder lane gets a build (one ticket's, or
one round's fixes) and edits the tree; a reader gets one row of the
review table and edits nothing. The session that wrote the brief keeps
the decisions, the run notes, the push and the pull request; a lane
commits only as its brief says; the agent returns a report. A brief is
filled from the templates below, never written fresh, so a lane runs the
same way whichever machine and whichever session starts it; a line a
brief leaves out is the line the agent improvises. The cores, the lines
a brief draws from, are the next section; each template takes those that
apply to its kind, in its own order (the Where core's branch, tree state
and `ps` and `gate status` reads are the builder's; a reader has the
snapshot in their place; both have the run notes, where a reader writes
only its report and a lane only its report, its list of fixes and its
logs). Readers run on a model
other than the builder's where the harness offers one (the session
process in `docs/agents/process.md`); the model is set at dispatch, not
written in the brief.

## Every brief

- Where: the checkout's absolute path, the branch and the commit the
  agent starts from (`git rev-parse HEAD` at dispatch, never an earlier
  read), whether the tree is clean (the `git status --short` read: empty,
  or its rows), what already runs there (`agent-session-tools ps` for the
  processes under the checkout, `gate status` for the gates, both read
  from inside the checkout at dispatch), and the run notes' directory,
  which exists with `reports/` and `receipts/` before the launch.
- The law: the files to read whole (a builder: the `ls AGENTS.md
  docs/agents/*.md` list at dispatch; a reader: the document its row
  names, the others as the brief names), never a summary of them, except
  `docs/agents/decisions.md`, read by heading: the entries the brief
  names (the session reads the log for the places the change touches
  before it writes the brief; the pickup row and the grep-the-log
  paragraph of the review table in `docs/agents/process.md` say how).
- The decision text (the review table's decided-scope row's word: the
  texts an implementation is checked against; for a lane, the ticket's
  block, with the design document's section while the command is
  unshipped, quoted into the brief, since the design document itself is
  off-limits to a lane, or the issue's text, and the session's decisions
  on it), quoted verbatim; a reader gets it as a file the session writes
  under the run notes before the dispatch. The decision text wins over
  the brief. Where it is silent, the agent's choice is a default; the
  report lists it in its ledger (one entry per divergence: the claim, the
  receipt, the law cited) and floats it, marked as a question for the
  session, when the build depends on it; a default is never a mandate.
- Editing: the harness's file-editing tools, never sed, a heredoc or a
  script, whatever the harness's own banner prefers (the Git and gates
  law; a script hides the diff and reports success for an edit that does
  not parse, and the tools fail loudly on a stale match).
- The stops: two consecutive tool failures, or any experiment beyond the
  spikes the brief asks for (a spike, the Design law's word: a small
  experiment that proves a mechanism works), end the work with a report;
  the experiment is not run, and the report names it.
- A context-window line: a hook may print a line after a tool call saying
  how much of a context window is left (a CONTEXT FLOOR line); it speaks
  of the asking session's window, not the agent's, and the agent ignores
  it.
- The report: the whole report to one file of the agent's own under the
  run notes, `reports/<round>-<lane>.md` (`<round>` is the review round's
  number, `rr1`, `rr2`, first in the name so a re-pass keeps the previous
  round's reports; `<lane>` is the lane's name: a reader's names its row,
  its file and, in a pair, its reader, `law-process`,
  `readability-briefs-a`, `readability-briefs-b`, a file's part being its
  base name in lower case; a builder's names its work, `build`, or
  `build-<n>` for a second build lane of the run, or `fix`; a build lane,
  before any round, writes `reports/<lane>.md` and its step logs
  `receipts/<lane>-<step>.log`, and a fix lane writes its fixes list to
  `reports/<round>-<lane>-fixes.md`; `<step>` is the command's word:
  `build`, `test`, `hpack`, `hlint`, `markdownlint`, `fmt`), and a return
  of at most twenty lines (the counts, the top items, the file's path),
  since every returned line stays in the asking session's context for the
  rest of the run (the report paragraph of the review table in
  `docs/agents/process.md`). The report ends with one PROTOCOL NOTE line
  when the brief was ambiguous or wrong; silence means it served.
- Nothing internal in a report, as in the tree: no internal hostname,
  company name, repository `owner/name`, check name, bot login, ticket id
  or person, no private path other than the run notes' own, and no line
  of a transcript (the log the harness keeps of a session); a report's
  lines are quoted into pull request bodies and decisions entries.
- Backgrounded commands: when a command the agent backgrounded has written
  its output file, the agent reads it and reports; it never waits on a
  harness notification for work it spawned.

## The builder brief

The template; the slots in angle brackets are the session's at dispatch,
except `<cmd>`, `<step>`, `<log>` and `<gate>`, which the lane fills as it
runs.

```
BUILDER BRIEF - <lane>; checkout <absolute path>, branch <branch>, HEAD
<hash> (the tree: <the `git status --short` read: empty, or its rows>; a
dirty tree at dispatch is the session's to explain, and the lane edits
nothing it did not make; what already runs there: <the
`agent-session-tools ps` and `agent-session-tools gate status` reads, both
from inside the checkout at dispatch>); the run notes <run notes> exist,
with `reports/` and `receipts/`; the gate is `nix flake check -L` through
the gate commands; the dev loop is `nix develop -c cabal build all
--enable-tests`, then `nix develop -c cabal test`; once before the gate,
each to its own log: `nix develop -c hpack` after a change to package.yaml
or a new file under its globs, the `.cabal` diff read; `nix develop -c
hlint app src test`; `nix develop -c markdownlint-cli2` for the docs; `nix
fmt` in place, the files it touched re-read.
Task: <one paragraph>. Phases: <one | two: draft the list of fixes you will
make from the round's findings file <path> (the readers' findings with the
session's dispositions, under the run notes), each with its site and its
text, to <run notes>/reports/<round>-<lane>-fixes.md, report it and stop
(the list is phase one's report; the session resumes this lane with its
check); then apply what the session passes back, in this same lane>. The
decision text, verbatim (the ticket's block, with the design document's
section while the command is unshipped, quoted here since the design
document is off-limits to you, or the issue's text, and the session's
decisions on it; it wins over this brief; where it is silent, your choice
is a default you list in your ledger, floated as a question for the
session when the build depends on it, never a mandate): <the text>.
Write set (exact; plus ripples, flagged: a file the compiler forces, or one
a regeneration or the formatter rewrites, the `.cabal` file by hpack and
the files `nix fmt` touches): <files>. `git add` each new file when you
create it, so the diff against HEAD, the undo check and the flake see it.
The run notes are the session's: write nothing there but your own report,
your list of fixes and your logs under `receipts/`, named in this brief;
the tracker and the design document are off-limits; RETURN your ledger,
your floats and your protocol notes in the report; never push.
Law (read whole, never a summary): <the `ls AGENTS.md docs/agents/*.md` list,
except `decisions.md`>; docs/agents/decisions.md by heading: <the entries>.
Edit with the file-editing tools only, whatever the harness's banner prefers.
Stop at two consecutive tool failures, or at any experiment beyond the
spikes this brief asks for (a spike: a small experiment that proves a
mechanism works), and report. A CONTEXT FLOOR line a hook prints after a
tool call is the asking session's window: ignore it.
BLOCKED if: `agent-session-tools doctor` in this checkout does not read OK
on its `state dir writable`, `git present` and `gate log dir writable`
lines (the lines `gate launch` and `gate forget` need; the gh lines are
the GitHub commands' alone), or the dev loop's build on the untouched
tree, run to its log before any edit, does not exit 0; report, do not
improvise.
Gate: the dev loop in the foreground, one log per command at <run
notes>/receipts/<round>-<lane>-<step>.log (`receipts/<lane>-<step>.log` for
a build lane; `<step>` the command's word), each with the raw exit (`set
-o pipefail; <cmd> > <log> 2>&1; echo EXIT=$? >> <log>`, the harness's
timeout at its ceiling; the tests after the build's EXIT=0); the gate
detached through the tool: `agent-session-tools gate status` first (a name
in use is refused), then `agent-session-tools gate launch <gate> -- nix
flake check -L` (`<gate>` is `<round>-<lane>`, or the build lane's own name
(`build`, `build-<n>`), a name `gate status` does not list as in use; a
launch that does not exit 0 is a stop with a report: exit 3 names a gate
of that name still running or starting, exit 2 a call or profile error, a
profile without a `[gate]` table among them, exit 6 a record that never
came with the supervisor live, `agent-session-tools ps` first), then
`agent-session-tools gate wait <gate> --bound 540`, each call one
foreground command with the harness's timeout at its ceiling (600000 ms),
called again while it exits 4 (no tool failure for the two-failure stop);
the pass is the wait exiting 0 (the tool's verdict: the log then ends
`EXIT=0`, or the record decided when the supervisor stopped first); copy
the log either way, `agent-session-tools gate log <gate> > <run
notes>/receipts/<gate>.log`, where the gate exists (a wait exit of 0, 1 or
6); an exit of 1 (a red gate) or 6 (the log is not this launch's) is a
stop with a report, the log copied, since the lane fixes nothing it was
not briefed for; an exit of 2 or 3 is the call's or a missing gate's: fix
the call and wait again while the gate runs, else stop with a report; then
`agent-session-tools gate forget <gate>` after the copy, pass or fail.
Never stop with the gate still running: wait it out in bounded waits.
Red first: <for a bug fix: the pre-fix red against the current tree, the log
named | none: no bug fix>; for every decision clause (a condition the
decision text decides: a skip's reason, an order, a next command's form):
flip it (the clause inverted or removed), watch the test fail, flip it back
by the reverse edit, checked by `git diff HEAD | md5sum` reading the same
before the flip and after the undo (against HEAD, so an added file and its
later edits count), never `git checkout` over a file carrying your own
uncommitted work; one flip per clause, each run as its own suite run, so a
failure names its clause and a survivor (a flip no test caught) is one
clause's finding; name the clauses flipped and the test that caught each.
Every flip's suite run goes under a bound of your own (`timeout 540` from
coreutils around the suite command, under the harness's ceiling);
`EXIT=124` in the log is the hang's one signal: report it.
Spikes: <none | the experiments this brief asks for>.
Tests: survey `test/AgentSessionTools/Assert.hs` and the assertion forms the
test file you edit already uses, before the first assertion; every assertion
names its claim; list the helpers used. A Haskell line over 120 fails
`ModuleRulesTest` (a test file on its `knownLongLines` list is the exception
until it is clean); 80 ideal, 100 consider; a page has no limit.
Dependencies: a package outside the dev shell is never added: stop and
report it, with the native alternative beside it.
Commits: <gate, then commit: one commit by explicit pathspec, the subject
in Title Case with no ticket id, no attribution line; verify it landed;
never push (the default for a build) | none: the session commits the
lane's diff itself, as for a fix lane whose diff it reads first>.
Nothing internal in your report: no internal hostname, company name,
repository `owner/name`, check name, bot login, ticket id or person, no
private path other than the run notes' own, and no line of a transcript.
Report: every divergence as a ledger entry (claim / receipt / law cited);
every text you minted (a help, a haddock, a page line) quoted; one closing
paragraph on what the decision text under-specified; `git diff --stat
<hash>` (the HEAD above); a command you backgrounded is read from its
output file, never waited on; the whole report to <run
notes>/reports/<round>-<lane>.md (`reports/<lane>.md` for a build lane);
return at most twenty lines. Append a PROTOCOL NOTE line if this brief was
ambiguous or wrong.
```

Each line, with its reason:

- The write set is exact, and a ripple is flagged (a file the compiler
  forces; the `.cabal` file hpack regenerates; the files `nix fmt`
  rewrites), so the session sees the set grow; a lane that edits outside
  its set collides with another lane or with the session's own hand on
  the tree. A new file is added as it is made, since the flake reads
  tracked files; the undo check diffs against HEAD, since a plain `git
  diff` shows an added file's later edits and never the file itself
  (`git diff HEAD --stat` lists an added file; `git diff --stat` does
  not), so the check and the gate see what the lane made.
- A dirty tree at dispatch is the session's to explain, since a lane that
  edits what it did not make folds another's work into its commit; the
  write set and the undo check read the whole tree, so the lane leaves
  the rows it did not make as they are.
- The run notes, the tracker and the design are the session's: a lane
  that writes to them makes a second writer of a record one session
  keeps; the lane's own report, its list of fixes and its logs under
  `receipts/`, named in the brief, are the one exception, and its ledger,
  its floats and its protocol notes reach the run notes through the
  report. The round, or the build lane's own name, rides every path, so a
  later lane writes over nothing of an earlier one's.
- The two phases of a fix lane: the session's check of the list of fixes
  sits between the phases, and the lane that drafted the texts keeps them
  in its context, so no second agent re-types them (the text-finding
  paragraph of the review table in `docs/agents/process.md`).
- BLOCKED lines name the machine facts the lane needs: the three `doctor`
  lines `gate launch` and `gate forget` need (the state dir, git, the
  gate log dir, which needs the profile's `[gate]` table and reads SKIP
  without one), never the gh lines, which only the commands that call
  GitHub need, and a lane never pushes; the untouched tree building to a
  log before the first edit, since a lane that improvises around a broken
  machine builds against a tree nobody verified, and the log is the
  receipt that the red came with the lane's edits or before them.
- The gate runs through the gate commands because `nix flake check -L`
  outruns the harness's foreground ceiling (the Words list: 600 s on one
  command), the supervisor keeps the log whole with its exit, and a
  hand-written wait is the procedure the gate commands exist to retire
  (the theorem's recurrence test); the wait's 540 s bound fits only under
  the harness's timeout at its ceiling (`docs/agents/cli.md`, Waiting);
  the wait's exit is the tool's verdict, so the pass is its 0, with the
  copied log ending `EXIT=0` or, when the supervisor stopped before it
  wrote that line, the record's exit deciding (the log's tail shows
  which: `EXIT=0`, or none), and a log alone passes nothing; a wait exit
  of 6 means the log is another launch's, which the lane cannot mend, and
  1 a red gate, which the lane fixes nothing for, so both are stops with
  the log copied for the session to read; 2 is the call's own error and 3
  a missing gate, so the lane fixes its call while the gate runs, since
  the line's own rule is never to leave a gate running; a launch's 3 names a
  gate still running or starting under that name and its 2 a call or
  profile error (`docs/agents/cli.md`, Exit codes); `ps` and `gate
  status` are read from inside the checkout at dispatch, since both find
  the checkout from the working directory, and `ps` lists the processes
  under it, `gate status` the gates; `gate status` comes before the
  launch, since a name in use is refused, and `gate forget` after the
  copy, pass or fail, so the gate's record does not outlive its use; the
  dev loop's commands fit the ceiling and run in the foreground, each to
  a file under `receipts/` with its raw exit under `set -o pipefail`,
  never cut with `head` while they run (the Git and gates law).
- Red first: a test that never failed proves nothing, so a bug fix shows
  its red (the Tests law) and, as this page's own duty, every decision
  clause is flipped once, the same reason applied to each decision clause
  a build adds (the entry "A session of either queue claims an issue the
  same way, the close checklist reads without the tracker, and the briefs
  have a page" says why the flips are a brief duty); one flip per suite
  run, so a failure names its clause; the undo is the reverse edit, since
  `git checkout` over the file drops the lane's own uncommitted work with
  the flip; the bound is the lane's own, under the harness's ceiling as
  the wait's bound is, so the `EXIT=124` line reaches the log before the
  harness ends the call, and the suite sets no timeout of its own beyond
  the two groups `docs/agents/testing.md` names; every flip runs under
  it, since a foreground run cannot be watched while it runs.
- Spikes: a lane runs only the experiments its brief names, since an
  experiment the session did not ask for is a decision the lane took; a
  brief that asks for none leaves the lane a stop, not a guess.
- Tests: the survey keeps one assertion form per file and names every
  claim (the Tests law); the 120 is what `ModuleRulesTest` checks, the 80
  and 100 the writing law's.
- Dependencies: a package is a flake change the decision text did not
  make, so it is the session's decision, never the lane's.
- One commit by explicit pathspec, the subject in Title Case with no
  ticket id, no attribution line: the Git and gates law and the Output
  law; the lane never pushes, since the push, the pull request and the
  merge are the session's (`docs/agents/process.md`).
- The ledger: a divergence the report does not name is found by a reader
  or never; the closing paragraph on what the decision text
  under-specified is the next brief's amendment.

## The reader brief

The template; one reader per row or per file, as the review table says;
the slots are the session's at dispatch, except `<your dir>` and
`<file>`, which the reader fills.

```
READER BRIEF - <lane> (a reader's lane names its row, its file and, in a
pair, its reader: `law-process`, `readability-briefs-a`); REVIEWED <hash>,
BASE <hash> (`git -C <checkout> merge-base <base branch> <hash>`); read the
snapshot <snapshot>, made by the session under /tmp, never under the run
notes (`mkdir -p <snapshot> && git -C <checkout> archive <hash> | tar -x -C
<snapshot>`; not a checkout; read-only for every reader, so no tree state;
a plain archive under the run notes would be walked by `census scripts`),
never the installed tool and never the checkout, except the read-only
`git -C <checkout>` reads this brief names; the diff is <path>, beside the
snapshot, never inside it (`git diff <base>..<hash>`). Re-pass: <none | for
a round after a fix: the delta <path> (`git diff <the previous round's
hash>..<hash>`) read first, and the previous rounds' dispositions <paths>;
a finding a fix closed is not re-made; one the fix made worse, or new, is
the round's point>. Pin the hash at start and re-verify every citation
before reporting; a run-notes artifact not in git (<the body draft, a
brief, or none>) is pinned by its hash (`md5sum`) at start, and the
session holds edits to it until you return.
READ-ONLY: edit nothing; a probe that would write outside your own dir is
flagged, not run; read-only `gh` reads (`gh api` GETs, `gh issue view`,
`gh issue list`) are in scope beside local git reads; RETURN findings,
never push. Your own dir, <your dir>, is under /tmp, never under the run
notes (`census scripts` walks them, your probe scripts included) and never
inside the snapshot; first,
`mkdir -p <your dir>/config/agent-session-tools/profiles`. A build or a run
for a probe happens in your own copy under it: `cp -r <snapshot> <your
dir>/tree`, then inside the copy `git init -q && git add -A && git -c
user.name=reader -c user.email=reader@example.com commit -qm snapshot` (the
flake reads tracked files) and `git remote add origin
https://github.com/example-org/example-repo` (the origin the example
profile names); your scratch files beside the copy, never inside it. The
binary is built from inside the copy, `nix build -o <your dir>/result`,
never the installed tool; a reader that needs a help text alone builds it
and reads the help there; the profile and `doctor` below are for a run
that writes. Before any run that writes: copy `profiles/example.toml` from
the copy to `<your dir>/config/agent-session-tools/profiles/example.toml`
with its `[gate] log-dir` set to `<your dir>/logs`; every run of the built
binary, `doctor` first, carries `XDG_CONFIG_HOME=<your dir>/config`,
`XDG_STATE_HOME=<your dir>/state` and `--profile example`, from inside the
copy; run `<your dir>/result/bin/agent-session-tools doctor --profile
example` so, first and alone, before any run of yours that writes, and
read its `state dir writable` and `gate log dir writable` lines: the two
dir lines are the receipt that the probes' writes landed under <your
dir>, each printed after its probe wrote there; doctor's own probes are
the writes that come before their receipt (the doctor entry's Doubts),
which is why the variables and the profile's `log-dir` are set before it
and why it runs first; a line naming a dir outside <your dir> means
doctor wrote outside it, and a SKIP that it could not probe: report
either, run nothing else (the Git and gates law: a sandbox proves its
isolation, with a receipt it produced itself, before any command that
writes runs in it); doctor exits 1 there, for its `gh logged in` and
`token readable` lines alone, which read FAIL under the scratch config
and are not the receipt; that exit, like a wait's 4, is not a tool
failure for the two-failure stop.
Seed (the texts you start from), for a law, coherence or adversarial read:
the decision text's FILE <path> (the ticket's block, with the design
document's section while the command is unshipped, or the issue's text,
and the session's decisions on it; the session's, written under the run
notes before the dispatch), whole, never a hand-rolled checklist; <the
builder's report <path>, when a lane built the change> (its ledger is a
claim, never a receipt); for the adversarial read, the whole diff with
the decision text, and no settled list; for a law or coherence read,
settled decisions you do not re-litigate: <the decisions the session has
taken, and the Refused line of the decisions entry the change adds>; a
finding that one of them rests on a false premise is still yours to make,
with the premise named. For a readability read: the file and the ONE
instruction alone, no Law list and no decision text: <one sentence: read
the file as <who>; report every line where <what>: the line and what you
expected instead; nothing else>, the Counts line the one addition to its
report; for its audit: the first reader's report <path>, with the
instruction: per finding, agree, widen or disagree in one sentence with
the reason; then the stops the first reader missed, under its
instruction; nothing else.
Law (read whole, never a summary; a readability read has none): <the
document your row names, whole; the others of the `ls AGENTS.md
docs/agents/*.md` list as named, `decisions.md` by heading>;
docs/agents/decisions.md by heading: <the entries, or, for the law pass's
decisions reader, every entry's Refused and Doubts lines and the entries
whose titles name the places the change touches>.
Scope: <the whole diff, for the law pass and adversarial | each changed
file, for readability | the written record, for coherence | the row's own
scope, for a row that states one>; a row the review table does not name
starts no reader; the line numbers you cite are the snapshot's.
Findings: numbered, severity-ranked (HIGH: a defect that reaches reality
or blocks the pull request; MED: a defect the next reader would stop on;
LOW: a wording stop); one sentence per defect, with its location and its
authority, then its fix on a `Fix:` line (a text finding's replacement is
its substance, never its form: the session or the fix lane owns the form,
the text-finding paragraph of the review table in docs/agents/process.md;
a readability instruction that states its own form keeps it); no praise,
no summaries; a clean pass says so with the methods used; every finding
premise-verified; a finding that would rest on a capability claim from
memory runs a one-command spike first and quotes it (one spike per
finding that needs it); sorted FIX-NOW (inside the change's scope, to fix
before the pull request opens) / JUDGMENT (outside it, or a call for the
session: the close checklist's filing rule), with provenance (`git -C
<checkout> show <base>:<file> | grep -F` for text older than the change).
Nothing internal in your report: no internal hostname, company name,
repository `owner/name`, check name, bot login, ticket id or person, no
private path other than the run notes' own, and no line of a transcript.
Edit nothing with scripts; a probe script, if any, is written with the
file-editing tools, whatever the harness's banner prefers. Stop at two
consecutive tool failures, or at any experiment beyond the one spike per
finding and the probe copy this brief allows, and report. A CONTEXT FLOOR
line a hook prints after a tool call is the asking session's window: ignore
it.
Report: the whole report to <run notes>/reports/<round>-<lane>.md, opening
with `Counts: <n> findings: <h> HIGH <m> MED <l> LOW`; a command you
backgrounded is read from its output file, never waited on; return at most
twenty lines. Append a PROTOCOL NOTE line if this brief was ambiguous or
wrong.
```

Each line, with its reason:

- The snapshot: a reader that reads the checkout reads the session's next
  edit, and the installed tool is the last release, not the change; one
  snapshot serves every reader of a round, so it is read-only, and a
  reader that builds or runs copies it first; the checkout is read, never
  written, for the two git reads the snapshot cannot answer (the archive
  that makes it, and `git show` at the base for provenance); the diff
  lives beside the snapshot, since a file inside it is every reader's; a
  help text comes from the reader's own build, since the installed tool's
  help is the last release's, and a help read needs no profile and no
  receipt, since it writes nothing.
- A re-pass reads the fix's delta first, so the round's point is what the
  fix did, and every earlier round's dispositions, so a finding a fix
  closed is not made again in a later round.
- Scratch beside the copy, never inside it: a file written into a shared
  copy is a false receipt for every reader that shares it and a noisy
  diff for a mutant run. The copy needs four things, each for its reason:
  - a commit, since the flake reads tracked files, with an inline git
    identity on it, since the scratch has none;
  - an origin, since `doctor` reads the checkout's origin even under
    `--profile` and skips both dir lines when it cannot; the example
    profile's own origin, so its profile line reads OK too;
  - a copied profile, since the scratch config holds none, with its
    `log-dir` under the reader's dir, since a gate log lives under the
    profile's `log-dir`, not under an XDG dir;
  - the binary built from inside the copy with its out-link under the
    reader's dir, since `nix build` would otherwise write `result` into
    the copy, and every run from inside the copy with the two variables
    and `--profile example`, since a bare run writes its state and its
    records to the machine's own dirs.

  The scratch XDG dirs and the scratch profile keep the built binary's
  state, its gate records and its gate logs out of the machine's own.
  `doctor`'s own probe writes before its lines print, so its first write
  is the one no receipt precedes (the entry "Doctor's seventh line is the
  gate log dir, skipped without a `[gate]` table" says so in its Doubts);
  the variables and the profile's `log-dir` are set before it so that
  write lands under the reader's dir too, and its two dir lines are the
  receipt for every write after them, which is why `doctor` runs first
  and alone, and a line naming a dir outside the reader's stops the
  probe, since doctor already wrote there (the Git and gates law: a
  sandbox proves its isolation, with a receipt it produced itself, before
  any command that writes runs in it; this is the law met for every write
  after the probe's own). The snapshot and the reader's dir sit under
  /tmp, outside the run notes, since `census scripts` walks every run's
  notes: it passes over a checkout, but a plain archive (the snapshot)
  and a reader's probe scripts there would be counted as the run's own.
- The hash pin: the tree moves under a reader (a fix lane lands, the
  session's hand applies a text finding), so a citation is re-verified
  against the pinned hash before it is reported, and a run-notes artifact,
  which has no commit, is pinned by its own hash.
- The seed is the decision text's file, never a hand-rolled checklist: a
  checklist is the session's reading of the decision text, and the reader
  is there to read the decision text itself; the session writes the file
  before the dispatch, so every reader of a round reads one text. The
  adversarial reader gets the diff and the decision text and no settled
  list, since its job is to doubt every premise, the settled ones
  included. A readability reader's seed is its file and its one
  instruction alone, since its stops are a cold reader's, which the law
  and the decisions would warm; its Counts line is the one addition, so
  the session counts every report the same way. The settled list: a
  round that re-litigates a decision spends the round; the false-premise
  exception keeps a wrong decision reachable, since a decision rests on
  facts a reader can check.
- The scope follows the review table's row, since a row reads what it can
  break: a law reader its document whole with the diff, coherence the
  written record, readability each changed file, adversarial the whole
  diff; the rows the table gives no reader of their own (the shape check,
  decided scope, compile the samples, test honesty, the coinage report,
  architecture conformance, the miss loop) are the session's own reads,
  and coherence,
  whose row names its record and not its reader, starts one as the law
  pass does, since a contradiction between two pages is what a cold read
  finds.
- The findings form: one sentence per defect, each with its authority
  (a law, an entry, a page line) and its fix on its own line, so the
  session dispositions each finding as one row of the round's notes;
  FIX-NOW against JUDGMENT with provenance, so a finding against text
  older than the change goes to the close checklist's filing rule, not to
  the fix lane; the grades are named, so two readers' counts mean one
  thing.
- The readability pair, in a ticket run: the first reader gets the file
  and ONE instruction (its Seed slot); the second reads the first's report
  (its Seed slot) with the file and says agree, widen or disagree per
  finding, then adds the stops the first missed; then each stops, the
  first after its stops, the second after its verdicts and the stops the
  first missed, each under its own report name. A sweep run has no second
  reader (the review table's sweep column).
- A reader never edits: its findings are reasons handed to the session,
  which decides what to do with each (the review table's law-pass row).
