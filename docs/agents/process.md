# The process: the review table, the session process, the close checklist

The three sections that say how a change is reviewed, how a session runs and
how a ticket closes, moved here from `AGENTS.md` whole (the entry "The process
sections move to their own page, and a text finding carries its replacement" in
`decisions.md`). They are apart from `AGENTS.md` so that the laws every change
reads before touching the tree stay one short read, while this page is read
when a run starts and when it ends: by every session at pickup and at close,
and in every review round's law pass, by a reader of its own or by a
grouped reader, as the matrix's law pass row (below) says. The
pickup rule for the tickets (which ticket a session takes) lives in the
tracker's project description, which the session process below names.
For an issue, the pick is An issue's design, part 1, below, and the
claim is the claim rule of The two queues, below.

## Review table

A ticket's close fills this table in the pull request body; it is the
process receipt the audit reads. A blank row is a skipped duty;
a cell states a count, or a skip with its reason, since the audit counts
cells (a "ran" with no number is blank to it, and so is a `-`); a re-pass
adds a column of its own to the body's table, one per re-pass, its head
as section 2's cell under The pull request body gives it (a re-pass
reads the delta, the diff from the previous round's reviewed commit to
this round's), and a row whose trigger is not live in a column writes `no trigger: <reason>` in
its cell of that column, the reason the trigger unmet (`no trigger: no
new shape`); the matrix after the table is the one place that says each
row's trigger in each context (a ticket run, a sweep run, a re-pass, the
design round, a pull request carrying a decisions entry alone) and
which rows start a reader.

A reader (the fresh agent a row starts) or a builder (an agent given one
ticket's build, or one round's fixes, as a brief) writes its whole report
to a file of its own outside the
tree and returns at most twenty lines, since every returned line stays in
the asking session's context for the rest of the run (the entry "A close
has a time table, a reader files its own report, a parse names its
library, and a run gets its own session" in `docs/agents/decisions.md`).
The session that asked reads the twenty lines in the report's place; it
opens the file only when it must decide what to do with a finding and the
twenty lines do not say enough. The whole report is kept; the asking
session's context is not where it lives. A brief, the text that starts a
builder lane or a reader, carries the lines `docs/agents/briefs.md` holds:
the gate through the gate commands and the red-first loop for a builder;
the snapshot (a read-only copy of the reviewed commit) with the reader's
own files beside it, for a reader; the report file and the twenty-line
return for both. A brief is filled from that page, never written fresh.
The body's review table names the readers' model and, where the harness
has one, its reasoning-effort setting, once per model used, a reader run
at another setting named in its model's line, so the audit can weigh a
round. The matrix's last column says which rows start a reader (coherence's
over the pages; the pull request body's half of that row, over the body
and, for a ticket, the close comment, is the session's own read at the
close, as the row says) and which rows are the session's own read. When
the diff is larger than the session can read whole in its context
(a signal of about a thousand lines), the session starts one reader for
the rows the matrix gives the session's own read, the rows' reader, the
body saying which rows it took; one reader for the rows in every round,
never one reader per row (the owner's word at the second wording
sweep's review, whose round one had started one per row). That reader's
brief fills the reader template's slots so: its Seed slot takes each
row's text with the decision text; its Law slot takes the documents the
rows name, where they name any, `AGENTS.md` whole and the extract of the
decisions log's Refused and Doubts lines (the law pass row's command and
its bound, since a row it reads, decided scope among them, holds the
change against what an entry refused or doubted: a budget raised to fit
is a Refused line's finding); and its lane name is `rows`. In a re-pass
whose delta is larger than that, the same reader takes those rows whose
trigger the delta lights. The rows' reader's brief takes, for each row,
the row's text and its re-pass cell of the matrix in the Seed slot and
the row's documents and the extract in the Law slot, the rest as above,
and its lane is
named as the report item of Every brief in `docs/agents/briefs.md`
says. Its reasoning effort is set at dispatch, as every reader's model
is (the sentence on the readers' model in the opening of
`docs/agents/briefs.md`), and the body names it as the first sentence
of this paragraph says. The body's cell of each row it read names it.

A finding inside the change's scope (the text the change added or
changed) whose fix changes no behaviour and no string a test or a golden
pins (a haddock, a comment, a page line, a help wording no test pins; a
rename or an export-list edit is such a fix too, with the suite as its
receipt)
carries its proposed replacement. The asking session applies it with the
file-editing tools and runs the flake check through the gate commands;
the diff is its receipt, with no builder lane (a builder lane: an agent
given a build or a fix as one brief). Above about twenty such findings in
one round, a lane applies them and the session reads the lane's diff. The
reason is the session's context, not the clock: each hand edit, like a
returned line, stays in the session's context for the rest of the run,
and a lane costs that context a brief and a twenty-line return, about
what ten to twenty hand edits cost it, an estimate. The hand pass that
the entry "The process sections move to their own page, and a text
finding carries its replacement" measured applied 23 rewrites in about
ten minutes per pass; that entry records time, not context. At the
headers sweep's close the session applied a round's 110 text findings by
hand, and the cost was the session's context (the entry "A session of
either queue claims an issue the same way, the close checklist reads
without the tracker, and the briefs have a page"). About twenty sits
below the smaller of the two measured passes (23); it is a signal, not a
target. A fix lane (a builder lane given a round's findings) works in two
phases. First it drafts, from the round's findings, the list of fixes it
will make, each with its site and its text, ending with a `Not fixed`
section (one line per finding it leaves, with why) and then a
`Questions` section (each fix whose substance the round's dispositions
leave open, and a doubted premise of a ruling with its one spike's
receipt), and the session checks the list, ruling on each question.
Then the same lane, resumed with the session's check, applies what
passed; no second agent re-types the first's texts. A fix
applied by hand that turns the gate red is reverted and goes to a lane; a
finding that proposes no text goes to a lane; a text fix that changes a
practice's words carries its decisions entry as any change does, and one
whose wording needs a decision is that entry first; a text fix on a file
a live lane is editing waits for that lane to land. A finding whose fix
changes behaviour or a pinned string is seen red first, in a lane or,
when it is a few lines, by the session's own hand. A finding outside the
change's scope follows the close checklist's filing rule.

Before the asking session sends a finding's fix to a place in the tree
(a help, a page, the README, a module), it greps `docs/agents/decisions.md`
for the place's names: the command's name, the file's path, and the word
for the kind of place (help, page, README, module); a fix an entry
refused is made with a new entry that engages the refusal's reason (the
Process law's revert clause), never by the choice of place alone.

| pass | what it checks |
| --- | --- |
| law pass | fresh readers (an agent with no context of the change) over the law documents the change touches, as many in each context, and over which documents, as the matrix's law pass row (below) says; the two kinds of law it groups them by: the code laws, the documents of the Read-first table whose paths cell names `src/`, `app/` or `test/` by name (the every-round rows' every path and every change name none), and the prose laws, every other document of that table's Read first column but `decisions.md`, so a new topic page is a code law or a prose law by its paths cell; the list derived when the round starts from the Read-first table of `AGENTS.md`: the paths column of the Read-first table applied to the diff's paths (the delta's, in a re-pass) names the documents, and the every-round set (the paragraph under the Read-first table of `AGENTS.md`) is in every list; never kept by hand, never taken from `ls`, and never grepped from the diff's words (a law whose words the diff does not carry was unread under a grep, the Doubts of the entries "Two run tiers, a filing rule for small findings, the theorem read at milestone closes, and a shipped design section stops being patched" and "The re-pass's rows and cap, the readability grain, one brief file per lane, the session's lane duties and the context floor land on the pages, from the first issue run"); the body's cell (section 2) names the documents read and the paths that put each there, and in a re-pass the reader that read each; each read whole, except `decisions.md`: its reader reads it by heading and checks the diff against every entry's Refused and Doubts lines (extracted once by that reader, from the root of the tree it reads, since a heading grep does not yield them, the labels open mid-line in the older entries and the log spells them six ways (`Refused:`, `Refused again:`, `Doubt:`, `Doubts:`, `Doubts, corrected:`, and the first entry's `Left out on purpose:`); the command on one line, pipe-free: `awk '/^## /{t=$0} /Refused:/{p=1} /Refused again:/{p=1} /Doubts?:/{p=1} /Doubts, corrected:/{p=1} /Left out on purpose:/{p=1} /^$/{p=0} p{print t ": " $0}' docs/agents/decisions.md`), the extract read whole, or, when it passes about a thousand lines, by the places the diff touches (the extracted lines that hold, in their title or their text, one of the diff's paths or one of the identifiers and key words the diff changes, the delta's among them on a re-pass, the words picked by that reader from the diff and listed in its report beside the lines it read), and, in either case, against the entries whose titles name the places the diff touches; a finding of this reader is a reason for the asking session, not a block |
| shape check | one line in the pull request body per new shape (a new type, module or abstraction): its consumers, mechanism, null (the simplest alternative), layer, names, the constants it pins |
| readability | a fresh reader over each changed file with one instruction, each line it reports a stop (the readability read's word for a line the reader stopped on, as the readability pair item of `docs/agents/briefs.md` teaches it, not a session's stop of the stops table), or, when the change touches more than ten files, over each file group a reader can read whole (a command group's modules, a subtree under `src/` or `test/` a reader can read whole, the changed pages, or the remaining touched files as one group; where these overlap the session picks, and the body names each group), the groups named in the body (section 2); a second reader audits each first reader's report (one auditor per file or group; which runs have this second reader is the matrix's readability row); a changed command's `--help`, as rendered (changed when its rendering from the reviewed commit's build differs from its rendering from the base's), is a changed file to this row, and its reader reads the command's `docs/use/` page with it (one page may serve several commands; where none exists, the finding goes on a ticket for writing that page, filed if none); a "the help does not say" finding is the page's unless it names a flag, an argument's form, an exit, the next command, the request count, a state file or the line that says when to run the command; a help names its page in one line |
| adversarial | a fresh skeptic over the whole diff, with every premise verified, each fallback a read the diff touches can take (a read: a command of the tool reading git, GitHub or a profile; the fallbacks: no merge base, a shallow clone, no profile in use, no `[scratch]` table in the profile, and for a GitHub read the forge's, no token and a repository not found, which a reader reads in the suite's fakes and never runs, since a read of the forge sends a request; a read whose first call is GitHub's, as `pr update`'s is, has the kinds it reaches only after that call (no merge base, a shallow clone, no `[scratch]` table) read in the suite's fakes and the command's tests, while its no-profile kind runs live, since the wiring reads the profile before the token and before any request; the reader template's fallback text is the home of that recipe), run once per read the diff touches by each adversarial reader, the reads named in the brief by the session (the commands whose modules the diff's paths fall under, and the commands that call a helper the diff's paths change), and none for a diff that touches no read, which the brief says: the Scope line of the reader template in `docs/agents/briefs.md` gives the test that finds a changed helper's calling commands and names the reads, the fallbacks and the probes that run them, so the brief carries the duty (the entry "With no merge base `scan` says so on its verdict line and names the fetch of a branch base" added the fallbacks to this row) |
| decided scope | each implementation checked against the decision text it serves, by the kind of work: for a ticket, its block, with the design document's section while its command is unshipped, and the decisions log and the tree's helps after; for a change with neither ticket nor issue, the owner's word, which stands in the place of its block, with the session's decisions on it; for a `Sweep:` issue, its lines, less those its pull request body and entry name as left out (An issue's design, in the session process, part 3); for any other issue, the session's decision text, the issue's body being its reason. For that other issue, the build covers the whole of the filer's ask, less the parts a re-scope the decision text records leaves out, each on one of part 3's grounds; or the decision text records a cancel. An item routed to the owner quotes the ruling that makes it the owner's |
| compile the samples | every code block in the ticket's block or, while its command is unshipped, the design document's section compiled |
| test honesty | every pinned value traced to a specification (the design document while its command is unshipped, the decisions log after, or a vendor's documentation page) or a ruling |
| coherence | a fresh reader over the pages (`AGENTS.md`, `docs/agents/` with this page, the decisions log excluded, as the one-home law line's extent says), read for contradictions between their parts and every list written out in more than one place, against the one-home law line of the Process group of `AGENTS.md`: a copy left with items, a pointer naming a home by a name the page does not use, or a template copy unequal to its home; the pull request body exists only at the close, so its read against the pages is the session's own, over the body and, for a ticket, the close comment. That read comes after the close checklist's items whose results the body and the close comment report are filled (every item but the posts, the time table without its check-to-green row), and before `pr open`, the body's first post. Under a hold on the push it comes before the hold's stop instead, over the body and, for a ticket, the close comment, both kept under the run notes (the owner's line, below). The per-lane pushes of the context floor row and the push that lifts a hold are not the `pr open` bound. The time table's check-to-green row is written after green, and the session itself reads it against the pages then. The row's cell records that the read ran and what it changed |
| coinage report | each coined noun with its teaching; a taught word that names one concrete thing is replaced by that thing's name |
| architecture conformance | the close checklist's analysis, run, with its findings listed |
| miss loop | a miss fixed in this change shipped the loop that catches its class, seen red first, or the row says no miss was fixed (a count of zero) |

Two tiers of run fill the table. The tier is read at pickup from the
ticket (for an issue, from its title: `Sweep:` is a sweep run); the first
comment, or the pull request body, names it. A ticket run (every ticket
that is not a sweep ticket: a command, a shape, a page, a split, a
process change; a bundled pull request, unless every ticket in it is a
sweep ticket) fills the whole table, each row as the matrix's `a ticket
run, round one` column says. A change with neither ticket nor issue is
a ticket run too, with no tracker duties (the readings table, as for an
issue session). A sweep run (one
sweep ticket's or one sweep issue's lines as one pull request; the
filing rule in the close checklist says what a sweep ticket holds) fills
it as its `a sweep run, round one` column says. The matrix is the one
place that says, per row, what each context runs and whether the row
starts a reader; every other place that names a context's rows points
here:

| row | a ticket run, round one | a sweep run, round one | a re-pass, over the delta | the design round, over the decision text | a pull request carrying an entry alone | the reader |
| --- | --- | --- | --- | --- | --- | --- |
| law pass | over the documents the diff's paths name (the row above), read as the re-pass cell of this row says: one reader over the code laws the diff marks, one over the prose laws it marks and the decisions reader, each reading `AGENTS.md` whole first (the owner's word at the second wording sweep's review: the grouped rule applies to every round) | as a ticket run, over the diff | over the documents the delta's paths name, read by one reader over the code laws the delta marks, one over the prose laws the delta marks and the decisions reader (the code laws and the prose laws: the law pass row of the review table); the code laws' reader starts only when the delta marks a code law; the prose laws' reader starts in every re-pass, the writing and process pages being in the every-round set and so always among its documents; the decisions reader starts in every re-pass, the log being in that set too; `AGENTS.md` has no reader of its own: each of these readers reads `AGENTS.md` whole as its first document and holds the delta against `AGENTS.md`'s laws, and the earlier rounds' reports of the `AGENTS.md` reader go to each of them | as a ticket run, over the paths the decision text's shape reaches (among them: a module, a type, an effect, a flag, an exit or a state file: `src/`; their fakes and goldens: `test/`; a profile key: `profiles/`), the law pass's decisions reader's fixed paragraph after the Law slot of the reader template in `docs/agents/briefs.md` read as that template's design-round arm says | as a ticket run, over the entry's one path (`docs/agents/decisions.md`): the every-round set (the paragraph under the Read-first table of `AGENTS.md`) | in every context, one over the code laws when the diff (in a re-pass, the delta) marks one, one over the prose laws it marks and the decisions reader |
| shape check | when a type, module or abstraction is new | as a ticket run | when the delta adds one; by the rows' reader on a delta the session cannot read whole (the paragraph on readers above) | `no trigger: a design round` | `no trigger: no type or module` | the session's own read; the rows' reader on a diff or a delta the session cannot read whole |
| readability | a fresh reader per changed file, or per file group above ten files, each with an auditor | one reader per touched file group (the readability row's groups, each named in the body; a directory holding one touched file joins the group of its tree's other such files, or those files form one group; a file directly under a tree's root is one of the remaining touched files), no auditor (the entry "Two run tiers, a filing rule for small findings, the theorem read at milestone closes, and a shipped design section stops being patched" engages the refusal the readers' entry made) | a group per kind the delta edits, a kind split by the read-whole bound below, of three kinds, a kind being the files one instruction reads, that instruction naming its audience per file: the pages kind, the pages of the one-home law line (`AGENTS.md` and the topic files of `docs/agents/`, the decisions log excluded) with `README.md` and `profiles/example.toml` beside them, its instruction naming a session as the audience of a topic page and `AGENTS.md` and a person as that of `README.md` and the example profile, the kind staying one group and one pair; the entries kind, the entries the delta adds or edits in the decisions log, read as the next session reads a reason; and the helps kind, each command whose rendered `--help` the delta changes, with its `docs/use/` page, and a `docs/use/` page the delta edits, which starts the kind even with no help changed, read as the agent that runs the command reads it; the pair per group in a ticket run and one reader per group in a sweep run, a kind the delta does not edit starting none; a group is what one reader can read whole, a signal of about four thousand lines by `wc -l`, never a target; above it the session splits the kind by file into groups under the signal, each group's lane named as the report item of Every brief in `docs/agents/briefs.md` says; the body's cell (section 2) names the groups and the readers' count, and records each reader's stops per file of its group beside the group's count of stops, a stop counted once per reader (a pair's second reader counts only the stops it adds, its agree, widen and disagree verdicts counting none) and the group's count the sum of its readers' counts, so a count per file accrues for weighing a small edit to a page against the stops it drew; each kind's members are read from the delta: the pages kind's, the kind's files among the paths `git diff --name-only` over the delta lists; the entries kind's, the entries named by mapping each changed line of `git diff` over the log to the `## ` line above it in its file (the reviewed commit's file for an added line, the previous round's reviewed commit's for a removed one), never one entry per hunk, since two edits a few lines apart share one hunk; the helps kind's, the commands whose `--help` differs between its rendering from the reviewed commit's build and from the previous round's reviewed commit's build, the two ends of the delta, with the `docs/use/` pages the delta edits, never the commands whose modules the delta's paths fall under, since shared modules (the spec module, the exit list, the profile's bound, a group's counts module) render into helps; the script that generates the briefs makes each list where the session keeps one (the opening of `docs/agents/briefs.md`), else the session's own run of the same reads, never memory, since no test in the tree would catch a list written from memory; any other file the delta edits (a module, a test) starts none, the law readers' and adversarial's read covering it | `no trigger: a design round` | the pair, over the entry | one per file or group, with its auditor where the column says |
| adversarial | always, over the whole diff | always | always, over the delta | always, over the decision text alone: the null argued, the three tests applied, the whole ask checked (the design round paragraph below) | always | one |
| decided scope | always | each fix against the sweep line it serves | always, the delta's fixes against the round's dispositions (the re-pass paragraph below); by the rows' reader on a delta the session cannot read whole (the paragraph on readers above) | `no trigger: a design round` | always, the entry against its decision text (the decided-scope row) | the session's own read; the rows' reader on a diff or a delta the session cannot read whole |
| compile the samples | when the ticket's block or the design section holds a code block | when a line names a code block | when the delta adds a code block to a block or a design section; by the rows' reader on a delta the session cannot read whole (the paragraph on readers above) | `no trigger: a design round` | `no trigger: no code block` | the session's own read; the rows' reader on a diff or a delta the session cannot read whole |
| test honesty | always | always | when the delta touches code or a pinned string (a help wording a golden pins is a pinned string); by the rows' reader on a delta the session cannot read whole (the paragraph on readers above) | `no trigger: a design round` | `no trigger: no pinned value` | the session's own read; the rows' reader on a diff or a delta the session cannot read whole |
| coherence | the reader when the diff touches `AGENTS.md` or a topic file of `docs/agents/` (the decisions log excluded, as the one-home law line's extent says); the body's half always, at the close | both halves, only when the diff touches `AGENTS.md` or a topic file of `docs/agents/` (the decisions log excluded) | the reader when the delta touches `AGENTS.md` or a topic file of `docs/agents/` (the decisions log excluded); the body's half as the run's round-one column says, once, at the close | the reader, the decision text against the pages | the reader, the entry against the pages (the entry is read against the pages, not as a page, so the trigger's exclusion of the decisions log does not bar this read); the body's half at the close | one, over the pages |
| coinage report | always, the session's read over the diff's new nouns, none being a count of zero | as a ticket run | as a ticket run, over the delta's; by the rows' reader on a delta the session cannot read whole (the paragraph on readers above) | `no trigger: a design round` | always, the session's read over the entry's new nouns | the session's own read; the rows' reader on a diff or a delta the session cannot read whole |
| architecture conformance | the close checklist, run, its findings listed | the close checklist, run whole as at every close, the modules-against-headers read over the touched modules alone | `no trigger: no close in a re-pass` | `no trigger: a design round` | the close checklist, run | the session's own read |
| miss loop | always: the loop shipped, seen red first, or a count of zero | as a ticket run | when the delta fixes a miss; by the rows' reader on a delta the session cannot read whole (the paragraph on readers above) | `no trigger: a design round` | `no trigger: no miss fixed` | the session's own read; the rows' reader on a diff or a delta the session cannot read whole |

The reason is the entry "Two run tiers, a filing rule for small findings,
the theorem read at milestone closes, and a shipped design section stops
being patched" in `docs/agents/decisions.md`: the full table on a one-line
fix costs a session what the fix is not worth, and the rows that found
behaviour in the ticket runs (adversarial, test honesty, the law passes)
are the ones a sweep keeps whole or scopes to the diff's documents.

A re-pass (the round run again over the delta a fix lane or a text pass
made; the delta is defined in the Review table's opening paragraph,
above) runs the rows with a live trigger over that delta, each trigger
read from the delta as the matrix's re-pass column says, never argued
per row. This paragraph is the one home of a re-pass's read: on a
re-pass the delta is read whole and the diff for context alone; a law
reader's documents are read whole, as in every round; a readability
reader reads its group whole (the pages kind's files, the entries kind's
entries, the helps kind's rendered helps with their pages), its stops
being the delta's lines, and a stop on an older line its read reaches is
reported too, under JUDGMENT (the findings form's word for text outside
the change's scope); coherence's reader reads the pages whole. Which
readers a re-pass starts is the matrix's reader column, read with its
re-pass cells, and the rows' reader is the paragraph on readers above. Decided scope's read there is the delta's fixes against the
round's dispositions (a disposition: the session's ruling on a finding
or on a set of findings, in the round's findings file under the run
notes, which takes one of three forms and says which: one row per
finding, one row per disposition naming the findings it covers, or one
rule for the rest of the round's LOWs, applied by their Fix lines where
no row of the file and no other Fix line contradicts them, a
contradicted LOW getting a row of its own). The review rounds are counted from the
first: round one is the first review round, and each re-pass is the
next round. The re-passes stop when a round finds no HIGH on what it
read (the diff in round one, the delta in a re-pass), or after the
fourth round, so round one with no HIGH can be the stopping round. A
re-pass follows every fix lane and every text pass made before the
stopping round (the pass after it: the next sentence). After the
stopping round the session applies that round's findings inside the
change's scope as the text-finding paragraph above says: by its own
hand, or by a lane above about twenty findings, for a finding that
proposes no text, or for a fix that changes behaviour or a pinned
string, seen red first, the session reading the lane's diff; no re-pass
follows that pass, the gate being its check and the gate and the diff
its receipt (the debt a change makes stays with its session, as the
entry "Two run tiers, a filing rule for small findings, the theorem read
at milestone closes, and a shipped design section stops being patched"
keeps it: the fix lanes mend it before the merge); the close's own fixes
of `Not fixed` lines and JUDGMENT calls inside the scope follow it the
same way, with no re-pass; the findings outside the scope go by the
close checklist's filing rule. The body's table says, in one line under
it, which of the two stopped the re-passes and that the last pass
followed, by hand or by a lane.

A feature issue (An issue's design (the session process), part 2, says
which issue is one) has a design round, named `rd`, before its build, run
as the matrix's design-round column says, over the decision text the
session wrote at pickup in the place of a diff (the reader template's
design-round arm in `docs/agents/briefs.md`). Its adversarial reader
argues for the null (do nothing, or use what exists), applies the
theorem's three tests to the design with receipts, a failed test being a
finding, and checks that the design covers the whole of the filer's ask
less the parts a re-scope it records leaves out, each part held against
one of part 3's four grounds, with every premise verified (a design
cancelled before its round runs none). The design round has no re-pass
and counts in no re-pass's cap: the session rules on each finding in the
round's findings file under the run notes, amends the decision text
before the build starts, and the build's round one reads the result.
The text the round's briefs pinned is never rewritten (a text no
brief has pinned yet, a design narrowed before its round (An issue's
design, part 3), is amended in place, since no lane has read it): the
round's result is always the next free file of the decision text's
series under the run notes (`decision-text-2.md` after a pinned first
file), the whole decision text as amended, or, for a round ruled
`unchanged`, a copy of the pinned text with the `rd:` line alone
changed; every later amendment of any decision text between lanes (a
question a build lane floated, once ruled; a review round's ruling
that changes the text) is the next free number, each file the whole
text as amended and never a delta, so a successor adopts the last
file alone, written as `decision-text.md` under its own run notes,
from which its own series counts; the `rd:` line is in the series'
last file, the body's section 4 holds the last file (its cell under
The pull request body says so), and the brief of each lane pins the
file it was given; this paragraph is the series' one home, and A
lane the session restarts, step 1, points here for a live lane's
text. The
reason is the same for an amendment between lanes and for a live
lane's changed text: a text rewritten in place under several md5s
leaves the record
unable to say what each lane was told, and a pinned file kept as it
was keeps the readers' citations resolving. The
decision text's `rd:` line then names the round's state (its values: An
issue's design, part 2), followed by `amended` when the round's rulings
changed the decision text and `unchanged` when they did not
(`rd: passed, unchanged`), so the value survives a handoff. A finding on one of
part 3's four grounds that no amendment within the ask mends makes the
session re-scope or cancel the issue as part 3 says; the design passes
its round when every finding is ruled and none on those grounds is ruled
true. A design that passes the three tests and its design round is the
session's call, built with no stop for the owner, who reads the merged
pull request after the merge. The body's review table gives the round a
column of its own, the column's head reading `rd (amended)` or
`rd (unchanged)`, as the decision text's `rd:` line says (a re-scope or a
cancel the rulings made is an amendment, and a split filed by the
round's rulings is a re-scope the round made, so the line reads
`rd: re-scoped, amended`), which a sweep run's count reads (below); the
time table gives the round a stage row of its own. That count is made
at the close of a sweep run of the issue queue (one `Sweep:` issue's
lines; the theorem read's row of the readings table under The two
queues points here). The close reads the design round's column heads
of the pull requests merged since the last sweep run (the window and
its commands: the paragraph after the readings table), and the sweep
run's own body records the line
`Design rounds: <n> since #<M>, <k> amended` (`<n>` the heads read,
`<k>` those that say `amended`, `#<M>` the last sweep run's pull
request, or `none`). When the sweep run's window and the last sweep
run's (that run's own `Design rounds:` line) each held one or
more design rounds and neither held one that amended, the sweep run
retires the design round in its own pull request, the reason and those
pull requests in its decisions entry, as the audit retires a
review row that never fires, two windows deciding and not one (the
entry "The first milestone audit, one ticket late").

## The session process

Sessions do not persist: each is independent, short-lived, and runs the
same language model with the same priors as every other. Within one
session, a review's readers run on a model other than the builder's where
the harness offers one (the entry "A review's readers run on a model other
than the builder's"); what the pull request body's review table records of
the model is the Review table section's, above. The practice follows, each
line with its reason; the reasons are argued in the first entry of
`docs/agents/decisions.md`.

| step | the practice | why |
| --- | --- | --- |
| pickup and claim | the checkout's state read first (`git status --short`, the pickup's first act): with any row in that read (a modified, staged, deleted or renamed file, or an untracked one), the session makes the dirty-tree stop (the stops table below). The owner's word (a kickoff instruction or a later turn of the owner's: the Words list of `AGENTS.md`) is the one exception: where it says what to do with the row, the session does that. The stop is made since no run has started and its run notes have no name yet, and since the gate reads every tracked file as it is on disk and nothing keeps the file out of it. Then a ticket In Progress whose pull request the owner merged is moved to Done first, with no claim; then the next ticket by the project's rule in the tracker, a handed-off ticket before any other, as this row's end says, each overlapping issue read first, the session acting as the pickup's-half table under The two queues, below, says (a session whose work is an issue reads this row as the readings table there says); then the session cuts the branch the branch table under The two queues gives (after `git fetch origin`), moves the ticket to In Progress and leaves a first comment naming the block it starts from, the tier, the pickup rule's draw (the two tickets the Debt cadence's count read, each with its run's tier and whether that run was the Debt cadence's, the count being the Debt cadence paragraph's of the close checklist; the milestone drawn from, or the cadence's fallback taken; and the step of the rule that gave the ticket: for the order a ticket run's pickup takes, the ticket's priority and its number, the lowest among the Ready tickets of that priority with no open blocker; for the cadence, the step of the Debt cadence paragraph that took it), or, in the draw's place, that the ticket was handed off, or that it is held work the owner's word pointed this session at (the owner's line, below), its run's standing then being its first pickup's draw, which that pickup's first comment names, or that the owner's word gave the ticket, which the count reads as any ticket and never as the cadence's (each reading, and when the owner's word gives a ticket: the Debt cadence paragraph; a change with neither ticket nor issue posts no first comment: the readings table under The two queues), the last close of the cadence's run (read at every pickup, whatever takes the draw's place: the most recent run of the cadence's that has ended, its ticket Done or at a hold's or a doubt's stop, whichever ticket it was, and, where its pull request merged, whether that pull request added the entry the audit item's grep prints last; an audit not written is named here and written at the next close of the cadence's run, and a run ended at a hold's or a doubt's stop owes its audit at the hold's lift or the doubt's settling, named as owed and not as missing), the run notes' directory name, the branch, each issue it claimed, the checkout's state at pickup (the `git status --short` read) and, in a second run, that the run is the session's second (the one list of what the first comment names; the readings table under The two queues says where an issue session puts each); before the first build, the session reads the Refused and Doubts lines of every entry of the decisions log (`docs/agents/decisions.md`) whose title holds a word of the ticket's command or the name of the command's module, as a whole word in any case (the titles by `grep -n '^## ' docs/agents/decisions.md`, grepped once per word with `grep -iw <word>`: for `pr files`, the words `pr`, `files` and `pull`, `pull` being the group's word in the command's module name, `AgentSessionTools.Pull.Files`), and every Refused line holding one of the block's next commands; for a sweep ticket, the lines are its block (the Words list of `AGENTS.md`, A ticket's block) and each names a file, so the session reads the entries whose titles name a line's file or the command its file serves, and the Refused lines holding a line's fix; a hit is engaged (the change's entry says why it does what the refusal refused), or the ticket's block is re-scoped; a session that stops before Done with no hold in force and no doubt hands off as the handoff under The two queues says (the per-queue table's ticket row; the other stops: the stops table below); the pickup takes a handed-off ticket first: the one with the earliest handoff comment, together with any tickets that comment names as sharing its branch, and removes the label | sessions never meet, so the comment is the only thing that keeps a second session off the same ticket; In Progress says the work is started and the label says a session may take it, so neither the state nor the queue lies; a file changed before the pickup is another hand's, and a claim or a handoff made over it would hand the next session on that machine a tree nobody verified (the commit by pathspec leaves the file out; the label hands it on); a block that declares what an entry refused would otherwise reach the build unseen, and a grep of the Refused lines alone misses a refusal worded without the command's name (the entry "The pickup reads the decisions log by heading for the ticket's command before the first build" holds the case and the reason); the first comment's draw is the receipt the audit's order check rests on (the order check of the audit item's tracker bullet, as that item reads it), since a read that rests on no record is a read from memory; the pickup reads whether the last close of the cadence's run wrote its audit, since the one-line-fixes sweep's close, a run of the cadence's, wrote none and no read noticed (the case the entry "The pickup orders by priority then number across the milestones, the Debt cadence draws a Medium ticket first, and the audit reads the tracker" records), and the next pickup is the read that walks past it |
| work | from the ticket's block and the design document's section (while the command is unshipped; the decisions log and the tree's helps after); the review table filled in the pull request body; a ruling about the repository written in `docs/agents/decisions.md` in the same pull request, dated, as a reason | the next session has only the record; the body and the close comment are the receipts the audit reads |
| close | the close checklist below, its Census item included (the census's candidates are judged there, never filed by their count alone); findings become tickets or sweep lines (the filing rule in the close checklist), never fixes inside another ticket; the close moves a command's or a shape's design section to the design's history page (the close checklist's design item), one line at its place in the live design naming the pull request, the move landing with the merge, so the live design holds the theorem, the laws, the process and the blocks not yet shipped, and the tree (the helps, `docs/agents/`, the decisions log) is a shipped command's record | a ticket that grew a second concern cannot be reviewed against its own text; a small fix as a line stays reviewable against that line without a session-sized ticket; a design section kept live after its command shipped is a second record that lags the first and is read by every session that does not need it |
| one run per session | a session runs one ticket's work (or one sweep run's work: the tiers paragraph of the Review table section) from pickup to one of a run's ends (the Words list of `AGENTS.md`, A run), then ends; the next pickup is a new session, unless the owner's word (a kickoff instruction, or a later turn of the owner's: the Words list of `AGENTS.md`), never the session's own choice, gives the session a second run, which starts once the first run has reached one of its ends (a word given while the first is open waits for that end): where a figure prints, the second run reads the remaining-context figure first, before the pickup's `git status --short` read, and at the floor (the context floor row, below) makes the stop the stops table below names "a second run at the floor"; with no figure it starts; it starts as a pickup does (the `git status --short` read; run notes of its own under `<run>-run-notes`, or, for a second run that takes its first run's handoff, the first run's notes, kept, the second run's rounds continuing the first run's count (`rr<n>` after the first run's last round) and its build lane named `build-b` (the second build lane of those notes, the report item of Every brief in `docs/agents/briefs.md`; `build-2` names a restarted lane), so no file of the second run writes over the first's, and named in its first comment, for a ticket, or in its pull request body, for an issue or a change with neither, the one case `<run>` is shared: the second run reuses its first run's `<run>`, since the Words' next-free-number rule is a successor session's; its branch the branch table's under The two queues), takes the work the owner names (its own first run's handoff among it; its own first run's held work is no second run's work: the turn that lifts the hold continues the first run, the owner's line, below), else the next work of the session's own queue (the next ticket by the project's rule for a project session; the next issue by the two queues' order for the owner's own session), and, for a project session, counts in the Debt cadence's count where its work is a ticket (the Debt cadence paragraph of the close checklist: a change with neither ticket nor issue closes no ticket; a ticket the owner's word gave is never the cadence's; the next ticket by the project's rule is the cadence's run only where that count gives it the cadence's turn; the owner's own sessions have none, the readings table under The two queues); a hold the owner gave at kickoff, or in a later turn before it, holds it too, until a turn of the owner's lifts it (the owner's line, below); its lanes are fresh agents, never forks (a fork, the briefs page's word: an agent started with the session's own context, so it would carry the first run's context); and its first comment (a ticket) or its pull request body (an issue or a change with neither) and, at any stop that makes a commit, its last commit's message, else the body's section 8 (the handoff's list under The two queues), say the run is the session's second | the context a finished run leaves behind is sent again on every model call of the next one, and a run that resumes from the durable homes (the Words list) proves those homes are enough; a run started inside the previous run's context skips that proof, which is why the owner's word is needed for it (the session's own steps of the second run still carry the first run's context, a cost that word accepts for the run it names) and why its lanes start clean |
| a lane | a builder lane or a reader, started from a brief filled from `docs/agents/briefs.md`, counts as running only once the session reads back its launch receipt (its id in the harness's list of agents); the session picks the lane's agent kind at dispatch as it picks the model, a kind with a shell and the file-editing tools, which a brief needs (the agent item of Every brief in `docs/agents/briefs.md`); a brief a script generated is read by the session before the dispatch as the opening of `docs/agents/briefs.md` says; a change of a builder lane's decision text mid-run goes to the lane as one message, and a second change stops the lane and starts it again from one consolidated brief, as A lane the session restarts, below, says step by step (a reader's decision text does not change while the reader runs: the session holds its edits until the reader returns, as the reader template says); a slip of the edit rule that a lane's ledger names (a line of the tree edited with `sed` or a script, against the Git and gates law of `AGENTS.md`) is re-made by the session with the edit tools: the slipped lines are reverted and made again before the session's commit of a fix lane's diff; for a build lane, which committed its own, the session re-makes them and commits where the re-made text differs from the committed text, else records the slip alone; the slip and what the re-make found are named in the body's Notes (The pull request body, section 8); after any stop the session stops the orphans as step 6 of A lane the session restarts says | a lane the session believes running but never launched leaves a round waiting on nothing; a slot a script misfilled reaches every file of the round at once (one round's briefs carried the previous round's diff line count, which no grep for a hash or a time finds), and a script reports success for a replacement that went wrong; a decision text that moved in a message alone leaves the brief's pin false and the record short of what the lane was told; a lane whose decision text moved twice built against two texts, and its partial diff would be audited against a third; an agent kind without a shell cannot run a brief's first lines (one run's readers ran as the harness's subagents after a read-only kind could not); a line a script wrote had no edit tool's check, and the law binds the tree, so the session makes the edit the tools would have checked, and a re-make that lands the committed bytes again has nothing to commit (`commit` writes nothing when every named path is unchanged); an agent a stopped lane started goes on editing the tree under no brief; the subsection's steps carry their own reasons |
| the context floor | after each lane or round the session reads the remaining-context figure the harness or a hook of the owner's prints, where one does (none ships with the tree; a lane ignores such a line, since it speaks of the session's context). A session with no such figure, or none yet (a hook that prints only at its warning), takes two steps after each builder lane and after each text pass (a reader lands nothing), since without a figure any per-lane commit may be the session's last. (1) The commit, its message carrying the last commit message's items (the handoff under The two queues, below): after a text pass, or a lane whose diff the session commits itself (a fix lane's), the lane's or the pass's files by pathspec as the handoff's commit does, the files of a lane still running left out; after a lane that committed its own work (a build lane, by the builder template's Commits line in `docs/agents/briefs.md`), the handoff's empty commit, `git commit --allow-empty --only -m <that message>`, so the branch tip says what is next. (2) The push of the branch, once no lane is running, since the pre-push scan reads the commits about to leave and every tracked file as it is on disk, a running lane's edits among them; under an owner's hold on the push or on the merge the session makes step 1 alone (the push comes at the close under a hold on the merge, and at the lift under a hold on the push: the owner's line, below). That push is the handoff's push made early, outside the owner's line's gate for the ready pull request, which stays at the close. A compaction (the harness replacing the session's earlier context with a summary) that no line announced may then lose the lane under way. The session after the compaction first reads the user's last turns from its transcript (the Conduct law of `AGENTS.md`), then the harness's list of agents and the lane's report path, and recovers each lane by its state and its kind: a lane whose final report is under the run notes finished and is read (a fix lane's final report is its second phase's, `reports/<round>-<lane>.md`; its list of fixes is phase one's); a lane still live is waited out; a builder lane gone with no final report is started again as A lane the session restarts (below) says, that subsection's steps 3 to 6 first, then the lane under the `-2` names, from its brief copied to the `-2` name with every name of its own renamed in the copy (the report item of Every brief in `docs/agents/briefs.md`), or from one consolidated brief where a first change of its decision text went to it as a message (step 1); a fix lane gone with its list and no final report takes the session's check of that list with it, straight into its second phase; a reader gone with no report is started again the same way, from its brief copied to the `-2` name, since it has no gate, no write set and no agents of its own. At the figure's own warning, or at a tenth of the context left where the line gives a count, the session starts no new lane or round: it writes its handoff (the handoff under The two queues) and stops, or, under an owner's hold, makes the hold's stop in the handoff's place (the stops table below); a close under way at the floor acts as the posts item of the close checklist says for a close at the context floor | a session that runs out mid-lane leaves a ticket with no handoff comment, or a branch whose last commit does not say what is next; a session with no figure cannot see its floor, so the per-lane commit and push keep the tree's work on the remote, not the claim or the comment, which the handoff alone frees, and the empty commit after a lane's own keeps the tip's message saying what is next, the message carrying what a stop's last commit carries, since no figure says which commit is the last; a lane's report under the run notes says it finished, so a restart would redo its work, and a lane gone without one left the tree the restart subsection's discard is for; a close that stops after its posts with the merge not next would leave the work neither Done nor handed off; a tenth is a signal, never a target |
| change and revert | any practice, limit, row or line of `AGENTS.md` or of `docs/agents/` (this page included) may be changed by any session in its pull request, with its reason in the decisions log; no permission, no waiting; a revert is a change like any other and engages the reason it reverts; a disagreement between two entries becomes a ticket; the owner's read is the last resort | many sessions are not many eyes: the only independence is a different context reading recorded reasons, so the log accumulates the argument instead of the state flipping |
| incident | a red master or a secret in a commit gives the session in it the authority to revert, rotate or stop first and write the entry after; master takes no red, by its required checks, which no session talks past | reality outranks the record |
| reading | an entry is a reason, never an order; a number is a signal for a reader, never a target; a session that reshapes code to pass a limit has made a miss of its own class | a limit exists to be read, not satisfied |

The stops table: the stops a session makes, each with what it leaves and
what its last message to the owner says; every other place that names a
stop points here; a run's ends are the Words list's (`AGENTS.md`, A
run):

| the stop | when | what it leaves | the last message to the owner |
| --- | --- | --- | --- |
| the dirty-tree stop | a status row at pickup, with no owner's word on it (the pickup row) | no claim, no branch, no run notes, no handoff | the file and every status row, nothing else |
| the lost-claim stop | at pickup, before the run starts (so no run ends): the session was given the issue and the claim's recheck finds an earlier live claim (The two queues) | its claim comment on the issue and the shared assignment (the earlier claim wins by the comments' order); its unpushed branch dropped | that another session holds the issue |
| no work left | the pick finds no ticket or issue to take (for an issue, An issue's design, part 1) | nothing | that none is left |
| a second run at the floor | the context figure at the floor when the owner's word gives a second run | no run started | that no run started |
| the handoff | a stop before Done or the merge with no hold in force and no doubt, the context floor's among them | the handoff (The two queues): the work free for the next session | what the handoff's message says |
| the hold's stop | a stop before Done or the merge with an owner's hold on the push or the merge in force (the close's end, or the context floor before it; below) | the handoff's commit, pushed in one case alone, a close at the context floor under a hold on the merge after `pr open` (the close's push is made), and not pushed under a hold on the push at any point, nor under a hold on the merge at a stop before the close; at the close's end under a hold on the merge, no new commit: the pull request's last commit stands, since a new commit would run the required check again; the work claimed; at the close's end under a hold on the merge, every post before the merge, the table full and the required check green, the hold named in the body's Notes (section 8); for a ticket, the hold and the run notes' name: at the close's end under a hold on the merge, in the close comment itself; under a hold on the push, or at a stop before the close's end, in one comment the stop posts on the ticket, which also names the run's tier and whether the run was the Debt cadence's, as the close comment does, since the Debt cadence's count reads a run that ended at this stop (the Debt cadence paragraph of the close checklist); the stop's comment is no post of the posts item, and an issue takes no comment (the fixed texts table); a hold that arises after the close comment is posted is named by an edit of that comment, and in the body's Notes | the hold; at the close's end under a hold on the push, that the body and, for a ticket, the close comment are kept under the run notes |
| the doubt's stop | a doubt the session cannot test, at the close (below) | the ready pull request, the work claimed, the ticket In Progress (a ticket), the doubt in the body's Notes (section 8) and, at a doubt's stop before green, in the last commit's message, that commit pushed (after green no new commit is made: the handoff under The two queues); at the close's end, every post before the merge, the table full and the required check green; for a ticket, the doubt and the run notes' name: at the close's end, in the close comment itself; at the context floor, with the posts left, in one comment the stop posts on the ticket, which also names the run's tier and whether the run was the Debt cadence's, as the close comment does, since the Debt cadence's count reads a run that ended at this stop (the Debt cadence paragraph of the close checklist); an issue takes no comment (the fixed texts table); a doubt that arises after the close comment is posted is named by an edit of that comment, and in the body's Notes | the doubt |

The owner's line, which no session changes: the repository's visibility,
and the owner's own rule store and skills. In the issue queue the triage,
the design of a feature issue, its approval and an issue's re-scope or
cancel are the session's (An issue's design (the session process), and
the design round, above), while a review comment phrased as a question
still waits for the owner's stamp, and a result an "if nothing needs
attention, do X" instruction finds still goes to the owner (the Conduct
law of `AGENTS.md`). The push and the pull request (ready, not draft) are
the session's once the review table has no blank row, and the merge once
the required check is green too (the posts item); the owner reads after
the fact (the owner's ruling, the entry "The push, the pull request and
the merge are the session's on green" in `docs/agents/decisions.md`,
and, for the push and the ready pull request before green, the entry
"One home per enumerated list, the page budget per page, and the law
pass by the Read-first table"). The merge on green is a permission, not
a duty: with a doubt the session cannot test, the pull request stops
short of the merge, with the commit the handoff under The two queues
gives for it. That stop, a doubt's stop, counts as a hold's stop in
three things, as the Words list of `AGENTS.md` (A run) nests it: it ends
the run as a hold's stop on the merge does (the owner's hold on the
merge, below), the work stays claimed, and the owner's later word
decides what follows: the owner merges, closes or hands the work to a
session, or settles the doubt in a later turn to the session that
stopped, whose run then goes on to its close, as after a lift. What it
leaves, the doubt's place among it, is its own row of the stops table,
the doubt's-stop row. An owner's word that holds the push
or the merge (a kickoff instruction, or a later turn of the owner's) is
the owner's word for the run it holds: a hold given
at kickoff holds every run of the session, and a hold given in a later
turn holds from that turn on, the pushes already made standing, each
until a later turn of the owner's lifts it. A stop under a hold is not a
handoff: the work stays claimed (a ticket In Progress with no `Handed
off` label; an issue assigned with no `handed-off` label and no handoff
comment), and no pickup takes it, since the claim stays the account's
and the pickup's lists pass over an assigned issue and a ticket In
Progress with no `Handed off` label. Held work has two successors. The first is the session that
holds it, when a later turn of the owner's lifts the hold: the stop
paused the run, and the same run goes on to its close (the posts item
of the close checklist). The second is a new session the
owner's word points at the held work, which takes it as its own run, as a change with neither ticket
nor issue takes the owner's word (The two queues, below): its branch is
the held branch; on the machine that holds the stopped session's run
notes it reads them, found by the name given in the ticket's comment or
the last commit's message, or in the body where the close's end made no
commit, and writes its own under the next free number (the Words list of
`AGENTS.md`); on another machine it has what a push made alone (the
branch, the last commit's message, or the body where the close's end
made no commit; nothing after a hold on the push: the stops table's
hold's-stop row), and writes the body and, for a ticket, the close
comment again from them where no pull request is open, saying so
(section 8 of The pull request body); with one open, the body stands,
the taker makes the posts left, and it writes a ticket's close comment
from the body's sections and the run notes where it has them, else from
the body alone, saying so. The owner's own push, open of the pull
request or merge of a held branch is the owner's close (the
owner reads after the fact, and a close the owner makes is the
owner's), not a lift: after it, the owner's word to a session says what
remains. An item routed to the owner quotes the ruling that makes it the
owner's; without one it is the project's call.

Under a hold on the push the session, its work done, runs the close
checklist's items that need no pull request (its filings among them:
the tickets or issues it files and the sweep lines it appends, which
name the ticket, the issue or the branch), writes the time table
without its check-to-green row, keeps the body and, for a ticket, the
close comment under the run notes and reads them against the pages
there (the coherence row), then makes the hold's stop (the stops table's
hold's-stop row). What
waits for the lift is the posts item's posts: when a later turn of the
owner's lifts the hold, the session, in the same run, or the new session
the owner's word points at the held work (above), makes them, the pull
request opened ready from the kept body (on another machine, written
again from only what the pushes made before the hold left there, as the
owner's line, above, says of held work's second successor; where no
push came before the hold, the work is on the stopped session's machine
alone); the owner's own push
or open of the pull request is the owner's close (above). A stop before
the close under that hold, the context floor among them, makes the
hold's stop (the stops table); its commit's message is the handoff's
(The two queues), and that message, and for a ticket the comment the
stop posts on the ticket (the stops table), are the durable homes a held
push leaves.

Under a hold on the merge the session runs the close checklist whole and
makes every post before the merge (the posts item of the close
checklist), the body naming the hold, and stops; the owner's merge is the
one step left, and the owner moves the ticket to Done at the merge, or
the next session does at its pickup, reading the merged pull request. A
stop before the close under a hold on the merge, the context floor before
the close among them, makes the hold's stop (the stops table), with no
pull request opened; the ready pull request opens at the close alone, a
close under way at the context floor included (the posts item).

### A lane the session restarts

A builder lane's decision text may change while the lane runs. The
session answers the first change with a message and the second with a
restart, in this order, each step with its reason.

1. The first change: the session writes the changed decision text to
   the next free file of the decision text's series under the run notes
   (the next free number of the series the design round paragraph of
   the Review table section names, its one home), the
   earlier files kept, so the record holds every text the lane was
   told, and sends the live lane one message naming the new file and
   its md5; a lane whose brief quotes its decision text gets the changed
   text in the message instead. Reason: a decision text that moved in a
   message alone leaves the brief's pin false and the record short of
   what the lane was told, and a file rewritten in place moves the text
   under every other holder of that file and drops the first text from
   the record.
2. The second change: the session stops the lane and, once steps 3 to 6
   of A lane the session restarts are done, starts it again from one
   consolidated brief (one brief holding every change to the decision
   text so far) under the `-2` names (the report item of Every brief in
   `docs/agents/briefs.md`), a build lane's included. Reason: a lane whose
   decision text moved twice built against two texts, and its partial
   diff would be audited against a third; a restarted lane under the
   stopped lane's names would write over the stopped lane's record, and
   its gate name may still be in use; a lane started before the discard
   would have its own edits discarded with the stopped lane's, since the
   two share one write set.
3. The stopped lane's gate: once the lane is stopped, never over a live
   lane's work, the session ends the stopped lane's detached gate where
   one runs: `gate wait <gate> --bound 540` to the gate's end, called
   again while it exits 4 (the bound reached, the gate still running);
   the log copied with `gate log` to `receipts/<gate>-stopped.log`; then
   `gate forget <gate>`, which refuses a gate still running or starting.
   Reason: a stopped lane's gate outlives it, and its supervisor goes on
   reading the tree the session is about to restore.
4. The discard's first call: `git restore --source=HEAD --staged
   --worktree -- <paths>`, `<paths>` being every path `git status
   --short` lists under the lane's write set or among its ripples,
   modified, added, deleted or renamed (both paths of a rename), never a
   `??` row (a staged edit, an unstaged edit, a staged delete, a staged
   rename and a staged new file go, each back to HEAD; one path git does
   not know, never created or never added, fails the command whole, exit
   1, nothing restored); then `git status --short` is read. The write set
   is the files the lane's brief names; the ripples are named by kind,
   the `.cabal` file hpack rewrote, the files `nix fmt` lists in its log
   (the lane's `fmt` step log under `receipts/`), and the files the
   compiler forced and the test module a fenced move brought, both named
   in the lane's report, never a status row
   read as a ripple, since a row does not say whose edit it holds; the
   stopped lane's commits stay and the restarted lane builds on them,
   while the discarded diff is audited by no one. Reason: a discard from
   the index alone (`git checkout --`) leaves a staged edit in the tree,
   and a restore over the modified and added rows alone leaves a staged
   delete and a staged rename, so the restarted lane would build on
   unaudited work.
5. The discard's second call: `git clean -f -- <untracked>`, never
   chained with the first, `<untracked>` being the `??` rows among the
   lane's paths (an untracked file goes; a tracked or absent path is
   passed over); then `git status --short` is read again, and it is empty
   of the lane's paths. Reason: `git clean` passes over a staged new
   file, which is why the restore comes first.
6. The orphans: stopping a lane that itself delegated does not stop its
   agents, so after any stop the session lists the live agents and stops
   the orphans by id. Reason: an agent a stopped lane started goes on
   editing the tree under no brief.

### The two queues

The tracker's tickets are the project's sessions' queue. This repository's
issues are the owner's own sessions' queue, and those sessions do not
reach the tracker (the Words list of `AGENTS.md` says which session is
which: by what its harness reaches). A ticket may overlap an issue (the
same command or the same fix asked for twice); the ticket names the issue
in a comment on the tracker, written as `#N` by the session that files
the ticket or first finds the overlap, never the reverse: no ticket id
reaches this repository. The claim rule keeps the two queues off one piece
of work.

The fixed texts table: the comments a session posts on an issue it claims
or hands off, and the labels it sets, are these and no others, each fixed,
since no claim or handoff carries a session's own words to a public issue
(nothing checks a comment posted through `gh` for a private term or a
ticket id); an issue the session files and a sweep issue's lines are its
own words, bound by the Output law (the readings table's opening
paragraph); a commit message is the session's own words too, read
before the commit against its rules, whose one home is the durable
homes item of the Words list of `AGENTS.md`. Every
other place that names a fixed text points here.

| the text | its words | why it is fixed |
| --- | --- | --- |
| the claim comment | `In progress: a session took this issue; its pull request will close it.` | a project session posts it too, and a project session's context carries the tracker's ids |
| the handoff comment | `Handed off: the branch issue-<N> holds what landed; its last commit says what is next.`, the issue's number in `<N>`, the one way two handoff comments differ | the claim's recheck matches its text: a claim comment later than every handoff comment is a live claim |
| the label `handed-off` | set at an issue's handoff, removed at the next claim (`gh issue edit N --add-label handed-off`, `gh issue edit N --remove-label handed-off`; the session creates the label first when the repository has none, `gh label create handed-off`) | the half a pickup filters by |
| the label `sweep` | set on a sweep issue at its filing (`gh label create sweep` first when the repository has none) | the sweep pick reads it |
| `Closes #N` | in the pull request body of the work that closes the issue | the merge closes the issue, so no comment is posted at a close |

A ticket's handoff label on the tracker is `Handed off`, and a ticket's
comments are the session's own words, since the tracker is not public.

The branch table: the branch, by the session's work, after `git fetch
origin`; every other place that names a branch or its source points here:

| the work | the branch | its source |
| --- | --- | --- |
| a ticket | the branch its handoff comment names, when the ticket was labelled `Handed off` at pickup (the label read before the pickup removes it); else a branch the session names at pickup (its first comment names the branch either way) | `origin/<that branch>` for a handed-off ticket; else `origin/<base>` (the profile's default base); in either, `origin/issue-<N>` merged in (`git merge origin/issue-<N>`) whenever that branch exists on the remote, even when the issue lacks the `handed-off` label |
| an issue | `issue-<N>`, the issue's number in `<N>` | `origin/issue-<N>` when it exists, else `origin/<base>` |
| a change with neither ticket nor issue | the branch the owner's word names | `origin/<branch>` (`<branch>` the branch the word names) when it exists on the remote and its tip is not already in `origin/<base>` (`git merge-base --is-ancestor origin/<branch> origin/<base>` exits 1; the repository merges with merge commits, which the test reads; a squash or a rebase merge would defeat it; a merged branch's name is cut fresh), else `origin/<base>`; a push to an existing name is then a fast-forward; an overlapping issue's `origin/issue-<N>` merged in when it exists |
| a second run of a session | its work's row | its work's row |
| the successor of held work | the held branch | the held branch, as the owner's line says |

- The claim rule, the same from either queue: a session that takes an
  issue alone, a ticket with each issue the ticket overlaps, or a change
  with neither ticket nor issue with each open, unassigned issue the
  change overlaps, claims each such issue in three steps.
  1. It assigns the issue to the owner's account (`gh issue edit N
     --add-assignee @me`); every session runs as that account, so the
     assignee is the claim's machine-readable half. An issue labelled
     `handed-off` loses the label here. The branch is the branch table's
     (above), by the session's work.
  2. It posts the claim comment (the table above), the claim's readable
     half.
  3. It reads the issue's comments again (`gh issue view N --comments`).
     A claim comment later than every handoff comment (the fixed texts
     table above) is a live
     claim, and an earlier live claim wins: the session leaves the
     assignment (it is the earlier claim's too, one account), leaves its
     own comment and posts nothing more on the issue (it holds no claim,
     so it hands nothing off; its own unpushed branch, when it made one,
     is dropped). What it does next is its kind of work's. A session that took
     the issue alone picks again by the same rules, reading the open
     issues again (the lost issue now has an assignee, so the lists pass
     over it), or, given the issue by the owner's word, makes the
     lost-claim stop (the stops table of the session process). A session
     that took a ticket skips the ticket, as the pickup's-half table
     below says. A session whose work is a change with neither ticket
     nor issue holds no claim on the lost issue and goes on with its
     change; its pull request body's section 4 names the issue as an
     overlap it did not claim, with no `Closes #M`. The assignee cannot tell an earlier claim from a later one, since both
     are the one account; the comments' order can.

- The pickup's-half table: a session taking a ticket reads the
  ticket's comments for each issue the ticket overlaps, then that
  issue's state, assignee and labels (`gh issue view N --json
  state,assignees,labels`), and acts as this table says for each, the
  first row that fits winning.

  | the ticket's issue is | the session does |
  | --- | --- |
  | any state, the ticket labelled `Handed off` and the ticket's comments naming its earlier session's claim of the issue | takes the ticket as the pickup row says (a ticket's handoff leaves its issue assigned, and the ticket's own label says the work is free) |
  | open and unassigned, the ticket labelled `Handed off` and no claim named (the overlap found after the pickup) | takes the ticket and claims the issue by the claim rule first |
  | open and assigned, the ticket labelled `Handed off` and no claim named | skips the ticket for the next one, with one comment naming the issue and its assignment (a session of the other queue holds the issue); the label stays |
  | closed, the ticket labelled `Handed off` and no claim named | takes the ticket, reading the pull request that closed the issue before its first build |
  | open and assigned | skips the ticket for the next one: no session of the project holds the ticket (it would be In Progress), so a session of the other queue took the issue; it leaves one comment on the ticket naming the issue and its assignment, when none says so yet, so the board says why the ticket waits |
  | open, unassigned, labelled `handed-off` | claims the issue by the claim rule (its branch as the branch table says) before it moves the ticket to In Progress; its first comment on the ticket names the branch; a lost recheck leaves the ticket Ready and skips it as the row for an assigned issue says |
  | open and unassigned | claims the issue by the claim rule (its branch as the branch table says) before it moves the ticket to In Progress, so a lost recheck leaves the ticket Ready and skips it as the row for an assigned issue says |
  | closed, the ticket's block not done | takes the ticket as any ticket, reading the pull request that closed the issue before its first build; what remains of the ticket's block is the ticket |
  | closed, nothing of the block left | marks the ticket a duplicate of that pull request's issue, with a comment naming the pull request, since no run of the project built it (the filing rule's own word for a ticket a sweep absorbed) |
  | none: the ticket's comments name no issue | none to claim: it takes the ticket as the pickup row says |

  A ticket with several overlapping issues: every issue's row is read
  before any claim is made, and a row that skips the ticket wins, the
  ticket skipped before any claim; a lost recheck on one issue after
  a claim on another skips the ticket as that issue's row says and
  hands off each issue already claimed, by the per-queue table's
  issue row below (the label `handed-off`, the handoff comment, the
  assignment removed last), so no issue stays claimed by a session
  that holds nothing.

- The handoff, for every queue, at a stop before Done or the merge with no
  hold in force and no doubt (the stops table; an open pull request from
  the branch is part of what landed), by a session that holds the work
  (for an issue, its live claim: its own claim comment, the earliest after
  the last handoff comment), in this order. First the commit of what
  landed, its message carrying the items below, by the command the
  pathspec bullet of the Git and gates law of `AGENTS.md` names:
  through the tool's own `commit` where the installed tool has it
  (`agent-session-tools commit --help` exits 0), the message written
  to a file under the run notes, then `agent-session-tools commit
  --message-file <file> -- <the files it changed or created>` (what it
  stages, a new path among it, refuses and reads back: the `commit`
  bullet under Writes of `docs/agents/cli.md`; the message's rules:
  the durable-homes item of the Words list of `AGENTS.md`); where the installed tool lacks it, by
  hand in two calls, one each: `git add -- <the files it created>`,
  since git does not know a new file until it is added and a pathspec
  commit that names one fails whole (one reader's spike: `error:
  pathspec 'new.txt' did not match any file(s) known to git`, exit 1,
  nothing committed), then `git commit -F <file> -- <the files it
  changed or created>`, the pathspec bullet's hand form (a commit
  names its files, never the whole index, so a file another hand left
  staged stays out of it); when the session changed no file of its
  own, `git commit --allow-empty --only -m <the message>` in their
  place, an empty commit that leaves the index alone, made by git
  whether or not the installed tool has `commit`, which has no empty
  form (the lane's spike: with a foreign file staged it exited 0, the
  commit empty, the file still staged, where a bare `git commit
  --allow-empty` committed that file). A lane's diff the session
  commits itself (a fix lane's) goes the same way (that pathspec
  bullet). Every other
  place that commits at a stop, or after a lane where no context figure
  prints (a per-lane commit under the context floor), makes this commit,
  with the same message, since any of them may be the last the session
  makes. A stop makes it as follows: a hold's stop before the close's
  end, a doubt's stop before green, and a hold's stop at the close's end
  under a hold on the push (the body kept; no pull request exists, so no
  check runs) make this commit; a hold's stop at the close's end under a
  hold on the merge, and a doubt's stop after green, make no new commit:
  the pull request's last commit stands, since a new commit would run the
  required check again. The last commit's message, or, where the close's
  end made no commit, the body's Notes (section 8 of The pull request
  body), carries, in every queue, the items below; no other list of them
  exists on the pages:
  - what is next;
  - the run notes' directory name under the notes root, so a successor
    on the same machine finds the stopping session's record, for an issue
    or a change with neither ticket nor issue (never a path: a private
    path reaches no issue); a ticket's run notes are named on the ticket
    alone, as the Words list of `AGENTS.md` (the run notes) says;
  - for an issue, its decision text whole, the last file of its series
    (An issue's design, below, part 2; the series: the design round
    paragraph of the Review table section; a `Sweep:` issue has its
    lines instead), since run notes stay on one machine;
  - for a change with neither ticket nor issue, the owner's word
    verbatim (it takes the place of its block), except a term the
    Output law bars, replaced by
    its kind in brackets (`[a ticket id]`) and named as replaced, the
    verbatim word kept under the run notes, since a successor on another
    machine has only what a push made (the branch and this message once
    the handoff pushes; under a hold on the push, only what pushes before
    the hold made);
  - the hold, where an owner's hold is in force, and the doubt, at a
    doubt's stop before green (the stops table);
  - at a close's end under a hold on the push, that the body and, for a
    ticket, the close comment are kept under the run notes;
  - at a stop at the close with posts left, the posts left;
  - in a second run, that the run is the session's second (the row `one
    run per session`).

  Then the push of the branch, so the next session, on any machine, can
  take it (the pre-push scan reads the commits about to leave and every
  tracked file as it is on disk; this push is not the
  owner's-line push, which comes with the ready pull request at the close:
  the posts item). The per-queue table, what each queue does after the
  push:

  | the queue | after the push |
  | --- | --- |
  | a ticket | a handoff comment on the ticket (what landed, the branch, what is next, the run notes' directory name, for a bundled pull request the other tickets sharing the branch, and, at a stop at the close with posts left, the posts left, in the session's own words), the label `Handed off`, the ticket left In Progress; each issue it claimed stays assigned, since a ticket's handoff is the ticket's, never the issue's |
  | an issue | the label `handed-off`, then the handoff comment (the fixed texts table above), and last the assignment removed (`gh issue edit N --remove-assignee @me`), so a handoff cut short leaves the issue held, never free with a live claim |
  | a change with neither ticket nor issue | nothing: no label, no comment, no assignment, since no queue holds the work, and the next session finds the branch by the owner's word that names it |

  The next session starts run notes of its own from the branch, except a
  second run taking its own first run's handoff, which keeps that run's
  notes (the row `one run per session`). A taker of a branch with an open
  pull request keeps a full table, its rounds' receipts standing, and
  makes the posts left; it refills the table only where a row is blank.
- A session whose work is a change with neither ticket nor issue works
  on the branch the branch table gives it (above). Its pickup rule is
  the owner's word, a kickoff instruction or a later turn of the owner's
  (the Words list of `AGENTS.md`), and that word takes the place of its
  block, the declaration of what the change adds: the pickup's read
  of the decisions log takes its words from it. Its tier is the one the
  tiers paragraph gives it. It
  reads the rows and the items as the readings table below says for a
  session whose work is an issue, with no issue of its own to claim, to
  label or to comment on; each open, unassigned issue the change overlaps (found by part 1's
  read of An issue's design, run at its pickup to a file under /tmp
  as part 1 says, since the owner's word names no issue) it claims by
  the claim rule, as a ticket's overlapping issues are claimed, every
  such issue read before any claim as the pickup's-half table's last
  paragraph says; an issue the
  handed-off branch's session claimed stays claimed. Its handoff is the
  handoff above, its row of the per-queue table. Its pull request body
  holds what the readings table sends there for an issue (The pull
  request body, below, says which section holds each).

The readings table: a session whose work is an issue reads the session
process's rows and the close checklist's items as this table says; a
word the table leaves out is read as written. A text such a session
posts to an issue itself (an issue it files, a sweep issue's lines) is
its own, bound by the Output law's list, which it reads against before it
posts; no command checks a text posted to an issue.

| the row or the item says | a session whose work is an issue reads |
| --- | --- |
| a ticket In Progress whose pull request the owner merged is moved to Done first | nothing: no tracker |
| the next ticket by the project's rule in the tracker | the issue the session was given; else the pick of An issue's design (below): the handed-off issue updated longest ago, else the first by the triage rule; no comment is read to pick an issue, and the claim's recheck reads the claimed issue's comments |
| each overlapping issue read first, the skip and the lost recheck | no overlapping issue to read at the pick: the issue is the work, and the claim rule's own recheck decides. A second open issue whose ask, whole or in part, the decision text comes to cover (found in the pick's file of part 1, or, for an issue the session was given, by part 1's command, run then to a file under /tmp as part 1 says) is not claimed, and no `Closes #M` is written for it (unlike a ticket or a change with neither, which claims each open, unassigned issue it overlaps: the Process law of `AGENTS.md`). The text names it as an overlap, `#M` beside the session's own issue `#N` in the issue item of An issue's design, part 2, with the part of `#M`'s ask the build covers, and the body's section 4 quotes the text, so the merged pull request names `#M`. `#M`'s state in that file decides which rule applies: with `#M` unassigned and not labelled `handed-off`, the need the two asks share is built as the first issue's own ask (what the build covers of `#M`'s ask beyond that need is a widening, part 3); with `#M` assigned or labelled `handed-off` (a build under way), the part that needs the shared thing is the fourth ground's (part 3: a split filed `blocked by #M`), not this row's. The second issue is left to its own session, which judges `#M` by part 3's first ground, reading the tree (what exists already does it). Before the first issue's merge no read shows the overlap to a session that picks `#M`; that gap stands in the place of a claim rule for a second issue, as the entry "A reader names its repository by `-C`, a lane mends a red its edit raised on an older line, the design round fills every slot and keeps its reviewed text, a split that waits on another issue is a fourth ground, a second issue an issue session's text covers is an overlap claimed by no rule, its shared need built as the first issue's own ask, the handoff commits through `commit`, and the merge law runs through `pr update`" accepts |
| move it to In Progress and leave the first comment (the pickup row's list) | the claim rule above; the tier, the run notes' directory name and a second run's marker go in the pull request body (section 1), the block it starts from is the decision text (section 4), the issue it claimed is `Closes #N` (section 1), and the branch is the branch table's, the pull request's head, named nowhere else; the checkout's state at pickup goes in the body's Notes section (The pull request body, section 8) and in the run notes' log, never in the claim comment, whose text is fixed; any status row at pickup is the dirty-tree stop (the stops table of the session process), before the claim; the first comment's draw, and its read of the cadence's last close, have no place: an issue's pick is An issue's design's (part 1), its triage counts going in the decision text, and a change with neither ticket nor issue takes the work its owner's word names |
| the tier, read at pickup from the ticket, and the first comment that names it | the issue's title (`Sweep:` is a sweep run); the pull request body names the tier |
| the ticket's block and the design document's section | for a `Sweep:` issue, its lines are the block (the Words list of `AGENTS.md`, A ticket's block), and the pickup's read of the decisions log takes the words of each line's file or of the command its file serves, as the pickup row says for a sweep ticket; for any other issue, the decision text the session writes at pickup, which is the design (An issue's design, below), the pickup's read of the decisions log taking its words from the body and from that text (the commands they name and each such command's module, as the pickup row says for a ticket's command), and a Refused hit engaged or the decision text changed within the filer's ask; there is no design document |
| the handoff comment, the label `Handed off` and the ticket left In Progress | the handoff above |
| a ticket; a ticket to file | its issue; an issue to file, its blockers written as `blocked by #N` in its body, with no priority and no size, since the issue pick's triage rule (part 1 of An issue's design, below) reads neither |
| the Ready sweep ticket of a kind, in the Debt milestone | the open issue titled `Sweep: <kind>`, labelled `sweep` (the fixed texts table), not assigned and not labelled `handed-off`, filed when none is; a sweep issue that is assigned or handed off has a run started and takes no new lines; its lines go in its body and name the pull request whose close found them, never a ticket. At its filing, before that pull request exists, a line names the issue whose run found it, or the branch for a change with neither ticket nor issue. The close of the session that opens the pull request puts the pull request's number in that place right after `pr open`: a post of the close, which a close at the floor finishes too, and an edit of the run's own line, which a sweep issue in any state takes, since it adds no new line. A run that stops before its pull request opens (any of a run's ends short of the merge: the Words list of `AGENTS.md`, A run) leaves the issue's number or the branch's name for that close to replace. The issue's number or the branch's name stays in one case: where the owner opens the pull request, the owner's own close being the end (the owner's line) |
| the ticket's close comment (the posts item of the close checklist) | the pull request body carries its items (the run notes' name: section 1; the run's tier: section 1; whether the run was the Debt cadence's: none, since an issue session has no Debt cadence (the table's last row); each item routed to the owner and the ruling it quotes: section 4; a hold or a doubt in force: section 8; the time table and the named change: section 6; the census verdict lines and the candidates: section 7); the `pr` commands check the body before they post, and no command checks a text posted to an issue |
| the close comment's friction list | the pull request body's Notes section; the read of the lists posted since the last page change follows the time table item's rule for both sessions, and an issue session reads the merged pull request bodies alone, since the tracker's close comments are out of its reach, which its pull request body says (section 8) |
| the previous close comment's candidate list | the most recently merged pull request whose body holds, at any level, a heading whose words after any section number start `Census` (the close's census section, its verdict lines and its candidates, sits under such a heading), found by the two commands of the paragraph after this table over the fifty merged pull requests gh lists; a ticket's pull request carries none, its list being the tracker's, which an issue session cannot read; with none found among the fifty, the candidates are judged fresh and the body says so (section 7) |
| the tracker, in the Census item | the repository's issues |
| a ticket that already covers the procedure takes a comment with the row's counts, in the Census item | the pull request body names the covering issue as `#N` with the row's counts; no comment on the issue |
| every ticket of the repository, in the theorem read | every open issue, at a sweep run's close; a finding goes in the sweep run's pull request body (section 7), which names the issue as `#N`, never in an issue comment; each issue judged as An issue's design (below), part 2, judges one (the three tests a feature issue's alone, its recurrence as the theorem read's recurrence test says; a fix, a test or a page judged by whether it mends what the tree holds), so an issue that no census row names is not by that alone a re-scope; the read acts on no issue: it names in the sweep run's pull request body each issue it would re-scope or cancel, and the ground, a record for the owner, and the session that later picks such an issue judges it afresh (An issue's design, part 3); a split is a new issue, filed by the session that re-scopes the issue it comes from, while the theorem read files none and names the split among the re-scopes in its body; the sweep run's close also makes the design round's count (the design round paragraph of the Review table section) |
| the last audit's entry, in the Debt item's TODO age | the previous sweep run's merge, or `none yet` when no sweep run has merged, which the body's line for the Debt item then says |
| the design item, the milestone item, the audit item, the pickup's Debt cadence | the project's sessions' alone; the architecture conformance row names the four, each with `no tracker` |

The four reads of merged pull request bodies, the candidate list's (the
row above), the friction lists' (the time table item of the close
checklist, below), the design round's count (the design round
paragraph of the Review table section) and the audit's window (the audit
item of the close checklist, below), share one file and the commands below, each on one line:

```
gh pr list --state merged --limit 50 --json number,mergedAt,body > <run notes>/merged.json
jq -r 'first(sort_by(.mergedAt) | reverse | .[] | select(.body | split("\n") | any(test("^#+ [0-9. ]*Census"))) | .number)' <run notes>/merged.json
```

The first saves the fifty merged pull requests gh returns, each with its
merge time and its body, to a file under the run notes, so no body
enters the session's context until it is picked; gh returns the fifty
most recently created of the merged pull requests, by its own query
order (one reader's observation under `GH_DEBUG=api`, no documentation
page), so a pull request created before the fiftieth and merged after it
is outside the file, and with fifty or fewer merged every one is in it.
The second prints the number of the most recently merged among them
whose body holds the heading, testing each line of a body at its start,
or prints nothing (the lane's spike over this repository: the first
command wrote the file, exit 0; the second printed one number, the one
body holding `## 7. Census`). The friction read takes the same file: the
bodies whose `mergedAt` is at or after the anchor's time in UTC (the time
table item gives the anchor), newest first, their Notes sections, each
read by its number (`jq -r '.[] | select(.number == <N>) | .body' <run notes>/merged.json`).
The design round's count takes it too. The last sweep run's pull
request is the most recently merged one whose body holds a line that
starts `Design rounds:`; the second command with `^Design rounds:` in
the place of the heading's pattern and `"\(.number) \(.mergedAt)"` in
the place of `.number` prints its number and its merge time, or nothing
when no body holds the line (the session's spikes over written files: it
printed `69 2026-12-25T10:00:00Z`, the newer of the two holding the
line, and nothing over a file holding none, exit 0 each time); that
number is the `#<M>` of the sweep run's own line, and the sweep run's
close reads that body's own `Design rounds:` line. The window is every pull request
merged after that time (every one in the file when none is found); one
line prints the number and the design round's column head of each body
in it that has one, matching the head only as a cell of a table line, so
no body enters the session's context and a head named in prose is not
counted:

```
jq -r --arg after '<the merge time, or empty>' '.[] | select(.mergedAt > $after) | .number as $n | .body | split("\n") | map(select(test("^\\|.*\\| *rd \\((amended|unchanged)\\)[^|]*\\|"))) | first // empty | "\($n) \(capture("\\| *rd \\((?<v>amended|unchanged)\\)").v)"' <run notes>/merged.json
```

(the session's spike over a written file of seven bodies: it printed the
four in the window holding a head, a padded cell and a cell with a note
after the head among them, and left out the one before the window, the
one with no head and a Notes paragraph naming both heads in prose). More than fifty merged since the
last sweep run leaves the oldest out of the count.

### The pull request body

The body is the close's receipt for every queue: `pr open` posts it
(ready, never draft) and `pr body` rewrites it, each checking it before
the post. Its sections, in this order, and what each holds; every other
place that puts an item in the body points here, and the item goes in
the section whose cell names it. Sections 6 and 7 and section 8's
friction list are for an issue or a change with neither ticket nor
issue; a ticket's go in its close comment on the ticket (the posts item
of the close checklist), so a ticket's pull request carries no Census
heading:

| section | what it holds |
| --- | --- |
| 1. What this changes | the change in words; the tier and what set it (the ticket, or the issue's title); for an issue or a change with neither ticket nor issue, the run notes' directory name and, in a second run, that the run is the session's second; for a change with neither, the owner's word verbatim (it stands in the place of its block), except a term the Output law bars, replaced by its kind in brackets (`[a ticket id]`) and named as replaced, the verbatim word kept under the run notes; the commits above the base, each by hash with the stage of the time table that made it; `Closes #N` for each issue the work claimed (its own, or each overlapping issue a ticket or a change with neither claimed) |
| 2. Review table | the table with a cell in every row, a column per round, a re-pass's head carrying the count of files its delta changes (`rr2 (48 files)`), so the audit reads reader counts against delta sizes, and one for the design round where one ran (its head `rd (amended)` or `rd (unchanged)`), the readers' model and reasoning-effort setting once per model used, a reader run at another setting named in its model's line, the law pass cell's paths that put each document there and, in a re-pass's column, the grouped reader that read each, the readability groups by name and the readers' counts (in a re-pass's column, with each reader's stops per file of its group beside the group's count of stops), the rows' reader a large diff's or a large delta's rows shared, named in each of those rows' cells, and the red seen first for each behaviour fix (the miss loop and test honesty rows), and the line under the table saying what stopped the re-passes and that the last pass followed |
| 3. Shape lines | one line per new shape, as the shape-check row says, or that there is none |
| 4. Decisions and deviations | for an issue, the decision text whole, the last file of its series (An issue's design, part 2; the series: the design round paragraph of the Review table section), with a re-scope's or a cancel's reason and what the ask held that the build leaves out; a `Sweep:` issue's triage counts and each sweep line left out with why; for a ticket, the session's choices beyond the block, each named in the entry; for a change with neither, the session's choices beyond the owner's word; an item routed to the owner with the ruling it quotes, or that none was |
| 5. Close checklist | the architecture conformance row's log: each item of the close checklist with its result, the filings (tickets, issues and sweep lines, an issue as `#N`), and each dropped `Not fixed` line with its reason; for an issue or a change with neither ticket nor issue, the four tracker items the readings table under The two queues leaves to the project's sessions (that table's last row), each written `no tracker`, and the TODO age's anchor (that table's row "the last audit's entry, in the Debt item's TODO age") |
| 6. Time table | the time table with its check-to-green row (written after green) and the named change for the next run (the time table item of the close checklist) |
| 7. Census | the two verdict lines and each candidate with its verdict (the Census item); for a sweep run, the theorem read's findings, each issue as `#N`, and the `Design rounds:` line |
| 8. Notes | the checkout's state at pickup, for an issue or a change with neither, always (a clean read written `no row`); the friction list; a hold or a doubt in force; what is next and the posts left, where the close's end made no commit (the message list's items go here then); a second run's marker for a ticket where the close's end made no commit (else in its last commit message; section 1 holds it for an issue or a change with neither); a successor's note that the body was written again from what a push made (the owner's line, on held work's second successor); an issue session's note that the tracker's close comments are out of its reach; a lane's slip of the edit rule, with the lines the session re-made or found equal (the row `a lane` of the session process); any other note the close has, the section present for a ticket only when it has a note |

### An issue's design

Other projects' sessions file issues for their one need, and the tool
serves every project, so an issue's body is the reason for the work, not
its spec, except a `Sweep:` issue's, whose lines are its spec: the
session decides what is built, in three parts, each with its reason.

1. The pick. The session reads the open issues once, whole, to a file of
   its own (`gh issue list --state open --limit 200 --json
   number,title,body,labels,assignees,updatedAt > <file>`): a file of the
   session's own under /tmp, since the run notes, named for the issue
   the pick finds, do not exist yet; read
   whole, since the pick needs the bodies, the labels and the assignees
   together. It reads them again after a lost recheck, since the file
   then no longer shows the lost issue's assignee. Until the run notes
   exist, the first of the two commands under The two queues' readings
   table writes its file beside that one; once they exist, the session
   runs that command once more to `<run notes>/merged.json`, the file
   the close's reads take, and again at the friction read (the time
   table item), since a pull request merged during the run is
   outside the pick-time file. From the file: the issue
   labelled `handed-off` with no assignee updated longest ago; else,
   among the issues with no assignee and no `handed-off` label, the
   first by the triage rule, which passes over an issue whose body says
   `blocked by #M` of an issue still open in the file. The triage rule:
   - recurrence first: from `census commands`, run at the pick, the
     largest sessions count among the census rows the issue covers, the
     rows an issue covers being those whose candidate line in the newest
     merged pull request body with a Census heading names it; an issue no
     candidate line names counts zero;
   - then the count of open issues whose bodies say `blocked by #N` of
     it;
   - then age, the lower number first, which breaks only a tie.

   Reason: recurrence is the theorem's first test; the more open work
   waits on an issue, the more its build unblocks; and a low number says
   when an issue was filed, not what it is worth, so it is a queue, not
   a reason. The counts go in the decision text once the run notes exist
   (`none: given` or `none: handed off` where no triage ran; for a
   `Sweep:` issue, which has no decision text, in its pull request
   body, section 4); with no issue left to pick, the session makes the stop the
   stops table of the session process names "no work left".
2. The decision text, which is the design. Written at pickup under the
   run notes, it holds:
   - the issue, cited as `#N` alone, its body and title never quoted,
     and an overlapping second issue as `#M` beside it, the same way,
     with the part of `#M`'s ask the build covers (the shared need;
     what beyond it is a widening, part 3), read from `#M`'s body in
     the pick's file (the readings table's overlap row under The two
     queues), since
     the text leaves the machine in commit messages the pre-push
     scan reads and in bodies the `pr` commands' pre-checks read, and a
     body may hold another project's terms;
   - the filer's ask, read from the body (the pick's own file, part
     1's, which holds the bodies; for an issue the session was given,
     which runs no pick, `gh issue view N --json body`) and from the
     issue's comments, read apart (`gh issue view N --comments`, which
     in a shell with no terminal prints the comments and not the body:
     two readers' spikes): the need stated and the behaviour asked of
     the tool, never the shape proposed;
   - the triage counts;
   - for a feature issue, the class of procedure the ask stands for and
     the theorem's three tests applied to it: recurrence as the theorem
     read's recurrence test says, law and generic as that read says (the
     close checklist);
   - for a feature issue, the null: do nothing, or use what exists (a
     command, a flag, a profile key or a page the tree has);
   - for a feature issue, what is profile data and what is code;
   - for a feature issue, the shape: the types, the modules and their
     layers, the effects, the flags, the exits, the request count, the
     state files, and each parse with the library that owns it;
   - the decisions entries it engages;
   - for a feature issue, the design round's state: `rd: not run`,
     `rd: passed`, `rd: re-scoped` or `rd: cancelled` (part 3), a run
     state followed by `amended` or `unchanged` (the design round
     paragraph of the Review table section), naming its findings file
     by the run notes' name and the file's, since run notes stay on
     one machine.

   A fix's text holds the four items not marked for a feature issue
   (the issue, the ask, the triage counts, the entries) and, when it
   makes one, the re-scope, the cancel or the widening (part 3), and
   leaves the marked items out, since a page of empty items buys a fix
   nothing. A feature issue is one whose build adds a command, a flag, a
   state file or a profile key; every other issue (a fix, a test, a
   page, a split, or a change of behaviour through what exists) is a fix
   in this part's sense; an issue doing a feature's work and a fix's,
   or a fix found mid-build to need one of those, is a feature issue
   from then on: its text gains the marked items at once, `rd: not run`
   among them, and its design round (the Review table section) runs
   before more is built. Reason: the text is the one place the design
   lives, so it leaves the machine: it is quoted whole in the pull
   request body and in every commit the handoff under The two queues
   names as carrying its message, since run notes stay on one machine; a
   session that takes a handed-off issue adopts the text from that
   message, and, for a feature issue, runs the design round only where
   the text says `rd: not run` and records no cancel. After the merge it
   is history there and in the decisions entry, and no design document is
   kept.
3. A widening, a re-scope and a cancel. A build that covers the filer's
   whole ask and more is the session's decision, recorded in the
   decision text and the entry (a widening). A gap that an amendment
   within the ask closes (a part of the ask the design missed; a project
   fact the design put in code, moved to profile data) is closed by
   amending the decision text. A widening or an amendment made after a
   feature issue's design round has run is recorded in the decision
   text and the entry, and the round does not run again (it has no
   re-pass). The session re-scopes or cancels the
   issue itself, as a project session re-scopes or cancels a ticket,
   when it finds one of four things and no amendment within the ask
   mends it:
   - a part of the ask needs no build: what exists already does it, or,
     for a fix, a test or a page, it mends nothing the tree holds wrong
     (a feature's new part is judged by the three tests and the null,
     the next two grounds);
   - a feature issue's design fails one of the three tests;
   - the null holds: the simplest alternative (do nothing, or use what
     exists) stands unrefuted;
   - a part of the ask needs another open issue's build first (a part
     that needs a command another open issue builds, or a read such a
     command would give; a need shared with an open issue that is
     assigned or labelled `handed-off`, a build under way, is this
     ground's, where one shared with an unassigned issue with no such
     label is the overlap row's of the readings table, built now): it
     is left out as a
     split, filed `blocked by #M`, the decision text naming the issue
     it waits on.

   It may find it at the design or at any point before the merge, a
   fix's build included. It cancels when nothing of the ask is left to
   build, and re-scopes otherwise. The decision text records the
   re-scope or the cancel and why; a feature issue's design round state
   reads `rd: re-scoped, amended` or `rd: cancelled, amended` only where
   the round's rulings made the re-scope or the cancel (a ruling that
   makes either changes the text); a design narrowed before its
   round keeps `rd: not run`, so the round reads the narrowed text, and a
   design cancelled before its round runs no round and keeps
   `rd: not run`.
   - A re-scope: the build covers what the design covers; the pull
     request body says `Closes #N`, and the body and the decisions entry
     name what the ask held that the build leaves out, and why; a part
     left out that is worth building on its own (a split: a part of the
     ask that is a need of its own, separable from what the build
     covers, to be judged as an issue of its own) is filed as an issue of
     its own.
   - A cancel: the pull request carries the decisions entry alone (or,
     inside a pull request with other work, the entry among it), its
     body saying `Closes #N` and stating the reason; the entry lands
     nowhere else, which is why a cancel still takes a pull request. A
     pull request carrying the entry alone fills the review table as the
     matrix's entry-alone column says (the Review table section).
   - Work already committed that the re-scope or the cancel drops is
     taken out by follow-up commits (a `git revert` where a whole commit
     goes), never by rewriting pushed history; an open pull request of
     the branch carries the change, its body rewritten by `pr body`.
   - In both, the merge closes the issue through `Closes #N`, and the
     issue's page shows the merged pull request, where the filer reads
     the reason; the session posts no comment on the issue for either.

   A session whose work is a ticket, whose build covers less than the
   overlapping issue's ask, makes that issue's re-scope the same way in
   its own pull request. A sweep run's theorem read acts on no issue,
   since it holds no claim on one: it names in its pull request body
   each issue it would re-scope or cancel, and the ground, a record for
   the owner; a split it finds is named so among the re-scopes, never
   filed, since a split is filed by the session that makes the re-scope
   above; and the session that later picks such an
   issue judges it afresh by part 2 and this part, as it would with no
   naming. A sweep run leaves a line of its own sweep issue out of its
   build on a Refused hit at the pickup that it does not engage (the
   pickup and claim row of the session process's table), or on one of
   the four grounds above at any point before the merge, its pull request
   body and entry naming the line and why; a line still worth building is
   filed as an issue of its own, since the merge closes the sweep issue.
   Reason: a project session re-scopes or cancels a ticket itself, with the
   reason recorded, and an issue has no reason to differ; the one law
   such a step must meet, that no comment a session posts on an issue
   carries its own words, since nothing checks a comment posted through
   `gh`, is met by posting none: the reason lives in the entry and the
   pull request body, and the issue's closed event names the merged pull
   request as its closer, which is how the Census item tells the closure
   as a session's.

## Close checklist

Run by the session that closes a ticket, a sweep run's close included,
its posts item last (the close comment among those posts is the session's
last comment on the ticket, except the comment that a stop before the
close's end, or under a hold on the push at the close's end, posts: the
stops table); two closes run more: the close that brings a milestone to
100% (the milestone item below reads the figure) and the close of the
Debt cadence's run, whatever its tier, run the theorem read, and the
second writes the audit too (the theorem read's triggers have their
home in the item Tickets against the theorem, and the audit's in the
audit item, below). The checklist is logged in the
review table's architecture conformance row. A finding outside the closing
ticket's scope goes by the filing rule below (a ticket, or a line of a
sweep ticket), never a fix inside another ticket; a defect inside the
scope is fixed in the close. The close
reads each line of the `Not fixed` section of every fix lane's list of
fixes: one inside the change's scope is fixed in the close; one outside
it is filed by the filing rule; one that names no defect is dropped, its
reason in the body (section 5). The close reads every reader's JUDGMENT
findings too (JUDGMENT: the findings form's word, in
`docs/agents/briefs.md`, for a finding outside the change's scope or a
call for the session; the session tells the two apart as it reads each:
the first is filed by the filing rule, the second decided in the close),
so no finding waits in the run notes for a later sweep run to find it.
The filing rule: a finding that needs a decision, a test of its own (a
behaviour fix always does, seen red first) or a page is a ticket; a
finding whose fix is one line (wording included), one header or one
export is a line appended to the description of the Ready sweep ticket
of its kind in the Debt milestone (the kinds: headers, exports, wording,
other one-line fixes; the line names the file, the fix, the law it
serves and the ticket whose close found it), never a ticket of its own;
when no sweep ticket of that kind is Ready, the close files one (title
`Sweep: <kind>`, the finding its first line); a sweep ticket In Progress
takes no new lines. A ticket a session files is Ready, one filed from
a finding among them, unless it is Planned. It is Planned in two cases
alone: a command ticket filed on one session's receipt, short of the
two sessions its recurrence test asks, its trigger a second session's
receipt, written on it at the filing; and a ticket that waits on
another named trigger, written on it with the outcome its arrival
brings (the tracker's states, Planned among them: the Process law of
`AGENTS.md`). So a fix, a test, a page or a process ticket that waits
on no trigger is Ready, since the theorem read judges it by whether it
mends what the tree holds, not by a recurrence (the item Tickets
against the theorem, below).
Every ticket a session files (at a close, as a
split, or from the census) carries a priority, a size and each blocker
as a blocking relation in the tracker, since the pickup reads the
priority before the number and a blocker filed as a plain relation is
invisible to the pickup's test for an open blocker (the Debt cadence
paragraph below; the entry "Every ticket filed carries
a priority, a size and its blockers as blocking relations, and the
pickup reads the priority before the number"); the rubric, its one home:

| field | value | when |
| --- | --- | --- |
| priority | `Medium` | other work waits on the ticket, or its defect misleads every session (a wrong help, a wrong page rule, a broken loop) |
| priority | `Low` | every other ticket |
| size | `XS` | a one-module fix, a sweep ticket of any kind (the filing rule's kinds, above), or a doctor line |
| size | `S` | in an existing pattern: a command, a page, a process change or a module split |
| size | `M` | a command with machinery beyond the pattern (a copy of the tree, a suite runner, a new effect, a worktree, a merge loop, a write to GitHub with a read-back) |
| blocker | a blocking relation | a ticket whose build must land before this one's can start |

A ticket no row fits takes the nearest row; the ticket names the row
taken, the filer's judgment of the nearest.

The Debt cadence paragraph: the pickup gives every third run to the
Debt cadence, whatever its tier: a ticket of the Debt milestone, or the
fallback's (the last step below). Two runs that were not the cadence's
come first, then the cadence's run (the tracker's pickup rule states
it). The count reads runs through their tickets: the two most recently
picked tickets, each from a different run, whose runs ended or are
under way, by the times of their latest pickups' first comments (each
ticket's latest pickup, whose first comment every counted ticket has;
a ticket taken from a handoff, or as held work, is placed by its
successor's first comment, which names the handoff or the held work in
the draw's place, and its run is read by its first pickup's draw). A
run has ended when its ticket is Done, or In Progress under a hold's
or a doubt's stop (the stops table of the session process); a run is
under way when its ticket is In Progress with no `Handed off` label
and under no stop. When neither run was the
cadence's, the next pickup is the cadence's. A ticket under a handoff
(In Progress, labelled `Handed off`, under no stop) is not read until
its successor's run ends or is under way. A Done ticket with no first
comment, one no session picked (the owner closed it), is no run's and
is not read. The tickets of a bundled pull request are one run's, read
from the comments on the ticket whose id names its run notes (the
Words list of `AGENTS.md`, the run notes). A run that has ended is read
by what its close comment, or its stop's comment, says of whether it
was the cadence's (the posts item, below; the stops table); a run under
way is read by its first comment's draw (the pickup row of the session
process). Where its comment says, a run is never read by its tier,
since the cadence's run is a ticket run at every step but the second,
the sweep ticket's, and a count of ticket runs would take it for one of
the two. A comment that does not say is read by the draw its ticket's
first comment names. Where the first comment names no draw (a ticket
picked before the pickup row named the draw), the run is read by its
tier: a sweep run was the cadence's and a ticket run was not, since
every cadence run picked before then drew a sweep ticket, the sweep
tickets never being empty (the second ruling's reason and the receipt,
in the entry "The pickup orders by priority then number across the
milestones, the Debt cadence draws a Medium ticket first, and the audit
reads the tracker"). Whether a ticket's run is the cadence's is its
first pickup's draw, whatever session closes the ticket: a session that
takes a handed-off ticket, or held work the owner's word points it at
(the owner's line of the session process), carries that draw into its
close comment, and its close runs the theorem read and writes the
audit where the draw was the cadence's; a second run that takes its
own first run's handoff carries it the same way. The owner's word
gives a ticket only where it names, for that ticket's first pickup,
work other than the ticket the rule draws: a kickoff instruction or a
later turn that sends a session, a second run among them, to such a
ticket. A kickoff that starts a pickup by the rule, or names the
ticket the rule draws, gives none, and the pickup names its draw as
any pickup does; so does a second run that takes the next ticket by
the rule (the row `one run per session` of the session process). A
ticket the owner's word gave is read by the count as any ticket and is
never the cadence's: its first comment names the owner's word in the
draw's place, so its close is never the close of the cadence's run.
This paragraph is the one home of these readings. A change with
neither ticket nor issue closes no ticket
and posts no first comment, so the count never sees it, and it is never
the cadence's. The cadence's run draws in this order. First,
the milestone's `Medium` Ready ticket with no open blocker that is not
a sweep ticket (an open blocker: a blocking relation to a ticket that
is neither Done nor cancelled; a blocker marked a duplicate blocks
while the ticket it duplicates is open, since its work lands in that
ticket's run, as a Debt ticket folded into a sweep ticket as a line
lands in that sweep's run), the lowest number among equals, as a
ticket run. Else, the fullest Ready sweep ticket with no open blocker,
at any priority, as a sweep run. Else, the milestone's remaining Ready
ticket with no open blocker, the lowest number first, as a ticket run
(the steps above having found none to take). Else, the fallback: with
no ticket these steps take (no Ready ticket in the milestone, or every
one waiting on an open blocker, and no such sweep ticket), the next
ticket by the project's rule in the tracker (the order a ticket run's
pickup takes). A run the fallback gave is the cadence's, so its close
still runs the theorem read and writes the audit. The Doubts of the
entry "The audit runs at the close of the Debt cadence's run, over the
window since the last audit" read the audit half of that sentence
(that the fallback's run writes the audit) and the case of an empty
milestone; the theorem read and the case where every Ready
ticket waits on an open blocker are decided in the second ruling's
entry, named above; and the
audit's tracker bullet, below, reads the rule against the tracker for
the next state it does not decide. The `Medium` ticket comes first for
two reasons. The rubric's `Medium` row has two halves, other work
waiting on the ticket and a defect that misleads every session, and
the Debt milestone's `Medium` tickets were of the second half at the
pickup of the change that made this rule (that entry holds the read).
A page over its budget costs every run that reads it whole: `AGENTS.md`
and this page are read in every law pass, and this page at every run's
pickup and close too (the Read-first table of `AGENTS.md` and the
paragraph under it). A help over its contract costs every session that
calls its command with `--help`, the first read the README's reading
table gives a session that uses the tool. A sweep ticket's lines cost no session until its run.
And the closes' filings refill the sweep tickets, so
while a sweep ticket came first the `Medium` Debt tickets stayed
unreachable (that entry).
A sweep ticket's lines are fixed in its sweep run, never inside a
ticket run that happens to touch their files. A
ticket filed before this rule stays a ticket in the Debt milestone until
that cadence takes it or a close folds it into a sweep ticket as a line,
the ticket marked a duplicate.

A session whose work is an issue of this repository runs the same
checklist, reading its tracker items as the readings table under The two
queues (above) says.

- [ ] Tickets against the theorem, at a milestone close and at the close
      of the Debt cadence's run, whatever its tier (this item is the
      home of both triggers; a sweep ticket the pickup draws is drawn
      only by the cadence's second step, since the order a ticket run's
      pickup takes and the fallback draw from the other milestones, as
      the tracker's pickup rule says and the first ruling of the entry
      "The pickup orders by priority then number across the milestones,
      the Debt cadence draws a Medium ticket first, and the audit reads
      the tracker" records, so a sweep run's close is one, unless the
      owner's word gave the ticket, which its first comment says; a
      successor of a handed-off or held sweep ticket carries its first
      pickup's draw: the Debt cadence paragraph above; an issue
      session's sweep run keeps its own trigger, the readings table's
      row for this item): every ticket of the repository, open and
      closed, re-read. A command ticket is read against the three tests
      (recurrence: a census row, or an issue's own receipts of the
      procedure typed in two or more sessions; law: a named rule enforced
      or a named failure removed; generic: every project fact is profile
      data). A fix, a test, a page or a process ticket is judged by
      whether it mends what the tree holds, as the readings table's row
      for this item judges an issue. A ticket that grew a second concern
      is split; one that strayed is re-scoped or cancelled, with the
      reason in a comment, and a ticket kept on a trigger is never
      cancelled for a test its trigger waits on. A Planned ticket is
      judged by its written trigger, never by the test that trigger waits
      on: the close takes it through the Planned triage (the audit item's
      tracker bullet, below), as any close that touches a Planned ticket
      may (the Process law of `AGENTS.md`). A sweep ticket
      is judged by its lines, each naming the law its fix serves. At a
      ticket close, each ticket the close files, and each whose scope it
      changes, is judged the same way as it is written.
- [ ] Modules against their headers: `ModuleRulesTest` is the mechanical
      half (every module has one); the reading half is each module's header
      against what it holds now. A
      module that accumulated unrelated code gets its boundary and
      submodules, as a ticket.
- [ ] Debt: the census's candidates (the Census item below judges them);
      any test marked expected to fail, and any TODO older than the last
      audit's entry (the audit item below), each with a ticket or a
      removal.
- [ ] The design: when this close ships a command or a shape, its section
      in the design document moves to the design's history page, one line
      at its place naming this pull request; a section for a command not
      yet shipped is patched as before.
- [ ] The time table: from the session's transcript, one row per stage
      (the kickoff: the session's reads and its spike before the first
      build; the design round, for a feature issue: its readers' passes
      over the decision text and the session's rulings; each build lane:
      a builder's build; the review round: the readers' passes over the
      build, one per review row; each fix lane: a
      builder's pass over the round's findings; each text pass: the
      session's own application of a round's text findings; each re-pass:
      the round run again over the delta, by the review table's rows with
      a live trigger (the matrix's re-pass column says which; the Review
      table's opening says what a row with none writes); a debugging detour:
      its own row from its start, the code inside it instrumented directly
      (temporary output to a file git ignores; the checkout's `.gitignore`
      says which), never probed as a black box, the instrumentation
      removed before the next commit and the diff stat read for it (the
      Git and gates law); the check to green: from the last commit to the
      pull request's required check reading green) with its wall time, and
      one named change for the next run under it, with the friction
      list (the Words list of `AGENTS.md` teaches the word; a line holds
      the page and line, what the session expected and what it did,
      written as it happens, never recalled at the close), kept with the
      run notes and posted with the time table (the close comment for a
      ticket; the pull request body's Notes section for an issue or a
      change with neither ticket nor issue); the audit reads the
      body and the close comment, and the session that next changes a
      page, of either queue, reads, before its first edit of a page, every
      friction list posted since the last merged commit on the base
      branch's own line that changed a page
      (`TZ=UTC git log -1 --first-parent --date=iso-strict-local --format='%h %cd' origin/<base> -- AGENTS.md docs/agents/`
      gives its hash and its committer time in UTC, the form `mergedAt`
      uses, so the two compare as instants; `<base>` the profile's
      default base; `--first-parent` keeps the read on the base's merges,
      where the plain read gives a commit of the merged branch under one):
      for a ticket session, the tracker's close comments posted at or
      after that time, with the close comment of the ticket whose pull
      request that merge is (posted seconds before its merge); and, for
      either session, the bodies of the pull requests merged at or after
      that time, read from the file the first of the two commands under
      The two queues' readings table saves, that command run again at
      this read so the pull requests merged during the run are in it (the
      bodies whose `mergedAt` is at or after that time, newest first,
      their Notes sections).
      A close without the table is not
      a close.
- [ ] Census: run `census commands` with no `SESSION` (every session the
      harness recorded, in one call; a run's subagents count under the
      run's one session, so a census of one run alone never shows the
      two sessions a candidate needs) and `census scripts` with no `DIR`
      (the notes root, the profile's: every run's notes; under a profile
      with no `[census]` table, `census scripts DIR` with the run notes'
      root as `DIR`); each command's verdict line goes in the close
      comment. A candidate is a generic row (`GenericGitHub` or
      `GenericShell`) two or more sessions typed that names no
      covering command; a profile row is the project's own procedure,
      never a candidate. The closing session reads the previous close
      comment's candidate list first. A candidate judged there takes the
      first of three cases that fits it:
  - Kept on its verdict: its covering ticket or issue (a ticket for a
    ticket session; an issue, by the readings table under The two
    queues) is still open, or, for one named as failing one of the
    theorem's three tests, no new fact bears on that test (a command now
    covering it; a rule it now breaks). Its line in this close says
    `kept: <the verdict>, since the close of #N`, with the new counts
    beside it. The verdict is restated in that line (the covering ticket
    or issue by its id, `#N` for an issue, or the test it fails with the
    reason), since the body that first judged it falls out of the fifty
    merged pull requests the readings table's read covers. The `#N`
    after "close of" is the previous close's pull request, a ticket
    session naming that close's ticket. The counts are reported and
    never re-judged alone, since a census over every session moves every
    count.
  - Kept on the owner's closure: its covering ticket or issue the owner
    closed with its command unshipped. It keeps that closure as its
    verdict, its line saying `kept: closed by the owner, <its id>` with
    the closure's reason (the closing comment, or the issue's state
    reason, `gh issue view N --json stateReason`, or `no reason given`)
    and the new counts beside it, and it is filed again on the owner's
    word alone.
  - Judged afresh: every other candidate, one whose covering ticket or
    issue a session closed among them, a duplicate judged by the ticket
    or issue it duplicates.

  The closure test tells the second case from a session's closure, by
  the closing comment's words, since one account closes both, so the
  account tells neither from the other, and, for an issue, by its closed
  event: a cancel at the theorem read, with its reason, a duplicate mark
  at a pickup or a close, naming the pull request or the ticket it
  duplicates, or an issue whose closed event names a merged pull request
  as its closer (a session's re-scope or cancel among them: An issue's
  design, part 3) is a session's closure, and any other closure is the
  owner's. The closer is read on one line,
  `gh api graphql -F owner='{owner}' -F repo='{repo}' -F n=<N> -f query='query($owner:String!,$repo:String!,$n:Int!){repository(owner:$owner,name:$repo){issue(number:$n){timelineItems(itemTypes:CLOSED_EVENT,last:1){nodes{... on ClosedEvent{closer{__typename ... on PullRequest{number merged}}}}}}}}' --jq '.data.repository.issue.timelineItems.nodes[0].closer'`,
  which prints the pull request's number and `merged` for a closure by a
  merge and nothing for a closure by hand (GitHub's GraphQL reference,
  Objects, `ClosedEvent`, its field `closer`; the session's spike over
  this repository: issues closed by merges printed their pull requests,
  one closed by hand and one open printed nothing, exit 0 each); then it
  judges each candidate not kept by the theorem's three tests and against
  the tracker: a ticket that already covers the procedure takes a comment
  with the row's counts; a candidate that passes the three tests and has
  no ticket becomes one, with the row's name and its counts as the
  receipt, never a sample (a sample is a session's own text and may hold
  a credential the credential filter's seven words miss); a candidate
  that fails a test is named in the close comment with the test it
  fails. The scripts rows are read beside the commands rows (a script is
  the same procedure typed into a file) and file nothing; the rest (the
  one-session rows, the rows the tool covers) is left to the next close
  (the entry "The close checklist's census item runs over every session
  and the whole notes root, and a ticket carries a row's name and counts,
  never a sample").
- [ ] The page budget: at every close, of either queue,
      `wc -l AGENTS.md docs/agents/*.md` (`decisions.md` left out), each
      page against its budget, 650 lines per page, written in the review table's architecture conformance
      row, with its log in section 5 of the body, a signal and never a
      target; for a page over its budget the close names, in that row,
      which section would move or which copies would go, and files it by
      the filing rule (a ticket, or an issue for an issue session) unless
      one is open in the session's own queue, never a trim to fit (the entries "The first milestone
      audit, one ticket late", which set the budgets, and "One home per
      enumerated list, the page budget per page, and the law pass by the
      Read-first table", which restated the topic budget per page).
- [ ] The posts, in this order, the one list of them: the branch pushed,
      no lane running (the context floor row's early push stands); the
      pull request opened ready by `pr open` from the body (its first
      post, after the coherence row's read of the body); the pull
      request's number put on the sweep lines of the work (an issue or a
      change with neither ticket nor issue: its own lines, and a stopped
      run's, as the readings table's sweep row says; a ticket's lines name
      the ticket and take no number); the body rewritten by `pr body` with
      the time table's check-to-green row once the required check is green
      (an issue or a change with neither), and read against the pages (the
      coherence row); the close comment on the ticket (a ticket), the one
      list of its contents: its time table with that row, the named change
      and the friction list (the time table item), the census verdict
      lines and the candidates (the Census item), the run notes' name,
      the run's tier and whether the run was the Debt cadence's (a run
      the cadence's fallback gave is the cadence's, and the run of a
      handed-off ticket, or of held work, carries its first pickup's
      draw: the Debt cadence paragraph), each item routed to the owner in the run and the
      ruling it quotes (the owner's line), or that none was routed, and
      a hold or a doubt in force (the stops table); the merge on green,
      when the table is full, the required check green, no hold on the
      merge is in force and the session has no doubt it cannot test; the
      ticket moved to Done (a ticket), after the merge, by whoever merges.
      A close at the context floor goes by these cases, in order: (1) under
      a hold on the push, no post: the hold's stop; (2) else the posts that
      need no green (the push, `pr open`, the sweep lines' number); then
      (3) under a hold on the merge, the hold's stop, its commit pushed
      (the close's push is made); (4) with a doubt it cannot test, the
      doubt's stop, as the stops table's doubt's-stop row says (a commit
      before green alone: after green no new commit is made); (5) else,
      when the required check already reads green,
      the posts that wait on green and the merge, Done after it; (6) else
      the handoff, its message naming the posts left (the `pr body`
      rewrite with the check-to-green row, a ticket's close comment). Under
      a hold on the merge the close makes every post before the merge, those
      that need no green at once (the push, `pr open`, the sweep lines'
      number) and those that wait on green once the required check reads
      green (the `pr body` rewrite with the check-to-green row, a ticket's
      close comment), and stops; under a hold on the push it makes none,
      the body and the close comment kept under the run notes (the
      owner's line).
- [ ] The milestone: the closing ticket's milestone and its progress, read
      in the tracker at every ticket close, for the 100% test alone: at
      100% this close is the milestone's close and runs the theorem read
      (the item Tickets against the theorem, above) in the same close;
      the theorem read's other trigger is that item's. The figure's
      trend across audits and the tracker's other counts are the audit's
      numbers bullet's, and the tracker's state beyond its counts is the
      audit's tracker bullet's (the audit item, below), not this item's,
      since the audit holds its reads against the previous audit's
      entry, over a window that starts there, which a close between
      audits does not have. This read once
      triggered the audit too, and a close that skipped it ran the first
      audit one ticket late (the entry "The first milestone audit, one
      ticket late").
- [ ] The audit: at the close of the Debt cadence's run (the run the
      Debt cadence paragraph above gives every third run), the audit
      (the Words list of `AGENTS.md`), written as an entry in
      `docs/agents/decisions.md`; that run writes it whatever ticket it
      took, since the run is the cadence's by its first pickup's draw,
      which the count gave.
      The window runs from the last audit's entry to this close. An
      audit's entry is titled with an ordinal and the word audit at its
      opening, `The <ordinal> audit, ...`, as the first audit's "The first
      milestone audit, one ticket late" is, and no other entry's title
      opens so; the last audit's entry is the last line
      `grep -n -E '^## [0-9-]+: The [a-z]+ (milestone )?audit\b' docs/agents/decisions.md`
      prints. The window holds the pull requests merged after the merge
      on the base branch of the pull request that added that entry, of
      either queue, read by `mergedAt` from the file the first of the two
      commands under The two queues' readings table saves. That file
      holds the fifty most recently created merged pull requests, so the
      session checks that it reaches that merge: the pull request that
      added the last audit's entry is in it, or its oldest `mergedAt`
      precedes that merge. Where it does not, the session runs the first
      command again with `--limit` raised past the window and names the
      limit used in the entry. The window's tickets are each ticket whose
      close's pull request merged in the window, and each ticket closed
      with no pull request (a duplicate, a cancel) after that merge, by
      its close time in the tracker; their close comments carry the time
      tables. The entry names its window's bounds: the last audit's
      entry, the last pull request and the last ticket it covers. A count
      a loop should bring down that does not fall across audits, a rise
      or a flat count alike, is a finding against the loops, not
      against the sessions. Two counts are such counts: the tracker's
      open count (the numbers bullet) and the misses by class (their own
      bullet). Every other number is read as its own bullet says: the
      pages' lines and the helps against their budgets are signals, each
      breach filed by the filing rule as the page budget item files a
      page's; the window's tickets are placed against the rubric, and
      the review rows' counts are read by their bullet's rule; the rest
      are signals, read across audits. The audit holds:
  - the numbers: the module count and the median size (counted, no
    budget: a signal), the largest size against the size limit, fan-in
    against its limit, command words and flags against their budgets,
    each help's description paragraph against `descriptionLineBudget`
    and its flag entries against `flagEntryLineBudget`, and the count of
    the helps on `knownLongHelps` (each limit and budget a named
    constant: the two help budgets in `CliTest`, beside that list, the
    rest in `ModuleRulesTest`); lines of
    `AGENTS.md` and of each topic file in `docs/agents/`, each against
    its budget, 650 lines per page (the page budget item above), since
    each is one reader's whole read (not
    `decisions.md`: append-only and read by heading, its measures are
    entries per pull request and whether a superseding entry names the
    one it supersedes); rows of the review table against theirs; the
    tracker's counts, read from the tracker at the audit: the tickets
    open at the audit (Ready, In Progress and Planned, by milestone),
    the tickets filed and the tickets closed in the window, and each
    milestone's figure against the previous audit's entry's (the first
    such comparison takes the figures the entry "The audit runs at the
    close of the Debt cadence's run, over the window since the last
    audit" records, mapped to the milestones by the entry "The pickup
    orders by priority then number across the milestones, the Debt
    cadence draws a Medium ticket first, and the audit reads the
    tracker"). The open count is the one tracker count a loop should
    bring down, read under the rule at this item's opening: a rise or a
    flat count in it is that rule's finding against the loops that file
    and close tickets, which the audit's entry reads, never a target.
    The filed and the closed counts are signals, read together as the
    window's growth, the filed count less the closed. The filing rule
    raises the filed
    count at every close by design. The closed count alone measures the
    window's length: a window holds about the three runs the cadence
    gives it, and a close closed one to four tickets in the reading of
    the entry "Two run tiers, a filing rule for small findings, the
    theorem read at milestone closes, and a shipped design section
    stops being patched". Every milestone's figure is a signal with no
    direction, since every open milestone takes filings, so its figure
    "falls as often as it rises" (the entry "The audit runs at the
    close of the Debt cadence's run, over the window since the last
    audit"); a milestone's 100% close stays the theorem read's trigger
    (the milestone item, above). A count of open tickets higher at each
    of two consecutive audits than at the audit before it, three audits
    read, reopens the question whether the milestones should be laid
    out to close (a milestone layout that closes, the frozen milestone
    with dated cohorts that the entry "The pickup orders by priority
    then number across the milestones, the Debt cadence draws a Medium
    ticket first, and the audit reads the tracker" refused); the audit's
    entry decides it, and where the answer is a change the closing
    session files a ticket by the filing rule, since the audit files
    nothing (the entry "The second audit, on the owner's word, twelve
    days after the first"). Each
    of the window's tickets by its size against its time table, since a
    size predicts an order (an `XS` ticket's time under an `S`'s under
    an `M`'s): the audit places each of the window's tickets whose one
    close's time table covers its whole work, by its size and the sum
    of its table's stage rows' wall times (no total row is added), and a
    ticket whose sum exceeds the smallest sum of a larger size is a
    finding against the rubric (the filing rule's table), naming both
    tickets, never a budget; a ticket of the window handed off (its
    successor's table covers the successor's
    stages alone), one closed with no close run (a duplicate marked at a
    pickup or a close, a ticket cancelled at the theorem read) or one
    closed in a bundled pull request (one table for several tickets) is
    listed as not placed, with which of these it is; the page budget
    and the review rows' counts were set by the first audit's entry, the
    page budget restated per page by the entry "One home per enumerated
    list, the page budget per page, and the law pass by the Read-first
    table"; the command-word and flag budgets were set at the first
    command line from the design's map and usage lines, and the change
    that crosses one decides it (the budget sentence under Output and
    messages in `docs/agents/cli.md`); each audit reads every budget and
    sets neither the command-word budget nor the flag budget;
  - the tracker beyond its counts, read at that close (the tracker's
    project, which the sessions own; its counts are the numbers
    bullet's): as it stands, for the triage of its Planned tickets and
    the read of its pickup rule, and through its history, for the two
    halves of the starvation read below. The audit reads the tracker so
    at the close of the Debt cadence's run and at no other close, since
    it holds its reads against the previous audit's entry, over a
    window that starts there, which a close between audits does not
    have. It holds four reads. Starvation, in two halves.
    The order check checks that each pickup of the window drew the
    ticket the order gave at that pickup, the tracker's pickup rule for
    a ticket run and the Debt cadence paragraph's steps for the
    cadence's run. Its receipt is the first comment of every ticket
    picked in the window, Done or In Progress at the audit, each naming
    the rule's draw as the pickup row of the session process lists it.
    The check reads each draw as its first comment states it. It holds
    the draw against the tracker's state history where that history
    reaches: the tracker's issue history lists each state a ticket
    held, with the state's start and end times (the session's read of
    one ticket, which the entry "The pickup orders by priority then
    number across the milestones, the Debt cadence draws a Medium ticket
    first, and the audit reads the tracker" records). The rest is taken
    as the comment states it, unchecked: whether that history shows a
    ticket's priority and its blocking relations as they stood at a past
    pickup is UNCHECKED, the next audit's order check its first
    observation. A pickup whose first comment puts a handoff or held
    work in the draw's place is read by its first pickup's draw. A
    pickup whose first comment names the owner's word stands outside the
    order and is passed over. A first comment that names no draw, one
    written before the pickup row named the draw, is passed over too and
    is no missing receipt. None of these three is a finding. A first
    comment written after the pickup row named the draw that names none
    is a missing receipt, which the check names. A draw the order would
    not have made is a finding against the pickup rule. The age figure:
    the oldest Ready ticket of each milestone the pickup draws from (the milestones of
    the order a ticket run's pickup takes, and the Debt milestone; a
    milestone nothing draws from is left out), named with the ticket's
    age in audits, its Ready date in the tracker's state history the
    receipt. The Debt milestone's age figure is read beside the
    cadence's own order: a `Low` ticket there waits behind the sweep
    tickets, which the closes refill. The age figure is a signal with no finding of its own, read
    across audits as every signal is, since under the order a ticket
    waits across audits by design. The Planned triage: every Planned
    ticket takes the first of these outcomes that fits it, the ruling
    going on the ticket, as the tracker's project description says of a
    Planned ticket; a close that touches a Planned ticket may take it
    through the triage too (the Process law of `AGENTS.md`). It is
    promoted to Ready when its block passes the theorem read (the item
    Tickets against the theorem: the three tests for a command ticket,
    whose recurrence test passes at a second session's receipt; what it
    mends for any other ticket) and, where a trigger is written on it,
    one that promotes has arrived. It is cancelled, with the test named
    on the ticket, when a trigger that cancels has arrived, or when a
    test fails and no written fact can pass it. Else it is kept with a
    named trigger, a fact written on the ticket with the outcome its
    arrival brings, written where none is; the trigger is read at each
    audit. So a ticket is never cancelled for a test its trigger waits
    on, and one short of its second receipt is kept. The pickup rule:
    the tracker's pickup rule is read against the tracker as it stands,
    and a state the rule does not decide is a finding. The owner's
    items: each item routed to the owner in the window is held to the
    owner's line's own test: one routed with no quoted ruling that makes
    it the owner's is a finding against the loop that should have
    decided it, since the sessions own every call outside that line.
    The items are read from the window's close
    comments (the posts item's list) and from the pull request bodies
    (section 4 of The pull request body). A close comment that names no
    routed item and does not say none was, one written before the posts
    item's list named them, is read through its pull request's section 4.
    The audit sets no
    priority, as the entry "The second
    audit, on the owner's word, twelve days after the first" refused
    one. A priority found stale at the audit is changed on the ticket by
    the closing session's hand, as at any close (the Doubts of the entry
    "Every ticket filed carries a priority, a size and its blockers as
    blocking relations, and the pickup reads the priority before the
    number" say so);
  - per review row, how often it found something across the pull request
    receipts since the last audit: a row that never fires across that
    window and the previous audit's is mechanized or retired with its
    reason, and one that always fires across both becomes a check, two
    windows deciding either and not one (the entry "The first milestone
    audit, one ticket late");
  - the observed misses by class, from CI reds, reverts, reopened tickets
    and the census, with the loop each shipped;
  - wall time spent on closes against wall time spent on tickets, from
    the time tables (no record counts turns).
