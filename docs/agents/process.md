# The process: the review table, the session process, the close checklist

The three sections that say how a change is reviewed, how a session runs and
how a ticket closes, moved here from `AGENTS.md` whole (the entry "The process
sections move to their own page, and a text finding carries its replacement" in
`decisions.md`). They are apart from `AGENTS.md` so that the laws every change
reads before touching the tree stay one short read, while this page is read
when a run starts and when it ends: by every session at pickup and at close,
and it has a law reader of its own in every review round's law pass. The
pickup rule itself (which ticket a session takes) lives in the tracker's
project description, which the session process below names, for the
tickets; an issue's pickup is The two queues, below.

## Review table

A ticket's close fills this table in the pull request body; it is the
process receipt the milestone audit reads. A blank row is a skipped duty;
a cell states a count, or a skip with its reason, since the audit counts
cells (a "ran" with no number is blank to it).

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
the snapshot (a read-only copy of the reviewed commit) with the scratch
files beside it for a reader; the report file and the twenty-line return
for both. A brief is filled from that page, never written fresh.

A finding inside the change's scope (the text the change added or
changed) whose fix changes no behaviour and no string a test or a golden
pins (a haddock, a comment, a page line, a help wording no test pins; a
rename or an export-list edit counts, the suite being its receipt)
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
without the tracker, and the briefs have a page"). About twenty is a
signal under the smaller of the two measured passes, the 23, never a
target. A fix lane (a builder lane given a round's findings) works in two
phases. First it drafts, from the round's findings, the list of fixes it
will make, each with its site and its text, and the session checks the
list. Then the same lane, resumed with the session's check, applies what
passed; no second agent re-types the first's texts. A fix
applied by hand that turns the gate red is reverted and goes to a lane; a
finding that proposes no text goes to a lane; a text fix that changes a
practice's words carries its decisions entry as any change does, and one
whose wording needs a decision is that entry first; a text fix on a file
a live lane is editing waits for that lane to land. A finding whose fix
changes behaviour or a pinned string is seen red first, in a lane or,
when it is a few lines, by the session's own hand. A finding outside the
change's scope follows the close checklist's filing rule.

Before the asking session sends a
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
| coherence | the written record (`AGENTS.md`, `docs/agents/` with this page, the pull request body) read for contradictions between its parts |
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
| readability | one reader per touched file group (a command group's modules, or one directory under `src/` or `test/`), no auditor (the entry "Two run tiers, a filing rule for small findings, the theorem read at milestone closes, and a shipped design section stops being patched" engages the refusal the readers' entry made) |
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
| pickup and claim | the next ticket by the project's rule in the tracker, its overlapping issue read first (The two queues, below, whose first table says what the issue's state means; a session whose work is an issue reads this row as that subsection's second table says): the session reads the ticket's comments for the issue, then the issue's state, assignee and labels; a Ready ticket whose issue is open and assigned is skipped for the next ticket, with one comment on the ticket naming the issue and its assignment when none says so yet; a ticket whose issue is open and unassigned has its issue claimed by the claim rule (a handed-off issue's branch merged into the ticket's, `git merge origin/issue-<N>`), and a lost recheck skips the ticket the same way; then the session moves the ticket to In Progress and leaves a first comment naming the block it starts from, the run notes' path, the branch and the issue it claimed; before the first build, the session reads the Refused and Doubts lines of every entry of the decisions log (`docs/agents/decisions.md`) whose title holds a word of the ticket's command or the name of the command's module, as a whole word in any case (the titles by `grep -n '^## ' docs/agents/decisions.md`, grepped once per word with `grep -iw <word>`: for `pr files`, the words `pr`, `files` and `pull`), and every Refused line holding one of the block's next commands; for a sweep ticket, whose lines name a file each, the entries whose titles name a line's file or the command its file serves, and the Refused lines holding a line's fix; a hit is engaged (the change's entry says why it does what the refusal refused), or the ticket's block, or for a sweep ticket its lines, is re-scoped; a session that stops before Done leaves a handoff comment (what landed, the branch, what is next), adds the label `Handed off` and leaves the ticket In Progress (its claimed issue stays assigned: a ticket's handoff is the ticket's, never the issue's); the pickup takes such a ticket first (the ticket with the earliest handoff comment, with the tickets that comment names as sharing its branch) and removes the label | sessions never meet, so the comment is the only thing that keeps a second session off the same ticket; In Progress says the work is started and the label says a session may take it, so neither the state nor the queue lies; a block that declares what an entry refused would otherwise reach the build unseen, and a grep of the Refused lines alone misses a refusal worded without the command's name (the entry "The pickup reads the decisions log by heading for the ticket's command before the first build" holds the case and the reason) |
| work | from the ticket's block and the design document's section (while the command is unshipped; the tree's record and the decisions log after); the review table filled in the pull request body; a ruling about the repository written in `docs/agents/decisions.md` in the same pull request, dated, as a reason | the next session has only the record; the body and the close comment are the receipts the milestone audit reads |
| close | the close checklist below, its Census item included (the census's candidates are judged there, never filed by their count alone); findings become tickets or sweep lines (the filing rule in the close checklist), never fixes inside another ticket; a command's or a shape's design section, once its pull request merges, moves to the design's history page, one line at its place in the live design naming the pull request, so the live design holds the theorem, the laws, the process and the blocks not yet shipped, and the tree (the helps, `docs/agents/`, the decisions log) is a shipped command's record | a ticket that grew a second concern cannot be reviewed against its own text; a small fix as a line stays reviewable against that line without a session-sized ticket; a design section kept live after its command shipped is a second record that lags the first and is read by every session that does not need it |
| one run per session | a session runs one ticket's work (or one sweep ticket's: its lines as one pull request, reviewed at the sweep tier of the review table) from pickup to Done or to a handoff, then ends; the next pickup is a new session | the context a finished run leaves behind is sent again on every model call of the next one, and a run that resumes from the durable homes (the Words list) proves those homes are enough; a run started inside the previous run's context skips that proof |
| change and revert | any practice, limit, row or line of `AGENTS.md` or of `docs/agents/` (this page included) may be changed by any session in its pull request, with its reason in the decisions log; no permission, no waiting; a revert is a change like any other and engages the reason it reverts; a disagreement between two entries becomes a ticket; the owner's read is the last resort | many sessions are not many eyes: the only independence is a different context reading recorded reasons, so the log accumulates the argument instead of the state flipping |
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

### The two queues

The tracker's tickets are the project's sessions' queue. This repository's
issues are the owner's own sessions' queue, and those sessions do not
reach the tracker (the Words list of `AGENTS.md` says which session is
which: by what its harness reaches). A ticket may overlap an issue (the
same command or the same fix asked for twice); the ticket names the issue
in a comment on the tracker, written as `#N` by the session that files
the ticket or first finds the overlap, never the reverse: no ticket id
reaches this repository. The claim rule keeps the two queues off one piece
of work. A session whose work is an issue works on the branch `issue-<N>`,
with the issue's number in place of `<N>`; the handoff comment below
differs between issues by the number alone, and the claim comment is one
text.

- The claim rule, the same from either queue: a session that takes an
  issue, alone or with the ticket that overlaps it, claims it in three
  steps.
  1. It assigns the issue to the owner's account (`gh issue edit N
     --add-assignee @me`); every session runs as that account, so the
     assignee is the claim's machine-readable half. An issue labelled
     `handed-off` loses the label here (`gh issue edit N --remove-label
     handed-off`). After `git fetch origin`: a session whose work is the
     issue works on the branch `issue-<N>`, taken from `origin/issue-<N>`
     when it exists, else made from the base branch (`origin/<base>`, the
     profile's default base); a session whose work is a ticket works on
     the ticket's branch and merges `origin/issue-<N>` into it whenever
     that branch exists on the remote (`git merge origin/issue-<N>`), a
     forgotten label notwithstanding.
  2. It posts one comment with this fixed text, the claim's readable
     half: `In progress: a session took this issue; its pull request will
     close it.`
  3. It reads the issue's comments again (`gh issue view N --comments`).
     A claim comment later than every handoff comment (below) is a live
     claim, and an earlier live claim wins: the session leaves the
     assignment (it is the earlier claim's too, one account), leaves its
     own comment, posts nothing more on the issue (it holds no claim, so
     it hands nothing off; its own unpushed branch, when it made one, is
     dropped), and picks again by the same rules (the lost issue now has
     an assignee, so the lists pass over it); a session given the issue
     by the user reports that another session holds it and stops. The
     assignee cannot tell an earlier claim from a later one, since both
     are the one account; the comments' order can.

  The claim comment is fixed because a project session posts it too, and
  a project session's context carries the tracker's ids; the handoff
  comment is fixed because the recheck matches its text (a claim comment
  later than every handoff comment is a live claim), and by the same form
  for the same end: no claim or handoff carries a session's own words to
  a public issue, since nothing checks a comment posted through `gh` for
  a private term or a ticket id. The pull request that does the work says
  `Closes #N` in its body, so the merge closes the issue.
- The pickup's half, for a session taking a ticket: it reads the ticket's
  comments for the issue the ticket overlaps, then that issue's state,
  assignee and labels (`gh issue view N --json state,assignees,labels`),
  and acts as this table says, the first row that fits winning.

  | the ticket's issue is | the session does |
  | --- | --- |
  | any state, the ticket labelled `Handed off` and its comments naming the claim | takes the ticket as the pickup row says (a ticket's handoff leaves its issue assigned, and the ticket's own label says the work is free) |
  | open and unassigned, the ticket labelled `Handed off` and no claim named (the overlap found after the pickup) | takes the ticket and claims the issue by the claim rule first |
  | open and assigned, the ticket labelled `Handed off` and no claim named | skips the ticket for the next one, with one comment naming the issue and its assignment (a session of the other queue holds the issue); the label stays |
  | closed, the ticket labelled `Handed off` and no claim named | takes the ticket, reading the pull request that closed the issue before its first build |
  | open and assigned | skips the ticket for the next one: no session of the project holds the ticket (it would be In Progress), so a session of the other queue took the issue; it leaves one comment on the ticket naming the issue and its assignment, when none says so yet, so the board says why the ticket waits |
  | open, unassigned, labelled `handed-off` | claims the issue by the claim rule, which merges `origin/issue-<N>` into the ticket's branch, before it moves the ticket to In Progress; its first comment on the ticket names the branch; a lost recheck leaves the ticket Ready and skips it as the row for an assigned issue says |
  | open and unassigned | claims the issue by the claim rule (which merges `origin/issue-<N>` into the ticket's branch when that branch exists on the remote) before it moves the ticket to In Progress, so a lost recheck leaves the ticket Ready and skips it as the row for an assigned issue says |
  | closed, the ticket's block not done | takes the ticket as any ticket, reading the pull request that closed the issue before its first build; what remains of the ticket's block is the ticket |
  | closed, nothing of the block left | marks the ticket a duplicate of that pull request's issue, with a comment naming the pull request, since no run of the project built it (the filing rule's own word for a ticket a sweep absorbed) |

- The handoff, for a session whose work is the issue and that holds its
  live claim (its own claim comment, the earliest after the last handoff
  comment), at any stop before the merge (an open pull request from the
  branch is part of what landed), in this order: it commits what landed
  (an empty commit, `git commit --allow-empty`, when nothing has), the
  last commit's message saying what is next and naming its run notes by
  their directory's name under the
  notes root, so the owner can find the stopping session's record on its
  machine; it pushes `issue-<N>`, so the next session, on any machine, can
  take it (the pre-push scan reads the commits; this push is not the
  owner's-line push, which opens a ready pull request on green); it adds
  the label `handed-off` (`gh issue edit N --add-label handed-off`; the
  session creates the label first when the repository has none, `gh label
  create handed-off`), the half a pickup filters by; it posts one comment
  with this fixed text: `Handed off: the branch issue-<N> holds what
  landed; its last commit says what is next.`; and last it removes its
  assignment (`gh issue edit N --remove-assignee @me`), so a handoff cut
  short leaves the issue held, never free with a live claim. The run notes
  are the stopping session's own (a private path reaches no issue); the
  next session starts its own from the branch. A taker of a branch with an
  open pull request reads the body's review table as blank and refills it
  before the merge.

A session whose work is an issue reads the session process's rows and the
close checklist's items as this table says; a word the table leaves out is
read as written. A text such a session posts to an issue itself (an issue
it files, a sweep issue's lines) is its own, bound by the Output law's
list, which it reads against before it posts; no command checks a text
posted to an issue.

| the row or the item says | a session whose work is an issue reads |
| --- | --- |
| the next ticket by the project's rule in the tracker | the issue the session was given; else the open issue labelled `handed-off` with no assignee that was updated longest ago (`gh issue list --label handed-off --search "no:assignee sort:updated-asc"`); else the lowest-numbered open issue with no assignee and no `handed-off` label (`gh issue list --search "no:assignee -label:handed-off sort:created-asc" --limit 100`); no comment is read to pick an issue, and the claim's recheck reads the claimed issue's comments |
| its overlapping issue read first, the skip and the lost recheck | no overlapping issue to read: the issue is the work, and the claim rule's own recheck decides |
| move it to In Progress and leave a first comment naming the block it starts from, the run notes' path, the branch and the issue it claimed | the claim rule above; the run notes' directory name goes in the pull request body, and the branch is `issue-<N>` |
| the tier, read at pickup from the ticket, and the first comment that names it | the issue's title (`Sweep:` is a sweep run); the pull request body names the tier |
| the ticket's block and the design document's section | the issue's body is the block, and the pickup's read of the decisions log takes its words from it; there is no design document: the tree's record and the decisions log |
| the handoff comment, the label `Handed off` and the ticket left In Progress | the handoff above |
| a ticket; a ticket to file | its issue; an issue to file, its blockers written as `blocked by #N` in its body |
| the Ready sweep ticket of a kind, in the Debt milestone | the open issue titled `Sweep: <kind>`, labelled `sweep`, not assigned and not labelled `handed-off`, filed when none is (the session creates the label `sweep` first when the repository has none, `gh label create sweep`); a sweep issue that is assigned or handed off has a run started and takes no new lines; its lines go in its body and name the pull request whose close found them, never a ticket |
| the ticket's close comment (the time table, the named change, the census verdict lines and the candidates) | the pull request body carries them all; the `pr` commands check the body before they post, and no command checks a text posted to an issue |
| the previous close comment's candidate list | the previous close's pull request body, read first |
| the tracker, in the Census item | the repository's issues |
| a ticket that already covers the procedure takes a comment with the row's counts, in the Census item | the pull request body names the covering issue as `#N` with the row's counts; no comment on the issue |
| every ticket of the repository, in the theorem read | every open issue, at a sweep run's close; a finding goes in the sweep run's pull request body, which names the issue as `#N`, never in an issue comment; a split is a new issue; a re-scope or a cancel of an issue is the owner's, named in that body, never done on the issue |
| a milestone, in the Debt item's TODO age | the previous sweep run |
| the design item, the milestone item, the milestone audit, the pickup's Debt cadence | the project's sessions' alone; the architecture conformance row names the four, each with `no tracker` |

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
line); a sweep ticket In Progress takes no new lines. The pickup takes
from the Debt milestone every third run (two ticket runs, then one Debt
run; the tracker's pickup rule states it): the fullest sweep ticket as a
sweep run, else the milestone's lowest Ready ticket at the tier its kind
says (a page or a split is a ticket run). A sweep ticket's
lines are fixed in its sweep run, never inside a ticket run that happens
to touch their files. A ticket filed before this rule stays a ticket in
the Debt milestone until that cadence takes it or a close folds it into a
sweep ticket as a line, the ticket marked a duplicate.

A session whose work is an issue of this repository runs the same
checklist, reading its tracker items as the table under The two queues
(above) says.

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
- [ ] Debt: the census's candidates (the Census item below judges them);
      any test marked expected to fail, and any TODO older than one
      milestone, each with a ticket or a removal.
- [ ] The design: when this close ships a command or a shape, its section
      in the design document moves to the design's history page, one line
      at its place naming this pull request; a section for a command not
      yet shipped is patched as before.
- [ ] The time table: from the session's transcript, one row per stage
      (the kickoff: the session's reads and its spike before the first
      build; each build lane: a builder's build; the review round: the
      readers' passes over the build, one per review row; each fix lane: a
      builder's pass over the round's findings; each text pass: the
      session's own application of a round's text findings; the re-pass:
      the round run again over the fixes; the check to green: from the last commit to the pull
      request's required check reading green) with its wall time, and one
      named change for the next ticket under it, kept with the run notes
      and posted in the ticket's close comment; the milestone audit reads
      the body and the close comment. A close without the table is not a
      close.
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
      comment's candidate list first, then judges each candidate by the
      theorem's three tests and against the tracker: a ticket that
      already covers the procedure takes a comment with the row's
      counts; a candidate that passes the three tests and has no ticket
      becomes one, with the row's name and its counts as the receipt,
      never a sample (a sample is a session's own text and may hold a
      credential the credential filter's seven words miss); a candidate
      that fails a test is named in the close comment with the test it
      fails. The scripts rows are read beside the commands rows (a
      script is the same procedure typed into a file) and file nothing;
      the rest (the one-session rows, the rows the tool covers) is left
      to the next close (the entry "The close checklist's census item
      runs over every session and the whole notes root, and a ticket
      carries a row's name and counts, never a sample").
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
    limit and budget a named constant in `ModuleRulesTest`); lines of
    `AGENTS.md`; rows of the review table; lines of the
    six topic files (this page among them) in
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
