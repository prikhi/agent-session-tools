# Using gate and ps

A gate is a build or test command the tool starts detached from your
session and waits on by its log, so the command outlives the 600-second
limit on one tool call. `ps` lists what runs under the checkout, so you see
it before a pause and at a resume. The outputs are from one run of version
0.1.0 on 2026-12-17. Three placeholders stand in the outputs for the
sandbox's paths: `<state-dir>` is the directory that holds `gates/`,
where the gate's record (its JSON file) lives; `<log-dir>` is the
directory the gate's log lives in; `<checkout>` is the checkout root.
Each command's exit code is on the line after its output. `--profile
example` picks the sandbox's profile. Leave `--profile` out when a
profile names your checkout's origin (the profile bullet below).

## One session, start to end

The command here fails on purpose after eight seconds, so the page shows
both a wait that hits its bound and a wait that sees the failure. In a
session the foreground bound is 540 (the first rule below); here it is
2, so the first wait returns before the command ends.

Start the gate: `gate launch NAME -- CMD ARGS...` (here NAME is `build`
and CMD is `sh`). NAME is letters, digits, dot, underscore and dash. CMD
runs in the checkout root, whatever directory you launch from. The line
names the command's pid and the log; a dirty tree adds
`WARN dirty tree: N rows` and the rows.

```
$ agent-session-tools --profile example gate launch build -- sh -c 'echo building; sleep 8; echo error: boom; exit 2'
launched build pid=759586 log=<log-dir>/build.log
exit: 0
```

See what runs under the checkout while the gate runs: the shell these
commands ran from, the gate's supervisor (the detached process that runs
the command, writes the record and ends the log), the command and its
sleep. A process whose files your account may not read (another
account's), or whose `stat` line does not parse, is counted, not listed:
the number before `could not be read` on the verdict line counts both. Nothing is killed. `ps` reads no profile; it finds the
checkout root from the working directory, which may be any directory
under that root.

```
$ agent-session-tools ps
OK: 4 processes under <checkout>, 75 could not be read
759526  -  bash
759581  -  /nix/store/ra5lwn8dhgw0kigyxgjgqd5mrscqm2b0-agent-session-tools-0.1.0/bin/agent-session-tools --profile example gate run build -- sh -c echo building; sleep 8; echo error: boom; exit 2
759586  -  sh -c echo building; sleep 8; echo error: boom; exit 2
759587  -  sleep 8
exit: 0
```

List the gates while one runs: `WARN`, exit 4, and the row shows the
log's last line.

```
$ agent-session-tools --profile example gate status
WARN: 1 of 1 running
WARN  build  running  building
exit: 4
```

Wait on the gate with a bound. The bound elapsed first: exit 4, the
verdict says the gate still runs, the log's last 20 lines (the tail's fixed
size: enough for a compiler's error and the lines that led to it) follow,
and the last line is the command to call next, whole.

```
$ agent-session-tools --profile example gate wait build --bound 2
WARN: build running after 2 s
# agent-session-tools gate build started 2026-12-17T22:44:13.323841431Z supervisor 759581
building
next: agent-session-tools --profile example gate wait build
exit: 4
```

Call wait again. The command ended with exit 2: exit 1, the verdict names
that exit, and the tail ends with the `EXIT=2` line the tool wrote.

```
$ agent-session-tools --profile example gate wait build --bound 540
FAIL: build failed with exit 2 after 8 s
# agent-session-tools gate build started 2026-12-17T22:44:13.323841431Z supervisor 759581
building
error: boom
EXIT=2
exit: 1
```

List every gate with a record. The verdict is `WARN` while any runs,
`FAIL` when any failed or vanished (its supervisor gone with no `EXIT=`
line in the log and no exit in the record), else `OK`; then one row per
gate with its log's last line. `gate status` exits 4 while any gate runs,
else 0, for `FAIL` as for `OK`: its exit does not follow its verdict,
where `gate wait`'s does (exit 1 above).

```
$ agent-session-tools --profile example gate status
FAIL: 1 of 1 failed
FAIL  build  failed with exit 2  EXIT=2
exit: 0
```

Read the log whole: the header line, the command's output, the
`EXIT=<code>` line. For a long log, `tail` or `grep` the file `gate
launch` named; `gate log` prints it whole.

```
$ agent-session-tools --profile example gate log build
# agent-session-tools gate build started 2026-12-17T22:44:13.323841431Z supervisor 759581
building
error: boom
EXIT=2
exit: 0
```

Forget the gate once the log is read: the record and the log go, and the
name is free again.

```
$ agent-session-tools --profile example gate forget build
OK: build forgotten
removed <state-dir>/gates/build.json
removed <log-dir>/build.log
exit: 0
```

Look again before the session pauses: only the shell is left.

```
$ agent-session-tools ps
OK: 1 process under <checkout>, 75 could not be read
759526  -  bash
exit: 0
```

## The three rules under a tool timeout

1. In the foreground, set the tool call's timeout to 600000 ms, then wait
   with `--bound 540` (60 s under the 600 s timeout). Exit 4 means the
   gate still runs: call the `next:` line, whole, the same way.
   `gate wait NAME` with no `--bound` waits the profile's
   `[gate] bound-seconds` (540 in the example profile), so the `next:`
   line, which names no bound, stays under the timeout while that key is
   540 or less.
   For a build that runs longer than 540 s, one call can wait it out
   instead, in the background: `--bound` from 600 to 7200 (more is
   refused, exit 2), run as a Bash call with `run_in_background` (no
   timeout of its own needed) or as a command of the harness's REPL tool
   (a second tool of the harness's that runs commands, beside the Bash
   tool) given a timeout of a few seconds, past which the harness moves it to
   the background. The harness tells the session when it ends, and the
   wait's report and its exit are in that command's output, its verdict
   on the first line. Its
   `next:` line names no bound, so run it in the background again with
   the `--bound` added.
2. Run `gate status` before any launch when a session resumes: a gate from
   before the pause may still run, and a launch under a running gate's
   name is refused (exit 3). Run `ps` before a pause and at a resume to see
   what runs under the checkout; it kills nothing.
3. Run `gate forget NAME` once the log is read. `gate forget NAME` exits 3
   while its gate runs, or has launched and not yet written its record;
   after forget the name is free for `gate launch`.

## Where the files are

- The profile: `$XDG_CONFIG_HOME/agent-session-tools/profiles/<name>.toml`
  (`~/.config` when the variable is unset or not an absolute path). The
  profile whose `[repository] origin` matches the checkout's origin URL
  (ssh or https spelling) is picked; `--profile NAME` overrides. `[gate]`
  holds `log-dir` (where the logs go), `poll-seconds` (how often a wait
  reads the log) and `bound-seconds` (the bound a wait without `--bound`
  uses). `profiles/example.toml` in the repository shows every key. When
  no profile matches, `doctor`'s next command names the directory and
  writes the smallest profile into it.
- The record: `<state-dir>/gates/<name>.json`, where `<state-dir>` is
  `$XDG_STATE_HOME/agent-session-tools/<profile>/<checkout-key>/`
  (`~/.local/state` when the variable is unset or not an absolute path;
  the checkout key is the checkout root's path with every `/` as `-`).
  Read it; do not edit it.
- The log: `<log-dir>/<name>.log`, where `<log-dir>`, the gate log dir,
  is the profile's `[gate] log-dir` plus
  `agent-session-tools/<profile>/<checkout-key>/`.
- `agent-session-tools doctor` prints the state dir on its `state dir
  writable` line and the gate log dir on its `gate log dir writable` line.
  The `gate log dir writable` line reads `SKIP` when the profile has no
  `[gate]` table, or, when the `state dir writable` line skips, with that
  line's reason (git missing, the profile line broken, or no profile for
  the origin). Either dir line reads `FAIL`, with the next command, when
  its dir cannot be made or written. doctor makes each dir when it
  is missing (the probe file's write creates the dir and its parents): the
  state dir under `$XDG_STATE_HOME`, the gate log dir under the profile's
  `[gate] log-dir`. A sandbox that moves the XDG dirs still gets a dir
  made under its profile's `[gate] log-dir`, outside the sandbox's root
  when that key points outside it, and doctor's own probe writes there
  first; so a session checking that a sandbox keeps its writes inside
  its root sets that key under the root in the sandbox's copy of the
  profile before it runs `doctor`, and then reads the `gate log dir
  writable` line as the receipt of where the gate's writes will land.
  `gate launch` prints the log's path, and `gate log NAME` prints the
  log. Every `gate` command needs a profile (`--profile NAME`, or
  doctor's `profile matches origin` line reading `OK`) with a `[gate]`
  table (without one, the command stops naming the table and its keys),
  an origin that git can read in the checkout (`--profile NAME` alone is
  not enough: the checkout is read whole, its root and its origin), and
  doctor's `state dir writable` and `git present` lines reading `OK`; the
  gate commands that write under the gate log dir, `gate launch` and
  `gate forget`, also need the `gate log dir writable` line reading `OK`
  (a launch writes its log there, a forget removes it), so one `doctor`
  run checks every line they need; `ps` needs `git present` alone; the gh
  lines (`gh present`, `gh logged in`, `token readable`) matter only to
  the commands that call GitHub.
