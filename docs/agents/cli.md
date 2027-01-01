# The command line: the rules every command obeys (read AGENTS.md first)

These rules bind every command for every reader. An agent cannot ask a
follow-up question of a line it did not understand, so each rule is law
here, and each says where the repository checks it.

## Output and messages

- The first line of stdout answers the question: the verdict, or whatever
  was asked for. The rest is detail, one item per line, in aligned columns,
  ASCII only in the tool's own words: `OK`, `FAIL`, `WARN`, `SKIP`, `[x]`,
  `->`; a report whose items carry a body (a comment's text) prints one
  block per item, a heading line then the body's lines indented. A line the
  tool echoes but did not write (a log's tail, a dirty-tree row, a
  process's argv, a body's line, a transcript turn's line, a model's
  name, a subagent's description, a census row's sample or hint, a
  committed path, a commit's subject, a definition's line, git's output,
  a failed test's name, a renderer's stderr line, a report's path (a
  log, the worktree, a skipped path, the survivors file, a diagram's
  source and image)) keeps
  its characters in the text form,
  ASCII or not, except the controls (every one but the tab) and the line
  and paragraph separators, each shown as `?` since it breaks or hides a
  line; a carriage return ending a line of an echoed multi-line body is the
  line end's own and is dropped, not shown, every other control still `?`
  (the entry "A body's lines are split on the newline, a carriage return
  before it dropped" in `docs/agents/decisions.md`); an invalid byte reads
  as U+FFFD (the replacement character) and is kept, except in a
  transcript's line, where an invalid byte stops the command as
  `LineNotUtf8`, naming the line and the byte offset where its valid
  UTF-8 ends, in the tool's words (`line 2 is not UTF-8: its bytes stop
  being UTF-8 at offset 7`), exit 6, since the harness writes its records as
  JSON text and an invalid byte there is corruption, not text (the entry
  "A transcript line is JSON or the file is unreadable; the record kinds
  are open"), and a subagent's meta file that does not decode, an
  invalid byte in it included, gives no description, as a meta file
  that is not there does (the file is read for one label; the entry "A
  session's spend is its jsonl and every subagent file, with no flag"),
  while a meta file that is there and cannot be read stops the command
  with exit 6, naming the file (the exit table's row 6);
  the `--json` form keeps the text exact.
  Checked by the render tests, which assert printable ASCII over the
  verdict line alone where a line after it, an echoed line or a next
  command, holds a character outside printable ASCII (a next command
  keeps its control characters too: the stop-line bullet below), and
  over the whole text elsewhere, pass a tab, a bullet and an accented
  letter through an echoed line unchanged, and, in
  `AgentSessionTools.ThreadsTest`, print a body with `\r\n` line ends as
  two lines with no `?`.
- A report says when its figure is a floor: `transcript usage` opens
  with `WARN` in place of `OK` when a model with tokens has no price row
  in the profile's `[transcript.prices]` (a model with no tokens at all,
  the `<synthetic>` records, costs 0 with or without a row), its row
  reading `WARN no price row`, so the cost on the verdict line is the
  priced models' alone; then one line `WARN: <t> one-hour cache-write
  tokens priced at the five-minute rate` when the one-hour tier's tokens
  (`cache_creation.ephemeral_1h_input_tokens`, a part of the cache-write
  tokens, read apart) are not 0, since the profile holds the five-minute
  price alone and the cost is then a floor; the verdict line keeps `OK`
  when the one-hour tier alone makes the cost a floor, the `WARN:` line
  after it marking the floor; the text form shows a cost to the cent, the
  `--json` form to the microdollar (six decimals; aeson prints a value
  under 0.1 with an exponent: the entry "`Cost` is `Micro` and the
  report's model is the profile's `ModelName`" holds aeson 2.2.5.1's
  `Data.Aeson` page and a spike in the dev shell's ghc, which printed
  `9.525e-3`).
  `transcript turns` prints each turn's text as an indented block
  through the same fold as a body, under a heading line with its time
  at a fixed width with three fractional digits
  (`2026-12-08T09:05:00.100Z`, the harness's own form) and its channels
  as the harness's words. Checked by the text cases of
  `AgentSessionTools.TranscriptTest`.
- `pr body N --current` prints the body GitHub holds as such a block,
  cut on a line boundary before the first line that would carry the
  block as printed past 20,000 characters (`currentBodyShown` in
  `AgentSessionTools.Pull.Types`), the first line counted like any
  other, so a block landing on the limit prints whole and a body whose
  first line alone passes it prints no line of the body; then, when
  lines are left out, one line naming them and where the whole body is
  (`the 1 line left out is in pulls/<pr>.json under the state dir, and
  under --json`; the verb follows the count: `the 102 lines left out
  are in`). The harness's bound is in bytes (an output past about 30 KB
  goes to a file, the agent handed a short preview in its place) and the
  count is in characters; the margin covers about 1.5 bytes a
  character on average (about 30 KB over 20,000 characters). Checked
  by the two cut cases of
  `AgentSessionTools.PullTest`.
- `page COMMAND` prints the `docs/use/` page of a command as the file
  holds it, with no verdict line of its own: the page is the answer. It
  reads the copy the tool ships, cabal's data files under the directory
  `Paths_agent_session_tools.getDataDir` names (`package.yaml`'s
  `data-files`; where a test run points it: the suite paragraph of
  `docs/agents/testing.md`), so a session reads a workflow without the
  repository; it reads no profile and no checkout. `COMMAND` is one
  top-level command's word as the program's help lists it, a group's
  word naming its commands' page where the group has one; the table of
  the commands with a page is `pageTable` in
  `AgentSessionTools.Page.Internal.Table`. A word with no page is a
  refusal, exit 3, its stop line naming the commands with one: a word
  that is no top-level command (a leaf's word, such as `status`, among
  them), with `agent-session-tools --help` next; a command with no page,
  its stop saying that command's help holds its contract, with
  `agent-session-tools COMMAND --help` next; and a group with no page,
  its stop saying the group's help lists its commands, each with its own
  help, with the same next command; a page the tool could not read exits
  6, naming its path. `--json` prints the command's word, the page's file and the
  text. Checked by `AgentSessionTools.PageTest`, and by
  `AgentSessionTools.Page.DecisionsTest`, whose table case ties
  `pageTable` to the files under `docs/use/` both ways.
- A refusal or an error is a line on stderr, the stop line (`Stop` in
  `AgentSessionTools.Render.Stop`, re-exported by `Render`, rendered once
  by `renderStop`), in this form:
  `agent-session-tools: <command>: <what> (<where>); <why>.` When a next
  command exists, `next: <command>` follows on its own line; the command is
  whole and runnable as is, with no placeholder. A next command keeps
  every character of the path it carries, a control character included,
  where an echoed line (the section's first bullet) shows one as `?`: it
  runs as it is, and a folded one would run on another path; the rule
  holds for a next command in a report line too (`doctor`'s, on stdout).
  The fold is the entry "An echoed line keeps its characters; only a
  control that breaks a line is folded" in `docs/agents/decisions.md`,
  which folds an echoed line and says nothing of a next command; the
  log's first statement that a next command is never folded is the
  Refused of the entry "Doctor's seventh line is the gate log dir,
  skipped without a `[gate]` table". A command that refuses on several
  pre-checks prints every refusal, then one next line when one exists,
  or, where each
  pre-check presupposes the one before, the first that fits (`checks
  rerun`). An error that names several paths prints one stop line per
  path, in the order the error names them. `scan` prints one for each
  path in an allow entry of the profile in use (see Writes, below) that
  is not a tracked file the scan reads (a regular or executable file git
  tracks, or a symbolic link; the scan reads no link's content on disk;
  a submodule's path is refused). It exits 2 before it scans any file.
  Checked by the render test of each stop line; review.
- No prompt, ever. A missing value is a usage error (exit 2) that names the
  flag. Checked by the parse-table test (`AgentSessionTools.CliTest`);
  review.
- `--json` prints the typed report. The text form is rendered from that
  same value, so nothing parses the text. Checked by a golden per report
  pinning the JSON form; review.
- A question sessions keep asking with the same `jq` filter over a `gh`
  reply is answered by a report, never by a flag: a field no report carries
  joins the report of the command whose subject it is, so every consumer
  gets it computed once. A filter that only selects or reshapes carried
  fields is `--json | jq`, the intended use; no flag reshapes output. One
  exception: a flag may narrow a report to the items that still need the
  agent's action (`threads --unresolved` keeps the threads not marked
  resolved), since the text form cannot be filtered downstream and the
  narrowed set is the command's own question; such a flag never adds,
  removes or reshapes a field, and the flag budget keeps such flags scarce
  (the entry "A flag may narrow a report to the items that still need the
  agent's action" in `docs/agents/decisions.md`). Commands grow by field
  within a subject, never by shape. The command words and flags have a
  budget beside the module limits: `ModuleRulesTest` counts them from the
  program's `--help` (read through `AgentSessionTools.HelpText`) against
  a limit set from the first measurement with its reason; past the limit,
  the change that crosses it retires or merges one where an agent loses
  nothing by it, else raises the limit, the crossing change's own decisions
  entry saying why the new word or flag serves an agent better than a
  field of an existing command (the entry "The command-word and flag budgets are decided by the
  change that crosses them, and an agent's use of the tool outranks
  them" in `docs/agents/decisions.md`). Each command's help has two budgets
  beside it, its description paragraph's lines and each flag entry's
  lines (`descriptionLineBudget` and `flagEntryLineBudget` in `CliTest`,
  the helps still over either on `knownLongHelps`); and a help whose
  command has a `docs/use/` page names it in one line, the page line,
  every section it names being a heading of that page
  (`Page.DecisionsTest`, the helps not yet naming theirs on
  `pagelessHelps`). Checked by `ModuleRulesTest`, `CliTest` and
  `Page.DecisionsTest`; review.
- The token never appears in output, logs, state or argv. Checked by the
  token's type, which derives neither `Show` nor `Eq` and has no JSON
  instance, with the Authorization header as its one use; and by its test
  file, which names the vetted reference the code imitates. One request
  leaves the API host: the download of a job's log (`checks classify`),
  which GitHub answers as a 302 to its storage (the entry "A job's log is
  a redirect to GitHub's storage, fetched without the token" in
  `docs/agents/decisions.md`); the tool reads the `Location` itself and
  fetches it on a bare request with the User-Agent alone, no token.
  Checked by the redirect case of `AgentSessionTools.GitHub.HttpTest`,
  which asserts the second request carries no Authorization header.

## Exit codes

Exit codes mean one thing each across every command. Every command can
return 2 and 6, so a command's own list shows only the others. `--help`
lists the command's own exits (the exits beyond 2 and 6, which every
command shares), and the request count per run. Checked by derivation: `--help`
is built from the command's exit list (one list per command, in the
command's spec module: `doctorExitHelp` in `AgentSessionTools.Cli.Doctor`,
tied to `doctorExit` by tests; or, for a group, in its `Cli.Internal.*`
counts module, which the spec module re-exports: the `pr` lists in
`AgentSessionTools.Cli.Internal.PullCounts`) and the count
constant; a test ties the help to the list, and the exits the command's
reports produce to the same list, both ways; `ExitTest` pins the seven
codes; the parse-table test reads every command's `--help`.

| exit | meaning | what the agent does |
| --- | --- | --- |
| 0 | done: the report printed, the gate passed, the write landed as planned | continue |
| 1 | the subject failed: a red required check, a gate that exited nonzero or vanished, a broken doctor line, a private term found that no `[[private.allow]]` entry of the profile in use allows (see Writes, below), a file the branch adds whose name a `[scratch]` pattern of the profile in use matches (`scan`), a stage or a commit git declined after the pre-checks passed (`commit`: a hook failed, or git refused; the report carries git's output), a pull request's outcome that failed (`pr update`: its Writes bullet below), a proof of a pull request's close-out that failed or could not be read, so its worktree and branch stayed, its base unable to move, its head moved by something other than the run before its local writes, or one of its writes git declined, the worktree's removal, the main checkout's switch, the branch's deletion or the base's move (`pr finish`: its Writes bullet below), or `mutate`'s: a mutant the suite survived; a mutant caught in only some of its runs (flaky); a mutant whose suite exited nonzero with no line the `failed-test` pattern matches, so no test is known to have run (untested; a build failure is one cause); or an unmutated run that failed before any mutant (a mutant: one planned edit of one file; the unmutated run: the suite run with no mutant applied), or `diagram render`'s: a renderer that exited nonzero, a fault in the diagram, in the renderer or in its browser (the report carries its stderr's last lines, 20 of them, `Diagram.Types`' `tailLength`) | read the report and fix the subject |
| 2 | the call or the profile is what to fix: a usage or profile error, an allow entry naming a path that is not a tracked file the scan reads (a regular or executable file git tracks, or a symbolic link), a call naming a pull request GitHub does not have (`pr ready` refuses first with 3: its one search cannot tell a number GitHub lacks from another user's pull request), a file the call names that is not there (`diagram render`'s source among them), or a mutants file that does not parse or is not UTF-8 (a name too long for its log's name or a repeat count below one among what does not parse), or a profile missing `[mutate]` or `[gate]`, or both (`mutate`), or a profile missing `[diagram]` (`diagram render`); a read may have run, nothing was written | fix the call or the profile, or what the stop line names |
| 3 | refused before any write, by a pre-check (`pr update`'s and `pr finish`'s among them: their Writes bullets below) or by GitHub's own refusal of the write (a 401 or 403 on a write, a 409 or a 422, or a mutation answered with `errors`); a refusal of a later write of a run that wrote already exits 5 (`pr finish`'s later issue); the message names the next command when one exists | run the next command, or fix what the refusal names |
| 4 | not finished: the subject is still running (a wait's bound elapsed, or a status read found it pending); state saved where the command keeps state | call again, or wait |
| 5 | written, but the read-back differs from the plan, or a write landed and could not be read back (`commit`), or a read, a write or a state file failed after a merge, a push or a saved state file of the run (`pr update`: its Writes bullet below), or an issue's ticks, a scratch file's copy or removal, the worktree's removal, the main checkout's switch, the branch's deletion or the base's move made, then a failure (`pr finish`: its Writes bullet below; a later issue's write GitHub refused also exits 5), or a worktree's file restored after a mutant's run that read back otherwise, in bytes or in kind (plain or executable), or could not be read back, the worktree kept as the restore left it until the next run's reset, or a file the run removes still there (a previous run's log, the stale survivors file, a path the checkout deleted or renamed away, which the run removes from the worktree) (`mutate`), or an image absent, empty or unread after the renderer's zero exit (`diagram render`: its stop line names the two working files' paths under the scratch dir (State, below); a run of the renderer by hand takes the argv its Writes bullet gives) | check by hand before anything else |
| 6 | the tool could not reach or read (GitHub, the network, a file it was told to read, or a page it ships: `page`), or could not run a git call or a program (`mutate`: git or the suite could not run; the worktree's add, reset, clean or root read failed; a copy was not made; a log was not written; the process table was not read; `diagram render`: the renderer could not start, OUT's path could not be resolved to be held against SRC's, or a working file, the prepared source or the settings file (its Writes bullet below), was not written); or, for `mutate`, the worktree's root read ran and named another root, so the worktree's path is not a worktree of this checkout: exit 6 as for a read the tool could not make, since the read answered with a checkout the tool must not touch and nothing of the tool's can mend the path | when GitHub or the network failed, `doctor` (it checks GitHub's reach and the profile, nothing of a transcript), then retry; a file the tool could not read names itself in the stop line: fix what the line names, then retry; for `mutate`'s worktree that is no worktree of this checkout, clear the path by hand as the stop line says, then run again; a projects dir that cannot be listed (`ProjectsDirUnlisted`) stops as `the profile's [transcript] projects-dir could not be listed (<dir>); <the disk's own line: it does not exist; check the path>`, the profile key named in the what since the dir is the key's value, so the disk's line, with its next step where it has one, is the whole fix; a directory beneath the projects dir that cannot be listed, or an entry there (a project dir's jsonl included) whose kind cannot be read (`ProjectsPathUnread`; `census commands` with no `SESSION`), stops as `a path under the profile's [transcript] projects-dir could not be read (<path>); <the disk's line>`; a subagents dir that cannot be listed (`SubagentsDirUnlisted`) stops as `the subagents dir could not be listed (<dir>); <the disk's line>`; a file of the session names which it is: the session's jsonl, a subagent's jsonl, a subagent's meta file; a page the tool ships that it could not read names its path, the disk's line after it: the path is under the tool's install, so what that line asks is a reinstall or a rebuild of the tool; for `diagram render`'s renderer that could not start, install the program the stop line names, or set the profile's `[diagram] renderer` key (`mmdc` when the key is absent); for its working file not written or OUT's path not resolved, the disk's line in the stop names the fix |

The sum is `Exit` in `AgentSessionTools.Exit`, seven constructors in this
order; each report, refusal and error type carries an exit function named
`<report>Exit` beside it (`doctorExit`); `exitCode` is the one place it
becomes a process code. A stop of `mutate` by TERM, INT or HUP while a
suite runs is no exit of the tool's: the bounded run's handler ends the
suite's process group, and the tool then dies by the signal as any
program does, so the shell shows 128 plus the signal (143, 130, 129);
the one-place rule for exit codes is kept, since no code is minted. The
handler exists only while a bounded run waits; a stop at any other
moment (while the checkout's changed files are copied into the
worktree, a mutant's file restored, or the previous run's logs removed)
has no group to end: by TERM or HUP the tool ends by the signal's
default disposition, and by INT as the runtime's `UserInterrupt`
exception (base's `Control.Exception`, `AsyncException`: raised in the
main thread when the user interrupts the program), uncaught (UNCHECKED:
the suite's signal cases cover a stop during a suite run alone; the
first live run stopped by INT, and by TERM, outside a suite run, during
the copy or the logs' removal, records what the shell shows); the
worktree is left as the stop found it until the next run's reset.
Checked by `ProcessTest`'s signal case (the stop caught with the group
gone) and by the live run at a ticket's close that `MutateTest`'s
coverage-gap note lists, a run of the built binary by hand, not a test
(the death by the signal).

## Waiting

- Two commands wait on a bound that ends in 4, except `watch`'s wait,
  which ends in 6 when the bound comes with a read still failing; two
  other waits, below, end otherwise (`gate launch`'s record wait in 6,
  `checks rerun`'s poll in 5). Each command's `--help` lists its
  flags and its exits:
  - `agent-session-tools [--profile PROFILE] gate wait NAME [--bound SECS]`:
    its event is the gate's end; it writes nothing; on the bound it reports
    the gate still running (the table below).
  - `agent-session-tools [--profile PROFILE] watch [N...] --wait [--bound SECS] [--wake all|decisions]`:
    its event is a news item of the kind `--wake` names (`decisions`, the
    default: a review approving or requesting changes, the required
    checks all passing or skipping, a check newly red, a conflict, the
    pull request behind its base, a close or a merge; `all`: any item);
    its state is `watch/<pr>.json`; a `behind` item (GitHub's merge
    state `BEHIND`, once per head) and a `mergeable` item reading
    `CONFLICTING` each print `pr update N` as their next line, and a
    `merged` item prints `pr finish N`;
    news that does not wake it is held (kept unprinted, the window
    unmoved) and prints with the report that ends the wait; a wait that
    wakes exits 0, even when a red check woke it, since `watch` reports
    news and `checks status` judges the checks; a poll that
    finds no watched pull request open ends the wait with exit 0, the
    verdict saying so; the last wait before the bound is the remainder,
    timed from the end of the poll's reads, so the report comes when the
    bound has elapsed, and on the bound the held news prints under the
    WARN verdict, the state is saved, and the next line resumes the same
    wait, with the call's `--bound`. A read that fails for the network,
    a server error (5xx), a search GitHub cut short or a listing that
    changed while it was read does not end the wait: a pull request's read
    is made again at the next poll, the pull request kept as it was and
    the wait not ended as nothing open while its read fails, and the
    search (no `N` given) is made again after the poll interval; each
    such failure is logged to stderr once, with what the wait did next,
    except the one the wait ends with, which is the stop line. When the
    bound comes with a read still failing, the wait ends with that failure
    (exit 6: the search's, or the first failed pull request's in number
    order), and when an item wakes it beside a failed read, it ends on the
    wake. Any other failure ends the wait at once, and so does any
    failure under a single poll (no `--wait`), each with its exit (2 for
    a pull request GitHub does not have, else 6). A rate limit is such a
    failure: the request layer waits out a short one, and a longer one
    ends the wait, its stop line naming the wait GitHub stated, after
    which the next call is made (GitHub's page "Best practices for using
    the REST API", section "Handle rate limit errors appropriately": no
    retry before the reset). A wait that ends with a failed read prints
    and writes nothing; a later call reads the pull requests again from
    the state saved before.

  Checked by the wait cases of `GateTest` and `WatchTest`; review.
- A wait names the event it waits for, has a bound (`--bound SECS`, else
  the profile's `bound-seconds` in the command's table, `[gate]` or
  `[watch]`), ends on the event, and on the bound exits 4 with the state
  saved, where the command keeps state, so the next call resumes,
  except `watch`'s wait with a read still failing at the bound, which
  exits 6 (above). The
  profile's `bound-seconds` sits under the harness's 600 s ceiling on one
  foreground command, since a call with no `--bound` is a foreground
  one: the ceiling
  is the harness's own, its Bash tool documenting its `timeout` parameter
  as at most 600000 ms for a foreground command, and a profile bound at
  or over it is refused as a usage error (exit 2) naming the ceiling.
  `--bound SECS` takes 1 to 7200 (two hours, `longestBound`: the
  harness's REPL tool documents a command's timeout as at most 7200000
  ms), a bound at or over the ceiling being for a background command
  alone, as the command's `docs/use/` page says (`--bound`'s help points
  there, with no figure of a limit); more than 7200 is refused as a usage
  error (exit 2) naming 7200. Checked
  through the `Clock` effect: `.hlint.yaml` lets only
  `AgentSessionTools.Clock` call `threadDelay`, so a test runs every
  timed wait on a fixed clock and no test of a command waits. A bound a
  real interpreter puts on a child's wait is no timed wait of the
  tool's: it is that operation's own, outside `Clock` (`mutate`'s
  bounded run, whose `timeout` `.hlint.yaml` lets only
  `AgentSessionTools.Process` call), and its fake scripts the outcome,
  so no test of a command waits on it; only the real interpreter's own
  cases wait a limit of their own (the Output law of `AGENTS.md`, its
  timed-wait line).
- The agent calls a waiting command as one foreground command with the
  harness's command timeout at 600000 ms and no `--bound` (the profile's
  bound, 540 in the example profile) or one under 600 that leaves room
  for the last poll's reads, and calls again on 4. The example's 540
  leaves 60 s, room for reads that answer; a read at the last poll that
  gets no reply (about 90 s before it fails) or waits out a rate limit
  (up to two rate-limit waits, each up to two minutes) can carry the
  call past the ceiling, where
  the harness stops it, nothing saved, and the next call reads again from
  the state saved before. Settled by a spike; its
  receipts are the entry "The waiting rule is settled by a spike" in
  `docs/agents/decisions.md`. With `--bound` at or over 600 it calls the
  command as one background command instead, whose end the harness
  reports: a Bash call with `run_in_background` (the harness's Bash tool
  documents it), or a REPL command given a short timeout of its own, a
  few seconds, past which the REPL tool moves it to the background (its
  shell documents that move); exit 4 then means the long bound elapsed.
  `watch`'s next line resumes the same wait with the call's `--bound`;
  `gate wait`'s next line names no bound, so a background gate wait is called
  again with its `--bound` added. Checked by review; the spike entry
  named above holds the numbers' receipts.
- Two waits end in 6, not 4. `gate launch`'s wait for the record its
  supervisor writes: nothing resumes that wait (`gate wait` has no record
  to read), so on the bound with the supervisor still live `launch` stops
  with 6, names the supervisor's pid, says a second launch is refused while
  it lives, and names `agent-session-tools ps` as the next command. And
  `watch`'s wait when the bound comes with a read still failing (above):
  its stop line names the failure, and a later call resumes from the
  state saved before. Checked by `GateTest`'s case of a stale record
  passed over (the supervisor live, the bound elapsed, no record
  written), its exit checked by `GateTest`'s enumeration of the gate
  errors, and by `RenderTest`'s case of a supervisor running past the
  bound (the pid, a second launch refused, `ps` next); and by
  `WatchTest`'s cases of a server error at every read (exit 6, no state
  file written) and of two reads failing at the bound (the first failed
  read in number order ending the wait).
- One wait ends in 5, not 4: `checks rerun`'s read-back poll (30 s through
  the clock) exits 5 on its bound; nothing resumes it, since the rerun is
  recorded before the poll and a second call is refused, as the attempt
  moved or as already rerun. Checked by `ChecksTest`'s case of the
  attempt held still (six polls summing to 30 s, exit 5, the record
  kept) and `Checks.DecisionsTest`'s enumeration of `RerunRefusal`.
- A bounded run's limit is no wait of the tool: `mutate` runs the suite
  as a process group under a limit, a child's bound inside one command.
  A mutant (one planned edit of one file) whose run reaches its limit
  (derived from the unmutated run's wall time: the suite run with no
  mutant applied) has its group ended and reads as timed out, the
  command going on to the next mutant with no exit of its own; the
  unmutated run's own limit, an hour, ends the whole run with exit 1
  before any mutant, since no mutant can be judged against a suite that
  did not pass. The agent runs `mutate` through `gate launch` and `gate
  wait`, since the whole run outlives one foreground command. Checked
  by `MutateTest`'s case of a mutant's run ended at its limit and its
  case of an unmutated run ended at its own limit.
- A log is read whole, never cut while being written: `gate wait` reads the
  file whole through `Files.readBytes` every poll (every
  `[gate] poll-seconds`) and inspects its header (the supervisor's pid must
  be the record's) and its last line (`EXIT=<code>` once the command has
  exited). The outcomes are the table below. Checked by `GateTest`; review.

What a poll of `gate wait` sees, the first row that fits winning:

| the poll sees | the outcome | exit |
| --- | --- | --- |
| a header naming another supervisor, or no header | the log is not this launch's; next `gate forget NAME` | 6 |
| the last line `EXIT=0` | passed | 0 |
| the last line `EXIT=<code>`, the code nonzero | failed with the code | 1 |
| no `EXIT=` line, the supervisor live | running: poll again; on the bound, report it | 4 |
| no `EXIT=` line, the supervisor gone | the record's `exited` decides passed or failed; with none, vanished | 0 or 1 |

## Writes

- Anything that posts has `--dry-run`, which prints the exact requests and
  exits as the real run would before the write: 1 or 3 where the real
  run would end so; a failed read or call by its failure, the exit that
  failure has in the real run, as the exit table above gives it (6, or
  2 for what the call named and GitHub or the disk lacks); 0 otherwise,
  a run with nothing to send included (`pr update --dry-run`'s 1, for
  no merge base or a commit holding a term, is its Writes bullet's,
  below); it runs every pre-check first; and it reads its write back,
  because a remote write has no transaction and the read-back is the
  receipt (`pr update`'s push, a write to GitHub through git, reads back
  git's `--porcelain` line for the ref it pushed, its flag saying the ref
  was pushed or up to date, `git-push(1)`, OUTPUT). Checked by the parse-table row of every writer with `--dry-run`
  added (`checks rerun N JOB --dry-run`), by the read-back case in the
  writer's tests (`checks rerun` polls the run's attempt after its post;
  an attempt that has not moved within the bound exits 5), and, for a
  dry run's failed read, by each writer's error-exit function, through
  which that read exits as the real run's does, with its enumeration
  case (`pullErrorExit`, `rerunErrorExit` and `pullUpdateErrorExit`,
  each mapping a read's failure through `apiFailureExit`).
- A posting command's pre-checks refuse a private term, the attribution
  trailer and the attribution line: the terms are every profile's plus the
  two built into the tool (`AgentSessionTools.Private`), the same terms
  `scan` runs with over the tree. Each `[[private.allow]]` entry of the
  profile in use names one of that profile's own terms and the tracked
  files where `scan` allows it; an entry acts for `scan` only. `scan` does
  not list a hit an entry allows, and does not exit 1 on it. It prints
  one `allowed` line per entry with how many hits that entry allowed, in
  aligned columns: the entry's files, its term and the count; a hit on
  disk and the same line added by a commit count as two. When the
  entries allowed any hit, the verdict line counts the allowed hits too,
  before the files and commits: `OK: 3 private term hits, all allowed,
  in ...` when every hit was allowed, `FAIL: 1 private term hit, plus 3
  allowed, in ...` when some were not; at 0 it reads `OK: no private
  term in ...`, or counts the hits alone (`FAIL: 1 private term hit in
  ...`). These are the verdicts with no scratch file found; with one,
  the verdict opens `FAIL: <n> scratch file(s) added by the branch; `
  and the terms clause follows as above, whichever of them it is, with
  its `OK:` or `FAIL:` marker dropped (see the scratch-file bullet
  below). The entry "A
  profile's allow entries scope one of its terms to
  named paths of the checkout it is in use for" in
  `docs/agents/decisions.md` holds the reason. A hit in a commit
  message, or in a line a commit added to a file whose name git quotes
  (one holding a double quote, a backslash or an ASCII control
  character), is never allowed; nor is a hit of a term built into the
  tool. A posted text has no path, so the pre-checks refuse an allowed
  term all the same: their type takes a term list and no path
  (`checkText` in `AgentSessionTools.Pull.Internal.Prechecks`). A
  posting command whose request carries no text of ours runs no such
  pre-check: `checks rerun` posts an empty object to a path built from
  the profile's repository and a job id, so there is no text to scan.
  `pr finish`'s issue write sends the issue's own body back, its only
  text of ours each box's mark and the pull request's number, which can
  hold no term, so it runs none either.
  `pr update`'s push carries commit messages, and no pre-check can read
  the merge commits it makes: before each push it reads the message of
  every commit the push would send (those no `origin/*` ref holds, its
  merge commits among them) for the same terms, no
  allow entry applying, a hit holding that pull request (its Writes
  bullet below). `commit`, a local write, refuses the same terms in its message before it
  commits, no allow entry applying, and runs the same check over the
  message as committed (a hook may rewrite it). Checked by the scan tests
  over the terms built into the tool and the allow entries, by the
  pre-check tests of `pr open` and `pr body`, the writers that post text,
  and by `commit`'s.
- A branch adds no scratch file (the Words list of `AGENTS.md` defines the
  file and the pattern): a profile's `[scratch] patterns` key lists the
  patterns (`msg*.txt`, say), read from the profile in use alone, never
  the union of every profile's. A file counts as added when `HEAD` holds
  it and the merge base does not, so a staged draft, or one a later commit
  removed, does not. `scan` prints one hit line per hit, named by where
  the hit lies (`file` in a tracked file on disk, `commit` in a commit
  message, `added` in a line a commit added). It fails (exit 1) on each
  file the branch adds since the merge base whose name one matches, one
  `scratch <path> <pattern>` line each after the hit lines, and its
  verdict opens `FAIL: <n> scratch file(s) added by the branch; ` before
  the terms clause. A commit that takes the file out of the branch clears
  the line (`git rm --cached` keeps it on disk). No allow entry touches
  a scratch file.

  With no merge base (a base never fetched here, a shallow clone, a
  mistyped `default-base`, or no shared history), every commit `HEAD`
  reaches in this clone is scanned (a shallow clone holds none past its
  depth, so older commits are unread until fetched), and, under scratch
  patterns, every file of `HEAD` counts as added. The report says so
  whether or not the profile has patterns: its `mergeBase` field holds
  `MergeBaseFound` with the merge base, or `MergeBaseMissing` with the
  ref, whether the scratch check ran (`scratchCheck`: `ScratchCheckRan`
  or `NoScratchPattern`) and the fetch. The verdict line ends, after its
  counts, with `; no merge base with <ref> here, so the commits HEAD
  reaches in this clone were scanned` (`<ref>` as `origin/<default-base>`,
  or `origin/HEAD` without one), with ` and every file of HEAD counted as added` after
  it when the scratch check ran, under OK and FAIL alike, the marker
  decided by the hits and the scratch files as with a merge base. A
  `scratch`, `commit` or `added` line may then be the base's own
  history. When the base is a branch (the profile's `default-base`), the
  report's last line is the next command
  `next: git -C '<root>' fetch --deepen=2147483647 origin '+refs/heads/<base>:refs/remotes/origin/<base>'`,
  exactly as `pr open` prints it (one builder, `fetchBaseNext` in
  `AgentSessionTools.GitNextCommand`), which gives a single-branch clone
  its base and a shallow clone of the base's own repository its
  history. That fetch is the one next command `scan` prints, and only
  when the base is a branch: with `origin/HEAD` (no `default-base`) the
  clause stands alone, and with a merge base the verdict has no such
  clause.

  Every route out of a missing merge base (the fetch and its failures,
  the shallow check, the merge for a branch with no history shared with
  its base and why it comes after the fetch, the two routes when the
  profile names no `default-base` (the ref `origin/HEAD`), and when to
  act on a `scratch`, `commit` or `added` line) is the section "When scan
  finds no merge base" of `docs/use/scan.md`, its one home, which
  `agent-session-tools page scan` prints, beside the stop `pr open`
  prints, whose why names each way out in order (the `pr open` bullet
  below). `scan`'s help keeps the fetch, its `couldn't find remote ref`
  failure, the step with no `default-base` and the act rule, and `pr
  open`'s the fetch, that failure and, for a branch with no history
  shared with its base, the merge, the push and the second open, each
  naming the page in one sentence. `pr open`
  refuses the same scratch files, and refuses on a missing merge base
  instead of counting every file (the pre-checks below). Without a
  `[scratch]` table no added file is checked.
  Checked by `ScanTest`, `PullTest`,
  `Pull.DecisionsTest`, `ScratchFilesTest` and the render tests.
- The `pr` commands that post through GitHub's API (`pr open`, `pr ready`,
  `pr body N FILE`) run every
  pre-check first and print every refusal at once, then one next line
  when one exists. `pr update` and `pr finish` follow their own Writes
  bullets below instead: `pr update` posts by its push through git, and
  `pr finish` posts back an issue's own body, the filer's text, with its
  boxes ticked. A
  body is sent normalized (line ends to `\n`, trailing spaces and tabs
  and the blank lines at both ends dropped) and the read-back compares
  it normalized on both sides; a `body` whose file is GitHub's body once
  normalized is reported unchanged and nothing is sent. `--dry-run`
  answers the request the write would have sent in the report
  (`request: POST ...` on the line after the verdict, a mutation's name
  after its path; in the JSON form a `request` field beside the `tag`,
  `OpenNotSent`, `ReadyNotSent` or `ReplaceNotSent`, holding `method`,
  the verb sent (`POST`, `PATCH`), `path`, `body`, and for the mutation
  `mutation` with its name), through the write effect's interpreter that
  sends nothing. A write's failure stops by what GitHub did, in one of
  three classes, read once (`writeFailureClass` in
  `AgentSessionTools.GitHub.Failure`) for the exit and the stop line
  both. GitHub refused the write (`Rejected`, a 409 or 422;
  `Challenged`, a 401 or 403, or a mutation's error typed `FORBIDDEN` or
  `INSUFFICIENT_SCOPES`; `GraphQLErrors`, a mutation answered with errors
  of no classified type): `GitHub refused the write`, exit 3, nothing written; a
  rejection's stop says the refusal once, GitHub's status and words as
  the why (`agent-session-tools: pr open: GitHub refused the write
  (GitHub); a 422: Validation Failed; <each error's words>.`). GitHub
  answered without taking it: `GitHub would not take the write; nothing
  was written`; a 404 (`NotFound`) exits 2, the write's target not found
  (no such pull request, as one gone between `pr ready`'s search and its
  mutation); a rate limit (its wait named) or a status the tool does not
  handle exits 6. GitHub did not answer (the network, a 5xx, or a reply
  the tool could not read, a 2xx whose body did not decode): `GitHub did
  not answer the write; it may have landed`, exit 6 (`doctor`, then
  retry; the retry is safe because the pre-checks refuse it: `open`
  meets its already-open pre-check, `ready` is refused as not a draft,
  `body` as moved, since the saved body is the one read before the
  write, with `pr body N --current` next). Checked by
  `AgentSessionTools.PullTest`, `AgentSessionTools.Pull.DecisionsTest`,
  the class by enumeration in `AgentSessionTools.GitHub.FailureTest` and
  the stop lines in `AgentSessionTools.RenderTest`. The pre-checks, by
  command:
  - a text (`pr open`'s title and body; `pr body N FILE`'s file): the
    body's file read as UTF-8 (refused with the byte offset where it
    stops being UTF-8); the private terms; the body's size (65,536
    characters: no documentation page states the limit, its source is
    community captures of the API's own message, and the project's own
    refused body of 89,880 bytes was not quoted back; counted as
    characters until a live rejection names bytes, so when a rejection's
    error names the body, its stop line asks the agent to report the
    body's size in characters beside GitHub's message); and the body's
    wrapped paragraphs (GitHub renders a newline
    in a pull request body as a line break, its page "Basic writing and
    formatting syntax", Line breaks, so a paragraph wrapped at a width
    shows as ragged lines: one line per paragraph).
  - `pr open`: `HEAD` on a branch that `origin` has at `HEAD`'s commit
    (read from git, no network; when the remote-tracking ref is missing
    the refusal says `origin has no <branch> here (never pushed, or not
    fetched since)`), no pull request open from it into the base
    (one listing), and, under a profile in use with a `[scratch]`
    table, no file `HEAD` adds against its merge base with
    `origin/<base>` whose own name a pattern matches (read from git, no
    network; the match is `AgentSessionTools.ScratchFiles`'s): one
    refusal per such file, naming it and the pattern, after every other
    refusal; the one next line is then `git -C '<root>'
    --literal-pathspecs rm --cached --ignore-unmatch -f -- '<path>' ...`
    over every such file, in place of the already-open refusal's: each
    path taken as itself, no glob and no pathspec magic (`git(1)`,
    `--literal-pathspecs`), a path already out of the index passed over
    (`git-rm(1)`, `--ignore-unmatch`), and one whose staged content
    differs from both HEAD's and the file's on disk removed too
    (`git-rm(1)`, `-f`), the files kept on disk (`--cached`). With
    scratch patterns and no merge base with `origin/<base>` here (the
    base not fetched here, the clone shallow, a mistyped base, or no
    history shared with the base), the
    one refusal `NoMergeBase`, naming the base, in the scratch-file
    refusals' place, and no file listed; its next line, in place of the
    already-open refusal's, is `git -C '<root>' fetch --deepen=2147483647
    origin '+refs/heads/<base>:refs/remotes/origin/<base>'`:
    the explicit refspec writes `origin/<base>` whatever fetch refspec
    the clone has, a single-branch clone's included (`git-fetch(1)`,
    "CONFIGURED REMOTE-TRACKING BRANCHES"), and the base reaches git
    only inside it, after its `+`, so a base beginning with `-` is
    never read as an option; `--deepen` deepens a shallow clone by that
    many commits (`git-fetch(1)`), the depth git's own `--unshallow`
    asks for (`INFINITE_DEPTH`, git's `commit.h`), and git refuses
    `--unshallow` in a complete clone (`builtin/fetch.c`) where it
    takes `--deepen` (the spike in the entry "A branch that adds a file
    whose name matches the profile's scratch patterns fails `scan` and
    is refused by `pr open`"). It mends a base not fetched here and a
    shallow clone; a mistyped base needs `--base` or `default-base`
    fixed, or a rightly named base pushed first (the fetch then fails
    with `couldn't find remote ref`); a clone still shallow after the
    fetch (`git rev-parse --is-shallow-repository` prints `true`) needs
    its history fetched whole from the remote `HEAD` came from (`git
    fetch --unshallow <that remote>`); and a branch with no history
    shared with its base, the clone no longer shallow and the refusal
    still there, gets a merge base from `git merge
    --allow-unrelated-histories 'origin/<base>'`, then a push, after
    which the open runs again. The stop's why says the same, in that
    order. The run's one next line is the first of these that fits:
    the scratch-file line, the no-merge-base fetch, then the
    already-open refusal's; the other refusals carry none.
  - `pr ready N`: the number among the logged-in user's open pull
    requests, and a draft (one search).
  - `pr body N FILE`: a body read before (`pr body N --current`),
    GitHub's body still the one read, and the file not empty once
    normalized (`BodyEmpty`, with no next command; an empty body is
    allowed at `pr open` alone).
- `commit --message-file FILE PATH...` writes to the checkout, not to
  GitHub, so it has no `--dry-run`: a commit is undone by `git reset
  --soft HEAD~1` while unpushed, and `commit` never pushes (the entry
  "`commit` commits the named paths alone, refuses what a commit by path
  cannot do, and reads the commit back" engages the entry "`--dry-run`
  and the printing interpreter are for what posts to GitHub" through its
  Doubts). `FILE` is a file on disk (`-` is a file named `-`, never
  standard input). Each PATH names a file, a link or a submodule, never
  a directory or a glob (a directory's files are named one by one, a
  removed directory's too), read from the current directory as git
  reads a path, a `..` in it resolved against the current directory; a
  named path is committed as it is on disk, its staged and unstaged
  changes alike. The deleted path of a plain `mv` or `rm` is committed
  only when it is named, and nothing warns when it is left out. The
  named paths and nothing else are committed, with one exception: a
  named new path where git tracks a file or a link at one of its
  directories, or entries under it (a file and a directory swapped),
  takes those entries out of git's index, and the commit holds their
  removal, which the check of the commit afterwards counts as planned,
  not as a difference. It runs every pre-check first and prints every refusal at once, exit
  3: the message file not UTF-8, empty, or holding a term; a merge or a
  cherry-pick in progress; a named path absolute or climbing out of the
  checkout, a directory (a path given with a closing `/` or `/.` among
  them, refused whatever is on disk and printed as given), a path git
  does not track and that shows no change (ignored, or not there), an
  unmerged one, one whose removal is staged while something is at its
  path, or one half of a rename (staged, or in the work tree) whose
  other half is not named. The rename refusal has one exception, for a
  named half that is the new path with a file or a link on disk there.
  It passes when the new path itself lies in the old path or is one of
  the old path's directories (a file moved into a directory at its old
  path, or a directory's one file moved to the directory's name). It
  passes too when another named path, a new file on disk, lies in the
  old path. No
  refusal prints a next line, since each fix is an edit of the message
  file, the checkout or the call: a merge or a cherry-pick is finished
  or aborted with git itself, and the staged-removal refusal's stop line
  says to move what is at the path aside for the commit. When nothing is
  refused, a named path whose file on disk is the same as in `HEAD` is
  unchanged, not refused (the Errors law's unchanged write): nothing of
  it is committed, and whatever of it is staged stays staged, listed
  under a `WARN` line; with every one unchanged nothing is written. It
  stages the untracked named paths and
  commits the named paths alone (`git commit --only`, each path as
  `:(literal)<path>`, the hooks run), then reads the commit back: the
  paths it changes, its message (checked for the terms again) and every
  staged path the commit left out, a named unchanged one among them,
  under a `WARN` line; a `WARN` line by itself leaves the exit at 0. A
  read-back that differs exits 5, the commit kept as made: a changed
  named path the commit lacks, a path it holds that was not named
  (beyond those removals), a committed path staged again after the
  commit (a hook that changed the file and staged it), or a term in the
  committed message (the line number given with a term is a line of the
  committed message). The caller reads the commit (`git show --stat
  HEAD`) and checks that `HEAD`'s sha begins with the sha the `FAIL`
  line prints, where one prints it; when it does not, `HEAD` is another
  commit, and the redo below is not for it: the redo's `git reset
  --soft HEAD~1` would undo that other commit, so the caller first reads
  the commit `commit` made, by the sha the `FAIL` line printed (`git show
  --stat <sha>`), and resets nothing over the other commit (the exit
  table's row 5). To redo the commit while it is
  unpushed, the caller undoes it with `git reset --soft HEAD~1`, which
  leaves every path it held staged and the rest of the index as it was,
  mends what made the difference (the repository's hooks run again on
  the next commit, so a hook that added a path or a term is mended
  first), then runs `commit` again with the paths meant; a first commit
  has no `HEAD~1` and is redone by hand. Never a bare `git commit
  --amend`, which commits everything staged. A term in the committed
  message is taken out this way before any push, since the pre-push
  `scan` reads the messages of the commits about to leave. A read of the commit, made for the read-back, that
  fails after git took the commit exits 5 too, its stop line saying git
  made the commit and it could not be read back, with `git -C '<root>'
  show --stat HEAD` as the next command. `--profile NAME` must name a
  profile file (a usage stop, exit 2, otherwise), and changes nothing
  else about the run: the terms are every profile's either way. A write
  git declines (a hook failed, or git refused: a held
  `index.lock`, say) exits 1, the report carrying git's stderr and stdout
  and the paths the run staged, which stay staged. Checked by
  `AgentSessionTools.CommitTest`, `AgentSessionTools.Commit.DecisionsTest`,
  the commit cases of `AgentSessionTools.GitTest` and the stop lines in
  `AgentSessionTools.RenderTest`.
- `diagram render SRC [-o OUT]` writes to the machine, not to GitHub,
  so it has no `--dry-run` (the entry "`--dry-run` and the printing
  interpreter are for what posts to GitHub"). It refuses, exit 3, two
  OUTs: before any read, an OUT of `-`, which the renderer reads as its
  standard output; and, after the tool reads SRC and the canonical paths
  of SRC and OUT (`Files`' `canonicalPath`, which resolves the symbolic
  links and a missing file's path as far as it exists), an OUT whose
  canonical path is SRC's, so an absolute spelling, a `..` or a symbolic
  link that reaches SRC is refused too; a hard link to SRC is a
  canonical path of its own and passes (the entry's Doubts); OUT's path
  that cannot be resolved exits 6. OUT's default is SRC with its
  extension replaced by `.png`, or `.png` added when it has none. Where
  that default is not SRC's own path (every source but one whose name
  ends in `.png`), the refusal's next line is the call without `-o`,
  `agent-session-tools diagram render '<SRC>'`, with `--profile NAME`
  before the group's word when the call named a profile; else it prints
  none. It writes its working files whole under its scratch dir (State,
  below), each keyed by a digest of SRC's canonical path, the file name
  of that path before it where the name fits: the prepared source, and
  the settings file, the profile's puppeteer settings (its `[diagram]
  puppeteer` key) as the JSON file the renderer reads through `-p`; and
  the profile's renderer writes the image at OUT (`-o OUT`, else the
  default above), which the tool reads back after the renderer's zero
  exit, its size the receipt. SRC is a Mermaid definition, never read as
  Markdown: the prepared source's name ends in `.mmd` whatever SRC's,
  since the renderer reads a file whose name ends in `.md` as Markdown
  (`mmdc -h` of mermaid-cli 12.2.0). SRC carries its own style when its
  first non-blank line, a byte-order mark and its leading whitespace
  dropped, starts with `%%{init:` (Mermaid's init directive) or opens
  front matter, a block from a `---` line to the next, that holds a line
  starting `config:` at the block's top level (an indented `config:` is
  a nested key). Then the prepared source is SRC's bytes alone; else the
  profile's `[diagram] init` line and a newline go into it after the
  front matter's closing line where SRC opens with front matter, and
  before SRC's bytes otherwise, a byte-order mark at their start then
  dropped, and the text form prints `WARN: init line from the profile`
  under its verdict line, for information. The renderer runs as an argv through `Process` (the
  profile's `[diagram] renderer`, `mmdc` when the key is absent, then
  `-i` the prepared source, `-o` OUT and `-p` the settings file, the
  renderer's own flags: `mmdc -h` of mermaid-cli 12.2.0), never through
  a shell, with no bound of the tool's. Checked by
  `AgentSessionTools.DiagramTest` and
  `AgentSessionTools.Diagram.DecisionsTest`.
- `pr update [N...]` writes through git alone, never through the GitHub
  client: one fetch (`git fetch --no-tags origin` with one explicit
  refspec per base and head branch, `+refs/heads/<b>:refs/remotes/origin/<b>`,
  so a single-branch clone's `origin/<base>` moves too; it writes the
  remote-tracking refs and `FETCH_HEAD` alone), the merges in each pull
  request's own worktree (`git merge --ff --commit --no-squash --no-edit`,
  of `origin/<head>` (the pull request's own branch as origin holds it)
  first, then the base, the hooks run) and the push of its branch (`git
  push --porcelain --no-follow-tags --no-recurse-submodules origin
  refs/heads/<b>:refs/heads/<b>`, never forced, no tag sent whatever
  `push.followTags` says and no submodule whatever
  `push.recurseSubmodules` says, the pre-push hook run, through the
  push's posting effect, `AgentSessionTools.Git.Push`), the fetch and the
  push with git's own terminal prompt off (`GIT_TERMINAL_PROMPT=0`) and
  no terminal on stdin, though ssh or an askpass program may still
  prompt; and the state file `updates/<pr>.json`, saved after every pull
  request's step has ended, the run's last writes. The first call merges
  and pushes nothing: it shows what the base gained (a show: what the
  base gained since the merge base and the commits the push would send,
  every one no `origin/*` ref holds, a locally merged branch's among
  them, printed), and saves each show whose head part printed (the State
  list's `updates/<pr>.json` item) with the two tips the fetch read
  (`origin/<base>` and `origin/<head>`) and the worktree's `HEAD`; a
  later call merges and pushes only when its fetch reads the same two
  tips and `HEAD` is the same, so a base or a `HEAD` that moved is shown
  again, never merged or pushed unread, and a `HEAD` ahead of
  `origin/<head>` with both tips in it (a conflict resolved and
  committed) is shown before its push. A merge that only fast-forwards
  `HEAD` to `origin/<head>` leaves nothing to push: the line says up to
  date. `--dry-run` runs every read, the fetch and every pre-check, then
  makes no merge, no push and no state file: a pull request no saved show
  matches gets its show, printed and not saved, and one a saved show
  matches is reported with each merge and push it would make (`would
  update`), the terms of every commit the push would send read as the
  real run reads them; it exits as the real run would for what it reads:
  1 for a pull request with no merge base or a commit holding a term, 3
  for a refusal, a failed read by its failure (6, or 2 for a number
  GitHub lacks), never 5, since it merges, pushes and saves nothing; its
  next line is `pr update N...` without the flag over the pull requests
  it showed or would update, else the base's fetch for the first with no
  merge base, else none. A pull request that is not open is refused
  whatever its merge state; a pull request whose merge state is neither
  `BEHIND` nor `DIRTY` (in conflict with the base) is skipped with
  GitHub's state named (`UNKNOWN`: GitHub cannot determine it yet; call
  again later); over the pull requests left the pre-checks run before
  any write: its head in another repository, no worktree with its branch
  checked out (one whose directory is gone counting as none), that
  worktree with a tracked change, or a merge or a cherry-pick in progress
  there. Every refusal prints at once, a tracked change one stop line per
  changed file (a row of git's short status), and any refusal stops the
  whole run, nothing fetched, merged, pushed or saved, exit 3, with no
  next line. A merge that stops on conflicts ends that pull request with
  its unmerged paths, the merge left in progress and never pushed; a
  merge git declines otherwise, or a push refused, prints git's output;
  before each push the message of every commit the push would send is
  read for a private or attribution term (every profile's, and the two
  built into the tool): a hit holds that pull request's push, the commit
  staying in `HEAD`, and every later push checks it again, the next call
  showing first when `HEAD` moved; its line names each commit holding a
  term and the term, to be reworded by hand (only commits no `origin/*`
  ref holds are named, so the rewording rewrites nothing pushed), and
  names no amend (the message may be git's own merge message, whose
  branch names can hold a term, or a hook's, which puts the term back on
  every rewrite until the hook is mended); each exits 1, as does no
  merge base here, and each ends that pull request alone, the run going
  on to the next; a run that ends with its report exits 1 when any pull
  request ended so, whatever the others did (a failure that stops the
  run exits as the sentences below say: 5 after a write, else as that
  failure); each such line names its way out as whole commands run
  in the worktree (`git -C '<worktree>' ...`, and `agent-session-tools pr
  update N`, which carries `--profile NAME` when the call named one; the
  held-term line names the commits to reword and `pr update N` after); a
  refused push's line says the next call shows again when a tip or
  `HEAD` moved, else pushes on the show already saved. A read, a write or
  a state file that fails after a merge, a push or a saved state file of
  the run exits 5, its stop line naming every write made (the fetch,
  each merge and each push git took, each state file), a failed save
  printing the report first, its verdict `FAIL` naming the save that
  failed and the saves not tried, so every show it saved was printed;
  then the worktree's `HEAD` against `origin/<head>` and the state file
  are checked by hand, and the next call fetches again and shows again
  when a tip or `HEAD` moved, else merges or pushes on the show already
  saved; a failure after the fetch alone, which writes the
  remote-tracking refs and `FETCH_HEAD` and nothing of the user's, exits
  as that failure does (6 for git, with `doctor` next). Checked by `AgentSessionTools.Pull.UpdateTest`
  (its stop lines among its cases) and the update cases of
  `AgentSessionTools.GitTest` (the single-branch clone's fetch among
  them).
- `pr finish N...` closes each merged pull request out in this checkout
  (its close-out: its ticks, its worktree, its branch and its base),
  writing through GitHub's API (one write per issue ticked) and through
  git (local writes alone, no push). It reads each pull request
  (`merge_commit_sha`, which the tool keeps for a merged pull request
  alone, since GitHub sets it on an open one too as its test merge, the
  REST page "Get a pull request"; its head; whether the head's repository
  is its base's; its base and its body), the
  worktrees (the main checkout and the linked ones) and, per pull
  request, the worktree holding its head (its status rows, untracked and
  ignored included, its checked-out submodules (gitlinks with a `.git`
  entry), its lock) and each
  issue a `- Ticks: #M <opening words>` list item of its body names, each
  issue read once. Every pre-check runs before any write, every refusal
  printed at once, exit 3: not merged (open, `watch N --wait` next;
  closed unmerged); its head in another repository than its base's, or
  its head's repository gone; for a linked worktree, a tracked change
  (one stop line per row), an untracked file no `[scratch]` pattern of
  the profile in use names (with no pattern, every untracked file), a
  scratch-named path that is not a plain or an executable file, a
  checked-out submodule, a lock; for the main checkout holding the head,
  a tracked change, or the base checked out in a linked worktree (its
  untracked files stay, so none refuses); a `Ticks:` line naming an issue
  GitHub does not have, a line whose words start no box's text or
  several boxes' text, a box ticked already whose line does not end with
  this pull request's number, or a box an earlier pull request of the
  run ticks too (`pr body N --current` next for each; a box ticked that
  ends with it is an unchanged tick). A head no worktree holds has no
  worktree pre-check and no worktree step: its ticks, its local branch
  and its base go as below. A box is a task-list item outside fenced code (`-`, `*`,
  `+`, or a number then `.` or `)`, then `[ ]`, `[x]` or `[X]`: GitHub's
  page "About task lists"), and a `Ticks:` item names the one box whose
  text begins with the item's words, compared exactly. Then one fetch
  (`git fetch --prune --no-tags origin`, git's own terminal prompt off):
  each base and each head as a pattern over its name,
  `+refs/heads/<b>*:refs/remotes/origin/<b>*`, which fetches every branch
  whose name begins with that name and prunes each such ref the remote no
  longer has, since an explicit refspec of a deleted branch fails the
  whole fetch; and each `refs/pull/<n>/head` with no destination (GitHub's
  ref for the pull request's head commit, kept after its branch is
  deleted, the page "Checking out pull requests locally"), which brings
  that commit into the clone. The fetch writes the remote-tracking refs
  and `FETCH_HEAD`, under `--dry-run` too. The plan, read after it: the
  merge proof (whether the commit GitHub put on the base is on
  `origin/<base>`), which reads on it, not on it, or unreadable here (the
  commit absent, or `origin/<base>` gone);
  the branch proof (no local branch; carried, its tip the pull request's
  head commit or an ancestor of it; ahead, with every commit its tip holds
  that the head lacks; or unreadable); the worktree to remove or the main
  checkout to switch; each scratch file's copy; each ignored entry the
  removal takes uncopied, as git's matching listing names it (a directory
  an ignore pattern names once, a scratch-named file inside it going
  uncopied with it; each file an ignore pattern names alone, copied
  instead when a `[scratch]` pattern names it); the base's move
  (fast-forward, unchanged, diverged, no local base, held by its
  worktree's tracked change, not on the remote; a base already at
  `origin/<base>`'s tip is unchanged whatever its worktree holds); and
  whether GitHub kept the head branch (the report names a kept one,
  since the tool never deletes a remote branch; the local branch still
  goes as its proof says). The writes: the ticks first, each issue's body replaced once
  with every tick (`[ ]` to `[x]` and ` (#N)` at the box's line's end,
  before a carriage return, every other byte kept) and read back; the
  ticks are made whatever either proof reads. Then, per pull request
  whose merge proof passed, the local writes. When the branch proof reads
  carried or finds no local branch: each scratch file of a linked
  worktree (only a linked worktree has files copied: untracked, or
  ignored and named by a `[scratch]` pattern) copied (its bytes and
  execute bit) and removed, then read back gone; the linked worktree removed (`git worktree remove`, never
  `--force`) or the main checkout switched to the base (`git switch`, or
  `git switch --no-track -c <base> refs/remotes/origin/<base>` with no
  local base), every untracked file of a switched main checkout staying;
  the local branch deleted (`git branch -D`) when its proof reads
  carried; the base fast-forwarded (`git merge --ff-only` in the worktree
  that has the base checked out when the move runs, which is the main
  checkout only once its switch is made; with no worktree holding it,
  `git update-ref`, which moves the ref only while it still points at
  the tip the plan read, git declining otherwise). When the branch proof
  failed or is unreadable: the base's move alone, the worktree, its
  scratch files and the branch kept. A failed merge proof writes nothing
  local for that pull request.
  The worktrees are listed from the root the tool located, which may be
  a linked worktree the run removes; every call after the listing names
  a path the listing gave: the main checkout's root for the fetch, the
  reads of refs and commits and every write, the worktree it reads for a
  status or a gitlinks read, and the base's worktree for a fast-forward,
  so no call after a removal names the removed worktree. A later run
  finds an earlier run's writes (a box ticked with this number, a
  worktree gone, a base at its target) and skips each as unchanged.
  Before each pull request's local writes the run reads again the
  worktrees, its head branch's tip and its base: a write an earlier pull
  request of the run made (the worktree gone, the main checkout on the
  base, the branch deleted) reads as made and is skipped; the base's
  move is decided again from what is read, in the worktree that has the
  base checked out then (held by none, its ref moved; that worktree with
  a tracked change, left as it is); what the run's own writes changed
  is the state the next pull request works from (a tip its base move
  set, the branch proof read again on it, a failed one keeping that pull
  request as at the plan; a head its switch left in no worktree, which
  no switch is due for; a head its switch put in the main checkout,
  which is then switched to that pull request's own base, git declining
  it ending that pull request); and a head something other than the run
  moved (its branch checked out where neither the plan nor the run put
  it, or at another tip) ends that pull request, exit 1, none of its
  local writes made, its line naming what moved. A
  proof failed or unreadable, or a base that cannot move, leaves that
  pull request's result at exit 1, the other pull requests unaffected;
  a write git declined ends that pull request there, exit 1; GitHub
  refusing the run's first issue write exits 3, nothing written but the
  fetch's remote-tracking refs and `FETCH_HEAD`; a read or the fetch
  failing before any write exits as that failure does (6 for git, with
  `doctor` next; 2 for a pull request GitHub lacks); a failure after a
  write exits 5, its stop line naming every write made. A later issue's
  write GitHub refused also exits 5. When
  the tool's working directory was in a removed worktree, the report's
  next line, and the exit-5 stop line's, is `cd '<main checkout>'`.
  `--dry-run` runs every read, the fetch and every pre-check, sends the
  ticks' request to the issue write's dry-run interpreter (the request in
  the report) and makes no local write but the fetch's remote-tracking
  refs and `FETCH_HEAD`, exiting as the real run would, never 5. A body's
  `Part of #M` with no `Ticks:` line naming #M is a `WARN` line. Checked
  by `AgentSessionTools.Pull.FinishTest`,
  `AgentSessionTools.Pull.Finish.DecisionsTest` and the close-out cases
  of `AgentSessionTools.GitTest`.

## State

- State is on disk as readable JSON, under
  `$XDG_STATE_HOME/agent-session-tools/<profile>/<checkout-key>/`
  (`~/.local/state` when `$XDG_STATE_HOME` is unset or not an absolute
  path; the checkout key is the checkout root's path with every `/` as
  `-`). Each state file is named in its command's `--help`; that every
  help carries its `State files:` line is checked by `CliTest`'s help
  case. An agent may read them; nothing edits them by hand. The goldens
  pin each state file's shape; the file a help names is tied to the
  function that builds its path, as the line "Derive before
  hand-keeping" under Modules in `AGENTS.md` says. The five so far:
  - `watch/<pr>.json`: two kinds of thing beside the next window's start
    (the whole second before the start of the last poll that read the
    pull request: GitHub dates an item
    at whole seconds and filters the timeline strictly at `since:`, so the
    poll's own second is read again, and the marks keep what it holds from
    printing twice): the reported marks, written when an item is reported
    and never otherwise, so each item prints once and `--since` can still
    reach an older one (the comments reported with each one's `updatedAt`,
    the reviews and line comments reported by url, and the head the last
    `behind` item was reported at, `behindReportedHead`, a key a
    version-1 file may lack), and the seen
    baselines, taken at every poll that read the pull request, since a
    change against them is the news (the pull request's state, the
    threads' last seen resolution, the last head, the required checks'
    vendor facts, never a bucket, and the last known mergeable value);
    written whole at the end of every run that does not end with a
    failed read (a run that a wake ends writes its files, even with a
    failed read beside the wake), for each pull request a poll of the run read (one whose
    every read failed keeps its file as it was).
  - `gates/<name>.json`: a gate's launch record, which the supervisor
    writes and every gate command reads.
  - `checks/<pr>.json`: a pull request's saved classifications (one per
    run id and job name, replaced on a new classify) and the reruns
    recorded, which `checks classify` writes and `checks rerun` reads and
    appends to.
  - `pulls/<pr>.json`: the body as GitHub last returned it, verbatim (its
    line ends and trailing spaces kept), which `pr open` and `pr body N
    FILE` write after their read-back and `pr body N --current` after its
    read; `pr body N FILE` reads it to refuse a body that moved under
    another writer: GitHub's current body is compared with the saved one
    by equality, so no hash is kept and the thing compared is the thing
    saved; and `pr open` reads whether it exists to name the next command
    when a pull request is open from the branch already (`pr body N FILE`
    when a body is saved, `pr body N --current` when none is). A writer
    saves after its read-back, so a read-back that differs leaves the
    file as it was.
  - `updates/<pr>.json`: the tips of `origin/<base>` and `origin/<head>`
    and the worktree's `HEAD` the last `pr update` show read, and what
    the base gained as it showed it, whole (the commits, the files, each
    marked as changed on both sides or by the base alone, the rule
    files, the definitions), which `pr update` writes after a show whose
    head part the text printed (a show's head part: its rule files, the
    files both sides changed, the local commits the push would send and
    `origin/<head>`'s commits `HEAD` lacks; the text cuts the shows at
    20,000 characters over the run, each head part placed whole first,
    the first whatever its size, then the rest of each show, so a show
    alone is always saved and a later one whose head part does not fit
    is not printed, not saved and shown again) and reads to merge and
    push only when its fetch reads the same two tips and `HEAD` is the
    same: compared by equality, as `pulls/<pr>.json` is. The text form's
    cut lines name `updates/<pr>.json` as where the whole of a show is;
    under `--dry-run`, which saves none, they name `pr update N --dry-run
    --json`, whose report holds the whole and which merges, pushes and
    saves nothing; after a failed save, the cut line of a show not saved
    names no state file.
- `pr finish` keeps no state file. Its scratch files' copies,
  `finished/<pr>/` under the main checkout's state dir (the state dir
  whose key is the main checkout's root, whichever worktree the tool
  runs in), are files, not state: each copy keeping the file's path from the
  worktree's root, its bytes and execute bit kept, never removed by the
  tool;
  the dir's path is built by `copiesDirectory` in
  `AgentSessionTools.Pull.Finish.Types` and named in the help. Checked
  by `CliTest`'s tie of the help's path to `copiesDirectory` and
  `Pull.FinishTest`'s whole run.
- `mutate` keeps no state file. Its worktree, `mutate/worktree` under
  the state dir, is a directory, not a file: the detached worktree of
  the checkout the suite runs in, made at the first run and kept between
  runs for its build tree, reset to `HEAD` and cleaned at every run, its
  path built by `AgentSessionTools.Mutate.worktreePath` and named in the
  help; `git worktree remove --force <path>` removes it (a worktree
  locked by hand, `git worktree unlock <path>` first, since the removal
  refuses a locked one). Checked by
  `MutateTest`'s worktree cases and `CliTest`'s tie of the help's path
  to `worktreePath`.
- `diagram render` keeps no state file. Its scratch dir, `diagrams/`
  under the state dir, holds its working files, not state, two per
  source rendered, each named by a key: the MD5 digest of SRC's
  canonical path (32 hex characters), the file name of that path and `-`
  before it when the settings file's temporary name (the `.new` suffix a
  whole write takes, `Files`' `temporarySuffix`) fits the file system's
  limit on a name (`Files`' `nameLengthMax`, 255 bytes, counted in UTF-8
  bytes), else the digest alone: the prepared source, `<key>.mmd`, and
  the settings file, `<key>.puppeteer.json`; each is written over by
  that source's next render, the files of other sources staying, one key
  per canonical path whose bytes are UTF-8, an MD5 collision aside (a
  path holding a byte that is not UTF-8 can share a key: the entry's
  Doubts); the tool reads none of them, and they are kept so a render
  can be run again by hand; the dir's path is built by
  `AgentSessionTools.Diagram.scratchDirectory` and named in the render
  help, and the two files' names in the group's help. Checked by
  `DiagramTest`'s render case, its two-sources case, its case of two
  paths differing only by `-` against `/` and its case of a file name
  past the bound, and `CliTest`'s tie of the render help's path to
  `scratchDirectory` and of the group help's working files to
  `preparedSourcePath` and `settingsFilePath`.
- A gate's log is not state: it lives under the profile's `log-dir` as
  `agent-session-tools/<profile>/<checkout-key>/<name>.log`, and holds the
  supervisor's header line (the gate's name, when it started, the
  supervisor's pid), the command's output, the `EXIT=<code>` line once the
  command has exited, and, when the supervisor stopped before writing its
  record or its exit, the supervisor's own stop line; `gate forget` removes
  it with the record. `mutate`'s logs live beside the gate logs, under
  `mutate/` in the gate log dir (the Words list of `AGENTS.md`: `[gate]
  log-dir` plus `agent-session-tools/<profile>/<checkout-key>/`, the
  path `doctor`'s gate log dir line prints): `unmutated.log`, one
  `<name>-<n>.log` per mutant's run, and `survivors.toml`, the survived
  and flaky mutants as a mutants file; each run removes the previous
  run's logs there first (each removal read back, exit 5 when a file is
  still there); at the start the run removes every file under `mutate/`
  at any depth but the survivors file and a mutants file the call named
  that lies there (a link there is one entry, removed itself, nothing
  under its target touched), and at the end the survivors file is
  written, or removed when no mutant survived or was flaky; the
  report names each log relative to the gate log dir. Checked, for the
  gate's log, by `GateTest`'s paths case, its supervisor cases (the
  header, the output, then `EXIT=` last; a command that could not start
  leaving the header alone) and its forget cases (the record and the log
  removed), the supervisor's own stop line in the log by review; and,
  for `mutate`'s logs, by `MutateTest`'s logs cases and `CliTest`'s tie
  of the help's path to `logsDirectory`.
