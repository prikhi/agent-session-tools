{- | The @pr update@ help: what the command does, in the order a run does
it ('updateHelp'), which the spec in "AgentSessionTools.Cli.Pull"
prints before its exits, its request count and its state file.
-}
module AgentSessionTools.Cli.Internal.PullUpdate
    ( updateHelp
    ) where

import AgentSessionTools.Pull.Update.Types (gainedShown)


-- | What @pr update@ does: when to run it, the two calls, the refusals
-- and the skip, the fetch, each worktree's step, the show and its cut,
-- the merges, the check of the commits a push sends, the push, the
-- outcomes, the next line, the dry run and the request count.
updateHelp :: String
updateHelp =
    "Run it when watch prints a behind or a CONFLICTING item, on pull requests N... (none given: the "
        <> "signed-in user's open pull requests of this repository), to bring each one's base into its "
        <> "branch by a local merge in its own worktree, run twice: the first call shows what the base "
        <> "gained (prints it, with the commits to push) and merges and pushes nothing; the second merges "
        <> "and pushes. A pull request that is not open is refused, whatever its merge state. A pull request "
        <> "whose merge state is neither BEHIND nor DIRTY (in conflict with the base) is skipped with "
        <> "GitHub's state named (UNKNOWN: GitHub cannot determine it yet; call again later). Over the pull "
        <> "requests left, every pre-check runs before any write: the head in this repository, a worktree "
        <> "here with the head branch checked out (one whose directory is gone counts as none), and that "
        <> "worktree with no tracked change and no merge or cherry-pick in progress. Every refusal, the "
        <> "not-open one among them, prints at once, and any refusal stops the whole run: no pull request "
        <> "is fetched, merged, pushed or saved. Then one git fetch --no-tags of every base and head branch "
        <> "left, each into origin/<branch> by an explicit refspec, so a single-branch clone's "
        <> "origin/<branch> moves as well, with git's own terminal prompt off (ssh or an askpass program may "
        <> "still prompt). In each worktree: with no merge base with origin/<base>, its line names the fetch "
        <> "that deepens a shallow clone; with HEAD at origin/<head> and holding origin/<base>, it is up to "
        <> "date here. Else, unless the state file holds the two tips the fetch read (origin/<base> and "
        <> "origin/<head>) and the worktree's HEAD, it shows what the base gained since the merge base and "
        <> "saves it with the tips and HEAD, merging and pushing nothing: the commits on HEAD that "
        <> "origin/<head> lacks (which the push sends), origin/<head>'s commits HEAD lacks, the base's "
        <> "commits HEAD lacks (first parent, newest first), every file the base changed, each marked when "
        <> "the branch changed it too (HEAD since its merge base, or origin/<head> since its own merge base "
        <> "with origin/<base>) and when the profile's [repository] rule-paths names it, and the definitions "
        <> "the base added or changed in the files the profile's [repository] definitions name (a "
        <> "definition the base removed is not listed; a removal alone marks the nearest definition above "
        <> "it; without either key the report says that check did not run). A show's head part is its rule "
        <> "files, the files both sides changed and the commits to push or merge first. The shows are cut at "
        <> show gainedShown
        <> " characters on a line boundary over every pull request: the head parts take the bound first, in "
        <> "number order, the first whole whatever its size, and the rest of each block takes what is left; "
        <> "the lines left out are in the state file (under --dry-run, which saves none, in the report of pr "
        <> "update N --dry-run --json), and a later pull request whose head part does not fit is not saved "
        <> "and is shown again on the next call. Read it, then run the next command, pr update N...: with the "
        <> "same tips and HEAD it merges origin/<head> first when HEAD lacks it, then origin/<base> (git merge "
        <> "--ff --commit --no-squash --no-edit, the hooks run); when the merges only fast-forwarded HEAD to "
        <> "origin/<head> it is up to date, nothing pushed; else it reads the message of every commit the "
        <> "push would send (those on neither origin/<head> nor origin/<base>, the merge commits among them) "
        <> "for every profile's private terms and the attribution terms: a hit holds that pull request's "
        <> "push, the commit stays in HEAD and every later call checks it again (the message may be git's "
        <> "own merge message, whose branch names can hold a term; the line names git -C <worktree> commit "
        <> "--amend when the commit is HEAD); and it pushes the branch (git push --no-follow-tags, never "
        <> "forced, the pre-push hook run, git's --porcelain line for the ref read back). A base or a HEAD "
        <> "that moved since is shown again, never merged or pushed unread. A merge that stops on a conflict "
        <> "names the unmerged paths and leaves the merge in progress, never pushed: resolve each path, git "
        <> "-C <worktree> add -- <path> and git -C <worktree> commit --no-edit end the merge, and pr update N "
        <> "then shows what is still to merge and the commits to push, and the call after that pushes; or git "
        <> "-C <worktree> merge --abort; the line prints each command whole. A missing merge base, a "
        <> "conflict, a declined merge, a held commit or a refused push ends that pull request alone; the run "
        <> "goes on to the next. One line per pull request: updated, up to date, skipped with the state, "
        <> "shown, a conflict with its paths, a merge declined or a push refused with git's output, a term in "
        <> "a commit, or no merge base. With several pull requests the one next line is pr update over the "
        <> "shown ones, else the fetch for the first with no merge base, else watch N... --wait over the "
        <> "pushed ones. Nothing posts through GitHub's API; the push is git's. --dry-run runs every read, "
        <> "the fetch (it writes the remote-tracking refs alone) and every pre-check, then merges nothing, "
        <> "pushes nothing and saves no state file: the report prints each show and names each merge and "
        <> "push it would make, and its next line is the real run, pr update N... without the flag, over "
        <> "the pull requests it showed or would update. The request count per run below is one pull "
        <> "request named, merged and pushed: its read, the fetch and the push; a skipped one costs its read "
        <> "alone, a shown one its read and the fetch; each further one adds its read and, when pushed, its "
        <> "push; under --dry-run the push makes no request; none named adds 1 per 100 open pull requests."
