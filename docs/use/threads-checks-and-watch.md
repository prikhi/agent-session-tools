# Using threads, checks and watch

`threads` prints a pull request's review threads whole, each to its last
reply, then its reviews and its conversation comments, so a reply answers
the last word of a thread, not its root. `checks status` answers whether
the required checks pass; `checks classify` says why a red one is red and
whether a rerun is allowed. `watch` prints what changed on your pull
requests since you last looked, and `watch --wait` waits for the change
that needs you. The outputs below are from one session on pull request
#124 of this tool's own repository, staged for this page and closed
unmerged: no earlier pull request there had a review thread or a red
check. The owner's account wrote its commits, its review threads and its
comments for the page. The outputs are from version 0.1.0 on 2026-12-29,
their times in UTC. One placeholder stands in them: `<state-dir>` is the
state dir, the directory `doctor` prints on its `state dir writable`
line. In a file's name below, `<pr>` is a pull request's number, which
the commands take as `N`. Each command's exit code is on the line after
its output. The line `agent-session-tools: state written: ...` is on
stderr, the rest on stdout. No command here names `--profile`, since a
profile names the checkout's origin; give `--profile NAME` when no
profile names the checkout's origin.

## One session, start to end

The pull request's first commit added two trailing spaces to a README
line, which the doc lint allows, so its check passed. Its second commit
marked a README bullet with an asterisk, which the lint refuses, so its
check failed; its third commit restored the dash. The waits use a bound
of 540, the bound a foreground call uses (How to call a wait, below), and one uses
30, so the page shows a wait that hits its bound.

Right after the first push the check is still running: `WARN`, exit 4,
and the next line is the wait for the change.

```
$ agent-session-tools checks status 124
WARN: 1 of 1 required check pending
pending  check  https://github.com/prikhi/agent-session-tools/actions/runs/52478715760/job/162347675715
next: agent-session-tools watch 124 --wait
exit: 4
```

The wait on the first commit woke when its check passed. Its first poll
printed the `checks` summary and the `mergeable` value as they stood,
which did not wake it; the `pass` four minutes later did.

```
$ agent-session-tools watch 124 --wait --bound 540
agent-session-tools: state written: <state-dir>/watch/124.json
OK: 3 items on 1 pull request since 2026-12-28T08:09:08Z
== #124 A Pull Request Staged For The Usage Page's Samples
2026-12-29T08:09:09Z  checks     pending 1
2026-12-29T08:09:09Z  mergeable  MERGEABLE
2026-12-29T08:13:12Z  checks     pass 1
exit: 0
```

The second commit was then pushed, and this wait
woke on its red. The `head` item names the move; the two `pending`
items did not wake the wait, so they were held and print with the
report; the `fail` summary with `new red: check` woke it. Exit 0, and no
resume line, the `next:` line a wait prints on its bound to run the same
wait again: a wait that wakes prints none. Its only next lines are
`pr update N`, one after each `behind` or `CONFLICTING` item, and `pr
finish N`, one after each `merged` item.

```
$ agent-session-tools watch 124 --wait --bound 540
agent-session-tools: state written: <state-dir>/watch/124.json
OK: 4 items on 1 pull request since 2026-12-29T08:13:11Z
== #124 A Pull Request Staged For The Usage Page's Samples
2026-12-29T08:15:31Z  head    ef6adc6 -> 3043458  push
2026-12-29T08:17:09Z  checks  pending 1
2026-12-29T08:18:09Z  checks  pending 1
2026-12-29T08:19:10Z  checks  fail 1  red: check  new red: check
exit: 0
```

The status reads red: `FAIL`, exit 1, and the next line classifies.

```
$ agent-session-tools checks status 124
FAIL: 1 of 1 required check red
fail  check  https://github.com/prikhi/agent-session-tools/actions/runs/52480099925/job/162352264406
next: agent-session-tools checks classify 124
exit: 1
```

Classify reads the red job's evidence and names its class. Here it is
`Ours`, the change's own failure: a step failed, the base's newest five
runs of the job passed, no other job of a matrix passed the step, and
the log's tail, which runs to the job's last `##[error]` line, holds the
lint's three errors. The evidence is saved
for `checks rerun`, which refuses a rerun of an `Ours`.

```
$ agent-session-tools checks classify 124
agent-session-tools: state written: <state-dir>/checks/124.json
1 red job classified
check  Ours  GitHub Actions 1000003210  attempt 1
  failing step: Run nix flake check -L, exit 1
  base: pass pass pass pass pass
  siblings passed: no
  log tail:
    2026-12-29T08:18:05.8172934Z copying path '/nix/store/j0vn7d8954pp81bykljvav4vnd4mlwfd-git-2.56.1' from 'https://cache.nixos.org'...
    2026-12-29T08:18:05.8174098Z copying path '/nix/store/8nxrs708ws5zfd3133knva8lmxhhwl88-markdownlint-cli2-0.24.2' from 'https://cache.nixos.org'...
    2026-12-29T08:18:06.2806060Z building '/nix/store/8nm6ivvk5ryhjni6i2m4lxp331nc2sh8-markdownlint.drv'...
    2026-12-29T08:18:06.6792403Z markdownlint> markdownlint-cli2 v0.24.2 (markdownlint v0.42.2)
    2026-12-29T08:18:06.6793187Z markdownlint> Finding: **/*.md !dist-newstyle/** !result/** !result-*/**
    2026-12-29T08:18:06.6939786Z markdownlint> Linting: 10 files
    2026-12-29T08:18:06.9471638Z copying path '/nix/store/wmjh93sw5i2n1ly2b3r930n5nwgpxci5-fourmolu-0.19.0.1-doc' from 'https://cache.nixos.org'...
    2026-12-29T08:18:06.9482363Z copying path '/nix/store/89cf8w7m4zaxfaisc04ddmhjbp0g5f72-ghc-lib-parser-9.12.3.20251228' from 'https://cache.nixos.org'...
    2026-12-29T08:18:06.9502637Z copying path '/nix/store/qxd6is8vva25wyp6wmjbml2az7lrd5r1-ghc-lib-parser-ex-9.12.0.0-doc' from 'https://cache.nixos.org'...
    2026-12-29T08:18:06.9846146Z copying path '/nix/store/mc5s2hc1yi4zldhwn68mqafgmzp0627i-hlint-3.10-doc' from 'https://cache.nixos.org'...
    2026-12-29T08:18:07.7428271Z building '/nix/store/p1jsxc4bk3mk4pfmqnjkkf4iyys37p5b-agent-session-tools-0.1.0.drv'...
    2026-12-29T08:18:08.2956258Z markdownlint> Summary: 3 issues in 1 file
    2026-12-29T08:18:08.2966341Z markdownlint> README.md:7:1 error MD004/ul-style Unordered list style [Expected: dash; Actual: asterisk]
    2026-12-29T08:18:08.2986814Z markdownlint> README.md:16 error MD032/blanks-around-lists Lists should be surrounded by blank lines [Context: "[docs/use/gate-and-ps.md](docs..."]
    2026-12-29T08:18:08.3016196Z markdownlint> README.md:17 error MD032/blanks-around-lists Lists should be surrounded by blank lines [Context: "- `scan`: finds private terms ..."]
    2026-12-29T08:18:15.0710310Z error: failed to build attribute 'checks.x86_64-linux.markdownlint', build of '/nix/store/8nm6ivvk5ryhjni6i2m4lxp331nc2sh8-markdownlint.drv^*' failed: Cannot build '/nix/store/8nm6ivvk5ryhjni6i2m4lxp331nc2sh8-markdownlint.drv'.
    2026-12-29T08:18:15.0711569Z        Reason: builder failed with exit code 1.
    2026-12-29T08:18:15.0711985Z        Output paths:
    2026-12-29T08:18:15.0712385Z          /nix/store/2la5lc21jlakj1w9di3d614mzxnh42pi-markdownlint
    2026-12-29T08:18:15.0712951Z        Last 7 log lines:
    2026-12-29T08:18:15.0713493Z        > markdownlint-cli2 v0.24.2 (markdownlint v0.42.2)
    2026-12-29T08:18:15.0714186Z        > Finding: **/*.md !dist-newstyle/** !result/** !result-*/**
    2026-12-29T08:18:15.0715012Z        > Linting: 10 files
    2026-12-29T08:18:15.0715456Z        > Summary: 3 issues in 1 file
    2026-12-29T08:18:15.0716190Z        > README.md:7:1 error MD004/ul-style Unordered list style [Expected: dash; Actual: asterisk]
    2026-12-29T08:18:15.0717321Z        > README.md:16 error MD032/blanks-around-lists Lists should be surrounded by blank lines [Context: "[docs/use/gate-and-ps.md](docs..."]
    2026-12-29T08:18:15.0718571Z        > README.md:17 error MD032/blanks-around-lists Lists should be surrounded by blank lines [Context: "- `scan`: finds private terms ..."]
    2026-12-29T08:18:15.0719451Z        For full logs, run:
    2026-12-29T08:18:15.0720038Z          nix log /nix/store/8nm6ivvk5ryhjni6i2m4lxp331nc2sh8-markdownlint.drv
    2026-12-29T08:18:15.0910359Z ##[error]Process completed with exit code 1.
exit: 0
```

The owner's account then wrote a review with two line comments on the
changed line, and answered the first. `threads` prints each thread
whole: its file and line, resolved or unresolved, then its root and
every reply in order; then the reviews with their states, then the
conversation comments, each list oldest first. The second review, with
no body, is the one GitHub made for the reply.

```
$ agent-session-tools threads 124
2 threads, 2 unresolved; 2 reviews; 0 comments
README.md:7 unresolved
  prikhi 2026-12-29T08:20:04Z
    Is the asterisk meant to be here? The lint wants a dash on every bullet.
  prikhi 2026-12-29T08:20:06Z
    Yes: it is the one character that makes the check fail for the page's red sample. The next commit restores the dash.
README.md:7 unresolved
  prikhi 2026-12-29T08:20:04Z
    The bullet still says what doctor answers; nothing else on this line changes.
reviews:
  prikhi 2026-12-29T08:20:04Z COMMENTED on 3043458
    A review written for the usage page: two threads on the changed line, one of them answered and resolved, and one comment on the conversation.
  prikhi 2026-12-29T08:20:06Z COMMENTED on 3043458
comments: none
exit: 0
```

The first thread was resolved and a comment posted on the conversation:
the thread reads `resolved by prikhi`, and the counts on the first line
moved.

```
$ agent-session-tools threads 124
2 threads, 1 unresolved; 2 reviews; 1 comment
README.md:7 resolved by prikhi
  prikhi 2026-12-29T08:20:04Z
    Is the asterisk meant to be here? The lint wants a dash on every bullet.
  prikhi 2026-12-29T08:20:06Z
    Yes: it is the one character that makes the check fail for the page's red sample. The next commit restores the dash.
README.md:7 unresolved
  prikhi 2026-12-29T08:20:04Z
    The bullet still says what doctor answers; nothing else on this line changes.
reviews:
  prikhi 2026-12-29T08:20:04Z COMMENTED on 3043458
    A review written for the usage page: two threads on the changed line, one of them answered and resolved, and one comment on the conversation.
  prikhi 2026-12-29T08:20:06Z COMMENTED on 3043458
comments:
  prikhi 2026-12-29T08:20:25Z
    The check on the second commit is red on purpose; the third commit makes it green. Nothing here is for master.
exit: 0
```

`--json` prints the typed report the text is rendered from, each body
whole and each item with its url.

```
$ agent-session-tools threads 124 --json
{"comments":[{"at":"2026-12-29T08:20:25Z","body":"The check on the second commit is red on purpose; the third commit makes it green. Nothing here is for master.","by":"prikhi","updatedAt":"2026-12-29T08:20:25Z","url":"https://github.com/prikhi/agent-session-tools/pull/124#issuecomment-8179282649"}],"reviewThreads":[{"comments":[{"at":"2026-12-29T08:20:04Z","body":"Is the asterisk meant to be here? The lint wants a dash on every bullet.","by":"prikhi","updatedAt":"2026-12-29T08:20:04Z","url":"https://github.com/prikhi/agent-session-tools/pull/124#discussion_r5083517402"},{"at":"2026-12-29T08:20:06Z","body":"Yes: it is the one character that makes the check fail for the page's red sample. The next commit restores the dash.","by":"prikhi","updatedAt":"2026-12-29T08:20:06Z","url":"https://github.com/prikhi/agent-session-tools/pull/124#discussion_r5083517598"}],"resolution":{"contents":"prikhi","tag":"Resolved"},"site":{"line":{"contents":7,"tag":"OnNewLine"},"path":"README.md"},"standing":"Current"},{"comments":[{"at":"2026-12-29T08:20:04Z","body":"The bullet still says what doctor answers; nothing else on this line changes.","by":"prikhi","updatedAt":"2026-12-29T08:20:04Z","url":"https://github.com/prikhi/agent-session-tools/pull/124#discussion_r5083517409"}],"resolution":{"tag":"Unresolved"},"site":{"line":{"contents":7,"tag":"OnNewLine"},"path":"README.md"},"standing":"Current"}],"reviews":[{"at":"2026-12-29T08:20:04Z","body":"A review written for the usage page: two threads on the changed line, one of them answered and resolved, and one comment on the conversation.","by":"prikhi","commit":"30434583fa0518659d87ea35f54622deb81c1dd4","state":"ReviewCommented","url":"https://github.com/prikhi/agent-session-tools/pull/124#pullrequestreview-6542033379"},{"at":"2026-12-29T08:20:06Z","body":"","by":"prikhi","commit":"30434583fa0518659d87ea35f54622deb81c1dd4","state":"ReviewCommented","url":"https://github.com/prikhi/agent-session-tools/pull/124#pullrequestreview-6542033608"}]}
exit: 0
```

`--unresolved` prints only the threads not marked resolved; the reviews
and the comments still print.

```
$ agent-session-tools threads 124 --unresolved
1 thread, 1 unresolved; 2 reviews; 1 comment
README.md:7 unresolved
  prikhi 2026-12-29T08:20:04Z
    The bullet still says what doctor answers; nothing else on this line changes.
reviews:
  prikhi 2026-12-29T08:20:04Z COMMENTED on 3043458
    A review written for the usage page: two threads on the changed line, one of them answered and resolved, and one comment on the conversation.
  prikhi 2026-12-29T08:20:06Z COMMENTED on 3043458
comments:
  prikhi 2026-12-29T08:20:25Z
    The check on the second commit is red on purpose; the third commit makes it green. Nothing here is for master.
exit: 0
```

A plain `watch`, with no `--wait`, prints what changed since the last
poll: the two reviews, the three line comments and the conversation
comment, each body under its line. Its window opens at the whole second
before the last poll's start (08:19:10, the wait above). The first
thread's resolution prints no `thread` item: this poll saw the thread
for the first time, already resolved, and a `thread` item is a change
against a thread seen before.

```
$ agent-session-tools watch 124
agent-session-tools: state written: <state-dir>/watch/124.json
OK: 6 items on 1 pull request since 2026-12-29T08:19:09Z
== #124 A Pull Request Staged For The Usage Page's Samples
2026-12-29T08:20:04Z  review   prikhi  COMMENTED  https://github.com/prikhi/agent-session-tools/pull/124#pullrequestreview-6542033379
    A review written for the usage page: two threads on the changed line, one of them answered and resolved, and one comment on the conversation.
2026-12-29T08:20:04Z  line     prikhi  README.md:7  https://github.com/prikhi/agent-session-tools/pull/124#discussion_r5083517402
    Is the asterisk meant to be here? The lint wants a dash on every bullet.
2026-12-29T08:20:04Z  line     prikhi  README.md:7  https://github.com/prikhi/agent-session-tools/pull/124#discussion_r5083517409
    The bullet still says what doctor answers; nothing else on this line changes.
2026-12-29T08:20:06Z  review   prikhi  COMMENTED  https://github.com/prikhi/agent-session-tools/pull/124#pullrequestreview-6542033608
2026-12-29T08:20:06Z  line     prikhi  README.md:7  https://github.com/prikhi/agent-session-tools/pull/124#discussion_r5083517598
    Yes: it is the one character that makes the check fail for the page's red sample. The next commit restores the dash.
2026-12-29T08:20:25Z  comment  prikhi  https://github.com/prikhi/agent-session-tools/pull/124#issuecomment-8179282649
    The check on the second commit is red on purpose; the third commit makes it green. Nothing here is for master.
exit: 0
```

The third commit, the fix, restored the dash and was pushed. The wait
woke on green: the `head` item, two held `pending` items, then
`pass 1`, every required check passing.

```
$ agent-session-tools watch 124 --wait --bound 540
agent-session-tools: state written: <state-dir>/watch/124.json
OK: 4 items on 1 pull request since 2026-12-29T08:20:26Z
== #124 A Pull Request Staged For The Usage Page's Samples
2026-12-29T08:20:46Z  head    3043458 -> d100977  push
2026-12-29T08:21:04Z  checks  pending 1
2026-12-29T08:22:05Z  checks  pending 1
2026-12-29T08:26:08Z  checks  pass 1
exit: 0
```

The status reads green: `OK`, exit 0, and no next line.

```
$ agent-session-tools checks status 124
OK: 1 required check passes
pass  check  https://github.com/prikhi/agent-session-tools/actions/runs/52480693110/job/162354230492
exit: 0
```

The second thread was then resolved. A plain `watch` prints it as a
`thread` item, since an earlier poll saw the thread unresolved. Its
time is the poll's, since GitHub dates no resolution.

```
$ agent-session-tools watch 124
agent-session-tools: state written: <state-dir>/watch/124.json
OK: 1 item on 1 pull request since 2026-12-29T08:26:07Z
== #124 A Pull Request Staged For The Usage Page's Samples
2026-12-29T08:26:10Z  thread  README.md:7  resolved by prikhi
exit: 0
```

With nothing left to happen, a wait hits its bound: `WARN`, exit 4, no
item held, the state saved, and the next line resumes the same wait
with the call's bound.

```
$ agent-session-tools watch 124 --wait --bound 30
agent-session-tools: state written: <state-dir>/watch/124.json
WARN: bound of 30 s elapsed, 0 items held, nothing woke
next: agent-session-tools watch 124 --wait --bound 30
exit: 4
```

`--since` widens this call's window back to 08:00:00, before every item
above. None prints again: each was reported once already.

```
$ agent-session-tools watch 124 --since 2026-12-29T08:00:00Z
agent-session-tools: state written: <state-dir>/watch/124.json
OK: nothing new since 2026-12-29T08:00:00Z
exit: 0
```

After the third commit both threads read `outdated`: the line they sit
on moved under a later push.

```
$ agent-session-tools threads 124
2 threads, 0 unresolved; 2 reviews; 1 comment
README.md:7 resolved by prikhi outdated
  prikhi 2026-12-29T08:20:04Z
    Is the asterisk meant to be here? The lint wants a dash on every bullet.
  prikhi 2026-12-29T08:20:06Z
    Yes: it is the one character that makes the check fail for the page's red sample. The next commit restores the dash.
README.md:7 resolved by prikhi outdated
  prikhi 2026-12-29T08:20:04Z
    The bullet still says what doctor answers; nothing else on this line changes.
reviews:
  prikhi 2026-12-29T08:20:04Z COMMENTED on 3043458
    A review written for the usage page: two threads on the changed line, one of them answered and resolved, and one comment on the conversation.
  prikhi 2026-12-29T08:20:06Z COMMENTED on 3043458
comments:
  prikhi 2026-12-29T08:20:25Z
    The check on the second commit is red on purpose; the third commit makes it green. Nothing here is for master.
exit: 0
```

## What a first poll prints

A pull request's first poll is one that finds no state for it
(`watch/<pr>.json`, Where the files are). Its window opens 24 hours
back, at the whole second before. It prints:

- every conversation comment, review and line comment created in the
  window;
- the required checks' summary as it stands, a `checks` item, each red
  check in it newly red, so a wait on checks that have settled ends on
  that poll;
- the mergeable value as it stands, `MERGEABLE` or `CONFLICTING`
  (GitHub's `UNKNOWN`, a value it is still computing, prints nothing);
- a `behind` item when GitHub's merge state reads `BEHIND`;
- a close or a merge that the window's timeline holds.

The head and the threads print nothing on a first poll: each prints
only when it changed since a poll before. Every later poll's window
opens at the whole second before the start of the last poll that read
the pull request, so that second is read twice, and the state keeps an
item from printing twice. An item's time is GitHub's where GitHub dates
the event (a comment, a review, a commit, a close), else the poll's (a
thread's resolution, the checks, the mergeable value, the merge state).

## The item kinds and what each means

One line per item, in time order: the time, the kind as one word, then
the item's facts. A body prints as an indented block under its line,
cut to 400 characters in the text form, `...` after the cut; `--json`
keeps it whole.

| kind | what changed | the facts on its line | wakes a `decisions` wait |
| --- | --- | --- | --- |
| `comment` | a conversation comment was created in the window | the login and the url; the body below | no |
| `edited` | a conversation comment by a login of the profile's `[watch] bots` was edited since it was reported, or was created before the window and edited inside it (a review bot edits one comment per push); a person's edit is never an item | the login and the url; the body below | no |
| `review` | a review was submitted in the window | the login, the state (`APPROVED`, `CHANGES_REQUESTED`, `COMMENTED`) and the url; the body below | when it approves or requests changes |
| `line` | a line comment was created in the window: a new thread's root, or a reply | the login, the file and line, and the url; the body below | no |
| `thread` | a thread seen before was marked resolved, or unresolved again | the file and line, then `resolved by` and the login, or `unresolved` | no |
| `head` | the head moved since it was last seen | the two heads, seven characters each, then how: a count of commits, `push` where GitHub's timeline gives no count, or `force push by` and the login | no |
| `checks` | the required checks' names, or GitHub's facts for them, changed since they were last seen on this head; a new head's checks are a first sighting | each bucket with its count (`pass 1`), then `red:` and `new red:` with the names | when every required check passes or skips, or one is newly red |
| `mergeable` | GitHub's mergeable value became known, or changed | `MERGEABLE` or `CONFLICTING`; after `CONFLICTING`, a `next:` line naming `pr update N` | on `CONFLICTING` |
| `behind` | GitHub's merge state reads `BEHIND`: the head is out of date with the base; once per head | the base's name, then a `next:` line naming `pr update N` | yes |
| `closed` | the pull request was closed | the login, or `ghost` where GitHub's timeline does not show who | yes |
| `merged` | the pull request was merged | the login, or `ghost`, then a `next:` line naming `pr finish N` | yes |
| `reopened` | the pull request was reopened | the login, or `ghost` | no |

## The wake rules

- `watch --wait` polls every `[watch] poll-seconds` of the profile and
  ends on the first poll that finds an item that wakes it under the
  rule `--wake` names: `decisions`, the default, wakes on a review
  approving or requesting changes, the required checks all passing or
  skipping, a check newly red, a conflict, the pull request behind its
  base, a close or a merge; `all` wakes on any item
  (`docs/agents/cli.md`, Waiting).
- A poll that finds no watched pull request open ends the wait too,
  exit 0, the verdict saying so (`docs/agents/cli.md`, Waiting).
- News that does not wake the wait is held: kept unprinted, and printed
  with the report that ends the wait, on the wake, on the bound, or
  when no watched pull request is open (the Words list of `AGENTS.md`,
  Held). Every wait above held the items that did not wake it, such as
  the `head` and `pending` items of the second.
- Each item prints once. The state keeps a mark for each item reported
  and a baseline of what the last poll saw, and a change against the
  baseline is the news (the Words list of `AGENTS.md`, A mark and A
  baseline). So a state already reported never wakes a later
  `watch --wait`: a red check one wait reported does not wake the next
  wait on the same head, which waits for the next change.
- Only the required checks are watched: an optional check is never
  saved and never an item, so a red optional check never wakes a wait.
  `checks status N --all` prints the optional checks.
- A pull request with no required check never wakes on checks: it gets
  no `checks` item, so a wait on it ends only on another item or on the
  bound. `checks status N` says what its checks read.
- A push makes the new head's checks a first sighting, each red check
  on it newly red, so a red after a push wakes the wait again.
- A `checks` item prints each time GitHub's facts for a required check
  change, since the baseline keeps those facts, never the bucket
  (`docs/agents/cli.md`, State), so a check that stays `pending` can
  print twice, as above; neither wakes a `decisions` wait.
- A wait that wakes exits 0, even when a red check woke it, since
  `watch` reports news and `checks status` judges the checks
  (`docs/agents/cli.md`, Waiting): read `checks status N` for the
  checks as they stand.
- A wait that wakes prints no resume line; its only next lines are
  `pr update N`, one after each `behind` or `CONFLICTING` item, and `pr
  finish N`, one after each `merged` item, which closes the merged pull
  request out in this checkout (its ticks, its worktree, its branch and
  its base). To wait
  again, run the same command again.
- On the bound the wait exits 4: the held news prints under the `WARN`
  verdict, the state is saved, and the next line resumes the same wait
  with the call's `--bound` (`docs/agents/cli.md`, Waiting).
- A read that fails for the network, a server error (5xx), a search
  GitHub cut short or a listing that changed while it was read does not
  end the wait: it is read again at the next poll. When the read still
  fails at the bound, the wait ends with that failure, exit 6, printing
  and saving nothing, and a later call reads again from the state saved
  before. Any other failure, a rate limit the request layer did not
  wait out among them, ends the wait at once (`docs/agents/cli.md`,
  Waiting).

## How to call a wait under the harness's tool timeout

The harness stops a foreground command at 600 s. The rule is the gate
page's first rule (`docs/use/gate-and-ps.md`, The three rules under a
tool timeout), with `watch`'s own next line:

1. In the foreground, set the tool call's timeout to 600000 ms, and
   wait with `--bound 540` or with no `--bound`, which waits the
   profile's `[watch] bound-seconds` (540 in the example profile; a
   `[watch] bound-seconds` of 600 or more is refused, exit 2). Exit 4 means the bound
   elapsed: call the `next:` line, whole, the same way; it carries the
   call's `--bound`. A bound under 600 must leave room for the last
   poll's reads: 540 leaves 60 s, room for reads that answer. A read
   that gets no reply takes about 90 s to fail, and a rate limit the
   request layer waits out takes up to two minutes a wait, so a last
   poll can still carry the call past 600 s; the harness then stops it
   with nothing saved, and the next call reads again from the state
   saved before (`docs/agents/cli.md`, Waiting).
2. For a longer wait, make one background call: `--bound` from 600 up
   to 7200 (two hours; more is refused, exit 2), run as a Bash call with
   `run_in_background`, or as a command of the harness's REPL tool (a
   second tool of the harness that runs commands, beside the Bash tool) given
   a timeout of a few seconds, past which the harness moves it to the
   background. The harness tells the session when it ends, and the
   report's verdict is the first line of its output. Its `next:` line
   carries the same `--bound`, so run it in the background again.
3. The last pause between polls before the bound is the rest of the bound, timed from
   the end of the poll's reads, so the report comes when the bound has
   elapsed.

## How `--since` widens and never narrows

A pull request's window opens at the saved start, the whole second
before the start of the last poll that read it, or, on a first poll, at
the whole second before 24 hours back. `--since TIME` moves that start
back to TIME when TIME is earlier; a later TIME leaves the window as it
is, on a first poll too. TIME is RFC 3339 with a zone:
`2026-12-29T08:00:00Z`, a fraction allowed, or an offset such as
`2026-12-29T13:00:00+05:00`; a bare date or a time with no zone is a
usage error, exit 2. The verdict's time is the earliest window start of
the pull requests watched.

A wider window prints nothing already reported, since the state marks
each item when it is reported: the call above, back to 08:00:00,
printed nothing, though the reviews, the line comments and the
conversation comment all fall after 08:00. So `--since` reaches what
was never reported, such as an item older than a first poll's 24
hours. The next plain call opens at the whole second before this
call's last poll, whatever TIME was, and the bound's next line never
carries `--since`.

GitHub dates an item at whole seconds. A `--since` at an item's own
second keeps a conversation comment of that second and leaves out a
timeline item of it (a commit, a close), so name a second earlier to
reach one.

## The classes and the evidence lines

`checks classify N` reads, for each red required job, or for `JOB`
alone (red, whether required or not): the job, its log, the run's other
jobs, and the newest completed runs of the workflow on the base branch,
as many as the profile's `[checks] recent-runs`. Its first line counts
the jobs classified. Each job's block, as in the session above:

- the heading: the job's name, its class, its runner (`-` while no
  machine took the job) and the run's attempt;
- `failing step:` the first step that failed, with the exit code the
  log names (`none` when no step failed);
- `base:` the base's bucket for the job in each run read, newest first
  (`none` when there is none); a skipping base run decides nothing;
- `siblings passed:` whether another job of the same matrix (the same
  name before ` (`, the same count of values inside) passed the failing
  step;
- `log tail:` the log's last 30 lines up to its last `##[error]` line,
  since the cleanup after a failure can run on for hundreds of lines;
  `log: none` for a job no machine took.

A red check with no job behind it (an app's check, or a status context)
prints as `no job behind:` and its name: there is nothing to rerun, and
its details page is the place to look.

The classes, tried in this order, the first that fits winning:

| class | what it means | a rerun |
| --- | --- | --- |
| `Stopped` | the job was stopped, not finished: cancelled, timed out, failed at startup, or stale, GitHub's conclusion for a check run a later one superseded | allowed |
| `RunnerFailed` | no step reached a conclusion: the runner itself failed | allowed |
| `Setup` | the failing step's name matches a pattern of the profile's `[checks] setup-steps`: setup, not the change's own work | allowed |
| `BaseRed` | the base is red on the same job, in its newest run that concluded: wait for the base | refused |
| `Flaky` | the base is green and another job of the same matrix passed the same step | allowed |
| `Ours` | none of the above, with the base green: the change's own build or tests failed | refused |
| `Undecided` | the evidence ran out before a clause could decide; the class names what was missing: `Undecided: no failing step`, `Undecided: no base-branch run of the job` or `Undecided: no log` | refused |

An `Undecided` falls where its evidence runs out: with no failing step,
before `Setup`; with no base-branch run of the job, before `BaseRed`;
with no log, before `Ours`.

The `[checks]` table holds two keys, as `profiles/example.toml` shows:
`recent-runs`, which the profile must set (1 to 100), the number of the
base's newest completed runs read per job; and `setup-steps`, optional,
a list of regular expressions (regex-tdfa syntax), each matched anywhere
in the failing step's name; without it no red reads as `Setup`. A
profile with no `[checks]` table stops `checks classify` with exit 2, a
profile error, which every command can exit with: its stop line names
the profile's file and the two keys, and nothing is classified.

The evidence is saved per run id and job name in `checks/<pr>.json`
(Where the files are), replaced by a later classify of the same job.
`checks rerun N JOB` reads it, and refuses with no classification
saved, a class that forbids a rerun, a run attempt that moved since, a
rerun already recorded, or the run still in progress.

## The next command after each verdict

`checks status` prints each check's bucket: `pass`, `fail`, `cancel`,
`pending` or `skipping`; a `cancel` on a required check is red, and a
skipping required check passes.

| after | the tool's next line | then |
| --- | --- | --- |
| `checks status`: `OK`, exit 0 | none | merge, or go on |
| `checks status`: `FAIL` on a red required check, exit 1 | `checks classify N` | run it |
| `checks status`: `FAIL` on a head in conflict with its base, exit 1 | `git merge` of the base (`git merge 'origin/master'` for a base named master) | the merge takes the base as this clone last fetched it, so fetch the base first, or run `pr update N`, whose first call fetches and shows what the base gained and whose next call merges and pushes (the next line `watch` prints for the same conflict) |
| `checks status`: `WARN`, a required check pending or none registered yet, exit 4 | `watch N --wait` | run it, as How to call a wait says |
| `checks status --all`: a red optional check with a job behind it | under its line, `checks classify N` with the job's name | run it for that check |
| `checks classify`: `Stopped`, `RunnerFailed`, `Setup` or `Flaky` | none | `checks rerun N JOB` once, JOB in single quotes as `checks status` lists it |
| `checks classify`: `Ours` | none | the fix and its push, then `watch N --wait` |
| `checks classify`: `BaseRed` | none | no rerun: wait for the base's own fix |
| `checks classify`: `Undecided` | none | read the evidence and the check's details page; no rerun |
| `threads` | none | the reply or the fix, answering each thread's last reply |
| `watch`: woken, exit 0 | none, except `pr update N` after a `behind` or a `CONFLICTING` item and `pr finish N` after a `merged` item | by the item: `threads N` before a reply to a `review` or a `line` item; `checks status N` after a `checks` item; `pr update N` and `pr finish N` as printed; the same `watch` command to wait again |
| `watch`: the bound, exit 4 | the same wait, with the call's `--bound` | run it the same way |
| `watch`: nothing open, exit 0 | none | nothing is left to wait for |

## Where the files are

- `watch/<pr>.json` under `<state-dir>`: what `watch` keeps per pull
  request: the next window's start, a mark for each item reported, and
  the baselines (the pull request's state, the threads' resolutions,
  the head, the required checks' facts, the known mergeable value);
  written at the end of every run that did not end on a failed read.
  Read it; do not edit it.
- `checks/<pr>.json` under `<state-dir>`: the classifications
  `checks classify` saved, one per run id and job name, and the reruns
  `checks rerun` recorded.
- `threads` and `checks status` keep no file.
- `<state-dir>` is `$XDG_STATE_HOME/agent-session-tools/`, then the
  profile's name, then the checkout root's path with every `/` as `-`
  (`~/.local/state` when the variable is unset or not an absolute
  path). `doctor` prints it on its `state dir writable` line.
- The profile's `[watch]` table holds `poll-seconds` (how often a wait
  polls), `bound-seconds` (the bound of a wait with no `--bound`, under
  600) and `bots` (the logins whose edited comments are items); its
  `[checks]` table is the classes section's. Where the profile lives,
  and how one is picked: `docs/use/gate-and-ps.md`, Where the files
  are.
- The three commands read GitHub with the token gh holds, so `doctor`'s gh lines
  (`gh present`, `gh logged in`, `token readable`) matter to them, and
  `watch` and `checks classify` write under `<state-dir>`.
