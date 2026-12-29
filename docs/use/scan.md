# Using scan

`scan` answers whether the tracked files, or the commits this branch adds
since its merge base with the base, hold a private term, and, under a
profile with scratch patterns, whether the branch adds a scratch file.
With no merge base here, `scan` reads every commit `HEAD` reaches in this
clone, and its verdict line ends with a clause that says so:
`; no merge base with <ref> here, so the commits HEAD reaches in this
clone were scanned`, where `<ref>` is the base ref
(`origin/<default-base>`, `origin/master` for a base named master, or
`origin/HEAD` when the profile names no `default-base`). Its `scratch`,
`commit` and `added` lines (the lines naming a scratch file, a hit in a
commit message, and a hit in a line a commit added) may then be the
base's own history. This page is the one home of every route out of
that case, for `scan` and for `pr open`, which refuses on the same
missing merge base under a profile with scratch patterns: the helps keep
the fetch and its first failure, and the cli page keeps the tool's
behaviour (the clause, the report's `mergeBase` field, the fetch line,
`pr open`'s pre-check), in `docs/agents/cli.md`, under Writes. No run is
shown here: the section below is a procedure, and no session was staged
for it.

## When scan finds no merge base

When the profile sets `default-base` (the base is then a branch), the
report's last line is the next command, the fetch `pr open` prints.
Without it, set `default-base` in the profile's `[repository]` table
(`git ls-remote --symref origin HEAD` names the remote's default
branch), then scan again. Or fetch that default branch with the printed
fetch's form, the branch in place of `<base>`, then run `git remote
set-head origin --auto`, which creates `origin/HEAD` once that branch is
fetched (before the fetch it fails with `Not a valid ref`). The way out,
in order:

1. Run the printed fetch, then `scan` again.
2. When the fetch fails with `couldn't find remote ref`, read `git
   ls-remote --heads origin`. When it lists no branch at all, the
   remote is empty (a repository's first push), and the lines are the
   branch's own. When it lists branches but not the base, the base's
   name is wrong: fix `default-base`, then `scan` again.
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
