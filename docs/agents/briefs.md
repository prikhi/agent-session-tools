# Briefs: what starts a builder lane or a reader (read AGENTS.md and docs/agents/process.md first)

A brief is the text a session hands an agent it delegates to; the agent
with its work is a lane. A builder lane gets a build (one ticket's, or
one round's fixes) and edits the tree; a reader gets one row of the
review table and edits nothing. The session that wrote the brief keeps
the decisions, the run notes, the push and the pull request; a builder
lane commits only as its brief says; the agent returns a report. A brief
is filled from the templates below, never written fresh, so a lane runs
the same way whichever machine and whichever session starts it; a line a
brief leaves out is the line the agent improvises. A brief is one file,
holding every slot, under the run notes, `briefs/<round>-<lane>.md`; the
dispatch message names the file and nothing more, so the record shows
what each agent was told, which a brief split between a shared file and
a message cannot. A round's files may be generated from one filled
template per review row by a script under the run notes (the Git and
gates law's edit rule, the edit tools and never a script, covers the
tree, not the run notes): one template for the law readers, whose Law
slot names each reader's document; one for the readability pair's
first readers; one for adversarial; one for coherence; and one for the
pair's second readers, whose Seed is their own, each such file
generated once its first reader's report exists, since that report's
path and md5 are its slots. The script writes each lane's own slots
(`<lane>`, the report path, and the values of the Seed, Law and Scope
slots for that lane: the document, the file or group, the first
reader's report and instruction, the reads), each file still holding
every slot (the files are the record, the script is not), and a
builder lane's brief may be made the same way. Before the dispatch the
session reads every generated file for an unfilled slot, for a
misfilled one and, by a grep kept under the run notes beside the
script, for a value the earlier rounds' brief files under `briefs/`
hold (a number, a hash, a path, a time, a count: one round's briefs
carried the previous round's diff line count), run over every slot but
the ones the agent fills itself (each template's preface names them).
Two hits are expected and no misfill: the BASE hash, which equals the
previous round's unless the base was merged into the change since;
and, in the Re-pass slot, the previous round's hash and the earlier
rounds' report and dispositions paths, which that slot names by
design, where the slot's delta path, the end of its diff range and its
line count are this round's and are read as any slot is. Any other
hit, the md5 list's among them (every md5 there is read at this
dispatch), is fixed in that file with the edit tools, this page's own
rule for a checked file, and the file read again before the dispatch;
a fix lane's brief is its own file, never a pointer at the build
lane's for a slot. The names:
`<round>` is `rr` followed by the review
round's number, `rr1`, `rr2`, or `rd` for a feature issue's design round,
before round one; a build lane's brief, before round one (and after a
design round, where one ran), is
`briefs/<lane>.md`; a lane started again from one consolidated brief
(one brief holding every change to the lane's decision text so far)
carries `-2` on every name of its own, its brief
`briefs/<round>-<lane>-2.md`, a build lane's `briefs/<lane>-2.md`, the
stopped lane's brief kept beside it, and `-3` for a third start; a lane
or a reader lost to a compaction (the context floor row of
`docs/agents/process.md`) is started again the same way, from its brief
copied to the `-2` name with every name of its own renamed in the copy,
a consolidated brief only where its decision text changed while it
ran. How the
session runs a lane
(the launch receipt, the restart from one consolidated brief after a
second change of its decision text, the agents a stopped lane leaves)
is the session process in `docs/agents/process.md`, not this
page. The cores, the lines a brief draws from, are the next section;
each template takes those that apply to its kind, in its own order (the
Where core's branch, tree state and `ps` and `gate status` reads are the
builder's; a reader has the snapshot in their place; both have the run
notes, where a reader writes only its report and a builder lane only its
report, its list of fixes and its logs). Readers run on a model other
than the builder's where the harness offers one (the session process in
`docs/agents/process.md`); the model is set at dispatch, not written in
the brief.

## Every brief

- Where: the checkout's absolute path, the branch and the commit the
  agent starts from (`git rev-parse HEAD` at dispatch, never an earlier
  read), whether the tree is clean (the `git status --short` read: empty,
  or its rows), what already runs there (`agent-session-tools ps` for the
  processes under the checkout, `gate status` for the gates, both read
  from inside the checkout at dispatch), and the run notes' directory,
  which exists with `briefs/`, `reports/` and `receipts/` before the
  launch.
- The law: the files to read whole (a builder: `AGENTS.md` and the
  documents its Read-first table's paths column names for the write
  set's paths, listed in the brief at dispatch; a reader: the document
  its row names, the others as the brief names), never a summary of them, except
  `docs/agents/decisions.md`, read by heading: the entries the brief
  names (the session reads the log for the places the change touches
  before it writes the brief; the pickup row and the grep-the-log
  paragraph of the review table in `docs/agents/process.md` say how). A
  builder lane may be a fork of the session (the harness's agent started
  with the session's own context, so it holds what the session read in
  this session), never in a session's second run, whose lanes are fresh
  agents (the row one run per session of `docs/agents/process.md`: a fork would
  carry the first run's context); a fork's brief says so in its Law slot and names the
  commit the session's reads of the list were at: the fork holds those
  reads and re-reads whole each file of the list that `git diff
  --name-only <commit>..HEAD -- AGENTS.md docs/agents/` names (the
  commits since) and each that `git status --short` lists under
  `AGENTS.md` or `docs/agents/` (the session's uncommitted edits); the
  list is the Read-first table's for the write set, never `ls`. A reader
  is never a fork, since the law-pass row wants a reader with no context
  of the change, on a model other than the builder's.
- The decision text (the review table's decided-scope row's word: the
  texts an implementation is checked against; for a lane, the ticket's
  block, with the design document's section while the command is
  unshipped, or a shipped command's block with the tree's record, or,
  for a `Sweep:` issue, its lines, or, for any other issue, the decision
  text the session writes at pickup, which is the design, the issue
  cited in it by number as its reason, and the session's decisions on
  it; the decided-scope row is the one list of these sources),
  quoted verbatim into the brief when the design document is among its
  sources, since a lane never opens the design document; a decision text
  with no such source (an issue's decision text, a shipped command's
  block, with the session's decisions on it) may be a file under the run notes, the
  brief naming its path and its md5, which keeps one text for every lane
  and reader of a round and the brief short; a reader gets it as a file
  the session writes under the run notes before the dispatch. The
  decision text wins over the brief. Where it is silent, the agent's
  choice is a default; the report lists it in its ledger (one entry per
  divergence: the claim, the receipt, the law cited) and floats it, marked
  as a question for the session, when the build depends on it; a default
  is never a mandate.
- Editing: the harness's file-editing tools, never sed, a heredoc or a
  script, whatever the harness's own banner prefers (the Git and gates
  law; a script hides the diff and reports success for an edit that does
  not parse, and the tools fail loudly on a stale match).
- The stops: two consecutive tool failures, or any experiment beyond the
  spikes the brief asks for (a spike, the Design law's word: a small
  experiment that proves a mechanism works), end the work with a report;
  the experiment is not run, and the report names it.
- A CONTEXT FLOOR line: the harness, or a hook of the owner's, may print a
  line after a tool call saying how much of the context the harness gives
  a session is left; it speaks of the asking session's context, not the
  agent's, and the agent ignores it.
- The report: the whole report to one file of the agent's own under the
  run notes, `reports/<round>-<lane>.md` (`<round>` as above, first in the
  name so a re-pass keeps the previous round's reports; `<lane>` is the
  lane's name: a reader's names its row, its file or its file group (the
  readability row's, when the change touches more than ten files) and, in
  a pair, its reader, `law-process`, `readability-briefs-a`,
  `readability-briefs-b`, `readability-pages-a`, a file's part being its
  base name without its extension, in lower case, and a group's the name
  the session gives the group in its brief, repeated in the pull request
  body's readability cell at the close; a builder's names its work,
  `build`, or `build-b` for a second build lane of the run, or `fix`; a
  lane started again from one consolidated brief has `<lane>-2` as its
  lane name in every name and path of its own, the brief, the report, a
  fix lane's list, the step logs and the gate, `<lane>-3` for a third
  start, so `build-2` is a restarted build lane; a build lane, before
  round one (after a design round, where one ran), writes
  `reports/<lane>.md` and its step logs
  `receipts/<lane>-<step>.log`, and a fix lane writes its list of fixes
  to `reports/<round>-<lane>-fixes.md`, its fixes followed by its `Not
  fixed` section and its `Questions` section (the fixes whose substance
  the round's dispositions leave open, each a question for the session);
  `<step>` is the command's word: `build`, `test`, `hpack`, `hlint`,
  `markdownlint`, `fmt`, with `-mend` after it for a mend's run of the
  step, and with `-resumed` before `.log` or before `-mend` for the run
  of a lane the session resumes after a stop (the builder template's
  Commits line: a lane stopped mid-work by the harness's cap or a crash;
  a fix lane in its second phase is no such lane and keeps its names)
  (`<step>-resumed.log`, `<step>-resumed-mend.log`; `-resumed-2` in the
  place of `-resumed` on a second resume, `-resumed-3` after), as such a
  lane's gate logs carry it (`<gate>-resumed.log`,
  `<gate>-resumed-red.log`, `<gate>-resumed-2.log`), so nothing a
  resumed lane writes writes over its stopped self's, whose logs on a
  second resume carry `-resumed` already), and a return of at most
  twenty lines (the
  counts, the top items, the file's path), since every returned line
  stays in the asking session's context for the rest of the run (the
  report paragraph of the review table in `docs/agents/process.md`). When
  the harness refuses the write of the report or the list, the agent
  hands the whole text back inline in its return, under a line `=====
  FULL REPORT =====`, in place of the twenty lines, and the session saves
  that text at once to the path the agent was told to write: the list to
  `reports/<round>-<lane>-fixes.md`, the report to
  `reports/<round>-<lane>.md`. The report ends with one
  PROTOCOL NOTE line when the brief was ambiguous or wrong; silence means
  it served.
- Nothing internal in a report, as in the tree: no internal hostname,
  company name, repository `owner/name`, check name, bot login, ticket id
  or person, no private path other than the run notes' own, and no line
  of a transcript (the log the harness keeps of a session); a report's
  lines are quoted into pull request bodies and decisions entries.
- Backgrounded commands: when a command the agent backgrounded has written
  its output file, the agent reads it and reports; it never waits on a
  harness notification for work it spawned, and a notice the harness
  prints against polling concerns that notification, never the agent's
  read of its own output file, which this bullet allows. A wait the
  harness moves to the background on its own is read the same way: the
  wait prints once, at its end (`gate wait` prints its report after the
  wait), so the file holds nothing of it until then; then the wait's own
  verdict is the file's FIRST line (the log's tail and a `next:` line
  follow it; an exit of 2, 3 or 6 prints a stop line in its place), and
  the file's LAST line, once the wait has ended, is the harness's own
  `[exited with code N]`, which gives the exit outright (0, 1 or 4; 2, 3
  or 6 with the stop line first): one run's observation of this harness,
  of a command backgrounded on purpose, not yet of a wait the harness
  moved; the agent polls the file for that last line under the wait's
  bound plus a minute (the builder template's gate line) and reads the
  exit there and the verdict on the first line; at the bound with the
  first line alone, the first line is the verdict; with neither line, the
  agent stops with a report; a tail line of the wait's own (`EXIT=`,
  `next:`) is never read as the verdict.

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
with `briefs/`, `reports/` and `receipts/`; the gate is `nix flake check
-L` through the gate commands; the dev loop is `nix develop -c cabal build
all --enable-tests`, then `nix develop -c cabal test`; before the gate,
each to its own log: you run `nix develop -c hpack` before `nix fmt` and
before the gate whenever you changed `package.yaml` or added, removed or
renamed a file under its globs (fourmolu reads a
module's extensions from its component, so `nix fmt` refuses a module
hpack has not seen, and a removed or renamed module leaves its line in
the `.cabal` file stale), the `.cabal` diff read each time; `nix
develop -c hlint app src test`; `nix develop -c markdownlint-cli2` for
the docs; `nix fmt` in place, the files it touched re-read.
Task: <one paragraph>. Phases: <one | two: draft the list of fixes you will
make from the round's findings file <path> (the readers' findings with the
session's dispositions, under the run notes), each with its site and its
text, then a `Not fixed` section (one line per finding you leave, with
why) and a `Questions` section (each fix whose substance the dispositions
leave open), to <run notes>/reports/<round>-<lane>-fixes.md (or, when
the harness refuses that write, inline under the Report line's `=====
FULL REPORT =====`), report it and stop (the list is phase one's report;
the session continues this lane into its second phase with its check:
the same dispatch, no `-resumed` on any name of yours); then apply what
the session passes back, in this same lane, re-reading each file of your
write set before its first edit, since the hand-back between phases
resets the harness's record of which files this lane has read, which its
edit tool checks>.
The decision text (the ticket's block, with the design document's section
while the command is unshipped, quoted here since the design document is
off-limits to you, and the session's decisions on it; or, when the design
document is not among its sources, the path and md5 of its file under the
run notes, the session's decisions in that file with the text, never
split; it wins over this brief; where it is silent, your choice is a
default you list in your ledger, floated as a question for the session
when the build depends on it, never a mandate): <the text, verbatim | the
path and md5 of the file under the run notes that holds the text and the
session's decisions on it>.
Write set (exact; plus ripples, flagged: a file the compiler forces, or one
a regeneration or the formatter rewrites, the `.cabal` file by hpack and
the files `nix fmt` touches): <files>. `git add` each new file when you
create it, so the diff against HEAD, the undo check and the flake see it.
The run notes are the session's: write nothing there but your own report,
your list of fixes and your logs under `receipts/`, named in this brief;
the tracker and the design document are off-limits; RETURN your ledger,
your floats and your protocol notes in the report; never push.
Law (read whole, never a summary): <`AGENTS.md` and the documents its
Read-first table's paths column names for the write set, listed here,
except `decisions.md` | this lane is a fork of the session (never in a
session's second run), whose reads of that list whole at <commit> it
holds; it re-reads whole each file of the
list the commits since <commit> changed and each one `git status --short`
lists under `AGENTS.md` or `docs/agents/`>;
docs/agents/decisions.md by heading: <the entries>.
Edit with the file-editing tools only, whatever the harness's banner prefers.
Stop at two consecutive tool failures, or at any experiment beyond the
spikes this brief asks for (a spike: a small experiment that proves a
mechanism works), and report. A CONTEXT FLOOR line the harness or a hook
prints after a tool call speaks of the asking session's context: ignore
it.
BLOCKED if: `agent-session-tools doctor` in this checkout does not read OK
on its `state dir writable`, `git present` and `gate log dir writable`
lines (the lines `gate launch` and `gate forget` need; the gh lines are
the GitHub commands' alone), or the dev loop's build on the untouched
tree, run to its log before any edit, does not exit 0; report, do not
improvise.
Gate: the dev loop in the foreground, one log per command at <run
notes>/receipts/<round>-<lane>-<step>.log (`receipts/<lane>-<step>.log` for
a build lane; `<step>` the command's word; a lane the session resumes
after a stop writes `-resumed` before `.log`, `-resumed-2` on a second
resume), each with the raw exit (`set
-o pipefail; <cmd> > <log> 2>&1; echo EXIT=$? >> <log>`, the harness's
timeout at its ceiling; the tests after the build's EXIT=0); the gate
detached through the tool: `agent-session-tools gate status` first (a name
in use is refused), then `agent-session-tools gate launch <gate> -- nix
flake check -L` (`<gate>` is `<round>-<lane>`, or the build lane's own name
(`build`, `build-b`), a restarted lane's with its `-2`, a name `gate
status` does not list as in use; a launch that does not exit 0 is a stop
with a report: exit 3 names a gate of that name still running or
starting, exit 2 a call or profile error, a profile without a `[gate]`
table among them, exit 6 a record that never came with the supervisor
live, `agent-session-tools ps` first), then `agent-session-tools gate wait
<gate> --bound 540`, each call one foreground command with the harness's
timeout at its ceiling (600000 ms), called again while it exits 4 (no
tool failure for the two-failure stop; when the harness moves the wait to
the background anyway, the wait's verdict is its output file's FIRST
line, the log's tail and a `next:` line after it, a stop line in its
place on an exit of 2, 3 or 6, and the file's LAST line, once the wait
has ended, is the harness's own `[exited with code N]`, one run's
observation of this harness: poll the file for that last line every
`[gate] poll-seconds` of the profile in use (the tool's own interval
between its reads of the record, 15 s in the example profile; the wait
prints once, at its end, so the poll reads the harness's exit line, and a
shorter poll buys only tool calls in your context), from the wait's start
up to the wait's bound plus a minute, read N as the exit you would have
read (0, 1 or 4; 2, 3 or 6 with the stop line first) and the first line
as the verdict, never a tail line of the wait's own (`EXIT=`, `next:`);
at the bound with the first line alone, read it as the verdict; call
`gate wait` again the same way on a 4, and stop with a report when the
wait's bound plus a minute passes with neither line);
the pass is the wait exiting 0 (the tool's verdict: the log then ends
`EXIT=0`, or the record decided when the supervisor stopped first); copy
the log, `agent-session-tools gate log <gate> > <log>`, where the gate
exists (a wait exit of 0, 1 or 6): to `<run
notes>/receipts/<gate>-red.log` when the red is the lane's own and about
to be mended, as the next clause sets out, else to `<run
notes>/receipts/<gate>.log` (the copies of a lane the session resumes
after a stop carry `-resumed`: `receipts/<gate>-resumed-red.log`,
`receipts/<gate>-resumed.log`; `-resumed-2` on a second resume); an
exit of 1 (a red gate) is the lane's to mend when every line, test and
file its failing checks name is one this lane wrote or changed since
its dispatch (the lines a fix lane wrote in either of its phases; the
work of a lane resumed after a stop before it stopped, which is its
own), once per lane dispatch (a lane the session resumes after a stop
is a new dispatch and gets a mend of its own, whatever its stopped self
made; a lane restarted under `-2` is a new dispatch too): after the
copy to `-red.log`, `agent-session-tools gate forget <gate>`, make the
mend, run the whole loop again (`hpack` where due, the build, the
tests, `hlint`, `markdownlint`, `nix fmt` with its re-read), each to a
log with `-mend` after the step's word
(`receipts/<round>-<lane>-<step>-mend.log`;
`receipts/<lane>-<step>-mend.log` for a build lane;
`receipts/<round>-<lane>-<step>-resumed-mend.log` for a resumed round
lane and `receipts/<lane>-<step>-resumed-mend.log` for a resumed build
lane), then launch the gate again under the same name and wait it the
same way, the mend an entry in your ledger (the red, the line, the
edit); a red of any step of the mend's loop (its `-mend` log the
receipt, nothing copied), a red on the mend's gate, a red elsewhere (a
failing check that names a line, a test or a file this lane did not
write or change, one that names such a line beside one of the lane's
included), or an exit of 6 (the log is not this launch's) is a stop
with a report, the gate's log copied where a gate ran, since the lane
fixes nothing it was not briefed for; `gate wait`'s exit of 2 or 3 is
the call's or a missing gate's: fix the call and wait again while the
gate runs (a 3 after a mistyped name: the gate runs under its real
name), else stop with a report; then `agent-session-tools gate forget
<gate>` after the copy, pass or fail.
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
lane's diff itself, as for a fix lane whose diff it reads first>; a
builder lane the session resumes after it stopped mid-work (the
harness's cap, a crash; a lane the session resumes after a stop is this
page's term for it, which a fix lane in its second phase is not) reads
`gate status` first and finds there the gate its stopped self launched,
waits it out in bounded waits, copies its log to
`receipts/<gate>-stopped.log` (`receipts/<gate>-stopped-2.log` on a
second resume), then forgets it (`gate forget`), before its own gate,
and never reads it as a verdict on the finished work; every log of its
own carries `-resumed` before its suffix (its step logs, its gate's log
at `receipts/<gate>-resumed.log`, its red log and its mend logs;
`-resumed-2` on a second resume, `-resumed-3` after), so nothing it
writes writes over its stopped self's; then it finishes the work its
brief gave it, then gates (once, or twice when it mends: the red gate
and the one after the mend) and commits once, where this line lets it
commit at all; a red on the resumed lane's own gate is a stop under
the Gate line, its one mend aside (a line its stopped self wrote is a
line it wrote; a resumed lane is a new dispatch, so it has a mend of
its own whatever its stopped self made).
Nothing internal in your report: no internal hostname, company name,
repository `owner/name`, check name, bot login, ticket id or person, no
private path other than the run notes' own, and no line of a transcript.
Report: every divergence as a ledger entry (claim / receipt / law cited);
every text you minted (a help, a haddock, a page line) quoted; one closing
paragraph on what the decision text under-specified; `git diff --stat
<hash>` (the HEAD above); a command you backgrounded is read from its
output file, never waited on; the whole report to <run
notes>/reports/<round>-<lane>.md (`reports/<lane>.md` for a build lane),
or, when the harness refuses that write, the whole text inline in your
return under a line `===== FULL REPORT =====`, in place of the twenty
lines; else return at most twenty lines. Append a PROTOCOL NOTE line if
this brief was ambiguous or wrong.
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
  report. The round, or the build lane's own name, rides every path, and
  a restarted lane's `-2` rides every name of its own, its gate's
  included, so a later lane writes over nothing of an earlier one's; a
  restart under the stopped lane's own names would write over its record,
  and its gate name may still be in use (A lane the session restarts, in
  `docs/agents/process.md`).
- The inline hand-back of a report the harness refuses to write: in one
  run of this repository's own review the harness's permission classifier
  refused two writes under `reports/`, and the report's text must reach
  the run notes, since a text that lives in the session's context alone
  ends with the run; so the agent hands the whole text back under `=====
  FULL REPORT =====` in place of the twenty lines, the whole text then
  entering the session's context once, and the session saves it at once
  to the path the agent was told to write, the list's own (`-fixes.md`)
  or the report's (the Every brief core).
- The lane runs `hpack` before `nix fmt` and before the gate whenever it
  changed `package.yaml` or added, removed or renamed a file under its
  globs, since fourmolu reads a module's
  extensions from its component, so `nix fmt` refuses a module `hpack`
  has not listed in the `.cabal` file, and the gate's hpack check fails
  on a stale one, a module removed or renamed leaving its own line stale
  (one lane's spike: a module removed and `hpack` run changed the
  `.cabal` file by that one line); the `.cabal` diff is read each time,
  since a regeneration is verified by a diff of the artifact (the Git
  and gates law).
- The two phases of a fix lane: the session's check of the list of fixes
  sits between the phases, and the lane that drafted the texts keeps them
  in its context, so no second agent re-types them (the text-finding
  paragraph of the review table in `docs/agents/process.md`); the list
  holds the findings the lane leaves, each with why, since the close
  files what no lane fixed and reads that section for it, and the fixes
  whose substance the dispositions leave open as questions, so the
  session rules on them in its check and the lane applies no guess; the
  lane, in its second phase, re-reads each file of its write set before
  its first edit, since the hand-back between phases resets the harness's record of which
  files the lane has read, which its edit tool checks (observed in a fix
  lane of this repository's own review: its first edits after the
  hand-back were refused as edits of unread files; its report under that
  run's notes).
- The decision text's two arms: a text from the design document is quoted
  into the brief, since a lane never opens the design document and the
  brief is then the lane's one text; any other text (an issue's decision
  text, a shipped command's block, with the session's decisions on it) may be a file under
  the run notes, named by its path and its md5, so every lane and reader
  of a round reads one text and the brief stays short, and the session's
  decisions sit in the file with the text, since a text split between a
  file and a brief is two texts to check against; a reader always gets a
  file, since the session writes it before the dispatch.
- A fork's Law arm names the commit the session's reads were at, since a
  fork holds those reads and must re-read what moved since; `git diff
  --name-only` over the list from that commit names the files the commits
  since moved, and `git status --short` under `AGENTS.md` and
  `docs/agents/` names the ones the session's own uncommitted edits
  moved, which no commit range shows (a text pass applied by hand and not
  yet committed); each is re-read whole, since the slot's own rule is
  whole, never a summary; a fork is never a second run's lane, since it
  carries the session's context, which in a second run is the first
  run's (the row one run per session of `docs/agents/process.md`).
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
  of 6 means the log is another launch's, which the lane cannot mend, so
  it is a stop with the log copied for the session to read; 1 is a red
  gate, and the red's place decides: a red whose failing checks name
  nothing but lines, tests and files the lane wrote or changed since
  its dispatch is a defect in the lane's own work, which the lane can
  see (the log names a check, a test or a file, which the lane reads
  against its own diff), so the lane mends it once per dispatch, while
  a red elsewhere, or one that names a line, a test or a file of the
  lane's beside one not the lane's, is a defect it was not briefed for
  (an existing test the lane never touched is another's even where the
  lane's edit looks like the cause: the BLOCKED line's baseline builds
  the untouched tree and runs no test, so no receipt shows that test
  green before the edit, and a red the lane cannot tie to its own lines
  by a receipt is not its own), and a red of any step of the mend's
  loop, a second red on the
  gate, or one its mend caused, is a lane that cannot see its own
  defect, so each of those is a stop, the gate's log copied where a
  gate ran and a step's `-mend` log its own receipt; the first red's
  log goes to a path of its own, `receipts/<gate>-red.log`, since the
  second gate's copy under `receipts/<gate>.log` would write over it
  (two `>` writes to one path keep the second, one reader's spike,
  below), the gate is forgotten before the second launch, since `gate
  launch` refuses a name in use, and the second launch keeps the name,
  since `-2` on a lane's name is a restarted lane's, which is why the
  mend's logs carry `-mend` after the step's word and not `-2`; the
  whole loop runs again before the second gate, to logs of their own,
  since the red came after their green, the mend's files have not been
  through them, and a format or lint red is mended through those
  commands, so a red of any of them in the mend is the stop; the mend
  is a ledger entry, since a divergence the report does not name is
  found by a reader or never; 2 is the call's own error and 3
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
- A wait the harness backgrounds anyway: the wait prints its verdict
  first, as every command does (`docs/agents/cli.md`, Output and
  messages), and once, at its end, so the file holds nothing of the wait
  until then; the harness closes the output file with its own
  `[exited with code N]` line (one lane's spike under this harness, of a
  command it backgrounded on purpose: a stop line, its `next:` line, a
  blank line, then `[exited with code 3]`; a wait the harness moved on
  its own has not shown the line yet, which is why the first line alone
  is read as the verdict at the bound and the lane stops only with
  neither line), so the lane polls the file for that last line, from the
  wait's start to the wait's bound plus a minute, since the exit is read
  there outright, where the words of a stop line cannot tell 2 from 3
  from 6, and the first line is the verdict; the poll is the profile's
  `[gate] poll-seconds`, the tool's own interval between its reads of the
  record, since the wait prints once and the poll reads the harness's
  exit line, so a shorter poll buys only tool calls in the lane's
  context; the minute covers a wait that ends at its bound and writes
  late; the poll is a read of the lane's own output file, which the
  Backgrounded commands core allows, and the harness's notice against
  polling concerns its notification, which a lane never waits on.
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
- A resumed builder lane finishes its work before it gates and commits,
  since the gate reads every tracked file as it is on disk (the flake's
  source), so a gate over a half-done tree reads the unfinished edits as
  its own red, and the Commits line gives a lane one commit, which the
  session's record reads as the lane's one diff; the lines its stopped
  self wrote are its own, since the resumed lane keeps its name, its
  write set and its ledger, so a red on them is inside its brief, and
  its one mend is its own, the stopped self's not counted against it,
  since the mend is the Gate line's per dispatch and a resumed lane is a
  new dispatch: the stopped self's mend gate, where one ran, was never
  read as a verdict on the finished work, so what it judged was a
  half-done tree. The rule's
  cost, accepted: a resumed lane that goes on without committing the work
  it finished loses that work when the session restarts it, since the
  restart's discard (after the decision text's second change: A lane the
  session restarts, in `docs/agents/process.md`) reads the tree, not the
  lane's memory, and the session audits none of a stopped lane's
  uncommitted diff; that cost is the one conduct item 10 of the entry
  "The re-pass's rows and cap, the readability grain, one brief file per
  lane, the session's lane duties and the context floor land on the
  pages, from the first issue run" names for committing finished work by
  pathspec before going on, which this page does not take. The stopped
  lane's gate is found by `gate status`, waited out and forgotten first,
  since `gate launch` refuses a name in use, its supervisor goes on
  reading the tree, and its verdict is the half-done tree's, never the
  finished work's; its log goes to a path of its own,
  `receipts/<gate>-stopped.log`, and every log the resumed lane writes
  carries `-resumed` before its suffix, since the resumed lane keeps its
  name and a copy under its stopped self's path would write over it
  (one reader's spike: two `>` writes to one path keep the second), and
  `-resumed-2` on a second resume, since the second resume's stopped
  self is the first resume, whose logs carry `-resumed` already.
- The ledger: a divergence the report does not name is found by a reader
  or never; the closing paragraph on what the decision text
  under-specified is the next brief's amendment.

## The reader brief

The template; one reader per row or per file, as the review table says;
the slots are the session's at dispatch, except `<file>` and the Counts
line's `<n>`, `<h>`, `<m>` and `<l>`, which the reader fills, and the
empty file `<your dir>/empty`, which the reader makes first (a file, not
a slot: `<your dir>` is the session's).

The design-round arm (a feature issue's round before its build, the
Review table section of `docs/agents/process.md`): the template is filled
as for round one, with these values, each slot still filled:

- `<round>` is `rd`; REVIEWED and BASE are both the commit the build will
  start from, and the merge-base command beside BASE and the `git diff`
  command beside the diff slot are deleted from the filled brief, since
  no diff exists;
- the diff slot is `none: a design round, no diff`; the Re-pass slot is
  `none`; the run-notes artifacts are the decision text's file, pinned by
  its md5 as any run-notes artifact is;
- in the Seed slot, the builder's report is `none: nothing is built
  yet`, the adversarial read's "the whole diff with the decision text"
  reads `the decision text alone`, and the settled-decisions slot is
  `none: this round reviews the session's decisions`, since the decision
  text is under review and no entry exists yet;
- the Law slot names, as in round one, the document a law reader holds
  the decision text against, and, for the coherence reader, the pages
  (`AGENTS.md`, `docs/agents/`); in the law pass's decisions reader's
  fixed paragraph after the slot, "one of the diff's paths or one of the
  identifiers and key words the diff changes" reads `one of the paths,
  identifiers and key words the decision text names`, and "picked by you
  from the diff" reads `picked by you from the decision text`, and the
  rest of that paragraph stays as it is;
- the Scope slot is `the decision text <path>, whole, for a design
  round`; the fixed sentence after the slot, "the line numbers you cite
  are the snapshot's", reads `the line numbers you cite are the decision
  text's for the decision text and the snapshot's for a page`; the
  adversarial reader's Scope adds `argue for the null (do nothing, or use
  what exists: a command, a flag, a profile key or a page the tree has)
  with receipts; apply the theorem's three tests to the design with
  receipts, a failed test being a finding; and check that the design
  covers the whole of the filer's ask less the parts a re-scope the
  decision text records leaves out, each part held against one of the
  three grounds of An issue's design, part 3, in docs/agents/process.md`,
  and names no read, since nothing
  is built yet, so no fallback probe runs.

```
READER BRIEF - <lane> (a reader's lane names its row, its file or its file
group and, in a pair, its reader: `law-process`, `readability-briefs-a`);
REVIEWED <hash>, BASE <hash> (`git -C <checkout> merge-base <base branch>
<hash>`); read the snapshot <snapshot>, made by the session under /tmp,
never under the run notes (`mkdir -p <snapshot> && git -C <checkout>
archive <hash> | tar -x -C <snapshot>`; not a checkout; read-only for
every reader, so no tree state;
a plain archive under the run notes would be walked by `census scripts`),
never the installed tool and never the checkout, except the read-only
`git -C <checkout>` reads this brief names; the diff is <path>, beside the
snapshot, never inside it (`git diff <base>..<hash>`). Re-pass: <none | for
a round after a fix: the delta <path> (`git diff <the previous round's
hash>..<hash>`) read first, the previous rounds' dispositions <paths> and
the previous rounds' reports of your document or file <paths>, whatever
their lane names; a finding a fix closed
is not re-made; one the fix made worse, one closed on a false premise
(the premise named), or a new one, is the round's point>. Pin the hash at
start and re-verify every citation before reporting; every run-notes
artifact this brief names that is not in git (<each one's path and the
md5 the session read at dispatch: the decision text's file, the previous
rounds' dispositions files, the body draft, another lane's brief or
report; or none>) is checked against that md5 (`md5sum`) at your start,
a mismatch a stop with a report, and the session holds edits to it until
you return.
READ-ONLY: edit nothing; a probe that would write outside your own dir is
flagged, not run; read-only `gh` reads (`gh api` GETs, `gh issue view`,
`gh issue list`, `gh pr list`) are in scope beside local git reads;
RETURN findings, never push. Your own dir, <your dir>, is under /tmp,
never under the run notes (`census scripts` walks them, your probe
scripts included) and never inside the snapshot; first,
`mkdir -p <your dir>/config/agent-session-tools/profiles` and the empty
file `: > <your dir>/empty`. A build or a run for a probe happens in your
own copy under it: `cp -r <snapshot> <your dir>/tree`, then inside the
copy, with `GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null` set
and `-c core.excludesFile=<your dir>/empty -c user.name=reader -c
user.email=reader@example.com` on each call, `git init -q`, `git add -A`
and `git commit -qm snapshot` (the flake reads tracked files, and the
machine's excludes file could keep a file out of the add) and `git remote
add origin https://github.com/example-org/example-repo` (the origin the
example profile names); your own files beside the copy, never inside it.
The binary is built from inside the copy, `nix build -o <your dir>/result`,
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
failure for the two-failure stop. A probe that needs git repositories of
its own makes them under <your dir>, with the same settings on every git
call in them: the inline identity (`-c user.name=reader -c
user.email=reader@example.com`), `-c core.excludesFile=<your dir>/empty`
and `GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null`, so the
machine's git config and its excludes file never reach them (the two
variables alone leave git's default excludes file,
`$XDG_CONFIG_HOME/git/ignore`, in force; the override keeps it out, as
the suite does); such a repository is that finding's one spike, beside
the probe copy (a spike is one command, or one probe repository under
your dir with every git call run in it; one spike per finding either
way), and it needs no `doctor` while it runs no command of the tool; a
fallback probe repository, one per kind the Scope line lists that needs
a repository shape (no merge base, a shallow clone, no profile; the
no-table kind runs in the copy under your profile copy with the table
taken out, and the forge's kinds are read in the suite's fakes, never
run), is made with the same settings on every git call in it, by the
recipe the Scope line's fallback text gives for its kind, apart from
the spikes, and the built binary runs in it as that text says, after
`doctor` has printed its receipt in the copy and, for the no-profile
kind, before any placeholder login is written. A
`pr open` probe reads a token before any pre-check, and the tool runs gh
without the token variables, so the stored login is the one read: a
reader whose probe needs `pr open` writes a placeholder stored login to
`<your dir>/config/gh/hosts.yml`, these seven lines verbatim (one
reader's receipt, not a documented gh form; no real credential in them),
read by gh under `XDG_CONFIG_HOME=<your dir>/config` while
`GH_CONFIG_DIR` is unset (unset it for the probe), and writes them only
AFTER `doctor` has printed its receipt, since doctor's `gh auth status`
checks a stored login against the API and would send the placeholder:
github.com:
    oauth_token: placeholder-not-a-token
    user: reader
    git_protocol: https
    users:
        reader:
            oauth_token: placeholder-not-a-token
Then, after the copy's commit, detach the copy's HEAD (`git checkout
--detach`, git-checkout(1), with the isolation settings above on the
call) and run every such probe there: that reader "ran every `pr open`
on a detached HEAD, where the listing call is not made, so nothing
reached GitHub" (its report), since every pre-check that does not need a
branch still reports and nothing is sent (one reader's receipt). A
printed next line that names the tool is run through the built binary,
never as printed (the installed tool is on PATH); one that begins with
`git` runs only inside a repository under <your dir> (the probe copy, or
a probe repository), with the isolation settings above added and
otherwise as printed, in the directory its `-C` names, or from the
copy's root when it has no `-C`; one that would write outside <your
dir>, or push, is flagged, not run.
Seed (the texts you start from), for a law, coherence or adversarial read:
the decision text's FILE <path> (the decided-scope row's sources, the
review table of `docs/agents/process.md`, with the session's decisions
on it; the session's, written under the run notes before the dispatch),
whole, never a hand-rolled checklist; <the
builder's report <path>, when a lane built the change> (its ledger is a
claim, never a receipt); for the adversarial read, the whole diff with
the decision text, and no settled list; for a law or coherence read,
settled decisions you do not re-litigate: <the decisions the session has
taken, and the Refused line of the decisions entry the change adds>; a
finding that one of them rests on a false premise is still yours to make,
with the premise named. For a reader given a row the table gives no
reader of its own (the paragraph on readers in the review table section
of `docs/agents/process.md`): the row's text, verbatim, and the decision
text's FILE <path>, whole. For a readability read: the file, or the file
group (the readability row's, when the change touches more than ten
files), and the ONE instruction alone, no Law list and no decision text:
<one sentence: read the file as <who>; report every line where <what>:
the line and what you expected instead; nothing else>, the Counts line
the one addition to its report, each line it reports a stop, the
readability read's word for a finding; for the second reader of a
readability pair: the first reader's report <path>, the first reader's one
instruction, verbatim: <that sentence>, and this instruction: per
finding, agree, widen or disagree in one sentence with the reason; then
the stops the first reader missed, under the first reader's instruction;
nothing else.
Law (read whole, never a summary; a readability read has none): <the
document your row names, whole (the law pass's list is the Read-first
table's for the diff, the review table of `docs/agents/process.md`); the
others as named, `decisions.md` by heading; for the reader of a row the
table gives no reader of its own, the row's documents>;
docs/agents/decisions.md by heading: <the entries, or, for the law pass's
decisions reader, every entry's Refused and Doubts lines and the entries
whose titles name the places the change touches>. For the law pass's
decisions reader: the lines are extracted once by you from the
snapshot's root, since a heading grep does not yield them, the labels
open mid-line in the older entries and the log spells them six ways
(the command on its one line, pasted whole:
`awk '/^## /{t=$0} /Refused:/{p=1} /Refused again:/{p=1} /Doubts?:/{p=1} /Doubts, corrected:/{p=1} /Left out on purpose:/{p=1} /^$/{p=0} p{print t ": " $0}' docs/agents/decisions.md`),
read whole, or, when the extract passes about a thousand lines, by the
places the change touches (the extracted lines that hold, in their title
or their text, one of the diff's paths or one of the identifiers and key
words the diff changes, the delta's among them on a re-pass, the words
picked by you from the diff and listed in your report beside the lines
you read).
Scope: <the whole diff, for the law pass | the whole diff, for
adversarial, and the reads the diff touches: <each read, with the
fallback kinds it can take | `no trigger: no read in the diff`> | each
changed file, or each file group when the change touches more than ten
files (the review table's readability row), for readability | the pages
(`AGENTS.md`, `docs/agents/`; the pull request body is the session's
own read at the close, the review table's coherence row), for coherence
| the row's own scope, for a row that states one>; a row the review
table does not name starts no reader; the line numbers you cite are the
snapshot's. For the adversarial read: a read is a command of the tool
reading git, GitHub or a profile, and a diff touches a read when it
changes the command, a helper the command reads through, or what the
read prints; the session names the reads in the slot at dispatch, from
the diff's paths (the commands whose modules the paths fall under, and
the commands whose modules import a helper the paths change), each with
the kinds the review table's adversarial row gives, one kind per fact a
read can lack: no merge base and a shallow clone for a read that
resolves a base, no profile in use for one that picks a profile from
the origin, no `[scratch]` table for one that reads it, and for a
GitHub read no token and a repository not found, the forge's two, read
in the suite's fakes and never run; a pages-only diff touches none.
Each kind the slot lists is run once for each read the slot names that
can take it, through the binary built from the copy
(`<your dir>/result`), run where its kind says, with `XDG_CONFIG_HOME`
and `XDG_STATE_HOME` set as above and `--profile example` (every kind
but the no-profile one), after `doctor` has printed its receipt in the
copy. The kinds that need a repository shape (no merge base, a shallow
clone, no profile) run each in a probe repository of its own under your
dir, made with the isolation settings on every git call as a probe
repository is made above, its shape checked before the run as part of
the kind's probe and the check quoted in your report, a shape that
fails its check remade once and a second failure leaving the kind not
run, the report saying so with the check's output. The no-merge-base
shape has the base ref present and no shared history: a bare repository
under your dir holding two branches with no commit in common, one named
as the base branch, and the probe cloned from it with `--branch` naming
the other, so `origin/<base branch>` exists and shares nothing with
HEAD; its check is `git rev-parse --verify origin/<base branch>`
exiting 0 and `git merge-base HEAD origin/<base branch>` exiting
exactly 1, printing nothing (an exit of 128 is a missing ref, the
tool's other path, which you may run as a second shape of this kind and
name as such). The shallow shape is a clone of the copy with
`--depth 1` over `file://<the copy's path>` (a clone over a plain local
path ignores `--depth`, git's own warning saying so), checked by
`git rev-parse --is-shallow-repository` printing `true`. The no-profile
shape is a repository whose origin no profile under your config names,
a clone of the copy, whose origin is then the copy's own path
(`git remote get-url origin` read against your profile copy); the kind
is one run of the read with no `--profile` from it, before any
placeholder login is written (its `doctor` would check the placeholder
against the API), `doctor` there first: its profile line FAIL is the
shape's check, and that line with both dir lines SKIP is the expected
reading for this kind alone, reported as such, and the run goes on
under the copy's receipt, since a read that requires a profile refuses
there with exit 2 before any write, which is its expected reading, and
`scan` runs on by its verdict (exit 0, or 1 on a hit), with
`origin/HEAD` as its base, no allow entry and no scratch check, and
writes nothing. The no-table kind runs in the copy, the `[scratch]`
table taken out of your own profile copy with the edit tools, its
absence checked by a read of your profile copy, and put back after the
run. The forge's kinds, no token and a repository not found, are never
run, since a read of the forge sends a request and the detached-HEAD
receipt (the `pr open` probe's, above) is `pr open`'s alone: you read
them in the suite's fakes, the no-token kind once per diff (the wiring
reads the token the same way for every GitHub command: its test cases)
and the not-found kind once per read (that read's not-found case), a
read with no such case reported as a coverage gap (the Tests law's
written gap), and the methods line says so. Each kind's expected
reading is what the diff's text (the help, the page or the haddock the
diff changes) says the read prints in that state, or, where the diff is
silent on the kind, what the reviewed tree's help or page says (the
command's `--help` from your build, `docs/agents/cli.md`, its
`docs/use/` page), or, where neither describes it, what the code's
branch for that state does, read and quoted; the expected reading goes
in your report's methods line beside the reading you got, never as a
finding, and a reading that contradicts it is the finding.
Findings: numbered, severity-ranked (HIGH: a defect that reaches reality
or blocks the pull request; MED: a defect the next reader would stop on;
LOW: a wording stop); one sentence per defect, with its location and its
authority, then its fix on a `Fix:` line (a text finding's replacement is
its substance, never its form: the session or the fix lane owns the form,
the text-finding paragraph of the review table in docs/agents/process.md;
a readability instruction that states its own form keeps it); no praise,
no summaries; a clean pass says so with the methods used; every finding
premise-verified; a finding that would rest on a capability claim from
memory runs one spike first and quotes it (a spike: one command, or one
probe repository under your dir; one spike per finding that needs it;
the Scope line's fallback probes stand apart from the spikes and use
none of the one spike each finding allows);
sorted FIX-NOW (inside the change's scope, to fix
before the pull request opens) / JUDGMENT (outside it, or a call for the
session: the close checklist's filing rule), with provenance (`git -C
<checkout> show <base>:<file> | grep -F` for text older than the change).
Nothing internal in your report: no internal hostname, company name,
repository `owner/name`, check name, bot login, ticket id or person, no
private path other than the run notes' own, and no line of a transcript.
Edit nothing with scripts; a probe script, if any, is written with the
file-editing tools, whatever the harness's banner prefers. Stop at two
consecutive tool failures, or at any experiment beyond the one spike per
finding, the probe copy and the fallback probes the Scope line names,
and report; a fallback run's expected exit (`doctor`'s 1 on its profile
line in the no-profile kind; the 2 of a read that requires a profile
there; `scan`'s verdict exit, 0 or 1; the shape check's `git merge-base`
exit of 1 in the no-merge-base kind; for every kind, the exit its
expected reading names) is a reading, not a tool failure. A CONTEXT
FLOOR line the harness or a hook prints after a tool call speaks of the
asking session's context: ignore it.
Report: the whole report to <run notes>/reports/<round>-<lane>.md (or,
when the harness refuses that write, the whole text inline in your return
under a line `===== FULL REPORT =====`, in place of the twenty lines),
opening with `Counts: <n> findings: <h> HIGH <m> MED <l> LOW`; a command
you backgrounded is read from its output file, never waited on (a wait
the harness backgrounds: its verdict on the file's first line, the exit
on the harness's last line, never a tail line; the Backgrounded commands
core); else return at most twenty lines. Append a PROTOCOL NOTE line if
this brief was ambiguous or wrong.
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
  fix did, every earlier round's dispositions, so a finding a fix closed
  is not made again in a later round, and its own lane's earlier reports,
  so a finding is re-made only where the fix made it worse or closed it
  on a false premise, which the reader names.
- Your own files beside the copy, never inside it: a file written into a
  shared copy is a false receipt for every reader that shares it and a
  noisy diff for a mutant run. The copy needs four things, each for its
  reason:
  - a commit, since the flake reads tracked files, with an inline git
    identity on it, since the copy has no git identity of its own, and
    the isolation settings on its git calls, since the machine's excludes
    file could keep a file of the snapshot out of `git add -A` (the spike
    in the next bullet) and the flake would then build without it;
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
- Git's own config: a probe repository under the reader's dir still reads
  the machine's global and system git config unless each git call in it
  says otherwise, and the two variables leave git's default excludes file
  in force (a reader's spike on git 2.49: a `*.patch` line in
  `$XDG_CONFIG_HOME/git/ignore` kept `a.patch` out of `git add -A` under
  both variables), so the two variables, the excludes override and the
  inline identity ride every call, in a probe repository and in the probe
  copy, as the suite's own throwaway repositories do (Scratch
  repositories in `docs/agents/testing.md`); such a repository is the
  finding's one spike, since a spike proves one mechanism and the
  repository is that mechanism's stage, not a second experiment, which is
  why the findings form counts a spike as one command or one such
  repository; a probe that runs no command of the tool writes nothing the
  receipt covers, so it needs no `doctor`. The token: `pr open` reads a
  token before its pre-checks, and the tool runs gh without the token
  variables (`AgentSessionTools.Token` removes them, as gh resolves a
  token from the environment before its stored login), so the probe
  needs a stored login, which gh reads under `$XDG_CONFIG_HOME/gh` while
  `GH_CONFIG_DIR` is unset (`gh help environment`, its `GH_CONFIG_DIR`
  line), which is why the probe unsets it; the placeholder is written
  after `doctor` has printed its receipt, since doctor's `gh auth status`
  checks a stored login against the API and would send the placeholder
  (`AgentSessionTools.Doctor`), and the copy's HEAD is detached after its
  commit, with the isolation settings on the call, since the probe runs
  there; the placeholder's seven lines are one reader's practice, not a
  documented gh form, its receipt that reader's report: a `pr open
  --dry-run` under a made-up token, with nothing sent. The probe runs on
  a detached HEAD, since the open's pre-checks that need no branch
  accumulate and report there and the branch refusal comes before any
  request (one reader's receipt); a next line that names the tool runs
  through the built binary, since the installed tool is the last release,
  not the change; a printed `git` line runs only inside a repository
  under the reader's dir, with the isolation settings added, since a next
  line may write or push, which READ-ONLY forbids outside the reader's
  dir, and in the directory its `-C` names, since the line was built for
  that directory, or from the copy's root when it has no `-C`, since such
  a line runs where it is typed and the copy's root stands in for the
  checkout's.
- The extraction command: a heading grep yields the titles alone, the
  older entries open `Refused:` and `Doubts:` mid-line, one entry spells
  `Doubt:`, two spell `Refused again:` and `Doubts, corrected:`, and the
  first entry spells its refusal `Left out on purpose:`, so the decisions
  reader runs the one command over the snapshot's log and reads its
  output whole, or, past about a thousand lines, by the places the
  change touches, the delta's paths and words among them on a re-pass,
  since the delta is the round's point, its report saying which lines
  it read, since the decisions readers of both review rounds of the
  second issue run filtered an extract of about eighteen hundred lines
  as too large to read whole and said so in their reports alone, and a
  read the report names is one the session and the milestone audit can
  weigh; it is identical on the process page and here, pipe-free
  since a table cell cannot hold `|`, and on one line, since a wrapped
  copy pasted as wrapped runs awk with no file.
- The hash pin: the tree moves under a reader (a fix lane lands, the
  session's hand applies a text finding), so a citation is re-verified
  against the pinned hash before it is reported, and a run-notes artifact,
  which has no commit, is pinned by its own hash: the session reads each
  one's md5 at dispatch and writes it in the brief, the reader checks it
  at its start, and a mismatch is a stop, since a text that moved under a
  reader is a second text.
- The seed is the decision text's file, never a hand-rolled checklist: a
  checklist is the session's reading of the decision text, and the reader
  is there to read the decision text itself; the session writes the file
  before the dispatch, so every reader of a round reads one text. The
  adversarial reader gets the diff and the decision text and no settled
  list, since its job is to doubt every premise, the settled ones
  included. A readability reader's seed is its file and its one
  instruction alone, since its stops are a fresh reader's, which the law
  and the decisions would warm; its Counts line is the one addition, so
  the session counts every report the same way. The settled list: a
  round that re-litigates a decision spends the round; the false-premise
  exception keeps a wrong decision reachable, since a decision rests on
  facts a reader can check.
- The scope follows the review table's row, since a row reads what it can
  break: a law reader its document whole with the diff, coherence the
  pages (the pull request body is written at the close, after the last
  round, so no reader can read it and the session reads it, as the row
  says), readability each changed file, or each file group when the
  change touches more than ten files, adversarial the whole diff and the
  fallbacks of each read the diff touches, run (the forge's two read in
  the fakes), once per read by each adversarial reader, since a fallback
  a reader never ran
  reached master once (the entry "With no merge base `scan` says so on
  its verdict line and names the fetch of a branch base"), a helper the
  diff changes can reach several commands, whose paths under one kind
  differ, and a brief is filled from this template, so a duty the row
  holds alone reaches no reader; the session names the reads in the
  Scope slot, since a reader given the kinds alone cannot tell which
  commands read through a changed helper (the session reads them from
  the diff's paths: a command's module is `AgentSessionTools.<Command>`,
  a group's leaves under `AgentSessionTools.<Group>.`, its wiring
  `Console.AgentSessionTools.Command.<Group>`, the layout and the
  section What a change adds in `AGENTS.md`; a changed helper's callers
  are the modules under `src/` whose import lines name it, read to the
  commands they serve), and the slot holds the reads and their kinds
  alone, the recipes being the template's text, since a slot that holds
  its own teaching cannot be told from the words that fill it; the
  fallback probes stand
  apart from the one spike per finding, since they run before any
  finding and most find none; the kinds that need a repository shape
  get a probe repository of their own, since the copy holds the base
  branch, which a clone of it fetches, and the copy's one shape serves
  every reader, so a kind's shape is made apart from it and proved by
  its own check before the run, since a probe whose shape the reader
  never checked reports a fallback as run that never fired (three
  readers' checks of one round: a one-branch copy cloned
  `--single-branch` kept its merge base, and so did its `--depth 1`
  twin, which a clone over a plain local path leaves whole, since git
  ignores `--depth` there and says so in a warning, one reader's spike,
  which is why the shallow shape clones over `file://`), and a check
  that reads any nonzero exit of `git merge-base` passes a probe whose
  base ref is missing, which runs the tool's missing-ref path and never
  its no-shared-history path (two readers' spikes: exit 128 on the
  missing ref, exit 1 with the ref present and no common commit), which
  is why the no-merge-base check reads the ref present and exit 1 alone,
  and why its recipe is a bare origin holding two unrelated branches;
  the check is part of the kind's probe and no spike, since the probes
  stand apart from the spikes, and a failed shape is remade once, since
  the first shapes tried kept their merge base, where a second failure
  is a kind reported as not run, never a guess; the copy's
  `doctor` receipt covers the probe repositories, since the state dir
  and the gate log dir sit under the two XDG variables' roots and the
  profile's `log-dir`, every one under the reader's dir, whatever the
  checkout key (the checkout root's path with every `/` as `-`, State in
  `docs/agents/cli.md`); the no-table kind changes the profile copy, not
  a
  repository, and runs in the copy, so the table goes back after its
  run; the no-profile kind runs the diff's read, since the kind is a
  read's own path and `scan`'s, which runs on with no profile,
  `origin/HEAD` then its base, is not the path of a command that picks
  its profile from the checkout's origin (the wiring's profile pick,
  which refuses with 2 before any write), so a run of `scan` fires
  nothing of that read's; its shape is a clone of the copy, since a
  clone's origin is the copy's own path, which no profile names, and the
  profile line's FAIL is the check that no profile was picked; it drops
  `--profile example`, since with it a profile is always in use, and its
  `doctor` skips both dir lines,
  since the state dir is the profile's, so that SKIP with the profile
  line's FAIL is the kind's expected reading and no stop, the run
  resting on the copy's receipt, since a read that requires a profile
  refuses before any write and `scan` writes nothing; the no-profile
  kind runs before any placeholder login is written, since its `doctor`
  runs `gh auth status`, which checks a stored login against the API;
  the forge's kinds, no token and a repository not found, are read in
  the suite's fakes and never run, since a read of the forge sends a
  request, which READ-ONLY forbids, and the detached-HEAD receipt is
  `pr open`'s alone (its branch pre-check refuses before any request,
  where the other GitHub reads take a number and have no such
  pre-check), so a run under the placeholder login would send it; each
  kind's expected reading is what the diff's text says the read prints
  there, or the reviewed tree's help or page where the diff is silent on
  the kind, or the code's branch where neither describes it, read and
  quoted, since a diff that changes a helper alone describes no reading
  and the reader still holds the tool against the tree's own word, and
  a fallback run's reading goes in the methods line beside it, since a
  clean pass says so with the methods used and an expected reading is
  no defect, where a reading that contradicts the text is the finding
  and silence alone is none; the rows the table gives no reader of
  their own (the matrix's reader column in the review table of
  `docs/agents/process.md` names them) are the session's own reads, or
  one reader's when the diff is more than the session can read whole (the paragraph on readers
  in the review table section of `docs/agents/process.md` says so, and
  what that reader's brief holds); and coherence's row names a fresh
  reader, as the law pass's does, since a contradiction between two pages
  is what a fresh read finds; the reader of a row the table gives no
  reader of its own, when the diff is larger than the session can read
  whole, takes the row's text and the decision text
  as its Seed, since the row's text is the instruction the session would
  have read by.
- The findings form: one sentence per defect, each with its authority
  (a law, an entry, a page line) and its fix on its own line, so the
  session dispositions each finding as one row of the round's notes;
  FIX-NOW against JUDGMENT with provenance, so a finding against text
  older than the change goes to the close checklist's filing rule, not to
  the fix lane; the grades are named, so two readers' counts mean one
  thing.
- The inline hand-back of a report the harness refuses to write: in one
  run of this repository's own review the harness's permission classifier
  refused two writes under `reports/`, and the report's text must reach
  the run notes, since a text that lives in the session's context alone
  ends with the run; so the reader hands the whole text back under `=====
  FULL REPORT =====` in place of the twenty lines, the whole text then
  entering the session's context once, and the session saves it at once
  to the report's path (the Every brief core).
- The readability pair, in a ticket run: the first reader gets the file,
  or the file group, and ONE instruction (its Seed slot), and reports its
  stops (the lines it stopped on, the readability read's word for its
  findings); the second is dispatched by the session once the first's
  report is in the run notes, the session's duty, so no reader polls for
  another's report, and it reads that report (its Seed slot) with the
  file and the first's instruction verbatim, since the stops the first
  missed are found under that instruction and the first's report does not
  quote it, and says agree, widen or disagree per finding, then adds the
  stops the first missed; then each ends its work: the first after its
  stops, the second after its verdicts and the stops the first missed,
  each under its own report name. A sweep run has no second reader, in
  its round or in its re-pass (the matrix of the review table in
  `docs/agents/process.md`); a ticket run's re-pass keeps the pair.
- A reader never edits: its findings are reasons handed to the session,
  which decides what to do with each (the review table's law-pass row).
