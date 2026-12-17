# The command line: the rules every command obeys (read AGENTS.md first)

These rules bind every command for every reader. An agent cannot ask a
follow-up question of a line it did not understand, so each rule is law
here, and each says where the repository checks it.

## Output and messages

- The first line of stdout answers the question: the verdict, or whatever
  was asked for. The rest is detail, one item per line, in aligned columns,
  ASCII only: `OK`, `FAIL`, `WARN`, `SKIP`, `[x]`, `->`. Checked by every
  render test, which asserts printable ASCII over the whole output.
- A refusal or an error is one line on stderr, the stop line (`Stop` in
  `AgentSessionTools.Render`, rendered once by `renderStop`), in this form:
  `agent-session-tools: <command>: <what> (<where>); <why>.` When a next
  command exists, `next: <command>` follows on its own line; the command is
  whole and runnable as is, with no placeholder. A command that refuses on
  several pre-checks prints every refusal, then one next line. Checked by
  the render test of each stop line; review.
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
  fields is `--json | jq`, the intended use; no flag reshapes output.
  Commands grow by field within a subject, never by shape. The command
  words and flags have a budget beside the module limits: `ModuleRulesTest`
  counts them from the `Cli` specs against a limit set from the first
  measurement with its reason; past the limit, a new one retires or merges
  one. Checked by `ModuleRulesTest`; review.
- The token never appears in output, logs, state or argv. Checked by the
  token's type, which derives neither `Show` nor `Eq` and has no JSON
  instance, with the Authorization header as its one use; and by its test
  file, which names the vetted reference the code imitates.

## Exit codes

Exit codes mean one thing each across every command. Every command can
return 2 and 6, so a command's own list shows only the others. `--help`
lists them, and the request count per run. Checked by derivation: `--help`
is built from the command's exit list (one list per command, in the
command's spec module: `doctorExitHelp` in `AgentSessionTools.Cli.Doctor`,
tied to `doctorExit` by tests) and the count
constant; a test ties the help to the list, and the exits the command's
reports produce to the same list, both ways; `ExitTest` pins the seven
codes; the parse-table test reads every command's `--help`.

| exit | meaning | what the agent does |
| --- | --- | --- |
| 0 | done: the report printed, the gate passed, the write landed as planned | continue |
| 1 | the subject failed: a red required check, a gate that exited nonzero or vanished, a broken doctor line, a private term found | read the report and fix the subject |
| 2 | usage or profile error; nothing ran | fix the call or the profile |
| 3 | refused before any write, by a pre-check or by GitHub's own refusal (a 422); the message names the next command when one exists | run the next command, or fix what the refusal names |
| 4 | not finished: the subject is still running (a wait's bound elapsed, or a status read found it pending); state saved | call again, or wait |
| 5 | written, but the read-back differs from the plan | check by hand before anything else |
| 6 | the tool could not reach or read (GitHub, the network, a file it was told to read) | `doctor`, then retry |

The sum is `Exit` in `AgentSessionTools.Exit`, seven constructors in this
order; each report, refusal and error type carries an exit function named
`<report>Exit` beside it (`doctorExit`); `exitCode` is the one place it
becomes a process code.

## Waiting

- A wait names the event it waits for, has a bound (the profile's, or
  `--bound SECS`) under the harness's 600 s ceiling on one foreground
  command (the harness's Bash tool documents its `timeout` parameter as at
  most 600000 ms for a foreground command), ends on the event, and on the
  bound exits 4 with the state saved so the next call resumes. Checked
  through the `Clock` effect:
  `.hlint.yaml` lets only `AgentSessionTools.Clock` call `threadDelay`, so
  a test runs every wait on a fixed clock and nothing sleeps.
- The agent calls a waiting command as one foreground command with the
  harness's command timeout at 600000 ms, and calls again on 4. Settled by
  the gate ticket's spike: a program that blocks inside itself for the
  profile's bound (540 s), run that way, returned normally with its output
  and exit; the harness's monitor tool was not tried, since the first
  option held. A hand-typed loop that pauses with the shell's `sleep` is
  not the same thing: the harness refuses a foreground `sleep`.
- A log is read whole, never cut while being written: `gate wait` reads the
  file whole through `Files.readBytes` every poll and inspects its header
  (the supervisor's pid must be the record's) and its last line (`EXIT=<n>`
  once the command has exited). Checked by `GateTest`; review.

## Writes

- Anything that posts has `--dry-run`, which prints the exact requests and
  exits 0; it runs every pre-check first; and it reads its write back,
  because a remote write has no transaction and the read-back is the
  receipt. Checked by the parse-table row of every writer with `--dry-run`
  added, and by the read-back case in the writer's tests.
- A writing command's pre-checks refuse a private term, the attribution
  trailer and the attribution line: the terms are every profile's plus the
  two held in code (`AgentSessionTools.Private`), the same terms `scan`
  runs with over the tree. Checked by the scan tests over the held terms,
  and by the pre-check tests of each writer when it lands.

## State

- State is on disk as readable JSON, under
  `$XDG_STATE_HOME/agent-session-tools/<profile>/<checkout-key>/`
  (`~/.local/state` when the variable is unset; the checkout key is the
  checkout root's path with every `/` as `-`), and named in `--help`:
  `gates/<name>.json` is a gate's launch record. An agent may read it;
  nothing edits it by hand. Checked by the goldens that pin each state
  file's shape.
- A gate's log is not state: it lives under the profile's `log-dir` as
  `agent-session-tools/<profile>/<checkout-key>/<name>.log`, holds the
  supervisor's header line, the command's output and the `EXIT=<code>`
  line, and `gate forget` removes it with the record.
