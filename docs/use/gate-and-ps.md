# Using gate and ps

A gate is a build or test command the tool starts detached from your
session and waits on by its log, so the command outlives the 600-second
limit on one tool call. `ps` lists what runs under the checkout, so you see
it before a pause and at a resume. The outputs below are pasted from one
run of version 0.1.0 on 2026-12-17 in a sandbox; three placeholders stand
for the sandbox's paths and nothing else is changed: `<state-dir>` is the
directory the gate's record lives in, `<log-dir>` the directory its log
lives in, `<checkout>` the checkout root. Each command's exit code is on
the line after its output. `--profile example` names the sandbox's
profile; in a checkout whose origin a profile names, leave it out.

## One session, start to end

The command here fails on purpose after eight seconds, so the page shows
both a wait that hits its bound and a wait that sees the failure. In a
session the bound is 540 (the first rule below); here it is 2, so the
first wait returns before the command ends.

Start the gate. The line names the command's pid and the log; a dirty
tree adds a `WARN` line with its rows.

```
$ agent-session-tools --profile example gate launch build -- sh -c 'echo building; sleep 8; echo error: boom; exit 2'
launched build pid=208199 log=<log-dir>/build.log
exit: 0
```

See what runs under the checkout while the gate runs: the shell these
commands ran from, the gate's supervisor (the detached process that runs
the command, writes the record and ends the log), the command and its
sleep. A process of another account is counted, not listed. Nothing is
killed.

```
$ agent-session-tools ps
OK: 4 processes under <checkout>, 74 could not be read
208137  -  bash /tmp/ast-lane1/sandbox-run.sh
208194  -  /nix/store/47gvhlx824pb9hidaki9mbp57p0vg0lw-agent-session-tools-0.1.0/bin/agent-session-tools --profile example gate run build -- sh -c echo building; sleep 8; echo error: boom; exit 2
208199  -  sh -c echo building; sleep 8; echo error: boom; exit 2
208200  -  sleep 8
exit: 0
```

Wait on the gate with a bound. The bound elapsed first: exit 4, the
verdict says the gate still runs, the log's last lines follow, and the
last line is the command to call next, whole.

```
$ agent-session-tools --profile example gate wait build --bound 2
WARN: build running after 2 s
# agent-session-tools gate build started 2026-12-17T21:15:35.504065092Z supervisor 208194
building
next: agent-session-tools --profile example gate wait build
exit: 4
```

Call wait again. The command ended with exit 2: exit 1, the verdict names
that exit, and the tail ends with the `EXIT=2` line the tool wrote.

```
$ agent-session-tools --profile example gate wait build --bound 540
FAIL: build failed with exit 2 after 8 s
# agent-session-tools gate build started 2026-12-17T21:15:35.504065092Z supervisor 208194
building
error: boom
EXIT=2
exit: 1
```

List every gate with a record. The verdict is `WARN` while any runs (exit
4), `FAIL` when any failed, else `OK`; then one row per gate with its
log's last line.

```
$ agent-session-tools --profile example gate status
FAIL: 1 of 1 failed
FAIL  build  failed with exit 2  EXIT=2
exit: 0
```

Read the log whole: the header line, the command's output, the
`EXIT=<code>` line.

```
$ agent-session-tools --profile example gate log build
# agent-session-tools gate build started 2026-12-17T21:15:35.504065092Z supervisor 208194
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
OK: 1 process under <checkout>, 74 could not be read
208137  -  bash /tmp/ast-lane1/sandbox-run.sh
exit: 0
```

## The three rules under a tool timeout

1. Wait with `--bound 540` inside a tool call whose timeout is 600 seconds
   (600000 ms). Exit 4 means the gate still runs: call `gate wait` again
   with the same name, as the output's last line says.
2. Run `gate status` before any launch when a session resumes: a gate from
   before the pause may still run, and a launch under a running gate's
   name is refused (exit 3). Run `ps` before a pause and at a resume to see
   what runs under the checkout; it kills nothing.
3. Run `gate forget NAME` once the log is read. A name is refused while its
   gate runs or is still starting; after forget, it is free.

## Where the files are

- The record: `<state-dir>/gates/<name>.json`, where `<state-dir>` is
  `$XDG_STATE_HOME/agent-session-tools/<profile>/<checkout-key>/`
  (`~/.local/state` when the variable is unset; the checkout key is the
  checkout root's path with every `/` as `-`). You may read it; nothing
  edits it by hand.
- The log: `<log-dir>/<name>.log`, where `<log-dir>` is the profile's
  `[gate] log-dir` plus `agent-session-tools/<profile>/<checkout-key>/`.
- `agent-session-tools doctor` prints the state dir on its `state dir
  writable` line; `gate launch` prints the log's path, and `gate log NAME`
  prints the log.
