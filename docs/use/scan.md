# Using scan

`scan` answers whether the tracked files, or the commits this branch adds
since its merge base with the base, hold a private term, and, under a
profile with scratch patterns, whether the branch adds a scratch file.
With no merge base here, `scan` reads every commit `HEAD` reaches in this
clone, and its verdict line ends with a clause that says so:
`; no merge base with <ref> here, so the commits HEAD reaches in this
clone were scanned`, where `<ref>` is the base ref: the base branch's
remote ref (`origin/<default-base>`, `origin/master` for a base named
master), or `origin/HEAD` when the profile names no `default-base`. Its
`scratch`,
`commit` and `added` lines (the lines naming a scratch file, a hit in a
commit message, and a hit in a line a commit added) may then be the
base's own history. This page is the one home of every route out of
that case, for `scan` and for `pr open`, which refuses on the same
missing merge base under a profile with scratch patterns: the helps keep
the steps that act (which ones: `docs/agents/cli.md`, under Writes), and
the cli page keeps the tool's
behaviour (the clause, the report's `mergeBase` field, the fetch line,
`pr open`'s pre-check), in `docs/agents/cli.md`, under Writes. No run is
shown here: the section below is a procedure, and no session was staged
for it.

## When scan finds no merge base

When the profile sets `default-base` (the base is then a branch), the
report's last line is the next command, the fetch `pr open` prints too,
with the checkout root in `<root>`:

```
git -C '<root>' fetch --deepen=2147483647 origin '+refs/heads/<base>:refs/remotes/origin/<base>'
```

Without `default-base` the ref is `origin/HEAD` and no fetch prints.
Either set `default-base` in the profile's `[repository]` table (`git
ls-remote --symref origin HEAD` names the remote's default branch) and
run `scan` again, which then prints the fetch; or run that fetch
yourself, the remote's default branch in both places of `<base>`, then
`git remote set-head origin --auto`, which creates `origin/HEAD` only
once that branch is fetched (before the fetch it fails with `Not a
valid ref`: the spike the entry "With no merge base `scan` says so on
its verdict line and names the fetch of a branch base" records), then
`scan` again. Once a fetch has run, by either route, the steps below
apply, `<base>` being the default branch on the second. The way out, in
order:

1. Run the printed fetch (on the second route, the fetch you ran), then
   `scan` again.
2. When the fetch fails with `couldn't find remote ref`, read `git
   ls-remote --heads origin`. When it lists no branch at all, the
   remote is empty (a repository's first push), and the lines are the
   branch's own. When it lists branches but not the base, the base's
   name is wrong: fix `default-base` (for `pr open`, `--base` or
   `default-base`), then `scan` again; for `pr open`, a base rightly
   named and not yet pushed is pushed first, then the open runs again.
3. When the fetch runs and the clause remains, read `git rev-parse
   --is-shallow-repository`. While it prints `true`, `origin` lacks the
   history the clone's boundary needs (a clone of a fork whose `origin`
   names the base): fetch it whole from the remote the clone's history
   came from (`git fetch --unshallow <that remote>`), then `scan` again,
   and never merge. Once it prints `false` and the clause remains, the
   branch shares no history with its base: `git merge
   --allow-unrelated-histories 'origin/<base>'` gives it a merge base
   (`git-merge(1)`, `--allow-unrelated-histories`), the merge never
   before the fetch, then `scan` again (for `pr open`: push, then open
   again).

The merge never comes before the fetch and the shallow check: in a
shallow clone it makes a merge commit over history the clone does not
hold and silences the clause.

Act on a `scratch`, `commit` or `added` line only when the verdict
names no missing merge base, or when step 2 found the remote with no
branch at all.
