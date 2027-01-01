# Decisions: dated entries, each a reason, never an order (read AGENTS.md first)

Each entry is the reason a thing is the way it is, with the alternative it
refused and the doubts kept beside it. An entry is never an order: any
session may change the practice in its pull request, with a new entry here
that engages the reason it changes. Newest last. An entry's date is the day
it was written.

## 2026-12-16: How the project governs itself

Written by the session that shaped the project; meant to be rewritten by
use.

There is no persistent session over this project: each session is
independent, short-lived and the same model as every other. A session never
meets another session, has no reputation to keep and no future stake, and
shares every prior of the sessions before it. Two things follow. Every
session is its own successor, so "leave the next session better off" is the
only self-interest a session has, and it needs no enforcement once said. And
many sessions are not many eyes: a flaw in reasoning is reproduced by every
session, so the only independence available is a different context reading
recorded reasons, plus the sensors that read reality instead of the record:
CI, the census, reverts, the owner's occasional read.

The practice, descriptive; `AGENTS.md` carries each line with its reason:

- Pickup: the next ticket by the project's rule in the tracker; the session
  moves it to In Progress and leaves a first comment naming the block it
  starts from, so a second session does not take it. A session that stops
  before Done leaves a handoff comment (what landed, the branch, what is
  next), adds the label `Handed off` and leaves the ticket In Progress; the
  pickup takes such a ticket first and removes the label (the entry "A
  handoff is a label on an In Progress ticket, not a move back to Ready").
- Work: from the ticket's block and the design document's section; the
  review table filled in the pull request body as the process receipt; a
  ruling about the repository written here, in the same pull request, dated,
  as a reason.
- Close: the close checklist's analysis; the census when the command exists;
  findings become tickets, never fixes inside another ticket.
- Change: any practice, limit, row or line of `AGENTS.md` or `docs/agents/`
  may be changed by any session in its pull request, with its reason here;
  no permission, no waiting. A revert is a change like any other and must
  engage the reason it reverts, so this file accumulates the argument
  instead of the state flipping. A disagreement between two entries becomes
  a ticket; the owner's read is the last resort.
- Incident: a red master or a secret in a commit gives the session in it the
  authority to revert, rotate or stop first and write the entry after;
  master takes no red, by its required checks, which no session talks past.
- Reading: an entry is a reason, never an order; a number is a signal for a
  reader, never a target; a session that reshapes code to pass a limit has
  made a miss of its own class.

What makes misses fall over time is not this list but one law: every
observed miss ships the loop that would have caught its class, seen firing
on the miss before the fix. A class, once observed, is then observed once.
Misses fall at the rate they are observed, so a new sensor is the only way
to speed it, and the milestone audit's per-class count is the receipt that
it holds.

Left out on purpose: a core no single session may change, and ratification
of a change by a second session. A core needs a defender, an amendment
clause and a check that fires when it is routed around: machinery that
exists only to defend itself. A practice whose absence hurts the next session is
restored by the next session, because it needs it. Kept on purpose, against
the pull of that argument: an explicit, visible process, because a project
with no stated structure is run by whichever early session's habits reached
the docs, unaccountably.

The owner's line, which no session changes: the repository's visibility,
and the owner's own rule store and skills (the push, the pull request and
the merge became the session's on green: the entry "The push, the pull
request and the merge are the session's on green"). An item routed to the
owner quotes the ruling that makes it the owner's; without one it is the
project's call. The receipt: an approval of the owner's was once invented
for a change outside this repository, and dissolved the same day.

Doubts: whether sessions do the costly parts (the receipts, the census, the
audit) when nothing watches; the first milestone audit answers it, and a no
is the first receipt against this entry and changes it. (Answered by the
first audit: the receipts and the census, yes, with the owner away; the
audit itself, no, missed at the milestone's close for want of a trigger on
the per-ticket path, not for want of a watcher. What it changes: a duty
needs its trigger on the path a session walks, or it is skipped with no
one deciding to skip it; the close checklist's milestone item is that
trigger. The entry "The first milestone audit, one ticket late".) Whether "no core"
holds once a session has a reason to route around a practice; the next
session's need is the only defender, by design. Whether a different
context reading recorded reasons, with the sensors, gives identical agents
enough independence; the entry "A review's readers run on a model other
than the builder's" is the first lever on it, and the signal is the one
that entry's Doubts name, the readability auditors' verdicts (agree,
widen, disagree) counted per round. (Added at the two queues' change, from
the design's own doubt: the entry "A session of either queue claims an
issue the same way, the close checklist reads without the tracker, and
the briefs have a page".)

## 2026-12-16: What the first build lifted from the client this code was extracted from, and what it wrote fresh

The spike that preceded the first build had a rule: a module of the client
this code was extracted from is lifted whole when it compiles with
the profile type in place of the client's config, else written fresh. The
condition held vacuously: the client keeps its config out of its modules by
its own rule, so every module compiled. So the lift-or-write call read each
module's model against the design's block for it, with the compile receipt
as the floor, not the gate. It departed from the rule's text twice and said
so: the client's model of a pull request's head in a fork costs one line
inside the GitHub layer rather than one function; and `watch` and `pr open`
meet the size limit by a rewrite in the client's shape rather than a split.
The lift keeps 24 whole modules (4,363 lines, about 835 trimmed) and 11
whole test files (1,636 lines). A later call of the same kind reads the
model first.

Refused: lifting by the compile receipt alone (it passed everything, so it
decided nothing); writing everything fresh (the client's request path and
its tests are the receipts the design leans on).

Doubts: the trimmed count is an estimate; the fork model's one line is a
cost in a layer a second consumer would feel first.

## 2026-12-16: The token comes from gh for github.com, with no account flag and no profile key

The token is read by running `gh auth token --hostname github.com` as an
argv, with no account flag and no profile key for the account. The client
this code was extracted from passes an account flag because its config
names several accounts on several hosts. Here the profile's
`repository.origin` is an `owner/name` with no host, so github.com is the
tool's host everywhere, and gh's active account for that host is the one
the agent is logged in as. A profile key for the account is added at the
second real instance (a machine with two github.com accounts), as the
abstraction law says.

Refused: a profile key now (a key no profile fills is a claim with no
consumer); the account flag (it needs a value no profile carries).

Doubts: on a machine where gh holds two github.com logins, the active one is
used without a word; `doctor`'s gh-login line is where that shows.

## 2026-12-16: The request-failure sum keeps the design's six constructors and adds three

The six constructors of the design's shared types block stand, and three
join them: `UnexpectedStatus Int` (a status the tool does not handle: a
redirect, a 405), `PagingBroken PagingProblem` (a typed sum: a count
mismatch, a link off the API root, an empty page with a next link, a
repeated link, an incomplete search, and a page count off the stated last
page), and `GraphQLErrors [Text]` (an HTTP 200 whose body carries `errors`,
after the classified ones are read out). A GraphQL error is classified by
its `type` field first: `NOT_FOUND` is not found, `FORBIDDEN` and
`INSUFFICIENT_SCOPES` are challenged, `RATE_LIMITED` is rate limited (what
each value rests on is the entry on the `type` field, below). Reason: those
three name facts none of the six carries; merged into text they would lose
their typed JSON form and put a false word in the stderr line ("server
error" for a 301).
Receipt: a GraphQL query for a pull request that does not exist answered
HTTP 200 with the pull request `null` and `errors[0].type` `NOT_FOUND`.

Refused: a constructor for a challenge by a proxy sitting before the host
(a fact of the client's hosts, not of GitHub's API); a constructor for a
call the client's other host does not support (this tool talks to one
host); a constructor for a rejected write (a 409 or 422 is the write's own
typed refusal, which arrives with the pull-request writes; a read that sees
one is an unexpected status).

Doubts: the `type` values are an open list on GitHub's side; one outside the
three classified is a `GraphQLErrors` text, the catch-all the type law
forbids for a vendor enum, kept here because GitHub does not document the
field as a closed set.

## 2026-12-16: A listing's count is checked against the API's stated total

A REST listing reads the `last` page number from the first reply's Link
header and compares it with the pages walked; a GraphQL listing compares the
nodes collected with `totalCount`. A mismatch ends in `PagingBroken`.
Reason: a listing that stops early looks complete, and the count is the only
signal the API gives. Receipt: the open-pull listing of a large repository
carries `rel="last"` with page 47, its links spelled
`/repositories/<id>/pulls?...` under the API root rather than the
`owner/name` form, so the link check accepts that spelling.

Refused: trusting the absence of a next link (a page dropped by a transient
error reads as the end).

Doubts: a listing that grows while it is walked can end a page past the
stated last; that reads as broken paging, and the command is run again.

## 2026-12-16: The core reads nothing about the logged-in user

The listing of the user's open pull requests is GitHub's search with
`author:@me`, one request. The client's read of the logged-in user has no
consumer here: the check that a pull request is ours belongs to the
pull-request ticket, which adds the one line then. The client's server
effect is not lifted; its other read is the version of a host this tool
does not talk to.

Refused: lifting the read ahead of its consumer.

Doubts: the pull-request ticket may find the search item's author login
enough and never add the read.

## 2026-12-16: The user's open pull requests come from one search, with no read per match

The listing takes the search path without a read per match: a search item
carries the number, title, state, draft flag, author and url, which is what
`watch` needs; a consumer that needs the whole record calls the one-pull
read. A reply with `incomplete_results` true ends in `PagingBroken` as an
incomplete search. Receipt: the search answered a total of 3 with
`incomplete_results` false and items carrying `number`, `state`, `draft`,
`title`, `body`, `user.login`, `updated_at`, `html_url` and
`pull_request.merged_at`.

Refused: the unfiltered open-pulls listing filtered by author: one request
per 100 open pull requests of the repository, which on a large repository is
47 requests for one answer (the receipt of the entry above).

Doubts: the search's freshness after a write is not checked here; a pull
request the search does not list yet is seen on the next poll.

## 2026-12-16: CI runs the flake's checks and the example scan

`.github/workflows/ci.yml` runs `nix flake check` and then
`scan --profile example`. Reason: the process law says master takes no red
by its required checks, which needs a run to exist; and the design names
CI's scan with the example profile, so the real private lists stay on the
machines that hold them. Making the checks required on master is a setting
on GitHub, on the owner's line.

Refused: no CI, the pre-push hook alone (it runs only on the machine that
pushes, and only when the dev shell installed it).

Doubts: how long a run takes on GitHub's runner is unmeasured.

## 2026-12-16: The module map lists shipped modules only

`docs/agents/architecture.md` lists shipped modules only, and
`ModuleRulesTest` checks both directions: every `src` module has a line, and
every line names a module. Reason: a line for a module that does not exist
is a claim with no receipt, and the map changes in the same commit as the
module. The design document keeps the full map for each ticket to lift
from, one line per module it adds.

Refused: seeding the full map now (the test would have to skip the lines
with no module, and a skipped line is a line nobody reads).

Doubts: until the commands land, the map has no overview to give; the design
document carries it. (Superseded by the entry "The module map goes; a
module's header is its map entry".)

## 2026-12-16: The toolchain follows the client this code was extracted from, with four default extensions

The toolchain follows the client this code was extracted from: its
nixpkgs pin (the lock file's node copied, so the cached toolchain is
reused), `GHC2024`, effectful for the effects, cmdargs for the command line,
toml-parser for the profile, req for HTTP, tasty with hedgehog and
tasty-hunit for the suite. The default extensions are the design's three
(`DuplicateRecordFields`, `OverloadedRecordDot`, `NoFieldSelectors`) plus
`OverloadedStrings`, for the lifted code's `Text` literals. Reason: the lift
stays possible, module by module, against the libraries it was written for.

Refused: a fresh pin (every lifted module would be re-verified against a
different library set); dropping `OverloadedStrings` (every lifted module
would gain a conversion on each literal).

Doubts: `OverloadedStrings` leaves a bare literal's type ambiguous in a few
places, which the compiler reports one at a time; the design's extension
set said three, and its text is patched to four.

## 2026-12-16: The package's author field is the owning account

`package.yaml`'s `author` is the account that owns the repository, already
public as its owner; not a person's name. Reason: nothing in the tree names
a person; the client this code was extracted from sets its account the same
way.

Refused: a person's name (the nothing-internal law); an empty field.

Doubts: cabal's `author` field is meant for a person; an account stands in,
which a reader of the package page may find odd.

## 2026-12-16: One cabal package, with the wiring modules in the library

One cabal package with a library, an executable and a test component. The
wiring modules, `Console.*`, compile in the library (`src/`); the executable
is `app/Main.hs`, which calls `run` and nothing else. The design's package
table said two packages, with the executable holding `Console.*`; it is
diverged from. Reasons: each component has its own source directories, so a
`Console.*` module in the executable's directory would be outside the library
and the suite could not import it; and a second package would need its own
dependency list and a `cabal.project` for a boundary the hlint fence
(`Console.**` within `Console.**` and `Main`) already draws. No test imports
`Console.*` today, and the fence would refuse one not named under
`Console`; the commit that adds the first test of `Setup` names its test
module under `Console` or widens the fence, and says which here. The
executable is named `agent-session-tools`, the name the design's usage lines
use; the `-cli` name had no referent.

Refused: two packages.

Doubts: the fence is the only wall between the layers now; an import of
`Console.*` from `AgentSessionTools.*` is caught by hlint in
`nix flake check`, not by the build.

## 2026-12-16: A constructor's haddock goes before the constructor

A constructor's haddock is `-- |` on the line before the constructor; a
field's haddock is `-- ^` on the line after the field. Reason: this is the
pinned fourmolu's form (fourmolu 0.19.0.1, the version the flake.lock's
nixpkgs pin gives: `fourmolu --version` in the dev shell); it rewrites a
`-- ^` after a constructor into a `-- |` before it, so any other form is
undone by `nix fmt`, and the formatter is the checker the bindings-and-docs
law names. The design's law, "`-- ^` on every constructor & field", reads
as every constructor and field documented.

Refused: the `-- ^` form after each constructor (a diff that never settles).

Doubts: a reader used to `-- ^` after a constructor reads the `-- |` as
belonging to the line below; the form is the same across the tree, so it is
learned once.

## 2026-12-16: The pre-push hook's two paths, and when CI runs

The pre-push hook runs `scan` through cabal only inside the dev shell
(`IN_NIX_SHELL` set and cabal on the path); outside it, through
`nix run .#agent-session-tools`. Reason: a cabal found outside the shell
built the package with another compiler into the build directory, seen during
the scaffold. CI runs on a push to master and on a pull request, one run per
event.

Refused: cabal wherever found (the wrong compiler); CI on every push of
every branch (two runs per pull request, one for the push and one for the
pull request).

Doubts: the first `nix run` outside the shell builds the package, so a push
from outside the shell waits on that build.

## 2026-12-16: Line length is checked in two halves

fourmolu's `column-limit` stays at 120, and a line-length rule in
`ModuleRulesTest` fails a line past 120. Reason: the 80, 100, 120 law needs
a check on its forced limit, and the formatter alone lets a string literal
through, since it does not wrap one.

Refused: a lower formatter limit (it would reflow code the law calls fine
at 100); no check (a limit nobody checks is a wish).

Doubts: a rule in a test counts characters in the file, and a long literal
that must stay whole (a fixture's line) needs a way to say so; the first
such literal decides the form.

## 2026-12-16: The example profile lists no private term

`profiles/example.toml` has `terms = []` under `[private]`. Reason: CI runs
`scan --profile example` over the tool's own tree, and a term written in the
example file would be found in the example file by that scan.

Refused: an example term, however neutral.

Doubts: an empty list shows no term's shape; the comment above it says what
a term is and that it matches any case.

## 2026-12-16: The API modules are `AgentSessionTools.GitHub.*`, not `Forge.*`

The module tree for the host's API is `AgentSessionTools.GitHub.*`, and
prose says "GitHub" for the host and "the API" for its REST or GraphQL
surface. Reason: "forge" was the word of the client this code was extracted
from, for its abstraction over two hosts; the first build dropped the other
host, and the theorem reads "generic over any GitHub repository", so the
word named one host and survived only by being taught (the first draft of
`AGENTS.md` carried it in its Words list, while "GitHub" needs no teaching).
The plain-words law renames a coined noun that needs a teaching, and an
inherited name gets that check as a new one does: an observed instance is
evidence, not a ruling.

Refused: keeping the client's name for the sake of a future shared package
(the TODO in the shared types module, which moves the layer to its own
package at the second consumer, is served by a package named for GitHub as
well; a name that waits for a consumer that does not exist is a claim with
no receipt).

Doubts: a second host would make the name wrong, and renaming back would
touch every module of the layer; the first real second host is the trigger,
and the TODO already names it.

## 2026-12-16: The GraphQL error `type` field, and what each classified value rests on

A GraphQL reply with HTTP 200 and an `errors` list is classified by each
error's `type` field: `NOT_FOUND` is not found at the GraphQL path (the
Activity interpreter re-tags it to the pull request's path), `FORBIDDEN` and
`INSUFFICIENT_SCOPES` are challenged, `RATE_LIMITED` is rate limited, and
any other value is a `GraphQLErrors` text. GitHub has no documentation page
for the field (github/docs issue #11071 asks for one), so each value rests
on what it can: `RATE_LIMITED` is named by the GraphQL rate-limits page;
`NOT_FOUND` was read from a live reply for a pull request that does not
exist, and `FORBIDDEN` from a live reply during the first build;
`INSUFFICIENT_SCOPES` has no receipt, and is read as the token's problem
(challenged) from its name alone. The probe that would receipt it: a token
lacking a scope the query needs, read once and recorded here.

Refused: dropping `INSUFFICIENT_SCOPES` until probed (a token short of a
scope would then surface as a `GraphQLErrors` text with no next command,
where challenged says "run doctor"); treating the field as a closed enum
(GitHub does not document it as one, so a new value must not fail the
decoding).

Doubts: the unreceipted value may carry a message a reader needs more than
the classification; the first live hit decides, and this entry changes with
it.

## 2026-12-16: Failures are returned in `Either`, never thrown

An effect's operation answers `Either <Failure> a`, a command answers
`Either <Command>Error Report`, and the wiring renders the failure once: the
stop line on stderr and the exit. The design's errors law said the fault sum
is "thrown and typed". Reason: the GitHub layer, lifted, and every local
effect already return `Either`; a thrown fault would add effectful's `Error`
effect as a second mechanism on every signature and in every fake, for one
catch site that already exists, the wiring. One mechanism, one catch site.
The errors law in `AGENTS.md` is amended.

Refused: effectful's `Error` effect on every signature and every fake (two
mechanisms for one thing); throwing in the wiring alone (a throw with one
catcher is an `Either` with extra steps).

Doubts: a deep chain threads `Either` by hand or through `ExceptT` (`Scan`
uses the latter); the day a command's chain grows past what `ExceptT` keeps
readable, this entry is the one to engage.

## 2026-12-16: The errors law restated to the tree's taxonomy

The tree holds five `*Failure` sums (`GitFailure`, `FileFailure`,
`ProcessFailure` and `ApiFailure` for the effects; `StateFailure` for the
state codec over `Files`, which is no effect), four `*Problem` sums below
them (`TransportProblem`, `PagingProblem`, `FileProblem`, `StateProblem`),
four `*Error` sums (`ProfileError`, `TokenError`, `CommandLineError`,
`ScanError`) and no `*Refusal`; the design's errors law named only
`<Op>Refusal` and a `<Command>Error` "per command group". The law now says
what the tree does: a failure sum per effect, named `<Effect>Failure`, its
constructors naming the operation and why; a problem below the effect as its
own `<Thing>Problem`, wrapped; an error sum per command, `<Command>Error`,
wrapping the failures of the reads it makes, and one each for the reads the
wiring makes before a command (the profile, the token, the command line); a
refusal sum per pre-check of a writing command, `<Op>Refusal`, which arrives
with the first writer. "Per command group" is read as "per command":
`ScanError` is scan's, not the doctor group's. Reason: a law that names
shapes the tree does not have teaches a reader the wrong names; the
restatement names what exists and where the missing kind will go.

Refused: renaming the tree to the law's two words (five effects would share
one `Error` suffix with four commands, and the reader would lose which layer
a sum belongs to); leaving the law as written (the readability audit found
no `*Refusal` and asked what the law meant).

Doubts: `DoctorFailure` is named like an effect's failure sum but is a
doctor line's broken result, carried in the report; it reads fine beside
`DoctorLine` and is left. The design document's law is patched at the
ticket's close.

## 2026-12-16: One failure sum per effect, not per operation

`GitFailure` covers git's nine reads with a `GitRead` tag naming the read;
`FileFailure` covers the file operations the same way; `ApiFailure` covers
every GitHub call. The design's `ApiFailure` chose this shape. Reason: the
reads of one effect fail in the same ways (the program did not start, it
exited nonzero, its output was not the shape), and a sum per read would
repeat those constructors nine times with the read's name baked in; the tag
carries the name once. The departure from the per-operation wording of the
errors law is this entry.

Refused: a sum per read (nine copies of three constructors); one failure sum
for the whole tool (the layer a failure came from would be lost, and the
exit it maps to with it).

Doubts: a read with a failure of its own would stretch the shared sum (a
merge base that does not exist is a `Maybe`, not a failure, today); the
first such read adds a constructor or splits the sum, and says which here.

## 2026-12-16: The shared types are four modules, and `NotFound` carries the request's path

The design's one shared-types module is four by topic: `GitHub.Types` (the
values, the vendor enums, the repository, the path a request names),
`GitHub.Checks` (the check types), `GitHub.Failure` (why a request failed)
and `GitHub.Pull` (the pull request's records), with
`GitHub.Internal.Http.Types` holding the values only the request layer
takes. Reason: the one module measured 696 lines against the 500 limit, and
the cadence rule splits by topic, never by count. `NotFound` carries an
`ApiPath` (the surface, REST or GraphQL, and its segments), not the design's
repository `Path`: the thing not found is the request's path, and a GraphQL
`NOT_FOUND` is re-tagged by the Activity interpreter to the pull request's
path, so the stop line names what the agent asked for.

Refused: one module past the limit with the limit raised (a number read as
a target); `NotFound` with the repository path (a file path is not what a
404 names).

Doubts: four modules share one lineage ("the document's Shared types
block"), and a reader of one may miss the other three; each map line names
its siblings.

## 2026-12-16: `GitHub.Client` is the public module through which the wiring and the fixture build the client

The request layer is `GitHub.Internal.Http`, fenced to the GitHub tree; the
wiring (`Console.AgentSessionTools.Setup`) and the suite's fixture server
sit outside it and must build the client. `GitHub.Client` re-exports what
they need: the client, its settings, the base URL, the User-Agent and the
constructor. Reason: the fence leaves no other way in, and a second way in
would be a second place to keep in step.

Refused: widening the fence to admit `Console.*` (the fence is the wall
between the layers); moving the constructor out of the request layer (it is
the request layer's own value).

Doubts: the module re-exports Internal names rather than owning a shape of
its own; it keeps that until it needs its own shape, as the law pass ruled.

## 2026-12-16: `[repository]` is the only required table, and the default base falls back to `origin/HEAD`

A profile needs `[repository]` with `origin`; every other table is read when
present, and `default-base` is optional, the merge base taken against
`origin/HEAD` without it. Reason: doctor's next command for a missing
profile writes a two-line profile that must parse, and a command reads only
the tables it uses, so a required table nobody reads is a claim with no
consumer; `origin/HEAD` is what git itself names as the remote's default
branch, and the tool's own checkout has no profile line for it.

Refused: every table required (a watch table for a scan); a required
`default-base` (the tool's own checkout, and any checkout whose default is
what the remote says).

Doubts: `origin/HEAD` is unset in a clone made without it (a CI runner's
checkout; `git remote set-head origin --auto` sets it, and CI's workflow
does); a checkout with neither a base nor `origin/HEAD` scans every commit,
as the next entry says.

## 2026-12-16: The merge base is a `Maybe`: with none, every commit is scanned

`Git.mergeBase` answers `Nothing` when the base ref does not exist in the
checkout (never fetched) or shares no history, and `scan` then reads every
commit `HEAD` reaches. Reason: the tool's own first push had no
`origin/HEAD` and no base, and the alternative, a failure with exit 6, would
have made the pre-push hook refuse the first push of every new repository.

Refused: a failure on no base (the first push could never pass its own
hook); an empty scan on no base (a term in the first commits would leave
unseen).

Doubts: on a large repository with a stale remote, "every commit" is the
whole history, slow; the report says how many commits it read, and nothing
yet suggests a fetch.

## 2026-12-16: `scan` reads the tracked files as they are on disk

`scan` lists the tracked files with `git ls-files -z --stage` and reads each
from the working tree, so an unstaged edit of a tracked file is scanned and
an untracked file is not; a tracked file gone from the disk is skipped; a
binary file (git's own test, a NUL byte in the first 8000 bytes), a
symbolic link and a submodule are skipped and counted in the report.
Reason: the pre-push hook guards what the push would carry, and a session
also runs `scan` by hand before committing, when the edit on disk is what
it wants checked; the tracked set is the one list both readings share. A
symbolic link's target may lie outside the tree, and a submodule's content
is another repository's.

Refused: reading blobs from the index (the on-disk edit a session is about
to commit would be missed); every file under the root (the build directory
and the result links); following links and submodules (a scan of another
tree, which has its own profile).

Doubts: a term in an untracked file that is about to be added is missed
until it is added; the commit-message and added-line halves catch it once
committed, before the push.

## 2026-12-16: `scan` reads the lines every commit since the merge base added

Beside the tracked files and the commit messages, `scan` reads `git log -p`
over the range from the merge base to `HEAD` and scans each commit's added
lines, each hit naming the commit, the file and the line number as the
commit left it in the file. Reason: a term that entered and left history
inside the unpushed range is in no file and no message, yet the push carries
it; a scratch repository where a term was committed and then removed was
the red seen first.

Refused: a scan of the diff from the base to `HEAD` (a term added and
removed within the range nets to nothing); the patch offset as the line
number (a reader opens the commit's file, not the patch).

Doubts: a rewrite of a large file adds every line, so one commit can hold
thousands of candidate lines; the scan's cost grows with them, and the
report counts the commits, not the lines.

## 2026-12-16: `scan` runs with every profile's terms; `--profile` picks the base only

The terms a scan runs with are the union of every profile's `[private]`
list on the machine plus the terms held in code, whichever profile
`--profile` names; the named profile decides the default base, nothing
else. Reason: a term is private wherever it appears, and a session in one
project's checkout may paste another project's term; the red seen first was
`--profile a` passing a term the plain run found.

Refused: the named profile's terms alone (the flag became a way to narrow
the scan by accident); a flag to narrow on purpose (no consumer asked for a
scan that sees less).

Doubts: a machine with many profiles scans every file against every term,
and a term that is a common word in another project is a false hit here;
the `\b` suffix narrows a term to a word's end, and the hit names the term,
so the profile's owner can sharpen it.

## 2026-12-16: The attribution line joins the trailer as a term held in code, each pinned against an independent spelling

Two terms live in code beside the profiles' lists: the attribution
trailer's key and the attribution line's phrase (the line an agent harness
writes into a commit or pull request body to name the model), both spelled
in pieces so the tree never carries either contiguously and the scan over
this tree does not find them in their own definition. `PrivateTest` and
`ScanTest` assert each against a spelling built independently (a
replacement over a differently punctuated form), so a misspelt key fails
the suite; the mutation receipts (`By -> Bx`, `Generated -> Generatd`) were
seen red. Reason: the owner's law bans both, whoever they name; a term in a
profile would be one profile's, and these are everyone's.

Refused: the terms in the example profile (CI's scan would find them
there); one contiguous spelling with the tree's own scan told to skip the
file (a skip is a hole the next term finds).

Doubts: a harness that changes its phrase is not caught until someone reads
a commit; the phrase is a vendor fact with no page, and the first such miss
adds the new spelling here.

## 2026-12-16: Line length as shipped: `src` clean under 120, the test tree's long literals grandfathered by file

`ModuleRulesTest` fails any line past 120 characters, literals included;
`knownLongLines` names the test files whose long literals (case names,
assertions) are not yet split, and an entry passes its file while the file
still breaks the limit and fails it once clean, so the entry comes off with
the fix. The `src` tree is clean, and its lines in the 100 to 120 band were
brought under 100 where a break existed. Reason: this is the form the
earlier line-length entry left open ("the first such literal decides the
form"): a fixture line that must stay whole is JSON, not Haskell, so the
question became test literals, and a grandfather list that retires itself
was the smallest mechanism.

Refused: a per-line marker comment (one more token on every long line, and
a marker that never comes off); wrapping the test literals by hand now (24
files of case names, for no reader's gain this pass).

Doubts: a list of 24 files is a list nobody reads; the first pass that
wraps one file shows whether the self-retiring entry is noticed or left.

## 2026-12-16: The suite runs on one tasty thread

`test/Main.hs` sets `NumThreads 1`. Two races stood behind it. The first, a
fake-gh script still being written when another test forked a child (the
child, between fork and exec, held the script's handle: "text file busy"),
was fixed at its cause: the scripts are written and closed by
`TokenTest.setup` before any test runs, each in a directory of its own. Ten
parallel runs then surfaced a real defect behind the second (a lazy read of
a child's process-table line under `try`, raising after the child had
exited), fixed with a strict read; what remains is a race of the test's
own, the detached child's exit against the read of its process-table line
(6 of 10 runs red on the default thread count), and a test of a real OS
child has no clock to fake. Reason: the suite takes under a second on one
thread; a flaky case is serialized at once, with its evidence, and the
evidence is the ten-run log.

Refused: the default thread count with the Process cases marked expected to
fail (a test that may fail tests nothing); a sleep in the test (a wait with
no event).

Doubts: a later suite that takes minutes on one thread will want the
threads back; the Process cases would then move to their own serialized
group, and this entry is the one to engage.

## 2026-12-16: No review-level line comments: a line comment is read from its thread

The activity query asks for a review's state, body and commit, not its line
comments; every line comment is read from its review thread, which carries
the file, the line, the side and the resolution once. Reason: the schema's
`PullRequestReviewComment` has no `diffSide`, so a line comment can be
placed only by its thread; and every line comment is in a thread (probed:
the reviews' comment totals and the threads' comment totals agree on three
pull requests).

Refused: comments under both the review and the thread (the same comment
twice, with the side on one copy only).

Doubts: a comment's review (which submission it belongs to) is not on the
thread's comment; a consumer that needs it adds the review's id there.

## 2026-12-16: The timeline's count is `filteredCount`

The timeline connection's stated size is `filteredCount`, the count after
`since` and the item types are applied; `totalCount` ignores both (probed: 6
under every filter, against 10, 4, 1 and 0 nodes), and on a page after a
cursor `filteredCount` counts the items after that cursor (142 on the first
page, 42 on the second), so only the first page's count is the whole
listing's. `Paging.decodeConnection` takes its count key as an argument, so
one decoder serves both keys.

Refused: `totalCount` (a count mismatch on every filtered timeline); a
second connection decoder for the timeline (the same shape with one key
renamed).

Doubts: the page-after count's meaning is a probe's reading, not a page's;
a later page whose count disagrees reads as broken paging, and the command
is run again.

## 2026-12-16: `Check.url` is nullable

A check on the rollup carries `url :: Maybe Url`: a check run's details
page, or a status context's target, which a context may lack (one captured
status context had no url). Reason: the vendor sends null, and a decoder
that refuses null would fail the whole activity read over one context's
missing link.

Refused: a placeholder URL (a value the vendor did not send); dropping the
field (the details page is what a reader opens on a red check).

Doubts: the design's check block says `url`, not `Maybe Url`; the design is
patched at the ticket's close.

## 2026-12-16: A deleted account decodes as the `ghost` login

A null `author` or `actor` in the activity query decodes as the login
`ghost`, the account GitHub itself shows in place of a deleted one ("I take
the place of user accounts that have been deleted", github.com/ghost).
Reason: a comment with no author is still a comment, and `Login` is parsed,
so the value must be one the parser accepts; GitHub's own stand-in is the
one a reader meets on the site.

Refused: `Maybe Login` on every author field (every consumer would unwrap a
case GitHub has already named); failing the decode (one deleted account
would hide a pull request's whole activity).

Doubts: a real account named `ghost` is indistinguishable from the stand-in;
GitHub reserves the name, which is the receipt this rests on.

## 2026-12-16: `reviews(states:)` leaves PENDING out

The activity query asks for reviews in the states `COMMENTED`, `APPROVED`,
`CHANGES_REQUESTED` and `DISMISSED`. Reason: a pending review is seen by
its author alone and has no `submittedAt`, so for every other reader it
does not exist, and its decoder would have no time to order it by.

Refused: every state with `submittedAt` as a `Maybe` (a field that is
`Nothing` only for a review nobody else can see).

Doubts: the agent whose own pending review it is would not see it either; a
consumer that drafts reviews through the tool is the trigger to revisit.

## 2026-12-16: A request's read/write kind, not its verb, decides retry, the rate-limit wait and the spacing

Every outgoing request carries a `RequestKind`, `Read` or `Write`: a REST
GET and a GraphQL query read; a REST POST or PATCH and a GraphQL mutation
write. Only a read is sent again after a gateway error or a broken
connection, only a read waits a rate limit out, and only a write keeps the
one-second spacing. Reason: a GraphQL query is a POST, so the verb cannot
say what the request does, and the earlier rule by verb refused to retry
every query and spaced it like a write; GitHub's best-practices page asks
the one-second wait of requests that create content, and the GraphQL
rate-limits page asks no spacing of queries.

Refused: the verb (wrong for every GraphQL request); a per-call flag (the
kind is a fact of the document, so it is read from the document).

Doubts: a mutation that is idempotent on GitHub's side could be retried,
and is not; the first write that needs a retry argues for its own kind.

## 2026-12-16: The origin URL loses its userinfo before it reaches anything

`Git.originUrl` strips a `userinfo@` part from an http(s) origin before the
URL reaches the profile match, the doctor line or any output: a CI runner
spells its origin `https://x-access-token:TOKEN@github.com/o/r.git`. An ssh
URL's `git@` is how git names the host, and stays. Reason: the token law
says the token reaches no output, and the origin is printed by doctor's
broken line; the stripped URL still matches its profile, and the test for
both was seen red first.

Refused: stripping in the renderer (every reader of the origin would have
to strip again); refusing an origin with userinfo (CI could never run
doctor).

Doubts: an origin that carries a secret in its path or query is not
stripped; no runner spells one that way today.

## 2026-12-16: The token is read through the `Process` effect, inside the command that needs it

`Token.readGhToken` runs `gh auth token` through the `Process` effect with
the token variables removed and `GH_PROMPT_DISABLED=1` set, and doctor's
token check runs inside `doctor` through `Token` on the fake, timed like
its siblings; the wiring no longer reads the token first and passes a
pre-read status in. Reason: the design's Process line says the token is
read through it, so a test can script gh's reply; a check that did not run
reports a cost of 0.

Refused: a direct process call in `Token` (a second way to start a program,
invisible to the fakes); the wiring's pre-read (a timed value the wiring
measured for a check doctor owns).

Doubts: gh needs `GH_PROMPT_DISABLED` set, not only the token variables
removed, so the environment edit is a record of removals and additions; a
third variable gh learns to read is a change here.

## 2026-12-16: The open-pull listing pages the search by its Link header

The logged-in user's open pull requests come from one search request per
100 matches, the pages followed by the Link header and the items collected
compared with `total_count`; `listMyOpenPullsRequests` is a function of the
match count. Reason: a search with more than 100 matches is a true listing
that is large, not a broken one, and the first build read it as a count
mismatch; the parity test covers two pages over 150 matches.

Refused: `per_page` raised (100 is the API's ceiling, per the REST
pagination page); a count mismatch past 100 (a large listing failed by its
size).

Doubts: `total_count` is the search's own estimate under its timeout, and
`incomplete_results` is the only word it gives; the search endpoint returns
the first 1,000 results only (the REST search page), and no profile's user
has that many open pull requests.

## 2026-12-16: The dev shell writes `core.hooksPath` only inside this checkout

The flake's `shellHook` sets `core.hooksPath` to `.githooks` only when the
toplevel holds `.githooks/pre-push` and `agent-session-tools.cabal`, and
only when the value differs. Reason: the hook ran once in another
repository's checkout, because `nix develop <this checkout> -c ...` from
another directory runs the hook with that directory's git, and the earlier
guard ("inside a work tree") was true there; that repository's own hooks
were bypassed until the value was unset. The spike receipt: entering the
shell from a scratch repository leaves its config unchanged.

Refused: no hook (the pre-push scan would depend on each machine
remembering to install it); a hook that warns instead of writing (a warning
in a shell banner is read once).

Doubts: a checkout of this repository that is itself inside another
repository's work tree (a submodule) would see its own toplevel first,
which is the right one; untested.

## 2026-12-16: `-haddock` and `-Winvalid-haddock` join the warning set

`package.yaml`'s shared `ghc-options` carry `-haddock` and
`-Winvalid-haddock`, so a haddock the compiler would discard (one on a
`let` or `where` binding) is a warning, and an error in the flake build.
Reason: the haddock coverage check counts top-level declarations only, and
a misplaced haddock passed it in silence; the tree was clean under the
flags when they landed.

Refused: a coverage check that parses the source (a second parser for one
warning GHC already has).

Doubts: `-haddock` keeps the haddocks in the interface files, a cost on
every build that is unmeasured and so far unnoticed.

## 2026-12-16: CI fetches the whole history and sets `origin/HEAD`

The workflow's checkout step sets `fetch-depth: 0`, then runs
`git remote set-head origin --auto`; every run step uses `shell: bash`,
which GitHub runs as `bash --noprofile --norc -eo pipefail {0}`, and the
scan step, the one that runs `nix run`, writes `set -o pipefail` itself as
well. Reason: actions/checkout fetches one commit by default (its README:
"Number of commits to fetch. 0 indicates all history for all branches and
tags. Default: 1"), so the merge base with the default branch could not
resolve, and scan's commit halves had nothing to read on a pull-request
run; a step with no `shell` runs as `bash -e {0}`, with no pipefail, so a
failing `nix run` in a pipe would have passed (both commands are in the
shell table of the workflow-syntax page, under `defaults.run.shell`:
<https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax>).

Refused: a shallow fetch with a depth guessed to reach the base (a guess
that fails on a long branch); scan over files only in CI (the commit halves
are what the hook guards).

Doubts: the whole history of a large repository is a slow checkout; this
repository is small, and a `fetch-depth` tuned later is a workflow change,
not a code one.

## 2026-12-16: The GitHub fakes live inside the GitHub fence

The fake interpreters of the GitHub effects are
`test/AgentSessionTools/GitHub/Fake.hs`, a module named under
`AgentSessionTools.GitHub`, so it may import `GitHub.Internal.Wire.Activity`
and reach the window cut as the real interpreter does; the local fakes and
the `World` stay in `test/AgentSessionTools/Fake.hs`. `ModuleRulesTest`
counts the command words and flags from `--help` through `HelpText`, as
`CliTest` does. Reason: two exports existed only for tests (`cutAtWindow`
from the Activity effect, `programMode` from `Cli`), because the fences
admit `X.**` only and the suite's shared modules sat outside; a test-only
export is a public export with one visitor.

Refused: the fences widened to admit the suite (every test could then reach
every Internal); the exports kept with a "tests only" haddock (a haddock is
not a fence).

Doubts: a suite module named under a tree it does not test reads as odd;
the module's header says why it sits there.

## 2026-12-16: The fix pass's renames

One pass renamed what the reader test and the plain-words law found, each
name checked for collisions first: `Repository {owner, name}` with
`RepositoryOwner` and `RepositoryName` for the design's `RepoRef` ("the
owner" is the person in `AGENTS.md`), and the TOML table `[repo]` to
`[repository]`; `Stop` with `renderStop` and the `*Stop` builders for the
stderr line (a "refusal" is exit 3's meaning only); `LineSoFar` for the
command line read so far (`Draft` collided with a draft pull request);
`ApiSurface = Rest | GraphQL`, so "the API root" means the base URL
everywhere; "the request layer" for the Http module ("the request path" is
`ApiPath`); `parse*` for every parser (`mk*` said nothing); `arguments` and
`parseArgv`; "segment" for a path piece; "reply" for what GitHub sends back
and "answer" as a verb; `StatusLetter` and `RemoteStanding` in Git;
`ReviewThread`; "the logged-in user" (gh's words); `CommandLineError`;
"`owner/name`" for "slug"; `commandPattern` for the procedure's field
holding the `pattern` key's value (`pattern` is a keyword to hlint's
parser, which fails to parse a field by that name); and the one-letter and
abbreviated locals spelled out. Reason: a lifted name was evidence of the
client's convention, not a ruling, and each of these failed the "what is
X?" test in review.

Refused: keeping the lifted names for the diff's sake (a name read a
hundred times costs more than one rename); the field named `pattern` as the
design says (hlint's parser refuses it).

Doubts: the design document carries the old names until its patch at the
close, so a reader of both sees two spellings for a day; the module map
carries the new ones.

## 2026-12-16: A refused exit code is a loud bug trap

`parseNonZeroExit` answers `Nothing` for 0, and the one place that could
meet a refusal (the real `Process` interpreter mapping an `ExitFailure`) is
an `error` naming the code and why it is unreachable: `ExitFailure` never
carries 0. Reason: the earlier branch mapped a refused code to
`ExitedZero`, a lie about the child's exit; a bug trap that cannot fire
costs one line and says so.

Refused: a `ProcessFailure` constructor for the case (a constructor every
consumer would handle for a thing that cannot happen); silence (a wrong
exit reported as success).

Doubts: a library change that let `ExitFailure 0` through would crash the
tool with a message instead of a typed failure; the message names why.

## 2026-12-16: Doctor's lines and next commands when the machine is off the happy path

Outside a checkout, or in one with no origin, doctor's profile line is
broken with a reason naming the fact and a runnable diagnostic as the next
command (`git rev-parse --show-toplevel`, `git remote get-url origin`,
`git --version`), and the token and state checks skip by that line's
reason; a git that cannot start or prints unexpected output is a broken
origin line with its reason, never "not in a checkout"; a gh that cannot
start is a broken token line with the system's reason, never "gh auth
login". For the state dir, a permission failure names `chmod u+w` on the
nearest existing ancestor, and a full disk names `df -h` on it. A missing
program's next command single-quotes its flake reference
(`nix profile install 'nixpkgs#gh'`: under zsh's extended globbing `#` is a
glob operator), and the profile-writing command quotes both paths. Reason:
exit 6 says "doctor, then retry", which converges only when doctor's next
command mends the fact doctor found; a catch-all that named the wrong
cause sent the agent to a login prompt for a missing binary.

Refused: one catch-all per check (a next command that does not match the
cause); `chmod` on the missing directory itself (it fails, probed).

Doubts: the ancestor walk uses `pathExists`, which cannot tell a directory
the user may not list from one that is not there; the next command then
names a directory one level too high, which a `chmod` on the parent still
mends.

Amended 2026-12-23 (the gate log dir line): a permission failure names
`chmod u+wx` on the nearest existing ancestor, since a dir is made in a
parent only with the parent's write bit and search bit both set; the
entry "Doctor's seventh line is the gate log dir, skipped without a
`[gate]` table" holds the reason. This entry's rule, the next command
per cause, now serves the state dir and the gate log dir through one
helper, `dirFailure`.

## 2026-12-16: A shared flag typed before the command word is read by the group

`--profile NAME` and `--json` typed before the command word
(`agent-session-tools --json doctor`) are carried into the command; a word
that is a unique prefix of a command is accepted, and an ambiguous one is
refused naming the candidates; the refusal is in the tool's words, never
cmdargs'. Reason: cmdargs drops a leading flag of a group silently
(spiked), and an agent that writes the shared flag first got a run without
it; the parse table pins the line.

Refused: cmdargs' own group flags (dropped, the spike's finding); refusing
a leading flag (an agent does not learn the order from a refusal whose
reason it cannot see).

Doubts: a command word that becomes a prefix of a later command changes
what an abbreviation means; the parse table's row for the abbreviation is
where that shows.

## 2026-12-16: Profile values stay `Text` until each consumer lands

A profile's paths and markers (the notes root, the eval
marker, the transcript's projects dir) are checked non-empty and stored as
the text the file gives; each becomes its own type when the command that
consumes it lands, and `Profile.Types`'s header names that trigger. Reason:
a type with rules needs a consumer to say what the rules are (a log dir's
rule is the gate command's; a marker's is eval's), and a rule guessed ahead
of its consumer is a claim with no receipt.

Refused: a newtype per value now (a wrapper with no rule is `Text` with a
longer name); dropping the keys until their commands land (the example
profile is the design's whole key set, and the parse table pins it).

Doubts: a session that adds a consumer may overlook the header's trigger;
the close checklist's TODO sweep is the loop.

Amended 2026-12-18 (review round 1): the first consumer landed.
`recent-runs` is `RecentRuns`, parsed beside its type in `Profile.Types`
to 1 through 100, since `checks classify` sends it as the workflow-runs
listing's `per_page`, "the number of results per page (max 100)" (the
REST page "List workflow runs for a repository",
docs.github.com/en/rest/actions/workflow-runs); the toml parser builds
it, and `ClassifyInput.recentRuns` and `ListWorkflowRuns` carry it. The
paths and markers above stay `Text` until their consumers land.

Amended 2026-12-18 (the review's fix pass): the parser beside
`RecentRuns` is `parseRecentRuns`; the bound is 1 to 100, since the runs
come in one page and 100 is the most GitHub serves on one (`per_page`,
"Using pagination in the REST API").

Amended 2026-12-20 (the transcript commands): the transcript's
projects dir is `ProjectsDir`, parsed beside its type in `Profile.Types`
through `parseAbsoluteDir`, the rule the gate's `log-dir` already had
(an absolute path, `~` not expanded), since the transcript commands list
it; the entry "`projects-dir` is absolute, and `[transcript]` is
required by both transcript commands" holds the reason. The log dir,
once in this entry's list, was typed `LogDir` with the gate commands
(the gate tickets' change, unrecorded under this entry until now), so
the projects dir follows `recent-runs` and the log dir in gaining its
type, and the list above no longer names the log dir. The notes root
and the eval marker stay `Text` until their consumers land.

Amended 2026-12-21 (the allow entries): the `paths` of a
`[[private.allow]]` entry, which `scan` reads, are the first profile
paths with a consumer. They are `FilePath`, with no type of their own.
Their one rule is that each names a regular or executable file git
tracks, or a symbolic link, as `git ls-files -z` spells it, and only
git can check that; the parser does not run git. The entry "A profile's
allow entries scope one
of its terms to named paths of the checkout it is in use for" holds the
reason. The notes root and the eval marker still stay `Text` until their
consumers land.

Amended 2026-12-22 (the census commands): the census's notes root is
`NotesRoot`, parsed beside its type in `Profile.Types` through
`parseAbsoluteDir`, the rule the gate's `log-dir` and the transcript's
`projects-dir` already had, since `census scripts` walks it and its
path is a procedure row; the entry "`notes-root` is absolute,
`procedures` and `skip-dirs` are optional, and `[census]` is required
only by `census scripts` without a `DIR`" holds the reason. The eval
marker alone stays `Text` until its consumer lands.

## 2026-12-16: Three budgets of the milestone audit wait for the first audit

The close checklist's audit names budgets for the lines of `AGENTS.md`, the
rows of the review table and the lines of `docs/agents/`, and no budget
exists for them yet; the module-size, fan-in, command-word and flag budgets
are the named constants in `ModuleRulesTest` (the module count and the
median size have none). Reason: a budget set before a measurement is a
number with no reason, and the first audit is the first measurement of how
the docs grow under use.

Refused: budgets guessed now from the first commit's sizes (the first
commit is the floor, not a trend).

Doubts: a budget set at the first audit is set by the session that just
grew the docs; the second audit reads the first's number as a signal, not a
target. (Set by the first audit: the entry "The first milestone audit, one
ticket late".)

## 2026-12-16: What the readability pass over `AGENTS.md` left for the design

Two readers went over `AGENTS.md` at the end of the first build, the second
auditing the first. The edits a plain-words restatement allowed are in the
file; the findings that touch a law's substance, a review row or the
owner's line are the design's to change, and are recorded here so they are
not lost: the errors law named shapes the tree did not have (restated, in
the entry "The errors law restated to the tree's taxonomy"); "per command
group" against sums named per command; no
listed check covers the conduct half of the git-and-gates group (its
"Checked by" names the hook and the flake, which check neither); the four
names for a ticket's design text (the design note, the design document's
section, the ticket's block, a design text) stay four, glossed at first
use (two since the first milestone audit: the entry "The first milestone
audit, one ticket late"); the owner's line's wording ("rule store and
skills"), the incident row's "talks past", the reading row's "a miss of its
own class", and whether every ticket is re-read at every close or at
milestone closes only.

Refused: editing the laws' substance in a docs pass (a law changes with its
reason in its own pull request).

Doubts: a finding left for the design can wait past the audit that would
act on it; the first milestone audit reads this entry.

## 2026-12-16: Doctor tells a program that does not answer from one that is missing

The present lines read the `--version` run clause by clause, the first
that fits winning: a program the system could not find is missing, with
its install command as the next command; one that exited nonzero is broken
with the code and the first line of its stderr; one that could not be
started is broken with the system's reason; the last two name
`<program> --version` as the next command. The login and token checks,
which need gh, skip as "gh could not start" in those two cases, not as "gh
is missing"; the token line's reason for a gh that could not be started is
the same `ProgramNotStartable` reason, which carries the program, so the
two lines share one constructor. The state check skips as "the profile
line is broken" when the origin could not be read, and as "no profile for
this origin" only when it was read and no profile matches. For the state
dir, a path of the wrong kind or any other IO failure names `ls -ld` on
the nearest existing ancestor as the next command, where `mkdir -p` on the
dir stood. The two reasons took `Doctor` past the size limit, and it split
at its one seam: the report and its exit function are
`AgentSessionTools.Doctor.Types`, re-exported by `Doctor`, as `Profile`
re-exports `Profile.Types`. Reason: a gh on the PATH that exited 3 read as
"not installed",
and its next command would have installed what was there; a skip that
names the wrong cause sends the reader to the wrong line; `mkdir -p` on a
path whose ancestor is a file, or one the system refused for a reason the
tool does not classify, fails the same way again, and `ls -ld` on the
ancestor shows the kind and the permissions behind it.

Refused: one broken reason for every outcome but exit zero (the next
command cannot match the cause); a skip reason per failing program run
(the gh present line already says which).

Doubts: `ls -ld` shows, it does not mend, so the reader still picks the
fix; a `--version` that exits nonzero and writes nothing to stderr gives a
line with the code alone.

## 2026-12-16: The pre-push hook trusts only this tool's own dev shell

The hook took its `cabal run` path whenever `IN_NIX_SHELL` was set. Any
nix shell sets that variable, another project's dev shell included, so
the first push of this repository, made from a session living inside
another project's shell, ran the host's cabal and GHC against this tree
and was refused by a compile error that no gate here had seen. Now the
tool's own dev shell exports `AGENT_SESSION_TOOLS_DEV_SHELL`, and the
hook takes the cabal path only under that marker; any other shell goes
through `nix run`, which builds with the flake's pinned toolchain.

Refused: dropping the cabal path and always running `nix run` (a push
from the dev shell would then wait on a flake build the shell had already
done); testing `cabal --version` for the pinned version (a second shell
can carry the same version and a different package set).

The miss and its loop: the guard was checked only by a push from this
tool's own shell, which passes under either rule; the loop that catches
the class is this entry's receipt, a push made from another project's
shell, and the marker that makes a shell say whose it is. Doubts: a user
who exports the marker by hand gets the old behaviour back; the marker's
name says whose it is, which is the only defence a variable has.

## 2026-12-17: The gate's supervisor starts its command through the process library, not typed-process

The supervisor's child (`Process.runLogged`) is started with
`System.Process.createProcess` and waited on with `waitForProcess`; the
other two operations stay on typed-process. Reason: the record needs the
command's identity (its pid and start ticks, from `/proc/<pid>/stat`),
read while the command runs; typed-process's `startProcess` forks a
thread that reaps the child the moment it exits (`System.Process.Typed`,
0.2.13.0: `waitingThread <- asyncWithUnmask ... P.waitForProcess
pHandle`), so a command that exits at once (`sh -c 'exit 0'`) has no line
left to read, which is the race `test/Main.hs` records at 6 of 10 runs;
the process library reaps only on `waitForProcess`, so the line (a
zombie's, when the command has already exited) is read first, the record
written in the callback, then the exit waited for. `process` is a boot
package and typed-process's own dependency, so the closure does not grow.

Refused: typed-process with the race accepted (a record with no identity,
or a launch that fails by timing); a wrapper around the command that holds
it until the line is read (a second process in every gate, and the
identity would be the wrapper's).

Doubts: two libraries for one effect's interpreter; the detached start
keeps typed-process on purpose, since its reaper makes an exited
supervisor vanish from the process table at once, which `launch` reads as
gone. When the child's line cannot be read, the interpreter waits for the
child to its end before answering the failure, so a long-running child
holds the supervisor for its whole run; the path is guarded by the order
of the reads (the line is read before the child can be reaped, so only a
`/proc` that refuses the read reaches it), and no run has reached it.

## 2026-12-17: The supervisor's stdout and stderr are the gate's log, and its log events go nowhere

`launch` starts the supervisor through `startDetached` with the gate's
log as its file, so a supervisor that stops before writing its record
(the command could not be started, the profile is broken) prints its
stop line into the log, and `launch`'s error carries that line in the
log's tail. The supervisor's stack (`runLocalSilent`) drops the `Log`
effect's events: a `state written` line would otherwise sit between the
command's output and the `EXIT=` line, and the last line would not be the
exit. Reason: the stop line is the one receipt a reader has of a
supervisor that never wrote its record, and the log is where every reader
looks.

Refused: a second file for the supervisor's own output (one more file for
`forget` to remove, and a reader who does not know to look); the events
in the log with the `EXIT=` line written before the record (the order of
the design's gate block, its Haskell declarations, which is kept).

Doubts: a crash of the runtime itself lands in the log as text no reader
parses; the tail shows it, which is enough to act on.

## 2026-12-17: `GateError`'s kinds carry their facts, and four kinds join the three of the design's gate block

`RecordUnreadable` carries the state problem and `LogUnreadable` the file
problem; `GatesUnlisted` (the gates directory refused the listing),
`NotRemoved` (a file still there after its removal: the old log is removed
in its own step and confirmed gone before the supervisor starts, so a stale
`EXIT=` line is never read as the new run's, and the confirmation's
failure needs a name), `SupervisorNotStarted` (the detached
start failed; the file is the executable) and `RecordNotWritten` (the
supervisor's standing, how long `launch` waited, the log's last lines)
join `LogNotThisLaunch`. Reason: the stop line says why, and each kind is
a failure the hand-typed procedure met.

Refused: nullary kinds (a stop line that cannot say why); one catch-all
with text (a reader branching on words).

Doubts: seven kinds on one `file` field, whose meaning the kind sets; the
design block is patched at close.

## 2026-12-17: The gate types reuse the core's

The design's gate block (its Haskell declarations) declares an `Argv`; it
is `Process.Argv` (a program and its arguments: the same information, and
the block's newtype would collide with the core's name);
`ProcessIdentity` is the core's `ChildIdentity` renamed, its fields
kept; `Exited.code` stays an `Int`, since the record's JSON then reads as
the shell's `$?`; `GateStillRunningData`'s identity field is
`supervisor`, since the identity found live is the supervisor's, and
`forget` reads that standing alone, so a record is never removed under a
supervisor that may still write it. `Seconds` and `NonZeroExit` are
`GitHub.Types`'s.

Refused: a second `Argv`; a typed exit in the record (a tagged object
where a reader expects a number); a field named `process` holding the
supervisor.

Doubts: a reader of the design document sees the block's spellings until
its patch at close.

## 2026-12-17: The gate stop builders live in `Render`; `Gate.Render` holds the report renderers

`Stop` and `renderStop` are `Render`'s, and `Render` composes
`Gate.Render`, so a stop builder under `Gate.Render` would import `Render`
in a cycle. Reason: the one stop-line form stays where it is; the map
line for `Gate.Render` names the text of the gate reports, and the gate's
stops sit in `Render` beside every other command's.

Refused: `Stop` moved to its own module for one importer (the second
renderer module is the second instance; a third decides).

Doubts: a reader who expects a command's stops beside its report
renderers looks in `Gate.Render` first; the map line says where they are.

## 2026-12-17: A gate name is one word

The name's rule (not empty, no slash or NUL, not `.` or `..`) gains no
whitespace and no leading dash. Reason: the log's header line is parsed
by words, and the next command `gate wait NAME` is runnable as is only
when the name is one word that is not a flag. The header's TIME is
written with `iso8601Show`, the form aeson writes for the record's
`startedAt` (ISO 8601, UTC, fractional seconds:
`2026-12-17T08:00:00.123456789Z`), so the header and the record spell
the one instant one way.

Refused: quoting the name in the next command (every next command is
pasted whole; a quote is a second spelling to get right).

Doubts: a name with a shell metacharacter still breaks a pasted next
command, and the parser does not refuse those; the first such name adds
its rule.

Amended 2026-12-17, the doubt engaged a second time: a name of 251
characters reached the disk and failed there as a 6, "File name too
long" (the review's adversarial reader typed it; 200 worked), a usage
fact reported as a read failure. `parseGateName` now refuses a name
over `gateNameLengthLimit`: `Files.nameLengthMax` (`NAME_MAX`, the
file system's limit on one file name, 255 on Linux in `limits.h`;
`pathconf(3)` reads it as `_PC_NAME_MAX`) less the longest name a
gate's files take beyond the name, the record's temporary file
`<name>.json.new` (`Files.temporarySuffix`, which the whole write lands
in before the rename): 246. The review's arithmetic, 250 for `.json`
alone, was wrong by that suffix: a 250-character name launched, and the
supervisor's record write failed "File name too long" in the live run
that first carried the rule. The limit is computed from the extension
and the suffix, so a change to either moves it. The refusal names the
limit and the length given. Refused: reading the limit from the state
dir at run time (`pathconf` on a directory that may not exist yet; the
rule is one number on Linux, and the name is one word for the shell,
not a path); a hand-spelled 246 (a second spelling of the suffix).

Amended 2026-12-17, a second time: `status` hand-spelled `.json` beside
the constant (`takeExtension name == ".json"`), so a change to the
extension would have moved the limit and the record's path but not the
listing; it filters by `recordExtension` now, and a status case places
its record by the constant and pins the listing, seen red with the
constant set to another spelling against the hand-spelled filter.

## 2026-12-17: The detached start makes the log's directory, and launch's record wait is the profile's bound

`startDetached` makes the log's directories as `writeBytes` and
`appendBytes` do, since it is the first thing that opens a gate's log.
`launch` polls for the record every 0.2 s (a constant beside the step)
and reads the supervisor's standing before the record, so a supervisor
that exited stops the wait at once with the log's tail, and a live one
gets the profile's `bound-seconds`, the one bound the agent sets under the
harness's ceiling.

Refused: a fourth `[gate]` key for the record wait (a knob no one asked
for); a constant bound (a second number to explain); the record read
before the standing (a supervisor that wrote and exited between the two
reads would read as gone).

Doubts: a supervisor alive but stuck before its record (a `git status`
that hangs) holds `launch` for the whole bound; the tail then shows the
header alone.

## 2026-12-17: The command runs in the checkout root

The supervisor's logged run takes the checkout root as the command's
directory, and the record's `cwd` is that root, as the design's gate
block (its Haskell declarations) says.
Reason: every hand-typed gate began with `cd` to the root, and a gate
launched from a subdirectory would otherwise run another directory's
`make`.

Refused: the agent's own directory (the record would then say a root the
command did not run in).

Doubts: a command that wants a subdirectory spells it (`sh -c 'cd sub &&
make'`).

## 2026-12-17: No profile for the origin, and no `[gate]` table, are profile errors naming what to add

A gate command in a checkout whose origin no profile names stops with
exit 2 and doctor as the next command (doctor's broken line writes the
smallest profile); one whose profile lacks `[gate]` stops with exit 2
naming the file, the table and its three keys, pointing at
`profiles/example.toml` for the values. Reason: the state dir is keyed by
the profile's name, so a profile is needed anyway, and a default log dir
would be a hidden knob; the values stay in the example file rather than
in a message (one source).

Refused: a default log dir; the example's numbers in the message (a
second copy to keep in step).

Doubts: an agent reading the message still opens the example file; the
keys' names in the message are enough to find them by.

## 2026-12-17: `ps` counts the processes it may not read, and leaves out kernel threads and processes gone mid-read

`ps` reads each process's `cmdline` first, then its `cwd` link, its
`stat` line and its `fd` links, and the report carries, beside the
processes under the root, a count of those whose files the account may
not read. The design's ps block (its Haskell declarations) declares
`RunningProcess`, the one line; the count is a field the block does not
have. Reason: a session's own processes are readable, so an empty list
means nothing of the session's runs under the checkout only when the
count says what was not seen. The order of the reads keeps the count a
signal. A kernel thread's `cmdline` is empty, so it is left out before
its `cwd` is asked for; a normal user may not read a kernel thread's
`cwd` (`Permission denied` on `/proc/2/cwd`, probed; the same on pid 1's
`cwd` and `fd`). A process gone between the listing and a read (a
missing file) is left out, not counted. A `stat` line that does not parse
counts as unreadable rather than stopping the listing: one process's line
is not every process's. The design block is patched at close.

Refused: an error on a refused read (another user's daemon would stop
every listing); the `cwd` read first (every kernel thread would then be
counted, and the count would say nothing); no count (an empty list read
as an empty checkout).

Doubts: the tool lists itself when run from inside the checkout, since
its own working directory is under the root; the argv column makes the
line plain. A checkout reached through a symbolic link is no doubt: git's
root and the kernel's `cwd` links both spell the physical path (probed:
`git rev-parse --show-toplevel` under a link to this checkout, and
`/proc/self/cwd` of a shell that entered through the link, agree), so
the root needs no resolving first.

## 2026-12-17: `ps`'s decisions live in `Ps.Internal.Proc`, and its text in `Ps.Render`

The ticket names one module, `AgentSessionTools.Ps`. The pure decisions
(the pid an entry names, the working-directory test, the cmdline split,
the socket-table row, the fd link's inode, the join) are
`AgentSessionTools.Ps.Internal.Proc`, fenced, with `Port` beside the row
parser that builds it, as `Git` keeps its parsed shapes beside
`Git.Internal.Output`'s parsers and re-exports them; the text renderer is
`AgentSessionTools.Ps.Render`, composed by `Render`, the second instance
of the per-command renderer module `Gate.Render` began. Reason: a
decision never lives inside IO (the three layers of the modules law), and
the command module would otherwise hold the reads and the parsers both;
`Render` holds the stop lines, which cannot move (the import cycle the
gate entry records), and the per-command text moves out beside its
command. The `ps` spec sits in `Cli.Gate` beside the gate group, as
`Cli.Doctor` holds `scan` beside `doctor`: one spec module per command
group, and a lone command joins the module of the group it landed with
rather than opening a module of its own.

Refused: everything in `Ps` (the module would mix reads and decisions);
`renderPs` in `Render` (the composition module would grow by every
command's text).

Doubts: a reader following the ticket looks for the decisions in `Ps`;
its header names the Internal module.

## 2026-12-17: `Files` lists one level for the process table

`Files.listEntries` answers a directory's entries by name, one level,
sorted, beside `listFiles`, which walks a tree. Reason: `/proc` must
never be walked (every process's `fd`, `task` and `net` trees, and links
back into itself), and `ps` needs the table's entries and one process's
`fd` names alone. The fake answers from the first path segment under the
directory of what its disk and links hold; a directory that is not there
is `Missing`, and one with nothing under it is `[]`, as the real disk
answers.

Refused: `listFiles` with a depth (a knob on an operation that has one
consumer per shape).

Doubts: the fake has no empty directory, so an empty real directory and a
missing one answer differently on the fake; no caller reads an empty one
yet.

## 2026-12-17: A missing socket table is an empty one

`ps` reads `/proc/net/tcp` and `/proc/net/tcp6`; a table that is not
there holds no listener, and any other read failure stops the listing by
name. Reason: a table that is not there holds no listener, so its absence
is no failure; a kernel built without `CONFIG_IPV6` has no `tcp6`, since
the kernel's `net/ipv6/tcp_ipv6.c` (`tcp6_proc_init`), which registers
the table, is built under that option alone, and a listing that stopped
on the missing table would never run on such a machine.

Refused: an error on either table missing (the tool fails where the
kernel has nothing to say).

Doubts: a `/proc` with no `net` at all (a container that hides it) reads
as no listener anywhere, which the report cannot tell from no listener;
the first such report adds a word.

## 2026-12-17: `ps`'s real-child test starts the child in its directory through the logged run

The suite's real-process case for `ps` starts `sleep` with the temporary
directory as its working directory through `Process.runLogged`, whose
real interpreter sets the directory before the program starts, and lists
from the callback while the child runs. Reason: a detached
`sh -c 'cd DIR && exec sleep 30'` reaches `cd` some time after the start
returns, so a listing before it reads the shell's inherited directory
(the checkout) and the case fails by timing; the logged run's callback
sees the child with its directory set and its line of the process table
still there.

Refused: the detached start with a marker the child writes after `cd` (a
wait in the suite, with no clock to fake); the detached start with the
race accepted (a flaky case).

Doubts: the child is killed from the callback and the logged run then
reports a signal exit, which the case does not read; a `sleep` that
survives a failed kill ends on its own after 30 s.

## 2026-12-17: A gate name's characters are letters, digits, dot, underscore and dash

`parseGateName` admits `[A-Za-z0-9._-]` alone, keeping the earlier rules
(not empty, not `.` or `..`, no leading dash), and its message says the
charset. This engages the entry "A gate name is one word", whose doubt
(a name with a shell metacharacter still breaks a pasted next command;
the first such name adds its rule) the review's probes closed before any
such name was typed: under bash and zsh a `*` in the pasted line aborts
or rewrites it, a `$` expands, a `;` runs a second command, and a `'`
breaks the quoted `rm` line. One rule now serves the file name, the
header line's word and the pasted next command. `Render.quoted`, which
quotes the paths the tool does not choose (the checkout key can carry a
quote), writes an embedded `'` as `'\''`, which sh reads as the one
character.

Refused: quoting the name in the next command (kept from the earlier
entry: every next command is pasted whole, and a quote is a second
spelling to get right); a wider charset behind a quoting layer (two
rules where one holds).

Doubts: a name an agent wants with a colon or a plus is refused; the
rule is one line to widen, and the message names the charset.

## 2026-12-17: A bad positional argument is reported in the parser's words alone

A positional argument the command's parser refuses (a bad `NAME`) is
held in the line until cmdargs has read the whole of it, then reported
as the parser's own text; `--help` on the same line wins over it, as it
wins over a missing value. Reason: cmdargs wraps an argument's refusal
as `Unhandled argument, <refusal>: <value>`
(`System.Console.CmdArgs.Explicit.Process`, `processArg`), so the stop
line read `Unhandled argument, NAME: a gate name has no slash, NUL or
space: a/b: a/b`, a line in the library's words with the value twice.
The parser's text carries the value, so the `NAME: ` prefix the spec
added went with the wrapping. `--bound=` with an empty value goes
through `nonEmptyText` first, as `--profile` does, so the refusal names
the flag instead of ending in "not ".

Refused: stripping the wrapping after the fact (the value would have to
be matched back out of the text).

Doubts: a second refused argument on one line is never reported; the
first wins, as the first refused flag does.

## 2026-12-17: A next command carries the run's `--profile`

The next commands of the gate stops and of a running wait's report
(`gate wait NAME`, `gate status`, `gate forget NAME`) carry
`--profile NAME` before the group word when the run named a profile.
Reason: the state dir is the profile's, so a next command without the
flag reads another profile's gates and answers "no gate named NAME";
the form `--profile NAME gate wait NAME` is the parse table's.

Refused: quoting the profile name (a profile is a file's stem the owner
chose; the gate name's one-word rule has no counterpart here, so a stem
with a space would need a quote the other next commands never carry).

Doubts: a profile stem with a space breaks the pasted line; none exists.

## 2026-12-17: A dirty tree prints its count and ten rows

`launched`'s `WARN dirty tree` line carries the row count and is followed
by the first ten rows and `... and N more` when more exist; the record
keeps every row. Reason: the sandbox's dirty checkout printed 47 rows
under the one line the agent needs (`launched NAME pid=N log=PATH`),
and ten rows show what kind of change is uncommitted.

Refused: every row (the launched line buried); no rows (the warning
would say dirty without a receipt).

Doubts: ten is a number read, not measured; the constant is named
beside the renderer.

## 2026-12-17: The record is the typed source of a gate's exit; the EXIT line is for readers and greps

`gate wait`, on the path where the supervisor is gone and the log's last
line is no `EXIT=` line, reads the record once more: a set `exited`
decides passed or failed from its code, with the tail still printed, and
only an unset `exited` is vanished. `gate status` lists every record
whatever its log says: a record whose supervisor is gone and whose log
is missing, unreadable or another launch's is listed with the liveness
its `exited` gives, else vanished, and an empty last line; a live
supervisor with such a log is running. `gate wait` keeps exit 6 for a
foreign header, since the agent asked for that one log, and its stop
line, as the unreadable log's, names `gate forget NAME` as the next
command. Reason: the log is the command's output with two lines of the
tool's around it, and a command that leaves a writer behind appends
after `EXIT=`; a tmpfs `log-dir` cleared by a reboot leaves every record
without its log, and a listing that stopped on the first of them showed
none. This replaces the earlier entry's doubt ("a dead supervisor with
no EXIT line is Vanished even when the record's `exited` is set") with
the rule.

Refused: searching the log for an `EXIT=` line anywhere (the command's
own output can spell one); removing the record with the log (the exit
would be lost with it).

Doubts: a record from before the signal mapping below may hold a
negative code, which reads as vanished.

## 2026-12-17: A signal-killed command exits as the shell shows it, 128 plus the signal

The process library reports a child a signal ended as
`ExitFailure (-signal)` (`System.Process.waitForProcess`'s haddock: "a
negative value ExitFailure -signum indicates that the child was
terminated by signal signum"); `shellExitCode` maps it to 128 plus the
signal, the number sh reports for such a command (POSIX.1-2017, XCU
2.8.2 "Exit Status for Commands"), so the `EXIT=` line, the record's
`exited.code` and `Liveness.Failed` all carry the one number an agent
reads from a hand-typed `echo EXIT=$?`. `parseNonZeroExit` admits 1 to
255 alone, and `parseExitLine` 0 to 255: the library yields 0 to 255 or
a negated signal, so a code outside that after the mapping is the real
interpreter's bug trap, which names both impossibilities. Seen red
first: a real `sh -c 'kill -9 $$'` supervised to `EXIT=-9`, which
`parseExitLine` refused, so the wait read the gate as running or
vanished.

Refused: a `Signalled` constructor on `ProgramExit` with its own line
form (a second `EXIT=` form for every reader and grep to know, and a
liveness constructor the design's gate block lacks); leaving the
negative number (an `EXIT=` line no reader of the log parses).

Doubts: a record from an older tool holding a negative or a large code
is read as vanished rather than failed with it.

## 2026-12-17: `gate status` exits 4 while a gate runs, and prints a verdict line first

`gateStatusExit` is `NotFinished` when any gate is running and `Done`
otherwise, and `statusExitHelp` lists 4; the text form opens with a
verdict from the worst liveness, running first since the agent must
wait: `WARN: M of N running`, else `FAIL: K of N failed` when any failed
or vanished, else `OK: N gates`, and `OK: no gates` for none. Reason:
the exit table gives 4 one meaning across every command ("a status
read found it pending"), and the first stdout line answers the
question; the design's gate block gives status `(0)` alone, which is
diverged from, and the design is patched at close.

Refused: exit 0 whatever runs (the table's 4 would then mean two things);
FAIL outranking WARN (a failed gate is read after the running one ends).

Doubts: an agent glancing at status while anything runs gets 4, and
must read the verdict to tell a running gate from a bound.

## 2026-12-17: A file still there after its removal exits 5

`GateErrorKind.NotRemoved` exits `ReadBackDiffers`: the tool asked for a
removal, read the path back, and found the file still there, which is
the table's row 5 ("written, but the read-back differs from the plan;
check by hand"); `launchExitHelp` and `forgetExitHelp` list 5, a
divergence from the design's `(0, 3)` lists, patched at close. Reason:
the kind's words and next command (`rm` the file by hand) were row 5's
while its exit was 6, whose meaning ("doctor, then retry") does not fit
a write that landed differently.

Refused: 6 (nothing was unreachable: the removal ran and the read-back
answered).

Doubts: none.

## 2026-12-17: launch's record wait ends in 6, not 4, and a live supervisor without a record refuses a second launch

`launch`'s pre-check, when no record exists but the log's header names a
supervisor pid whose line of the process table is there, refuses with
exit 3 ("gate NAME is still starting"), next `gate wait NAME`; the
bound-elapsed stop (`RecordNotWritten` with the supervisor live) names
the pid, says a second launch is refused while it lives, and names
`agent-session-tools ps` as the next command. This engages the entry
"The detached start makes the log's directory, and launch's record wait
is the profile's bound", whose doubt (a supervisor alive but stuck
holds `launch` for the whole bound) is now the reason: a retry after
that stop started a second supervisor under the name, since no record
refused it. Why the stop is 6 and not the Waiting rule's 4: nothing
resumes a record wait; `gate wait` has no record to read, so "call
again" would be a second launch, and 6's "check what is there, then
retry" is what the agent must do. `LaunchRefusal` was a newtype over its
one constructor (hlint asks `Use newtype instead of data` for a
one-constructor type, and its haddock said a second reason would make it
a sum); the still-starting refusal is that second reason, and it is a
sum.

Refused: exit 4 for the record wait (a resumable wait with nothing to
resume it); removing the log and starting over (two supervisors under
one name).

Doubts: the header carries the supervisor's pid alone, so a pid reused
by another process reads as live and refuses the launch; `gate forget
NAME` removes the log alone and the next launch proceeds.

Amended 2026-12-17: the still-starting refusal named `gate wait NAME` as
its next command, which in that state has no record to read and refuses
with 3, naming `gate status`, which lists no record either; it now names
`agent-session-tools ps`, as the bound-elapsed stop of the same state
does, so the agent sees the supervisor it is waiting on. Refused:
keeping `gate wait` with "until the record lands" in the why (two next
commands for one state, one of them not runnable yet). The doubt's way
through a reused pid (`gate forget NAME` removes the log alone) is
closed by the next entry's amendment: `forget` reads the header too, so
a reused pid refuses it, and the log is then removed by hand.

Amended 2026-12-17 (the adversarial re-pass): the refusal had a window
and a gap. The window: the supervisor appended its header after `git
status` (570 ms warm on a 140k-file checkout; 6 s with a slow
`core.fsmonitor` hook), so a second `launch` inside it found no header
and started a second supervisor. The gap: the header was read only when
no record existed; a record of an earlier launch, its supervisor gone,
refused nothing, so a second `launch` inside the window started a second
supervisor there too. Seen live: two supervisors, two header lines in
one log, `gate wait` 6 forever while `gate status` said passed. Now the
supervisor reads its own identity, appends the header, then reads the
tree state (a tree state it cannot read leaves a header-only log, its
stop line after the header); and `launch` reads the header through
`Gate.Internal.Read.stillStartingOf` whenever no record refuses it, an
earlier launch's record included. `forget` had the same gap on the same
path (a record whose supervisor is gone let the log go from under a
live header) and is closed the same way; its entry below is amended.
Seen red on the fakes first: a stale record beside a live header started
a second supervisor (`launch`) and removed the log (`forget`); a
tree-state failure left no log. Refused: a lock file beside the log (one
more file for `forget` to remove, with the same window at its own
creation); `launch` writing the header itself (the header carries the
supervisor's pid, which `launch` has only after the start); a record
written before the command runs (the record carries the command's
identity, so the state file's shape would change).

Doubts: the window is now the supervisor's read of its own
process-table line and the append, milliseconds, and a second `launch`
inside it still starts a second supervisor; the slow hook's seconds were
the case in hand.

## 2026-12-17: `gate forget` removes whatever is under the name

`forget` removes the record and its log, or the log alone when no
record exists, and refuses only while the record's supervisor is live,
naming its pid as `launch`'s refusal does; "no gate named NAME" is for
neither being there. Reason: a launch whose supervisor never wrote its
record leaves its log and no record, and `forget` then refused as "no
gate named NAME" with nothing to remove it; the float of the gate
build's report is closed this way rather than by `launch` removing the
log on `RecordNotWritten`.

Refused: `launch` removing the log on a record not written (the tail's
receipt on disk, which its stop line shows, would be lost).

Doubts: a log left by a supervisor that is still starting is removed
from under it when no record exists yet and its pid is gone; a live one
refuses, by the header's pid.

Amended 2026-12-17: the doubt claimed a guard the code lacked ("a live
one refuses, by the header's pid"): the no-record path removed the log
without reading its header, so a `forget` after a still-starting refusal
took the log from under the live supervisor, which then appended its
`EXIT=` line to a fresh header-less file, and `wait` answered 6.
`forget` with no record now reads the log's header first, through the
read `launch` makes (`Gate.Internal.Read.stillStartingOf`): a header
naming a live supervisor pid refuses as still starting
(`NamedGateRefusal.StillStarting`, exit 3, the pid in the line, `ps` as
the next command, as `launch`'s refusal names them), and only a dead or
absent header lets the log go. Seen red on the fakes first: a log with
a live header and no record was removed. Doubt: the header carries the
pid alone, so a pid reused by another process refuses `forget` too,
where this entry let `forget` clear it; `ps` shows what the pid runs,
and the log is then removed by hand.

Amended 2026-12-17 (the adversarial re-pass): the amendment above closed
the no-record path alone; a record of an earlier launch whose supervisor
is gone still let the log go from under a live header, inside the window
the entry above describes. `forget` now reads the header on that path
too, before the removal, and refuses the same way. Seen red on the fakes
first: a stale record beside a live header was removed with the log.

## 2026-12-17: Echoed output is folded onto printable ASCII in the text form

One fold (`Text.plainAscii`: a character outside printable ASCII, or a
tab or carriage return, becomes `?`) is applied by the renderers to
every line the tool did not write itself (a wait's tail, status's last
line, the log whole, a dirty row, an argv) and by the stop builder to
the echoed tail of a supervisor that wrote no record; the JSON form
keeps the text exact. Reason: the output law says every output is
ASCII, checked by every render test over the whole output, and the
command-line law pass ruled the law stands over the coherence reader's
softening of it to the tool's own words.

Refused: softening the law to the tool's own words; escaping each
character as its code point, such as `U+2022` for a bullet (longer, and
a reader of a tail wants the line's shape, not a code point).

Doubts: a tab in a command's output becomes `?` in the tail, so an
indented compiler message loses its shape there; the JSON form and
`gate log`'s file keep it. (Superseded by the entry "An echoed line keeps
its characters; only a control that breaks a line is folded".)

## 2026-12-17: `ps` leaves its own process out, and its real-port case goes

`ps` reads its own line of the process table (`/proc/self/stat`) first
and leaves that pid out of the listing, which closes the doubt of the
entry "`ps` counts the processes it may not read, and leaves out kernel
threads and processes gone mid-read" (the tool listed itself when run
from inside the checkout); the read failing or the line
not parsing are two `PsError` constructors, exit 6, since a swallowed
read would hide a failure the law says reaches stderr. The suite's real
case for the live-port join is dropped: the port it checked was the
fixture server's, a socket of the suite's own process, which the listing
now leaves out; the join is covered on the fakes (two ports, one held
under two fds), and the own-pid absence is the real case kept.

Refused: an own pid as a `Maybe` that swallows the read (a typed failure
that reaches no stderr); a detached listener in the suite (a listener
program the flake's build sandbox may lack, unprobed).

Doubts: no real kernel table proves the port join in the suite; the ps
build's sandbox transcript (a perl listener on 35043, shown) is the
receipt.

## 2026-12-17: `Gate`, `Gate.Types` and `Render` split by topic at the size limit

The fix pass took `Gate` to 515 lines, `Gate.Types` to 522 and `Render`
to 506 against the 500 limit, and each split by topic rather than by
trimming: `Gate.Failure` holds why a gate command refuses or could not
read, remove or get a file, why the supervisor could not run the
command, the exit function beside each, and the next commands;
`Gate.Internal.Read` holds the record and log paths and the reads every
gate command shares (the record, the supervisor's standing, the log with
its liveness); `Doctor.Render` holds the doctor report's text, the third
per-command renderer, so the entry "The gate stop builders live in
`Render`" is decided as it said a third instance would: the per-command
text moves out beside its command, and `Stop` stays in `Render`.
`count` moved to `Text` beside the other shared helpers.

Refused: trimming haddocks to pass (the reading row's own miss class);
a raised limit.

Doubts: `Gate` re-exports two modules' types, so a reader of a stop
builder looks in `Gate.Types` first; the map lines say where each sum
lives.

Amended 2026-12-17 (the adversarial re-pass): the still-starting guard's
fix took `Gate` to 509, and the signal was right: `Gate` held the one
command that writes the log and the record (`gate run`, the supervisor)
beside the five that read them. The supervisor and its input move to
`Gate.Supervisor`, re-exported by `Gate` so the wiring and the suite
import as before; `Gate` is at 417. Refused again: a raised limit;
trimming the comments the fix added.

## 2026-12-17: The fake World holds empty directories and a landing record

The fake disk gains `directories`, the directories the world holds with
nothing under them, so both listings answer `Right []` for one and
`Left Missing` for a directory that is not there, as the real disk
does, with a parity case for each; `Gate.status` lists `gates/` with
`listEntries`. This closes the doubt of "`Files` lists one level for the
process table" (the fake had no empty directory, so an empty real
directory and a missing one answered differently on it). The detached
reply gains a landing: a file the child writes once the reads of its
path count down, so `launch`'s happy case seeds no record and runs the
poll until the supervisor lands it; the earlier case seeded the record
before the start, so the composition never ran. The suite's flag count
reads the help's flag table alone (a flag then its help after cmdargs'
two-space column), since `gate launch`'s help now spells `--profile`
and `--json` in prose, which the reader counted as a fourth flag.

Refused: a World field per empty directory's listing (one list serves
both); a landing by wall-clock time (the fake has no clock to read).

Doubts: the landing counts reads of its own path, so a test that reads
the record for another reason moves the landing earlier.

## 2026-12-17: The status line is `GateStatusLine`, and the log report `GateLogReport`

The design's gate block (its Haskell declarations) names the per-gate
line of `gate status` `GateStatus`, which is also the `Command`
constructor for `gate status`, and the log's report `GateLog`, also the
`Command` constructor for `gate log`; a module reading both has two
meanings for one word. The line is `GateStatusLine` (as the doctor's
is `DoctorLine`; the whole stays `GateStatusReport`) and the report
`GateLogReport`; the `Command` constructors keep their words, since they
are the command line's. The design is patched after the merge. Beside
it, `NoSuchGate` carries the `NamedGate` (the name and the record path
read), so the stop line's site is the file the command read, not a
second spelling of `gates/<name>.json` in the renderer.

Refused: renaming the `Command` constructors (the command line's words
are read by the dispatch table, and the parse table pins them); a
qualified import at each site (the collision would stay for every new
reader).

Doubts: the JSON keys are unchanged, so the golden files do not show
the rename; a reader of the goldens alone sees the design's name.

## 2026-12-17: A record the tool cannot read, and a file still there after its removal, name `rm -f` as next

The `RecordUnreadable` stop for a record that does not decode, or is of
a version this tool does not read, names `rm -f '<record path>'` as its
next command; the tool itself never removes what it cannot read (the
State law: a file that does not decode stops the command by name, never
silently replaced), so the agent clears it knowingly, and `gate forget`
is not the way through, since it reads the record first. A record the
disk refused to read or write names no next command: its content is not
at fault. The `NotRemoved` next line is `rm -f '<file>'` too. The `-f`:
under GNU rm the last flag wins, so the line holds under an `rm -i`
alias, where a call without a terminal would otherwise swallow the
prompt and fail silently (the owner's shell aliases `rm` so).

Refused: `gate forget` removing an undecodable record (the State law);
a `--force` on `forget` (a second flag for one case, and a removal the
tool cannot read back as its own); `rm` without `-f` (the alias
footgun, seen on the owner's machine).

Doubts: `rm -f` on a path the agent did not read is a removal the tool
asked for by name; the stop line says why first, and the path is the
record's alone.

## 2026-12-17: The waiting rule is settled by a spike

The Waiting rule of `docs/agents/cli.md` (one foreground command with the
harness's timeout at 600000 ms, called again on 4) rests on two probes of
the harness's Bash tool, not on the tool's description of itself. A
program that blocks inside itself for 75 s, run as one foreground command
with the timeout at 600000 ms, returned normally with its output, exit 0;
the same program blocking for 540 s, the example profile's bound, returned
normally the same way, exit 0. The harness's monitor tool was not tried,
since the foreground call held. A hand-typed loop that pauses with the
shell's `sleep` is another thing: a short `sleep` (0.2 s, 3 s) runs; a bare
long one is refused before it starts, with the harness's own text,
"Blocked: standalone sleep 30. To wait for a condition, use Monitor with
an until-loop (e.g. `until <check>; do sleep 2; done`)"; a `sleep` inside
a loop runs. The earlier sentence in `cli.md`, "the harness refuses a
foreground `sleep`", took the tool's description as the fact and was wrong
for the short and the looped cases; this entry carries the probes, and the
rule's sentence stays in `cli.md` without the story.

Refused: the monitor tool as the rule (untried, and a second mechanism for
a wait the foreground call already holds); the `sleep` claim kept as
written (a claim no probe made).

Doubts: the ceiling and the refusal text are the harness's as probed on one
day; a harness that changes either changes this entry.

## 2026-12-17: `--dry-run` and the printing interpreter are for what posts to GitHub

Two lines of `AGENTS.md` said every command that writes has `--dry-run`,
and that a write effect is its own effect so a read-only command cannot
write. The gate commands write locally (the record, the log, their
removal) with no `--dry-run`, and `ps` reads `/proc` over `Files`, the
effect that also writes; neither line held. Both now say what the design
says in its Agent UX section, "anything that posts": `--dry-run` is on
every command that posts to GitHub, and a posting effect is apart from the
reads, so a command that only reads GitHub cannot post; a local effect
(`Files`, `Process`) holds its reads and its writes together. Reason: a
remote write has no transaction and no undo, which is what `--dry-run` and
the read-back guard; a local write is the command's own file, removed by
its sibling command (`gate forget`), and a printing interpreter for it
would double every local effect for a receipt the file itself gives.

Refused: `--dry-run` on the gate commands (a launch that prints what it
would start proves nothing `--help` does not); a local write effect apart
from `Files` (every command that writes a state file would carry two
effects for one disk).

Doubts: a local write that is hard to undo (none today) would argue for a
dry run of its own; the first one engages this entry.

## 2026-12-17: A number read from digits is read as `Integer`, then bounded by `Int`

`readMaybe` at `Int` wraps a number past its range: the line
`EXIT=18446744073709551616` (2^64) read as `EXIT=0`, so a stray line
appended to a log after the supervisor's own `EXIT=` line read as passed
and overrode the record; `EXIT=9223372036854775808` (2^63) read as the
negative `minBound`; a `/proc` entry named `18446744073709551616` read as
pid 0. One reader, `AgentSessionTools.Text.readDecimal`, now reads digits
alone (no sign, no space, no letter) as an unbounded `Integer` and
refuses a number past `Int`'s largest; `parseExitLine` (its own 0 to 255
bound after it), the header's pid in `parseHeaderLine`, the socket
table's inode and the fd link's inode in `Ps.Internal.Proc`, and
`entryPid` read through it. Seen red first: the 2^63 and 2^64 exit lines
and the header pid in `Gate.DecisionsTest`, the 2^64 entry in
`Ps.DecisionsTest`.

Refused: a cap on the digit count (nineteen digits still pass `Int`'s
largest); a `Natural` or `Word64` pid (every consumer compares the pid
with the `Int` the process library and the process table give, and the
bound is the same one).

Doubts: the two reads of the own process-table line in
`AgentSessionTools.Process` (`parseProcessIdentity`: the pid in field 1,
the start ticks in field 22) keep `readMaybe` at `Int`; the kernel
writes that line and no stray hand appends to it, so no test asks for
the bound there; the first that does moves them to `readDecimal`.

## 2026-12-17: The push, the pull request and the merge are the session's on green

The owner's line in `AGENTS.md` loses "every push and pull request (the
owner's word first)": a session pushes its branch, opens a ready pull
request and merges it once the required check is green and the review
table in the body has no blank row, and the owner reads after the fact.
Reason: the owner's ruling at the gate ticket's start, which conceded
the push and placed the burden of the merge on the session; a session
that stops at a push deadlocks when the owner is away, and a push is the
irreversible half (the repository is public and pushed history is never
rewritten), while a merge is one revert commit away.

Refused: a draft pull request (the repository has no code owners file and
the owner is its one reader, so a draft only adds a step); waiting for
the owner's word at each push (the deadlock above); a merge before the
review table is full (a blank row is a skipped duty).

Doubts: the owner's read now comes after the merge, so a shape the owner
would not have chosen can reach master first; the first milestone audit
asks whether sessions merged carefully when nothing watched. The harness
a session runs under may refuse the merge or the push on its own; such a
refusal is held for the owner, never worked around.

## 2026-12-17: The module map goes; a module's header is its map entry

`docs/agents/architecture.md` loses its module map, the block of one
line per module that `ModuleRulesTest` checked both ways (every module
had a line, every line a module), and gains "The map": a module's first
haddock line is its map entry, and the map is a grep over the headers.
`ModuleRulesTest` now checks that every `src` module opens with a header
haddock whose first line is not empty. Reason: seven of the gate ticket's
eight commits edited the map (26, 10, 6, 3, 18, 5 and 4 lines added), and
each map line restated the module's own header; the owner's read of pull
request 1 (2026-12-17) asked whether the file was useful or maintained
noise, and the layers and the rules are what readers are sent to, while
the map was the noise. Before the cut every map line was read against its
module's header, and a header that said less than its line took the
line's facts: thirty-one headers grew by a sentence or a clause, so the
map is cut and what it knew is not. This engages the entry "The module
map lists shipped modules only", whose subject is gone. The flake's file
set for the package keeps `docs/agents`: its comment said the suite read
the map there, but the package's `extra-doc-files` list the docs, and the
build failed without them when the directory was dropped on that
comment's word; the comment now says the real reason.

Refused: keeping the map and generating it into the file at commit time
(a generated file nobody reads is the same noise with a hook); a parser
for the header's wording (that the line names the module's one topic is
a rule for the writer and the reader, not a check).

Doubts: a reader who wants the whole tree at a glance runs the grep
rather than opening a file; a header's first line can drift from the
module as a map line could, and only a reader catches it. A header that
took its map line's facts runs long (the longest, `AgentSessionTools.Gate`,
is 26 lines); the first line is still the entry, the rest is the module's
own doc.

## 2026-12-17: An echoed line keeps its characters; only a control that breaks a line is folded

`Text.plainText` replaces `plainAscii`: a line the tool echoes but did
not write (a wait's tail, status's last line, the log whole, a dirty
row, an argv, the tail in the stop line of a supervisor that wrote no
record) keeps every printable character, ASCII or not, and the tab;
every other control (`Data.Char.isControl`, which base's documentation
describes as the non-printing characters of the Latin-1 subset: C0,
DEL and the C1 controls), the line separator (U+2028) and the paragraph
separator (U+2029) become `?`, since each breaks or hides a line. The
newline is folded too; the log, the one echo that is many lines, is
folded line by line, so its own newlines stay. A path the tool prints
(the checkout root, a log's path) is echoed text and is folded the same
way. `decodeLenient` stays, so an invalid UTF-8 byte is U+FFFD, printable,
and passes. The tool's own words stay ASCII; the render tests assert it
over the verdict line (`assertVerdictAscii`) where an echoed line
follows, the help text's assertion as it was; the stop lines' own words
are asserted ASCII and an echoed tail kept. Seen red first: a tab, a
bullet and an accented letter through a tail, a last line, a log, a dirty
row and an argv. Reason: the entry "Echoed output is folded onto
printable ASCII in the text form" rested on the output law's "every
output is ASCII", a law inherited from the owner's terminal rule, which
the owner's read of pull request 1 (2026-12-17) set aside: the reader of
this output is an agent, and the ASCII rule is the tool's own choice for
its own words (deterministic, grep-able). That entry's doubt (an indented
compiler message loses its shape in a wait's tail) was the cost, and a
non-ASCII path read as a row of `?`. This supersedes that entry.

Refused: escaping each character as its code point, as before (longer,
and a reader of a tail wants the line's shape); folding U+FFFD (it is
the one honest mark of a byte the decoder could not read); folding the
tab (the shape of an indented message is what the tail is for).

Doubts: a terminal that lacks a glyph shows a fallback; not the tool's
concern. A bidirectional format character (U+202E) is not a control and
passes, so a line can read reversed; the JSON form shows it exact. A CRLF
log shows `?` at each line's end, and an ANSI colour sequence shows its
escape as `?` and keeps the letters after it; both are the rule as
written, and the JSON form is exact.

## 2026-12-17: A usage page for gate and ps shows one real session beside the help

`docs/use/gate-and-ps.md` shows one session start to end (a launch, ps
while the command runs, status while it runs, a wait that hits its bound,
a wait to the end, status, log, forget, ps again), pasted from a run in a
sandbox with each command's exit on the line after its output; then the
three rules a session needs under the harness's 600 s tool timeout; then
where the files are. The README's gate, ps and doctor lines link to its
sections, `gate --help` names the typical use and `ps --help` says when
to run it. Reason: a consuming agent met the gate commands through the
README's five lines and `gate --help`'s 55 lines, which are the contract
(every exit, every state file) and show no run; the owner's read of pull
request 1 (2026-12-17) asked whether the introduction keeps a consumer
out of the source, and it did not. The page carries the version and the
date its outputs came from, and uses three placeholders, named once at
its top, for the sandbox's paths.

Refused: more help text (the help is the contract, read whole on every
call; a run belongs beside it, not in it); the run in the README (the
README is for people and stays short); a page under `docs/agents/`
(those files are law for a session changing the tool; this one is for a
session using it, and the Read-first table sends no change there).

Doubts: pasted output ages with the tool, and nothing checks the page
against a fresh run; the version and the date on the page say how old
it is, and a change to a gate or ps report's text is the signal to run
the sandbox again.

## 2026-12-17: A close has a time table, a reader files its own report, a parse names its library, and a run gets its own session

Four lines join the run conduct in `AGENTS.md`. The close checklist
gains the time table: from the session's transcript, one row per stage
with its wall time and one named change for the next ticket under it,
kept with the run notes; a close without it is not a close. The review
table gains the rule that a reader or a builder writes its whole report
to a file of its own and returns at most twenty lines, which the asking
session reads in place of the report, opening the file only when it must
decide what to do with a finding and the twenty lines do not say enough.
The design laws gain the library line: every parse or decode in the
ticket's block names the library that owns it, with that library's edge
cases read, before a hand-written one is allowed, and "no library does
this" gets the dependency read as its receipt. The session process table
gains the row "one run per session": a session runs one ticket's work
from pickup to Done or to a handoff, then ends, and the next pickup is a
new session. Reason: the gate ticket's run took 6 h 23 min from session
start to the pull request green, of which the build lanes (the builders'
builds) took 2 h 12 min and the review round with its three serial fix
lanes (the builders' passes over the findings) and the re-pass (the
second review pass) about
3 h 50 min, with two compactions and about thirty reader and lane reports
read whole into the asking session's context; the owner's read of pull
request 1 (2026-12-17) asked whether a loop exists for the slow parts and
for the context growth, and none did, while the run's log had the data
unread. The same read asked why the next run had not started in a new
session; the table's "short-lived, independent" line implied it without
stopping it. The library line's example is `Data.Text.Read.decimal`,
which at `Int` reads 2^64 as 0 and 2^63 as the negative bound (run in
the dev shell on text-2.1.4, whose haddock for `decimal` says that for
fixed-width integer types it does not attempt to detect overflow, so a
sufficiently long input may give incorrect results); `Text.readDecimal`,
the hand parse to `Integer` with a bound check, was the first hand parse
the line allowed: the library was read for that edge and refused. The
gate ticket's run notes, outside the tree, hold the first time table; the
next ticket's close fills the second.

Refused: a per-stage time budget that stops a run (the table informs
the next ticket; it does not police this one); a reader's report in the
pull request body (the body is the process receipt, not the archive);
a session that carries several tickets while its context holds (the
proof that the durable homes are enough is the point of ending).

Doubts: a distillate of twenty lines can hide what the asking session
needed; the file is one read away. A session that ends at a handoff
leaves the next pickup with only the record, which is both the point
and the risk.

## 2026-12-17: A handoff is a label on an In Progress ticket, not a move back to Ready

The pickup-and-claim row said a session that stops before Done moves the
ticket back to Ready. Reason: the tracker has three jobs between sessions
that never meet: ownership (which ticket a session may take), order (which
comes first) and truth (what the board says about the work). Ready says
unstarted, and a handed-off ticket has a branch with commits; In Progress
says held, and a handed-off ticket is free. Neither state says both
"started" and "available". The label `Handed off` on an In Progress ticket
says both: the state stays true to the work, the label says a session may
take it, the pickup filters on the label with the list call it already
makes and removes it at pickup, and the handoff comment carries what
landed, the branch and what is next. The project's rule in the tracker and
the first entry of this file say the same; the first entry's line was
rewritten in place, as its own opening allows. The pickup takes the
earliest handoff first, since it has waited longest, and the other tickets
its comment names with it, since one branch carries them.

Refused: a workflow state for the handoff (the cleanest form, since a
state is both ownership and truth; this team's states are synced from a
parent team, and a new state would mean turning that sync off for the
whole team, for a benefit inside this project alone); a fixed first word
in the handoff comment as the signal (a comment is not a field the
tracker filters on, so every pickup would read every comment of every In
Progress ticket); Ready as the only intake with the handoff comment as
the tiebreak (the board would show started work as unstarted).

Doubts: a label comes off by hand and no check reads it, so a session
that forgets the label leaves a ticket held until the owner's read; the
first handoff under this rule (four tickets, one branch) is the only
receipt so far.

## 2026-12-17: The first milestone audit, one ticket late

The first milestone, the spike and the core (four tickets: the shaping of
the project from the census, the repository, the extraction spike, the
core), closed when the core went Done on 2026-12-16 at 22:03 EST, with its
push and the first green CI run. The per-ticket close ran there (the
core's close comment holds the review table, the census and the debt);
the audit did not, because nothing in the per-ticket close read whether
that close was the milestone's. This entry is that audit, written by the
session that took the owner's-read follow-ups to the first command ticket
of the next milestone, one ticket late. The loop that catches the class is
the close checklist's milestone item (the closing ticket's milestone
progress, read in the tracker at every ticket close), seen firing on the
miss before the fix: the tracker's first milestone read 100% with no audit
entry in this log. The audit's span is the four tickets' receipts; the gate
ticket's pull request, the next milestone's first, is named apart where
it adds a point. The evidence with its receipts is in the run notes,
outside the tree.

The numbers, measured on the follow-ups branch on 2026-12-17 at 18:38 EST,
with the review round's fix commits and the re-pass's fixes in the tree
(first measured at 17:01 EST, before them; the milestone's own tree is
named where it differs), each budget's reason below the table:

| measure | now | earlier (its time in the cell) | budget |
| --- | --- | --- | --- |
| modules in `src` | 62 | 46 at the milestone close | none: a signal |
| the largest module, `GitHub.Internal.Http`, the request layer | 499 lines | 496 at the limit's last measurement | 500, the size limit |
| the median module | 156.5 lines (the middle two of 62: 155 and 158) | 155 over 45 modules, at the limit's last measurement | none: a signal |
| fan-in past 10 | nine modules | - | 10, printed for review, never failed |
| command words | 15 | - | 31 |
| flags | 3 | - | 16 |
| lines of `AGENTS.md` | 632 (592 after the four follow-ups, 602 with the handoff rule and the checklist items, 624 after the review round's fix commits) | 545 at the milestone close (455 at the first docs commit, 567 at the gate ticket's merge) | 650, set here |
| rows of the review table | 11 | 11, unchanged since the first docs commit | 11, set here |
| lines of `docs/agents/`, the four topic files | 546 (532 before the review round's fix commits, 543 after them) | 514 at the milestone close (394 at the first docs commit, 580 at the gate ticket's merge; the map's cut took 53 lines off `architecture.md`) | 650 for the four together, set here |
| the decisions log | 2267 lines, 93 entries, this entry included | - | none on its lines |

The 500, 10, 31 and 16 are the named constants in `ModuleRulesTest`, each
with its reason there. The decisions log's measures are entries per pull
request (17 at the first docs commit, 36 in the rest of the core ticket,
34 in the gate ticket's pull request) and whether an entry that supersedes
another names it, as the fold's entry does. The request layer is one line
under the limit, so the second line added to it splits it by topic: the
rule working as written, not a finding. Fan-in past 10 is printed by
`ModuleRulesTest` and fails nothing: nine modules (the shared GitHub types
at 32 importers outside their tree, the process effect 24, the text
helpers 21, the files effect 17, the exit sum 14, the git effect 14, the
profile 14, the command-line types 12, the gate types 11); the limit's
haddock, at the 17:01 measurement, named the widest as 22, a figure from
before the gate ticket, while the shared GitHub types stood at 32: the
haddock was stale, not the limit broken, and it names 32 since the fix
commits. The 650 for `AGENTS.md`: the file is read whole at every
session's start and by one law reader at every close; 650 was set at the
17:01 measurement (597 lines) to hold two more pull requests at the 22
and 30 lines the two since the first build had added; this change alone
then added 65 (567 at the gate ticket's merge to 632), so from 632 the
650 holds 18 lines and the next change crosses it. The budget stays at
650, not raised to fit: crossing it asks the question it exists to ask,
whether a section (the Words list, the Layout) moves to a topic file; a
signal for the next audit's reader, not a target. The
11 for the review table: a row is a fresh reader at every close, the gate
ticket's close spent 3 h 50 of its 6 h 23 in the review and fix stages,
and a twelfth row retires or mechanizes one, as a command word past its
budget retires or merges one. The 650 for the four topic files together:
the same reason as `AGENTS.md`'s (each is one law reader's whole read);
from 546 it holds 104. No line budget for the decisions log: it is
append-only and read by heading, so a line budget on it would be a target
to trim history. The close checklist's wording follows in this change.

Per review row, across the receipts of the window: two of the four tickets
carry a receipt table (the spike's close comment and the core's); the
shaping and repository tickets closed before this file existed and carry
none. Every one of the eleven rows fired at least once. Five fired in both
receipts (the law pass 17 and 65 findings; readability 23 and 149;
adversarial 12 and 13; coherence 22 and 31; the miss loop 1 and 4). Three
read 0 at the spike, a discovery ticket with no shipped code, and fired at
the core (the shape check 11, test honesty 4, the coinage report 22).
Decided scope ran without a count at the spike and found 13 at the core;
architecture conformance found 13 at the spike and ran without a count at
the core; compile the samples compiled the client's modules at the spike
(61 of 62, not design samples) and was skipped at the core with its
reason. The gate ticket's pull request, apart: nine rows with counts, the
compile skipped with its reason, the miss loop row reading that no miss
reached reality. No row never fired, so none is retired; no row's count
is a pass or a fail, so none becomes a check yet; two windows decide
that, not one. Two cells read "ran" with no number, which the audit
cannot count: from this change a cell states a count or a skip with its
reason (the review table's paragraph).

Observed misses by class in the window: by the three reality sensors,
zero (four CI runs, all green; no revert commit; no ticket left Done).
Named in the receipts and fixed with a loop: five classes, each observed
once. A hook's rule guarded on any nix shell instead of the tool's own
(the refused first push; the loop: the dev shell exports a mark the hook
checks). A dev-shell hook with a side effect on the directory it was run
from (a hooks path written into another checkout; the loop: the hook
guards on the tool's own files). A flake-evaluating command run before its
file was staged, with a pipe masking the exit (the loop: the add before
the shell, the pipe's failure flag, the exit echoed). A lazy read under a
catch raising after the child's exit (the loop: the suite run ten times
with its log kept as the evidence; the suite on one thread, with its
reason in the suite's main). An inherited name not
run through the plain-words check (the loop: the coinage row's sentence).
One miss named with no loop: the spike's compile failing on two packages
exporting one module name (no shipped code). One in the run notes only: a
module cut done by script against the editing-tools law (its loop is a
note in the owner's store, outside this tree). "Seen firing first" is
stated for four of the five loops and not for the hooks-path guard: a gap
in that receipt.

Close work against ticket work, in wall minutes between the run notes'
own stamps (no record counts turns; the checklist's word changes to wall
time in this change): the shaping ticket 8 of close against 92 of ticket
work, and 141 more waiting on the owner's rulings; the spike 23 against
21; the core 194 against 268 (the fix lane 94 of the 194). The gate
ticket, apart: 235 against 148, then 401 waiting on the owner's merge
word. The close is two fifths of a build run at the core and three fifths
at the gate ticket; the time table, law since the follow-ups, is the
finer sensor, and the next audit reads the tables.

The doubts routed to this audit, answered:

- "Whether sessions do the costly parts (the receipts, the census, the
  audit) when nothing watches." The receipts: yes, at the spike, the core
  and the gate ticket, whose round, three fix lanes, re-pass and pull
  request body with its eleven rows all landed with the owner away. The
  census: yes, at all three. The audit: no, missed at the milestone's
  close, with the owner as present or absent as for the rest; so the no
  is for want of a trigger on the path the session walks, not for want of
  a watcher. The first entry's doubt is answered in place.
- "A budget set at the first audit is set by the session that just grew
  the docs." Realized: the session writing this audit is the one that
  added this entry, the handoff rule's entry and the checklist's
  milestone item; the next audit reads the budgets above as signals.
- "A finding left for the design can wait past the audit that would act
  on it." Of the readability pass's eight findings left for the design:
  - two: taken by the errors-law entry;
  - two: taken here (the four names for a ticket's design text become two,
    the ticket's block and the design document's section, at the design
    law's "Checked by" line and the compile row);
  - one: moot (the git-and-gates "Checked by" line already names review,
    which covers the conduct half);
  - three: stand (the owner's line's wording, since changed for another
    reason; "talks past"; "a miss of its own class").

  The question whether every ticket is re-read at every close is left as
  written until a time table shows what the re-read costs (the two closes
  so far re-read 20 and 21 tickets).
- "Whether sessions merged carefully when nothing watched." No data
  point: the one merge waited on the owner's word, after his skim. The
  next audit asks again.

Debt swept: no test marked expected to fail; the test tree's long lines
are grandfathered by file with their ticket; one TODO, the GitHub types
becoming their own package at a second consumer, introduced inside this
milestone with its trigger named in the entry on the module tree's name,
swept and kept.

Refused: an audit left for a fresh session (the loop would wait another
milestone, and the evidence was one read away); a budget on the decisions
log's lines (above); mechanizing or retiring a review row on one window's
two receipts; counting the shaping and repository tickets as receipt gaps
(the table did not exist when they closed).

Doubts: one window of two receipts is thin for the per-row rule; the
numbers are the follow-ups branch's, not the milestone's tree's, and the
deltas since are named above where known; a budget set by the session
that grew the docs is the budgets entry's own doubt, realized here. The
time tables are posted in the ticket's close comment from this change on:
this audit had to read the time data off one machine's run notes, and the
close comment is the home the next audit can reach.

## 2026-12-18: The conversation read is a second operation of the activity effect, over the one query

`threads` reads GitHub through `GetConversation`, a second operation of
the `Activity` effect over the same query text as `GetActivity`. The
conversation read sets the query so:

- the comments, the reviews and the review threads are on the first
  page;
- the timeline's and the checks' `@include(if:)` flags are false;
- every comment is read, with no window cut;
- each connection is paged on its own cursor, as the activity read pages
  it;
- `$since` is `null`.

`$since` is nullable now (`DateTime`, no longer `DateTime!`). Three
vendor facts let it be: `since` is a nullable argument of
`timelineItems` (the GraphQL reference's `PullRequest` object); a field
under `@include(if: false)` is absent from the reply (the GraphQL spec,
Directives); a declared variable that a field of the document names is
used whether or not the field is included (the spec's All Variables Used
rule). `activityVariables` takes which read a request serves
(`ActivityRead`: `WholeActivity` with its window, or `ConversationOnly`)
beside the page.

`Conversation` lives in `GitHub.Activity` beside `PullActivity`. Its
comments are oldest first by creation: the query yields them newest
first by update time, for the window cut, and `conversationOf` sorts
them; the fake answers through the same function. The sort is stable, so
comments created in the same second keep the query's order (base's
haddock for `Data.List.sortOn`: "keeping duplicates in the order they
appeared in the input"). Its reviews and its threads are sorted the same
way, the reviews by their submission time and the threads by their root
comment's creation time: GitHub's `reviews` and `reviewThreads`
connections take no `orderBy` (the GraphQL reference's `PullRequest`
object, the two fields' arguments: `reviews` takes `after`, `before`,
`first`, `last`, `states` and `author`; `reviewThreads` takes `after`,
`before`, `first` and `last`) and no page states their order (the live
reads of 2026-12-18 came back ascending), so the order is the function's
guarantee, not an assumption about the vendor.

The conversation reply's decoder is a new module,
`GitHub.Internal.Wire.Conversation`, composed from the exported
per-connection page decoders of `Wire.Activity`, each reading its own
connection from the one pull request object of the reply. The
conversation read is its own topic, so it has its own module; what
prompted a look at `Wire.Activity`'s topics was its size, 461 lines
against the 500-line limit, a signal for a reader and never a target.

Reason: the design's Commands table, its requests cell for `threads`, is
one request per 100 threads, reviews or comments, and the query text,
the per-connection decoders and the flags were already the shared piece.
The cost of a request has a live receipt: one request costs one
rate-limit point, read 2026-12-18 through `rateLimit { cost }` added to
a probe copy of the query (the shipped query carries no `rateLimit`
field) on three pull requests (a public repository's pull request 2 and
two of the owner's), the same for the whole-activity read;
the REST `rate_limit` counter lags across two reset buckets, so a
before/after delta on it reads flat.

Refused: `getActivity` with a sentinel `since` (`UTCTime` has no
`Bounded` instance, so a sentinel is a hand-picked date, a precondition
every caller checks and the callee should own; and the timeline and the
checks ride along, a second page each on a pull request with 143
timeline items and 109 rollup contexts, the counts `getActivityRequests`'
haddock records, against the requests cell); a separate effect or a
second query text (a second copy of the shared piece: the text, the
decoders and the flags).

Doubts: the conversation reply still carries the pull request's own
fields, which its decoder ignores; a reader of the fixture may take them
for read values. A thread of more than 100 comments is refused by name
under this read as under the activity read.

## 2026-12-18: `apiFailureExit` maps `NotFound` to a usage error and every other failure to unreachable

`threads` is the first command that hands an `ApiFailure` to the wiring,
so the failure gets its exit function beside its type, `apiFailureExit`
in `GitHub.Failure` (the helper that knows the constructors lives beside
the type): `NotFound` is a usage error (exit 2), every other constructor
unreachable (exit 6), each constructor named, so a tenth constructor
stops the build. Reason: a
`NOT_FOUND` re-tagged to the pull request's path means the number names
no pull request of the profile's repository, and the call is what the
agent changes; a challenged token, a rate limit, a server error or an
undecodable reply are calls the tool could not make, and the stop line
says what to do where the line has a step (doctor for `Challenged`, the
wait for `RateLimited`; for `Undecodable`, `UnexpectedStatus`,
`PagingBroken` and `GraphQLErrors` the line names the failure alone, and
the exit-6 row of `docs/agents/cli.md`, `doctor` then retry, is the
move). `threadsErrorExit` ranges over it; `threadsExit` is `Done`
whatever the report holds, so `threadsExitHelp` lists exit 0 alone
(every command can return 2 and 6).

Exit 2's row in `docs/agents/cli.md` and the `UsageError` haddock in
`Exit.hs` read "usage or profile error; nothing ran" before this
mapping, and a `NotFound` arrives after one request ran. Both now read
"the call or the profile is what to fix: a usage or profile error, or a
call naming a pull request GitHub does not have; a read may have run,
nothing was written". The code keeps its one meaning (the agent fixes
the call or the profile), and the claim about what ran is the true one.

Refused: a per-command mapping inside `Threads` (every GitHub-reading
command would copy it); `NotFound` as unreachable (the tool reached
GitHub, and GitHub answered).

Doubts: a `NotFound` can also mean the token cannot see a private
repository. GitHub's REST troubleshooting page says so, under "`404 Not
Found` for an existing resource": "If you make a request to access a
private resource and your request isn't properly authenticated, you will
receive a 404 Not Found response. GitHub uses a 404 Not Found response
instead of a 403 Forbidden response to avoid confirming the existence of
private repositories."
(<https://docs.github.com/en/rest/using-the-rest-api/troubleshooting-the-rest-api>).
That the GraphQL `NOT_FOUND` this read gets follows the same rule is
unverified: no page read says it. The stop line names the path, and
`doctor` is one command away.

## 2026-12-18: The threads report reuses the activity's element types

`ThreadsReport` holds `[ReviewThread]`, `[Review]` and `[Comment]` of
`GitHub.Activity`; the ticket's block declared `Thread` (a root and its
replies), `ReviewBody` and a `Comment` of its own, and none is minted.
Reason: `ReviewThread.comments` already holds the root first then every
reply, the thread's last reply last; `Review` is the block's `ReviewBody`
plus `url`; the block's `Comment` is the tree's. One source, and the
abstraction exists at its first instance already: a second type for the
same thing would be a copy. The ticket's own line is the rule in force:
"shared types as declared in `AgentSessionTools.GitHub.Types`,
`.Failure`, `.Pull` & `.Checks` (the core ticket; the tree is `GitHub.*`,
not `Forge.*`)". The design document's threads block is patched at the
close to the shipped shapes.

The report's list of threads is the field `reviewThreads`, the
activity's own name for it, so one name serves the type `ReviewThread`,
the conversation and the report. The block's error constructor
`ThreadsRead` is `ConversationUnread` in the tree, since every sibling
error constructor names the failure (`ScanGitFailed`, `OwnLineUnread`);
the design is patched at the close.

Refused: the block's types as a public second copy over the activity's
(two names for one thing, and a conversion that can drift).

Doubts: a consumer that wants the root apart from the replies splits the
`NonEmpty` itself; the first such consumer names a helper beside
`ReviewThread`.

## 2026-12-18: A body's lines are split on the newline, a carriage return before it dropped

The text form of `threads` prints a comment's or a review's body as its
lines, each indented under its author line and each through the
echoed-text fold. The body is split on `\n`, and a `\r` ending a line is
dropped before the fold. Reason: many bodies arrive with a `\r` before
each `\n`, and the fold shows a `\r` as `?`, so every line of such a body
would end in `?`; the `\r` before a newline is the line end's own and
carries nothing. The receipt: of GitHub's own CLI repository's last 100
issue comments, read 2026-12-18 through
`gh api repos/cli/cli/issues/comments?per_page=100`, 54 carry a `\r`
before a `\n` (33 of its last 100 review comments do); the owner's own
comments on another repository carried none, since his client sends `\n`
alone, so the `\r` is the writing client's, not GitHub's. A `\r`
elsewhere in a line still folds to `?`, as the fold's entry says, and the
JSON form keeps every body exact.

The author line's time in the same text form has a fixed width: it is
printed as whole seconds through `formatTime` (`%Y-%m-%dT%H:%M:%SZ`),
since `iso8601Show`'s width follows the value's fraction of a second, and
a fraction on one line would widen it alone. GitHub sends whole seconds
(every timestamp in the fixtures and in the live reads of 2026-12-18), so
the dropped fraction loses nothing, and the author lines keep one column.

Refused: folding the whole body as one echoed line (a body is many lines,
and its shape is what the reader wants); dropping every `\r` (one inside
a line is a control that hides text, which the fold exists to show).

Doubts: a body ending in `\r\r\n` keeps one `\r`, folded to `?`; none has
been seen.

Amended 2026-12-19 (review round 1): the watch's text form cuts a body
to 400 characters after the line ends are stripped (`\r\n` to `\n`), so
a cut never lands on a line end's carriage return and prints `?...`;
`...` is appended to the cut text before the split into lines, and a
body of exactly 400 prints whole.

## 2026-12-18: A flag may narrow a report to the items that still need the agent's action

`threads --unresolved` prints only the threads not marked resolved, and
the flag rule in `docs/agents/cli.md` admits it as the one exception to
"no flag reshapes output": a flag may narrow a report to the items that
still need the agent's action; it never adds, removes or reshapes a
field; the flag budget keeps such flags scarce. Reason: the text form
cannot be filtered downstream, and the narrowed set is the command's own
question: which threads still need the agent's answer is why the command
exists, and a re-check after a fix pass reads the unresolved threads
whole. The ticket's block and the design's threads section carry the
flag, and the law the ticket cites (review comments are pulled as whole
threads with their resolved state, the owner's ruling of 2026-11-24) is
what the flag serves in one call: the threads that still need an answer,
whole, with their state.

Refused: dropping the flag for `--json | jq` (`jq` cannot help a reader of
the text form, and the unresolved set is one call's question by the law
the ticket cites).

Doubts: every later selection flag will cite this entry; the budget is
the bound, and a flag that selects by a field with no "still needs the
agent's action" reading is not this exception.

## 2026-12-18: The activity query lives in its own Internal module

`GitHub.Effect.Activity` exported its "The query" section (the text, the
connections, the read kind, the pages and the variables) for
`ActivityTest` alone; the module stood at 459 lines against the 500
limit, and the checks read adds a third operation to it. The section is
now `GitHub.Internal.Activity.Query`, under the existing GitHub Internal
fence; `Effect.Activity` keeps the effect, the interpreters and the
request constants. Reason: a shared piece whose only outside consumer is
tests is Internal (`docs/agents/architecture.md`, Module rules), and a
pure decision lives in a module named for what it decides.

Refused: the section left exported with the module split some other
way (the fence rule, not the size, is the reason); a `Query` module
outside the Internal tree (the suite is its only outside consumer).

Doubts: the test that reads the variables sits under
`AgentSessionTools.GitHub`, so the fence admits it; a test elsewhere
would not reach the query.

## 2026-12-18: The scan renderer and the stop builders move out of `Render`

`Scan.Render` holds `renderScan`, as `Ps.Render` holds `renderPs`, and
`Render.Stop` holds `Stop`, `renderStop` and the eleven stop builders
`Render` held; `Render` composes the per-command renderers and
re-exports the stops, so the wiring imports one module as before.
Reason: `Render` stood at 469 lines and the checks commands add three
renderers and four stop builders; the entry "The gate stop builders live
in `Render`" kept `Stop` there for want of a third instance, and the
checks are that instance. This decides that entry as it said a later
command would. `usageStop` moves with the others, so the Cli fence in
`.hlint.yaml` admits `AgentSessionTools.Render.Stop` in place of
`AgentSessionTools.Render`; `docs/agents/architecture.md` names it. The
checks' four builders join as `Render.Stop.Checks`, a sibling that
imports `Render.Stop` for `Stop` and the two helpers the GitHub
commands share (`apiReadStop`, `stateStop`): with them inside,
`Render.Stop` measured 538 lines against the 500 limit, and a command's
stops are one topic.

Refused: the checks' stop builders in `Checks.Render` with `Stop` still
in `Render` (a cycle: `Render` composes `Checks.Render`); `usageStop`
left behind in `Render` to spare the fence (one builder in another
module than its siblings); the checks' builders inside `Render.Stop`
past the limit (a number read as a target).

Doubts: a reader who expects every command's stops beside its report
renderers looks in `<Command>.Render` first; the map lines say where
they are.

Amended 2026-12-18 (review round 1): the shared helper is `gitHubStop`,
a read or a write of GitHub that failed, since `apiReadStop` named a
read alone while the rerun's write failure went through it; `threadsStop`
builds on it too, in place of its own case over the same failures.

## 2026-12-18: The request layer splits: `Http.Request` holds the request, `Http` the reads and writes over it

`GitHub.Internal.Http` stood at 499 lines against the 500 limit and the
checks need two more primitives (an empty-bodied post, a redirect read).
`GitHub.Internal.Http.Request` now holds the client, what a request is,
its turn, the send (and `sendBare`, the one send without the token) and
`fetch` with its retries; `Http` keeps the reads and writes over it (one
object, a paged listing, a post, a patch, a GraphQL document, a
connection) and re-exports the client. Reason: the precedent, "`Gate`,
`Gate.Types` and `Render` split by topic at the size limit"; the request
and the reads and writes over it are two topics.

Refused: the GraphQL surface cut out instead (its functions need
`fetch`, `Outgoing` and `requestUri`, so the cut would export the
request's internals to a sibling); a raised limit.

Doubts: `fetchWith` takes a classifier so one read can let a 302
through; a second caller of it would argue for a request-kind field
instead.

## 2026-12-18: The checks read is a third operation of the activity effect, over the one query

`checks status` reads GitHub through `GetChecks`, a third operation of
the `Activity` effect over the same query text, with the checks' flag
alone true and `since` null, the checks connection paged on its own
cursor as today; `HeadChecks` (the head, the base, the mergeable state,
the checks) lives in `GitHub.Activity` beside `Conversation`, and the
reply's decoder in `GitHub.Internal.Wire.Checks` composes
`decodePullFacts` and `decodeChecksPage` of `Wire.Activity`. Reason: the
conversation read refuted the window sentinel already (the entry "The
conversation read is a second operation of the activity effect, over
the one query"); a REST read of the head's check runs and statuses
carries no required flag (the REST check-runs page,
docs.github.com/en/rest/checks/runs, lists no such field), and
`isRequired(pullRequestNumber:)` is GraphQL's alone (the GraphQL
reference's `CheckRun.isRequired`,
docs.github.com/en/graphql/reference/checks), while the required flag is
the law this command enforces. The cost: one query of the checks alone
cost 1 point at a node count of 101 (read 2026-12-18 with `rateLimit {
cost nodeCount }` on a rollup of 86 contexts).

Refused: `getActivity` with a window (four connections ride along); a
REST read (no required flag).

Doubts: a rollup past 100 contexts pages once more; none past 91 was
seen in the live reads, and the parity case does not page it.

## 2026-12-18: `bucketOf` lives beside `Bucket`, and a red check is Fail or Cancel

`bucketOf :: CheckFacts -> Bucket` and `isRed :: Bucket -> Bool` live in
`GitHub.Checks` beside `Bucket`; the ticket's `Checks.Internal.Bucket`
module is not minted. The mapping is the `Bucket` haddock's own (gh
v2.74.2, `aggregate.go`), checked live: gh's buckets on 86 contexts
matched it. Reason: a helper over one type's constructors lives beside
the type even when it decides (`docs/agents/architecture.md`, Module
rules). A red check is Fail or Cancel: a cancelled job is red (the
design's Problem section), which `gh pr checks` counts as neither red
nor pending.

Refused: the ticket's Internal module (a module for one function that
the precedence clause places elsewhere).

Doubts: `bucketOfProgress` sits beside it for the jobs' and steps'
progress, which carry no `CheckFacts`.

Amended 2026-12-19 (review round 2): `allPass :: [Bucket] -> Bool`
joins `bucketOf` and `isRed` beside `Bucket`: the green rule over a set
of required checks (at least one, none Pending, none red; a Skipping
check does not block a merge), which `statusVerdict`'s green clause and
the watch wake's `allPassing` both read, where the wake had restated
the verdict's rule in its own words. Reason: one rule in two spellings
drifts. The module then stood at 505 lines against the 500 limit and
split by topic, as `Gate` did: the names and ids (the check and job
names with their two conversions, the job, run and workflow ids, the
attempt, the step name) are `GitHub.Checks.Names`, re-exported by
`GitHub.Checks`, so every importer reads as before. Refused: a trimmed
haddock to pass the limit (the reading row's own miss class).

## 2026-12-18: The workflow runs are their own read effect, and the REST spellings ride the shared enums

`GitHub.Effect.Runs` holds five reads: a job, its log, a run, a run's
latest jobs (paged) and a workflow's newest completed runs on a branch
(one page, bounded, pushes alone); the records are `GitHub.Runs`, the
decoders `GitHub.Internal.Wire.Runs`. The REST `status` and `conclusion`
decode into the tree's `CheckStatus` and `CheckConclusion` through
lowercase spellings (`checkStatusRestName`, `checkConclusionRestName`)
and `progressOf`, so one enum carries the vendor's values in both
spellings. REST lists seven conclusions (`success, failure, neutral,
cancelled, skipped, timed_out, action_required`, "Get a job for a
workflow run"); `startup_failure` and `stale` are GraphQL's alone, and
the REST spelling function is total over the enum, so its parser accepts
the two REST never sends, which is harmless. `Runner.name` is a `Maybe`:
`runner_name` is null for a job no machine took (read live on a skipped
job and on one cancelled before a runner took it). Reason: the design's
block names the jobs API fields; a second enum for the REST spellings
would be a copy.

Refused: a REST enum beside the GraphQL one (two names for one value);
`listWorkflowRuns` walked to its end (`total_count` is capped at 2500,
read live on two workflows, and the command wants the newest few).

Doubts: a step's `number` skips where hidden steps are left out; it is
kept as given and never used as an index.

Amended 2026-12-18 (review round 1): `Step.number`, `Job.workflowName`,
`WorkflowRun.headBranch` and `WorkflowRun.headSha` are not decoded:
nothing reads them, and the wire layer's own rule is that a field the
tool does not use is ignored. The doubt above is then moot.

## 2026-12-18: A job's log is a redirect to GitHub's storage, fetched without the token

`GET .../actions/jobs/{id}/logs` answers 302 with a `Location` on a
storage host whose query carries the storage's own credential ("Download
job logs for a workflow run": "Gets a redirect URL to download a plain
text file of logs"). `getRedirectedBody` in `Http` reads the `Location`
itself through `classifyRedirect` (a 302 with a `Location` is the
redirect expected; every other reply sorts as any read's) and fetches it
through `sendBare`: the User-Agent alone, no Authorization header, no
redirect followed, no retry. The storage's 404 is `Right Nothing` (a job
no machine took: skipped, or cancelled before a runner took it, read
live), a 2xx the body, any other status `UnexpectedStatus`. The 302 is
one counted request; the download moves no rate-limit counter (read
live: `x-ratelimit-used` rose across the 302 and not across the
download). The download is immediate: the link lived 10 minutes live
against the page's "expires after 1 minute". The download is not
logged: no plain request is, and the URL's query is a credential.

Refused: following the redirect through req (the token would reach the
storage host); `classify` gaining a 302 clause (every other read keeps
`UnexpectedStatus 302`); a log event for the download (its URL is a
credential; the host alone says little).

Doubts: a started job that was cancelled has a log ending `##[error]The
operation was canceled.` (read live), so "a cancelled job has no log"
holds for never-started jobs alone; the design's block is patched at
the close.

Amended 2026-12-18 (the review's fix pass):

- The storage host's reply is sorted by `classifyStorage` in
  `Http.Status`, a pure classifier beside `classify` and
  `classifyRedirect`: a 404 is `Nothing` (nothing stored), a 2xx the
  body, any other status `DownloadFailed status`, a new `ApiFailure`
  constructor ("the storage host answered this status for a download"),
  exit `Unreachable`, its line "the download from GitHub's storage failed
  with status N; retry later". The block's `UnexpectedStatus` for the
  storage's other statuses is replaced, so the stop line says the
  download failed, as this entry promised.
- The vetted reference for the bare download, named in
  `GitHub.HttpTest`'s redirects group: gh's own download of a job log,
  whose redirect Go's `net/http` client follows without forwarding the
  Authorization header to another host; the project's own probe found
  the download byte-identical with and without the token.

## 2026-12-18: The job rerun is its own write effect, posted with no body to decode

`GitHub.Effect.RunWrites` holds `RerunJob` (`POST
.../actions/jobs/{id}/rerun` with an empty object), apart from the reads,
with three interpreters: GitHub's through `postEmpty` (the 201 carries
no body, "Re-run a job from a workflow run"; `postOne`'s JSON decode
would refuse an empty body), the printing one `--dry-run` installs, and
the suite's fake, which raises the held run's attempt. Reason: a
posting effect is apart from the reads so a command that only reads
cannot post (`AGENTS.md`, What a change adds).

Refused: `postOne` with a decoder that accepts any value (an empty body
is not JSON); a `run_id`-level rerun of the failed jobs (the ticket
reruns one job and its dependents).

Doubts: the live half of the post has no receipt in this change; the
parity case's 201 is the build's, and the first real rerun's read-back
(the attempt moving) is the integration's.

Amended 2026-12-18 (review round 1): `docs/agents/cli.md`'s Writes rule
exempts this request from the private-term and attribution pre-check,
where the rule's earlier text ran it for every posting command. Reason:
the pre-check guards what the tool writes into GitHub, and this request
carries nothing of ours: an empty object, posted to a path built from
the profile's repository and a job id, so there is no text to scan. A
posting command whose request carries text of ours keeps the pre-check.

Amended 2026-12-18 (the re-pass): the interpreter `--dry-run` installs
is `runRunWritesDryRun`, which posts nothing and prints nothing (the
entry "The dry-run request rides the report; the interpreter prints
nothing"), not the printing one this entry named; and the suite's fake
does to the held run what the world's `RerunReply` says, three replies:
raises its attempt, holds it still, or loses the run so the poll's read
fails.

## 2026-12-18: `checks status`'s exit: red, conflicting, pending, empty, else done; UNKNOWN decides nothing

`statusVerdict` sorts the report in this order, the first that fits
winning: any required check red (1); the head conflicting with its base
(1, next `git merge origin/<base>`); any required check pending (4); no
required check at all (4); else done (0). The verdict line and
`checksStatusExit` both read it, so neither spells the other's rule.
`mergeable` UNKNOWN decides nothing: GitHub computes it lazily and a
read does not settle it (UNKNOWN across nine minutes on an open pull
request, and on a merged one, read live 2026-12-18), so an UNKNOWN
clause would be a permanent 4; the report carries the state as read. The
block's "Conflicting with no checks" widens to conflicting whatever the
checks (a green read on a head GitHub cannot merge is the vacuous green
the design names), and "no required check while Mergeable" to no
required check whatever `mergeable` says. The report carries `base`,
since the conflicting clause's next command names it. The pending and
empty clauses name `checks status N` as next (call again); the design
names `watch N --wait`, which replaces it once that command lands. The
block's per-check record is `CheckVerdict`, since `Check` is the
rollup's type.

Refused: an UNKNOWN clause (a permanent 4 on a merged pull request); the
block's narrower conflicting clause (the vacuous green).

Doubts: a conflict GitHub has not computed yet reads as green; the
merge's own refusal is the backstop, and a REST read of the pull
request starts the computation (the REST pulls page, "Get a pull
request", docs.github.com/en/rest/pulls/pulls#get-a-pull-request: a
null `mergeable` means GitHub has started a background job to compute
it), which a later ticket may use.

Amended 2026-12-18 (the review's fix pass):

- The verdict counts a skipping required check as passing and says so:
  `OK: N required checks pass or skip` when any is skipping
  (`OK: N required checks pass` when none); `AllPass` carries the
  skipping count against the total; the exit line reads "every required
  check passes or skips".
- Under `--all`, each red optional check's row is followed by its own
  next line, `next: agent-session-tools [--profile P] checks classify N '<job>'`:
  the block's "a red optional check is flagged with `classify JOB`".
- The merge next command quotes the ref for the shell:
  `next: git merge 'origin/<base>'`, since `$` is a legal ref character
  that zsh expands unquoted.
- The REST pulls page's note on `mergeable`, for the Doubts line:
  "The value of the mergeable attribute can be true, false, or null. If
  the value is null, then GitHub has started a background job to compute
  the mergeability."
  (docs.github.com/en/rest/pulls/pulls#get-a-pull-request).

Amended 2026-12-18 (the re-pass):

- After a red required check the report's next line is
  `next: agent-session-tools [--profile P] checks classify N`, the
  command that classifies every red required job; the agent's commonest
  FAIL, the verdict after a red required check, had no next line where a
  conflicting head and a red optional check under `--all` had theirs, and
  the status help names the three next lines. Reason: a report whose
  verdict has a next step prints it (`docs/agents/cli.md`, Output).
- Under `--all` the classify next line follows a red optional check only
  where a workflow job stands behind it (`jobBehind`): an app's check run
  or a status context has no job, so its `classify JOB` would be a usage
  error the tool already knows (exit 2), and a next line is what to run
  next.

Amended 2026-12-19 (review round 2): the green clause is `allPass` over
the required checks' buckets (the entry "`bucketOf` lives beside
`Bucket`, and a red check is Fail or Cancel"), tried after the pending
clause and before the empty one, which is what remains once red and
pending are excluded; the `StatusVerdict` constructors follow that
order, and the exits are unchanged.

## 2026-12-18: `checks status` writes no state

The block says each required check's facts are saved; nothing reads
them: `rerun` reads the job id, run id and attempt from the evidence
`classify` saves, and a rerun with no classification is refused with
`classify` as the next command. Reason: a write with no reader is dead
data, and a state file is read whole by the command that keeps it
(`docs/agents/cli.md`, State). The help's state files line says `none`;
the design's block is patched at the close.

Refused: the save kept for a later `watch` (that ticket keeps its own
file).

Doubts: the first consumer of a saved rollup engages this entry.

## 2026-12-18: A red job's evidence: the tail ends at the error line, siblings share the matrix arity, the base is judged on its newest Pass or Fail

`classify`'s evidence per red job is the block's `Classified`, with
three rules read from the live replies. The log's tail is the 30 lines
ending at the last `##[error]` line (that line included), else the
file's last 30: on a self-hosted job the only exit-code line sat at line
816 of 864 and the last 30 lines were post-step cleanup, so the block's
"last 30 lines" would never carry the failure. Siblings are jobs of the
same run whose names share the stem (the text before ` (`) and the
matrix arity (the count of comma-separated values inside the
parentheses): the block's prefix rule grouped the job that picks the
matrix, `Build (fast)`, with its matrix jobs and two unrelated variants
with each other. The base branch's evidence is
the bucket of the same-named job in each of the workflow's newest
`recent-runs` completed runs on the base, newest first; skipping entries
are kept in the list and ignored by the rule, since required jobs are
skipped on base pushes (three of them, read live), and a matrix job
whose count differs on the base finds no same-named job. The rule's order
puts `Stopped` before `RunnerFailed`: a cancelled job also leaves its
steps without a conclusion, and a guard never repeats another's
negation; the design's constructor order is patched at the close. A job
named that is not on the rollup, not red, or has no job behind it is a
usage error (`JobNotOnRollup`, `JobNotRed`, `NoJobBehind`); without a
name, a red required check with no job is listed as `withoutJob`. Reads
of one run are made once per run id, since red jobs share runs; the
job itself is read by id, since the rollup's id names the attempt the
rollup saw.

Refused: the file's last 30 lines (never the failure on a self-hosted
runner); the prefix sibling rule (over-groups); exact-name base
matching alone with Skipping as red or green (a skipped base run is no
evidence).

Doubts: `Build (fast)` and `Build (slow)` are siblings by the arity rule;
the agent reads the evidence either way.

Amended 2026-12-18 (review round 1): the base branch's evidence is
`onBaseBranch` and its missing-evidence constructor `NoBaseBranchRuns`
(the block's `onDefaultBranch` and `NoDefaultBranchRuns`), rendered as
"no base-branch run of the job". Reason: every sentence around them
names the pull request's base branch, and the base is not always the
default branch (a release branch), so the block's name said the wrong
thing whenever the two differed; the profile's `recent-runs` comment
follows. The two hand parses name their library lines: the
`##[error]Process completed with exit code N.` line is `T.stripPrefix`
(`Data.Text`) and the tree's `readDecimal` over the digits (the entry "A
number read from digits is read as `Integer`, then bounded by `Int`",
the first instance), and the byte order mark is `BS.stripPrefix`
(`Data.ByteString`) over its three bytes.

Amended 2026-12-18 (the review's fix pass):

- The value of `onBaseBranch` is read from the pull request's base
  branch, which is not the default branch on a pull request whose base is
  another branch; the state file is version 1 with nothing shipped, so
  the key changes
  without a version bump. The profile key's words and
  `profiles/example.toml` say "Base-branch runs (the pull request's
  base)".
- `Stopped` is total over the conclusions through `isStopped` beside
  `CheckConclusion`: the Cancel bucket's four, cancelled, timed out,
  failed at startup and marked stale, each named;
  `ConclusionStartupFailure` and `ConclusionStale` ARE stopped, since the
  `Bucket` haddock puts both in Cancel (the lane's reading). A conclusion
  added later is sorted by hand, never by a catch-all.
- The base's entries decide through `isConcluded` beside `Bucket`: a
  Pass, Fail or Cancel entry decides; a Skipping AND a Pending entry
  decide nothing (the block named Skipping alone).
- The sibling rule's "base" is the name's stem (the text before ` (`),
  since "base" is the base branch everywhere else in the module.

Amended 2026-12-18 (the re-pass):

- The hand parses are three, not two: the matrix arity in `siblingsOf`
  is `Data.Text`'s `T.breakOn`, `T.splitOn` and `T.dropWhileEnd`; and the
  byte order mark is `LBS.stripPrefix` (`Data.ByteString.Lazy`, the lazy
  bytes the download yields), where the round-1 amendment wrote `BS`.
- The classify report's red checks with no workflow job are
  `noJobBehind :: [CheckName]` (the JSON key `noJobBehind`; `withoutJob`
  before), the one word the tree uses for the condition
  (`ClassifyNoJobBehind`, `RerunNoJobBehind`, the printed line
  `no job behind:`); the golden follows, the report carrying no version.
- `logTailLength` lives in `Checks.Types` beside the poll constants, so
  the classify help derives its "last 30 lines" from it (`Cli.Checks`
  cannot import an Internal module) and `Classified.logTail`'s haddock
  links it in scope.
- `classify` reads the state file right after the rollup, before any
  run, job or log read, so a state file the disk refuses costs one
  request, not the run's budget; `rerun` already read it second.

## 2026-12-18: The rerun decision is pure, refuses an unclassified job, and records the post before the poll

`rerunDecision` in `Checks.Internal.Rerun` sorts, in order: the run
still in progress; no classification saved for the run id and job name
(`NotClassified`, a constructor the block lacks: the callee owns the
precondition every caller would check, and `classify` is the next
command); the run's attempt moved since the classification; a rerun
already recorded for the run and job; the class forbidding one (Ours,
BaseRed, Undecided). The rollup is read first, for the job's run on the
head: a saved classification of an older head's run must not be rerun,
and the rollup is what says which run the head has. Then the post, the
record written before any poll (a landed write is recorded whatever the
read-back shows), then the run's attempt polled every 5 s for up to
30 s through the clock, 6 polls at most; exit 0 once it moved, 5 when
it had not. The state failure is typed (`StateFailure`, not the block's
`FilePath`). A name with several rollup entries reruns the first with a
job behind it.

Refused: the decision over the saved evidence alone, with no rollup
read (a push after `classify` would rerun an old run's job); the record
written after the poll (a poll that fails would lose a landed write).

Doubts: duplicate names on one rollup (nine optional `filter` jobs, read
live) are told apart by run id, which `rerun` takes from the first
entry; a run-id argument is a later ticket's if a session meets it.

Amended 2026-12-18 (review round 1): a name with several rollup entries
is resolved by the saved classification, not by the first entry with a
job behind it: the entries of that name whose run id carries a saved
classification are the candidates; none is `NotClassified`; several take
the newest classification's (`at`). Reason: the first entry was whichever
GitHub listed first, so `rerun N JOB` could act on a run the agent never
classified; the classification is what the agent saw and acted on.

Amended 2026-12-18 (the review's fix pass):

- `rollupJob` (now in `Checks.Internal.Rerun`, beside `rerunDecision`)
  takes the state's `SavedClassification`s to resolve a job name with
  several rollup entries (a job name two runs on the rollup both carry);
  one entry
  with a job behind it is the one, classified or not, so the decision
  refuses an unclassified single entry in its own order
  (`RunStillInProgress` before `NotClassified`).
- The decision's facts carry `recorded :: Bool`, whether a rerun is
  recorded for the run and the job name (`rerunRecorded` in
  `Checks.State`), as they carry `saved`; both keys are looked up by the
  caller, so the rule takes two facts of one shape, not a list to filter.
- "The rerun is recorded before any poll" has its test: a world whose
  state file refuses the write answers `RerunRecordUnwritten` with no
  wait and no second run read; a world whose run read fails after the
  post answers `RerunReadFailed` with the rerun recorded. A post that
  landed whose record could not be written is
  `RerunRecordUnwritten StateFailure`, exit 5 (`ReadBackDiffers`: the
  write landed, the record the plan expected did not); its stop line says
  both, names the file, and warns that a second rerun of the job would
  stack on the first, with no next command. `RerunStateUnusable` stays
  for the read before the post.
- A post GitHub itself refuses is `Refused`, exit 3:
  `rerunErrorExit (RerunPostFailed Challenged)` (a 403: the token's
  scope, or a run that cannot be re-run) and
  `(RerunPostFailed (UnexpectedStatus 422))` (a request GitHub would not
  take) are 3, as a pre-check's refusal is, since nothing was written;
  the stop line names GitHub's refusal of the write, never the token
  alone, with `checks status N` next. Every other post failure keeps
  `apiFailureExit`.
- The `AlreadyRerun` stop line routes a second red to the repository's
  tracker, not to the owner: no ruling makes a repository's CI
  configuration the owner's.
- The error constructors name the step and why: `ClassifyReadFailed`,
  `RerunReadFailed`, `RerunPostFailed` (the block's `ClassifyRead`,
  `RerunRead`, `RerunWrite`); `StatusRead` stays, since `checks status`
  makes one read and writes nothing (the entry "`checks status` writes no
  state").
  `AttemptMovedData.classified` is `attemptClassified`.

Amended 2026-12-18 (the re-pass):

- `rollupJob` takes the whole `ChecksState` (the saved classifications
  and the recorded reruns, the record of what it needs), not the
  classifications alone. Among several entries of one name whose runs
  are classified, a candidate whose rerun is recorded is passed over
  while another remains, so a second `rerun N JOB` reaches the other
  run's job; when every candidate is recorded they all stay and the
  decision answers `AttemptMoved` or `AlreadyRerun`. The newest
  classification (`at`) still wins, and a tie goes to the rollup's
  order, the first entry first: one `classify N JOB` over a duplicated
  name saves every entry at the command's start, so the common case
  tied, and `maximumBy` took the last, whose recorded rerun then blocked
  the name for good (the review's adversarial re-pass, its mutation R1).
- `AttemptMovedData`'s fields are `classifiedAttempt` and
  `currentAttempt`: round 1 moved off `classified` (a `[Classified]`
  elsewhere) and round 2 read `attemptClassified`/`current` as an
  asymmetric pair; the pair names both as attempts.
- The classify errors are prefixed as the rerun's are:
  `ClassifyJobNotOnRollup`, `ClassifyJobNotRed`, `ClassifyNoJobBehind`
  (the entry "A red job's evidence" names the bare three), one rule per
  sum: the prefix exists where a bare name would collide across the two
  sums `Checks` imports whole, and had been applied to two of
  `ClassifyError`'s five constructors.
- The `ClassifyNoJobBehind` stop names `checks status N` next, as the
  rerun's `RerunNoJobBehind` does for the same fact (round 1's E6, half
  shipped).
- The 403 stop's why is the two refusals the rerun endpoint's
  documentation lists, "the token lacks the scope, or the run cannot be
  re-run" ("Re-run a job from a workflow run", the 403 Forbidden row),
  without the parenthetical reasons the record did not source.

## 2026-12-18: The checks state is `checks/<pr>.json`, keyed by the evidence's run id and job name

One state file per pull request, version 1, through the state codec:
`ChecksState {classified :: [SavedClassification], reruns ::
[RerunRecord]}`, a list of records rather than a map keyed by a pair:
aeson encodes a pair-keyed map as an array of key/value pairs
(aeson-2.2.5.1, one entry: `[[[1,"a"],true]]`), and the record form was
chosen for its named keys, which an agent reading the file can read.
`SavedClassification` holds the time and the evidence; the run id and
the job name it is keyed by are the evidence's own (`job.runId`,
`jobName`), not stored again: nothing is stored that another value
determines. `classify` replaces the entry of the same key and writes
the file whole when it changed; a classify that changes nothing writes
nothing. `rerun` appends its record.

Refused: a `runId` and `jobName` beside the evidence (a second copy of
two values); a map keyed by the pair (an array of key/value pairs with
no key names).

Doubts: a file written by a newer tool is refused by version, as the
gate's is; the first change of meaning bumps the version.

Amended 2026-12-18 (the review's fix pass):

- The state file's types, path rule, codec and helpers live in
  `AgentSessionTools.Checks.State`: `Checks.Types` passed the size limit
  (522 of 500 lines) once the poll constants, the report's `request`
  field and the skipping count landed in it, and the state file is its
  own topic (the entry "`Gate`, `Gate.Types` and `Render` split by topic
  at the size limit" is the precedent).
- The path is spelled once:
  `checksStateFile :: StateDir -> PullNumber -> FilePath`, called by the
  wiring; the help's literal `checks/<pr>.json` is tied to it by a test.
- The codec is `recordCodec 1` of `AgentSessionTools.State`, the shared
  builder for a record kept whole at one version, which the gate's
  `launchedCodec` is too: the second instance of the clause-for-clause
  codec, so the bug trap on a non-object encoding lives once.

Amended 2026-12-18 (the re-pass): the state's field is
`classifications :: [SavedClassification]` (the JSON key
`classifications`; `classified` before), since
`ChecksClassifyReport.classified :: [Classified]` held the same name for
another type and `Checks` reads both in one function; the file is
version 1 with nothing shipped, so the key changes without a bump, as
`onBaseBranch` did; the golden follows.

## 2026-12-18: The `checks` group: three leaves, `--all` the one new flag, `--dry-run` the law's own

`checks status N [--all]`, `checks classify N [JOB]`, `checks rerun N
JOB [--dry-run]`: 22 of the 31 command words and 6 of the 16 flags after
the change. `N` goes through the pull number argument lifted from
`Cli.Threads` into `Cli.Internal.PullNumber`, the second instance of
the argument; `JOB` is the raw text, not empty. The new flag is `--all`;
`--dry-run` is on every poster by the Writes rule. The request counts:
status 1 (the rollup; one more per further 100 contexts); classify 1 on
a head with nothing red, plus 2 per red job and 3 plus `recent-runs`
per distinct run (the run, its jobs, the base's runs listing and each
base run's jobs: 8 on the suite's world with one red job and two base
runs); rerun 4 when the first poll sees the move (the rollup, the run,
the post, the poll), one more per further poll, 6 polls at most. The
option types live in `Checks.Types`, which `Cli.Types` imports.

Refused: a flag for the classify's job (a positional, as `gate wait
NAME`); a `--job` on rerun (the same).

Doubts: the matrix name with spaces is quoted for the shell in every
next command; a user typing it quotes it too.

Amended 2026-12-18 (the review's fix pass):

- The report types are `ChecksStatusReport`, `ChecksClassifyReport`,
  `ChecksRerunReport`: the `Command` constructors
  `ChecksStatus`/`ChecksClassify`/`ChecksRerun` keep the command's words,
  as `GateLaunch` does, and the tree's precedent for a report is
  `ThreadsReport`, `ScanReport`, `GateLogReport`. The goldens' files keep
  their names.
- The inputs' job field is `jobName :: JobName` (`ClassifyInput`,
  `RerunInput`); `ClassifyEvidence.job :: Job` is the one `Job`. The time
  the wiring reads once is `startedAt`.
- The rerun help's request maximum is derived: `rerunRequestsAtMost` =
  the rollup, the run, the post, then one read per poll, the polls being
  the bound over the interval (six at 30 s and 5 s): nine. The help
  spells it from the constant, never by hand.
- The help says how JOB is typed: the name as `checks status` lists it,
  in single quotes when it holds a space or a parenthesis, as the next
  lines print it; classify's usage line prints `[JOB]`.
- The status help names the next line a conflicting, pending or empty
  head gets and that a skipping required check counts as passing; the
  classify help glosses each class in a parenthesis, says the clauses are
  tried in order with Undecided falling where the evidence runs out,
  names the rerun-allowed set, and says a skipping base run decides
  nothing.
- The status exit help's "call again" names an interval: each call
  spends one request, so leave a minute between calls (the example
  profile's `[watch] poll-seconds`, the one poll figure the tree has).

## 2026-12-18: The dry-run interpreter prints one request line to stdout

`runRunWritesPrinting` prints `dry run: POST
/repos/<owner>/<name>/actions/jobs/<id>/rerun (nothing posted)` through
the `IOE` it is given and answers `Right ()`; the report under `DryRun`
carries the mode and no attempt after, its exit done, its verdict `OK:
dry run, nothing posted`. The pre-checks run before it as the Writes
rule says, so `rerun N JOB --dry-run` on a pull request with no
classification refuses with 3. Reason: `AGENTS.md`'s "it gets a
printing interpreter for `--dry-run`".

Refused: the command skipping the effect under `DryRun` (the printing
interpreter would never print).

Doubts: under `--json` the stdout holds the request line then the JSON;
the help says so. The suite captures no stdout, so the line's test is
the sandboxed live run. (Superseded by the entry "The dry-run request
rides the report; the interpreter prints nothing".)

## 2026-12-18: Three tickets ride one pull request

Three modules the checks change must touch stood at the size limit
(`GitHub.Effect.Activity` 459, `Render` 469, `GitHub.Internal.Http` 499
of 500), and two tickets in Ready held the moves that make room: the
query out of the effect module, and the scan renderer and the stop
builders out of `Render`. The project's rule makes a run "one ticket's
work, or one bundled pull request", so the two ride this pull request
as its first commits, each with its own commit, close and time-table
row. Reason: the moves are the checks' precondition, and a pull request
per move would gate this one on two merges.

Refused: the checks' additions placed where the limit allows (an
interpreter split across modules; the checks' stops in `Checks.Render`
with a cycle).

Doubts: a bundled pull request is reviewed against three texts; the
review table covers the three.

## 2026-12-18: The dry-run request rides the report; the interpreter prints nothing

`ChecksRerunReport` carries `request :: ApiPath`, the path posted or
that would be posted; the `--dry-run` interpreter of `RunWrites` posts
nothing and prints nothing; the renderer prints the request after the
verdict under `DryRun`, so the text form reads `OK: dry run, nothing
posted` then `request: POST /repos/<owner>/<name>/actions/jobs/<id>/rerun`,
and `--json` is one document with the request as a field. This
supersedes the entry "The dry-run interpreter prints one request line to
stdout". Reason: the first line of stdout is the verdict and `--json`
prints the typed report alone (`docs/agents/cli.md`, Output); the
superseded form put a line before both, and that entry's own doubt said
so. The golden `checks-rerun.json` carries the field; `AGENTS.md`'s
"What a change adds" and the rerun help follow.

Refused: the request line on stderr (a dry run is not a stop, and the
stop line is stderr's one use); the printing interpreter kept with its
line under text alone (two forms of one report).

Doubts: the superseded entry's live-run test of the stdout line is the
golden's now; the live half of the post stays the integration's (the
entry "The job rerun is its own write effect").

Amended 2026-12-18 (the review's fix pass): `--dry-run` installs
`runRunWritesDryRun`, which posts nothing and prints nothing; the JSON
form of the report's `request` is the rendered path,
`"/repos/example-org/example-repo/actions/jobs/100000000201/rerun"`.

## 2026-12-18: The checks reads the commands share live in `Checks.Internal.Read`

The rollup with the pull request's facts, the state file (the empty state
when none yet) and one run as its latest attempt stands are read in
`AgentSessionTools.Checks.Internal.Read`, each lifted into the command's
`ExceptT`, wrapped in the error constructor the command gives (`orFail`), as
`Gate.Internal.Read` holds the gate's reads: architecture.md's rule that
a command's shared reads, deciding nothing, sit under its Internal tree.

Refused: the three reads inlined twice in `Checks` (spelled the
empty-state default in two places).

## 2026-12-18: One setting sequence for every command with state

`Console.AgentSessionTools.Setup.located` reads the checkout, the profile
in use and the state dir, stopping with the stop line of whichever is
missing, and `tableRequired` reads a table of the profile by the function
given; `gateSetting`, `checksSetting` and `runThreads` run them. The
third instance of the locate-checkout-profile sequence and the second of
the table requirement.

Refused: the third copy.

## 2026-12-18: The checks tests pin each clause order and run under a timeout

Every ordered rule of the checks (`statusVerdict`, `redClassOf`,
`rerunDecision`) has, beside its one-case-per-constructor table, one case
per clause order, each built so the evidence satisfies the clause and the
one after it: a swap changes the answer. The review's mutation run found
thirteen swaps and drops the tables alone let through; each has its
killing case, seen red against the mutation re-applied. The rerun group
runs under a tasty timeout (10 s), so a poll whose bound never ends fails
instead of hanging the suite; the case whose fake holds the attempt still
also asserts the waits' count from the request constants.

Amended 2026-12-18 (the re-pass): the timeout is 10 s because the whole
suite runs in about 3 s on the fake clock, which never sleeps, so 10 s
is several times the suite's own run and tells a slow machine from a
hang; the `tests` haddock in `ChecksTest` says so. The order cases the
re-pass added: `RunStillInProgress` before `AttemptMoved` and before
`AlreadyRerun` (a running run at attempt 2, classified at 1, recorded or
not), `RunnerFailed` for steps that all stopped short of a conclusion,
`rollupJob`'s tie by rollup order and its recorded-rerun exclusion, the
two classifications of one call read back in order, both codecs'
unknown-version refusal, `parseRecentRuns` at 0, 100 and 101, and
`classifyStorage` on a 302; the review's second mutation run found four
survivors (R11, R21, R42, R43), each killed by its row, seen red against
the mutation re-applied.

## 2026-12-18: The checks change's words: `bucket` taught, `id` and `ci` short

`AGENTS.md`'s Words list teaches "bucket" (the tool's reading of one
check, gh's word: Pass, Fail, Cancel, Pending, Skipping, the type
`Bucket`), and its Short names list admits `id` (GitHub's own key, as the
`/proc` names are the kernel's: `JobId`, `RunId`, `WorkflowId`) and `ci`
(the workflow file's own name, `.github/workflows/ci.yml`). Reason: a
coined noun is taught once, in the Words list, not glossed per file
(`docs/agents/writing.md`, Prose), and "bucket" was used in four modules
with its one teaching in architecture.md's map; a short name is allowed
by the Short names list alone (`AGENTS.md`, Bindings and docs), and the
two landed in the review's fix pass with no entry, which the Read-first
table makes an entry's occasion.

Refused: a gloss of "bucket" at its first use in each module (the
teaching would drift); `identifier` for GitHub's `id` (the vendor's key
is `id`, and the tree spells vendor keys as the vendor does).

## 2026-12-19: A thread's resolver rides its resolution

`ThreadResolution` is `Resolved (Maybe Login) | Unresolved`: the
activity query asks `resolvedBy { login }` beside `isResolved` on each
review thread, the decoder reads both into the one sum, and the threads
text form prints `resolved by <login>`. Reason: `watch` reports a thread
marked resolved or unresolved, and a `by :: Maybe Login` beside the
resolution (the design's watch block) would admit an unresolved thread
with a resolver, which GitHub never sends; the resolver inside the
resolved constructor keeps that state unrepresentable. The `Maybe` inside
`Resolved` is what the schema admits and no read has shown: `resolvedBy
(User)` is nullable, "The user who resolved this thread." (the GraphQL
reference's pulls page, `docs.github.com/en/graphql/reference/pulls`, the
object `PullRequestReviewThread`); live, 19 of 19 resolved threads named
a `User` and 0 of 39 unresolved did (read 2026-12-19). The fixtures
needed no new key: every thread node of the seven fixtures that hold
threads already carried `resolvedBy` (the captures came from a richer
query than the tree asked); the key is read since this change, and the
conversation group's haddock in `GitHub.WireTest` says so. What else
changed: `Bounded` and `Enum` leave the type (the threads test lists the three
shapes by hand); the threads golden's resolution becomes a tagged object
(`{"tag": "Resolved", "contents": "example-user"}`, `{"tag":
"Unresolved"}`); `Login` decodes from JSON through its parser, since the
resolution's generic `FromJSON` needs it and the watch state saves a
thread's resolution.

Refused: a `resolvedBy :: Maybe Login` field beside `resolution` on
`ReviewThread` (the representable invalid state, and two fields for one
fact); a watch-local sum for the resolver (two names for one thing, and
a conversion that can drift).

Doubts: a resolved thread whose resolver's account is gone has not been
seen, so `Resolved Nothing` rests on the schema's nullability alone. The
design document's threads and watch blocks are patched at the close.

## 2026-12-19: The closing news is `PullClosed`, `PullMerged`, `PullReopened`

The watch's closing constructors carry the `Pull` prefix. Reason: the
design's `ClosedBy`/`MergedBy`/`ReopenedBy` are `TimelineEvent`'s
constructors and the ticket's `Closed`/`Merged` are `PullState`'s, and
the news decision reads both in the one module; the prefix is the tree's
(`PullNews`, `PullNumber`, `PullState`). Refused: either spelling of the
blocks (an ambiguous match site). Doubts: none; the design block is
patched at the close.

## 2026-12-19: A reported item's identity is its url

The watch state keys comments, reviews, line comments and threads (by
the root comment's url) by url. Reason: `Comment`, `Review` and
`ReviewThread` carry no id, the url is the anchor GitHub mints per item
and an edit does not change it; an id would change the threads report's
wire shape and golden for a consumer that does not need it. Refused:
`databaseId` in the query (a decoder, seven fixtures and the parity case
for one field). Doubts: whether a deleted and recreated comment reuses a
number is unprobed.

## 2026-12-19: UNKNOWN decides nothing in watch; the first known read is news

`MergeChanged` is news when the value read is `MERGEABLE` or
`CONFLICTING` and differs from the saved value, or none is saved;
`UNKNOWN` is never news and never saved over a known value. Reason: the
checks entry's precedent (GitHub computes it lazily; a read does not
settle it), and a session that starts watching a conflicting pull request
learns it on its first poll. Refused: an UNKNOWN transition as news (a
permanent item). Doubts: a pull request whose mergeability GitHub never
computes during the watch prints no merge news; the checks are the
backstop.

Amended 2026-12-19 (review round 1): the constructor is
`MergeableChanged` (the JSON tag with it), named for the value it
carries, as its kind word `mergeable` is.

## 2026-12-19: The checks summary is news when the required checks' names or facts changed

`ChecksChanged` is news when the required checks' names and facts, sorted
by name, differ from those saved; the summary counts every required check
by bucket and lists the red names; the state saves the vendor facts,
never a bucket; optional checks are neither saved nor news. Reason: a
first poll reports the summary once (nothing saved differs from a
non-empty rollup), so a wait for "all pass or any red" can end at once; a
head move needs no special case. A third clause the build was asked for,
"nothing saved", is merged into the first: on its own it would report an
empty rollup on every poll (the saved list stays empty). Refused: a saved
bucket (the ticket's "never a bucket"). Doubts: a rollup order change is
not news; the sort by name sees to it.

Amended 2026-12-19 (review round 1): the summary also lists the names
newly red, `CheckSummary.newlyRed` (red now and not red when the checks
were last seen; every red one when nothing was seen), which the
`decisions` wake reads (the wait's entry); the text form prints them as
`new red: ...` after `red: ...`.

Amended 2026-12-19 (review round 2): once the head moved, the checks
seen count for nothing: the new head's rollup is a first sighting, so
its summary is news whenever it holds a required check (an empty rollup
on a fresh head is not, as on a first poll), and every red on it is
newly red; `checksNews` takes the activity, for its head beside its
checks. Reason: a required check seen red on the old head and read red
on the new one within one poll (a fast status, settled before the poll
after the push) was not newly red by name and did not wake the wait,
though it is the new head's own first red and the thing the agent
pushed to fix. Refused: the seen checks keyed by head in the state (a
second list for one rule, where the saved head already says whose the
checks are). Doubts: a push whose rollup is still empty at the first
poll after it prints nothing for the checks on that poll and the
summary on the next, while the head move itself prints at once.

## 2026-12-19: A head move counts the timeline's own commits, or nothing

`HeadMoved` is news when the head read differs from the saved head.
`push` is `ForcedBy` the actor of a force-push item ending at the head
now, else `PlainPush`; `commits` is `Just` the count of `Committed` items
after the saved head's own item when the window holds both heads' items,
else `Nothing`. Reason: the timeline's commit items are the pull
request's own commits but are windowed by their committed date (four
live reads, 2026-12-19), so a commit made before the window and pushed
inside it can be absent while the head moved, and a count over an
incomplete list would lie. Refused: the REST compare (across a
merge-from-base head it counted the base's commits: 470 to 472 against
the pull request's own 1 to 3, read 2026-12-19). Doubts: the committed
date against the push time is not told apart by any read; the field's
haddock says so.

Amended 2026-12-19 (review round 1): the count rides the plain push
constructor: `HeadNews {from, to, push}` with `Push = PlainPush (Maybe
Int) | ForcedBy Login`, the JSON `push` being `{"tag": "PlainPush",
"contents": 1}` (`null` for an unknown count) or `{"tag": "ForcedBy",
"contents": "<login>"}`; a `commits` field beside `push` admitted a
force push with a count, a pair the rule above excluded by hand. Two
force-push items ending at the head now: the newest one's pusher. The
vendor pages: `timelineItems(since:)` ("Filter timeline items by a since
timestamp.") and `Commit.committedDate` are on GitHub's GraphQL
reference, `docs.github.com/en/graphql/reference/pulls` and
`docs.github.com/en/graphql/reference/commits`, neither naming the date
the filter reads, which is why the live reads decide; the REST compare
is `docs.github.com/en/rest/commits/commits#compare-two-commits`.
Doubts: the committed date against the push time is settled by one
read, when this change's pull request is opened: a `since:` read at its
creation time over the commits made before it tells which date the
filter uses, and the outcome lands here as a further amendment.

Amended 2026-12-19 (the read above, done when this change's pull
request opened): the filter is the committed date. The pull request
held six commits, every one committed before it was opened, and
`timelineItems(since: <its createdAt>, itemTypes:
[PULL_REQUEST_COMMIT])` answered a `filteredCount` of 0 against a
`totalCount` of 6; had GitHub filtered by the time an item was added,
all six would have come back. So a commit made before a window's start
and pushed inside it is absent from the window while the head moved,
which is why the count is `Nothing` unless the timeline holds both
heads' own commits.

## 2026-12-19: The watch modules, and the shared conversation renderer

The homes: `Watch` (the command), `Watch.Types` (what the Cli and the
wiring import), `Watch.State` (public, as `Checks.State`), the pure
`Watch.Internal.News` and `Watch.Internal.Wake`, `Watch.Render`,
`Cli.Watch`, `Command.Watch`; the design's `Watch.Internal.State` is not
minted, since the state golden's test sits outside the tree. The body,
author line, time, site and resolution renderers of `Threads.Render`
moved to `Render.Conversation` at their second instance, the watch's;
`threads` prints the same text. Refused: a copy in `Watch.Render` (two
spellings of one body block). Doubts: `Render.Conversation` is imported
by two command renderers; a third renderer of comments imports it too.

Amended 2026-12-19 (review round 1): `Watch.Internal.Window` joins the
pure decisions (`windowStart` and `reportSince`: each pull request's
window start, and the start the verdict names), a decision module named
for what it decides. `Render.Conversation` holds `bodyLines`,
`wholeSeconds`, `siteWords` and `resolutionWords`, the pieces with two
consumers; `commentLines` and `authorLine` are `Threads.Render`'s again,
private, since the watch renders a comment on its own item line and the
two had one consumer after the move.

Amended 2026-12-19 (review round 2): `Watch.Internal.Window` holds
`secondBefore` too, the start a poll leaves for the next call (the
wait's entry).

## 2026-12-19: The watch's four flags are decided scope

`watch [N...] [--since TIME] [--wait [--bound SECS] [--wake all|decisions]]`
is the design's usage line, and the flag budget was sized from the
design's usage lines, so the four are the design's; read against the
Output law's "One new option or flag at most per change" anyway, `--wait`
with `--bound` is the Waiting law's own form, `--wake` names the event a
wait ends on, and `--since` names the window's start. The Output law
gains the clause "a new command's flags as its ticket's block declares
them are decided scope". The budgets after the change: 23 of 31 command
words, 9 of 16 flags (`--bound` counted once). Refused: dropping
`--since` (an older item would be unreachable). Doubts: none.

Amended 2026-12-19 (review round 1): this entry widens the reading the
checks entry "The `checks` group: three leaves, `--all` the one new flag,
`--dry-run` the law's own" gave the law, which counted `--all` as a new
command group's one new flag though the design's usage line `checks
status N [--all]` carried it; under the clause, a flag the ticket's
block declares is decided scope, and the law binds a flag added beside
the block. The clause says "ticket's block", the word the Words list
defines, where its first form said "design block".

## 2026-12-19: The wait holds its news, keeps its window, and exits 4 on the bound

Under `--wait` the command polls every `[watch] poll-seconds` through the
clock; an item that wakes under the rule ends the wait with every held
item and the waking poll's printed; on the bound the held items print
under a WARN verdict, the state is saved and the exit is 4; the window
does not advance within a run, and the saved `since` is the last poll's
start, so the next call's window overlaps the poll that just ran and the
reported set, not the window, keeps an item from printing twice. The
next line on the bound resumes the same wait: `watch [N...] --wait` with
the call's `--bound` and `--wake all` when given, never `--since`.
Refused: advancing the window per poll (an item between two polls could
be missed); a next line without the call's flags (a different wait).
Doubts: the time waited is read once per poll, so on the real clock the
reads' own duration is not counted.

Amended 2026-12-19 (review round 1):

- The wait's step follows the gate's. `nextWatchStep` in
  `Watch.Internal.Wake` decides over `WaitFacts` (the bound, the
  interval, when the wait began, when the poll started, whether an item
  woke it, whether any watched pull request read open), the first clause
  that fits winning: an item that woke reports (`ReportWoke`); nothing
  open reports (`ReportNothingOpen`); the bound reached reports on the
  bound (`ReportBound`); else it polls again after the interval, or after
  what is left to the bound when that is shorter (`PollAfter`), so the
  last poll falls at the bound as the gate's does: a bound shorter than
  the interval waits once, to the bound, and a first poll that started
  after the wait began waits the remainder, never reports at once.
  Reason: the verdict, the exit help and the Waiting rule all say the
  bound elapsed, and a step that reported once the next interval would
  pass the bound said so early (a bound of 500 s with a 60 s poll
  reported at 480 s).
- A wait whose poll finds no watched pull request open (the set empty,
  or every one read merged or closed) ends after that poll: the ending
  `NothingOpen`, exit 0, the verdict `OK: nothing new since TIME; no
  watched pull request is open` (the count line with the same suffix
  when the poll found items), no next line. A mixed set keeps waiting.
  An item that wakes wins: a merged pull request's first poll under
  `--wait` reports the merge and ends as `Woke`. Refused: ending as
  `SinglePoll`, which cannot name why on the verdict line.
- The wake on the checks is `allPassing`, `checks status`'s own green
  (at least one required check, every bucket present `Pass` or
  `Skipping`), or a check newly red (`CheckSummary.newlyRed`: the red
  names not red when the checks were last seen, every red one when
  nothing was seen), so the hand-off from a pending `checks status` ends
  on a head that has settled, where "all Pass" by bucket never woke on a
  rollup with a skipping required check, and a standing red beside
  another change is no wake; the text form prints `new red: a, b` after
  `red: ...`. The `decisions` words have one spelling, `wakeRuleHelp`,
  in the help and in `docs/agents/cli.md`: "a review approving or
  requesting changes, the required checks all passing or skipping, a
  check newly red, a conflict, a close or a merge".
- Within a poll the items of one pull request are in time order, ties in
  the order the kinds are decided (a comment, a review, a line comment, a
  thread, the head, the checks, the mergeable value, the pull request's
  state); across a wait's polls the held items and a poll's fresh ones
  merge in time order (`mergedItems`), a held item before a fresh one at
  a tie. The OK verdict counts "items" (`OK: 12 items on 2 pull requests
  since TIME`), not "news items".
- The report's `since` for a set is `reportSince`: the earliest of the
  set's window starts; for an empty set, TIME when given, else the
  first-poll default: the one window the report carries; the design
  patch at the close says so.
- The next line on the bound is unchanged: `watch [N...] --wait` with the
  call's `--bound` and `--wake all`, never `--since`.

Amended 2026-12-19 (review round 2):

- The saved `since` is the whole second before the last poll's start
  (`secondBefore` in `Watch.Internal.Window`), and the first-poll
  default is the whole second before 24 hours back. Reason: GitHub dates
  an item at whole seconds and filters the timeline strictly at
  `since:` (the review's adversarial reader's probe of 2026-12-19 over
  this repository's pull request 4, merged at 04:08:12Z:
  `since: 2026-12-19T04:08:11.999Z` returns the merge,
  `since: 2026-12-19T04:08:12Z` returns no item), while a poll's start
  is a nanosecond clock read (the sandbox's state file held
  `since: 2026-12-19T12:26:22.940372492Z`), so an item dated in the
  poll's own second and landing after its read fell between two windows
  for good; the one-second overlap reads that second again, and the
  marks and the baselines keep it from printing twice, as the overlap
  with the last poll already does. The help's last window clause reads
  "the next plain call starts at the second before this call's poll";
  the state entry and `docs/agents/cli.md`'s State rule follow. Refused:
  widening by the clock's skew too (unmeasured; a skew past a second
  reopens this entry). Doubts: `--since T` at an item's exact second
  keeps a comment dated T (the comments cut is inclusive) and loses a
  timeline item dated T (GitHub's filter is strict); the flag's value is
  taken as given, and a session that wants that item names a second
  earlier.
- The wake's `allPassing` reads `allPass` beside `Bucket`, the one
  green rule `statusVerdict` reads too (the entry "`bucketOf` lives
  beside `Bucket`, and a red check is Fail or Cancel"), where it had
  restated the rule in its own words.
- `Polled` holds the pull request, the title and the fresh items alone:
  the open test reads the carried state's `pullState`, and the report's
  news is built from the held items, so nothing is stored twice.
- The names: a conversation comment created inside the window is
  `CommentAdded`, named as its sibling `CommentEdited` is (the JSON tag
  follows; the design patch at the close names it); the window start a
  pull request reads with is `windowStart` on `WatchedPull` and on
  `PollFacts`, and the first-poll default `firstWindowStart`, where
  `since` named five fields with three meanings; the state's lookups
  are `commentReportedAt` and `threadSeenResolution` beside
  `reviewReported` and `lineCommentReported`, a lookup named for what it
  answers and a predicate for what it asks; `newsOf`, `replacing`,
  `adding`, `windowStart` and `reportSince` take the saved before the
  read, as the module's other helpers do, and the two window functions
  take their arguments in the order their haddocks name them.

## 2026-12-19: `--since TIME` is RFC 3339 with a zone

`--since` takes `2026-12-19T03:00:00Z` (a fraction allowed) or an offset
form such as `+05:00`, through `time`'s `iso8601ParseM` at `UTCTime` then
at `ZonedTime`; a bare date or a zone-less time is refused naming the two
forms. The reported set still applies, so `--since` widens the window for
what was never reported and reprints nothing. Refused: a zone-less time
read as UTC (a guess). Doubts: a session that wants already reported news
has no flag for it; a report is never answered by a flag.

Amended 2026-12-19 (review round 1): the window starts at the earlier of
TIME and the saved start, so `--since` only widens: `windowStart` in
`Watch.Internal.Window` takes the saved last poll's start, else 24 hours
back on a first poll, then TIME when TIME is earlier; a later TIME
leaves the window as it is, on a first poll too, and the help says so
("the window starts at TIME when that is earlier than its own start,
never later, and the next plain call starts at this call's poll").
Reason: TIME as the start would narrow the window, and since the run
then saves the last poll's start, the items between the saved start and
TIME would never be read and never reported, lost for good. The
verdict's time is `reportSince`: the earliest of the set's window
starts; for an empty set, TIME when given, else the first-poll default,
so under `--since` an empty set's verdict names the flag's value. The
parser's page: `time` 1.14's `Data.Time.Format.ISO8601`
(`hackage.haskell.org/package/time-1.14/docs/Data-Time-Format-ISO8601.html`),
whose `iso8601ParseM` reads a `UTCTime` from the `Z` form and a
`ZonedTime` from the offset form.

Amended 2026-12-19 (review round 2): the help's last clause reads "and
the next plain call starts at the second before this call's poll",
since the saved start is the whole second before the poll's (the wait's
entry); the flag's own text says "the second before the last poll's".

## 2026-12-19: The watch state is `watch/<pr>.json`, lists of records, version 1

`WatchState` holds the last poll's start, the pull request's state, the
comments reported with each one's `updatedAt`, the reviews and line
comments reported, the threads with their last reported resolution, the
last head, the required checks' facts and the last known mergeable value,
as lists of records through `recordCodec 1`. The JSON spellings are the
tree's reports' (the generic constructor spellings), so `FromJSON` joins
each existing generic `ToJSON` (`CheckFacts`, `CheckRunFacts`,
`CheckRunProgress`, `CheckStatus`, `CheckConclusion`, `CommitStatus`,
`MergeableState`, `ThreadResolution`), newtype-derived for `CheckName`
and `Url`, through the parser for `Sha` and `Login`, and `PullState`
gains `Generic`, `ToJSON` and `FromJSON`. Refused: vendor-spelled JSON
(every report's wire form and golden would change); a map keyed by a
wrapper (an array of pairs). Doubts: no pruning; a conversation is
hundreds of items at most.

Amended 2026-12-19 (review round 1): the file holds two kinds of thing,
and the names and haddocks say which. The reported marks, `comments ::
[ReportedComment {url, updatedAt}]` (the `updatedAt` the comment was
reported with; the mark moves when the comment is reported again, and a
comment the poll saw but did not report gets no mark), `reviews ::
[Url]` and `lineComments :: [Url]`, are written when the item is
reported and never otherwise; the seen baselines, `pullState`, `threads
:: [SeenThread {url, resolution}]`, `headSha`, `checks :: [SeenCheck
{name, facts}]` and `mergeable`, are written at every poll, since a
change against them is the news. The lookups: `reportedUpdatedAt`,
`reviewReported`, `lineCommentReported`, `threadResolutionSeen`. Each
list keeps the order its entries were first written, a comment's mark
replaced in place and the new ones appended in the read's order, the
required checks in the rollup's order. Reason: the first build marked
every review, line comment and thread the read returned, reported or
not, so a review older than the first window was marked on that poll
and no later `--since` could reach it, against the promise that
`--since` widens the window for what was never reported; a mark written
for an unreported item is the defect, and a baseline overwritten at
every poll is right: `--since` earlier than a poll's window now reveals
what that poll saw and did not report.

Amended 2026-12-19 (review round 2): the file's `since` is the whole
second before the last poll's start (the wait's entry); the lookups are
`commentReportedAt`, `reviewReported`, `lineCommentReported` and
`threadSeenResolution`; `AGENTS.md`'s Words list teaches "mark" and
"baseline", the two kinds of thing the file holds.

## 2026-12-19: The checks' next lines name `watch N --wait`

The pending or empty rollup's next line, `RunStillInProgress`'s stop and
the status help name `watch N --wait` through `watchWaitNext`, the
command that waits for the change; `checksStatusNext` stays for the
stops that list the checks again. Reason: the checks entry named this
replacement for the day `watch` lands. Refused: none. Doubts: none.

Amended 2026-12-19 (review round 1): the two next lines (the pending or
empty rollup's and `RunStillInProgress`'s stop) go through
`watchWaitNext`; the two help lines (the status help's and the pending
exit's) spell the command as literals, a help text being a constant.
The pending exit's pacing clause ("call again; each call spends one
request, so leave a minute between calls") went with the hand poll it
paced: `watch --wait` paces itself by `[watch] poll-seconds`. Refused:
keeping `checks status N` as the next command, a poll by hand at one
request per call, which the design's wait replaces and which the checks
entry named for the day `watch` lands.

## 2026-12-19: `WatchReport` carries `WatchEnding`

`ending :: WatchEnding` (`SinglePoll | Woke | BoundElapsed Seconds`) is
the sum the verdict line and `watchExit` both read. Reason: the exit 4
cannot be derived from `since` and `pulls` (held items may or may not
exist on the bound); control flow never spells prose. Refused: a Bool.
Doubts: none; the design block is patched at the close.

Amended 2026-12-19 (review round 1): the sum gains `NothingOpen` beside
`SinglePoll`, `Woke` and `BoundElapsed`: a wait whose poll found no
watched pull request open, exit 0, which the verdict names (the wait's
entry); the JSON `ending` tag spells it, as `watch.json` spells
`SinglePoll`, and the nothing-open cases assert the ending as a value.

## 2026-12-19: `WatchError` gains `WatchStateUnusable`

Beside the block's `WatchRead ApiFailure`, `WatchStateUnusable
StateFailure` (exit 6 through `stateStop`): the command reads and writes
a state file, and a file it cannot use is a typed failure that reaches
stderr once (the checks precedent). Refused: a read that silently starts
over. Doubts: none.

Amended 2026-12-19 (review round 1): the block's `WatchRead` splits by
the read that failed: `WatchError = OpenPullsUnlisted ApiFailure |
ActivityUnread ActivityUnreadData {number, failure} | WatchStateUnusable
StateFailure`, so the stop line names the read ("your open pull requests
could not be listed"; "pull request N could not be read") where one
constructor said "the activity could not be read" of both. Reason: a
stop names the fact it found, and the search's failure is not an
activity read's.

## 2026-12-19: The pull request's state is saved, and the closing news derives from its change

A saved `OPEN` read `CLOSED` is `PullClosed`, read `MERGED` is
`PullMerged`; a saved `CLOSED` or `MERGED` read `OPEN` is `PullReopened`;
the login and the time come from the newest matching timeline item in
the window, else the `ghost` login at the poll's time (a written
coverage gap: unreachable while the saved window overlaps the previous
poll); nothing saved saves the state silently. Reason: a timeline item
has no url to mark reported, and within a wait the window does not
advance, so a reported-by-time rule would print a closing twice.
Refused: the timeline item as the trigger. Doubts: the ghost path has no
reachable case through the command; the decisions test reaches it.

Amended 2026-12-19 (review round 1): `pullStateNews`'s second clause:
nothing seen, the state read `CLOSED` or `MERGED` and the window holding
the matching timeline item, the closing or the merging from that item
(`PullClosed`, `PullMerged`), dated by it, once, since the next poll
sees the state saved; nothing seen and no item, or read `OPEN`, nothing,
the state saved. Reason: a session
that starts watching a pull request closed or merged within the window
would otherwise read `nothing new`; the first known read is news, as the
entries on the mergeable value and the checks already rule, and the
dedupe within a wait still rests on the saved state. Doubts, corrected:
with the window only widening and the saved start the last poll's, a
closing after the last poll lies inside the next window, so the `ghost`
login is reached through the command only when GitHub's timeline lacks
the item; a command-level case reaches it through a held timeline that
omits the item, and the decisions test reaches it directly; the written
coverage gap is replaced by that case.

## 2026-12-19: A GitHub App's login carries the `[bot]` suffix

The activity query reads `__typename` beside `login` at the five actor
sites (a comment's author, a review's author, a thread comment's author,
a force push's actor, a closing's, merging's or reopening's actor), and
the actor decoder (`actorOf`) appends `[bot]` to a `Bot` actor's login
when it lacks the suffix, so a GitHub App reads as the web and REST
spell it (`example-bot[bot]`), the profile's `[watch] bots` spelling
matches directly, and the reports show the login an agent recognizes; a
node without the key (an older capture) reads its login as sent. The
fixtures `activity-full.json` and `conversation.json` carry one `Bot`
author with a bare slug, so the decoder and the parity case see it.
Reason: GraphQL names a GitHub App by its bare slug where REST and the
web spell `slug[bot]` (a live read of 2026-12-19 over a private
repository's comments: `{"__typename": "Bot", "login": "<slug>"}`
against REST's `<slug>[bot]`), so a `bots` entry spelled as the web
shows it would never match a comment's author, and the bot's edited
comment, the watch's motivating case, would print as a human's. Refused:
a suffix-insensitive compare in the comment clauses, which would leave
`threads`, the closings and the force pushes printing a spelling the
profile does not. Doubts: a `Bot` whose login GraphQL already spells
with the suffix has not been seen; the decoder leaves such a login as
sent.

Amended 2026-12-19 (review round 2): the vendor pages behind the fact.
The GraphQL reference's `Bot` object, on its Apps page
(`docs.github.com/en/graphql/reference/apps`), is "A special type of
user which takes actions on behalf of GitHub Apps." with `login` "The
username of the actor."; no page read, GraphQL's or REST's, states
whether that username carries the suffix, which is why the live read
decides, as the head-move entry's reads do. The actor decoder's haddock
names the page the same way.

## 2026-12-19: The review reads the decisions log by heading, and a help's reader reads its usage page with it

Three changes to the review table, one to the Process law and one to
the Layout line. The law
pass takes its reader list from `ls AGENTS.md docs/agents/*.md` when the
round starts, never from a hand-kept list, and `decisions.md`'s reader
reads the log by heading, every entry's Refused and Doubts lines and the
entries whose titles name the places the change touches, holding the
change's diff against them; its finding is a reason handed to the asking
session. The table's preamble has the asking session grep the log for a
place (a help, a page, a module) before it sends a finding's fix there,
and a fix an entry refused is made with a new entry that engages the
refusal's reason; the Process law's revert clause says the same of such
a change, since a refusal is as often about the tree (a help's text, a
module's home) as about a practice, and the clause said "a practice".
The readability row counts a changed command's `--help`, as rendered, a
changed file, and has its reader read the command's `docs/use/` page with
it, one page serving several commands and a missing page's finding going
on the page's ticket, filed if none; a "the help does not say"
finding is the page's unless it names a flag, an argument's form, an
exit, the next command, the request count, a state file or the line that
says when to run the command; a help names its page in one line.

Reason: `watch --help` landed at 67 lines, `checks classify --help` at 37
and `checks status --help` at 29, against `gate launch --help` at 20 and
`threads --help` at 22 (master c110481, read 2026-12-19), two days after the
entry "A usage page for gate and ps shows one real session beside the help"
refused "more help text (the help is the contract, read whole on every call;
a run belongs beside it, not in it)". Three things let it through, one per
table change; the law's clause rides the second. The law-pass row's letter
covered `decisions.md` ("each `docs/agents/` file"), but the watch round's
reader list was kept by hand and left it out: pull request 5's body lists
five law readers and no `decisions.md`, so no reader held the growing help
against the refusal; `ls` against that list shows the dropped file, which is
the derived list seen firing. The asking session sent the eleven findings on
the help into the help (the same body's readability row) without a read of
the log, so the page never came up; the owner's read after pull request 5
merged (2026-12-19) asked why the helps had grown so long and whether the
workflow belonged in them. The round's readability reader over the helps and
the README was told, in the instructions kept with the run notes, to read as
the coding agent who will call the tool with no other document, so every gap
it found could only be the help's. The checks group's amendment of
2026-12-18 put the class glosses, the clause order, the rerun-allowed set
and the skipping base's rule into the classify help from the same kind of
finding; under the new row those are the page's, and JOB's form and the next
lines stay, which the exception names. The cut of the three helps, the page
they name and a help budget in the help tests are the usage-page ticket's.
Seen firing: the decisions reader, run over this change before its commit,
found the change itself running against three recorded reasons (the log is
read by heading, so "read whole" was wrong; the checks group's help
decisions; "if at all" leaning a refusal toward an order), each engaged
here. Sizes: `AGENTS.md` goes from 660 to 667 lines against the audit's 650;
the question the budget asks, which section moves to a topic file, is open
as a ticket since the watch ticket's close, and this change lengthens two
cells, the preamble and the Layout line and adds a clause, no row.

Refused: a line count in this entry as the rule (a number is a signal
for a reader, never a target; the budget lives in the test with its
reason); a reader per decisions entry (one reader over the log's Refused
and Doubts lines is the proportional form); reading the log whole (its
no-budget reason is that it is read by heading).

Doubts: a Refused line names a thing in the words of its day, and a grep
for the place may miss the same thing under a new name; the coinage
report's rule, that a taught word naming one concrete thing is replaced
by that thing's name, keeps Refused lines in the names a grep finds.

## 2026-12-20: A pull write answers the request it did not send, built once for both interpreters

`GitHub.Effect.PullWrites` holds `CreatePull`, `MarkReady` and
`ReplaceBody`, each answering `Either ApiFailure (WriteAnswer a)` where
`WriteAnswer a = Posted a | NotSent WriteRequest`
(`GitHub.Write`). The real interpreter sends the request one pure
builder per operation makes (`openRequest`, `readyRequest`,
`bodyRequest`: the verb, the path and the body) and answers `Posted`
with the decoded reply; the interpreter `--dry-run` installs answers
`NotSent` with that same request and sends nothing. Reason: the rerun's
dry-run interpreter could answer as landed (`Right ()`) because nothing
of a rerun is read back; a pull write's reply carries the number and the
record the read-back compares, which no interpreter can invent, so the
dry run must show in the answer type, and one builder makes the
request, so the report shows the request the real interpreter sends
(one source; the entry "The real interpreter sends the built request
through one send" makes the send one source too). The entry "The
dry-run request rides the report; the interpreter prints nothing"
holds: the report carries the request (`OpenNotSent`, `ReadyNotSent`,
`ReplaceNotSent`, each a record constructor whose `request` field the
JSON form carries beside its `tag`, as the helps say: `method` the verb
sent, `POST` or `PATCH`, then `path`, `body`, and for a mutation
`mutation` with its name), the text form prints
`request: <verb> <path>` after the verdict, a mutation's name after its
path, and `--json` is one document. The mutation's request carries its
variables
as the body and, in the verb, the mutation's name and its document
together (`GraphQLMutation MutationCall {name, document}`, the document
the constant `readyMutation`), so the name the line prints and the
document the real interpreter posts are one value. The `method` the
JSON form spells as the verb sent is vendor-spelled JSON, which the
entry "The watch state is `watch/<pr>.json`, lists of records, version
1" refused for the reports' enums; its reason, that every report's wire
form and golden would change, does not bite here: the `request` field
is new in this change, with no existing golden to change, and its
`method` echoes the wire as its `path` does, since the field shows the
exact request.

Refused: a dry-run interpreter answering a made-up reply (the number
would be a lie the read-back then compares against); the client's
refusing interpreter, which answers a forbidden failure and exits 3 (a
dry run is done, exit 0, by the Agent UX rule).

Doubts: the mutation's request shows the variables and the mutation's
name, not the document; the document rides the verb unprinted, and the
`--json` form shows the name alone.

## 2026-12-20: A write's 409 or 422 is `Rejected`, typed, for writes alone; the already-open check is a listing

`ApiFailure` gains `Rejected RejectedWrite` (`path`, `status` and a
`reason` of typed facts: the entry "`RejectedWrite` carries typed
facts, composed into words at the stop line alone"), decoded by
`classify` from the reply's body for a request that writes
(`RequestKind` is now the classifier's first argument) and never for a
read, whose 409 or 422 stays `UnexpectedStatus`: the entry "The
request-failure sum keeps the design's six constructors and adds
three" refused the constructor in its Refused line until the
pull-request writes arrived, which is now, and forecast this shape (a
read that sees one is an unexpected status). The body's shape is the
REST troubleshooting page's (a `message`, an `errors` array whose
entries carry a `code`;
docs.github.com/en/rest/using-the-rest-api/troubleshooting-the-rest-api,
"Validation failed"); an entry's `message`, `field` and `resource` are
read where it has them; a body not of that shape keeps its first 200
characters, folded. A rejected write exits 3 (`apiFailureExit`, and
`pullErrorExit` for `PullWriteFailed`), as a pre-check's refusal does,
since nothing was written. The 409 clause is UNCHECKED: no page lists a
409 on the three writes (the REST pulls page's 409s sit in the
merge-result schemas alone, and the create page lists 201, 403 and
422), and the one instance is the client's classifier; the first 409
seen on a write is recorded here. The marks UNCHECKED and UNCERTAIN
are this change's, defined once in the Conduct law of `AGENTS.md`
beside PROPOSED (the plain-words law: a coined word taught once). The
checks rerun's post is a write
too, so the 422 the amended entry "The rerun decision is pure, refuses
an unclassified job, and records the post before the poll" decided for
`(RerunPostFailed (UnexpectedStatus 422))` now arrives as
`RerunPostFailed (Rejected _)`: that arm keeps exit 3 and the `checks
status N` next line with GitHub's message (the first build left the
old arm dead, and a refused rerun fell to the plain GitHub stop,
losing its next line). The already-open check of `pr open` is a
pre-check read, not GitHub's 422: `Pulls` gains `ListOpenPullsFromHead`
(`GET /repos/{owner}/{repo}/pulls?head=OWNER:BRANCH&base=BASE&state=open`,
one request, one page; GitHub holds one open pull request per head and
base, the duplicate's 422 below being its refusal of a second, so one
at most comes, and the plan refuses each the listing answers, one
`PullAlreadyOpen` line each, asserting nothing of the count: the entry
"The already-open refusal's next command follows the saved body").
Reason: the 422 for a duplicate names `OWNER:BRANCH`,
never the number (UNCERTAIN: no documentation page states that 422;
the receipts are the action `peter-evans/create-pull-request`'s match
on the message text "A pull request already exists for" in its
`src/github-helper.ts`, read 2026-12-20, and a 2014 write-up quoting
the body's `errors[].message` as "A pull request already exists for
USER:BRANCH."), so the block's `PullAlreadyOpen PullNumber` and its
next line `pr body N FILE` cannot come from it; the entry "The user's
open pull requests come from one search" refused the unfiltered
listing filtered here, and a listing GitHub filters by head and base
is one request.

Refused: `PullAlreadyOpen` carrying the branch (the next command could
not name N); the 422 parsed for the number (it holds none).

Doubts: the 422 for a head not on the remote is not documented and was
not provoked; it reaches the stop line as GitHub's message.

## 2026-12-20: The pushed-branch check reads git without the network

`Git` gains `CurrentBranch` (`git symbolic-ref --short --quiet HEAD`;
a detached `HEAD` is `Nothing`: git-symbolic-ref's OPTIONS line for
`--quiet` promises a "non-zero status silently", and the 1 the tool
reads is a probe's, a detached `HEAD` exiting 1 with the flag and 128
without on git 2.49.0, re-run by `GitTest`'s detached case on a real
checkout), and `pr open` reads it, then `branchStanding` against
`HEAD`'s commit (the remote-tracking ref `origin/<branch>`, as the last
push or fetch left it). A detached `HEAD` is its own refusal,
`HeadDetached`, with the commit; `BranchNotPushedData` carries
`remoteHead :: Maybe Sha`, so the stop line says where each side
stands. Reason: the tree's form of the check is the no-network one; a
stale remote-tracking ref yields a safe false refusal (nothing
written), and the read-back's head compare, which is checked, catches a
head the remote moved. GitHub's own 422 on a head the remote lacks is
a backstop UNCHECKED: no page states it and no live run provoked it (a
write), the fake answers one by construction; the check that catches
it is the first live 422 on an unpushed head, recorded in this entry
when it comes.

Refused: `ls-remote` (a network round trip outside the API, possibly a
credential prompt); `@{push}` or `@{u}` (a branch with no upstream
errors rather than answering "not pushed": the same probe's `git
rev-parse --abbrev-ref '@{u}'` on a branch with no upstream printed
"fatal: no upstream configured for branch 'main'" and exited 128, and
`'@{push}'` exited 128 too).

Doubts: a branch pushed from another machine and never fetched here
reads as not pushed; the stop line says to push, and a fetch mends it.

## 2026-12-20: `pulls/<pr>.json` holds the body verbatim; no hash

The state file is `{"version": 1, "body": "..."}`, the body as GitHub
last returned it, and `pr body N FILE` compares GitHub's current body
with it by equality. The design's "the last body hash read back" is
patched at the close. Reason (the simplest alternative, argued and not
refuted): a hashing dependency adds a package, a hex newtype and a
codec for a value no agent can act on; git's hash needs a `Git`
operation plus stdin or a temporary file; the text needs nothing new,
keeps one source (the thing compared is the thing saved), stays
readable JSON at 65,536 characters at most, and `Sha` means a commit
id, which a body hash is not.

Refused: `BodyMovedData` with two `Sha`s (the type's meaning); a hash
through `hashable` (its documentation, `Data.Hashable` in hashable
1.5.1.0, the pin's version: "Hashable is not intended for network use
or in applications which persist hashed values. For stable hashing use
named hashes: sha256, crc32, xxhash etc.").

Doubts: a 60 KB JSON string is readable but long; the agent reads it
with `jq -r .body | head -c N`, or in pieces, since the file can hold
65,536 characters and the harness keeps an output past about 30 KB in
a file, handing back a short preview in its place.

## 2026-12-20: `pr ready` decides ours-and-draft from the search, and the node id rides the summary

The number must be among `listMyOpenPulls`'s items (`author:@me
is:open`: not among them is `NotOurs`, whose stop line says "not ours,
not open, or no such pull request"), the item's readiness must be
`Draft` (else `NotADraft`), and the item's `node_id` feeds the
mutation: `PullSummary` gains `nodeId :: NodeId` (a newtype in
`GitHub.Types` with its parser; a search item's `node_id` is the pull
request's own: a live read on 2026-12-20 of this repository's pull
request 6 as a search item and as a REST object, the two `node_id`s
equal). The read-back is the `GET`, compared on the
state and the readiness alone, since `ready` reads nothing else of the
pull request before the write; the mutation's own payload still
showing a draft counts as the readiness differing. Reason: the entry
"The core reads nothing about the logged-in user" anticipated this in
its Doubts line; no new read, one request. A number GitHub lacks exits
3 here, not the 2 of the exit table's row 2 in `docs/agents/cli.md` (a
call naming a pull request GitHub does not have): the search alone
decides, no read of the number asks GitHub, so no 404 arises, and an
existence read would add a request to learn only the exit; the stop
line's third clause, the help's exit line and the row say so.

Refused: `GET /user` and a login compare (a new read for what the
search answers); the mutation's three-request form of the client (the
node id read, the mutation, the read-back inside one effect operation:
the counts stay constants per operation here).

Doubts: a pull request of ours opened a moment ago may not be in the
search yet; the stop line says not ours or not open, and a second call
finds it.

## 2026-12-20: The unchanged body is no write; the body posts normalized; the state is saved after the read-back

`pr body N FILE` reads the file as UTF-8 (strict, `decodeUtf8'`; an
invalid sequence or one cut short at the end is `NotUtf8` with the
offset where the valid prefix ends, `validateUtf8Chunk`'s), normalizes
it (`\r\n` and a lone `\r` to `\n`, trailing spaces and tabs dropped
per line, the blank lines at both ends dropped; idempotent), runs the
text checks, reads the saved body and GitHub's (`BodyNeverRead`,
`BodyMovedSinceRead`), and when the normalized file equals GitHub's
body normalized reports `BodyUnchanged` with nothing sent and nothing
read back: the Errors law's clause "A write whose content equals what
is there already is not a write" loses its PROPOSED mark here, its
first instance, which bounds it to the content compare; a write the
subject's state forbids (`pr ready` on a pull request that is ready
already, `NotADraft`) is a pre-check refusal, exit 3, not an unchanged
write.
Else the `PATCH`, the read-back compared with the pre-write pull
request with the body replaced, and the body saved verbatim. The save
comes after the read-back (the entry "The rerun decision is pure,
refuses an unclassified job, and records the post before the poll"
refused the record written after the poll, keeping a landed write's
record; here the read-back's body is what the next edit compares, so a
read-back that differs leaves the previous content, which the next
edit refuses as moved). `pr open` normalizes the same way before the
post, since GitHub stores what is sent (the entry "A body's lines are
split on the newline": the `\r` is the writing client's).

Refused: normalizing both sides after the post alone (the body sent
would carry the file's `\r`s); a `PATCH` sent for an equal body (a
write with no change, which the law excludes).

Doubts: whether GitHub itself alters a stored body's trailing spaces is
unverified; the read-back compares normalized, so a vendor fold would
pass unseen.

## 2026-12-20: `PullFile` keeps its name and gains its counts; the file statuses keep their prefix

`PullFile` gains `additions` and `deletions` (the fixture and the live
page carry the keys); the block's `File` is not taken (a rename with no
reason, and `PullFile` says more), nor its bare `Added`, `Modified`,
`Renamed`, `Copied` (they collide with `StatusLetter`'s constructors in
`Git.Internal.Output`). The report is the number and the files; the text
form one line per file in aligned columns (the vendor's status word,
`+a`, `-d`, the path through the fold) under a verdict that counts the
files and sums the lines.

Refused: a rename to `File`; the bare constructors.

Doubts: none.

## 2026-12-20: The pr modules follow the checks group; `WriteMode` moves to `GitHub.Write`; `Title` lives on `NewPull`

The modules: `Pull.Types`, `Pull.Failure`, `Pull.State`, `Pull.Open`,
`Pull.Ready`, `Pull.Body`, `Pull.Files`, `Pull.Internal.Prechecks`
(the text checks and the three plans), `Pull.Internal.Wrap`,
`Pull.Internal.ReadBack`, `Pull.Internal.Read` (the shared reads, the
checks' precedent), `Pull.Render`, `Render.Stop.Pull`,
`GitHub.Effect.PullWrites`, `Cli.Pull` (the four specs alone),
`Cli.Internal.PullLine` (what a `pr` command line holds as it is read:
the four line records, their setters and `bodySource`, split off by
topic when `Cli.Pull` crossed the size limit at 520 lines, under the
`Cli.Internal.**` fence; `Cli.Pull` is 392 lines after),
`Console.AgentSessionTools.Command.Pull`; no bare
`AgentSessionTools.Pull`: the block spelled its types module so, and
the tree spells a command's types module `<Command>.Types`; the four
leaves are each a command over effects, each its own module, with no
function shared among them for a bare module to hold (the checks
group's three leaves share the one module `Checks`, the precedent for
the `.Types` form, not a rule that a group has a bare module). This
widens the line of `AGENTS.md` (What a change adds) that a command's
module is `AgentSessionTools.<Command>`: a group whose leaves are each
a command over effects has one module per leaf under
`AgentSessionTools.<Group>.`, the group's module word spelled out where
its command word is a short name (`pr`, `Pull`). `WriteMode` moves
from `Checks.Types`, where the entry "The `checks` group: three leaves,
`--all` the one new flag, `--dry-run` the law's own" placed the checks'
option types, to `GitHub.Write`, beside `WriteRequest`, `WriteMethod`
and `WriteAnswer`, at its second instance (the abstraction rule);
`Checks.Types` re-exports it so the checks' readers are untouched.
`GitHub.Write` is a fifth shared-types module beside the four of the
entry "The shared types are four modules, and `NotFound` carries the
request's path", whose Doubts asked each sibling's header to name the
others: `GitHub.Types`'s header is the one index and lists `Write` as
the fifth; the other headers name none. `Title` with `parseTitle` (one
line, trimmed, not empty)
lives in `GitHub.Pull` beside `NewPull`, whose `title` is a `Title`: a
value with rules is parsed once into its own type, and the dependency
direction forbids `GitHub.Pull` importing a command's types;
`PullRequest.title` stays text, GitHub's value read, not parsed.
`Readiness`, `FileStatus` and `PullFile` gain `ToJSON`, since the pr
reports carry them.

Refused: `WriteMode` left in `Checks.Types` and imported by `Pull`
(a command importing another command's types); `Title` in
`Pull.Types` (then `GitHub.Pull` could not name it).

Doubts: `Pull.Internal.Prechecks` holds the plans beside the text
checks; a fourth Internal module for the plans was one more map line
for one caller each. `Cli.Pull`'s split answers a size limit, which
the session process reads as a signal, not a target; the line records
were a topic of their own before the count said so (each setter
rebuilds its record whole, since the four share field names).

## 2026-12-20: The budgets land at 31 of 31 words and 14 of 16 flags

After `pr open|ready|body|files` the command words are 31 of 31 (the
counter counts a group word once per leaf; the budget's reason text
counts it once per group) and the flags 14 of 16 (`--title`, `--body`,
`--base`, `--draft`, `--current`; `--dry-run` shared and counted once).
This change lands at the budget and does not touch the constant; the
disagreement between the counter and its reason is the next command's
to settle, filed as a ticket at the close. The four topic files of
`docs/agents/` stand at 871 lines against the 650 the entry "The first
milestone audit, one ticket late" set for the four together
(architecture 125, cli 283, testing 281, writing 182 after the review
rounds' docs fixes; 786 at review round 1, cli 240 and testing 239;
723 before this change): the crossing asks the audit's question, which lives
in a ticket of the tracker (the tree names no ticket id: the Output
law).

Refused: raising the constant here (a number read as a target).

Doubts: the next command of any kind crosses the word budget by its
leaf count. (Settled by the entry "The command-word counter counts each
command path once": 21 of 31 under it.)

## 2026-12-20: The wrapped-paragraph refusal is added, lifted from the client's rule

`TextRefusal` gains `WrappedParagraph (NonEmpty Int)`, the numbers of
the lines that continue the line before them, found by
`Pull.Internal.Wrap.continuationLines`: a prose line after a prose line, or
after a list item or a quote; never a line in fenced code, a heading, a
table row, HTML, a rule, or a line indented four columns or more, the
indent counted in columns with a tab reaching the next tab stop of 4
(`tabStop`, a named constant beside `codeIndent`; the spec's Tabs
section: "tabs behave as if they were replaced by spaces with a tab
stop of 4 characters", its second example two spaces then a tab before
`foo`, an indented code block), so one to three spaces then a tab is
code too. A list marker followed by a tab, or by nothing (an empty
item), is a list item too (the Tabs section's example 7, `-` then two
tabs then `foo`, a list item holding code; List items, examples 259
and 261, an empty item inside a list), so `-\tfoo` after a prose line
is not flagged and an empty item inside a list is not read as
continuing the item before; an empty item right after a paragraph
passes unflagged, though the spec reads it as the paragraph's text
(example 263: an empty list item cannot interrupt a paragraph), a
false pass of the conservative kind. The lines are
split as `normalizeBody` splits them (`\r\n` and a lone `\r` are line
ends), so the numbers count the lines the body posts with: the entry
"A body's lines are split on the newline, a carriage return before it
dropped" refused dropping every `\r` (one inside a line hides text),
and the first build's wrap did drop every `\r` before its split, so a
body wrapped with lone carriage returns, which `normalizeBody` sends
as line ends, posted ragged; the wrap now reads the line ends the post
reads. The block rules copy the GitHub Flavored Markdown Spec
(github.github.com/gfm/, version 0.29-gfm, 2019-04-06), its sections
Indented code blocks (`codeIndent = 4`, "four or more spaces"), Fenced
code blocks, ATX headings, Thematic breaks, HTML blocks, Tables, Block
quotes and List items. Reason: GitHub renders a newline in a pull
request body as a line break ("Basic writing and formatting syntax",
Line breaks: "If you're writing in issues, pull requests, or
discussions in a repository, GitHub will render a line break
automatically"), so a wrapped paragraph shows as ragged lines; the
receipt of the miss class is this project's own pull request 6, whose
body is hard-wrapped at about 73 columns. The ticket's comment 1 made
the lift this ticket's call once the premise was verified. The
client's rule is compared item by item and lifted with its nine test
cases, the case that passes among them; its flagged line's text is not
carried (the agent has the file). The Markdown parsers on Hackage were
read and refused: `commonmark` (0.4; `Commonmark.Blocks` holds a
`BlockSpec` per block kind, each with its `blockStart` parser, and
`defaultBlockSpecs` lists the indented code, fenced code, block quote,
ATX heading, setext heading, thematic break, list item, raw HTML,
attribute, paragraph and plain specs) parses a whole document into
blocks over its own tokens and brings `parsec`, `unicode-data` and
`unicode-transforms` with it; `cmark` binds the C library. A block
parser is a dependency of its own for a classifier of six line kinds
that is conservative by design (a line it misreads as prose refuses a
correct body, so it flags less, never more, and a wrapped line it
misses posts a ragged paragraph the agent can still mend), and the
client's rule is the exemplar.

Refused: the check left to the agent (nine sessions typed `wc -c` over
a body; the wrap is the same class of hand check); a Markdown parser
as a dependency (above).

Doubts: a prose line after a list item is read as continuing it, so a
paragraph right after a list with no blank line between is flagged; a
blank line mends it.

## 2026-12-20: `TextRefusal` is one scan with four constructors; the size limit is a constant with an uncertain unit

`PrivateTermFound Hit` carries every hit of every term, the attribution
trailer and the attribution line among the terms (`Private.everyTerm`
holds them), so the block's `HasPrivateTerm PrivateTerm` and
payload-less `HasAttributionTrailer` fold into one constructor and the
block's `PrivateTerm` newtype drops for `Private.Term`; `BodyTooLong
Int` carries the count against `bodyLimit = 65536` (no documentation
page states it; the project's receipt is a body of 89,880 bytes refused;
whether GitHub counts characters or bytes is unsettled, so the pre-check
counts characters until a live refusal says bytes); `WrappedParagraph`;
`NotUtf8 Int`. `checkText` runs them in order, the hits (every line, in
line then term order), then the size, then the wrap, the order the stop
prints and the agent fixes in: a private term must not leave the
machine, the count is one number, the wrapped lines are joined last; a
title gets the hits alone, one parsed line having no size or wrap to
check. The terms are every profile's plus the held ones
(`Scan.scanTerms` over the profiles `located` reads, which now carries
them), the entry "`scan` runs with every profile's terms". An empty
body is no text refusal: `pr body N FILE`'s `BodyEmpty` is
`BodyRefusal`'s, a fact of the file once normalized, with no next
command (the entry "`--base` defaults to the profile's `default-base`;
an empty body opens and never replaces"), since a title is never empty
(parsed) and the open's body may be.

Refused: a second matcher for the pre-check (the scan's is the second
instance's abstraction, already minted); the attribution refusal as its
own constructor (one scan finds it, and the hit names the term).

Doubts: the unit; the first live refusal settles it and this entry
changes. The trigger sits on the path: the stop line of a rejection
whose error names the body asks the agent for the count sent beside
GitHub's message (`bodyNamed` in `Render.Stop.Pull`), and `bodyLimit`'s
haddock names the three places that retire with the doubt (its own
no-page clause, the size sentence under Writes in `docs/agents/cli.md`,
and this line).

## 2026-12-20: The title parses at the command line; the remaining refusals accumulate

`--title T` is a `valued` flag through `parseTitle`, a usage error
naming the flag on a title of two lines or none (exit 2, the parser's
refusal, as `--since`'s is), so `TitleNotOneLine` drops from
`OpenRefusal`. The refusals that remain accumulate: the title's text,
the body's text, then a detached `HEAD`, else the branch not pushed and
a pull request already open from it, every one returned and printed,
then one next line (the already-open one's). The plans are pure
(`openPlan`, `bodyPlan`, `readyPlan`) and total: a two-sided
accumulation joins the refusals of each side, so no impossible state is
trapped.

Refused: first-wins refusals, the client's (the block says every
refusal at once); the already-open listing skipped when a text refuses
(the agent fixes everything in one pass).

Doubts: the listing costs a request on a run that refuses on its text;
one request, and the agent sees the whole picture.

## 2026-12-20: `--base` defaults to the profile's `default-base`; an empty body opens and never replaces

With no `--base`, the base is the profile's `[repository]
default-base`; with neither, a usage stop names `--base` and the key.
The choice is `openBase` in `Pull.Open`, pure (the flag, else the
profile's default, else nothing); the wiring's `baseRequired`
(`Console.AgentSessionTools.Setup`) calls it and turns its nothing into
the usage stop, since the wiring may import a command module and never
`Pull.Internal.*`. No git read of `origin/HEAD` for the API's branch
name. The entry
"`[repository]` is the only required table, and the default base falls
back to `origin/HEAD`" refused a required `default-base` for the tool's
own checkout's sake; `pr open` now needs the key or the flag, the cost
that entry named, carried below, and the merge base alone keeps the
`origin/HEAD` fallback. An empty body after normalization is allowed
at `pr open` (the create page's parameter table lists `body` as "The
contents of the pull request." with no "Required"; the block lists no
such refusal); the flag's help says so. `pr body N FILE` with a file
empty after normalization is refused (`BodyEmpty`, next: none; the
help says so), since a replace that empties a body is a
truncated or mis-redirected file far more often than a wish, and the
state file keeps what was there; `pr open`'s empty body is a flag the
agent typed.

Refused: `origin/HEAD` resolved to a name (a symbolic ref the API does
not take); an empty-body refusal at the open, the client's
`usableBody`.

Doubts: the tool's own checkout opens a pull request only with the key
in its profile or `--base` on the call. An empty string posted as a
body is UNCHECKED (the live reads of 2026-12-20 showed a null body
decodes); the first live open with an empty body is recorded here.

## 2026-12-20: A write's failure exits by its failure; every differing field is named

`pullErrorExit`: `PullWriteFailed` exits by the class of its failure,
read once by `writeFailureClass` in `GitHub.Failure`
(`WriteFailureClass`: `WriteRefused`, `WriteNotTaken`,
`WriteUnanswered`), the reading the stop line's `what` follows too
(`writeWhat` in `Render.Stop.Pull`), so the words and the code never
part. `WriteRefused` (`Rejected`, `Challenged`, `GraphQLErrors`) is 3,
nothing written (the entry "A mutation GitHub refuses exits 3" for the
third); the other two classes go through `apiFailureExit`.
`WriteNotTaken`, a reply GitHub gave before taking the write, nothing
landed: `NotFound` is 2, as a read's is, since the write's target was
not found (no such pull request: one gone between `pr ready`'s search
and its mutation); `RateLimited` and `UnexpectedStatus` are 6.
`WriteUnanswered`, no answer the tool could read, so the write may
have landed: `NoReply`, `ServerError` and `Undecodable` (a 2xx whose
body did not decode) are 6, with `DownloadFailed` and `PagingBroken`
sorted there since neither arises on a write; the retry is safe
because the pre-checks refuse it (`open` meets its already-open
pre-check; `ready`'s retry is refused as `NotADraft`; `body`'s as
moved, the saved body being the one read before the write, with
`pr body N --current` next). `ReadBackDiffered (NonEmpty
ReadBackField)` is 5 with every differing field named, the client's
list reshaped (the block's single field would hide a second);
`PullGitFailed` 6, `PullFileUnread` 2 for a missing file and 6
otherwise, `PullStateUnusable` 6. The stop line's `what` says the
class: `GitHub refused the write`, `GitHub would not take the write;
nothing was written`, `GitHub did not answer the write; it may have
landed`, so the agent reads the retry from the words as well as the
exit; its why is GitHub's own words, a rejection's as `rejectedWords`
(`GitHub.Failure`, beside `describeApiFailure`) gives them, the status
then what GitHub said, since the what says the refusal already:
`agent-session-tools: pr open: GitHub refused the write (GitHub); a
422: Validation Failed; <each error's words>.`; the rerun's stop the
same way, `agent-session-tools: checks rerun: GitHub refused the rerun
(GitHub); a 422: Validation Failed; ...` then `next:
agent-session-tools checks status N`; `describeApiFailure`'s own line
for a rejection, `GitHub refused the write (422): ...`, is unchanged
and serves the reads' stops. `apiFailureExit` itself gains a
third arm, `Rejected` to 3, past the two the title of the entry
"`apiFailureExit` maps `NotFound` to a usage error and every other
failure to unreachable" states: that entry's two reasons (a call the
agent changes; a call the tool could not make) cover no refusal of a
write, which is the exit table's 3. The constructor is not spelled
`ReadBackDiffers`, the `Exit` constructor imported `(..)` across the
tree.

Refused: the client's exit 5 for a write with no clear answer (the exit
table's 6 says retry, which is safe here); a reply that did not decode
read as not taken (a 2xx is GitHub taking the write; what the tool
could not read may have landed).

Doubts: a 5xx on `open` whose write landed opens nothing twice, since
the retry's listing finds it; `body`'s retry re-reads and compares. A
rejection's stop line once carried the phrase twice, the `what` and
then `describeApiFailure`'s line; `rejectedWords` retired the second
(above), and `FailureTest` and the threads stop still pin the
describer's line.

## 2026-12-20: The pr text forms and their words

The verdict line first, `OK:` then what the write did, every write
carrying the same five facts in the block's order through one function
(`writtenWords` in `Pull.Render`: `#N`, `draft` or `ready`, the head's
commit, the base, the url):
`OK: opened #N ready <sha> into <base> <url>` and its `draft` twin,
`OK: marked ready: #N ready <sha> into <base> <url>`,
`OK: body replaced: #N ready <sha> into <base> <url>` and its `draft`
twin (a colon after the verb phrase where the number is not its
object), `OK: the body of #N
is unchanged; nothing sent`, `OK: dry run, nothing sent` then
`request: <verb> <path>` (the checks' verdict is `OK: dry run, nothing
posted`: the comma joins the verdict's two clauses, the dry run and
what it did not do; `sent`, since a mutation is not a post), `OK: the
body of #N read, <n> lines, saved` then the body as an indented block
through the conversation renderer's `bodyLines` (the line end's `\r`
dropped, a control folded), `OK: <n> files on #N, +<a> -<d>` then one
aligned line per file. No next line in a report; the stop lines carry
them. The request line's path is `renderApiPath`'s, with its leading
slash, since `renderApiPath` is the one source of a path's text (the
checks' request line reads it too).

The `--current` text form cuts the body at `currentBodyShown` in
`Pull.Types`, 20,000 characters counted over the indented lines as
printed, each with its newline, the first line like any other: the cut
falls on a line boundary before the first line that would carry the
block past the limit, so a block landing on it prints whole, and a
body whose first line alone passes it prints no line of the body; when
lines are left out the form ends with one line naming them and where
the whole body is (`the 1 line left out is in pulls/<pr>.json under
the state dir, and under --json`; the verb follows the count, `the 102
lines left out are in`; `--json` keeps the body exact). Reason: the
harness keeps an output past about 30 KB in a file and hands the agent
a short preview in its place, so a real body (42,638 bytes on this
repository's pull request 5 in the lane's live run) would never reach
the agent inline; the harness's bound is in bytes and the count is in
characters, so the margin under 30 KB covers a character of more than
one byte (the constant's reason); the watch's cut of a body is the
precedent (`bodyCutLength`, the amendment of the entry "A body's lines
are split on the newline, a carriage return before it dropped").

Refused: the block's `PR #N draft|ready SHA BASE URL` as the first
line (the tree's verdict lines open with the marker word); the whole
body in the `--current` text form (above); the first line always shown
(the bound is on the output whole, so a first line past the limit
would breach it).

Doubts: the cut's length is a judgment under the harness's bound,
named in the constant's reason; a body under it prints whole.

## 2026-12-20: No usage page in this change; the pr helps are written to the contract

The `pr` helps say what each command prints, when to run it, one line
per flag, the exits, the cost and the state file; the workflow
narrative (the push, the skill's stop, the order of the four) is the
usage page's, a ticket at the close, since the page for the writing
commands does not exist yet (the entry "The review reads the decisions
log by heading, and a help's reader reads its usage page with it"). The
entry "A usage page for gate and ps shows one real session beside the
help" refused more help text (the help is the contract, read whole on
every call; a run belongs beside it, not in it), so the `pr open`
help's step narrative is cut to the contract; the group's one-line
typical use stays, as `gate`'s does. One leaf, one exit list: `pr
body` lists its leaf's exits (0, 3, 5) for both forms, though
`--current` can only exit 0, 2 or 6 (one read, no pre-check, no
read-back); the block's own list `(0)` for `--current` merges into the
leaf's under the Modules law (one exit list per command in the spec
module), and the design document's section takes it at the close.

Refused: a `docs/use/` page in this change (the reading commands' page
is another ticket's, and one page may serve several commands).

Doubts: `pr open`'s help is the longest of the four; its lines each name
a refusal the agent must know before the call.

## 2026-12-20: `RejectedWrite` carries typed facts, composed into words at the stop line alone

`RejectedWrite` is `path`, `status` and `reason :: RejectedReason`,
where `RejectedReason` is `GitHubSaid GitHubSaidData`, the record
`GitHubSaidData {message :: Text, errors :: [RejectedError]}`, for a
body of the troubleshooting page's shape and
`UnshapedBody Text` for any other, the text its first 200 characters
(echoed input); `RejectedError` carries the entry's `code`, the vendor
enum `RejectedCode` with the troubleshooting page's six (`missing`,
`missing_field`, `invalid`, `already_exists`, `unprocessable`,
`custom`), decoded by name through `fromName` (the Types law's vendor
enum, no catch-all: an unlisted code fails the decode by name, and the
whole body is then kept as `UnshapedBody`, GitHub's message inside it),
and, where present, its `message`, `field` and `resource` (the names
are the builder's, under the Types law). Nothing composes these into
words but `saidWords` in `GitHub.Failure`, which `describeApiFailure`
(a read's line) and `rejectedWords` (a write's stop, the entry "A
write's failure exits by its failure; every differing field is named")
share; the fixture `rejected-write.json`, its decoder test and the
codes' round trip in `FailureTest` follow the shape. Reason:
the Types law (a refusal's payload is typed facts; `Text` appears only
as echoed input) and the one rendering at the boundary; the first
build's `message :: Text` with `errors :: [Text]` held lines the
decoder composed (`<code> on <field> of <resource>`) and gave
`message` two meanings (GitHub's own, or a body cut to 200
characters). This entry reshapes the fields the entry "A write's 409
or 422 is `Rejected`, typed, for writes alone; the already-open check
is a listing" first gave the constructor.

Refused: the `[Text]` lines kept with the composing moved to the
renderer (a payload of prose is still prose); a `message` that is
GitHub's or the body's by context (one field, two meanings).

Doubts: the entry's fields (`code`, `message`, `field`, `resource`) are
the troubleshooting page's and the community captures' (read on
2026-12-20); a field GitHub adds goes unread until a decoder reads it,
a code GitHub adds drops the body to `UnshapedBody` until a constructor
reads it, and the `--json` form shows what was decoded, not the body.

## 2026-12-20: The dry-run constructors and the write's words are renamed

`WouldOpen`, `WouldReady` and `WouldEdit` become `OpenNotSent`,
`ReadyNotSent` and `ReplaceNotSent` (the answer sum's own word,
`NotSent`; the goldens' tags follow, the branch being unpushed); the
body write carries one word, "replace" (`EditBody` to `ReplaceBody` the
operation, `editBody` to `replaceBody` its send, `replaceBody` the
command to `replacePullBody`, `BodyEdited` to `BodyReplaced` the
report's constructor, `PatchedBody` to `ReplacedBody` the fake's call,
`encodeBodyEdit` to `encodeReplacedBody`), where the first build had
"edit" in the effect and the report and "patch" in the fake beside the
help's "replace"; `Readied` becomes `MarkedReady`, the help's and the
fake's words. The round's other renames, each a reader's "what is X?"
(the reader test): `Written` to `WrittenPull`, `ReadBackMismatch` to
`ReadBackDiffered`, `PullRead` and `PullWrite` to `PullReadFailed` and
`PullWriteFailed`, `NoCurrentBranch` to `HeadDetached`, `TextRefused`
to `OpenTextRefused`, `wrappedLines` to `continuationLines`, `Kind` to
`LineKind`, `ListOpenPullsFrom` to `ListOpenPullsFromHead` the
operation and `listOpenPullsFrom` to `listOpenPullsFromHead` its
function (the fake's `ListedOpenPullsFrom` to `ListedOpenPullsFromHead`
with it), and
`readyMutationName` to `readyCall`, which holds the mutation's name and
its document as one value. The second round's renames, by the same
test: the choosers `pullWritesFor` and `runWritesFor` to
`runPullWritesFor` and `runRunWritesFor` (the effect's `run` prefix, as
their siblings); `withBodyNumber` to `bodyNumbered`, the open's
`withBodyFile` to `withOpenBody` and the body's `withFile` to
`withBodyFile`, with `filesNumbered` added beside them
(`Cli.Internal.PullLine`); the command names `openCommand`,
`readyCommand`, `bodyCommand` and `filesCommand` (`Cli.Pull`); the
fake's `OpenPullsFromData` to `ListedOpenPullsFromHeadData`;
`PullAlreadyOpenData.savedBody` to `savedBodyStanding`
(`OpenFromHead.savedBody` keeps its name, being the body);
`Expected.answered` dropped for a second argument of `differingFields`
and `readBackAgainst`, the mutation's own answer; `heading` to
`titleText` in the test builder `pullFrom`; the test bindings named
for the edit to `replaced` and `replacing`; and the new names
`WriteFailureClass` (`WriteRefused`, `WriteNotTaken`,
`WriteUnanswered`), `writeFailureClass`, `rejectedWords`,
`RejectedCode` with its six (`CodeMissing`, `CodeMissingField`,
`CodeInvalid`, `CodeAlreadyExists`, `CodeUnprocessable`, `CodeCustom`),
`rejectedCodeName`, `parseRejectedCode` and `tabStop`. Reason: the
review table's coinage row (a taught word that names one concrete thing
is replaced by that thing's name) and the plain-words law; one write
with three words is three greps for one event.

Refused: the help's "replace" changed to GitHub's own verb ("update",
the PATCH page's word: a fourth word, and the agent reads the help);
`WouldEdit` kept as the report's name beside `NotSent` (two names for
one answer).

Doubts: `ReadBackDiffered` sits one letter from `ReadBackDiffers`, the
`Exit` constructor imported `(..)` across the tree; their types tell
them apart, a reader's eye may not.

## 2026-12-20: A mutation GitHub refuses exits 3

`PullWriteFailed (GraphQLErrors _)` is `Refused`, exit 3, and its stop
line carries the messages: an HTTP 200 whose body holds `errors` of no
classified type is how GraphQL refuses a write, the reply
`markPullRequestReadyForReview` gives for a pull request that stopped
being a draft between the search and the mutation. Reason: the exit
table's row 3 is GitHub's own refusal of the write; the first build
sent this failure through `apiFailureExit` to 6, "doctor, then retry",
the wrong move for a refusal nothing of the tool's caused. The entry
"`apiFailureExit` maps `NotFound` to a usage error and every other
failure to unreachable" holds for a read: a read's `GraphQLErrors`
stays 6, since a read has nothing to refuse.

Refused: `GraphQLErrors` as 3 in `apiFailureExit` itself (a read's
unclassified error is not a refusal); a read of the pull request after
the mutation to tell the two apart (a request to learn an exit).

Doubts: an unclassified GraphQL error on a write can also be a fault
of GitHub's worded as an error; the messages print, and the agent
reads them before the retry the exit does not suggest.

## 2026-12-20: The already-open refusal's next command follows the saved body

`PullAlreadyOpen` carries `PullAlreadyOpenData`: the number, and
`savedBodyStanding :: SavedBodyStanding`, whether a body of that pull
request is saved in `pulls/<pr>.json` (`BodySaved` or `NoBodySaved`):
the next line is `pr body N FILE` when one is saved and `pr body N
--current` when none is, the stop's why saying which. `pr open` reads
the state file for each pull request the listing answers on this
refusal alone, a local read with no request, in the command beside the
listing (`OpenFromHead {pull, savedBody :: Maybe SavedBody}` is the
fact read; the pure plan maps each to its refusal, one line each, and
takes no first one: GitHub holds one open pull request per head and
base, so one at most comes, and nothing in the code asserts it; the
first already-open refusal's next line is the stop's one next line).
Reason: the theorem's "a result the agent can act
on in one step": `pr body N FILE` on its first run is refused by
`BodyNeverRead` whenever no body of N was read, so the first build's
next line promised one step and cost three.

Refused: `--current` as the next line always (one step too many when
a body is saved); both commands in the why with no next line (the next
line is one runnable command).

Doubts: a saved body that moved since its read counts as saved here,
so that path still takes two steps (`pr body N FILE` refuses as moved
and names `--current`); the refusal reads nothing from GitHub to tell.

## 2026-12-20: The real interpreter sends the built request through one send

`runPullWritesGitHub` sends the request the builder made through one
function dispatching on `request.method`: `RestPost` to `postOne
request.path request.body`, `RestPatch` to `patchOne`, `GraphQLMutation
call` to `postGraphQL` with `call.document` and the request's body as
the variables (`readyCall` holds the name and the document as one
`MutationCall`, the entry "The dry-run constructors and the write's
words are renamed"), so the request the report shows and the request
sent are one value; a parity
case asserts the fixture server saw the request's method and path for
all three writes. Reason: the entry "A pull write answers the request
it did not send, built once for both interpreters" made the request
one source in the builder but not in the send: each interpreter arm
chose its helper by hand, the verb tied to the record by the helper
chosen and `request.method` read by no arm, so the shown request and
the sent one could drift with no test to see it.

Refused: three sends with a test each (the tie would be by test, not
by construction).

Doubts: the GraphQL arm's path is `postGraphQL`'s own (`graphqlPath`),
so the request's `path` for a mutation is the one the helper would use
and the parity case pins it; a second GraphQL write would share the
path and differ in the document alone.

## 2026-12-20: The by-head listing's fixture is a list item

The parity fixture for `ListOpenPullsFromHead` is a pull request as the
listing lists it, in place of `pull-open.json` wrapped in a list: a
LIST item of `GET /pulls` carries no `mergeable` key (live,
2026-12-20, on this repository: `gh api
'repos/<owner>/<name>/pulls?state=closed&per_page=1' --jq '.[0] |
has("mergeable")'` printed `false`; 36 keys against the single
object's 48), and `decodePull` reads `mergeable` with `.:?`, so the
listing decodes; the fixture has the 36 keys with neutral values
(`pull-open.json` less the twelve keys a listing item lacks, the
derivation named in the parity case that reads it,
`listOpenPullsFromHead` in `GitHub.EffectsTest`), and the by-head
listing's haddock in `GitHub.Effect.Pulls` carries the live receipt.
Reason: a fixture has the real reply's shape (the Tests law),
and the wrapped single object had the keys a list item lacks, so the
parity case proved nothing about the listing's shape.

Refused: the listing's reply captured whole (the values are this
repository's own, and neutralized they are the derived item).

Doubts: the 36-key set was read from one listing; a key GitHub adds is
unread until a decoder reads it, and the decoder reads what it reads.

## 2026-12-20: The command-word counter counts each command path once

`ModuleRulesTest`'s counter counts the distinct non-empty prefixes of
the command paths the program's help lists (`wordPaths`): each group's
word once, each command's word once, as the budget's reason text counts
them (the design's map, 24 commands under 7 groups, 31 words). It read
35 of 31 with the transcript group under the old counter, which counted
a group's word once per command; it reads 24 words of 31 now (4 groups
and 20 commands; 21 words at the change's base, counted the same way).
The constant stays 31 and its haddock keeps its sentence, gaining the
re-measurement. Reason: the counter and its reason must count the same
thing (the ticket's law), and the reason's count re-derives as 24
commands and 7 groups at the design's full map, so route 1 keeps the
constant true where route 2 would move it to a command-path count (41
or 45 at the map) and rewrite the reason around the counter, a number
read as a target. The report's line reads `N of 31 command words, one
per path (...)`, each path's words joined by a space, the paths by a
comma. This entry settles what the entry "The budgets land at 31 of 31
words and 14 of 16 flags" left to the next command, the disagreement
between the counter and its reason: that entry's 31 of 31 reads 21 of
31 under this counter (the earlier budget entries' 22 and 23 are their
day's counts under the old one).

Refused: moving the constant to the command-path count (the reason
would follow the counter instead of the counter the reason); raising
the constant to pass (the same).

Doubts: `gate run`, the supervisor's internal command, counts as a
command until the ticket that hides it from the help lands; the count
is 23 of 31 then.

## 2026-12-20: `projects-dir` is absolute, and `[transcript]` is required by both transcript commands

The profile's `[transcript] projects-dir` is an absolute path, `~` not
expanded, through the one rule the gate's `log-dir` already had, lifted
into `parseAbsoluteDir` beside both parsers (its second instance; not
exported: the rule is reached through `parseLogDir` and
`parseProjectsDir`), with `ProjectsDir` the parsed type beside
`LogDir`; `profiles/example.toml`
writes an absolute example path. Both `transcript` commands require the
`[transcript]` table through `tableRequired "transcript" transcriptKeys`,
beside the checks and watch requirements: a missing table is the profile
error naming the file, the table and its keys (`projects-dir`, `prices`),
exit 2. Reason: the tree expands `~` nowhere and the path parser's own
haddock left expansion to its reader, so a `~` path would reach `listEntries`
as written and fail there, naming a path no shell wrote; one rule for every
directory key; the entry "No profile for the origin, and no `[gate]` table,
are profile errors naming what to add" refused a default dir, and a
`ByPath` run without the table would price nothing, a report with every
cost WARN that says nothing a reader wants. The entry "Profile values
stay `Text` until each consumer lands" is amended under this one: the
projects dir follows `recent-runs` and the gate's log dir (typed
`LogDir` with the gate commands) in gaining its type.

Refused: a `~` expansion by the reader (whose home is a guess, and the
tool expands none elsewhere); a default projects dir (a hidden knob);
`ByPath` without the table.

Doubts: every machine writes its own absolute path into its profile,
where `~` would have been one text for every machine; the example
profile's comment says so.

## 2026-12-20: The usage dedupe keeps the last record of a message

`tokensByModel` dedupes a file's assistant records by `message.id` with
the LAST record's usage kept (`Map.insert`, replacing), then sums per
model. Reason: the block said the records of one message carry identical
usage and the first is kept, and the recon refuted it for the subagent
files of harness versions 2.1.217 to 2.1.261: in 1,813 of 1,813 drifting
ids the first record carries a stream-start usage (`output_tokens` 4)
and the last the final one, while every main file and every newer
subagent file carries one usage per message, so last and first agree
there; keeping the last is right everywhere, keeping the first
undercounts every older subagent's output. The design's clause is
patched at the close.

Refused: the first record (the refuted clause); the maximum output
across the records (a second rule for one fact the last record holds).

Doubts: a harness that rewrites a message's usage after its last record
would be read wrong; none has been seen.

## 2026-12-20: A session's spend is its jsonl and every subagent file, with no flag

`transcript usage` sums the main file and every `*.jsonl` under the
session's `subagents/` dir into the session's `byModel`, and always
carries `subagents` (the block's `agents`, renamed for the word the text
form and the help use, so a reader of the text finds the same word in
`--json`; the types `SubagentUsage` and `SubagentName` follow), one
entry per subagent jsonl with its `name` (the file's name without the
extension), its tokens per model and the `description` of its
`.meta.json` when the file is there and holds one; the block's
`--agents` is dropped. Reason: the design's own first line reads the
session "from the session's jsonl & its subagents dir", so the whole is
the subject; a flag that adds the `subagents` field breaks the
narrowing-flag rule of `docs/agents/cli.md` ("such a flag
never adds, removes or reshapes a field", the entry "A flag may narrow
a report to the items that still need the agent's action"); and the
flag budget would stand at 16 of 16 with it, 15 without. The text form
prints the session's lines per model first, then one heading per
subagent (its name, its description in double quotes when known) and
its lines per model under it, in the same columns.

Refused: `--agents` (the rule above); a main-file-only sum (a run's cost
is its lanes' too, and a consumer summing the subagents by hand is the
hand-typed procedure the command replaces).

Doubts: a session with many subagents (165 files in one session on the
machine whose transcripts were read) prints a long text form;
`--json | jq` is the cut.

## 2026-12-20: `Cost` is `Micro` and the report's model is the profile's `ModelName`

`Cost` wraps `Data.Fixed.Micro`, USD to the microdollar: each count
times its price over a million, summed exactly in `Rational` (the price
`toRational` of the profile's `Double`), rounded half-even once by
`round` at `Integer` into `MkFixed`; the JSON form is aeson's number for
a `Fixed` (`3.703701`; a value under 0.1 prints with an exponent,
`9.525e-3`, as aeson prints any number under 0.1, and a jq reader reads
both forms as one number: `jq -n '9.525e-3 == 0.009525'` prints `true`,
the probe of review round 2); the text form is the cent, rounded half-even
again from the micro value. The report's model is the profile's
`ModelName`, which gains `ToJSON` since the report carries it; the
block's `Model` newtype is dropped. A pure module (`Transcript.Types`,
the `Internal` modules) imports `Profile.Types` for it, where a command
or wiring module imports the `Profile` facade: the facade pulls `Files`,
`Token` and the TOML reader into whatever imports it, which a pure
module keeps out of its height; the one pure module that imports the
facade is the stop builder `Render.Stop.Transcript`, as its sibling stop
builders `Render.Stop.Pull` and `Render.Stop.Checks` do, so the stop
builders keep one form and a reader of one reads the others. `Tokens`
keeps its four `Int` fields,
`cacheWrite` the harness's `cache_creation_input_tokens` whole (both
cache tiers at one price: the 1-hour tier summed to 0 over 487,481
records on the machine whose transcripts were read, so the profile's
one `cache-write` price is the 5-minute tier's; the decoder reads the
1-hour count too, `cache_creation.ephemeral_1h_input_tokens`, 0 when
the `cache_creation` object or the count is missing, as on older files,
and the report carries its sum as `cacheWriteOneHour`, each message
counted once as the sums are).
Reason: aeson encodes a `Rational` as `{numerator, denominator}`, which
no `jq` reader wants, and a `Double` is binary, so a decimal amount is
rounded on the way in; `Micro` is the library type that models a
fixed-decimal money value (the Types law: wrapped, never
re-implemented), and `fromRational` at a `Fixed` truncates, so the
rounding is by `round`; two names for one value break one source. The
pages and the spike: aeson 2.2.5.1's `Data.Aeson` page,
https://hackage.haskell.org/package/aeson-2.2.5.1/docs/Data-Aeson.html,
lists `ToJSON (Ratio a)` and `HasResolution a => ToJSON (Fixed a)`, and
the dev shell's ghc printed `encode (37 % 10 :: Rational)` as
`{"numerator":37,"denominator":10}`, `encode (2.1e-6 :: Double)` as
`2.1e-6`, `encode (3.7 :: Micro)` as `3.7` and
`encode (0.009525 :: Micro)` as `9.525e-3`; base's `Data.Fixed` page,
https://hackage.haskell.org/package/base-4.21.3.0/docs/Data-Fixed.html,
defines `Micro` as `Fixed E6`, and the same ghc printed
`fromRational (21 % 10000000) :: Micro` as `0.000002`, the seventh
place dropped; `round` takes the even neighbour of a half, the
`RealFrac` class's `round` on base's Prelude page,
https://hackage.haskell.org/package/base-4.21.3.0/docs/Prelude.html#v:round.

Refused: `Rational` in the report (its JSON form); a `Double` (its
binary rounding of a decimal amount; its exponent printing is not the
reason, since `Micro` prints the same way under 0.1); a cent-precision
`Centi` (a subagent's cost is under a cent); a string for the JSON form
(the one form with no exponent, which a jq reader would have to parse).

Doubts: the cent is a double rounding, micro then cent, each half-even;
a sum of priced models is a sum of micro values, never of cents. The
one `cache-write` price is right while the 1-hour tier is 0: the trigger
on the premise's own path is the text form's WARN line, printed when
the report's `cacheWriteOneHour` is not 0 (`WARN: <t> one-hour
cache-write tokens priced at the five-minute rate`, the cost a floor until a row
prices the tier), since the vendor prices the 1-hour tier at twice
the base rate against the 5-minute tier's 1.25 (its pricing page,
https://platform.claude.com/docs/en/about-claude/pricing); a second
price row is the change when it fires.

## 2026-12-20: A session is found by its id under every project dir, and `SESSION` parses at the command line

`ById` is resolved by listing the profile's projects dir and taking the
first entry, in name order, under which `<id>.jsonl` exists; none is
`TranscriptNotFound`, exit 2; a projects dir that cannot be listed (not
there, or refused) is `ProjectsDirUnlisted`, its stop naming the
profile key whose value the dir is (`[transcript] projects-dir`), the
dir and the disk's own line, exit 6, since the dir is the profile's own
and a file's stop would name a dir as a file. Both reports carry `file`, the jsonl resolved, and
`session`, the id, though the file determines it: the id is the
verdict's word and a reader's key, the path is the next read's, and a
report carries what every consumer would compute the same way
(`docs/agents/cli.md`: a field joins the report so every consumer gets
it computed once). `SESSION` parses at the command line: a value
holding a `/` or ending in `.jsonl` is `ByPath`; else a non-empty
`ById`, its form unchecked. Reason: the harness names a project dir for
the session's start cwd, every `/` and `.` written as `-` (the rule
`ProjectsDir`'s haddock states once; 31 of 33 dirs on the machine whose
transcripts were read match the `/` rule, 33 of 33 the `/`-and-`.`
rule), a session started in a checkout's subdirectory gets its own dir,
and the tree's `checkoutKey` maps `/` alone from the checkout root: the
tool cannot rebuild the harness's name, while session ids are UUIDs
unique across every dir (169 of 169); the Types law parses the
reference once at the boundary, and the design's "the jsonl's base
name" asks no UUID form.

Refused: rebuilding the harness's dir key from the checkout root (the
rule above); a `ByPath` guess when a file exists at the id (an id is an
id).

Doubts: two project dirs holding one id would resolve to the first in
name order; none does today, and the report's `file` says which was
read.

## 2026-12-20: A transcript line is JSON or the file is unreadable; the record kinds are open

`decodeTranscript` decodes a file line by line, each problem its own
constructor of `TranscriptProblem`, the command stopping as
`TranscriptUnreadable` naming the file and which of the session's
files it is: a file with no line at all is `NoRecord` (a transcript
holds at least its first line); a line that is not UTF-8 is
`LineNotUtf8`, naming the line's number, from 1, and the byte offset
where its valid UTF-8 ends, checked before aeson sees the line, the
stop in the tool's words; a line that is not a JSON object with a
`type` string is `LineUndecodable` with the decoder's message (a
partial last line, a session still being written, is refused like any
other: the harness's hooks page, https://code.claude.com/docs/en/hooks,
"Common input fields", says the transcript file "is written
asynchronously and may lag the in-memory conversation", and lists no
record key, so that page documents the location and the jsonl form and
the shapes come from reading real files); under a known type the shape
is lenient on the keys
the sums read and strict on the record's own shape: an assistant
record's `message.id`, `message.model` and `message.usage` are each
`Nothing` when null or missing (the usage too when any of its four
counts is), and such a record leaves the sums and is counted in the
report's `leftOut`, while a `queue-operation` record without its
`operation`, an `attachment` record without its `attachment` object or
its `type`, a count of the wrong JSON type, a `message.content` neither
a string nor an array, a content-array block that is not an object and
a `text` block without its `text` each fail the line, since a known
type in a shape no real file showed is corruption read loud, not a
lenient `Nothing`; a record of any other `type` is `Other` with its
type string (23 kinds in the files read, 7 of them new in one month).
The four discriminators the turn rules read, an attachment's `type`,
an origin's `kind`, a queue operation's `operation` and a user record's
`promptSource`, stay `Text` for the same reason: each is an open set the
harness grows (49 attachment kinds in the files read), and a vendor enum
with no catch-all would stop `usage` on a new kind. The timestamp decodes through aeson's
`FromJSON UTCTime`. A session's subagents dir that is there and cannot
be listed is `SubagentsDirUnlisted`, exit 6, beside `ProjectsDirUnlisted`
(the entry "A session is found by its id under every project dir, and
`SESSION` parses at the command line"): a dir is not one of the
session's files, so its stop names the dir and the disk's own line, no
file kind. Reason: the design's open set (a new record kind
must not stop `usage`); the Errors law (a problem below the effect is
its own sum, `TranscriptProblem`, with typed facts and `Text` only as
the echoed message); a bad line skipped would undercount silently,
where a stop naming the line is the cheap failure the agent re-runs
past.

Refused: skipping a line that does not decode (silent undercount); a
closed kind sum, for the record `type`, the attachment type, the origin
kind, the operation or the prompt source (the harness adds kinds
freely); a usage with a missing count read as zero (a shape no real file
showed, read loud as none); a lenient decode of a line's bytes, an
invalid byte read as U+FFFD under the entry "An echoed line keeps its
characters; only a control that breaks a line is folded" (the harness
writes its records as JSON text, so an invalid byte there is
corruption, not a byte the decoder could not read, and the line fails
naming the byte).

Doubts: a live file's partial last line stops the command; the second
call, a moment later, reads a whole line, and the hooks page's lag
sentence above is the receipt that such a line is a write in progress,
not corruption.

## 2026-12-20: The user's turns come from three channels, printed once with their channels

A `user` record is the user's when it has no `toolUseResult`, neither
`isMeta` nor `isCompactSummary` is true, and either `origin.kind` is
`human` or its text opens with `<command-message>` or `<command-name>`
(a slash command the user typed: the builtin commands carry no origin,
nor do the skill commands of harness version 2.1.220); a
`queued_command` attachment is the user's when `attachment.origin.kind`
is `human`; an `enqueue` is the user's unless its content opens with
`<task-notification>`, `<agent-message` or `<cross-session-message`, the
harness's three tags, a named list with its reason: an unknown tag
prints as a turn, a false positive the reader sees, where a missed turn
is silent. A user record's text is its `message.content` as is when a
string, or, when an array, its `text` blocks joined by one blank line,
a block of another type as `[<its type>]`; an attachment's `prompt` and
an enqueue's `content` are strings, and an array there fails the line.
A message seen in two channels prints once at the earliest time with
`channels` in time order (the block's `channel` becomes a `NonEmpty`):
a queued message's records join into one turn, its enqueue and its
delivery as a queued-command attachment (equal text, within 2 s in
either order: the live run over the session that built the `pr`
commands found an attachment written at or before its enqueue, within
the same second, which a join to the earlier enqueue alone printed
twice) or as the next user turn (a user record whose `promptSource` is
`queued`, equal text, the latest earlier enqueue, however long after:
282 of 323 such pairs on the machine whose transcripts were read lie
past 2 s); a repeat within one channel stays its own turn; the list is
sorted by timestamp, since the user's records are out of file order in
3 of 9 files read; `--since` keeps the turns at or after TIME,
`--last N` the newest N in time order.
Reason: `origin.kind` is present since the oldest file on the machine
and `turnOrigin` only since December, so the latter cannot
discriminate; the two joins are measured, over the 169 main session
files on the machine whose transcripts were read, by a jq probe pairing
every enqueue with every human `queued_command` attachment and every
`promptSource: queued` user record of equal content, the nearest
enqueue's distance in milliseconds (the test-honesty pass of review
round 1): the attachments join within 21 ms in 1,458 of 1,458 matched
pairs, which grounds the 2 s window (the first measurement, 26 of 26
within 2 s, was at whole seconds and admitted gaps to 2.999 s), while
the queued user records lie beyond 2 s in 282 of 323 matched pairs (41
within 2 s, 143 at 2 to 10 s, 117 at 10 to 60 s, 22 at 60 to 600 s, the
widest 253,870 ms; 16 with no equal enqueue), since the harness writes
the user record when the message is delivered at the turn's end, so a
window on that pair printed such a message twice; no enqueue reappeared
in both an attachment and a user record, so a per-channel print would
show every mid-turn message twice; the law the ticket cites (the
transcript read before any summary, across all three channels).

Refused: `turnOrigin` as the discriminator (absent before December); a
per-channel print; a `last-prompt` fourth channel (a copy of the typed
line, a cross-check); one 2 s window over both joins, the queued user
record joining its enqueue only within 2 s as the attachment does (the
build's first rule, refuted by the measurement above: 282 of 323 queued
user records printed twice); the attachment joined to an earlier
enqueue alone (the live run's pair above, printed twice).

Doubts: the harness's tag list is three today; a fourth tag prints as a
false positive until named here; the measured gaps are one machine's,
and a queued user record whose enqueue the harness did not write (16 of
339) prints once, as its own turn.

## 2026-12-20: The transcript text forms and their words

`transcript usage`: `OK: <id> <cost> USD, <n> models, <m> subagents`,
the cost the sum of every priced model to the cent; `WARN:` in place of
`OK:` when a model with tokens has no price row (a model with no tokens
at all costs 0 with or without a row), `(<j> without a price row)`
after the model count; `, <k> records left out` at the end when any
assistant record lacked its id, model or usage (the report's `leftOut`);
then one line `WARN: <t> one-hour cache-write tokens priced at the
five-minute rate` when the one-hour tier's tokens (the report's
`cacheWriteOneHour`, the part of the cache-write tokens written at that
tier) are not 0; then the heading
`model  input  cache write  cache read  output  cost` and one line per
model in aligned columns, the counts right-aligned,
the cost as it is (`WARN no price row` for a model without one); then
`subagents:` and per subagent its name with its description in double
quotes when known, then its lines per model indented two spaces in the
same columns. `transcript turns`: `OK: <n> turns of <id>, <k> shown`,
then per turn a heading line, its time in the fixed form the harness
writes, `2026-12-08T09:00:00.000Z` (three places of the second,
`formatTime` with `%3Q`: time 1.14's `Data.Time.Format` page,
https://hackage.haskell.org/package/time-1.14/docs/Data-Time-Format.html,
lists `%Q` as "decimal point and fraction of second, up to 12 second
decimals, without trailing zeros" and lets width digits stand before any
specifier, and the dev shell's ghc printed `%3Q` as `.100` for a tenth
of a second and `.000` for a whole second, where `%Q` printed `.1` and
nothing), and its channels as the harness's words
(`user`, `queued_command`, `enqueue`) joined by a comma, the same words
a channel's JSON form carries (one source, `channelWord`, so a reader of
the text finds the word in `--json`), and its text as an indented block
through the conversation renderer's `bodyLines`. The flags: `--since
TIME` through the parse `watch` shares, moved to `Cli.Internal.Spec` as
`parseSince` and `sinceForms` at its second instance, as
`parseBoundFlag` was, with the entry "`--since TIME` is RFC 3339 with a
zone" the rule; `--last N` as a `TurnCount` through `parseTurnCount`
beside the type (`readDecimal`, 1 or more; digits past the `Int` bound
refused naming the bound), wrapped by `parseLastFlag` in
`Cli.Transcript`, a refusal naming `--last` and `N`
(`--last: N is a whole number of 1 or more, not 0`). Both flags are the
ticket's block's, decided scope under the entry "The watch's four flags
are decided scope" (its clause: a new command's flags as its ticket's
block declares them);
they select by time, not by what still needs the agent's action, so
they are not the exception the entry "A flag may narrow a report to the
items that still need the agent's action" admits, whose Doubts expected
every later selection flag to say which it is. Reason: the tree's
verdict lines open with the marker word, so WARN stands where OK would,
not in the cost's place; the counts right-aligned read as a table where
a left-aligned count column does not; the cent is what a run's cost is
reported in, the microdollar what `--json` carries for a reader summing
lanes.

Refused: the design's `channel` word per turn (the channels are
several); the time at whole seconds, the conversation renderer's form
under the entry "A body's lines are split on the newline, a carriage
return before it dropped" (its reason was a fixed width over GitHub's
whole-second stamps; the harness writes a fraction, which tells the
turns of one second apart, so the heading keeps the fraction at the
fixed three places that reason asks, where `iso8601Show`'s width would
follow the value and sort the headings wrong as strings); a cost column
left-aligned.

Doubts: the heading's `cache write` and `cache read` hold a space, so
`awk` over the line counts seven fields where six columns stand; the
JSON form is the reader's.

## 2026-12-20: No usage page in this change; the transcript helps are written to the contract

The `transcript` helps say what each command prints, when to run it
(`usage` at a run's close, for the run's cost at its close; `turns`
after a compaction or at a resume, before any summary is trusted, with
`--last N` for the last instruction), one line per flag, how `SESSION`
is typed, the exits, the cost (requests per run 0) and the state files
(none); a `docs/use/` page for the reading commands is a ticket at the
close if the readers route items there (the entry "The review reads the
decisions log by heading, and a help's reader reads its usage page with
it"). Reason: the entry "A usage page for gate and ps shows one real
session beside the help" refused more help text than the contract (the
help is read whole on every call; a run belongs beside it, not in it),
and the entry "No usage page in this change; the pr helps are written
to the contract" landed the pr group under that reason, the receipt
that a group lands without its page when its readers route no item
there. The entry "The review reads the decisions log by heading, and a
help's reader reads its usage page with it" lists what a help keeps (a
flag, an argument's form, an exit, the next command, the request count,
a state file, the line that says when to run the command) and sends the
rest to the page: the turns help keeps what each channel is, in the
words of what prints, since a reader of the headings must know which
records the three words name (an argument's form, in the output's
words), and drops the mechanism (how two records of one message are
told to be one, the window; how a message's records are summed), which
is the page's and these entries'.

Refused: a `docs/use/` page in this change (another ticket's, and a real
session's output on it would be the owner's transcript, which no page
may quote).

Doubts: `transcript usage --help` is the longer of the two; each clause
names a fact the agent must know before the call (what is summed, that
each message is counted once, where the session is looked for).

## 2026-12-20: A fixture is written from real files where no page documents the shapes and a capture would hold private text

The transcript fixtures under `test/fixtures/transcript/` are written by
hand in the shapes real transcripts show, every value neutral: the
record kinds, their keys and their shapes come from reading real files
whole, and the test home that reads the fixtures names the derivation
in its header (`AgentSessionTools.TranscriptTest`). The fixture rule of
`docs/agents/testing.md` gains this fourth source beside the captured
reply, the derived reply and the refusal written in a page's documented
shape. Reason: the harness documents the transcript's location and its
jsonl form and no record key (its hooks page,
https://code.claude.com/docs/en/hooks, "Common input fields",
`transcript_path`), so no page can be the source; a captured transcript
holds the owner's own text and paths, which no tracked file may carry
(the Output law's "nothing internal"); a redacted capture is a
hand-written file whose provenance is harder to state than a written
one's; and the kinds, keys and shapes seen in real files are a receipt
a reader can take again.

Refused: a captured transcript (the owner's text); a redacted capture
(the same file with its provenance obscured); a fixture written from
the design's shapes alone (the design's "the first is kept" clause was
refuted by the files, so the files are the source).

Doubts: a shape the reading missed reads as the fixture does not, and a
new harness version adds shapes the fixture lacks; the live run the
close takes over a real session is the check, and a decoder refusal
there names the line to add.

## 2026-12-20: The transcript modules follow the checks group

The modules: `AgentSessionTools.Transcript` (both commands: locate the
session's files, read them, decode them, the pure decisions, the
reports), `Transcript.Types` (the reports, `SessionRef` and `SessionId`
with the path rules beside them, `TurnCount` with `parseTurnCount`, the
exits), `Transcript.Failure` (`TranscriptError`, its exit, its
description), `Transcript.Internal.Wire` (the record decoders),
`Transcript.Internal.Usage` (each message counted once, the sums, the
price), `Transcript.Internal.Turns` (the channels' rules, the join, the
sort, the bounds, with `sameMessageWindow` and the tag lists beside the
rules they serve), `Transcript.Render`, `Render.Stop.Transcript`,
`Cli.Transcript` (the two specs and `parseLastFlag`) and
`Console.AgentSessionTools.Command.Transcript`; the
`Transcript.Internal` tree has its fence in `.hlint.yaml`
(`AgentSessionTools.Transcript.Internal.**` within
`AgentSessionTools.Transcript` and `AgentSessionTools.Transcript.**`).
Reason: the two leaves share their reads (the same files located, read
and decoded for `usage` and for `turns`), so one module holds both, as
the checks group's three leaves share `Checks` (the entry "The checks
reads the commands share live in `Checks.Internal.Read`"), where the pr
group's leaves, each a command over effects of its own, got one module
each (the entry "The pr modules follow the checks group; `WriteMode`
moves to `GitHub.Write`; `Title` lives on `NewPull`"); the types and the
failures split into their own modules as the checks and pr groups split
theirs, and `Cli.Types` imports `Transcript.Types`, never the command
module (as it imports `Threads.Types`); the path rules sit beside
`SessionRef`, since a helper over one type's constructors lives beside
the type, and each constant sits beside the one rule that reads it;
`parseTurnCount` and `parseLastFlag` stay beside their one caller, since
one caller is a first instance and `Cli.Internal.Spec` takes a parser at
its second (`parseSince` and `sinceForms` moved there at theirs); the
stop builder is a sibling under the entry "The scan renderer and the
stop builders move out of `Render`", since `Render.Stop` stands at 450
of 500 and that entry refused builders past the limit. The paragraph of
`AGENTS.md` (What a change adds) that the pr entry widened now states
the two forms: a group whose leaves share their reads keeps one module
under the group's name (`checks`, `gate`, `transcript`); a group whose
leaves are each a command over effects of their own gets one module per
leaf. Two more lines of `AGENTS.md` changed with this group: the Words
list gained `transcript record`, `user`, `turn`, `channel` and
`subagent` (the entry "The user's turns come from three channels,
printed once with their channels" holds their rules), and the Conduct
law's ruling line, which defined a turn in its own parenthetical ("one
message to the session and its reply"), reads "in the reply to the turn
that rules it", since the list's `turn` is the transcript's (one message
of the user's) and a law line carries no second definition of a listed
word.

Refused: one module per leaf (`Transcript.Usage`, `Transcript.Turns`:
each would import the other's reads or a third module holding them, the
pr form without its reason); a bare `Transcript` module holding the
types (the tree spells a command's types module `<Command>.Types`); the
stop builder inside `Render.Stop` (past the limit); `parseLastFlag` in
the shared spec module (one caller).

Doubts: `Transcript` is 240 lines; a third transcript command that
shares the reads moves them to `Transcript.Internal.Read`, as the checks
group's did, and the `Internal` tree then holds a read beside its
decisions.

## 2026-12-20: A review's readers run on a model other than the builder's

A review round's readers (the law passes, the shape check, the
readability readers and their auditors, the adversarial and test-honesty
passes, the close checklist's reads) run on a language model other than
the one that built the change, where the harness offers one; the
builders and the drafters stay on the session's model, whose priors wrote
the design the change serves. The session-process paragraph of
`AGENTS.md`, which said every session is "the same model as every other",
now says so of the sessions and excepts the readers within one. Reason:
the owner's ruling at this ticket's second review round (2026-12-20):
"just gets expensive & one model reviewing same model seems like it might
make a blindspot". Two reasons in one line. The cost is measured: in this
run a reader on the other model at a medium effort finished in about a
minute on about 85,000 tokens, where a reader on the builder's model at
its highest effort took seven to ten minutes and 150,000 or more, so a
round of twenty readers costs a fraction of what it did. The blind spot
is the owner's argument, not yet a measurement: a reader with the
builder's priors shares the builder's omissions, and a second model reads
with other ones; the effort stays high for the two lenses whose job is to
doubt (adversarial, test honesty) and medium for the rest.

Refused: the same model at a lower effort alone (cheaper, the same
priors); dropping the second reader of the readability row (the audit is
the law's, the model is the lever); the builder on the other model (the
builder's model is the session's, and a build is judged by readers, not
by its own model's second opinion).

Doubts: the other model's readers were not measured against the same
model's on one delta, so what the swap catches is unknown; the next
milestone audit reads the sidecars' auditor verdicts (agree, widen,
disagree, counted per round) as the signal, and a round where the other
model's readers never widen or disagree says the swap bought cost alone.
The harness names its models; when it offers one model only, the readers
run on it and the review table's row says so.

## 2026-12-20: Two run tiers, a filing rule for small findings, the theorem read at milestone closes, and a shipped design section stops being patched

Four changes to the process, one reason. The review table gains a sweep
tier: a sweep run takes one sweep ticket's lines as one pull request and
runs the rows as the table's sweep column says; a ticket run keeps the full
table; the tier is read at pickup. The close checklist gains the filing
rule: a finding whose fix is one line, one header or one export is a line
on the Ready sweep ticket of its kind in the Debt milestone, never a ticket
of its own, the close filing the sweep ticket when none is Ready; a sweep
ticket is taken on the pickup's cadence, two ticket runs then one sweep
run, the fullest sweep ticket first, which the tracker's pickup rule
states; a behaviour fix is never a sweep line, since its red-first test
makes it a ticket. The tickets-against-the-theorem read runs at milestone
closes and at every sweep run's close (the cadence makes that about every
third run); a ticket close judges the tickets it files and re-scopes as it
writes them.
A command's or a shape's design section, once its pull request merges,
moves to the design's history page with one line at its place naming the
pull request, so the live design holds the theorem, the laws, the process
and the blocks not yet shipped; a change to a shipped command is checked
against its ticket's block, the tree and the decisions log. Reason: the
tracker's own counts at the retro after the transcript change's close. Of
76 tickets, 57 were open; each close had filed 4 to 11 and closed 1 to 4
(76 filed and 18 closed over six days), so the backlog grew by about 7 a
day; about 38 of the open were
one-line fixes, header sweeps, pages and splits the reviews had found
outside their change, each minted as a session-sized ticket by the law
that findings become tickets. In that run the build took 1.5 h and the
review and fix rounds about four and a half hours of 7 h 45; the
readability pairs produced 164 of round 1's raw findings (about 110 after
their auditors), nearly all wording, while the behaviour defects came from
the adversarial, test-honesty and law readers (the one HIGH from the first
two; the UTF-8 defect from the cli law pass). The design patch took about
twelve minutes of the close, a drafter and the session's own hand, and
left the document's module map stale by its own precedent; the tool's
help carried a better theorem sentence than the design did. The
tickets-against-the-theorem read took a reader on the other model about
four minutes and the session about twenty to disposition, which answers
the first milestone audit's question, left "as written until a time table
shows what the re-read costs": the read is cheap enough for the sweep
cadence, and this close found two tickets drifted out of scope by other
tickets landing (a third moved for its own rule), which a read "at filing"
alone would not catch. The owner, on reading the counts (2026-12-20): "seems like
cruft is building up and you continue to defer via new tickets instead of
address"; the change-and-revert row already let any session change this,
and the session had filed tickets instead. The cadence and the history
page are the owner's two suggestions on the first draft of this entry,
taken as the project's calls: a count cadence over a milestone cadence
("a regularly cadence debt cleanup (on a ticket count cycle instead of
potentially further & further away milestone cadence)"), since a sweep
ticket "taken when it holds about ten lines" named no one to take it; and
a shipped design as history ("after a design is implemented, the
architecture might be a useful live document, but the initial design is a
historical document"), since a section left live but unpatched is still
read by every session that opens the design for the next command. Debt a
session creates in its own change stays owned by that session: the fix
lanes mend it before the merge, as before; the sweep is for what a review
finds in older text. The debt tickets open at this entry (31, pages and
splits among them, moved to the Debt milestone) stay tickets, taken on
the cadence at the tier their kind says, or folded into a sweep ticket as
lines; the first sweep ticket folded four.

This drops, for sweeps alone, the readability auditor that the entry "A
review's readers run on a model other than the builder's" refused to drop
the same day. That refusal's reason: "the audit is the law's, the model is
the lever", that is, the readability row's second reader is a duty the
law states, and cost is cut by the model swap, not by dropping a read. A
sweep's lines have already had the law's two reads: a reader found each
one and a session dispositioned it at the close that filed it; the sweep
run's one reader is the third read, over the fixes as made, so the duty
is met and the model stays the lever; a ticket run, whose text is new,
keeps the auditor. The shared design sections (the module map, the
profile, the theorem, the laws, the process) stay in the live design and
are patched as before; the history page holds the shipped commands'
sections alone, and the sections of the commands shipped before this
entry move at the first close after it. The sweep tier's law-pass list is
derived by grep, which keeps the entry "The review reads the decisions log
by heading, and a help's reader reads its usage page with it" (a reader
list never typed by hand): derived, but narrower than the `ls` list a
ticket run reads whole, which the Doubts name.

Supersedes: the first entry's Close line ("findings become tickets, never
fixes inside another ticket": a small finding is now a sweep line, still
never a fix inside another ticket) and the design-patch-at-the-close
Doubts of the entries "The module map lists shipped modules only", "The
errors law restated to the tree's taxonomy", "The fix pass's renames", "The
gate types reuse the core's", "The threads report reuses the activity's
element types", "A thread's resolver rides its resolution" and
"`WatchReport` carries `WatchEnding`" (each accepted a stale design section
because a close patch would mend it; a shipped section moves to history
instead, its last patch the one at its shipping close); and the first
milestone audit's deferral of the theorem read's cadence (the time table
above answers it). AGENTS.md stands at 770 lines after this entry against
the audit's 650 (708 before it); the budgets ticket holds the question,
not raised here.

Refused: raising the file budgets to fit the growth (a budget raised to
fit measures nothing; the question stays with the budgets ticket); a fix
inside another ticket (the sweep line keeps each fix reviewable against
its own text); dropping the readability row from ticket runs (its findings
were wording, but the helps and pages are the agent's surface and a ticket
run adds a surface); a vote per row on whether to run it (the tier is read
from the ticket at pickup, not argued per row); a sweep line fixed in
passing by a ticket run that touches its file (the fix-inside refusal
above, and no one would notice the overlap).

Doubts: a sweep's lens set may miss what the pairs caught, so the next
milestone audit counts the misses found in sweep pull requests against
those found in ticket runs; the cadence (two then one) is read from the
two newest Done tickets and is a signal, never a target; a design section
for a command not yet shipped stays live and is patched as before; the
theorem read at a milestone close reads a larger set at once, so the
reader files its proposals as comments for the pickup, as this close did;
a sweep ticket whose lines were judged at filing may still stray as a set,
which the sweep-close read catches; the sweep tier's law pass derives its
document list by grep of the diff, which is mechanical but narrower than
the `ls` list a ticket run reads whole, so a law whose words the diff does
not carry goes unread in a sweep, and the next audit's miss count says
whether that matters.

## 2026-12-21: The process sections move to their own page, and a text finding carries its replacement

The review table, the session process and the close checklist leave
`AGENTS.md` for `docs/agents/process.md`, moved whole (186 lines, the
move verified by diff against the original on both sides; `AGENTS.md`
770 lines before, 587 after with its three pointers); `AGENTS.md`
keeps the words, the laws, the layout, what a change adds, the checks and
the names, and points at the page from its opening paragraph and its
read-first table. The page is a law document like the four topic files,
so the law pass's `ls` list picks up its reader without a hand edit, and
its lines count with the topic files' in the audit (the sum of
`AGENTS.md` and the topic files is unchanged by the move). The move was
made by a line-range script, verified verbatim by diff on both sides,
where the practice is the file-editing tools; the receipt stands in for
the tool this once, and the next move of this size writes the new file
and deletes the range by the tools. One
rule is added to the page's review-table paragraph: a finding inside the
change's scope whose fix changes no behaviour and no string a test or a
golden pins (a haddock, a comment, a page line, a help wording no test
pins) carries its proposed replacement, and the asking session applies it
with the file-editing tools and runs the flake check through the gate
commands, with no builder lane; a finding whose fix changes behaviour or
a pinned string is seen red first, in a lane or by the session's own hand
when it is a few lines. Reason: `AGENTS.md` stood at 770 lines
against the 650-line budget the first milestone audit set, after the two
process entries of 2026-12-20; every
session reads it whole at pickup, and the three process sections are the
part read at pickup and at close rather than at every change; a page of
their own is a reader's whole read, which is the shape the owner's own law
store took (a short law page, a long record). The sum of `AGENTS.md` and
the topic files does not change by the move (the lines are the same lines),
so the budgets question stays with the ticket the entry "The first
milestone audit, one ticket late" opened. The text-finding rule is
measured: the process change of 2026-12-20 took 43 reader findings, 23 of
them with proposed rewrites, and the session applied them by hand in
about ten minutes per pass, where the docs lanes of the earlier rounds
took from fourteen minutes to over an hour with their landings; a text
fix has no behaviour to test, so the lane's red-first duty does not apply,
and the reader's proposed text is already the second read of the line;
the session applying text is the session's own model, which the entry "A
review's readers run on a model other than the builder's" keeps for
builders and drafters. The owner's word on both, at the retro after the
transcript change (2026-12-21): "yeah lets do it".

Supersedes: the first entry's lane line and the entry "A close has a time
table, a reader files its own report, a parse names its library, and a
run gets its own session", where a builder lane was the only hand on the
tree between reviews (a text fix is now the session's own); and the line
"the fix lanes mend it before the merge, as before" of the entry "Two run
tiers, a filing rule for small findings, the theorem read at milestone
closes, and a shipped design section stops being patched" (a text fix
inside the change mends by the session's hand, a code fix by a lane).

Refused: splitting the Laws section (it is the part every change reads
before touching the tree, and it is one read); moving the process page's
rows back into `AGENTS.md` by reference (a session at pickup reads the
page whole, so a copy would be two homes); applying a finding that changes
behaviour or a pinned string without its red seen first (the red-first
test is the law's, and a reader's proposed code has not run; a rename or
an export-list edit that changes no behaviour is on the text side, the
suite its receipt).

Doubts: a fifth law document means a fifth reader in every ticket run's
law pass; the text-finding rule puts the session's own hand on the tree
between lanes, which is allowed while no lane is live and the gate checks
the result, and the line between text and code is "no behaviour and no
pinned string", which a help wording a test pins crosses; a
reader's proposed text can still be wrong in a way only a cold read sees,
which the readability row's second reader still gives a ticket run.

## 2026-12-21: A header says what its module holds, not who uses it

The headers sweep read every module header under `src` (128) and
`test` (47) against one rule: a header says what the module holds (its
types, its functions, its one choice) in the module's own words, never
which module imports it, which command calls it, or what the suite needs
from it. A fact a consumer needs about the module stays; a fact about
the consumer goes. Sixty headers changed, fifty-six for the rule and four
beside them:

| Headers | What they did | Examples |
| --- | --- | --- |
| 41 | named a consumer (nine of them in a sentence on what the suite ties or checks; a tenth such sentence was in a header counted under an omitted export) | `Cli.Internal.PullNumber`'s list of commands |
| 5 | pointed at a wrong sibling | the three gate pure modules |
| 4 | omitted an export | `GitHub.Effect.Pulls`'s paths and search query, `GitHub.Failure`'s write failure class, `GitHub.Internal.Http`'s page size and re-exports, the suite's builders for the `pr` values |
| 1 | claimed a re-export as its own | `Profile`'s bound rule, which is the decoder's |
| 2 | opened the first line with a consumer | `GitHub.Client`, `Text` |
| 2 | had a clause with no verb, read at first as one more item of the list before it | `Gate.Render`, `Ps.Render` |
| 1 | listed consumers that grow | `Render.Conversation` |
| 4 | shared the verbless clause with the two above and took the same wording, its verb restored | `Checks.Render`, `Pull.Render`, `Transcript.Render`, `Watch.Render` (`Render.Conversation`, among the fifty-six, took it too) |

Two renderers narrowed their `Pid` import to the one field they read.
The `fanInLimit` haddock in `ModuleRulesTest` keeps the first measure, at
which the limit (an estimate from the scaffold) was kept, and no later
figure: the suite's own line prints the current measure, and a figure in
a comment had drifted (32 where the line said 78) with nothing failing.
The review's readers then found, in fifty-four of these headers and one
test header beside them, a fact the module did not bear out (a request
count called a constant where it is a function of the count; "every
request" where the tokenless download sends no API version; a login cut
from the conversation renderer's echoed text that it still echoes; "the
parsers that build them" where the parent builds one), an export the
header never named, or a sentence read twice; each took the reader's
wording, by the session's hand in a first pass and by a builder lane in
a second, where the first pass's own wording was read again and the gate
helps gained the test the new law line claims for every group.

Reason: the module map's cut made a header's first line the map entry,
which the map's grep lists alone, and a header that says who imports it
goes stale the day the importer moves. Three of the gate's pure modules
had done so (their reads had moved to `Gate.Internal.Read` and their
writer to `Gate.Supervisor`); so had the conversation renderer's list
and the shared pull-number argument's. Some of the cut clauses came into
the headers with the entry "The module map goes; a module's header is
its map entry", which kept what each map line knew; what a line knew
about a module's importers goes by this rule, and what it knew about the
module stays: each re-export among them is still stated in the
re-exporting module's own header (`Git`, `Gate`, `Ps`, `Render`,
`GitHub.Checks`), so nothing the tree knew leaves it.

The principle applied:

- A sentence whose subject is the module's holdings stays.
- A sentence that names which module or command calls, uses, shares,
  re-exports, ties or checks the module goes; that a value is shared,
  with no sharer named, is a fact a consumer needs and stays.
- A pointer to a sibling that holds the other half (the reads a decision
  is made over, the types, the state file) stays when right, is
  re-pointed when wrong, and is added where a sibling decision module has
  one and this one did not (`Pull.Internal.Prechecks` and
  `Pull.Internal.ReadBack` now name `Pull.Internal.Read`, as the checks'
  decisions name `Checks.Internal.Read`), even where that sibling also
  imports the module (`Gate.Internal.Read`, `Pull.Internal.Read`;
  `Checks.Internal.Read` imports neither of its group's decisions); a
  pointer up to the command module that both holds the reads and calls
  the decision goes (`Git`, `Ps`, `Watch`), since that module's header
  names its Internal modules; a group's Internal module may name its own
  group's commands as its sharers, which its fence fixes.
- A clause naming the wiring (a layer the layers law names) or an
  effect's interpreters (what the wiring installs) stays under the
  writing law's exception: the layer is the reason the module exists, and
  the sentence drifts only with the layers law itself.
- A sentence on what the suite ties goes: the exit lists and the request
  counts are tied once in `AGENTS.md` (Modules, "Derive before
  hand-keeping"), which this change extends with the third tie the cut
  sentences named, a help's state file to the function that builds its
  path, so far stated by the tests' headers and the haddocks of the three
  help constants; the gate helps, which named the file with no such test,
  gain it here, and the `pr body` help's second spelling of its file is
  built from the help constant, so the law line is true of every group;
  the Modules group's "Checked by" line names the command groups' tests,
  where these ties are checked; the parity cases' request counts and the
  command words read from `--help` are stated in `docs/agents/testing.md`.
- A clause naming a consumer that was a module's only stated reason to
  exist is restated as the module's own fact: `GitHub.Client` is the one
  way through the GitHub fence to the HTTP `Client`; `Text` holds the
  shared helpers so no module spells its own.

Four rulings came with the sweep: `Pull.State` keeps its file's contract
(the body saved exact, a later replace comparing by equality and refusing
a body that moved) without the commands that write and read it;
`test/Main.hs` keeps the evidence for running the suite on one thread
(the race it avoids, 6 of 10 runs red), which the tests law's "disabled
at once, with its evidence" asks for, over the writing law's "nothing git
records"; the `fanInLimit` haddock, as above; and the Output law's line
"Every wait goes through the `Clock` effect" and `docs/agents/cli.md`'s
"every wait on a fixed clock" take "timed wait", since the supervisor's
wait on its child and a request's wait on its reply are event waits
outside the effect, as the clock's own header now says of the timed
waits.

Refused: a parser for clauses naming a consumer (the entry "The module
map goes; a module's header is its map entry" refused the same: the
header's wording is a rule for the writer and the reader, not a check);
dropping the right sibling pointers with the wrong ones (a decision
module's reader looks for the reads it decides over, and the pointer is
the module's own statement of what it does not hold); a current fan-in
figure in the haddock (it drifts silently, as it had: the entry "The
first milestone audit, one ticket late" found it stale and set it to the
measure of the day, 32, which the suite's line has since printed at 78).

Doubts: a clause naming a consumer sometimes carries the only hint of a
module's reason to exist, and when it does the reason is restated as the
module's own fact, as `GitHub.Client` and `Text` now state theirs; a
clause naming a layer meets the exception's "cannot drift" only while
the layers law holds, and a change to the layers leaves it stale; the
sentences on what the suite ties told a maintainer a list is pinned by a
test, which the law now says once for each tie and the header no longer
repeats; a pointer re-pointed can go stale again, and the close
checklist's modules-against-headers read is the loop that catches it;
the four renderer headers beside the two the finding named were no line
of this ticket; the filing rule would have sent them to a new headers
sweep ticket, this one being In Progress, and the entry "Two run tiers,
a filing rule for small findings, the theorem read at milestone closes,
and a shipped design section stops being patched" refused a fix inside
another ticket, its reason that a sweep line keeps each fix reviewable
against its own text; they are in this change
because it rewrites the same clause in two of them, so the six are
reviewed against one clause's text, and are named here so the overlap is
seen; four copies left in the old form would state one fact two ways; a
sweep run has one reader over the fixes where a ticket run's new text
has two, and here the round's readers found fifty-four of sixty headers
wanting a second pass, which the next milestone audit weighs against the
tier's saving.

## 2026-12-21: A profile's allow entries scope one of its terms to named paths of the checkout it is in use for

`scan` reads three things: every tracked file as it is on disk, each
line a commit since the base added, and those commits' messages. The
base is the merge base of `HEAD` with `origin/<default-base>`, or with
`origin/HEAD` when no profile is in use or the one in use sets no
`default-base`. With no merge base, every
commit from the root is read. A `[[private.allow]]` table under
`[private]` has two keys: `term`, one of `[private]`'s `terms` spelled
as listed there, and `paths`, one tracked file or more. `scan` allows a
hit of that term when it sits in one of those files, on disk or in a
line a commit added there: the hit is left out of the hits and so fails
nothing, and a scan whose every hit is allowed exits 0. Everywhere
else, in every commit message and in lines added to other files, the
term is a hit as before. The report counts the hits each entry allowed
(an `allowed` line per entry, and the `allowed` list of the JSON form);
a hit on disk and the same line added by a commit count as two. An
`allowed` line comes after the hit lines and holds the entry's paths,
its term and how many hits it allowed, in that order, in aligned
columns. When the allowed hits total more than 0, the verdict line,
the report's first line, counts them before the files and commits
(`OK: 3 private term hits, all allowed, in 2 files and 1 commit`;
`FAIL: 1 private term hit, plus 3 allowed, in 3 files and 2 commits`).
A reader of that line alone must learn that allowed terms are still in
the files, even on OK. At 0 the verdict reads `OK: no private term in
...`, or counts the hits alone. It never says `no private term` when
the scan found a hit (`docs/agents/cli.md`, Output and messages). The
`allowed` line's count is its last column. It carries its noun (`2
hits`), so it stays left-aligned. The entry "The transcript text forms
and their words" refused a left-aligned count column there, since
counts right-aligned read as a table and a left-aligned count column
does not. This count is not a column of bare numbers: it ends its line
with its noun, and nothing follows it. Only the profile in use (the one
`--profile` names, else the one matching the checkout's origin)
contributes entries; the terms stay the union (Supersedes, below). A
hit is allowed
when its term equals the entry's term after case-folding, and both
carry the same `\b` word-end suffix or neither does. Case is folded
since the hit may be another profile's spelling of the same term. A
hit two entries allow counts for the first, in the profile's order. An
entry whose `term` is not in the profile's `terms`, or equals (as
above) one of the two attribution terms built into the tool beside
every profile's list, is refused when the profile is parsed, so no
parsed entry allows a hit of either. One predicate, `isHeld` beside
`heldTerms`, serves the parser and the scan. `AgentSessionTools.Profile`
exports `AllowEntry (..)`, so code outside the parser can build an
entry, as the tests do. So the decision `allowHits` (in
`Scan.Internal.Allow`, below) also allows no hit of those two terms,
whatever entry it is handed. An empty text in `paths` is refused at the
same parse. A path that is not a tracked file the scan reads stops the
scan before any file is read, with one stop line per path and exit 2.
An entry naming an untracked path allows nothing today, but it would
allow the term in a file added at that path later. A tracked symbolic
link's path counts as such a file. A commit that adds a link puts the
link's target in an added line under the link's path (the scratch case
in `ScanTest` shows it), and the scan reports that hit; with the link
refused as an allow path, as an earlier commit of this change had it,
no entry could allow that hit. So an entry naming a link allows the
hits in the lines commits added to the link; the link's content on
disk is skipped and counted, as before. A submodule's path counts as
not such a file: git tracks a submodule as one gitlink entry at its
directory path (`gitsubmodules(7)`), its one added line is git's
`Subproject commit <sha>` line, and the scan reads no file in it, so an
entry naming one would allow nothing and say nothing. So the scan
stops rather than skip the entry; the profile is the user's to fix.
The stop carries what git tracks at the path (nothing or a submodule:
`AllowPathNotAFile`'s `kind`, a `Maybe TrackedKind`), so its why names
the case and the fixes that apply. The stop line's parts
(`docs/agents/cli.md`, Output and messages):

- what: `the allow entry for the term <term> names a path that is not
  a tracked file the scan reads`;
- where: the path;
- why: the scan reads no file at that path, so nothing was scanned;
  then the case. For an untracked path: that git tracks nothing there;
  what a path must be (one tracked file as git spells it from the
  checkout root, with no `./`, no glob and no directory); that the
  entry would allow its term in a file added there later, with no stop
  to show it; and the three fixes (fix the path, drop it from the
  entry, or add the file to git where git can take it: `git add` adds
  nothing at a directory of tracked files, and refuses a path inside a
  submodule). For a submodule: that git tracks one there and the scan
  reads no file in it, so the entry allows nothing; and the two fixes
  (name a tracked file instead, or drop the path from the entry).

The stop is `ScanError`'s constructor `AllowPathsNotFiles`, a fault
only the command can see, as `checks`' `ClassifyJobNotOnRollup` is.
Like that one, it wraps no read's failure, which the entry "The errors
law restated to the tree's taxonomy" did not foresee. The fault is the
profile's, yet it is not a `ProfileError`. Whether a path is a tracked
file is known only once `scan` lists the tracked files, after the
wiring has parsed the profile. So the command raises it. It
exits `UsageError`, as `ClassifyJobNotOnRollup` and a profile error
do; `AGENTS.md`'s error-sum line now names such a fault. This widens
the stop-line law of `AGENTS.md` (the stop line, in the Words list)
and of `docs/agents/cli.md` (Output and messages): an error that names
several paths prints one stop line per path, as several refusals print
one each; `Console.AgentSessionTools.Finish` and `Render.Stop` say the
same, and `docs/agents/writing.md` says only that each stop line is
rendered once, by `renderStop`. The stop's words live in `scanStops`;
`describeScanError`, exported with no caller since the scan's first
commit, is dropped. The checks a posting command runs on its text
before posting (`checkText`) take no allow entries and refuse an
allowed term as before: a posted text has no path. The `scan` help
says what it scans, when to run it, what it prints and the exits, from
the contract the entries "No usage page in this change; the pr helps
are written to the contract" and "No usage page in this change; the
transcript helps are written to the contract" followed for their helps,
with no hand-written exit code in its prose (the exit table in
`docs/agents/cli.md` names the cause, a path that is not a tracked file
the scan reads). Two clauses go beyond that list and stay because they
bear on the exit, since what the scan allows decides 0 against 1: that
the profile in use can allow a term in named tracked files, and what is
never allowed. The match rule, the count rule and the output's columns
are the usage page's, and `scan`'s `docs/use/` page is a ticket at the
close. The entry "A usage page for gate and ps shows one real session
beside the help" refused help text beyond the contract; these two
clauses are the exception, and the rest of the help keeps to it.

Reason: a project whose package file must carry a maintainer address
(the first such case was a cabal file) failed `scan`, and so could not
push, unless the term was dropped from every profile.

The example profile keeps `terms = []` and shows the table commented,
as it shows `setup-steps`. Its sample's term is not in `terms`, so it
is refused if uncommented as is, and no scan looks for it unless a
profile lists it: the entry "The example profile lists no private
term" still holds.

The added-lines read now runs with `core.quotePath=false` and drops the
tab git appends to the `+++` header of a path holding a space (no git
page documents the tab; GitTest's spaced-path case shows it), so an
allowed path with a space or a non-ASCII letter matches its own added
lines. A path git still quotes (one holding a quote, a backslash or an
ASCII control character; `git-config(1)`, `core.quotePath`) is matched on
disk, where `git ls-files -z` names it raw (`git-ls-files(1)`). Its
added lines keep git's quoted header and stay hits, so nothing is
hidden. Such a header begins with a double quote (`quotedByGit`, beside
`AddedLine`), and `allowHits` allows no added line under one. That
holds even when an entry's path is spelled with git's quotes: a tracked
file whose name is that quoted text is a different file. The read also
sets `diff.suppressBlankEmpty=false` (`git-config(1)`), git's default,
over a checkout or user config that turns it on. With it on, git prints
an empty context line with no leading space. `parseAddedLines` keys on
that space, so it would drop the hunk's added lines after that line. A
term added there in one commit and removed in a later one would then
pass: it sits in no file of the tree, only in an added line. The read's
exposure to this setting, and to `log.showRoot` below, is older than
the allow entries, and the entry "Two run tiers, a filing rule for
small findings, the theorem read at milestone closes, and a shipped
design section stops being patched" refused a fix inside another
ticket's change, since a fix filed as its own line on a ticket that
gathers small fixes is reviewed against its own text. Both are fixed
here because each is one `-c` key in the argument list this change
already rewrites for `core.quotePath=false`, and an added line can be
allowed only if git prints it and `parseAddedLines` reads it. So each
key is reviewed against this entry's text. The hit lines' fold through
`plainText` (a control character or a line separator in a path or a
term shown as `?`) is an older gap fixed here the same way: this change
rewrites the renderer's lines, and the `allowed` lines it adds go
through the same fold.
`log.showRoot=true` (`git-config(1)`), git's default, is set the same
way over a config that turns it off. With it off, git prints no patch
for the root commit. With no merge base, every commit is read, the root
included, so a term the root commit added and a later commit removed
would pass; a root commit merged into the range loses its patch the
same way. Like `diff.suppressBlankEmpty`, it is a config that changes
the form of the patch.

The two allow decisions, `allowPathsNotFiles` and `allowHits`, are
`Scan.Internal.Allow`, fenced, since a pure decision its public parent
calls lives under `X.Internal.*` (`docs/agents/architecture.md`, Module
rules). The scan's report, with `scanExit`, is `Scan.Types`, as every
sibling `<Command>.Types` holds its report with its exit function.
`Scan.Types` also holds the hit and allow types, which the report
carries and the allow decisions read and return. It holds
`matchableFile` beside `HitSite` too, since a helper over a type's
constructors lives beside the type (the Bindings law). `matchableFile`
says which file an entry can name for a hit. By the same law `isFile`,
which says which tracked kinds are files the scan reads, and
`allowEntryMayName`, which says which kinds an allow entry may name,
sit beside `TrackedKind` in `Git.Internal.Output`; the scan's file
fold (`scanFile`) uses the first and the allow decision the second.
The input, the error and
`scanErrorExit` stay in `Scan`, beside the command, as every sibling
keeps its input there and `ps` keeps its error. The Internal module
imports its types from `Scan.Types`, not from `Scan`, so there is no
cycle; `Scan` re-exports them for its callers.

Supersedes: in part, the entry "`scan` runs with every profile's terms;
`--profile` picks the base only": `--profile` now picks the base and the
allow entries; the terms stay the union.

Refused: entries from every profile (another checkout's paths would be
untracked here, an error on every scan); entries only when the profile's
origin matches the checkout (CI's `scan --profile example` runs in a
checkout whose origin is not the example's, and the flag exists to name
the profile when the origin cannot); a missing path as a warning (a
renamed file would leave the term free at a path nobody checks); a glob or
a directory in `paths` (one file per path is what was asked, and a pattern
widens on its own as files are added); letting a submodule's path in
`paths` pass the stop (git tracks a submodule as one gitlink entry at
its directory path, `gitsubmodules(7)`, so the scan reads no file in it
and the entry could allow nothing; it stops the scan as an untracked
path does; a symbolic link's path was refused with it until the review
found that refusal left a link's added line a hit no entry could
allow, above); allowing commit messages (a message
is not a file the project chose to carry the term in); a term in the
example profile allowed in `profiles/example.toml` itself (a scan of this
tree with no `--profile` runs under this tree's own profile, not the
example, so on a machine with the example installed the example's entry
would not apply and the term in that file would be a hit).

Doubts: `--profile` can narrow the scan again, in one way: a profile that
lists a term and allows it at a path this checkout tracks allows that
term there when `--profile` names it. The superseded entry refused two
narrowings: an accidental one (the named profile's terms alone), and a
flag to narrow on purpose, since no consumer asked for a scan that sees
less. This narrowing is deliberate, needs a profile written to allow
that very path, and has a consumer: the cabal file of the Reason. A
term listed by another profile with a different word end, or a broader
term that also matches the line, is a different term and stays a hit.
A path is matched as git spells it, so `./a.cabal` is refused as
untracked rather than normalized. The paths are `FilePath`, as
`TrackedFile.path` is, with no type of their own. The entry "Profile
values stay `Text` until each consumer lands" asks for a type once a
consumer reads a value, and `scan` now does; but the one rule such a
type would hold, that the path names a regular or executable file or a
symbolic link git tracks, as spelled, needs git, which the parser does
not run. Unquoting
git's C-quoted `+++` header would let a quoted path match its added
lines too. It is the next step when an allow entry first names such a
path; a TODO beside `fileOf` in `Git.Internal.Output` marks it, and
says to drop `matchableFile`'s rule against quoted headers in the same
change. Until then no stop line says why such a path's added-line hit
stays. The stop for a path that is not a tracked file the scan reads
names the entry (its term and its path), not the profile file the entry
sits in, though the stops raised when a profile fails to parse name the
profile's file: the scan's input holds entries, not the profile, and
carrying the file into the input and the stop is a change of its own.
The stop's `kind` is a `Maybe TrackedKind`, which admits a file kind or
a link, which no stop carries; the stop builder names such a value as
the tool's own fault. `scan --help` runs to ten lines. Two of its
clauses (what is allowed, what never is) go beyond the help contract,
and they stay because they bear on the exit. When no profile is in
use, no entry is read and the report does not say so; a line naming
the profile in use, or that none is, is a change of its own. No CI job
scans the tool's own tree with an allow entry; only the test suite
exercises allowing.

## 2026-12-22: The census modules follow the pr and transcript forms

The modules: `Census.Scripts` (the `scripts` command), `Census.Commands`
(the `commands` command), `Census.Types` (the rows, the class sum, the
two reports with their exit functions, the option records),
`Census.Failure` (`ScriptsError`, `CommandsError`, their exits and
descriptions), `Census.Render`, `Census.Internal.Table` (the generic
rows and the whole table), `Census.Internal.Classify` (the multi-label
match and the class rule), `Census.Internal.Scripts` (the script rules)
and `Census.Internal.Commands` (the credential filter, the table over
the commands, the samples); `Cli.Census`, `Render.Stop.Census` and
`Console.AgentSessionTools.Command.Census`; the fence line for
`Census.Internal` in `.hlint.yaml`; the tests `CensusTest` (the public
surface on the fakes) and `Census.DecisionsTest` (the pure decisions,
named under `Census.` so the Internal-module fence admits its imports).
No bare `AgentSessionTools.Census` module: the ticket's block sketched
one module, and the two subcommands, `scripts` and `commands`, are each
a command over effects of their own with no read shared between them,
so they take the pr form, one module per subcommand and no parent
module (the entry "The pr modules follow the checks group; `WriteMode`
moves to `GitHub.Write`; `Title` lives on `NewPull`"), where the
transcript group took the checks form for its shared reads, one parent
module holding them. `ProcedureName` is `Profile.Types`'s, which exists and is
exported through `Profile`; it gains `ToJSON` there, since the commands
report carries it (the `ModelName` precedent), and the second newtype
of that name in the ticket's block is not minted (one source).
`ProcedureClass`, `ScriptRow` and `ProcedureRow` land in `Census.Types`
with the field names the ticket's block gives; the deviations from that
block are each their own entry below (`runDir` a `Maybe`, a fenced
block's opening line carried on `FencedBlock`, the error sums).
`Render.Stop.Census` is its own module, since `Render.Stop` stands at
498 of its 500-line limit. Reason: the architecture page's two forms
for a group, and the record that a group's types module is
`<Command>.Types`.

Refused: one module for both commands (the sketch in the ticket's
block: the two share no read, so a shared module would hold two
unrelated commands); a second `ProcedureName`; the stop builders inside
`Render.Stop` (past the limit).

Doubts: four Internal modules for two commands is one more map line
than the transcript group's; each holds one topic the other three do
not, so none was merged, `Census.Internal.Classify`, the smallest at
42 lines, included.

## 2026-12-22: `notes-root` is absolute, `procedures` and `skip-dirs` are optional, and `[census]` is required only by `census scripts` without a `DIR`

`[census] notes-root` is an absolute path, `~` not expanded, through
`parseAbsoluteDir` beside the log dir's and the projects dir's parsers
(its third instance, still not exported), into `NotesRoot`; the example
profile writes an absolute path, and its comment no longer says the
value is stored as written. `procedures` is optional (no rows when
absent: the generic rows in code serve a profile with no project rows),
and a new optional key `skip-dirs` holds regexes over a directory's own
name, through `parsePattern` like the rows'; a `censusKeys` list joins
the others in the decoder and `Setup`. `census scripts` with no `DIR`
requires the `[census]` table through `tableRequired` (the profile error
naming the file, the table and its three keys, exit 2); with a `DIR`,
the table is read when present for its rows and its skip patterns, and
its absence is no error. `census commands` requires `[transcript]`
whole through `transcriptTableRequired`, prices included, as the entry
"`projects-dir` is absolute, and `[transcript]` is required by both
transcript commands" set one rule per table; it reads `[census]` when
present for its rows. Reason: one rule for every directory key (the
entry above), and the tree expands `~` nowhere; a table whose only
required key is the root lets a profile hold a root and no rows. The
entry "Profile values stay `Text` until each consumer lands" is amended
under this one: `notes-root` no longer stays `Text`.

Refused: a required `procedures` (the generic rows serve without it);
the machine's skip names in code (`repo`, `tree`, `ws`, `extract` and
`*snapshot*`, the names the walkers skipped: one owner's notes layout,
so profile data under the theorem's generic test; the walkers are the
two shell scripts outside this tree that took the census by hand
before these commands, one over the run notes' scripts and one over
the sessions' commands); a `~` expansion.

Doubts: every machine writes its own absolute root; a `census scripts`
run with a `DIR` under a profile that has no `[census]` table classes
nothing as `Project` and skips nothing by name, so the report's verdict
line opens `WARN` and says so (the entry "What review round one found
in the census commands").

## 2026-12-22: The scripts walk never follows a link, never enters `.git`, and passes over a checkout and the profile's skipped names

`census scripts` walks the root one level at a time through
`listEntries` and the new kind read (`pathKind`): a symbolic link is
never followed nor listed, whatever it points at; `.git` is never
entered; a directory below the root whose entries hold `.git` (a
checkout inside the notes) is passed over whole; a directory whose own
name matches a `[census] skip-dirs` pattern is passed over whole; the
root itself is walked whatever it holds. A `DIR` the call names is
checked to be a directory first (a link to one is refused too). Reason:
a spike before the build showed `doesDirectoryExist` answering
true for a link to a directory, so the tree's `listFiles` would walk
into linked trees and loop on a cycle; a checkout inside the notes
holds a project's files, never a session's scripts; the machine's
names are profile data.

Refused: `listFiles` with pruning (the entry "`Files` lists one level
for the process table" refused a knob on it; the walk needs kinds it
does not see); following a link named as `DIR` (one rule for links).

Doubts: the root's own `.git` entry is skipped but the root is walked,
so a checkout named as `DIR` is censused as notes; a `skip-dirs`
pattern matches the name alone, so two directories of one name under
different runs are both skipped.

## 2026-12-22: What `census scripts` counts, and what a row carries

A file is a script when its name ends in one of `.sh .bash .zsh .py
.sql .awk .jq .mjs` or its kind is executable; never when its name ends
in one of `.lhs .hs .purs .json .md .png .o .hi .sample`, whatever its
bit; never when binary (a NUL in its first 8000 bytes); never a link;
never a socket, a named pipe or a device (`OtherPath`; the entry "What
review round one found in the census commands"); and a candidate whose
read finds nothing at its path is left out without an error, as the
scan leaves out a tracked file gone from the disk: a file gone between
the listing and its read. The binary rule's `isBinary` and
`binaryWindow` move from `Scan` to `AgentSessionTools.Text` at their
second consumer. The walker (the shell script outside this tree that
took the scripts census by hand before this command) skipped compiled
executables alone; any NUL now marks a file binary. The first live run
met a unix socket under the notes: the `directory` package's
`doesFileExist` answered true for it
("returns True if the argument file exists and is not a directory", its
`System.Directory` page), its execute bit made it a script, and its
open failed as nothing there; the walker's `find -type f` never saw it;
the kind read now tells a socket apart, and the rule for a read that
finds nothing stays as the guard for a file gone since the listing.
A fenced block of a `.md` file follows the code-fence rule the tree
already held in `Pull.Internal.Wrap`, shared at this second instance (the
entry "What review round one found in the census commands"): it opens at a
fence of three or more backticks or tildes after up to three spaces of
indent, its tag the info string's first word, and closes at a fence of
the same character at least as long (the CommonMark Spec 0.31.2,
section 4.5 Fenced code blocks, which the GitHub Flavored Markdown
Spec, 0.29-gfm, carries as its Fenced code blocks section; the entry
"The wrapped-paragraph refusal is added, lifted from the client's rule"
read the Markdown parsers on Hackage and refused them as a dependency);
a block still open at the file's end is dropped; it counts when its
tag is empty or one of `sh bash shell zsh console` and a row of the
table matches its body. A file's hint is the first line that is not a
shebang, a `#` comment, blank, `set -`, `import `, `from `, `"""` or
`cd `, as the file spells it, cut to 90 characters; a block's hint is
its first line that is not blank and does not open with `#` or `//`,
cut the same. The row's `runDir` is the first path segment under the
root, `Nothing` for a file directly under the root (a deviation from
the `Text` of the ticket's block: the walker named such a file by its
own name, a defect); its `kind` is `WholeFile` or `FencedBlock <line>`,
the opening fence's line, a field the ticket's block lacked (a fenced
block's `file` alone cannot be found again). The report carries the
rows in walk order, the rows per class (every class, zero included) and
per run dir, the verdict line first. Reason: the walker's rules, ported
item by item from its classification, run-dir, hint and Markdown rules;
the Types law for the two shapes the ticket's block left out.

Refused: the walker's `markers=` and `lang=` columns (not in the
ticket's block, no consumer named); a second root for a private bin dir
(the ticket's block walks one root; a second run serves); the walker's
EDIT set as a class (an owner's python-edit idioms, not a generic
rule).

Doubts: a `.md` file is read whole for its fences, so a large notes
file costs its size; the tag list is the walker's and a block tagged
`fish` or `ps1` is not counted; a fence inside a list item indented
four or more spaces, or inside a block quote, is not read, since the
code-fence rule reads lines, not container blocks, so such a block is
not counted.

## 2026-12-22: One procedure table serves both census commands, and a class is read Project, then GitHub, then shell, then one-off

The table is the generic rows in code (each a name, a class
`GenericShell` or `GenericGitHub`, a pattern through `parsePattern`,
and, where one of the tool's commands covers the procedure, that
command's path, printed in the text form and carried in the JSON; the
entry "What review round one found in the census commands"), then the
profile's rows as `Project`, then one derived `Project` row named
`notes-root` whose pattern is the root's path escaped literally; a
profile row named as a generic row or as `notes-root` is refused when
the table is built, exit 2, the profile being what to fix (the same
entry). The patterns compile case-sensitive with multiline on, so `^`
fires at every line start of a multi-line command and a negated class
stops at a newline (regex-tdfa's `Text.Regex.TDFA.Common` page:
`defaultCompOpt` has `caseSensitive` and `multiline` true, and under
multiline "a `^` anchor matches the null string after any newline" and
"inverted bracket expressions `[^` and `.` never match newline"). A
command's procedures are every row whose pattern matches it (the
multi-label match: a chained command counts for every procedure it
holds). A file's or a block's class is `Project` when any project or
derived row matches its content, else `GenericGitHub` when any
`GenericGitHub` row does, else `GenericShell` when any `GenericShell`
row does, else `OneOff`: the order the walkers used (the two shell
scripts outside this tree that took the census by hand before these
commands: the scripts walker over the run notes, the commands walker
over the sessions' transcripts). The 40 generic rows are the commands
walker's table ported, 39 as ported and one more since review round two
split one: the nine gh rows (`gh-bot-comment-poll`,
`gh-review-threads`, `gh-ci-status-poll`, `gh-ci-failed-log`,
`gh-ci-rerun`, `gh-pr-files-paginate`, `gh-pr-open-edit`,
`gh-pr-review-merge`, `gh-pr-read`) and the thirty-one shell rows
(`detached-gate-launch`, `exit-marker-wait`, `bounded-poll-loop`,
`timestamp-read`, `git-merge-resolve`, `git-commit`, `git-push`,
`git-stage-hunk`, `git-read`, `sandboxed-home-test`,
`spike-scratch-dir`, `transcript-jsonl-mining`, `tool-results-read`,
`python-inline`, `notify-send`, `mermaid-render`, `curl-external`,
`process-inspect`, `heredoc-write`, `tmp-log-tail`, `code-search-read`,
`memory-file-maintenance`, `claude-hooks`, `nix-shell-tool`,
`hspec-eval-comment`, `nix-develop-wrapper`, `git-write-ops`,
`git-fixup-autosquash`, `jq-json`, `shell-for-loop`, `tmux-send-keys`),
with these edits: the five rows that held the walker's escaped-newline
alternative `(^|[;&|] *|\n *)` take `(^ *|[;&|] *)` (`timestamp-read`'s
is `(^ *|[;&|(] *)`, the `(` kept in its class), since a written `\n`
is not a newline to regex-tdfa and `^` already fires after one (spiked
under regex-tdfa 1.3.2.3: the pattern `a\nb` matches `anb` and not
`a<newline>b`, and `^b` matches `a<newline>b`; the translation case in
`Census.DecisionsTest` pins it);
`gh-bot-comment-poll`'s bot login becomes `[a-z0-9-]+\[bot\]`;
`exit-marker-wait` loses its ticket-named third alternative and
`spike-scratch-dir` its `[Ss]pike` (one owner's vocabulary);
`hspec-eval-comment` and `nix-develop-wrapper` ship as `GenericShell`
(ghciwatch's eval comment and nix are public tools' features, however a
sample spells them); the three rows naming the harness's own paths
(`tool-results-read`, `memory-file-maintenance`, `claude-hooks`) ship as
generic, since the harness is the tool's subject. Review round two split
the walker's create-or-edit row by verb into `gh-pr-open-edit` (create,
edit, ready: covered by `pr open`) and `gh-pr-review-merge` (comment,
review, merge, close: no cover), took `pkill` out of `process-inspect`
and the cover off `bounded-poll-loop` (the entry "What review round two
found in the census commands"). The walker's
twenty-four project rows (the org-named repository row, the lint
server's endpoint, the owner's tools and law store, the run-notes dir
now derived from `notes-root`, and the work repository's build, test,
migration, golden, dependency, dev-shell and database rows) live in the
machine's profile as `[census.procedures]` rows, each with its
`pattern` and, as its `logic`, the file outside this repository that
implements the procedure; its eight vendor and private-host rows and
four one-off rows ship nowhere (a vendor row an owner wants is a
profile row). Reason: the ticket's rule that a ported generic row holds
no org, repository, owner-tool or private-path term, and the ticket's
evidence that the walkers had classed a public tool's feature
(ghciwatch's eval comment, nix) as the project's; one table for both
commands keeps one match rule.

Refused: two tables (a scripts class set apart from the commands
table, as the walkers had); a `OneOff` row (it is the class of a text
no row matches); the walker's list of the project's own words in code
(every alternative names the project or a vendor).

Doubts: `git-merge-resolve`'s `conflict` and `python-inline`'s
`python3` match broadly; the generic rows are the ones the walkers knew
on their day, and a command the sessions type later is a row to add.

## 2026-12-22: The sessions' commands are a third read of the transcript, through a second decoder over the same lines

`AgentSessionTools.Transcript` exports `sessionCommands`: the Bash
commands of the sessions named (each located as `usage` locates one,
its jsonl and every jsonl under its subagents dir, in file order, keyed
by the top-level session's id, so a subagent's commands count under its
parent), or, with none named, of every `.jsonl` directly under every
directory beneath the projects dir, each keyed by its base name. That
listing is two levels through `listEntries` and the kind read: an
entry under the projects dir that is not a directory is passed over,
and an entry named like a jsonl that is not a file too. Its errors:
the projects dir itself that cannot be listed is `ProjectsDirUnlisted`;
a directory beneath it that cannot be listed, or an entry at either
level whose kind cannot be read, is `ProjectsPathUnread`, carrying the
path as a `FilePath` and the problem, never a `ProjectsDir` built
without its parser, its stop reading `a path under the profile's
[transcript] projects-dir could not be read (<path>); <the disk's
line>`, exit 6 (the entry "What review round one found in the census
commands"). The decode is a second decoder in
`Transcript.Internal.Wire` over the same line (`decodeLineCommands`:
an assistant record's `message.content` array, each block of type
`tool_use` named `Bash` yielding its `input.command`; a block that is
not an object or has no `type`, and a `Bash` block whose `command` is
absent or not a string, fail the line, as the entry "A transcript line
is JSON or the file is unreadable; the record kinds are open" fails a
known record type in a shape no real file showed), so `usage` and
`turns` keep their decoder and its strictness; the line loop is shared
(`decodeLines`). An undecodable line stops the command, exit 6, naming
the file and the line. Reason: the record's rule, and the pr and
transcript precedents that a read another command group needs is
exported from the public parent, never reached through a fence. The
entry "The transcript modules follow the checks group" foresaw a third
transcript command moving the shared reads to
`Transcript.Internal.Read`; this read is not a third command of that
group, and the reads stay beside their three consumers in
`Transcript`, at 389 of its 500 lines: that entry's size figure is a
signal, not a target, and the move is the split the size limit forces
when it comes.

Refused: the Bash command on `AssistantData` (every usage read would
pay for it and inherit its strictness); tolerating a bad line as the
commands walker did (the shell script outside this tree that took the
commands census by hand before this command logged the line aside and
went on: a census that undercounts in silence).

Doubts: a census over every transcript on a machine stops at the first
line that does not decode, this session's own file included while the
harness writes it; the stop names the line, and the close's census,
which runs over every session, meets this exposure first.

## 2026-12-22: A credential-looking command is dropped on its text alone, in any letter case; a command is matched whole

A command any line of which holds one of seven terms, `token`,
`secret`, `password`, `authorization`, `apikey`, `api_key` or
`api-key`, in any letter case, through the tree's case-folded
plain-term matcher (`AgentSessionTools.Private`'s, the scan's; no
second regex compile: the entry "What review round one found in the
census commands"), is dropped before analysis and counted on the report
as `dropped`; the match is over the command's text alone, never the
session's id or the file's path. A command is matched whole against
every row: no cut before matching, `^` firing at every line start under
the default options. Reason: the commands walker (the shell script
outside this tree that took the commands census by hand before this
command) ran its grep over its whole tab-separated line, the session,
the path and the command, so a project directory holding one of the
words would drop every command in it; and the ticket's miss: the
walker cut a command to 400 characters before matching, so a detached
launch inside a long heredoc counted for nothing (one session's four
launches counted 0 for the detached-launch row). The case that catches
this kind of miss is the fixture session's multi-line command past 400
characters whose `setsid nohup` comes last, pinned in `CensusTest` and
`Census.DecisionsTest` and seen red with the cut put back in the
matcher.

Refused: explicit character classes for the case rule (the matcher
folds case once); the walker's cut; a drop by the session or the path.

Doubts: a negated class now stops at a newline where the walker's
escaped text crossed it (`exit-marker-wait`'s `[^;]*` no longer reaches
an `EXIT=` on a later line); a command carrying `token` as a plain word
is dropped with the rest; the seven words are the walker's heuristic
with no vetted reference behind them, so a credential's bare value (a
token inside a URL) passes them and can print in a sample, which is why
the close checklist's census item never quotes a sample in a ticket.

## 2026-12-22: A procedure row ranks by sessions, then commands, then name, with up to two samples, an early match first, the zero rows kept

The commands report holds one `ProcedureRow` per table row, the rows no
command matched included, ranked by `sessions` descending (the distinct
top-level sessions with a match), then `commands` descending, then the
name ascending; `samples` are up to two commands per row, whole, by
the rule of the commands walker (the shell script outside this tree
that took the commands census by hand before this command: a match
starting within the first 80 characters preferred, then a session's
jsonl before a subagent's, then the shorter, one per session); the
text form prints each sample's first 200 characters on one line through
`plainText`, the JSON form keeps them exact. The report also carries
the sessions read (a session named twice, by id, by path, or one of
each, is read once when the located paths are spelled alike, the
located files deduplicated as texts before the read: the entry "What
review round one found in the census commands"), the commands analysed,
`dropped` and `unmatched` (the commands no row matched), the verdict
line first.
Reason: the walker's summary and samples, with a named tie-break where
the walker's fell to `awk`'s map order; a zero row says a procedure the
table names was never typed, which a reader of the close wants to see.

Refused: the walker's main and subagent columns (not in the ticket's
block); its `Write`-tool script extraction and its `/tmp` census (not
in the ticket's block; `census scripts /tmp` serves the last).

Doubts: a long sample's newlines fold to `?` in the text form, where
`--json` keeps them.

## 2026-12-22: The census errors: a `DIR` not found is the call's, a path the disk refused is a read, and `commands` wraps the transcript's error

`ScriptsError` is `DirNotFound FilePath` (the `DIR` the call names has
nothing at it, or is a file or a link: exit 2), `RootUnreadable`
(where the root came from, `RootFromProfile` or `RootFromDir`, the root
and the disk's failure: the root, a directory under it or a file under
it could not be listed, read for its kind or read; exit 6, the stop
naming the source, `the profile's [census] notes-root` or `DIR`, then
the path and the disk's line, and saying `a path under` for one below
the root) or `ScriptsTableProblem` (a profile row named like a generic
row or `notes-root`: exit 2); `CommandsError` wraps `TranscriptError`
(`TranscriptsUnread`: a session not found, exit 2; a dir unlisted, a
file unread or a line undecodable, exit 6; `transcriptErrorExit` and
`describeTranscriptError` reused, the stop through `transcriptStop`)
or the same table problem, `CommandsTableProblem`, exit 2. The table
problem is one type, `TableProblem`, wrapped by both sums, its exit and
its description beside it; the refusal's reason is in the entry "What
review round one found in the census commands". The one-constructor
newtypes of the ticket's block are replaced: the facts the
transcript's sum already carries are not minted twice, and the
`GateError` precedent admits kinds beyond a ticket's block. Neither
stop carries a next command: nothing of the tool's is there to remove
or run again.

Refused: a `~`-expanded or a current-directory default root; a
scripts error naming the profile key for a `DIR` the call typed.

Doubts: `RootUnreadable` carries any path under the root, the root
included, and the stop's what says "a path under" for one below it;
`DirNotFound` covers a `DIR` that is there as a file or a link, which
its name does not say.

## 2026-12-22: The census command line: `scripts [DIR]`, `commands [SESSION...]`, no flag, the session parse lifted

The group `census` with the subcommands `scripts [DIR]` (a path, not
empty, refused in the argument's own words; a first positional
directory argument in the tree) and `commands [SESSION...]` (the rest
of the line, each word through the shared session parse); no new flag
(15 flags of the 16 allowed); the command words at 27 of the 31 allowed
under the counter of the entry "The command-word counter counts each
command path once"; `parseSessionRaw` lifts to `Cli.Internal.Spec` at
its second instance (the `parseSince` precedent); the parse table gains
the rows and the prefix row `ce` (`c` is ambiguous between `checks` and
`census`, which the parse table's no-command case pins); the helps are
written to the contract (what each prints, when to run it, the
arguments' forms, the exits beyond 2 and 6, the request count 0, no
state file, one line saying that a subagent's commands count under its
session's id and one saying how a sample prints). The entry "A usage
page for gate and ps shows one real session beside the help" refused
more help text than the contract (the help is read whole on every
call; a run belongs beside it, not in it), so the mechanism (the
extension lists, the hint's skips, the byte window, the fence tags, the
samples' rule, the class order's working) stays in the entries above
and goes on the usage page when it comes, as the pr and transcript
groups landed under that reason (the entries "No usage page in this
change; the pr helps are written to the contract" and "No usage page in
this change; the transcript helps are written to the contract"). No
`docs/use/` page in this change (the same precedents; a page is a
ticket if a reader routes an item there). The process page's close
checklist census item is live, and its `census: not available` line
retired; the item's duties have their reason in the entry "The close
checklist's census item runs over every session and the whole notes
root, and a ticket carries a row's name and counts, never a sample".

Refused: a `--since` or a `--dir` flag (the arguments say it); a
group-level flag.

Doubts: the `scripts` help, cut to the contract, leaves the walk's
rules to the entries above until the usage page exists; `c` was a
unique prefix of `checks` before this group, as the Doubts of the entry
"A shared flag typed before the command word is read by the group"
foresaw (a command word that becomes a prefix of a later command
changes what an abbreviation means), and the parse table's `ce` row is
where it shows.

## 2026-12-22: `Files` answers a path's kind without following a link

`Files` gains the operation `pathKind`, answering the closed type
`PathKind` for a path without following a symbolic link: `LinkPath`
(wherever it points, at nothing included), `DirectoryPath`,
`ExecutablePath` (a file the running user may execute), `PlainPath`
(any other regular file) or `OtherPath` (a socket, a named pipe or a
device: never a script, never entered); a path with nothing at it
answers the failure `Missing`. The constructors are chosen apart from
`TrackedKind`'s, git's kinds of an index entry (`RegularFile`,
`ExecutableFile`, `SymbolicLink`, `Submodule`), since the two sums
answer different questions and a shared name would read as one; the
plain file's constructor is a name the pre-push scan accepts, and
`OtherPath` is the kind the first build lacked (both in the entry "What
review round one found in the census commands"). The real interpreter
makes one stat through the `unix` package's `getSymbolicLinkStatus`
(its `System.Posix.Files` page: "the FileStatus information of the
symbolic link itself is returned instead of that of the file it points
to"), and reads the link, the directory and the other kinds from it,
then asks `access(2)` (`fileAccess`) whether the running user may
execute a regular file; the fake answers from its links, its disk, a
World field `executables` (the files carrying the bit), a field for
the paths of the other kinds, and the directories it holds or that a
held file's path implies, refuses the read where its `readRefused` says
and the kind read where its `kindRefused` says (the two apart: the
entry "What review round two found in the census commands"); the
parity case in `FilesTest` runs both over a temporary directory holding
one of each, a named pipe and a socket among them, the link named with
a trailing slash or a trailing `/.`, and a read and a kind read through
a linked directory. Reason: the census
walk needs a link told from a directory before it lists, a script told
by its bit, and a socket told from a file before it opens; nothing in
`Files` answered any of these, and `listFiles` follows a directory link
(the spike).

Refused: a kind in the listing (`listEntries` with kinds: a second
listing shape for one consumer); a stat answering more (size, times:
no consumer).

Doubts: the first build read the kind through the `directory` package,
whose `doesFileExist` "returns True if the argument file exists and is
not a directory" (its `System.Directory` page), so the first live run's
socket read as a file and, by its bit, as a script (the entry "What
`census scripts` counts, and what a row carries"); the parity case's
named pipe and socket are the receipts that a kind the walk must never
open answers `OtherPath`; no test makes a device.

## 2026-12-22: The census fixture session is written from real files, and the ticket's miss is its first case

`test/fixtures/transcript/census-session.jsonl` and one subagent file
under `census-session/subagents/` are written as the entry "A fixture is
written from real files where no page documents the shapes and a capture
would hold private text" says: the keys and shapes read from real
transcripts (an assistant record's content array; a `tool_use` block's
`type`, `id`, `name` and `input`; a `Bash` input's `command` and
`description`, with `timeout` and `run_in_background` on one; a `Write`
input's `file_path` and `content`; a `Read` input's `file_path`; a tool
result as a user record), every value neutral, the derivation in
`CensusTest`'s header. The main file holds the ticket's miss (a
multi-line Bash command past 400 characters whose `setsid nohup` comes
last), a command carrying a token variable with a neutral value, a
`Read` and a `Write` tool use (the latter's content holding `nohup`,
never counted), a `for` loop and an `ls` under the notes root; the
subagent file a `git status` and a `make check`. `example-session.jsonl`
is untouched, so the usage and turns goldens stand. The two goldens
(`census-scripts.json`, `census-commands.json`) were written by hand
from the values the tests build. Reason: the fixture rule's fourth
source (written from real files), and the miss-loop law (a miss gets a
case that catches its class).

Refused: a capture of the owner's session that showed the miss (its
text is private); a fixture with `example-token` as the credential's
value (a lower-case `token` in the value hid the case rule at the
public surface, found when case folding was turned off in a red-first
check).

Doubts: a `caller` key seen on the newest files' blocks is not in the
fixture, since its shape was not read and no decoder reads it: the
fixture rule's "keys and shapes kept" is per record kind read, and the
fixture keeps the keys the decoders read. The two
goldens were written by hand from the values the tests build, so each
is an echo of the build's own output with no provenance apart from the
code; the entries above are their only outside check.

## 2026-12-22: What review round one found in the census commands

The census commands' first review round (twenty readers, six auditors)
found shapes the entries above left open or got wrong; each fix below
carries its reason, and where a fix makes a line of an entry above
false, that entry is rewritten to say what the code now does (the
first build's wording is in git). The entries amended that way: "What
`census scripts` counts, and what a row carries", "One procedure table
serves both census commands, and a class is read Project, then GitHub,
then shell, then one-off", "The sessions' commands are a third read of
the transcript, through a second decoder over the same lines", "A
procedure row ranks by sessions, then commands, then name, with up to
two samples, an early match first, the zero rows kept", "The census
errors: a `DIR` not found is the call's, a path the disk refused is a
read, and `commands` wraps the transcript's error", "The census command
line: `scripts [DIR]`, `commands [SESSION...]`, no flag, the session
parse lifted" and "`Files` answers a path's kind without following a
link".

A name the pre-push scan refuses cannot ship: `PathKind`'s constructor
for a plain file is `PlainPath`, since the scan under the owner's
profile refused the first name (a private term of the profile was a
substring of it, matched in any letter case); the constructor's name is
the only thing that changed, and the term itself is not written here.
The test that spelled private words to check the generic rows against
them is gone: a test cannot spell the words it guards, and the check
is `scan` on the owner's machine and the review's law pass.

One code-fence rule. The tree had two Markdown fence readers: the wrap
check (`Pull.Internal.Wrap`, from the GFM spec) and `fencedBlocks`,
which opened at three backticks after any indent and closed at the
next such line. The CommonMark spec (0.31.2, section 4.5, Fenced code
blocks) says a fence is "a sequence of at least three consecutive
backtick characters (`` ` ``) or tildes (`~`)", "preceded by up to
three spaces of indentation", that a block closes at "a closing code
fence of the same type as the code block began with" and "with at
least as many backticks or tildes as the opening code fence", which
"may be followed only by spaces or tabs", and that a backtick fence's
info string "may not contain any backtick characters". That rule now
has one home, `AgentSessionTools.Text` (`CodeFence`, `fenceOf`,
`closesFence`; "code fence" and not "fence", since a fence in this
tree's words is an hlint rule), imported by both readers, at the
abstraction's second instance; so a four-backtick block holding a
three-backtick line stays open, a tilde block counts, and a tagged
fence line inside a block is content. The entry "The wrapped-paragraph
refusal is added, lifted from the client's rule" refused a Markdown
parser as a dependency for a conservative six-kind classifier; that
refusal stands (the shared rule is three functions over one line, no
block parser), and the second reader is what the Design law's
second-instance rule asked for; the counts entry states the rule.

A directory under the projects dir that cannot be listed, or an entry
under it (a project dir's jsonl included) whose kind cannot be read, is
`ProjectsPathUnread` (a `FilePath` and the disk's problem), never a
`ProjectsDir` built without its parser; its stop says "a path under the
profile's [transcript] projects-dir could not be read", true of both
the listing and the kind read, exit 6. The third-read entry states that
shape.

Each generic row names the command of this tool that covers it, when
one does (`CoveringCommand` on the table row and on `ProcedureRow`, in
the JSON and in the text form's last column), so the close checklist's
"no command covers" reads from the report, which the theorem asks of a
result an agent acts on in one step. The cover set: the detached launch
is `gate launch`; the exit-marker wait is `gate wait`; the review
threads row is `threads`; the CI status poll, failed log and rerun rows
are `checks status`, `checks classify` and `checks rerun`; the pull
request files row is `pr files`; the pull request open-or-edit row
(`gh-pr-open-edit`) is `pr open` (with `pr ready` and `pr body` beside
it; one command per row, the first alternative's); the process
inspection row is `ps`; the jsonl mining row is `transcript usage`; the
bounded poll loop, the pull request review-or-merge row
(`gh-pr-review-merge`) and the pull request read row have none (a `pr
show` is a ticket), as every other row has none; a profile's row and
the notes-root row carry none. A test ties every
covering command's words to a command path of the program's own help.

A session named twice (two references located at the same path,
compared as text) is read once, and the verdict counts each located
session file once, its subagent files read under it.

Without a `[census]` table in use (`scripts DIR` under a profile with
none, `commands` under such a profile) the verdict opens `WARN` and one
line says the plain fact: the profile's rows and the notes-root row are
out of the table, so no row is Project, and for `scripts` no
`skip-dirs` pattern passed a directory over (the entry "What review
round two found in the census commands"); the reports carry
`ProfileTable` so the renderer knows.

The helps are cut to the contract the pr and transcript helps were
written to (the entries "No usage page in this change; the pr helps
are written to the contract" and its transcript twin, under the gate
usage page's refusal of more help text than the contract): what each
prints, when to run it, the arguments' forms (`DIR`; `SESSION` as
`transcript` takes it, zero or more, the bare call every session, a
subagent's commands under its session's id), the one line on a sample
(every control but the tab shown as `?`), the class sentence that
names which row gives which class, the checkout clause ("below the
root"), the exits (2 a `DIR` that is not a directory or a profile row
named like a generic row or `notes-root`, 6 the root, or a directory or
a file under it, the disk would not read; for `commands`, 2 a session
not found or such a row, 6 a dir unlistable or a path in it unread for
its kind, a file unreadable, an empty file named as `SESSION` or a line
undecodable), the request count 0 and no state file; the extension
lists, the hint skips, the byte window, the fence tags, the sample rule
and the "api key" sentence (which the filter never matched) leave the
helps for the entries. The group help's typical-use line names the
bare `census commands` and `census scripts` calls, since a run is one
session with its subagents folded under it.

The root error names its source: `RootUnreadable` carries where the
root came from (`RootFromProfile` or `RootFromDir`), the root and the
disk's failure, so the stop reads `the profile's [census] notes-root
could not be read (<root>)`, `DIR could not be read (<root>)` or `a
path under ...` for a path below; `DirNotFound` keeps its name, and
covers a file or a link named as `DIR`, not found as a directory. A
profile row named like a generic row or `notes-root` is refused when
the table is built (`ProcedureNamesTaken`, wrapped by both error sums,
exit 2: the profile is what to fix), since two rows of one name merged
their counts (a reader's spike).

The pure decisions the command module held move to
`Census.Internal.Scripts` and are tested there: the counts per class
and per run dir (the tie-break pinned with a tie: the rows directly
under the root sort first, then by name), the root's kind-to-error
mapping (`dirRoot`) and the checkout rule with its root exemption
(`passesOverAsCheckout`). `ScriptsInput` holds the root once, as a sum
of a named `DIR` with the profile's table beside it and the profile's
notes root with its table. A table row's source is a sum (`BuiltIn`
with its generic class and cover, or `FromProfile`), so no row can be
`OneOff`; the samples' sort key is a record; the command-with-session
record is `CommandWithSession`, apart from `SessionCommands`.

The kind read is an `lstat` through the `unix` package's
`getSymbolicLinkStatus` (a GHC boot package: `ghc-pkg list --global
unix` under the dev shell's GHC 9.10.1 lists `unix-2.8.5.1`; the one
dependency this round adds), which tells a socket, a named pipe or a
device from a regular file where the `directory` package's three
probes (a link, a directory, the permissions) could not, then for a
regular file one `access(2)` check (`fileAccess`, whose
`System.Posix.Files` page says it calls `access`): `PathKind` gains
`OtherPath` (never a script, never entered), the execute bit is the
running user's, and the parity case makes a named pipe and a socket.
The `Files` entry states that shape; the counts entry's rule that a
`Missing` read is left out stays, as the guard for a file gone between
the listing and its read, and a kind read answering `Missing` is passed
over for the same reason.
A `DIR` is read for its kind without its trailing slash, so a link
named with one is refused as the link is (a trailing slash makes the
stat follow the link; the parity case shows it). An entry named like a
jsonl under a project dir is read only when its kind is a file. A
hint drops a carriage return ending its line, as a body's line does.
The commands decoder names its content shapes: absent or a string is
no command, an array is read, another shape fails the line; a block of
another type or name is passed over, since the block types are open.

The notes-root row's pattern is `literalPattern` beside `parsePattern`
in `Profile.Types` (the text escaped, compiled once), never the generic
rows' own compile (`builtIn`), whose haddock now holds. The credential
filter runs the tree's plain-term matcher (`Private.within`,
case-folded) over seven words (`token`, `secret`, `password`,
`authorization`, `apikey`, `api_key`, `api-key`), so the second regex
compile option and the pattern it served are gone: the entry
"`TextRefusal` is one scan with four constructors; the size limit is a
constant with an uncertain unit" refused a second matcher, and a
case-insensitive regex compile beside `parsePattern` would have been
one; the filter is a heuristic over seven words with no vetted
reference, said so in its haddock. The
`wait-gate` alternative of `exit-marker-wait` is dropped as the
`[Ss]pike` alternative was: both were one owner's script names, which
the table entry's rule bars from a generic row. The generic rows are
pinned verbatim (name, class, cover, pattern source) in the decisions
test, so a narrowed row or an added alternative fails there.

The fake's kind read is refused where its own World field,
`kindRefused`, says (the real stat is refused under a directory the
account may not search, while a file the account may not read still
answers its kind, so the field stands apart from `readRefused`); a
`Missing` read refusal models a file gone between its stat and its
read; the fake answers `OtherPath` from a World field and follows a
link named with a trailing slash. The fixture's credential command is
one the `gh-pr-read` row would match, so the drop's case binds. The
goldens were rewritten by hand from the values the tests build. The
word "walker" (the two shell scripts outside this tree that took the
census by hand) leaves every haddock and test comment (git and the
entries above record them), and "shape" for a kind of command is
replaced in the tree's haddocks.

Refused: a cover as free text on the row (a closed sum keeps the words
tied to the program's command paths by a test); matching hits by the
row's position instead of refusing a duplicate name (the merge was the
profile's defect, and a refusal names it); stripping the trailing slash
from the report's root alone (the walk's root is the unslashed path,
so a row's path never holds a double slash); a `Missing` kind read as
an error (a listing lags the disk as a read does); treating a null
content as a refusal (aeson's `.:?` answers `Nothing` for a key not
present or a `Null` value, its `Data.Aeson` page says, as the first
decoder reads it); a reserved-name check in the profile
parser (the table's builder is where the generic names are known).

Doubts: a `DIR` named with a trailing slash prints without it in the
report's root; a session named by two paths that resolve to one file
through different spellings (a relative and an absolute one) is read
twice, since the dedupe compares the located paths as texts; the
cover's words are the tool's command paths, so a renamed command moves
the test and this entry; the text form prints `(none)` under "covered
by" for a row no command covers, which does not tell a row no command
covers yet from one no command of this tool should cover (git, jq, a
profile row), so the close judges which; the `byClass` order is the
sum's, where the walkers sorted classes by count.

## 2026-12-22: The close checklist's census item runs over every session and the whole notes root, and a ticket carries a row's name and counts, never a sample

The close checklist's census item runs `census commands` with no
`SESSION` and `census scripts` with no `DIR`, puts each command's
verdict line in the close comment, judges each candidate row (a generic
row two or more sessions typed that names no covering command) by
the theorem's three tests and against the tracker, reads the scripts
rows beside the commands rows, and leaves the rest to the next close.
Reason, duty by duty: a run is one session, its lanes (its subagents)
read under its id (the entry "The sessions' commands are a third read
of the transcript, through a second decoder over the same lines"), so
a census over the run's own sessions never shows two sessions and no
row becomes a candidate; the recurrence the theorem tests is across
runs, so the bare call, every session the harness recorded, is the
read that can show it. The scripts census walks the notes root whole
for the same reason: one run's notes never hold the recurrence, and a
`DIR` turns the run-dir column into that run's subdirectories; under a
profile with no `[census]` table the bare `census scripts` stops (the
table is required, exit 2), so the item then names the run notes'
root as `DIR`, which needs no table, and the profile gaining the table
is the fix for the next close. The verdict lines carry the counts a
reader of the close wants (sessions, commands, dropped, unmatched, the
empty files passed over when any; files and blocks), so they are what
the comment holds. A row that
names a covering command is the theorem met, not a finding, so the
rule reads the covering command from the report instead of asking the
closing session to know the tool's commands. A row with no cover is a
candidate, judged, never filed on its count alone: the generic rows
for git, jq, the loops, the heredocs, the search commands and the
harness's own paths carry no cover by design and recur in every
session, so a clause that filed every such row would mint a ticket for
each at the first close and again at every later one, since the bare
call reads every session ever recorded; the theorem, not a count,
decides what becomes a command. So the closing session reads the
previous close comment's candidate list first, then judges each
candidate: a ticket that already covers the procedure takes a comment
with the row's counts; a candidate that passes the three tests and has
no ticket becomes one; a candidate that fails a test is named in the
close comment with the test it fails. A profile row is the project's
own procedure, never a candidate, since the theorem's generic test
keeps it out of the tool, and the notes-root row carries no cover for
the same reason. A ticket's receipt is the row's name and its counts,
never a sample: a sample is a session's own text, and the credential
filter's seven words miss a bare value (a token inside a URL), so a
sample pasted into a ticket could carry one. The scripts rows are read
beside the commands rows, since a script in the notes is the same
procedure typed into a file, and file nothing of their own. The
one-session rows and the rows the tool covers are left to the next
close: a census row is not a finding with a fix, so
the filing rule has nothing to sort, and a procedure that reaches two
sessions at a later close is judged then. The Debt item names the
census's candidates, not its findings, for the same reason.

Refused: a per-run census (the session and its subagents by id: a
subagent's id is not found, exit 2, and its path counts as a second
session); samples in tickets (a session's own text, and the filter's
miss above); the one-session rows through the filing rule (no fix to
sort); a clause that files every uncovered row past two sessions (the
rows uncovered by design would each be a ticket at every close).

Doubts: a review reader's bare `census commands --json` over one
machine's 172 sessions found 27 generic rows (25 shell, 2 GitHub) past
two sessions with no cover, `code-search-read`, `git-read`,
`shell-for-loop`, `python-inline`, `git-commit`, `jq-json` and
`git-push` the largest, and they stand as candidates until the first
close judges them; the bare call reads every project's sessions on the
machine, so its counts include other repositories' sessions, and a
line any of them fails to decode stops it at exit 6 (an empty jsonl
apart, passed over and counted), the close then posting the stop line
in place of the verdict line; a cover is per row and names the row's
first alternative, so a command the row's pattern also matches that
the covering command does not do reads as covered until a close judges
it and splits the row (the entry "What review round two found in the
census commands" split one); the one-session rows accumulate across
closes with no record reading them; the commands no row matched have a
count and no field yet, so the next procedure the table should name is
invisible until a ticket for an unmatched-commands field lands.

## 2026-12-22: What review round two found in the census commands

The census commands' second review round read the first round's fixes;
each change below carries its reason. Where a change amends an entry
above (the counts entry, the table entry, the third-read entry, the
errors entry, the Files entry, the command-line entry and the round-one
entry), that entry's own text says what the code does now, so no line
is quoted here as superseded.

A regression of the one code-fence rule: a Markdown file with CRLF line
ends yielded no fenced block, since the lifted rule read each line with
its carriage return (the opening fence's tag became `sh` plus the
return, and the closing fence carried the return as its info string, so
it never closed), where the first build's reader dropped it. The fenced
blocks are now read from the lines the tree's one line-end splitter
answers (`textLines` in `AgentSessionTools.Text`, shared with the hint,
the script classification and the wrap check: the amendment of review
round three below), as the CommonMark spec reads a line ending (0.31.2,
section 2.1: a line feed, a carriage return, or both), and a block's
body loses the returns too, so a row's pattern matches the body as it
would match an LF file's. The case, a CRLF file's block found with its
tag and its body without a return, was red first.

The Markdown code fence is `CodeFence`, its mark a `FenceMark`
(`Backtick` or `Tilde`, so no fence of another character is buildable)
and neither its constructor nor its fields exported (`fenceOf` is its
one builder, since a record update needs a field in scope; it is read
through `fenceMark` and `fenceInfo`, its width observed through
`closesFence`), and the rule is "the code-fence rule": the Words list
already gives "fence" to the hlint rules, and one page used both
senses. The direct cases pin the info string trimmed at both ends, each
mark opening a fence and the width through `closesFence`.

A profile row named like a generic row or `notes-root` is refused with
every such name at once (`TableProblem`: `ProcedureNamesTaken` over a
`NonEmpty`, in name order), the stop printing one line per name, as the
command-line page asks of a command that refuses on several pre-checks;
each line's what names the row, its site is the profile's file (the
file to edit, which the wiring hands to the stop builders through
`profileFile`) and its why says the generic rows' names and
`notes-root` are taken. The type borrows the Errors law's
`<Thing>Problem` form, which the law gives to "a problem below the
effect (the transport, the paging, the file system)", "wrapped by the
failure": here the problem is below two commands rather than below an
effect, wrapped by both error sums as `ScriptsTableProblem` and
`CommandsTableProblem`, with its own exit function, `tableProblemExit`,
which both sums call, as the Exits rule asks; the suffix is a second
use of the form, read with this reason. The table's builder is
`wholeTable`, since `procedureTable` was also the profile parser's row
function. The Errors law admitted to a command's error sum, beside the
failures of its reads, "any fault that is known only after those
reads", its example `ScanError`'s allow-entry fault, which the scan
sees only once it has read the tracked files; this profile fault is
known before any read, from the profile and the generic names alone,
so that clause did not cover it as written. It stays in the command's
sum all the same, and this entry widens the clause by one case, a
fault only the command can see, known before its reads: the generic
names are known where the table is built and nowhere the wiring reads
(the round-one entry refused the profile parser as the place), and the
two constructors name it as the command's own. The law's line now says
so.

The cover set rested on a false premise: `gh-pr-create-edit` matched
`comment`, `review`, `merge` and `close`, which no command of this tool
does, under the cover `pr open`; `bounded-poll-loop` named `gate wait`
for any `while` or `until` loop; `process-inspect` named `ps` for
`pkill`. The row splits into `gh-pr-open-edit` (`create`, `edit`,
`ready`: covered by `pr open`, with `pr ready` and `pr body` beside it)
and `gh-pr-review-merge` (`comment`, `review`, `merge`, `close`: no
cover; the two names are review round three's, below);
`bounded-poll-loop` carries no cover (a loop is a loop; the exit-marker
wait keeps `gate wait`); `pkill` leaves `process-inspect`'s pattern (a
kill is not an inspection). The generic rows are 40, nine GitHub and
thirty-one shell, pinned verbatim. A cover names the row's first
alternative, and a command the row's pattern also matches that the
covering command does not do is judged at the close (the cover field's
haddock says so). Reason: the theorem's "a result the agent can act on
in one step": a cover that is wrong for the command typed is a wrong
step.

The bare `census commands` (no `SESSION`) passes over a session jsonl of
no bytes and counts it on the report (`emptyFiles`, on the verdict line
when not 0), since the harness makes a session's file before it writes
its first record and the close's run over every session must not stop
on one; a `SESSION` named on the command line that is empty still stops
as `NoRecord`, exit 6, since a named transcript holds at least its
first line. The transcript read answers `CommandsRead`, the commands by
session (`bySession`) with the count. The help's exit-6 clause says so.

The error for a path under the projects dir that could not be listed or
read for its kind is `ProjectsPathUnread`, its stop reading `a path
under the profile's [transcript] projects-dir could not be read
(<path>); <the disk's line>`: the path may be a project dir, an entry
under the projects dir, or a jsonl-named entry under a project dir, and
the earlier name and words said a session's directory could not be
listed where a file's kind read was refused. `dirRoot` takes `DIR` as
typed and answers the walk's root with a trailing slash, a trailing
`/.` or a doubled slash dropped (`rootPath`: `normalise`, then
`dropTrailingPathSeparator`; the `filepath` package's `normalise` turns
`/n/.` and `/n//` into `/n/`, a spike's receipt), so the kind read never
follows a link named as `DIR`, the report's root never holds the
ending, and a refused kind read of a slashed `DIR` names the root
itself, not a path under it; `DirNotFound` keeps `DIR` as typed.
`isFileKind` beside `PathKind` tells the two file kinds in one place,
where the walk and the session listing each spelled the pair. The
scripts and commands reports read the profile's part through one
`profileTableOf`.

The WARN line under a report without a `[census]` table says the plain
fact (the profile's rows and the notes-root row are not in the table,
so no row is Project; for `scripts`, no `skip-dirs` pattern passed a
directory over, `.git` being passed over as always), in place of "the
Project count is a floor", which the commands report never prints and
the scripts report printed with a false clause ("no directory was
passed over by name"). The helps now name `skip-dirs` and `.git`, give
the notes-root row its class, end the class sentence "else OneOff, a
file only", name the exit-6 cases a directory under the root and a
refused kind read reach and the exit-2 refusal of a row named
`notes-root`, say the sample is cut without the figure, print `(none)`
for an empty hint (the text form does, since an empty cell could not be
told from a skipped line), and say "Run it at a run's close" with no
checklist named, since a general tool's help does not know this
project's checklist; the hint's cut to 90 characters leaves the help as
the other figures did, and "up to two sample commands" stays. The group
help no longer says the census counts commands "where one of this
tool's commands could have run", since most rows name no cover; it
teaches "covering command" where it first uses the words.

The fake disk tells a read refusal from a kind-read refusal
(`kindRefused` beside `readRefused`): the real stat is refused under a
directory the account may not search (its execute bit unset for the
account), while a file the account may not read still answers its kind,
so the script read's own refusal and a jsonl the account may not read
are reached and pinned to the real disk's outcome. The fake's listing
names every kind (a named pipe, a directory held empty) and follows a
link among a path's directories or at its end, as the real listing and
read do (`throughLinks`, `followed`), so a walk that followed a link
would list and read the target, and the asserts that nothing lies under
a link can fail. The test worlds gain the entries the kinds need: a link
named like a Markdown file, an executable jsonl (read), a link and a
named pipe named like a jsonl, an executable and a named pipe directly
under the projects dir, an empty jsonl, and sessions typing one row, so
a row's session count is pinned above one and the dedupe's key (the
located file, not the id) is told from the row's key (the id).

Refused: a profile fault moved to the profile parser (the round-one
entry's reason stands); a kind-read refusal modelled by the parent
directory's read refusal alone (on the fake, the parent's listing is
refused first, so the walk's and the session listing's kind-read
refusals could not be reached; a field apart keeps them reached); the
content's indent stripped from a fenced block's body (CommonMark 4.5
strips up to the fence's indent; the body is matched as the file spells
it, and a row's pattern meets an indented command through its `^ *`);
a second cover on a row (one command per row, the first alternative's);
the sample's cut figure in the help (the contract keeps the figures
out).

Doubts: a fenced block's body keeps its indent, so a hint prints it;
one session is counted twice in the verdict when one id sits under two
project dirs, or an id is given beside a relative path to the same file
(the dedupe compares located paths as text, and a row counts sessions
by id, so the row says one); a directory named `*.jsonl` under a
subagents dir still stops the census, since the subagents listing keeps
every entry by name; the fake follows a looping link eight times and
stops, where the disk fails the read; a path under the projects dir
read for its kind and refused cannot be told from one that could not be
listed in the stop's words, both being "could not be read".

Amended 2026-12-22 at review round three: the split rows are
`gh-pr-open-edit` (create, edit, ready: covered by `pr open`) and
`gh-pr-review-merge` (comment, review, merge, close: no cover), named by
their first verbs as the sibling rows are (`gh-ci-rerun`,
`git-merge-resolve`), in place of `gh-pr-write` and `gh-pr-manage`:
"write" is the Output law's word for a post to GitHub, which a comment,
a review, a merge and a close are too, and "manage" said nothing of
where the row splits; the verbatim pins and the golden follow, each seen
red first.

Amended 2026-12-22 at review round three: one line-end rule for the
lines the tool reads for their content. `textLines` in
`AgentSessionTools.Text` splits a text at a line feed, a carriage return
followed by one, or a lone carriage return (the CommonMark spec, 0.31.2,
section 2.1, the three line endings), and the wrap check
(`Pull.Internal.Wrap`), the body normalization
(`Pull.Internal.Prechecks.normalizeBody`), the census's classification
of a script file, the hint and the fence scan all read lines through
it. The census's own splitter, `lineEnds`, is gone: it split at the line
feed alone and dropped a return before it, so a CR-only Markdown file
gave no block while its haddock cited the spec's three endings, and a
script file was classed on its raw text, so a row whose pattern ends in
`$` never matched a CRLF script (a reader's probe: a CRLF script holding
`gh api .../pulls/7` read as `OneOff`, its LF twin as `GenericGitHub`).
The cases, red first: a CRLF script classed as its LF twin, a CR-only
file's block found, and the splitter over the three endings; the name
says what it answers (lines), where `lineEnds` said line ends. The fold
that echoes a body's lines (`Render.Conversation`) keeps its own rule,
the entry "A body's lines are split on the newline, a carriage return
before it dropped", whose Refused line keeps a lone `\r` folded to `?`
since the fold shows what was written: this rule is for what the tool
reads, not for what it shows.

Amended 2026-12-22 at review round three: `CodeFence` is exported
without its fields, so a record update cannot build a fence no line
opened (a reader's spike: with the fields exported and the constructor
not, `opened {width = 1}` built one, so the "one builder" lines above
were false); it is read through `fenceMark` and `fenceInfo` beside it,
and its width is observed through `closesFence`. The table problem's
constructor is `ProcedureNamesTaken`, plural, since it holds every
taken name. `CommandsRead` holds the commands by session as
`bySession`, so `sessions` in `commands` is the report's count alone
(the read's list and the input's references were a third and a fourth
sense of the word). The group help says a generic row two or more
sessions typed that names no covering command "is a candidate for a
command of this tool, judged at the run's close", in place of "is worth
a ticket": the close checklist's census item judges a candidate and
never files one on its count, and a profile row is never one (the
entry "The close checklist's census item runs over every session and
the whole notes root, and a ticket carries a row's name and counts,
never a sample"); the help names no checklist, as the helps paragraph
above says. The scripts help teaches "generic row" and "the notes-root
row" where its class sentence first uses them, and the commands help
says the verdict names the empty files passed over only when there are
any.

Amended 2026-12-22 at review round three: the fake's read of a path of
another kind answers a failure that is not `Missing` (a stand-in: the
real read of a named pipe with no writer blocks, so no parity case
reads one), and the notes world holds a pipe named like a Markdown
file, so a walk that read an other-kind entry would stop; the pipe
named like a script was refused by `isScriptFile` on its kind before
any read, so a walk reading other kinds survived the suite. Each of
these has a case now: the bare run's kind read of an entry directly
under the projects dir refused, the verdict's empty-file clause at one
and at two files, the `SessionJsonl` guard of the empty-file pass-over
(an empty subagent jsonl stops the run), the tab-in-indent and
tab-ended-tag clauses of the code-fence rule, a hint's trailing blanks
kept, and the fake's link following against the real disk (a read and
a kind read through a linked directory, and a link named with a
trailing `/.`). The three haddocks that named a generic row alone now
name `notes-root` beside it, as the helps and the stop do.

Refused: an empty subagent jsonl passed over inside `commandsOf` (the
reason the session's own empty jsonl is passed over, the harness making
a session's file before its first record, is the session's; a subagent
file the harness made and never wrote is rarer, the session's own run
would stop at it too, and the stop names the file, so the rule stands
until a close meets one); a third read function for the width (observed
through `closesFence` alone); the echoed-body fold under `textLines`
(its entry's rule shows what was written).

Doubts: an empty subagent jsonl stops the bare census at exit 6, naming
the file, the session's own commands lost with it, until a close meets
one; a text the tool both reads and echoes (a body) is split by one rule
and shown by the other, so a lone carriage return in it counts as a line
end to the one and shows as `?` to the other.

## 2026-12-23: Doctor's seventh line is the gate log dir, skipped without a `[gate]` table

`doctor` gains a seventh line, `gate log dir writable`: the dir the gate
commands write logs under, the profile's `[gate] log-dir` plus
`agent-session-tools/<profile>/<checkout-key>/` (the `<log-dir>` of
`docs/use/gate-and-ps.md`). The dir is resolved for this checkout through
the gate commands' own path function, `logDirectory` in
`Gate.Internal.Read`, re-exported by `Gate`; `logPath` now builds on
`logDirectory`. The line probes the dir as the state dir line probes the
state dir: it writes a probe file, whose write makes the dir and its
parents, then removes the file. The note on OK is the dir. The line is
present on every machine. Without a `[gate]` table in the profile it is
`SKIP` with its own reason, `NoGateTable`, worded `the profile has no
[gate] table`. Where the state dir line does not run (git missing, the
profile line broken, no profile for the origin) the gate log dir line
skips with the state dir line's reason. Each dir line's plan is computed
once, in `doctor`, as `Either SkipReason FilePath` (`stateDirPlan` and
`gateLogDirPlan`, both over `foundProfile`, which answers the profile or
the one skip reason both lines share). The probe runs on the dir the
plan names. The line function `dirLine` takes the plan with the probe's
timed result, as the login and token lines take theirs, so every clause
of a line function is reachable. A refused probe is broken with one
reason for both dir lines, `DirNotWritable`, worded
`not writable: <dir>`; the state dir line's `--json` tag changes with
it, from `StateDirNotWritable` to `DirNotWritable`. The line's check tells the two
dir lines apart, the text's check column and the `--json` form's `check`
field alike. The next command is the one the state dir line names for
the same cause: `chmod u+wx` on the nearest existing ancestor for a
permission problem, `df -h` on it for a full disk, `ls -ld` on it for a
wrong kind or another IO failure, `mkdir -p` on the dir when it is
missing, or when the probe's write fails with the system's
already-exists error (`mkdir -p` then succeeds on a dir and fails naming
a file). The mapping is one helper over a dir path, `dirFailure`
(`stateFailure` before this change), made at the second real instance
of the state dir line's rule from cause to next command, the gate log
dir line; the entries "Doctor's lines and next commands when the
machine is off the happy path" and "Doctor tells a program that does
not answer from one that is missing" hold its `chmod`, `df` and
`ls -ld` clauses, and its two `mkdir -p` clauses (a missing dir; the
already-exists error) are stated in this entry first. The wiring
hands `doctor` the checkout root in `ProfileFound`, and `doctor`
resolves the dir itself. In the text form the note and the reason are
folded through `plainText`, as every echoed line is; the next command
keeps every character, a control character in its dir included, since
it runs as it is (the Refused below holds what a folded one does, and
the Doubts what the raw one costs); the `--json` form keeps all three
exact. The help opens with
when to run doctor, as the sibling helps open, and names the skip rule;
it does not say that each dir is made when missing, which the usage page
says (the entry "A usage page for gate and ps shows one real session
beside the help" refused more help text, and the entry "The review reads
the decisions log by heading, and a help's reader reads its usage page
with it" keeps a help to its contract). `AGENTS.md`'s Words list teaches
"the gate log dir" in its gate bullet (the dir a checkout's gate logs
live in, built by `logDirectory`), since the bare "log dir" meant both
that dir and the profile's `log-dir` value.

Reason: the ticket's block asked for the line skipped, not failed,
without the table. Before this line, a session learned where the gate's
logs land only from `gate launch`, the first command to touch the gate
log dir, after doctor's state dir line had passed: two commands and a
hand-typed path. Doctor is the one command that shows where the gate's
writes will land, and showing it makes the dir (the Doubts below
discuss that write). A line present on every machine is found by name.
Its presence keeps the report at one line per check the help lists,
seven on every machine, and keeps the enumeration the suite pins
(`[minBound .. maxBound]`). Its SKIP shows in
the verdict's counts (`OK: 6 checks passed, 1 check skipped`) that the
gate commands will stop here, since every gate command needs the table;
the dir line's own consumers are the two commands that write under the
gate log dir, `gate launch` (its log) and `gate forget` (the log's
removal). The dir comes from the gate commands' own path function, so
one path has one spelling (`docs/use/gate-and-ps.md`, Where the files
are, is the contract). `Doctor` imports that function from `Gate`, the
public parent of `Gate.Internal.Read`, as `Census.Commands` imports
`sessionCommands` from `Transcript` (the entry "The sessions' commands
are a third read of the transcript, through a second decoder over the
same lines"). The function is pure, and the tool's types it takes,
`LogDir` (`Profile.Types`) and `ProfileName` (`Profile`), are the
profile's, so no type of `Gate`'s crosses: the entry
"The pr modules follow the checks group; `WriteMode` moves to
`GitHub.Write`; `Title` lives on `NewPull`" refused a command importing
another command's types, which this is not. The next command follows
the cause, engaging the entry "Doctor's lines and next commands when the
machine is off the happy path", which refused "one catch-all per check
(a next command that does not match the cause)". That entry's `chmod
u+w` becomes `chmod u+wx`: a dir is made in a parent only with the
parent's write bit and search bit both set (`man 2 mkdir`, EACCES), so
after `u+w` on a parent that lacked both, doctor printed the same FAIL
and the same next command again (a probe on this change's review: under
a parent at mode `0400`, `chmod u+w` left `mkdir -p` under it at
`Permission denied`, and `chmod u+wx` mended it). The wiring passes the
checkout root in the input, and `doctor` reads the `[gate]` table from
the profile, so the table's presence has one source. Both dir lines
share one reason, `DirNotWritable`, because the check is already the
line's own field. A reason that named the check again would be a second
source, which a hand-built report could contradict.

The pickup step this change adds to `docs/agents/process.md` has its
own entry, "The pickup reads the decisions log by heading for the
ticket's command before the first build", since the log is read by
heading.

Refused: a line absent without a `[gate]` table (a reader cannot tell a
check that passed from one that does not exist); the ticket's single
`mkdir -p '<dir>'` as the next command (it does not match a permission or
a disk cause: the entry "Doctor's lines and next commands when the
machine is off the happy path" refused one catch-all per check); a
resolved `Maybe` dir passed by the wiring (two sources for the `[gate]`
table's presence); a skip reason naming any missing profile table before
a second table check exists (an abstraction at the second real instance,
not the first); a second failure reason naming the gate log dir
(`GateLogDirNotWritable` beside `StateDirNotWritable`: the tag named the
check twice, and both rendered the same words); "each dir is made when
missing" in the help (the help carries a flag, an argument's form, an
exit, the next command, the request count, a state file and the line
that says when to run the command, the list of the entry "The review
reads the decisions log by heading, and a help's reader reads its usage
page with it", and a dir made is none of those; the entry "A usage page
for gate and ps shows one real session beside the help" refused more
help text; the page carries it); folding the next command in the text
form as the note and the reason are folded (a folded
`mkdir -p '/tmp/x/a?b'`, pasted, exits 0 and makes a dir named with a
literal `?`, so the next run prints the same FAIL, against the Output
law's "runnable as is" and the convergence the entry "Doctor's lines
and next commands when the machine is off the happy path" rests on; a
reader of this change's review probed it; every other command's next
line prints raw, so the tree keeps one rule).

Doubts: the probe creates the dir as a side effect of a command that
reads, as the state probe does, and the gate log dir lies under the
profile's `log-dir`, which the XDG variables do not move, so a sandbox
that moves them still gets a dir made outside the sandbox's root; the
line is not itself the isolation receipt of AGENTS.md's Git and gates
law, since its probe writes first, but the dir it prints is where that
write went, so a session proving a sandbox sees it before any launch;
`/tmp` as
the profile's `log-dir` passes on nearly every machine, so the line's
value is the dir it prints more than its verdict; `chmod u+wx` on an
ancestor another account owns (a `/tmp/agent-session-tools` another
user made under `/tmp`'s `root 1777`) fails with EPERM (`man 2 chmod`:
the caller is not the owner), and `ls -ld` on it would show the owner,
so an ownership-aware next command is a follow-up; on a read-only mount,
often a sandbox's, the system reports a permission problem too, so
doctor prints `chmod u+wx`, which fails with `Read-only file system`,
and the next run prints the same line again, since the `Files` effect's
problem sum has no read-only case: telling the two apart is a follow-up;
a next command whose dir holds a control character breaks the printed
line's shape (a carriage return or a newline in the path cuts or hides
the line's tail), the cost the Output law's fold spares every other
echoed line, and the `--json` form keeps it exact in any case;
`DoctorInput` admits a found profile beside an
origin git could not read, which the wiring never builds, since it finds
a profile only for a checkout it read, and no test builds it either;
`foundProfile` answers the origin's reason first, so such an input would
skip both dir lines with the profile in hand, and only the no-profile
cases pin that order; `dirLine`'s check parameter admits the five
checks that are not dir checks, as the base's `presentLine` does, so a
closed dir-check sum is a follow-up, to go with the line functions' move
(the last doubt below);
`writeBytes` writes every probe through the fixed temporary name
`<path>.new`, so two `doctor` runs at once in one checkout can report a
false FAIL on a dir line, a follow-up; the line decisions (`dirLine` and
the plans) live in the command module, as the base's line functions
(`profileLine`, `loginLine`, `tokenLine`, `presentLine`) and
`ghSkipReason` do, whereas the architecture page puts a pure decision
under `Doctor.Internal.*`: a follow-up for every line function at once,
not for the new ones alone.

## 2026-12-23: The pickup reads the decisions log by heading for the ticket's command before the first build

The pickup row of `docs/agents/process.md` gains a step: before the
first build, the session reads the Refused and Doubts lines of every
entry of the decisions log (`docs/agents/decisions.md`) whose title
holds a word of the ticket's command or the name of the command's
module, as a whole word in any case (`grep -n '^## '
docs/agents/decisions.md | grep -iw <word>`, once per word: for
`pr files` the words `pr`, `files` and `pull`), and every Refused line
holding one of the block's next commands; for a sweep ticket, whose
lines name a file each, the entries whose titles name a line's file or
the command its file serves, and the Refused lines holding a line's
fix. A hit is engaged: the change's entry says why it does what the
refusal refused, or the ticket's block, or for a sweep ticket its
lines, is re-scoped.

Reason: the block of the ticket that added doctor's gate log dir line
(the entry "Doctor's seventh line is the gate log dir, skipped without a
`[gate]` table") declared a single `mkdir -p` next command, which the
entry "Doctor's lines and next commands when the machine is off the
happy path" had refused as "one catch-all per check (a next command that
does not match the cause)". The review of the block before the build
caught it, by reading the two doctor entries by heading; no step of the
pickup asked for that read, and no check would have found it. The
review table's miss-loop row asks a loop of a miss, a defect that
reached reality (the Words list); this defect did not reach it, since
the review of the block caught it. The row's other clause, "or the row
says no miss was fixed", is what this change fills: the step makes that
review's read a step of the pickup, so the next block of its kind is
caught before the build. The step was drafted in this change's first
review round as a grep of the log's Refused lines for the block's
command words and next commands, and re-cut in its second. That grep
does not fire on the case it was written for: over the log as it stood
before the change, no Refused paragraph holds `mkdir` (the grep lists
nothing), and `doctor` hits three unrelated entries, since the refusal
reads "one catch-all per check" and names neither word (two readers of
that second round ran the grep and saw it miss). The title grep does
fire: `grep -n '^## ' docs/agents/decisions.md | grep -iw doctor` over
that log lists the two 2026-12-16 doctor entries, "Doctor's lines and
next commands when the machine is off the happy path" (line 934 of the
log as it stood) and "Doctor tells a program that does not answer from
one that is missing" (line 1084), and nothing else; the first holds the
refusal. The Doubts of the entry "The review reads the decisions log by
heading, and a help's reader reads its usage page with it" named the
gap: a Refused line names a thing in the words of its day, and a grep
for the thing's current name may miss a refusal that used its old name;
its loop, the coinage rule, "keeps Refused lines in the names a grep
finds". This case refutes that loop: the refusal names its class, "one
catch-all per check", under no taught name, so neither a grep for the
next command nor the coinage rule finds it, and a title does. A title
names the command or its subject in that day's words (the `pr` entries
say "pull"; two `gate launch` entries say "launch" alone), so the step
greps the titles for each word of the command and for its module's
name, as whole words (`pr` matches 47 of the log's 192 titles with
`grep -i` and 8 with `grep -iw`). The step lives in its own entry,
since the log is read by heading, as the row's handoff change has one
(the entry "A handoff is a label on an In Progress ticket, not a move
back to Ready").

Refused: the grep of the Refused lines alone (it names neither the
command nor the next command in the case that made the step); a reader
per entry (the entry "The review reads the decisions log by heading,
and a help's reader reads its usage page with it" refused "a reader per
decisions entry (one reader over the log's Refused and Doubts lines is
the proportional form)" for the review, and one read of the entries the
title greps list is the same proportion at the pickup).

Doubts: a title grep misses an entry that decides the command under a
title with none of the command's words (in the log before this change,
15 entries name doctor in their bodies alone, among them "No profile
for the origin, and no `[gate]` table, are profile errors naming what
to add"), and a renamed command's older entries keep the old name; the
law pass's decisions reader, which reads the log by heading against
the diff at the review, is the loop for both. A ticket whose block
names no command (a shape, a page, a split, a process change) has no
title to grep, and the step then reads nothing beyond the Refused lines
holding its next commands; the same reader holds the change against
every entry at the review. A sweep ticket's line names a file, a fix, a
law and a ticket (the close checklist's filing rule) and no command, so
a line whose file serves no command is read by its file's name in the
titles and by its fix in the Refused lines alone.

## 2026-12-23: A session of either queue claims an issue the same way, the close checklist reads without the tracker, and the briefs have a page

Four changes to the process and one diff, under one ruling and its
re-scoping:

- `docs/agents/process.md` gains the two queues (the Words list of
  `AGENTS.md` teaches the word): the tracker's tickets are the project's
  sessions' queue, this repository's issues are the owner's own sessions'
  queue, and those sessions do not reach the tracker. A session that takes
  an issue, alone or with the ticket that overlaps it, claims it the same
  way: it assigns the issue to the owner's account, posts one comment with
  a fixed text, then reads the comments again, the earlier live claim
  winning, a loser picking again by the same rules and a loser the user
  gave the issue stopping; the pull request that does the work says
  `Closes #N`. A session taking a ticket reads the ticket's issue first
  and acts as the subsection's table says: a handed-off ticket whose
  comments name the claim is taken by the pickup row, one with no claim
  named reading its issue first; the issue open and assigned, the ticket
  skipped with one comment; open and unassigned,
  claimed before the ticket moves to In Progress; handed off, claimed and
  its branch merged into the ticket's; closed, the ticket taken, or
  marked a duplicate when nothing of its block is left. A session whose
  work is an issue works on the branch `issue-<N>` (taken from the remote
  when it exists there, else made from the base branch) and, holding the
  live claim, at any stop before the merge, hands off in this order: it
  commits what landed (an empty commit when nothing has), with what is
  next in the last commit's message; pushes the branch; adds the label
  `handed-off`, creating it first when the repository has none; posts one
  fixed comment naming the branch; and removes its assignment last. A
  session whose work is a ticket works on the ticket's branch and merges
  `origin/issue-<N>` into it whenever that branch exists, after a fetch;
  its handoff is the ticket's, and leaves its issue assigned. The pickup of a handed-off issue is by the
  label, and the taker removes it and takes the branch, refilling an open
  pull request's review table over its own run. `AGENTS.md`'s Process law
  says the claim both ways and each queue's handoff by its own stop and
  its own session, and its Words list reads the run notes (under the
  profile's notes root, else a directory of the session's own) and the
  durable homes for both queues.
- The same subsection gains one table that reads the session process's
  rows and the close checklist's items for a session whose work is an
  issue: which issue it takes (the issue it was given, else the
  handed-off issue updated longest ago, a stand-in for the longest wait,
  else the lowest-numbered open issue with no assignee and no
  `handed-off` label, each by its `gh` read, no comment read to pick),
  the claim in place of In Progress and the first comment, the claim
  rule's own
  recheck in place of the ticket's overlapping-issue clauses, the issue's
  title for the tier, the issue's body as the block, the handoff above
  for the ticket's handoff, its issue and an issue to file (its blockers
  written `blocked by #N`) for a ticket and a ticket to file, the open
  issue titled `Sweep: <kind>` and labelled `sweep`, not assigned and not
  handed off, for the Ready sweep ticket of a kind, the pull request body
  for the close comment, the previous close's candidate list and a
  covering issue's counts in the Census item, the repository's issues for
  the tracker in the Census item, the open issues at a sweep run's close
  for the theorem read (a finding in the sweep run's pull request body; a
  split as a new issue; a re-scope or a cancel as the owner's, named in
  that body), the previous sweep run for the Debt item's milestone, and
  `no tracker` for the design item, the milestone items and the Debt
  cadence, which stay the project's sessions'.
- `docs/agents/briefs.md` holds the lines of a builder's and a reader's
  brief (the gate through the gate commands, red first with the flips,
  the report file and the twenty-line return, the context-window and
  file-editing lines, the reader's snapshot with its scratch beside it
  and its isolation receipt), with its row in the read-first table of
  `AGENTS.md`; the review table's report paragraph points at it.
- The review table's text-finding rule gains its size (above about twenty
  text findings in one round, a lane applies them) and the fix lane's two
  phases (the lane drafts the list of fixes it will make, the session
  checks it, the same lane, resumed with the check, applies what passed);
  the builder template carries a Phases line for them.
- The one-time diff of the design document's Laws table and its Process,
  Cadence and Sessions sections against `AGENTS.md` and the pages (159
  clauses: 128 carried as written, 9 carried in the tree's own later
  wording, 11 superseded by entries, 8 the project's own mechanics) found
  three clauses living only in the design: one law moved, that `AGENTS.md`
  and the topic files other than `decisions.md` carry no date (the
  Bindings and docs group, and the Prose list of `docs/agents/writing.md`,
  where the rules in full live); one doubt added, that a different context
  and the sensors give identical agents enough independence (the first
  entry's Doubts, which its opening allows, marked as added here); and one
  left as the design's, that its blocks' haddocks may name a wire field's
  reader outside the field's own command, a rule for the design document's
  own text, not for shipped code, whose haddock law is
  `docs/agents/writing.md`'s. One carried clause had drifted by a word:
  the Conduct law read "the owner's last turns" where the Words list's
  word for the person typing is the user (the design's clause and the
  `transcript turns` command both say the user's), now corrected.

Reason: the owner's ruling at the headers sweep: the repository's issues
are the owner's own queue and the tracker is the project's, the split
permanent, and the owner's own sessions are to come to read what the
project's sessions read; and the owner's re-scoping after the allow
entries' close: the common laws and the processes not specific to the
tracker reach the repository, and the designs of features only the
project builds stay with the project. Until this change the project's
sessions read three things the owner's own sessions could not (the
tracker with its pickup rule and the tickets' blocks, the design document,
its history page), so a session building from an issue had the rules but
no claim, a close checklist whose tracker items read as tickets alone, and
briefs whose lines lived in the asking session's own skill outside the
repository, so a lane on another machine ran from memory. The claim is by
assignment because the assignee is a field `gh` prints (`gh issue view N
--json assignees`) and lists by (`gh issue list --assignee @me`) and every
session runs as the owner's account. The claim comment is fixed because a
project session posts it too, and a project session's context carries the
tracker's ids, where nothing checks a comment posted through `gh`, so a
free text there could carry a ticket id or a private term to a public
issue. The handoff comment is fixed because the recheck matches its text
(a claim comment later than every handoff comment is a live claim), and
because no claim or handoff carries a session's own words to a public
issue; the texts an issue session posts to an issue itself (an issue it
files, a sweep issue's lines) are its own, bound by the Output law alone,
a Doubt below. The recheck of the comments is there because the
assignee cannot tell an earlier claim from a later one (one account),
and the comments' order can. The claim comes before the ticket's move to
In Progress because a
lost recheck would otherwise leave a ticket In Progress with nobody on it,
against the pickup row's own reason (neither the state nor the queue
lies). This engages the refusal of the entry "A handoff is a label on an
In Progress ticket, not a move back to Ready", which refused a fixed
first word in a comment as the handoff's signal because a comment is not
a field the tracker filters on and every pickup would read every comment
of every In Progress ticket, with the facts of this repository's issues:
the assignment and the label `handed-off` are fields `gh` filters by
(`--assignee`, `--label`, and `-label:` in a search), so a pickup lists
the handed-off issues in one call and the rest with the label excluded,
and reads no comment to find either; a comment's text is searchable here,
but loosely, so the comments are the readable half, never the filter; the
recheck reads one issue's comments at the claim, the issue being claimed,
and the pickup reads one ticket's comments, the ticket it is about to
take, never every In Progress ticket's. The skipping session's comment on
the ticket is that entry's own reason, truth: without it the board shows a
ticket whose issue is being built as unstarted. The handoff for a session
whose work is the issue carries what the ticket's carries (what landed,
the branch, what is next) in the fields an issue has: the branch
`issue-<N>` is pushed, so the next session, on any machine, can take it;
the label says a session may take it; the fixed comment says where the
work is; the next step and the run notes' directory name live in the last
commit's message, which the pre-push scan reads; the assignment removed
says the issue is free, and it comes off last, so a handoff cut short
leaves the issue held, never free with a live claim; and the branch's form
is fixed, so the handoff comment differs between issues by the number
alone and no free text reaches the issue by it. The two queues hand off
differently by design: a ticket's handoff is its label on the tracker and
leaves its issue assigned, since the ticket's own label says the work is
free; an issue's handoff is its label and its fixed comment on the issue,
with the assignment removed, since the issue has no other field that says
so; so the issue's handoff is the session's whose work is the issue, and
a ticket session that claimed its overlapping issue writes the ticket's
alone. The issue session's pickup takes a handed-off issue first as
the pickup row takes a handed-off ticket first; it orders them by their
last update, a stand-in for the handoff's time that a later comment or
edit moves, a Doubt below; the order is a default in effect until a run
says otherwise. The first cases: at this change four issues of the
repository overlap tickets of the tracker, three open (a hand-mutant run
that restores the source, the merge of a base into a behind pull request,
the finish of a merged pull request) and one closed (a worktree removal).
The text-finding size is measured in the session's context, not in wall
time. The hand pass over the process change of 2026-12-20 applied 23
rewrites in about ten minutes per pass (the entry "The process sections
move to their own page, and a text finding carries its replacement");
that entry records time, not context. At the headers sweep's close (the
entry "A header says what its module holds, not who uses it"; the count
was taken at that close, outside the tree) the session applied a round's
110 text findings by hand, and the cost was the session's context. Each
hand edit's old and new text stays in the context for the rest of the
run; a lane costs a brief and a twenty-line return, about what ten to
twenty hand edits cost, an estimate. About twenty is a signal under the
smaller of the two measured passes, the 23, never a target. The two
phases are measured too: that sweep's fix lane re-typed a drafter's
replacement texts, so the lane that
drafts the list is the lane that applies it. The flips are a brief duty,
not a test law: a test never seen to fail proves nothing, which is the
Tests law's reason for a bug fix's red; the flips apply the same reason to
each decision clause a build adds, and they have been the builds' own
practice since the first build lane, carried by the briefs, so the page
states them with their reason and the test law is not changed here. The
reader's isolation receipt engages the doctor entry's Doubt (the entry
"Doctor's seventh line is the gate log dir, skipped without a `[gate]`
table": the line is not itself the isolation receipt the Git and gates
law asks for, since its probe writes first): the briefs page sets the
variables and the profile's `log-dir` before `doctor`, runs `doctor` first
and alone, and reads its two dir lines as the receipt that the probes'
writes landed under the reader's dir and for every write after them;
doctor's own probe is the one write no receipt precedes. The briefs page
is a `docs/agents/` page, not a `docs/use/` one, by the usage-page
entry's own line: those
files are law for a session changing the tool, a builder lane or a reader
is such a session's hand, and the read-first table sends a brief there.
The no-date law carries its reason: a dated law page is a second record
of what an entry already dates, and it goes stale where the entry does
not.

Supersedes: the "with no builder lane" of the entry "The process sections
move to their own page, and a text finding carries its replacement", above
about twenty text findings in one round (below it, that entry's rule
stands as written); the first entry's Pickup line stands, the pickup row
gaining the issue's read and the claim; the tracker's own text on the
split (its project description) is patched beside this change, outside
the repository.

Refused: a ticket id or a free text in the issue comment (nothing checks
a comment posted through `gh`); a free branch name in the handoff comment
(the form `issue-<N>` is fixed, so nothing has to check a name); a label
on the issue as the claim (a label is a second field to forget beside the
assignment, and the tracker's `Handed off` label is a handoff, not a
claim); an issue comment as the handoff's filter (a comment's search is
loose; the label is the filter, the comment the readable half); a mirror
of the design's unshipped command sections in the repository (the owner's
re-scoping: the design of a feature only the project builds stays with the
project); a copy of a session's orchestration skill as the briefs page
(the page carries the lines every lane and reader needs, not how one
session is run); the tracker's name or the owner's machines on any page
(the Output law); a rule for the flips in `docs/agents/testing.md` (a
test-law change, which this change does not make; the page carries the
duty with its reason); dropping the threshold for want of a wall-time
reason (the context is the reason, and the threshold is cheap to drop when
a round above twenty measures otherwise).

Doubts: the assignment cannot tell the two queues apart, so the recheck is
a hand step until a command covers the claim (the repository's issue #15
proposes one; when it ships, the comment's form is the command's and the
process page follows it); the branch form `issue-<N>`, the label
`handed-off`, the handoff's fixed comment and the issue session's pickup
order are defaults no run has exercised, and the first such stop and the
first such pickup are their receipts; a claim or a handoff cut short
between its writes leaves the issue assigned with no claim comment, or
with no live claim, which no pick reaches until the owner frees it, as
the handoff entry's Doubts say of a ticket held by a forgotten label; the
claim command would make the claim's two writes one; the label comes off
and goes on by hand and no check reads it, as the handoff entry's Doubts
say of a ticket's, so a session that forgets `handed-off` leaves a
handed-off issue to the third pick and to a ticket session's row for an
unassigned issue, each of which takes `origin/issue-<N>` when it exists,
so the branch is not lost, and whose recheck reads the handoff comment
as ending the earlier claim; a handoff's push makes unreviewed commits
public and permanent
before the gate and the review (the cost the on-green entry names for a
push: the irreversible half), the pre-push scan is its guard, the branch
`issue-<N>` says what the commits are, and the review before the merge is
the loop, the work's later commits following them, never replacing them;
the handed-off pick orders by the last update, which a comment or an edit
moves, so an issue touched later waits longer; doctor's own probe write
precedes the receipt it prints, so a reader's sandbox is proven for the
writes after it and the probe's own write rests on the values set
before it; a profile with no notes root keeps the run notes where the
session puts them, and the close's census reads them only when the
session names their root as `DIR`; the texts an
issue session posts to an issue itself (an issue it files, a
sweep issue's lines) are checked by no command, the Output law alone
binding them, and a reader may want a check; a Ready ticket whose issue a
session of the other queue took stays Ready on the board until the issue
closes, which the handoff entry refused for a handed-off ticket, and the
skipping session's comment is what says why; whether the pages alone
carry a session with no skill of its own is unproven until the first issue
is built from them and reviewed; the page is a sixth topic file, so every
ticket run's law pass gains a reader, and the pass's `ls` list grows to
eight documents (the cost the process-page entry's Doubts named at its
fifth); the labels `sweep` and `handed-off` do not exist until first used,
and the page names the command the using session creates them with; a
ticket whose issue a session of the other queue closed is marked a
duplicate when nothing of its block remains, which the first such case
tests; a reopened issue carries its old claim comment, which the recheck
reads as an earlier claim, and the first reopened issue decides the form
(a reopen comment, or the recheck reading the comments since the last
close); the threshold's reason is the session's context alone, and a round
above twenty measures it; the no-date law reads an example value (a
timestamp in `docs/agents/cli.md`) as no date, which a reader may dispute.

## 2026-12-23: A branch that adds a file whose name matches the profile's scratch patterns fails `scan` and is refused by `pr open`

A scratch file is a file a session writes for its own use (a draft of a
commit message, a patch, a review's diff), never meant for the branch. A
new optional profile table, `[scratch]`, has one required key,
`patterns`: a list of shell globs over a file's own name (its last path
component), an empty list checking nothing. Only the profile in use
contributes (the one `--profile` names, else the one whose `[repository]
origin` matches the checkout's origin), never every profile's. The glob is
the `Glob` library's (`System.FilePath.Glob`, 0.10.2 in the flake's
nixpkgs pin; its page,
https://hackage.haskell.org/package/Glob-0.10.2/docs/System-FilePath-Glob.html,
lists `compPosix` with recursive wildcards and number ranges off),
compiled with `compPosix` and its error recovery off, and matched with
`matchDefault` and `matchDotsImplicitly` on: `*`, `?` and `[...]`
(ranges, `!` or `^` negation, POSIX classes, as spiked on the pin); `**`
reads as `*`; no number range and no escape character (`\` matches
itself, `[*]` a literal star); a `*` or a `?` takes a leading dot, as
git's ignore rules do (`gitignore(5)`: "An asterisk "*" matches anything
except a slash"; a reader's `git check-ignore -v .x.patch` under a
`.gitignore` of `*.patch` answered `.gitignore:1:*.patch`);
case-sensitive. The parser refuses an empty pattern, a pattern holding
`/`, and what Glob refuses, in Glob's words (`compile :: unclosed [] in
pattern`). The pattern type, its parser and the match
(`scratchFilesAmong`: each file by the first pattern in order its name
matches, in git's order) are a new public pure module,
`AgentSessionTools.ScratchFiles`, beside the profile as `Term` is: `scan`
and `pr open` both decide by it, so it cannot be either command's
Internal module. A new `Git` read, `addedFilesSince`, lists the paths
`HEAD` adds against a base (files, symbolic links and submodules alike):
`git diff -z --name-only --no-renames --diff-filter=A
--ignore-submodules=none <base> HEAD` (`git-diff(1)`; `none` "can be
used to override any settings of the ignore option in git-config(1) or
gitmodules(5)", so an added submodule is listed whatever
`diff.ignoreSubmodules` says, as a spike and a `GitTest` case show), and
with no base `git ls-tree -r -z --name-only --full-tree HEAD`
(`git-ls-tree(1)`), every path of `HEAD`. `scan` reads it, when the
profile in use has a pattern, against the merge base it already takes,
and reports each match in a new field, `scratchFiles`; a scratch file
fails the scan (exit 1) as a hit does, its verdict opening `FAIL: <n>
scratch file(s) added by the branch; ` before the terms clause, and one
`scratch <path> <pattern>` line each between the hit lines and the
`allowed` lines; no allow entry touches one; with no merge base every
path of `HEAD` counts, as every commit does for the terms. `pr open`
reads it, when the profile in use has a pattern, against the merge base
of `HEAD` with `origin/<base>`, the base the open targets, and refuses
each match (`ScratchFileAdded`, after every other refusal): `the branch
adds a scratch file (<path>); its name matches the profile's scratch
pattern <pattern>; take it out of the branch (the next command keeps it
on disk), commit and push`. The run's one next line is then `git -C
'<root>' --literal-pathspecs rm --cached --ignore-unmatch -f --
'<path>' ...` over every scratch file, in place of the already-open
refusal's, since the file leaves the branch first whether or not a pull
request is open: `--literal-pathspecs` takes each path as itself, "no
globbing, no pathspec magic" (`git(1)`), since quoting keeps a path whole
for the shell only and git would read `*.patch` or `a[1].patch` as a
pattern naming the base's own files too (two readers' spikes);
`--ignore-unmatch` passes over a path already out of the index, `-f`
removes one whose staged content differs from both HEAD's and the
file's on disk (`git-rm(1)`: with `--cached`, "the staged content has to
match either the tip of the branch or the file on disk"), and `--cached`
keeps the draft on disk. With a pattern and no merge base with
`origin/<base>` here (the base not fetched here, the clone shallow, or
a mistyped base), `pr open` lists no file and refuses on that fact
alone (`NoMergeBase`, which carries the base branch, from which the ref
`origin/<base>` is built; the facts the plan reads say only that no
merge base was found, `NoMergeBaseFound`, and the plan takes the base
from the open's own, so one source), in the scratch refusals' place,
and only when the profile in use has a pattern, a precondition the plan
owns: `no merge base with origin/<base> here (the checkout); the files
the branch adds cannot be told from the base's: the base not fetched
here, the clone shallow, or a mistyped base; the next command fetches
the base and deepens the history, which mends the first two, and a
mistyped base needs --base or default-base fixed`, its next line `git
-C '<root>' fetch --deepen=2147483647 origin
'+refs/heads/<base>:refs/remotes/origin/<base>'`, in place of the
already-open refusal's. The explicit refspec writes `origin/<base>`
whatever fetch refspec the clone has, a single-branch clone's included
(`git-fetch(1)`, "CONFIGURED REMOTE-TRACKING BRANCHES"), and the base
reaches git only inside it, after its `+`, so a base beginning with `-`
is never read as an option (a reader's spike: the fetch of the base
`-x` exits 0 and makes the ref; an `--end-of-options` this line carried
for that reason in one commit of this change guarded nothing and went);
`--deepen`
deepens a shallow clone by that many commits, and a complete clone
accepts it where `--unshallow` is refused ("--unshallow on a complete
repository does not make sense", `builtin/fetch.c`); the count is the
depth git's own `--unshallow` asks for, `depth = xstrfmt("%d",
INFINITE_DEPTH);` (git 2.56.1, `builtin/fetch.c:2720`) with `#define
INFINITE_DEPTH 0x7fffffff` (`commit.h:260`).
The session's spike on git 2.56.1: in a complete clone the fetch exits 0
and changes no merge base; in a `--depth 1` single-branch clone it
creates `origin/<base>` and restores the merge base; in a `--depth 1
--no-single-branch` clone it restores the merge base. The first next
line the change printed, `git fetch origin '<base>'`, mended those two
causes in no clone of these kinds (four readers' spikes): a
single-branch clone gets no `origin/<base>` from it, and a shallow one
no merge base; in a complete clone that had not fetched the base it
does make `origin/<base>` (a reader's spike).

The wiring module of the `pr` group stood at the wiring limit (150 of
150), and the new field and stop argument would pass it. The limit is
not raised and no line is squeezed; its reason, as `ModuleRulesTest`
writes it, is "A wiring module past this holds a decision that belongs
in a command module". One decision moved into a command module: `pr
body`'s state-file path, which the wiring built and `pr open` builds
inside its command, is now built inside `Pull.Body` from the state dir
as `pr open`'s is. The rest moved no decision: the posting terms (every
profile's plus the two built into the tool, `scanTerms`, a decision
already in `Scan`), which the wiring computed twice, are a value
computed once in `located` in `Console.AgentSessionTools.Setup`, which
the wiring limit does not bind (it binds the
`Console.AgentSessionTools.Command.*` modules), and carried by `Located`
as `terms`, in the place of the profile list whose one reader they
were, beside the profile in use's scratch patterns (`scratch`, through
`scratchPatterns`, shared with `runScan`).

Supersedes, in part: "`scan` runs with every profile's terms;
`--profile` picks the base only", with "A profile's allow entries scope
one of its terms to named paths of the checkout it is in use for",
which already superseded it in part ("`--profile` now picks the base
and the allow entries"): `--profile` now picks the base, the allow
entries and the scratch patterns; the terms stay the union. Of that
allow-entries entry, also: "`scan` reads three things" (it now reads a
fourth, the paths the branch adds, under a `[scratch]` table); "a scan
whose every hit is allowed exits 0" (a scratch file now makes it exit
1); and its verdict openings, "`OK: 3 private term hits, all allowed,
...`" and "At 0 the verdict reads `OK: no private term in ...`" (a
scratch file now opens the verdict `FAIL: <n> scratch file(s) added by
the branch; `, the terms clause after it); and its Doubts' "`scan
--help` runs to ten lines" (the help now adds the scratch sentences). "The already-open
refusal's next command follows the saved body" and "The title parses at
the command line; the remaining refusals accumulate" (the already-open
refusal's next line is the stop's one next line): the scratch next line
and the no-merge-base next line now come before it.

Reason: a session drafted its commit messages in files in the worktree
(`msg.txt`, `msg2.txt`); a repository's `.gitignore` named `msg.txt`
alone, a follow-up commit's `git add -A` took `msg2.txt` into a pull
request, and it squash-merged unseen; no check read the file list (the
issue the change closes). The null was the ignore file alone, or a global
excludes file: the repository's ignore file is the hand-kept rule that
broke (it named one draft, not the pattern), and neither stops `git add
-f`, a commit made on another machine or before the rule, while nothing
at the pull request's boundary or before a push reads them. The issue's
own example patterns are globs (`msg*.txt`, `*.patch`, `review.diff`);
read as a regex under the profile's existing `Pattern` (regex-tdfa),
`msg*.txt` matches `msg.txt` and not `msg2.txt`, the second draft, while
as a Glob pattern it matches both (a spike on the pin), so a pattern
copied from the issue would silently miss the very file it is for. The
patterns are the profile in use's alone, where the terms are every
profile's: the entry "`scan` runs with every profile's terms;
`--profile` picks the base only" refused the named profile's terms alone
because "the flag became a way to narrow the scan by accident", and a
scratch pattern differs from a term there: a term names a secret
wherever it appears, so another profile's term guards this checkout too,
while a scratch pattern names one repository's own drafts, and another
repository's patterns (its `*.patch`, say) would refuse files this one
adds on purpose. `pr open` refusing with no merge base engages "The
merge base is a `Maybe`: with none, every commit is scanned", which
refused "a failure on no base (the first push could never pass its own
hook)": `pr open` is not the push hook, its refusal names a next
command that mends two of the three causes, and listing the base's own
files as the branch's was the worse answer; `scan`, the push hook's
command, keeps that entry's rule. The git read's receipts (a spike on git 2.56.1): with
`--no-renames --diff-filter=A` the listing holds a name renamed into the
range, leaves out a file the base had (even modified) and one added and
removed inside the range, and keeps a tab and a non-ASCII letter raw;
without `--no-renames` the renamed-in name is missed; under
`diff.ignoreSubmodules all` an added gitlink is missed without
`--ignore-submodules=none`. Glob's receipts:
`compPosix`'s own default recovers from an unclosed `[`, reading it as a
literal; with recovery off it is refused; the empty pattern and `a/b`
compile, so those two refusals are the tool's own; `matchDefault` alone
leaves `.x.patch` unmatched by `*.patch`.

Refused: the regex `Pattern` for this key (the receipt above); a pattern
over the path (a scratch file is known by its name, and `/` is refused so
no pattern silently never matches); every profile's patterns (each
repository lists its own); the ignore file alone (the null above); git
doing the match (`:(glob)` pathspecs or `ls-files --exclude`: the
decision would live in IO, and the fake git could not decide it
faithfully); the index or the working tree as the subject (the push and
the pull request carry commits); a per-commit read of the added files,
as "`scan` reads the lines every commit since the merge base added" reads
the added lines (that entry refused the tree diff because "a term added
and removed within the range nets to nothing": a term's text leaves with
the push whatever the tree holds, while this check's subject is the pull
request's file list, which a file added and removed inside the range is
not in, and the next command's `git rm --cached` could never clear a
per-commit finding short of rewriting history, which the check does not
ask of a session); a next command per
file (one next line per run); `pr open` counting every file of `HEAD`
with no merge base, as `scan` does (its stop would say the branch adds
the base's own files, and its next line would take them out of the
index); a `scratchKeys` list beside the other tables' (a key list serves
a required table's missing-table error, and no command requires
`[scratch]`); raising the wiring limit (above).

Doubts: a pattern cannot scope to a directory; `--profile` naming another
profile drops this checkout's scratch check, or applies that profile's
patterns, a second way the flag narrows the scan beside the allow
entries', accepted for the reason above; `scan` with no merge base counts
every file of `HEAD`, so a repository that tracks a file the patterns
name, with its base never fetched, fails the scan on it, while `pr open`
refuses on the missing base instead, since `scan`'s report names no
command and `pr open`'s next line would act on the files; a scratch file
added and removed inside the range is in no tree and passes, while a merge
commit keeps it in the history the push carries; after `git rm --cached`
and a commit the file stays in the branch's earlier commits (a squash
merge drops it, a merge commit keeps it in history); a name that is not
UTF-8 is decoded leniently before the match, so the next line names it
with U+FFFD and git finds no such path, and with `--ignore-unmatch` the
other paths are still removed; after a criss-cross merge (two merge
bases) `git merge-base` answers one ("When the --all option is not given,
it is unspecified which best one is output", `git-merge-base(1)`), so a
file the base branch added and the branch merely merged can be reported
as added; the no-merge-base next line mends a base not fetched here and
a shallow clone, not a mistyped base or unrelated histories, which no
fetch gives a merge base, so for those the refusal repeats until the
base is right; in a single-branch clone the fetch's explicit refspec
makes an `origin/<base>` that a later plain `git fetch` or `git pull`
does not update, since the clone's own fetch refspec names one branch
alone, so after the base moves on and the branch merges the newer base,
a file the base added since counts as added by the branch and the
scratch next line would take it out of the index (an adversarial
reader's spike); in a sparse checkout the scratch next line passes over a
scratch file outside the sparse-checkout patterns and leaves it in the
index (`git-rm(1)`: "git rm will only remove paths within the
sparse-checkout patterns"; an adversarial reader's spike), and whether
`--sparse` mends it is unspiked; `pullOpenRefusalStop`
takes the body file and the checkout root as two `FilePath`s in a row, so
no type stops a swap (`RenderTest` pins the root's place); this tool's own
profile on the owner's machine has no `[scratch]` table, so the pre-push
hook checks no scratch file until one is added; the example profile lists
the issue's three patterns, so CI's `scan --profile example` fails a pull
request of this tree that adds such a file, which none tracks today.

## 2026-12-24: The re-pass's rows and cap, the readability grain, one brief file per lane, the session's lane duties and the context floor land on the pages, from the first issue run

The first run of a session from the pages alone (an issue session, one
of the owner's own, which built pull request 41) kept a friction file;
an audit read its close against the pages; and the owner's own rule
store and skills were diffed against the pages. Each line below names
its source: a friction line (the file's 16 lines), an audit finding (the
audit's 11), a conduct item (the diff's 12 generic items), a row of the
review of pull request 41 (R41-n), or the review of this change (its
rounds' readers and the session's own hand).

- `AGENTS.md`:
  - the Words' "A run" gains a change with neither ticket nor issue, a
    run that fills the whole review table as a ticket run does, with no
    ticket duties, whose pickup rule and block are the owner's kickoff
    instruction, and gains a hold's stop as an end of a run beside Done
    and a handoff (the review of this change);
  - the run notes' `<run>` is defined: the ticket's id, for a bundled
    pull request the lowest ticket id of the bundle, the branch
    `issue-<N>` for an issue, the branch's name for a change with
    neither, each `/` in a branch's name read as `-`; the directory sits
    under the profile's notes root; a second session on one machine takes
    the next free numeric suffix (`<run>-run-notes-2`, then `-3`) when
    the directory is already there, a session taking a handoff among
    them, which reads the stopped session's directory on that machine;
    the directory is named by its name, never a path, in the first
    comment on the ticket, in the pull request body or in a handoff's
    last commit message, a session taking a handoff naming its own `-2`
    directory beside the earlier name (friction line 1; the review of
    this change for the forms); the run notes' contents gain the briefs
    and the friction list (the review of this change);
  - the Words gain "a scratch file" and "a scratch pattern", which five
    places used with no definition (the README, `docs/agents/cli.md`,
    the helps, the example profile and the entry "A branch that adds a
    file whose name matches the profile's scratch patterns fails `scan`
    and is refused by `pr open`") and the Words did not define;
    "scratch" before any other noun (a scratch repository) keeps its
    plain sense and not the profile's term (R41-6);
  - the Words gain "the friction list" (the review of this change);
  - the two queues' sentence lets a session work from the owner's
    kickoff instruction for a change with neither, and the durable homes
    name that change's home: the pull request body, as for an issue,
    with no issue; the run notes named there, in the ticket or in a
    handoff's last commit message hold the rest (the review of this
    change);
  - the session runs `hpack` before `nix fmt` and the gate whenever it
    changed `package.yaml` or added, removed or renamed a file under its
    globs, or a merge brought such a change (friction line 9; the review
    of this
    change for the removed and the renamed: the `.cabal` file lists each
    module by name, and one lane's spike, a module removed and `hpack`
    run, changed that one line);
  - the pre-push line names the scratch-file check, under a profile with
    a pattern, beside the private-terms scan (R41-6);
  - the Git and gates law gains the two-way read of a merge from the
    base (conduct item 5);
  - the same law's pathspec bullet names its one exception, the commit
    that ends a merge, which takes no pathspec, since git refuses a
    partial commit during a merge, `git status --short` read before it
    so only the merge's files are staged (one reader's spike in the
    fourth round; the review of this change);
  - the same law gains the conflict-marker count, as a numbered list:
    the merge committed, the files the merge commit touched and still
    holds listed, each counted by grep, the count read and never the
    exit, a marker mended by an amend of that unpushed merge (`git add`
    of the mended files, then `git commit --amend --no-edit`, a merge's
    commit), the list run again on the amended merge and every file it
    lists counted again, the push last (conduct item 7; the review of
    this change for the order, the deleted files left out since grep on
    a missing file exits 2 with no count, the exit, which grep sets to 1
    at a count of zero, and the amend);
  - the Process law names the handoff of a change with neither, at a
    stop before the merge: its branch pushed with a last commit saying
    what is next; has such a change claim the open, unassigned issue it
    overlaps as a ticket's is claimed; and names the hold's stop, made
    in a handoff's place under an owner's hold, where the work stays
    claimed, as the Words' run definition and the one-run-per-session
    row of the process page do (the review of this change).
- `docs/agents/process.md`:
  - the review table's paragraph on readers names the readers' model and
    reasoning-effort setting in the pull request body (audit finding 7);
  - the same paragraph says the law pass, readability, adversarial and
    coherence each start a reader (the review of this change);
  - the same paragraph lets a row the table gives no reader have one,
    one reader per row, when the diff is larger than the session can
    read whole in its context, about a thousand lines (friction line
    10);
  - the readability row takes file groups when a change touches more
    than ten files, one auditor per group (friction line 7; audit
    finding 8: pull requests 30 and 35 had grouped with no entry);
  - the law-pass row gives the one command that extracts every entry's
    Refused and Doubts lines (friction line 13);
  - the text-finding paragraph names the two sections that end a fix
    lane's list, `Not fixed` then `Questions` (the review of this
    change);
  - the Review table section gains the re-pass paragraph (friction line
    16; audit finding 9): the rows with a live trigger over the delta,
    each trigger read from the delta (the law readers whose documents
    the delta's paths, identifiers and key words hit, grepped as the
    sweep column's law pass derives its list; adversarial, coherence,
    decided scope and the coinage report always; readability per page or
    help the delta edits, the pair in a ticket run's re-pass and the
    sweep tier's one reader in a sweep run's, the body's readability cell
    naming the readers' count, and no readability reader for a module or
    test, which the law readers' and adversarial's read covers; test
    honesty on code or a
    pinned string; the miss loop on a fixed miss; the shape check on a
    new type, module or abstraction; compile the samples on a code block
    added to a block or a design section; architecture conformance
    never, a close's row) (the review of this change);
  - the same paragraph counts the rounds from the first review round,
    has a re-pass follow every fix lane and every text pass but the last
    (a text pass: the session's own application of a round's text
    findings), stops the re-passes when a round finds no HIGH on what it
    read (the diff in round one, the delta after, so round one with no
    HIGH can be the stopping round) or after the fourth round, and has
    the session apply the stopping round's findings inside the scope as
    the text-finding paragraph says, by hand or by a lane whose diff it
    reads, with no re-pass after, the close's own in-scope fixes the
    same, the findings outside the scope filed, the body saying in one
    line under its table which stopped them and that the last pass
    followed (the review of this change);
  - a cell with no trigger reads `no trigger: <reason>`, a `-` being
    blank to the audit, and a re-pass takes a column of its own in the
    body's table (audit finding 3);
  - the session process gains the row `a lane`, the session's duties
    around a lane: the launch receipt, the lane's id in the harness's
    list of agents (conduct item 9);
  - the row points at a subsection, A lane the session restarts, a
    numbered list of the session's steps, each with its reason: the
    first change of a decision text mid-run is a new file beside the
    first, `decision-text-2.md`, the first kept, and goes to the live
    builder lane as one message naming the new file and its md5; the
    second stops the lane, and the lane is started again from one
    consolidated brief under its name with the suffix `-2` on every name
    of its own, a build lane's included: `build-2` is a restarted build
    lane, where a second build lane of a run is `build-b` (conduct item
    2; the review of this change for the new file, which keeps every
    text the lane was told where a file rewritten in place moved the
    text under every holder of it and dropped the first, for the names,
    and for a reader's decision text, which does not change while the
    reader runs: the session holds its edits until the reader returns);
  - in that subsection, the stopped lane's uncommitted diff is discarded
    by the session, its commits kept: the stopped lane's detached gate
    ended first, by a wait to its end, its log copied to
    `receipts/<gate>-stopped.log` and `gate forget`, which refuses a gate
    still running; then one call of `git restore --source=HEAD --staged
    --worktree` over every path `git status --short` lists under the
    lane's write set or among its ripples (named by kind: the `.cabal`
    file hpack rewrote and the files `nix fmt` lists in its log, never a
    status row read as a ripple, since a row does not say whose edit it
    holds, and a session's own uncommitted edit outside the write set
    would otherwise be restored with the lane's), modified, added,
    deleted or renamed, never a `??` row; then, as a second call,
    `git clean -f` over the `??` rows among the lane's paths; `git
    status --short` read after each (conduct item 2; the review of this
    change for the commands, spiked twice in scratch repositories on git
    2.49: a staged edit, an unstaged edit and a staged new file restored
    and an untracked file cleaned, exit 0; a path git does not know
    failed the restore whole, exit 1, nothing restored; the first
    draft's `git checkout --` left a staged edit, and `git clean -f`
    passes over a staged new file; a restore over the modified and added
    rows alone left a staged delete and a staged rename in the tree,
    where one call over every row but `??` left the status empty);
  - in that row, a stopped lane's own agents, which outlive it, are
    listed and stopped by id (conduct item 4);
  - the row `the context floor`: the remaining-context figure the
    harness or a hook of the owner's prints, where one does, read after
    each lane or round; at that line's own warning, or at a tenth of the
    context left where the line gives a count, the session writes its
    handoff and stops, or, under an owner's hold, makes the hold's stop
    (the commit of what landed, then the stop; the owner's line, the
    process page's list of what no session changes) in the handoff's
    place; a close under way finishes its posts (the body with its table;
    a ticket's close comment) and stops, merging only when the merge is
    all that remains and no hold is on it, else handing off or making
    the hold's stop (conduct item 1; the review of this change for the
    two forms of the figure, the hold and the close);
  - the owner's line says a kickoff instruction that holds the push or
    the merge is the owner's word for that run, and that a stop under a
    hold is not a handoff: the work stays claimed, since the owner who
    holds it lifts the hold by pushing, by merging or by handing off in
    the session's place; under a held push the session commits as the
    handoff does and stops, the last commit's message naming the hold,
    saying what is next and naming the run notes, the one durable home a
    held push leaves, its run notes and its last message naming the hold
    too; under a held merge it runs the close checklist whole, makes
    every post of the close but the merge, opens the pull request ready,
    the body naming the hold, and stops, the owner moving the ticket to
    Done at the merge or the next session at its pickup; a stop before
    the close under a held merge, the context floor among them, is the
    held push's stop, and the ready pull request opens at the close alone
    (the session's reading of the owner's question on the two kinds of
    session, which the decision text quotes, derived in the Reason
    below; the review of this change for the forms, and its fourth round
    for the close before a merge-hold's stop, since a session that
    stopped on opening had written no time table and nothing moved its
    ticket to Done);
  - the pickup row reads the checkout's state first, before the claim,
    and any status row there (a modified, staged, deleted or renamed
    file, an untracked one too) stops the session with no claim, no
    branch and no handoff, its last message naming the file and the rows
    and nothing else, since no run has started and its run notes have no
    name yet, and since the gate reads every tracked file as it is on
    disk, unless the owner's kickoff instruction says what to do with it
    (conduct item 6; the review of this change for the stop before the
    claim: a handoff's label over such a file would hand the next
    session on that machine a tree nobody verified; and for the rows,
    read whole, since the gate's read covers a staged, deleted or renamed
    file as it does a modified one);
  - the pickup row's handoff clause has a ticket session commit what
    landed by pathspec and push the branch before its handoff comment,
    as the issue handoff does (the fourth round's readers: the floor
    row's reason assumed a pushed branch, where the ticket's handoff
    named a comment and a label alone);
  - the issue handoff commits what landed in two calls, `git add` of the
    files the session created then one commit by pathspec, or, when the
    session changed no file of its own, `git commit --allow-empty
    --only`, an empty commit that leaves the index alone (the review of
    this change: spiked in scratch repositories, a bare `git commit
    --allow-empty` committed a file another hand had staged, where the
    pathspec commit left it staged and `--allow-empty --only` made an
    empty commit with the file still staged; and a pathspec commit
    naming a file never added failed whole, nothing committed);
  - the section The two queues gains the session whose work is a change
    with neither: its pickup rule and its block the owner's kickoff
    instruction, its tier a ticket run's, its branch named by the
    instruction and cut from the base, an open issue it overlaps claimed
    by the claim rule, its handoff the issue handoff's first two steps,
    the commit and the push, with no label, comment or assignment, the
    next session finding the branch by the owner's instruction, its
    durable home the pull request body, the run notes' name in it (the
    review of this change);
  - the readings table says which words of an issue's body the
    decisions read takes (friction line 3);
  - the readings table says where the checkout's state at pickup goes
    for an issue session, the pull request body's Notes section, its
    last (the review of this change);
  - the readings table points at the time table item for where either
    session reads the friction lists (conduct item 3);
  - the readings table says where an issue session finds the previous
    candidate list: the most recently merged pull request whose body
    holds a heading whose words after any section number start `Census`,
    at any level, found by two commands in a fenced block after the
    table, one saving the fifty merged pull requests gh lists, with their
    merge times and bodies, to a file under the run notes, and one
    printing the number of the newest body holding the heading, each
    line tested at its start, else fresh; the friction read takes the
    same file (friction line 15; the review of this change for the
    heading test, since no page gives a body form, for the file, since
    the first form's `--jq` printed every body into the session's
    context and its grep over that one line of JSON could never match a
    line's start, and for the fifty, which gh picks as the most recently
    created of the merged, one reader's observation under
    `GH_DEBUG=api`, where an earlier round's spike could not tell merge
    order from creation order);
  - the time table item points at the re-pass paragraph and names each
    re-pass as a stage (friction line 16);
  - the same item makes a debugging detour its own row with the code
    instrumented directly and the instrumentation removed before the
    commit (conduct item 8);
  - the same item says the friction list is written as it happens and
    posted with the table, and points at the Words for the word and its
    file, `friction.md` (conduct item 3; the review of this change);
  - the same item says, once for both kinds of session, that the session
    that next changes a page reads, before its first edit of a page,
    every friction list posted since the last merged commit on the base
    branch's own line that changed a page, read with its committer time
    in UTC (`TZ=UTC git log -1 --first-parent --date=iso-strict-local --format='%h %cd' origin/<base> -- AGENTS.md docs/agents/`),
    in the tracker's close comments and the merged pull request bodies
    at or after that time, the bodies read from the file the two
    commands save (the review of this change: on this change's own
    branch the read from `origin/master` without `--first-parent` gave a
    commit of the merged branch under the base's last page merge, and
    the read with it gave the merge; a hash alone gives the walk no time
    to compare `mergedAt` with; and the `%cI` form printed the
    committer's own offset where `mergedAt` is UTC, so compared as text
    the two misorder across zones, where the UTC form, spiked by the
    last fix lane, prints the form `mergedAt` uses);
  - the filing paragraph makes the close read each `Not fixed` line of
    every fix lane's list and every JUDGMENT finding: fixed in the close
    inside the change's scope, filed outside it, dropped with its reason
    when it names no defect (audit finding 1; the review of this change
    for the three readings).
- `docs/agents/briefs.md`:
  - the opening paragraph says a brief is one file,
    `briefs/<round>-<lane>.md`, which the dispatch message names and
    nothing more (audit finding 10);
  - the opening names a restarted lane's names, `-2` on every name of
    its own, from one consolidated brief, taught there (the review of
    this change);
  - the opening says a builder lane edits the tree and a reader edits
    nothing (the review of this change);
  - the opening's sentence on the brief's one file closes after the
    file's name, the naming rules their own sentence (the review of this
    change);
  - the section "Every brief" gains a builder lane's fork: the session's
    own reads held, the fork re-reading whole what moved since the
    session's read, by the commits since and by the uncommitted edits
    `git status --short` lists; never a reader (friction line 4; the
    review of this change for the status read, since a commit range
    misses an uncommitted text pass);
  - the same section gains the decision text as a file where the design
    document is not among its sources (friction line 5);
  - the same section gains the read of a wait the harness backgrounds:
    its verdict is its output file's first line and the harness's own
    `[exited with code N]` line its last, where the exit is read, that
    last line marked as one run's observation of a command backgrounded
    on purpose, the first line alone read as the verdict at the bound
    and a poll finding neither line a stop; the poll every `[gate]
    poll-seconds` of the profile in use, since the wait prints once, at
    its end; the poll a read of the lane's own output file, which the
    core allows, where the harness's notice against polling concerns its
    notification (friction line 8; the review of this change for the
    first line, which an earlier draft of this change had as the last,
    for the harness's line, one lane's spike, and for the poll's reason
    and the notice, its fourth round);
  - the report core names a report after its file's base name or its
    group's name from the brief, repeated in the body's readability cell
    at the close, and has the session save a report or a list handed
    back inline to the path the agent was told to write, the list's own
    or the report's, at once (the review of this change);
  - the builder template takes the fork arm of its Law slot and the
    decision text's file arm (friction lines 4 and 5);
  - the builder template takes the `Not fixed` and `Questions` sections
    of a fix lane's list (audit finding 1; the review of this change for
    the questions);
  - the builder template takes the `hpack` clause (friction line 9);
  - the builder template takes the backgrounded wait's poll, every
    `[gate] poll-seconds` of the profile in use, the gate wait's own
    interval, for the file's last line (friction line 8; the review of
    this change);
  - the builder template takes a resumed lane that finishes its work
    before it gates and commits once, the stopped lane's gate found by
    `gate status`, waited out, its log copied to
    `receipts/<gate>-stopped.log` and forgotten first (conduct item 10
    also commits the finished work before the lane goes on, and this
    change does not take that commit; the review of this change for the
    order, the gate and the log's own path, since the resumed lane keeps
    its name and the two copies would share one path);
  - the builder template takes the inline hand-back of a report the
    harness refuses to write, with its reason in both lists (the review
    of this change);
  - the builder template takes the re-read of each file of a fix lane's
    write set before its first edit in phase two, since the hand-back
    between phases resets the harness's record of which files the lane
    has read (observed in this change's first-round fix lane, in its
    second phase: its first eight edits were refused as edits of unread
    files; its report under that run's notes);
  - the reader template takes the file groups (friction line 7);
  - the reader template takes git's isolation for a probe repository and
    for the probe copy's own calls, the two variables, the excludes
    override and the inline identity (friction line 11);
  - the reader template takes a probe repository as a finding's one
    spike, which needs no `doctor` while it runs no command of the tool
    (friction line 12);
  - the reader template takes the placeholder gh login file's seven
    lines, written after `doctor`, and the detached HEAD for a `pr open`
    probe, after the copy's commit, and runs a printed next line that
    names the tool through the built binary, and a printed `git` line
    only inside a repository under the reader's dir, from the copy's
    root when it has no `-C` (the protocol notes of the review of pull
    request 41's readers; the review of this change for the order and
    the root);
  - the reader template takes the extraction command, the same as the
    process page's, with its six label forms (friction line 13; the
    review of this change for the sixth);
  - the reader template takes a Seed arm for the reader of a row the
    table gives no reader of its own (friction line 10) and the first
    reader's instruction verbatim in the auditor's Seed, the auditor
    dispatched by the session once the first reader's report exists (the
    review of this change);
  - the reader template's Re-pass slot takes the previous rounds'
    reports of the reader's document or file and a finding closed on a
    false premise, its pin slot every run-notes artifact the brief names
    with the md5 the session read at dispatch and a mismatch as a stop,
    the decision text's file and the previous rounds' dispositions files
    among them, its read-only gh list `gh pr list`, its Report line the
    backgrounded wait's first-line and last-line read, and its slot
    sentence sends `<your dir>` to the session and the Counts line's
    figures to the reader (the review of this change);
  - each new template line has its reason in the list below its
    template.
- `docs/agents/writing.md`:
  - keeps its two quoted examples (`Exit`'s haddock and first two
    constructors; `Module`'s fields) and marks each on the page as a
    quote, "in the tree", naming its file and declaration, the marks new
    in this change, and names its rejected example as the same `Exit`
    written wrong (friction line 14, which asked for a pointer or a
    check; the review of this change kept the quotes under the law,
    since a pointer sends every reader to the file for the form the page
    teaches);
  - says under Prose that a block quoted from the tree, in any doc, is
    marked as a quote, named by its file and declaration, and changes in
    the same commit as the declaration it quotes, by the rule under the
    heading "Read first, by kind of change" of `AGENTS.md`, named by its
    text, and that a fragment quoted inside a sentence (a name, a
    one-line haddock, a one-line declaration) carries no mark and is
    bound by the same rule, changing in the same commit as what it
    quotes (the review of this change);
  - its opening says what the page covers, that a pull request body's
    shape is the process page's, that an example block so marked is a
    quote and that a fragment quoted inside a sentence carries no mark
    and changes with the code it quotes (the review of this change).
- `docs/agents/cli.md` and `docs/agents/testing.md`:
  - `cli.md`'s two scratch-pattern sentences point at the Words and at
    `AgentSessionTools.ScratchFiles` in place of a second definition, its
    `pr open` scratch paragraph reflowed for them (R41-6; the review of
    this change);
  - three older uses of "scratch" in the profile's sense read
    "scratch-file": `cli.md`'s refusals and `testing.md`'s two lines, its
    refusals and its live-run line, so the Words' carve-out reads true
    (the review of this change).
- Recorded here: the reason for the suite's scratch repositories passing
  `-c core.excludesFile=<an empty file>` on every git call their helpers
  make (`docs/agents/testing.md`), since a global or XDG excludes file on
  the machine otherwise hides a file a case adds (a spike under a global
  ignore of `*.patch`: `git add -A` left `a.patch` out; with the override
  it took it); the pull request that added the override wrote it on the
  page with no entry (R41-2), and the reader template now carries the
  same override. Noted here, decided by no page: two git facts from the
  owner's own rule store (conduct items 11 and 12): a linked worktree's
  `.git` is a file, not a directory, so a check for a checkout reads
  either; a pathspec with `**` matches a directory's own top-level files
  only with the `:(glob)` magic; this entry notes them and decides
  nothing, and each gets an entry of its own and its page line in the
  change where it first bites a run (the Doubts: the two facts live only
  here).

Reason: the issue session's friction file (16 lines, of which the record
bears out 14 whole and 2 in part, lines 5 and 10, where the record could
not show what its brief said: one count) answers in part the Doubt of
the entry "A session of either queue claims an issue the same way, the
close checklist reads without the tracker, and the briefs have a page"
("whether the pages alone carry a session with no skill of its own is
unproven until the first issue is built from them and reviewed"): of the
16 lines, 14 were page gaps (a second count, a different set, lines 2
and 6 the exceptions), closed here; line 2 was the owner's own kickoff
prompt against the doc-with-code law, not a page defect, and line 6
(which other model, and its cost) is closed only in part: the body's
model and effort line (audit finding 7) now says what the page asks of
it, and which other model, at what cost, stays open. The audit of that
close against the pages found two duties skipped (the filing rule, its
finding 1, so about two dozen findings stayed in its run notes for the
sweep; the review table's `-` cells, its finding 3, blank by the page's
own words, left in the table at the merge) and four places where the
pages decide nothing (what a re-pass runs, finding 9; what a cell with
no trigger says, finding 3 again; where a brief is kept, finding 10; the
readability grain, finding 8, which the project's own pull requests 30
and 35 had already read as file groups with no entry). The audit's other
five
findings are the body's and the owner's, with no page line, noted for
the next audit's verdict: that pull request's test-honesty cells (its
finding 2), its architecture row's fourth `no tracker` line (4), its
TODO age unjudged (5), its time rows overlapping (6), and the owner's
own move of that run's notes after the run (11). The diff of the owner's
own rule store and skills (the owner's line of `docs/agents/process.md`
names them; kept outside this repository), which the reviewing project
session ran under, against the pages (309 lines: 189 on the pages, 103
specific to the owner's employer or person) found 17 generic lines the
pages lacked, merged into 12 items, none of which the friction file
shows, so that store was not what separated the issue session from the
reviewing session; the pages' gaps were. Ten of the 12 items are page
lines above; items 11 and 12 are the two git facts. The review's
findings on pull request 41 are issues #42 to #47 (four issues and two
sweep issues), filed on the repository on the owner's word, since a
session of either queue can take them; R41-2 and R41-6 are mended here
and not filed (the excludes-file reason recorded above; the scratch-file
lines of `cli.md` and `testing.md` with the Words' carve-out). The
extraction command matches its labels anywhere in a line and in six
spellings. Over the log at this change's base, 37 labels of the older
entries open mid-line, on 35 lines (21 Refused and 16 Doubts; two lines
hold two labels), one entry spells the label in the singular and two
spell it Refused again and Doubts, corrected; over that log the
line-start form (the two labels anchored at the line's start) prints
1,506 lines and misses 38 label lines in 21 entries, the 35 mid-line
lines by the anchor and 3 lines by the other spellings, and the
five-pattern form prints 1,643 lines and misses none of those, by a grep
for the five label forms over the log against the lines printed; the
sixth spelling, the first entry's Left out on purpose, escaped the five
and was found by the fourth round's decisions reader, so it is the sixth
pattern. This Reason names the labels without their colons, since a
label with its colon anywhere in a line prints that paragraph as a
labelled one. The
session's duties around a lane go on the process page, not the briefs
page: the entry "A session of either queue claims an issue the same
way, the close checklist reads without the tracker, and the briefs have
a page" refused "a copy of a session's orchestration skill as the briefs
page (the page carries the lines every lane and reader needs, not how
one session is run)", and these lines are how a session is run, so they
join the session process, which is written for either queue, and the
brief's home stays on the briefs page as a fact about the brief. The
fork is a builder lane's form alone, first because the law-pass row
wants a reader with no context of the change, and a fork carries the
session's context by construction, so it can never be that reader; and
second because a fork runs on the session's model, where the entry "A
review's readers run on a model other than the builder's" refused the
same model's readers at a lower effort alone; so a reader is never a
fork. The re-pass's rows engage the entry "Two run tiers, a filing rule
for small findings, the theorem read at milestone closes, and a shipped
design section stops being patched", which refused "a vote per row on
whether to run it": each row's trigger is read from the delta (its
paths, its identifiers and key words, whether it edits a page, a help, a
module or a test, a pinned string, a new shape or a new noun), as the
tier is read from the ticket, never argued per row, and the rows that
found behaviour in the ticket runs (adversarial, the law readers, test
honesty) keep a trigger on every delta that can carry it, adversarial on
every re-pass as the sweep column keeps it. The re-pass keeps the
readability pair: a draft of this change gave a re-pass one reader per
page, no auditor, and the receipt against it is this change's own
second round, where the five auditors added 27 stops to the first
readers' 58; so the entries that refused dropping the second reader (the
readers' entry above: "the audit is the law's, the model is the lever";
the two-tiers entry, which dropped it for sweeps alone, a sweep's lines
having had the law's two reads, where a fix lane's delta has had none)
stand, unengaged, and the readers' count is said in the body's
readability cell. After the stopping round the session applies what
remains inside the change's scope as the text-finding paragraph says,
and no re-pass follows that pass: the paragraph's own split stands after
the cap as before it, which engages two refusals; the entry "A session
of either queue claims an issue the same way, the close checklist reads
without the tracker, and the briefs have a page" refused "dropping the
threshold for want of a wall-time reason", and the threshold holds, a
lane above about twenty findings, its diff read by the session, since
the context cost it names is the same after the cap; and the entry "The
process sections move to their own page, and a text finding carries its
replacement" refused "applying a finding that changes behaviour or a
pinned string without its red seen first", and such a finding after the
cap is seen red first as any is, that entry's own line, "a text fix
inside the change mends by the session's hand, a code fix by a lane",
being the rule the last pass follows (a draft of this change had the
last pass by hand at any count, which both refusals forbid). Round one
with no HIGH can be the stopping round, since a round that finds no HIGH
on what it read leaves a re-pass nothing to check. The cap bounds the
rounds, not the mending (the two-tiers entry keeps the debt a change
makes with its session), and the gate and the diff are the last pass's
receipt. The hold rule derives from the owner's question on the two
kinds of session, which the decision text quotes: the two kinds of
session are equivalent, so neither waits for a second session's review
before its merge, and the entry "The push, the pull request and the
merge are the session's on green" holds for both queues; an owner's hold
on the push or the merge for one run is then the owner's one lever under
that rule, given before the run. The hold engages that entry, which
refused "waiting for the owner's word at each push" for the deadlock of
a session that stops at a push: a hold is the owner's word given before
the run, for that run, not a wait for a word at each push; a stop under
it is no handoff, since a handoff frees the work to the next pickup,
whose run the hold does not name, so that run would push or merge what
the owner held; and the deadlock a hold makes is the owner's own, by the
hold, lifted by the owner's push, merge or handoff. Under a hold on the
merge the close runs before the stop, since a close is built from the
session's own transcript (the time table) and nothing rebuilds it later,
and the held push's commit message names the hold, since it is the one
durable home such a stop leaves. The pickup's stop on a changed file
comes before the claim for the same reason the hold's stop is no
handoff: a handoff's label would hand the next session on that machine
a tree nobody verified (its commit by pathspec leaves the file out, so
the label is the half that carries it); the stop names the rows in the
session's last message alone, since no run has started and the run
notes take their name from the run; and a ticket session's handoff now
commits what landed by pathspec and pushes the branch before its
comment, as the issue's does, since the floor row's reason assumed a
pushed branch where the ticket's handoff named a comment and a label
alone. A resumed builder lane finishes its work before its one commit,
against conduct item 10 (a stalled lane "commits its finished work by
pathspec before it continues"), whose reason the page states as the
one-commit rule's cost, accepted: a resumed lane that goes on without
committing the work it finished loses that work when the session
restarts it, since the restart's discard reads the tree, not the lane's
memory; the one commit is kept since the Commits line gives a lane one,
which the session's record reads as the lane's one diff, and a lane
whose decision text changes a second time is restarted from a
consolidated brief in any case. The fourmolu fact (it reads a module's
extensions from its component, so `nix fmt` refuses a module `hpack`
has not seen) is the hpack clause's reason, observed in the issue
session's run, its friction line (line 9, which relays its build lane's
report) the receipt; fourmolu's own page is not cited. The inline
hand-back
of a report the harness refuses to write engages the entry "A close has
a time table, a reader files its own report, a parse names its library,
and a run gets its own session", whose rule is a whole report to a file
and twenty lines back: the harness's permission classifier refused two
writes under `reports/` in one run of this repository's own review, so
the text comes back inline in place of the twenty lines and the session
saves it to the report's path at once, which keeps the report's home the
file and pays the context cost once. The seven harness facts the pages
rest on (a launch receipt in the harness's list of agents and a stopped
lane's own agents outliving it, in the row `a lane`; the harness's
record of which files a lane has read, reset by a hand-back between its
phases, in the builder template; the harness's permission classifier
refusing two writes under `reports/`, in the inline hand-back's reasons;
the harness's closing `[exited with code N]` line, its moving of a
foreground wait to the background on its own, and its notice against
polling that output file, in the Backgrounded commands core and the gate
line) are observations in the reviewing session's runs, in the issue
session's and in this change's own lanes, the harness's page not cited;
the 600 s ceiling alone is the harness's documented figure, cited in the
Words. The pages also take two small changes with no source line of
their own (`docs/agents/cli.md`'s two sentences have theirs, R41-6,
above): the process page's "the reader's own files" and the briefs
page's "your own files" for what was "scratch files" beside the copy,
and the CONTEXT FLOOR lines' "context" for what was "window", since the
Words give "window" to a read's span; for the same reason the readers'
paragraph says a diff the session can read "whole in its context".

Supersedes, in part: the readability row of `docs/agents/process.md`
(page text: "a fresh reader over each changed file"), for changes of
more than ten files, where the review table's sweep column, whose reason
is the entry "Two run tiers, a filing rule for small findings, the
theorem read at milestone closes, and a shipped design section stops
being patched", gave file groups to sweep runs alone; the time table
item of the same page (page text: "the re-pass: the round run again over
the fixes"), set by the entry "A close has a time table, a reader files
its own report, a parse names its library, and a run gets its own
session" as "the re-pass (the second review pass)" and now the rows with
a live trigger over the delta, this entry engaging that entry's reason;
the same entry's rule of a whole report to a file and twenty lines back,
where the harness refuses the write (the inline hand-back above;
elsewhere the rule stands); the handoff line of the entry "A session of
either queue claims an issue the same way, the close checklist reads
without the tracker, and the briefs have a page" (entry text: "it
commits what landed (an empty commit when nothing has)"), now the add of
the files the session created, one commit by pathspec, or the empty
commit that leaves the index alone; and the first entry's Pickup line
(entry text: "A session that stops before Done leaves a handoff
comment"), which stands for a stop under no hold, a stop under an
owner's hold being the hold's stop in the handoff's place.

Refused: a review by a second session before an issue session's merge (a
hierarchy between the queues, against the owner's question whether the
point is to make the two kinds of session equivalent in reasoning, which
the session read as the ruling that they are, the decision text quoting
it; the entry "The push, the pull request and the merge are the
session's on green" stands for both queues, and an owner's kickoff
instruction that holds the push or the merge for one run is the owner's
word for that run, which the session's run notes, its last message, its
last commit's message or the pull request body says); a handoff under an
owner's hold (the
handoff frees the work to a pickup the hold does not name, which would
push or merge what the owner held); the readers' model fixed on a page
(a cost the owner sets; the pull request body names it instead, so an
audit can weigh a round); one readability reader per page in a re-pass,
no auditor (this change's second round: the auditors' 27 stops beside
the first readers' 58); a check that ties a page's quote to the tree (a
test that guards a page's text is code written for a doc; the
doc-with-code rule ties the quote to the declaration it quotes, and
`docs/agents/writing.md` says so under Prose); a pointer in place of the
quotes (a pointer sends every reader to the file for the form the page
teaches, and the rule already binds the quote); the friction file as a
message to another session (it is the close's own list, posted with the
time table, since the session that next changes a page reads every
friction list since the last page change); the session's duties around
a lane on the briefs page (the refusal engaged above); a fresh worktree
for a file found modified at pickup (the stop before the claim keeps the
session off a tree nobody verified, and the owner's kickoff instruction
can say otherwise); a handoff for a file found modified at pickup (its
label would hand the file forward; its commit by pathspec would not, so
the label is the reason); an exemption of a fragment quoted inside a
sentence from the doc-with-code rule (a draft of this change read such a
fragment as the doc's own text; the page's own fragments quote haddocks
of the tree verbatim, and a quote that may drift is no quote); a resumed
lane's commit of its finished work before it goes on, conduct item 10's
form (the Commits line gives a lane one commit, which the session's
record reads as the lane's one diff; the cost is accepted and the page
states it); a fork as a reader (a fork carries the session's context by
construction, so it is never the reader with no context of the change
the law-pass row wants, and it runs on the session's model, which the
readers' entry refused for readers); `^Amended` paragraphs in the
extraction command (every amendment would print, label or not; the Doubt
below names the gap).

Doubts: whether more than ten files is the right grain for a readability
group: the two precedents (pull requests 30 and 35 at 59 and 22 files)
were read as file groups and sit well above it, so the range from eleven
to twenty-one files is untested and the row's ten may be low; where no
remaining-context figure is printed, the handoff at any stop before Done
or the merge (the pickup row's, The two queues') alone holds, and
whether it is enough without a figure is untested; the context floor's
tenth is a figure from one session's runs, never a target; the
extraction command's six label forms (`Refused:`, `Refused again:`,
`Doubt:`, `Doubts:`, `Doubts, corrected:`, `Left out on purpose:`) are
the forms the log holds today, no check ties the command to the log, so
a new form escapes it until a reader counts the labels again, as the
sixth did until the fourth round, and the lines the sixth adds to the
extraction are not re-counted here, and an amendment that corrects a
doubt with no label is never extracted (fifteen `Amended` paragraphs of
the log mention a doubt or a refusal); a ticket run's re-pass derives its
law list by grep as a sweep does, so a law whose words the delta does not
carry goes unread in a re-pass, which the next audit's miss count would
show; the readability pair on a ticket run's re-pass is a cost no run
has measured against one reader's, and the body's readability cell,
which names the readers' count, is where the next audit reads it; the
discard commands were spiked twice in scratch
repositories on git 2.49 and have run in no run yet; the stopped lane's
gate is ended by a wait to its end, since `gate forget` refuses a gate
still running and the tool has no command that stops one, so a discard
waits as long as the gate runs; the poll of a backgrounded wait's output
file sits beside the entry "The waiting rule is settled by a spike",
which refused the monitor tool as a second mechanism for a wait the
foreground call already holds and said a harness that changes the
ceiling changes that entry: a harness that moves a foreground wait to
the background on its own (friction line 8, after 180 s) makes the file
read the one mechanism, the tool's wait still being the mechanism, read
from its file, and `docs/agents/cli.md`'s waiting bullet stands as the
foreground rule; the harness's closing `[exited with code N]` line is
one lane's spike of a command it backgrounded on purpose, not of a wait
the harness moved on its own, which is why a lane reads the first line
alone as the verdict at the bound and stops only with neither line, the
first such wait the receipt; a hold's deadlock is the owner's, and a
held run that the owner forgets stays claimed until the owner reads its
last message or its body; the forms of a change with neither ticket nor
issue (its pickup, its handoff by push alone, its body as the home) are
this change's own run's and no other's; the two git facts live only
here.

## 2026-12-24: With no merge base `scan` says so on its verdict line and names the fetch of a branch base

With no merge base of `HEAD` with the base ref, `scan` keeps reading as
the entry "The merge base is a `Maybe`: with none, every commit is
scanned" has it (every commit `HEAD` reaches in this clone; under scratch
patterns, every file of `HEAD` counted as added) and now says so. The report gains
one field, `mergeBase`, a named sum (`MergeBaseLookup` in
`AgentSessionTools.Scan.Types`): `MergeBaseFound` with the merge base,
or `MergeBaseMissing` with a record holding the ref the merge base was
sought with and, when the base is a branch (the profile's
`default-base`), the fetch next command, none for `origin/HEAD`. The
field is there with scratch patterns or without, since the commits'
fallback is the same fact. The record's fields are `ref`, `scratchCheck`
(a named sum, `ScratchCheckRan` when the profile in use has scratch
patterns, else `NoScratchPattern`) and `fetch`. The text: the verdict
line ends, after its counts, with `; no merge base with <ref> here, so
the commits HEAD reaches in this clone were scanned`, followed by ` and
every file of HEAD counted as added` when the scratch check ran (the
issue's Ask: the verdict says "that every file of `HEAD` was counted",
which holds only when the check counted them), under OK and FAIL alike,
the marker decided by the hits and the scratch files as with a merge
base; with a branch base the report's last line is `next: git -C '<root>'
fetch --deepen=2147483647 origin
'+refs/heads/<base>:refs/remotes/origin/<base>'`, the line `pr open`
prints for its `NoMergeBase` refusal, built once by `fetchBaseNext` in a
new public module, `AgentSessionTools.GitNextCommand`, beside
`gitNextCommand`, the git command run in the root with each value
quoted, which `pr open`'s scratch next line now takes too. With a merge
base the text is unchanged byte for byte.

The README's `scan` section and `docs/agents/cli.md` give the way out in
order. First, run the printed fetch, then `scan` again. Second, when the
fetch fails with git's `couldn't find remote ref` (round one's readers'
spikes over an empty bare origin: exit 128), read `git ls-remote --heads
origin`: when it lists no branch at all, the remote is empty (a
repository's first push) and the lines are the branch's own; when it
lists branches but not the base, the name is wrong, so `default-base` is
fixed and `scan` runs again (`ls-remote` can never list the name the
fetch just failed on, so the rule reads the listing, not the name).
Third, when the fetch runs and the clause remains, read `git rev-parse
--is-shallow-repository`: while it prints `true`, `origin` lacks the
history the clone's boundary needs (a clone of a fork whose `origin`
names the base), so the history is fetched whole from the remote it came
from (`git fetch --unshallow <that remote>`) and never merged; once it
prints `false`, the branch shares no history with its base (an orphan),
and `git merge --allow-unrelated-histories 'origin/<base>'`
(`git-merge(1)`, `--allow-unrelated-histories`) gives it a merge base,
then `scan` again. The merge never comes before the fetch and the
shallow check: in a shallow clone it makes a merge commit over history
the clone does not hold and silences the clause (round one's
adversarial spike in a depth-1 clone; round two's in a fork-shaped
clone, where the printed fetch left the clone shallow; this round's
spike there: `--is-shallow-repository` `true` after the fetch, no merge
base, then `false` and the merge base after `git fetch --unshallow`
from the fork). The act rule: a `scratch`, `commit` or `added` line is
acted on only when the verdict names no missing merge base, or when the
fetch failed and the remote lists no branch at all; a `file` hit reads
the tracked files on disk whatever the merge base, so it is outside the
rule. `pr open` follows the same order: its stop names the causes and
each way out (a failed fetch: `--base` or `default-base` fixed, or the
base pushed first; the shallow check; the merge, then a push and the
open again, the ref quoted as the next lines quote their values); its
help names the fetch, the failed fetch with the name check, and the
orphan's merge, push and second open in one clause, pointing at the
README for the rest. With no `default-base` the ref is `origin/HEAD` and
no next line prints: the help and the README say to set `default-base`;
the cli page adds the second way, the remote's default branch fetched
first, then `git remote set-head origin --auto` (the first fix round's
spike: alone it fails with `Not a valid ref`, after the fetch it creates
`origin/HEAD`).

The helps carry the steps that act: run the printed fetch, then scan or
open again; set `default-base` when no fetch prints; and the act rule,
since a wrong act removes a base's file from the branch, and the help is
read whole on every call, so a session meets the rule at the moment it
acts. The cases and their order (a failed fetch, a shallow clone,
unrelated histories, the `origin/HEAD` arm's second way) are in the
README's `scan` section and on the cli page, and each help names the
README's section. This engages the entry "A usage page for gate and ps
shows one real session beside the help", which refused more help text
because the help is the contract, read whole on every call, and a run
belongs beside it: the procedure goes beside the help, and the contract
keeps the one rule that guards a write; the usage page an open issue
asks for will hold the cases when it lands, and the helps' pointer moves
there.

Three shapes came with it. `ScanInput`'s `base` is the base branch
(`Maybe Branch`, the profile's `default-base`), no longer the ref: the
scan builds the ref with `defaultBaseRef` and the fetch from the branch,
so the ref and the fetch come from one value (the Types law: nothing is
stored that another value already determines), and the wiring hands the
profile's value as it is. The report carries the built `NextCommand`,
not its parts: the `--json` form then holds the command a session runs,
and the report holds no checkout root of its own. `BaseRef` gains a JSON
form (its text). The builder's home: `Render/Stop.hs` and
`GitHub/Types.hs`, beside `NextCommand`, both stand at 498 of the size
limit of 500 (`wc -l` at this change's base), and `Git` is the effect
that asks git, every read local, so the builder is its own module, which
`Render.Stop.Pull` (the stop builders) and `Scan` (a command over
effects) both import; it is pure, and no fence names it, since no
`Internal` tree holds it.

Supersedes, in part: "A branch that adds a file whose name matches the
profile's scratch patterns fails `scan` and is refused by `pr open`", its
Doubts sentence "`scan` with no merge base counts every file of `HEAD`,
so a repository that tracks a file the patterns name, with its base
never fetched, fails the scan on it, while `pr open` refuses on the
missing base instead, since `scan`'s report names no command and `pr
open`'s next line would act on the files": the scan still fails there,
and its report now names the missing base and, for a branch base, the
fetch that mends a base never fetched or a shallow clone; its
"the no-merge-base next line mends a base not fetched here and a shallow
clone, not a mistyped base or unrelated histories, which no fetch gives
a merge base, so for those the refusal repeats until the base is right":
unrelated histories now have their way out (the merge above); and its
description of `scan` ("with no merge base every path of `HEAD`
counts"), which now carries the clause and the line. Answers the Doubts
of "The merge base is a `Maybe`: with none, every commit is scanned"
("nothing yet suggests a fetch"): with a branch base, the report's last
line is that fetch.

Reason: in a clone with no merge base with the base (a `--depth 1` or
single-branch clone, as a hosted runner's default checkout is:
actions/checkout fetches one commit by default, its README's "Default:
1", which the entry "CI fetches the whole history and sets
`origin/HEAD`" cites; a base never fetched; an orphan branch) `scan`
under scratch patterns listed every
file of `HEAD` as the branch's, a base's own file among them, and its
verdict and `--json` report said nowhere that the fallback ran, while its
help said to take such a file out of the index, which on a base's own
file would take it out of the branch (the issue the change closes, found
by the review of the scratch change after its merge: a single-branch
clone and a depth-1 clone each printed `scratch keep.patch *.patch` for
a file of the base commit). The null, nothing but the help's words: a
session reads the verdict and the lines, not the help, at the moment it
acts, so the fact belongs on the line it reads. The other option the
issue offered, a refusal as `pr open` refuses, is refused for the reasons the
merge-base entry gave: on a repository's first push, or on a branch with
no history shared with its base, every file of `HEAD` is the branch's,
so its scratch hits are true, and a refusal would make the pre-push hook
refuse the first push of every repository whose profile has patterns;
the two commands keep two behaviours on one fact for the reason the
scratch entry gave (`scan`'s report names no command that acts on the
files, `pr open`'s next line would), and `scan`'s now names the fetch. A
`--depth 1` clone of one branch (`git clone --depth 1 --branch feature
file://...`, which fetches that branch alone) has no `origin/main`, and
the printed fetch made `origin/main` and gave the clone its merge base,
so the base's own file left the list (the build's spike on git 2.56.1
with the suite's isolation settings, and `ScanTest`'s case on a scratch
repository, seen red first without the clause). That case now runs the
printed line through `sh -c`, from a clone whose directory holds a space
and a single quote. The miss's class: a report that reads under a
fallback and says nothing of it, which the review of the scratch change
found only after its merge. Its loop: the review table's adversarial row
in `docs/agents/process.md` now runs each fallback a read can take once
(no merge base, a shallow clone, no profile in use, no table), in this
pull request, since the shallow-clone probes that found this change's
own overclaims (a private term in an older commit of a depth-1 clone's
source printed `OK`, exit 0, under "every commit"; the fork-shaped
clone's false merge) were each one reader's own choice and no row asked
for them; the verdict's clause and its tests pin this report's case.

Refused: a refusal on no merge base (above); the clause's first words,
"so every commit and every file of HEAD were read" (a shallow clone
holds no commit past its depth, and the tracked files are read on disk,
binaries skipped, whatever the merge base); a flag that turns the
scratch check off for a run (the Output law allows one new flag, but the
check would then be off for the case it exists for, a branch whose every
file is its own, and the merge above is the way out the orphan needs); a
next line with `origin/HEAD` (it names no branch to fetch; the help and
the README say to set `default-base`, and the cli page adds the fetch
then `git remote set-head origin --auto`); "fetch the base" alone as
the `origin/HEAD` way out (fetching a branch creates no `origin/HEAD`
in a single-branch clone, round one's readers' spikes); the clause
without its file count (the first fix round's wording, which dropped
the half of the Ask the verdict owes when the scratch check ran); the
merge as the step after any fetch that leaves the clause (false in a
clone whose boundary `origin` does not hold); `GitNextCommand`'s header
naming its two users (the entry "A header says what its module holds,
not who uses it"; the header now says what it holds); the report
carrying the root and the branch for the renderer to build the line (the
`--json` form would hold a root and no command); a second spelling of
the fetch in `Scan.Render` (the two lines would drift, as two hand-kept
copies do); the builder beside `NextCommand` in `GitHub/Types.hs` or in
`Render/Stop.hs` (the size limit, above); a sum constructor named
`NoMergeBase` (`OpenRefusal` in `Pull.Types` holds that name).

Doubts: that GitHub opens no pull request between branches with
unrelated histories rests on a community capture alone (a GitHub
discussion showing its "entirely different commit histories" message;
no documentation page found), UNCERTAIN, so no page states it as fact,
and the merge's way out is named for the scratch check, not for the pull
request; in a shallow clone the commits past its depth stay unread until
the fetch runs, so an `OK` under the clause there covers the clone's
commits alone; on a repository's first push the printed fetch fails
with `couldn't find remote ref`, as it does for a mistyped
`default-base`, and the session tells the two apart by the listing
(an empty `git ls-remote --heads origin`), so a remote that holds other
branches but not yet the base reads as a wrong name; the `set-head` way out
was spiked once, in a depth-1 and a single-branch clone of a bare
origin; the shallow check and `--unshallow` were spiked once, in one
fork-shaped probe over `file://`; after the fetch in a
single-branch clone, a later plain `git fetch` does not update the
`origin/<base>` it made (the scratch entry's Doubts), which this change
leaves as it was; the clause's ref comes from the profile and passes
through the same fold as a term, while the next line keeps every
character, as every next command does; `checks`'s `git merge` line for
a conflicting base (`src/AgentSessionTools/Checks/Render.hs:118`) is
another git next command that carries a value and does not go through
`gitNextCommand`, and `doctor`'s `git rev-parse --show-toplevel` and
`git remote get-url origin` lines carry none; both are outside this
change. After a failed fetch, a remote that lists branches but not the
base is read as a wrong `default-base`, though a base never pushed to a
remote that holds other branches reads the same way; the session tells
the two apart by the name it meant, since no read of the remote can. The
shallow clone's way out fetches the history whole from the remote the
clone's history came from (`git fetch --unshallow <remote>`), which the
session names from `git remote -v`; the tool names no remote there,
since in a clone of a fork the remote that holds the shallow boundary is
not `origin` (the last pass's spike).

## 2026-12-24: A second run on the owner's word, a hold on the owner's word, a session with no context figure, a lane's red on its own line, a row per disposition, generated briefs, the edit rule bound to the tree, the adversarial fallbacks in the template, the body's coherence read, the sweep line's number, a census verdict kept and the decisions reader's bound land on the pages, from the second issue run

`AGENTS.md`: the Words' run bullet gives a change with neither ticket nor
issue the owner's word as its pickup rule, a kickoff instruction or a
later turn of the owner's, and the two lines that gave that rule as the
kickoff instruction alone (the opening's pickup sentence, the two
queues' bullet) say the owner's word with it, the two queues' bullet
adding that the owner's word may give any session a second run, which
takes the work it names, else the next work of its own queue; the
Words' run bullet ends a run at a hold's stop unless the owner's later
turn to that session lifts the hold, when the same run goes on; the
run notes and durable homes bullets name the last commit message of a
handoff or of a hold's stop; the Git and gates law's edit rule says it
binds the files of the tree.
`docs/agents/process.md`: the one-run-per-session row gains the owner's
exception (the owner's word, never the session's own choice, may give
the session a second run, which starts once the first run has ended, at
Done or the merge, a handoff or a hold's stop; the second run reads the
remaining-context figure, where one prints, first, before the pickup's
status read, starts no run at the floor, its last message saying so,
and starts with no figure; it starts as a pickup, its branch as the
pickup row and the claim rule give it, its run notes its own, or the
first run's where it takes the first run's handoff, its rounds then
continuing the first run's count and its build lane `build-2`, named in
its first comment for a ticket or its body for an issue or a change
with neither, takes the work the owner names, its own first run's
handoff among it (its held work is no second run's: the lift continues
the first run), else the next work of its own queue, and, for a project
session,
counts as the next run of the Debt cadence; a hold given at kickoff or
in a later turn before it holds it; its lanes are fresh agents, never
forks; its first comment, or its pull request body, and at a handoff or
a hold's stop its last commit's message, say the run is the session's
second); the owner's line takes a hold from the owner's word, a kickoff
instruction or a later turn, a hold at kickoff holding every run of the
session and a hold in a later turn holding from that turn, each until a
later turn lifts it, gives held work two successors (the holding
session, whose paused run goes on to its close when the later turn
lifts the hold; a new session the owner's word points at the held work,
which takes it as its own run, reading the stopped session's notes on
their machine and the branch with the last commit's message on
another) and no pickup, and makes the owner's own push, open or merge
the owner's close, after which the owner's word says what remains, runs
under a hold on the push the close's items that need no pull request
before the stop, the time table without its check-to-green row, the
body and, for a ticket, the close comment kept under the run notes,
read against the pages there and named in the last commit's message and
in the last message to the owner, and numbers the sweep lines after the
open under a hold on the merge, for an issue or a change with neither,
a ticket's lines taking no number; the pickup row's dirty-tree escape
and the two queues' paragraph on a change with neither read the owner's
word where they read the kickoff instruction; the context floor row
says what a session with no remaining-context figure, or none yet, does
(it commits what landed after each builder lane and each text pass, the
message carrying what a stop's last commit carries, what is next, the
run notes, the hold and the second-run note, the handoff's empty commit
after a lane that committed its own work, and pushes once no lane is
running, unless a hold on the push or on the merge is in force; a
compaction nobody announced may then lose the lane under way, which the
session after the compaction, its transcript read first, reads from the
harness's list of agents and the lane's report path: finished and read,
waited out where live, or, for a builder lane gone, restarted after the
restart subsection's gate, discard and orphan steps from its brief
copied to the `-2` name, a consolidated brief only where its decision
text changed, a fix lane gone with its list and no final report going
straight into its second phase, a reader gone started again alone the
same way; a close under way at the floor under a hold on the push keeps
its body and, for a ticket, its close comment under the run notes and
makes the hold's stop); the restart subsection's second step starts the
restarted lane after those steps; the readers paragraph and the
coherence row give the fresh reader the pages and the session the
body's read, and a ticket's close comment's, after the close
checklist's items they carry before the open are filled and before
`pr open`, the check-to-green row read after green and, under a hold on
the push, before the hold's stop, the cell recording it; the sweep
column's coherence cell names the row's two halves, and the re-pass
paragraph's "coherence, always" names the reader's half; the law-pass
row bounds the decisions reader's read of the extract at about a
thousand lines, by the places the change touches past it, the report
saying which lines it read; the re-pass paragraph's "one row per
finding" takes a row per disposition naming its findings, or one rule
for the rest of a round's LOWs where no row or other Fix line
contradicts them, the file saying which, and teaches "disposition"; the
adversarial row teaches "a read", names the four fallbacks and, for a
GitHub read, the forge's two, read in the suite's fakes and never run,
the table the profile's `[scratch]` table, says "a read the diff
touches" and "run once per read the diff touches by each adversarial
reader", the reads named in the brief by the session from the diff's
paths under the command modules and the helpers they call, gives a diff
that touches no read none, and names the reader template's Scope arm as
the path of its fallback duty and the entry that added the duty; the `a
lane` row has the session read a generated brief before the dispatch,
for an unfilled slot, for a misfilled one and, by a grep kept beside
the script, for a value the earlier rounds' brief files hold, a number,
a count, a hash, a path or a time, over every slot but the agent's own,
a hit on the BASE hash or on the previous round's hash and the earlier
rounds' paths in the Re-pass slot expected, any other fixed and the
file read again, its why cell naming the line count one round's briefs
carried; the
sweep issue's row says a line filed before its pull request exists
names the issue, or the branch for a change with neither, the close
putting the pull request's number in its place right after the open, a
post a close at the floor finishes and an edit no sweep issue's state
refuses, and a handoff or any hold's stop before the open leaving the
number or the branch's name to the close of the session that opens the
pull request, or to the owner's; the Census item keeps an earlier
close's verdict for a candidate while its covering ticket or issue is
open or, for one named as failing a theorem test, while no new fact
bears on that test, the line restating the verdict with the counts, and
keeps a closure the owner made with its command unshipped as the
verdict, its line saying so with the closure's reason, filed again on
the owner's word alone, where a closure a session made is judged
afresh, the two told apart by the closing comment's words, a cancel at
the theorem read or a duplicate mark being a session's.
`docs/agents/briefs.md`: the opening says a round's brief files may be
generated from one filled template per review row, the pair's second
reader its own, a builder's too, the second reader's after the first's
report exists, names the slots the script writes, each file still
holding every slot and read before the dispatch for an unfilled or
misfilled slot and, by a grep kept beside the script, for a value the
earlier rounds' brief files hold, over every slot but the agent's own,
the md5 list read, a hit on the BASE hash, which changes only when the
base is merged in, or on the previous round's hash and the earlier
rounds' paths the Re-pass slot names by design expected and said so,
any other fixed with the edit tools, that the Git and
gates law's edit rule is the tree's, and that a fix lane's brief is its
own file; the fork sentence, the builder template's fork arm and the
fork's reason bullet bar a fork from a session's second run; the report
core's step names take `-mend` for a mend's run and `-resumed` for the
run of a lane the session resumes after a stop, `-resumed-2` on a
second resume, a fix lane's second phase being no such lane; the
builder template's Gate line lets a lane mend, once per lane dispatch,
a red whose failing checks name nothing but lines, tests and files the
lane wrote or changed since its dispatch, the first log copied to
`receipts/<gate>-red.log`, the gate forgotten, the whole loop run again
to `-mend` logs, the gate launched again under its name, the mend in
the ledger, a red of any step of the mend's loop or on its gate, a red
elsewhere or one that names a line of the lane's beside one not the
lane's staying a stop, the gate's log copied where a
gate ran, and the resumed-lane clause reads the same, a resumed lane a
new dispatch with a mend of its own and every log of its own carrying
`-resumed`; the reader template's Law line bounds the decisions extract
to the places the change touches when it passes about a thousand lines,
the report saying which lines it read and the words it picked, the
extraction text the template's own outside the slot; its Scope arm for
adversarial carries the reads the diff touches, named by the session
from the diff's paths under the command modules and the helpers they
call, each with the fallback kinds the review table's row names, the
slot holding them or `no trigger: no read in the diff` and nothing
else, and the template's own text after it has each kind run once per
read, in a probe repository of its own for the kinds that need one,
each by its recipe (no merge base: a bare origin holding two unrelated
branches, the probe cloned with `--branch` naming the other, checked by
`git rev-parse --verify` exiting 0 and `git merge-base` exiting 1; a
shallow clone over `file://` with `--depth 1`; no profile: a clone of
the copy, whose origin no profile names, `doctor`'s profile line FAIL
its check), the check quoted, a failed shape remade once, the
`[scratch]` table taken out of the reader's profile copy and put back,
the no-profile kind one run of the diff's read with no `--profile`,
before any placeholder login is written, after a `doctor` whose profile
line FAIL and dir lines SKIP are its expected reading, a read that
requires a profile refusing with 2 and `scan` running on with
`origin/HEAD` as its base, the forge's kinds read in the suite's fakes
and never run, the no-token kind once per diff and the not-found kind
once per read, a read with no such case a written coverage gap, and
each kind's expected reading, what the diff's text, or the reviewed
tree's help or page where the diff is silent, or the code's branch
where neither describes it, says the read prints in that state, in the
report's methods line beside the reading got, a reading that
contradicts it the finding; the sandbox paragraph makes a fallback
probe repository by its kind's recipe; the preface says the empty file
is a file, not a slot; its coherence arm gives the reader the pages;
its stop line and its findings form allow the fallback probes beside
the one spike per finding and read a fallback run's expected exit, of
every kind, the shape check's `merge-base` exit of 1 among them, as a
reading, not a tool failure; each line's reason under its template says
why, and the two process rows' why cells say theirs.

Reason: the second run of a session from the pages alone (the owner's
own session, issue #42, pull request 57) kept a friction file of eight
lines; its review after the merge (seven readers and an audit of its
close against the pages; the first run's audit beside it) bore all eight
out and found twelve improvisations the file did not list. Six of the
eight were page gaps: one the run closed itself (the adversarial row's
fallback duty, added in its own pull request), and five are one clause
each here: the owner told the session, in a later turn, to take a second
run in the session that closed its first, and the one-run row had no
word for it (the reviewing session did the same on the same word; a
kickoff instruction is the text that starts the session, so the row's
word is the owner's word, a kickoff instruction or a later turn of the
owner's: both observed second runs, the owner's own session's and the
reviewing project session's, were given in a later turn of the
owner's); the remaining-context figure printed only
late in the run, and
the floor row named no fallback; the build lane's first gate went red on
a warning in a line the lane had just written, which the Gate line's
words made a stop and its reason did not; the run ruled its findings by
disposition over several findings and by one rule for the rest, where
the re-pass paragraph said one row each; it generated fifteen brief
files from one filled template, which the opening neither asked for nor
forbade. The third round of this change's review set the mend's count
per lane dispatch, a resumed lane a new dispatch, since the stopped
self's mend gate was never read as a verdict on the finished work, and
gave a resumed lane's logs `-resumed`, since a copy under the stopped
self's path would write over it; it took the forge's two fallback kinds
out of the live probes, since a read of the forge sends a request,
which a read-only reader may not, and the detached-HEAD receipt is
`pr open`'s alone; had the no-profile kind run the diff's own read,
since `scan` runs on with no profile where a command that picks its
profile through the located read refuses with 2, so a run of `scan`
fires nothing of that read's path; made the shape check part of the
kind's probe, remade once, since the first shapes tried kept their
merge base and a reader with no second try either stops or improvises;
and had the session name the reads in the brief, since a reader given
the kinds alone cannot tell which commands read through a changed
helper. One more came from the readers of the pages: the run had added
the fallback duty to the adversarial row with no path from the row to a
reader's brief (a brief is filled from the template, which gave
adversarial "the whole diff"). Three came from the audit: the run's
sweep lines named the issue because the pull request did not exist when
they were filed (a branch's name on a sweep line engages the refusal of
the entry "A session of either queue claims an issue the same way, the
close checklist reads without the tracker, and the briefs have a page"
of a free branch name in the handoff comment: that comment's form is
fixed because the recheck matches its text and nothing checks a comment
posted through `gh`, where a sweep line is matched by nothing and is the
session's own text, bound by the Output law's list, which the session
reads against before it posts, as that entry's Doubts say of every text
posted to an issue, and the line holds the name only until the close
puts the pull request's number in its place); its census inherited the
previous close's verdicts, which the Census item neither allowed nor
forbade; and no reader could
read a body written at the close, after the last round (both of the
run's coherence briefs said no pull request body existed yet), so the
coherence row gives the body's read to the session. One more of the
audit's came through this change's own review: the decisions readers
of both review rounds of the second issue run filtered an extract of
about eighteen hundred lines as too large to read whole and said so in
their reports alone (the first run's reader made its own awk extract
of about 127 KB), so the reader
template's Law line bounds that read (the audit's finding 13, the
pages' call, taken here). That bound engages the Doubts of the entry
"The pickup reads the decisions log by heading for the ticket's command
before the first build", which made the law pass's decisions reader the
loop for the title grep's two misses (an entry deciding a command under
a title with none of its words; a renamed command's older entries under
the old name): under about a thousand extracted lines the reader reads
whole and is that loop; past the bound it reads by the places the
change touches and says in its report which lines it read, so a miss
the bound lets through is one the audit can see, where an extract
filtered in silence showed nothing. The rest of the review's findings
are the
repository's (two issues: the way out of a missing merge base, written
in the README for people where a usage page is the place; the suite's
scratch helpers letting the machine's git config reach a clone; and
sweep lines on the two sweep issues), but for three more of the audit's
that are the pages' call and are left for a later pass, named in the
Doubts. The second run's exception engages the entry "A close has a
time table, a reader files its own report, a parse names its library,
and a run gets its own session", which refused a session that carries
several tickets while its context holds, for the proof that the durable
homes suffice: the owner's word waives that proof for the one run it
names, the session's own steps of the second run (its pickup, its
rulings, its close) carrying the first run's context as the cost that
word accepts, while its lanes, fresh agents, carry none of it; so the
row's reason stands for a second run on the session's own choice, which
stays refused. A hold rides the same word: the owner's line took a hold
from a kickoff instruction alone, so a hold given in the later turn that
gives a second run, or given mid-run, had no words on the page, and a
hold given at kickoff read as ended with the first run; now a hold is
given by the owner's word in either form, a hold at kickoff holds every
run of the session until a later turn lifts it, and a hold in a later
turn holds from that turn, the pushes already made standing, since
pushed history is never rewritten; a hold is lifted by a later turn of
the owner's alone, after which the session that holds the work finishes
the close in the same run (the push, the pull request, the check to
green and its row, the sweep lines' number, the close comment and the
merge), the hold's stop having paused the run, which the Words' run
definition now says; a new session takes held work only on the owner's
word that points at it, as its own run, since no pickup reaches it (a
held ticket has no `Handed off` label and a held issue stays assigned,
so the pickup's lists pass over both, and the claim stays the
account's); and the owner's own push, open or merge of the held branch
is the owner's close, not a lift, since a push the owner made is a
close the owner took in the session's place, after which the owner's
word to a session says what remains (a push from the owner's account
cannot be told from the session's own, every session running as that
account, so no session reads a push as a signal); the hold's
stop stands for a second run as for a first, which engages the refusal
of the entry "The re-pass's rows and cap, the readability grain, one
brief file per lane, the session's lane duties and the context floor
land on the pages, from the first issue run" of a handoff under an
owner's hold: a second run under a hold stops as the first does, with
no handoff, since the hold's reason, a pickup the hold does not name,
is the same for either run, and a kickoff hold over every run of the
session engages that entry's Doubt of a held run the owner forgets: a
forgotten session now leaves every held work claimed, with no handoff
for any of them, which the owner's hold accepted; and under a hold on
the push the close's items that need no pull request run before the
stop, the body and, for a ticket, the close comment kept under the run
notes and named in the last commit's message and in the last message,
the time table written without its check-to-green row, which the lift
adds, since a close is built from the session's own transcript, which
nothing rebuilds later, as that entry said of the close under a hold on
the merge. The body's read by the
session engages the entry "A
review's readers run on a model other than the builder's" and the fork
refusal of the entry "The re-pass's rows and cap, the readability grain,
one brief file per lane, the session's lane duties and the context floor
land on the pages, from the first issue run" (a fork is never the reader
with no context of the change): the session's read of its own body
against the pages is a decided-scope-shaped read, the session's own as
that row's is, not a review row's reader: the body lands after the
stopping round, so a fresh reader over the posted body would be a round
the cap does not give (a reader can read a body once it exists, as the
audit of pull request 57's posted body did), and the session's own read
is accepted at that cost; the read comes after the close's items the
body carries before the open are filled and before `pr open`, the
body's first post, since under no figure every push is a per-lane push
and no one push is the close's, and the time table's check-to-green
row, written after green, is read by the session itself then, since
the push before `pr open` moves the body's last row past the read, as
does every step after it (a red check's mend pushed, a merge from the
base pushed); a ticket's close comment is read the same way, since it
carries the time table and the census lines the body carries for an
issue. The
per-lane push under no figure is the handoff's push made early, outside
the owner's line's gate for the ready pull request (the entry "The
push, the pull request and the merge are the session's on green" holds
that gate at the close), and under a hold on the push or on the merge
the commit alone is made, so the hold the owner's line names is never
pushed against, a merge hold's branch reaching the remote at the close
alone, as the owner's line has it; after a lane that committed its own
work the session's commit is the handoff's empty one, so the branch tip
says what is next, which the row's own reason needs; the per-lane
message carries what a stop's last commit carries (what is next, the
run notes, the hold, the second-run note), since without a figure no
commit is known to be the last; and the push waits for a running lane,
since the pre-push scan reads every tracked file as it is on disk, a
running lane's edits among them, and a hit there refuses the push of
what landed. The census's kept
verdict rests on the facts a verdict rests on, not on counts: a census
over every session the harness recorded moves every count at nearly
every close (the second run's close read forty-nine sessions where the
first run's had read thirty-eight, and kept the first run's verdicts
with the session total moved, which a rule on counts would have
re-opened;
this change's own census judged every candidate afresh, every count
having moved and no rule yet keeping a verdict), so a rule on counts
would keep no verdict, and a verdict on the law's or the generic test
rests on no count at all; the facts a verdict rests on are its covering
ticket or issue, while open, and, for a candidate named as failing a
theorem test, the absence of a new fact on that test (a command now
covering it; a rule it now breaks), so the counts are reported beside
the kept verdict and never re-judged alone, and a covering ticket or
issue the owner closed with its command unshipped keeps that closure as
the verdict, since a close that filed it again would file what the
owner closed, where one a session closed (a cancel at the theorem read,
a duplicate mark) is a session's reading, which the next close judges
afresh, the two told apart by the closing comment's words, since every
session closes as the owner's account and gh's issue fields name no
closer (one reader's spike: `gh issue view --json` with no field list
printed the field list, no closer among them); the kept line restates
the verdict, since the body that first
judged it falls out of the fifty merged pull requests the readings
table's read covers. The Git and gates law's edit rule (the edit tools,
never sed or
a script) is the tree's: a brief under the run notes is no tracked
file, and the session's read of every generated file before the
dispatch is the check the edit tools would have been, said on the
briefs page, where the sentence states the session's duty by the
brief's nature (a generated file is checked where its generation is
taught, beside the template it is checked against), and in the process
page's `a lane` row as the session's duty, since the session's duties
around a lane live on the process page; the first-issue-run entry's
refusal of those duties on the briefs page yields for this one sentence
for that reason. The two friction lists side by side (sixteen lines
from the first run, eight from the second: fifteen of the first closed
by the previous process change and the one left the kickoff prompt's;
of the second, six page gaps, five closed here and one by the run
itself, and two the session's own; no friction line from the owner's
own rule store, which steered one act of the second run the file did
not list, a checkpoint file written at the context floor under a folder
of the owner's, personal-side and no page's, as the audit's
improvisation list has it and this change dispositions it) ground the
session's recommendation on this change's ticket's last question, which
is the owner's call (the owner's line of `docs/agents/process.md` keeps
the owner's own rule store and skills): no thin skill for the owner's
own sessions, since nothing in twenty-four friction lines needed one,
the one act the store steered is the owner's own outside the pages'
reach, and a skill would hold what the pages hold, in a second place
that lags the first; what the owner adds at a run's start is a kickoff
instruction, which the Words list defines.

Supersedes, in part: the entry "A close has a time table, a reader
files its own report, a parse names its library, and a run gets its own
session" (its refusal of a session that carries several tickets while
its context holds: the exception is the owner's word, with fresh lanes);
the entry "The re-pass's rows and cap, the readability grain, one brief
file per lane, the session's lane duties and the context floor land on
the pages, from the first issue run" (the page line its pull request set
for the re-pass's findings file, one row per finding, and its
one-file-per-lane line, both widened here; and its Refused line's "an
owner's kickoff instruction that holds the push or the merge for one run
is the owner's word for that run", now the owner's word in either form,
a kickoff hold holding every run of the session, and its page line for
the lift, by the owner's push, merge or handoff in the session's place,
now a later turn of the owner's alone, the owner's push, open or merge
being the owner's close, and its Refused line's
"the owner's kickoff instruction can say otherwise" of a file found
modified at pickup, now the owner's word in either form); the entry "A
session of
either queue claims an issue the same way, the close checklist reads
without the tracker, and the briefs have a page" (the page line its pull
request set for a sweep line, which names the pull request whose close
found it: now the issue, or the branch, until the pull request exists);
the entry "The close checklist's census item runs over every session
and the whole notes root, and a ticket carries a row's name and counts,
never a sample" (its "then judges each candidate": now each candidate
not kept). Narrows the Doubts of "The re-pass's rows and cap, the
readability grain, one brief file per lane, the session's lane duties
and the context floor land on the pages, from the first issue run"
("whether it is enough without a figure is untested": a rule no run has
used yet, the per-lane commit and push, the handoff standing at any
stop, and the Doubts below keep it untested) and of "A session of
either queue claims an issue the same way, the close checklist reads
without the tracker, and the briefs have a page" ("whether the pages
alone carry a session with no skill of its own is unproven until the
first issue is built from them and reviewed": two runs were built from
the pages, their friction lists read above, the owner's own rule store
steering one act of the second that no page names, so the question
stays open for the acts a store covers).

Refused: a second run in one session with no owner's word (the row's
reason stands: a run inside the previous run's context skips the proof
that the durable homes suffice, and the owner's word alone accepts that
cost); forked lanes for a second run (they would carry the first run's
context, the thing the row guards against); one fresh reader over the
body at the close (a reader can read a posted body, as this change's
audit did; a round after the stopping round is what the cap refuses, so
the session's own read stands at that cost); a lane mending any red
within one dispatch (a red elsewhere is a defect the lane was not
briefed for; a second red on its own line, or a red its mend causes, is
a lane that cannot see its own defect; a resumed lane is a new
dispatch, whose one mend is its own); a second copy of a red gate's log
under `receipts/<gate>.log`
(two `>` writes to one path keep the second, the briefs page's spike); a
per-lane push under a hold on the push (the hold is the owner's word for
the run); a fallback probe counted as a finding's spike (a probe runs
before any finding and most find none); a live probe of the forge's
fallback kinds (a read of the forge sends a request, which a read-only
reader may not; the suite's fakes hold the two kinds); `scan` standing
for every read's no-profile path (it runs on where a command with state
refuses); a script as the record of a
round's briefs (the files are what each reader was told; the script is
how they were made); a census that keeps a verdict whose covering ticket
or issue closed with its command shipped or on whose failed test a new
fact bears, one that files again a candidate whose covering ticket or
issue the owner closed unshipped (the closure is the owner's verdict),
one that keeps a closure a session made (a cancel or a duplicate mark
is a session's reading, judged afresh), and one that re-judges a
verdict on counts alone (every count moves, and a candidate under two
sessions is no candidate).

Doubts: whether "once the first run has ended" is the right bound for a
second run (a run given while the first is open would share its branch
and its notes, so the second waits for that end); the per-lane commit
cadence under no floor figure pushes unreviewed work to the branch
between lanes, which the pull request's review reads later anyway, and
a session with no figure has no floor to stop at, so its stops are the
handoff's and the hold's alone; a lane's one mend may hide a red that
needed two, and a resumed lane's mend after its stopped self's is a
second mend on one name, accepted since the stopped self's gate was
never read; the reviewing session's own briefs carried two stale labels
(a hash and a time from an earlier round's template) in one round of
this pass and the previous round's diff line count in the next, which
its readers worked past and reported, so the read of every generated
file before the dispatch looks for any figure of an earlier round, and
it has run in no run yet; the fallback kinds' probe shapes are each
reader's own, checked before the run (the template's first shapes, a
`--single-branch` clone of the one-branch copy and its `--depth 1`
twin, kept their merge base in three readers' checks) and remade once,
and no reader has run the kinds yet; the forge's two kinds are read in
the suite's fakes, so a defect of a live read under no token or against
a missing repository that the fakes do not model reaches no reader; the
kept verdict's facts are the two named (the covering
ticket's or issue's state; a new fact on the failed theorem test), and
a verdict resting on a fact not named is kept or re-judged by the
session's read; the per-lane commit and push under no figure, and the
empty commit after a lane's own, have run in no run yet; a lane lost to
a compaction is told from one that finished by its report file alone,
which a lane that crashed after its write would mimic; the close's
items run under a hold on the push leave a body and, for a ticket, a
close comment under the run notes that the lift carries forward (the
session's own close after the later turn that lifts the hold; a new
session's that the owner's word points at the held work, which on
another machine has the branch and the last commit's message alone and
writes the body again from them; the owner's own close by a push, an
open or a merge), and no run has stopped so; a kickoff
hold over two runs leaves two works claimed for the owner to free, with
no handoff for either, where the first-issue-run entry weighed one;
the one act the owner's own rules steered in the second run, a
checkpoint file at the floor, is personal-side and no page's, and
whether other such acts went unlisted is unknown, since a gap the store
covered leaves no friction line; the decisions reader's bound of about
a thousand lines is one figure from two rounds' reports, never a target,
and a refusal whose words the change's places do not carry goes unread
past it; five of the audit's twelve improvisations are named here and
left for a later pass, not engaged: the merge's method and the head
branch's deletion, repeated from the first run; the re-pass law-reader
list derived with no receipt; the law-process Law slot's extra inputs;
a disposition over a report not yet in the run notes; and the probe
directories named in reports; three of the audit's findings are the
pages' call and are left for a later pass, not taken here: whether a
fix lane may be the build
lane carried on, its context holding its own build, and what its brief
then holds (the audit's 14, its first half; the briefs page's Law slot
has no arm for it); the pull request body's "landed" column, which the
page does not name (its 15); and a decision text rewritten in place
after a brief pinned it, the lane ended (its 16; the restart
subsection's `decision-text-2.md` is written for a live lane).

## 2026-12-24: A git read whose command takes paths after its revisions ends its arguments with `--`

The rule, for every read of `AgentSessionTools.Git` and every read added
there: a read whose git command takes paths after its revisions
(`git-log(1)`: `[<revision-range>] [[--] <path>...]`; `git-diff(1)`:
`<commit> <commit> [--] [<path>...]`) ends its arguments with `--`; a
read of any other command, or one that takes its tree-ish first, is
spiked beside a file named like its revision, and needs none when the
spike passes. Without the `--`, a file in the work tree, tracked or not,
named like a revision the read names makes git exit 128 with `fatal:
ambiguous argument 'HEAD': both revision and filename`; gitcli(7) gives
the fix: "When an argument can be misunderstood as either a revision or
a path, they can be disambiguated by placing -- between them", its
example a file called HEAD in the work tree.

Three reads broke on a file named `HEAD` at the root, so `scan` and `pr
open` exited 6: the added files' diff (`git diff -z --name-only
--no-renames --diff-filter=A --ignore-submodules=none <base> HEAD`),
which an adversarial reader's probe found after the scratch check
merged, and the two `log` reads with no base (the commits' `git log -z
--format=%H%n%B HEAD` and the added lines' `git log -p ... HEAD`). The
issue named the diff alone and said the `log` reads pass. That holds
only with a base: there they name the range `<base>..HEAD`, which git
never reads as a path (a spike, git 2.56.1: `log <base>..HEAD` exits 0
beside a file of that name, with `--` or without). With no base, a spike
showed both `log` reads exit 128 and exit 0 with `--` (the commits' read
the same with the file untracked), so the change mends the three reads one cause breaks, not
only the one the issue named. The diff breaks on a second name too: a
file named like the base's sha (a spike: exit 128, and 0 with `--`).

One `GitTest` case holds the three reads beside a file named `HEAD`,
each by its own assertion: red on the code before the fix (the diff's
exit 128), then each `--` taken out alone, the case failing on that
read's assertion. The check for the class, since the miss reached
master, is a second `GitTest` case: every read, by enumeration of
`GitRead` through a match that `-Wall` keeps total, runs with a base and
with none where it takes one, in a checkout that tracks files named
`HEAD`, `origin/main` (the base ref, which the case asserts is there)
and the base's sha, and must answer without a failure. A read added
with a `GitRead` constructor of its own joins the match and meets those
three files. With the three `--` taken out together it failed on
`ReadCommits`, the first in the enumeration's order; with the diff's
`--` alone taken out it failed on `ReadAddedFiles`; it passes with them.

Kept as they were, each spiked passing beside a file named `HEAD` or
`origin/main`: `rev-parse HEAD`, `symbolic-ref --short --quiet HEAD`,
`merge-base HEAD <ref>`, `rev-parse --verify --quiet <ref>`, and the
added files' `ls-tree -r -z --name-only --full-tree HEAD` with no base,
which takes its tree-ish first and paths after it (`git-ls-tree(1)`).

Refused: a `--` on every git call of the module (the five reads above
pass without one, and no spike has run any of them with a `--`, so one
there is unproven, not known to be safe); a fix of the diff alone, with
the `log` reads filed as a new issue (one cause in one file under one
test, and `scan` with no merge base, the `log` reads' case, is a path
the tool supports, which the review table's adversarial row runs).

Doubts: the reads kept, and the range, were spiked on one git version,
2.56.1; the check for the class misses a read that reuses an existing
`GitRead` constructor, and one that names a revision other than `HEAD`,
`origin/main` or the base's sha, until its file is added to the case;
it checks that a read answers, not what it answers, which the first
case checks for the three reads alone.

## 2026-12-24: An issue session triages by a stated rule, its decision text is the design, and a feature issue's design round runs before the build

Supersedes, in part, the entry "A session of either queue claims an
issue the same way, the close checklist reads without the tracker, and
the briefs have a page": its pick of the lowest-numbered unassigned
issue (now a triage rule); its reading of an issue's body as the block
(now the body is the reason and the session's decision text the design,
a `Sweep:` issue's lines staying its spec); its live claim, which now
also ends at a release comment; and its branch `issue-<N>` for every
claim (an issue released before gets `issue-<N>-<k>`, cut from the
base).

The owner's ruling, after the session asked whether it could pick,
design and build issues with no number given, in its own terms: the
triage, the design of a feature issue and its approval are the
session's; the owner's own call is the repository's visibility, the
owner's rule store and skills, and a re-scope or a cancel of an issue,
named in a sweep body; "Nothing else is" the owner's. The ruling also
set the triage keys (recurrence from the census, then blocking, then
age), the decision text as the design with no design document, the
design round's three rows for a feature issue (law, coherence, and
adversarial over the null: do nothing, or use what exists), and the line
between a widening and a re-scope. The session read "Nothing else is"
for the issue queue, so the Conduct law's stamp on a review question
and its "if nothing needs attention" point stand. Other projects'
sessions file issues for their one need, while the tool serves every
project, so what an issue asks and what is built may differ in how
generic or abstract it is.

The session's choices in carrying the ruling, each on the pages
(`docs/agents/process.md`: the subsection "An issue's design and the
owner's call" under The two queues, in four parts; the claim rule's
release; the design round in the Review table section; the owner's
line; `docs/agents/briefs.md`: the decision-text core, the `<round>`
names, the reader template's design-round arm; `AGENTS.md`: the release
among a run's ends, and the sweep-run word):

- The pick reads the open issues once, whole, to a file of the
  session's own, and again after a lost recheck. Its order: the given
  issue, which stops the session when an open re-scope line names it;
  else the handed-off issue updated longest ago; else, among the
  unassigned issues, the first by the triage rule. The triage rule is
  the largest sessions count of the census rows the issue covers (the
  newest merged pull request body with a Census heading naming, in its
  candidate lines, each row's covering issue), then the count of open
  issues that say `blocked by` it, then the lower number, which breaks
  only a tie. Both lists pass over `Sweep: Re-scope` and each issue an
  open line of it opens with; the triage alone passes over an issue
  blocked by an open one.
- The decision text cites the issue by number alone, never quoting its
  body or title, since the text leaves the machine and a body may hold
  another project's terms. It holds the filer's ask, read from the body
  and the issue's comments: the need and the behaviour asked of the
  tool, never the shape proposed. For a feature issue it also holds the
  class of procedure and the theorem's three tests, with recurrence
  passing by a census row or by the issue's own receipts of two or more
  sessions, and the design round's state (`rd: not run` or `rd:
  passed`). It is quoted whole in the pull request body and in the last
  commit message of a handoff, a hold's stop, a per-lane commit and a
  release; a taker of a handed-off issue adopts it and, for a feature
  issue, runs the design round unless it says `rd: passed`, while a
  released issue's text is read as a reason only. The text also holds
  the null, the triage counts, profile data against code, the shape and
  the entries it engages (the page's part 2 lists every item).
- A feature issue is one whose build adds a command, a flag, a state
  file or a profile key; every other issue is a fix. Its
  design round, `rd`, has no re-pass. The round's findings that make
  the issue the owner's call are three: the null holds, a theorem test
  fails, or the design would not cover the whole ask, each only where no
  amendment within the ask mends it. The design passes when every
  finding is ruled and none of those three is ruled true.
- The widening's first instance is the entry "A git read whose command
  takes paths after its revisions ends its arguments with `--`", where
  three reads were mended for an issue that named one. The owner's call
  is handled by the release, in this order: commit and push the branch
  with the decision text in the last commit message; close every open
  pull request of that branch, whoever opened it; append the issue's
  line to `Sweep: Re-scope`, an issue no run takes; post a fixed
  `Released:` comment, which the recheck counts as ending a claim;
  unassign. Under an owner's hold on the push the release commits alone,
  keeps the claim and marks its last commit `release pending` with the
  line it would append, and whoever takes the work at the lift finishes
  the release, never the close. The release ends the run, and the
  session's last message names the line. A sweep run's theorem read judges each open issue as
  the decision text does, appends its own lines with no release, and
  its close names every open line in its body. The owner rules on a line
  by re-scoping (the line removed), cancelling (the issue closed) or
  leaving the issue as filed (the line kept, marked `as filed:`, its
  reasons never raised again by any session or read); a ruled issue is
  picked again on a fresh branch `issue-<N>-<k>` from the base, since
  the released `issue-<N>` cannot be rewritten (a non-fast-forward push,
  four readers' spikes), the released branch's decision text read as a
  reason only.

Reason: the decision text is written at every pickup, and the theorem's
three tests and the review rows exist, so an owner's stamp before each
build would be the one step that waits; a design that the three tests
and a fresh adversarial reader passed is what that stamp would check,
and a design round over a decision text is cheaper than a round over a
built diff that the null would have refused. The triage order:
recurrence is the theorem's first test, so it goes first; the more open
work an issue blocks, the more its build unblocks; a low number says
when an issue was filed, not what it is worth, so age breaks only a tie.
The theorem's three tests gate a feature issue alone, since they test a
procedure becoming a command, and a fix mends what the tree already
holds; a census row alone would fail most issues (round two's
adversarial reader counted 28 of the 35 open issues other than sweep
issues with no candidate line naming them), which other projects'
sessions file from what they saw, so the issue's own receipts count. The
release's order keeps the issue assigned until its last step, so a
release cut short leaves the issue held, and the comment never names a
line that does not exist yet. The `as filed:` mark keeps the owner's
ruling where the next pick reads it.

Refused: a design document per feature issue in the repository (the
owner's ruling: nothing to maintain; it agrees with the superseded
entry's refusal of a mirror of the design's unshipped sections in the
repository); the owner's stamp before the build (the ruling's first
option taken over the second); the lowest-numbered issue as the pick (a
queue, not a reason); a re-scope line on one of the sweep issues whose
lines a sweep run fixes (a re-scope line is the owner's to rule, not a
fix); a comment on the issue in place of the line (the pick reads bodies
and never comments, and nothing checks a comment's text posted through
`gh`, which is why the release comment's text is fixed and matched by
the recheck); a session's own re-scope of an issue (the owner's line);
picking again in the same run after a release (one run per session); a
re-pass of the design round (the build's round one reads the result);
the issue's body quoted into the decision text (a body may hold another
project's terms, which the pre-push scan would refuse in a commit
message).

Doubts: the place of a re-scope line, `Sweep: Re-scope`, is the
session's reading of "named in a sweep body", since the ruling names no
issue; the lines reach a sweep run's body only when a sweep run closes,
and until then the releasing session's last message names its line. An
issue no candidate line names counts zero recurrence until a close
judges its row; the read of the open issues stops at 200. Recurrence by
the issue's own receipts (two or more sessions) is the census's
threshold carried to a body, which a filer can state loosely. The
`as filed:` mark and the owner's edits of the re-scope issue's body are
the session's reading of how the owner rules there, and nothing checks
that a later session, design round or theorem read leaves a marked
reason unraised. The release is an issue session's alone: a ticket
session that finds its overlapping issue the owner's call hands its
ticket off and leaves the issue assigned, so the owner frees it, a cost
of keeping the tracker's ids off the issue. The design round's
cost (eight law readers, coherence and adversarial) is paid before every
feature build, and the next milestone audit's per-row count says whether
its findings changed any build; a row that never fires is retired by
the audit's own rule. This change was made in the session's second run,
on the owner's word, so its own lanes were fresh agents and its steps
carried the first run's context, which that word accepts.

## 2026-12-25: A session re-scopes or cancels an issue itself; the release machinery goes; the previous entry's source is named

Supersedes, in part, the entry "An issue session triages by a stated
rule, its decision text is the design, and a feature issue's design
round runs before the build" (the previous entry): its rule that a
re-scope or a cancel of an issue is the owner's to decide; the release
machinery built for that rule (a fourth step of the claim rule that
gave a claimed issue back, its `Released:` comment, the issue `Sweep:
Re-scope` holding the issues waiting on the owner, the owner's `as
filed:` mark on that issue's lines, the `issue-<N>-<k>` branch of a
second taker, the owner's edits of that issue's body); and its list of
the things the owner alone decides (the owner's line of
`docs/agents/process.md`). Its triage, its decision text as the design
and its design round stay. Supersedes, in part, the entry "A session of
either queue claims an issue the same way, the close checklist reads
without the tracker, and the briefs have a page" too: its row of the
readings table (the table of `docs/agents/process.md` that restates each
ticket step for an issue) saying a session never re-scopes or cancels an
issue itself.

This change is the owner's ruling, given in a turn the owner relayed
from a project session's review (the session the relayed text calls
"the private session"). The turn is quoted whole in the run's decision
text and the pull request body. The turn asks for a pull request that
follows the previous entry's, and calls this entry "the correction
entry". Its `rd` is the design round's column of a pull request body's
review table, and its "items" are items of an issue's decision text.
In the ruling's own words:
"Make the follow-up pull request yourself"; "The correction entry
attributes, it does not retract"; "A cancel still needs a pull request:
the entry lands nowhere else"; "a sweep run's theorem read reads the rd
column of the bodies merged since the last sweep and retires the round
when it never fires, as the milestone audit does a review row"; "scope
the null, the profile-versus-code and the
shape items to feature issues, or say a fix writes `none` for them";
and "the merge on green is a permission, not a duty. A doubt you cannot
test is named in the last commit's message and the pull request stops
short of the merge." A session re-scoping or cancelling an issue itself
is what the drafting session proposed as the simpler alternative to the
release machinery, when the owner asked it why a re-scope was the
owner's to decide; the owner relayed its answer in an earlier turn ("The null that
removes it: the session re-scopes or cancels as it does a ticket, the
reason in the entry and the body, one fixed comment on the issue naming
the pull request"), and the release machinery goes with the rule it
served. This change closes #66 (what a project session does with a
ticket whose overlapping issue a line of `Sweep: Re-scope` names:
`Sweep: Re-scope` has no lines any more) and #67 (whether a session may
narrow a sweep issue's lines: it may, as part 3 of the subsection "An
issue's design" of `docs/agents/process.md` says).

The source of the previous entry's ruling: the text it called "the owner's
ruling" was drafted by the same project session and relayed by the
owner, as this change's ruling was ("From
the private session, relayed by me; the text is its, the send is
mine"). The ruling is the owner's: "My turn to you is the owner's word
by the pages, whoever drafted the text." A decisions entry names the
drafting session when the owner's relayed text names one.

The rule now, in `docs/agents/process.md` (the subsection "An issue's
design" under The two queues, in three parts: the pick, the decision
text, and a widening, a re-scope and a cancel; the claim rule; the
owner's line; the design round paragraph of the Review table section;
the decided scope row of the review table; the context floor row of the
session process's table; the theorem read's row of the readings table;
the paragraph on the reads of merged pull request bodies; the review
table's opening paragraph on `no trigger`; the close checklist's Census
item and its milestone audit item, which now says the two windows the
first milestone audit's entry ruled), in `docs/agents/briefs.md` (the design-round
arm's adversarial Scope) and in `AGENTS.md` (a run's ends, the run
notes' and the durable homes' lists of commit messages, and the Process
law's stops, back to their text before the previous entry, the doubt's
stop added to the ends and the Process law):

- A session re-scopes or cancels an issue itself, as a project session
  does a ticket, when it finds one of three things and no amendment
  within the filer's ask mends it: a part of the ask needs no build
  (what exists already does it, or, for a fix, a test or a page, it
  mends nothing the tree holds wrong); a feature issue's design fails a
  theorem test; the null holds (the simplest alternative stands
  unrefuted). It cancels when nothing of the ask is left to build, and
  re-scopes otherwise. A re-scope builds what the design covers, the
  pull request says `Closes #N`, and its body and the entry name what
  the ask held that the build leaves out, and why; a part of the ask
  that is a need of its own, separable from what the build covers (a
  split), is filed as an issue of its own. A cancel
  builds nothing: a pull request carrying the decisions entry alone (or
  among other work, in a larger pull request) closes the issue, since
  the entry lands nowhere else, and one carrying the entry alone runs
  the review rows an entry triggers, the others writing `no trigger`.
  Committed work that the re-scope or the cancel drops is taken out by
  follow-up commits, never a rewrite. The merge closes the issue
  through `Closes #N`; the session posts no comment on it. The Census
  item tells the closure as a session's by the issue's closed event,
  which names the merged pull request as its closer, and decides again
  whether the closure's verdict still holds, as it does for every
  closure a session makes.
- The decision text (a fix's too) records the re-scope or the cancel; a
  feature issue's design round state, the decision text's `rd:` line,
  reads `rd: re-scoped, amended` or `rd: cancelled, amended` only where the round's
  rulings made the re-scope or the cancel; an issue re-scoped before its
  design round keeps `rd: not run`, so the round reads the narrowed
  text, and an issue cancelled before it runs no round. A widening (the
  design coming to cover more than the ask) after the round is recorded
  and the round does not run again. When a ticket's build covers less
  than the issue overlapping the ticket asks for, the ticket session
  re-scopes that issue the same way.
- A sweep run's theorem read (its judging of every open issue at its
  close) acts on no issue, since it holds no claim on one: it names in
  its pull request body each issue it would re-scope or cancel, and the
  ground, a record for the owner, and the session that later picks such
  an issue judges it afresh. A sweep run leaves a line of its own sweep
  issue out of its build when a decisions entry's Refused line already
  refused that line's change and the run does not engage it, or on one
  of the three grounds above, its body and entry naming the line and
  why; a line still worth building is filed as an issue of its own.
- The owner's line lists again the three things only the owner decides
  (the repository's visibility, the owner's rule store and skills), and
  gains one sentence: the merge on green is a permission, not a duty. A
  doubt the session cannot test is named in the last commit's message
  (an empty commit, made as a handoff makes its own and pushed, when the
  doubt comes after the last push, carrying what a hold's stop's last
  message carries), and the pull request stops short of the merge, as
  the owner's ruling says. That doubt's stop ends the run as a hold's stop
  on the merge does: the pull request stays open and ready, the work
  stays claimed, and the owner's later word merges, closes, hands the
  work on or settles the doubt. `AGENTS.md`'s run ends and Process law
  name it.
- The design round's column of the review table in each pull request
  body is headed `rd (amended)` or `rd (unchanged)`, by whether its
  rulings changed the decision text (a re-scope or a cancel they made
  among the changes), and the decision text's `rd:` line carries the
  same word, so a handoff keeps it. The last sweep run's pull request is
  the most recently merged one whose body holds a line `Design rounds:
  <n> since #<M>, <k> amended` (`<n>` the heads it read, `<k>` those
  saying `amended`, `#<M>` the sweep run before it), which each sweep
  run's body now records; the window is what merged after it. A sweep
  run's close reads the heads in its window, one `jq` line printing
  each body's number and head, and when its window and the last sweep
  run's each held design rounds and neither held one that amended, it
  retires the design round in its own pull request, as the milestone
  audit retires a review row that never fires, two windows deciding.
  Only issues have design rounds, so only the issue queue loses it.
- A fix's decision text holds the four items every issue's text holds
  (the issue, the ask, the triage counts, the entries engaged) and
  leaves out the five only a feature issue's text holds (the class and
  the three tests, the null, profile data against code, the shape, the
  design round's state); a fix found to be a feature gains them at once.

Reason: the rule that a re-scope or a cancel of an issue is the owner's
came in as a row of the readings table (the pull request of the
entry "A session of either queue claims an issue the same way, the close
checklist reads without the tracker, and the briefs have a page"), with
no reason argued; a project session re-scopes or cancels a ticket itself,
with the reason recorded. The one law such a step must meet is that no
comment a session posts on an issue carries its own words, since nothing
checks a comment posted through `gh`; posting no comment meets it. The
relayed null proposed one fixed comment naming the pull request, and
this change's third review round found that comment unneeded: an issue
closed by the merge of a pull request whose body says `Closes #N` shows
that pull request on its page, and its closed event names the pull
request as its closer (GitHub's GraphQL reference, Objects,
`ClosedEvent`, its field `closer`; the session's spike over this
repository: issue #43 read `closer` as pull request #62, merged, and an
issue closed by hand read none), so the comment repeated what GitHub
records, and posting it after a merge the owner makes had no step to
own it. In the previous entry's pull request every review round found a
HIGH (its body's review table): its rounds one and four in the release
machinery alone, its round two in the machinery and in the design
round's checks of the theorem, its round three in those checks alone;
the two-reader read after its merge found four, all in the machinery.
Each machinery fix reached one list (of stops, comments, branches or
commit messages) and missed another; the theorem's checks stay as its
round three left them. With the rule gone, the machinery has no
reason to exist, and none of it had yet run: it was on master for
hours, and no session used it. The design round's retirement count
needed a step in the issue queue, since the milestone audit is the
project sessions' alone; a sweep run's close already reads the merged
pull request bodies' file for its candidate list, so it reads the `rd`
column heads from the same file, over the window the ruling names. It
retires the round on two windows, not one, since the ruling says "as
the milestone audit does a review row", and the entry "The first
milestone audit, one ticket late" refused retiring a review row on one
window ("two windows decide that, not one"); the session's earlier
floor of three rounds goes with it, unmeasured. A widening after the
design round runs no second round, since the round has no re-pass and
the build's review rounds read the widened build; the three grounds are
the two the design round itself tests (the null and the three tests)
and the one where the tree needs nothing built. A fix's
text was a page of empty items for a help string's fix; the ruling
names three items to scope, and the session left out two more, the
class and the three tests (a fix is judged by whether it mends what
the tree holds, not by the theorem) and the design round's state (a
fix has no design round), omission being the ruling's first option. A
fix's text records a widening as it records a re-scope or a cancel,
since the review rounds hold the build against the text, and a build
wider than its text would read as out of scope. The design round's
column head is pinned as `rd (amended)` or `rd (unchanged)`, the
column's own name first, so one `jq` line matches it as a table cell
and no body is read whole. The
merge on green became a permission because a doubt no test can settle
would otherwise reach master before the owner read it; holding the
merge costs an open ready pull request, which the owner reads before
its merge, and the entry "The push, the pull request and the merge are
the session's on green" keeps its reason (a session that stops at a
push deadlocks when the owner is away), since the session still pushes
and opens on its own. The theorem read acts on no issue because acting
needs a claim, and a sweep run that claimed each issue its read names,
to re-scope or cancel it in its own pull request, would keep every one
of them from the sessions that would pick it, all at one close; a claim
it took and its pull request did not close would never end. The
session that picks the issue makes the change at its design, holding
the claim it needs, and its own pull request closes the issue.

Refused: an owner's-call label on the issue in place of the `Sweep:
Re-scope` issue (a simpler alternative that review named, nearer the
previous entry's machinery than this change; with the owner's call
gone, no state is left to carry); retracting the
previous entry's ruling (the owner's ruling: his relayed turn is his
word, and the record names its author); a cancel by a comment alone
(the entry needs a home, and only a pull request gives it one); a
re-scope that edits the issue's body (the body is the filer's text, and
the filer's reason for the work); a theorem read that claims and narrows
an issue it does not build (the claim would never end, found by this
change's second round's readers); keeping the release for a hold (a
claim under a hold or a doubt's stop ends by the owner's later word, so
it needs no release); the fixed comment after the merge (above); a
census that takes a session's cancel as settled without judging it
again (the entry "A second run on the owner's word, a hold on the
owner's word, a session with no context figure, a lane's red on its own
line, a row per disposition, generated briefs, the edit rule bound to
the tree, the adversarial fallbacks in the template, the body's
coherence read, the sweep line's number, a census verdict kept and the
decisions reader's bound land on the pages, from the second issue run"
refused keeping a closure a session made, and a cancel is one); a
design round retired on one window (the first milestone audit's
refusal, above).

Doubts: a re-scope leaves the filer's left-out part to a new issue the
session files, which may be filed for a part no project needs; the
design round's retirement count runs at a sweep run's close, whose
cadence the issue queue does not set, and two windows of one design
round each retire the round on two rounds; a table other than the
review table holding a cell `rd (amended)` or `rd (unchanged)` would be
counted, since the match reads the cell and not the table; more than
fifty pull
requests merged since the last sweep run leaves the oldest out of the
count, the merged bodies' file holding fifty; a pull request merged
after a sweep run read the file and before that run's own merge falls
in neither window; the census reads as a session's closure an issue
closed by the merge of a pull request the owner wrote, since the closer
names the pull request and not its author; a doubt's
stop leaves a ready pull request and a claimed issue until the owner's
word, a cost the session's reading of the ruling adds, since the ruling
says the pull request stops short of the merge and names no state for
the claim; a theorem read's naming of an issue reaches only the owner,
since the session that picks the issue judges it afresh. The
attribution rule (a relayed turn is the owner's word, its drafter
named) lives in this entry and in the session's memory on the owner's
machine, on no rule page; a rule page that binds a later session to it
is a later change's.

## 2026-12-25: One home per enumerated list, the page budget per page, and the law pass by the Read-first table

Supersedes, in part: the entry "The first milestone audit, one ticket
late" (its topic budget, 650 for the four topic files together, now 650
per page); the entry "The review reads the decisions log by heading, and
a help's reader reads its usage page with it" (its law pass list from
`ls AGENTS.md docs/agents/*.md`, now the Read-first table's; the failure
that list closed, a document dropped from a list kept by hand, stays
closed, since a dropped document shows against the diff's paths: the law
pass row's cell in the pull request body's review table names the path
that put each document there); the entry "Two run tiers, a filing rule
for small findings, the theorem read at milestone closes, and a shipped
design section stops being patched" (its sweep column, now a column of
the matrix; its grep-derived law list); the entry "The re-pass's rows
and cap, the readability grain, one brief file per lane, the session's
lane duties and the context floor land on the pages, from the first
issue run" (its re-pass row list and its grep-derived law list; its
re-pass running coherence's reader always, as the base process page
also worded it; its close at the floor, which finished its posts, a
ticket's close comment among them, and merged when the merge was all
that remained, now the posts item's floor sentence); the entry "A second
run on the owner's word, a hold on the owner's word, a session with no
context figure, a lane's red on its own line, a row per disposition,
generated briefs, the edit rule bound to the tree, the adversarial
fallbacks in the template, the body's coherence read, the sweep line's
number, a census verdict kept and the decisions reader's bound land on
the pages, from the second issue run"
(its second run's build lane `build-2`, now `build-b`, since `build-2`
is the restarted lane's name, which the re-pass entry set); the entry
"The push, the pull request and the merge are the session's on green"
(its push and ready pull request after green, now once the review table
has no blank row, since the required check runs on the pull request; its
merge on green stands); the entry "An issue session triages by a stated
rule, its decision text is the design, and a feature issue's design
round runs before the build" (its eight law readers in the design round,
now derived); the entry "A session re-scopes or cancels an issue itself;
the release machinery goes; the previous entry's source is named" (its
empty commit for a doubt found after the last push, now no new commit
after green: the doubt in the body's Notes, the close comment and the
last message); the entry "A session of either queue claims an issue the
same way, the close checklist reads without the tracker, and the briefs
have a page" (its taker's refill of an open pull request's table, now
kept full).

This entry makes the three changes of the ticket "One Home Per List:
Deduplicate the Law Pages, Restate the Page Budget Per Page, and Scope
the Law Pass by the Read-First Table", after the owner's reading of the
first audit's budget ("i have doubts it means 650 total and not 650 per
topic, won't agents only really read their relevant topics? and
shouldn't reviewers be set out against specific groups of topics instead
of the whole store?") and the owner's go ("sgtm") on the three together
after the pull request that reverted the release machinery merged. The
receipt behind the first change, from the two pull requests' bodies:
pull request 68's review found five HIGH defects over four rounds, each a
list the previous fix had not reached, and the read of its merged last
pass, two readers, four HIGH findings, recorded in pull request 69's
body; pull request 69's found eleven HIGH defects over four rounds and
six HIGH findings in the read of its last pass, the lists among them (a
rule that added a stop, a comment, a branch name or a commit message's
content and did not reach every list of that kind on the pages). A
survey before this build counted 46 kinds of list written out in more
than one place, 330 copies, 49 disagreements between copies.

- One home per enumerated list, on every page: built here for the list
  kinds on `AGENTS.md`, `docs/agents/process.md` and
  `docs/agents/briefs.md`, the definitions restated on any page held by
  the ticket named below.
  Each list lives where its rule argues its reason; every other place
  points at the home by its page and its heading, row or table name,
  carrying no item of the list. The rule is a law line of the Process
  group of `AGENTS.md`, the one-home law line, with two exceptions it
  names: a template slot that must carry its home's text (a slot the
  agent reads with no page in hand), since a reader receives the template
  alone, carries it verbatim with a pointer at the home; a definition
  restated (a word of the Words list defined again, the nothing-internal
  list, the output markers, the exits, the dev loop, the git isolation
  recipe, a law restated on a topic page) stands on any page until the
  ticket "The Topic Pages' Definitions Point At The Words List" lands.
  The line binds the pages, `AGENTS.md` and `docs/agents/` but the
  decisions log: an entry and a body are records of a change; they name
  what they changed; the log is read by heading, never as a page. The
  coherence row checks the rule: it reads every list written
  out in more than one place against the law line; a copy left with
  items, a pointer naming a home by a name the page does not use, or a
  template copy unequal to its home is its finding. Every home, after
  this change: a run's ends (the Words list of `AGENTS.md`, A
  run); the run notes' naming and the durable homes (the Words list); the
  every-round set (the paragraph under the Read-first table of
  `AGENTS.md`); the review rows per context and the per-context
  derivation of the law documents (the matrix of
  `docs/agents/process.md`, with its law pass row); the stops (the stops
  table of the session process); the first comment's items (the pickup
  row); the fixed texts and labels, the branch per kind of work, the
  handoff for every queue and the one list of what a last commit message
  carries (The two queues); the pull request body's sections (The pull
  request body); the close's posts (the posts item of the close
  checklist); the round names (the names sentence of the opening of
  `docs/agents/briefs.md`); the lane names (the report item of the Every
  brief core); the gate names (the builder template's Gate line). Of
  these, made by this change: the matrix (row by context: a ticket run,
  a sweep run, a re-pass, the design round, a pull request carrying an
  entry alone, and whether the row starts a reader), which replaces the
  sweep column and the row lists of the re-pass, design-round and
  entry-alone paragraphs; the stops table; the fixed texts table; the
  branch table; the handoff's per-queue table and its message list; the
  body subsection; the posts item. The copies that disagreed were each
  ruled in the run notes, 48 rows for the 49 disagreements (one row rules
  two): in 30 the home's item stood, in 7 a copy's item joined the home,
  in 3 the copy was wrong, 4 were left as they stand (a copy of one
  sentence, or two texts that differ by design), 3 were filed with the
  definitions ticket, and 1 (the ticket's run notes in a commit) was
  reversed at review, the counts read from the session's disagreements
  file in the run notes as it stands. The rulings that change no rule are
  in the run notes; the rule changes are these, ruled disagreements and
  rules new with this change alike:
  - the last commit message's items are one list for every queue, a
    ticket's handoff commit carrying them too where the pickup row stated
    no content; the run notes' directory name is among them for an issue
    or a change with neither; a ticket's run notes are named on the
    ticket alone (its first comment, its close comment, its handoff
    comment and the comment the stops table names for a hold's stop or a
    doubt's stop; a hold's or a doubt's stop on a ticket now names them
    there; so does every close comment), since their name holds the
    ticket's id, which no commit carries (the Output law); the held-push
    text before this change, which named the run notes in the last
    commit whatever the queue, was wrong for a ticket, and this corrects
    it; a held ticket's successor finds the notes by the ticket's comment
    (the second successor of held work, in the owner's line); a change
    with neither carries its block, the owner's word verbatim, in the
    message, a term the Output law bars replaced by its kind in brackets
    and named as replaced, the verbatim word kept under the run notes; a
    ticket's handoff comment on a bundled pull request names the other
    tickets sharing the branch, where no page asked it; at a stop at the
    close with posts left, the message and a ticket's handoff comment
    name the posts left;
  - a second run's build lane that continues its first run's notes is
    `build-b`, a second build lane of those notes as the re-pass entry
    names any second build lane of a run, where the one-run row named it
    `build-2`, the name the briefs page reserves for a restarted lane;
  - a ticket's branch is the branch its handoff comment names when the
    ticket is labelled `Handed off`, else a name the session gives at
    pickup, cut from the base, with its overlapping issue's
    `origin/issue-<N>` merged in whenever that branch exists (the branch
    table), where the pickup row merged a handed-off issue's branch alone
    and no page said where a ticket's branch comes from; a change with
    neither takes the branch the owner's word names from the remote when
    it exists there and its tip is not already in the base, else cuts it
    from the base, so a push to that name is a fast-forward;
  - the coherence reader runs when the diff, or a re-pass's delta,
    touches `AGENTS.md` or a topic file of `docs/agents/` (the decisions
    log excluded, as the one-home law line's extent says), where a ticket
    run's round one and every re-pass ran it always; the design round's
    reader, over the decision text, runs as before; so does the body's
    half of the row (at every close of a ticket run; at a sweep run's
    close only when its diff touches a page);
  - a sweep run is also a sweep issue's lines, and a bundled pull request
    is a ticket run unless every ticket in it is a sweep ticket, in the
    tiers paragraph (the home), where the process page defined a sweep
    run from a sweep ticket alone and the bundled rule lived in the Words
    list;
  - the theorem read's recurrence test passes with a census row or with
    an issue's own receipts of the procedure typed in two or more
    sessions, in the checklist item (the home), where the item said a
    census row alone and the readings table and An issue's design said
    both;
  - the design round's law readers are derived over the paths the
    decision text's shape reaches, among them `src/` for a module, a type,
    an effect, a flag, an exit or a state file, `test/` for their fakes
    and goldens and `profiles/` for a profile key (the matrix's
    design-round cell), where under the `ls` list it read every document;
  - the pull request body's sections take a fixed order; section 1 lists
    the commits above the base, each by hash with the stage of the time
    table that made it, and, for a change with neither, the owner's word
    verbatim under the message's bar; section 4 holds a ticket's choices
    beyond its block, each named in the entry, and a change with
    neither's choices beyond the owner's word; no page asked these
    before; section 8 holds the checkout's state at pickup for an issue
    or a change with neither always, a clean read written `no row`, where
    the base put it there only when the session had a note for it;
  - the push and the ready pull request are the session's once the review
    table has no blank row, and the merge once the required check is green
    too, where the owner's line put all three after green, which a check
    that runs on the pull request cannot meet (the owner's line's items
    no session changes are the visibility and the owner's rule store and
    skills, and this timing is not among them);
  - a close at the context floor goes by the cases of the posts item's
    floor sentence (a hold on the push first, then the posts that need no
    green, then a hold on the merge, a doubt, a green check and the
    handoff, in that order); the base's floor close made its posts and
    merged only when the merge was all that remained, handing off
    otherwise; now the posts that wait on green are made only when the
    check already reads green and no hold or doubt is in force;
  - a hold's stop before the close's end and a doubt's stop before green
    make the handoff's commit; so does a hold's stop at the close's end
    under a hold on the push; at the close's end under a hold on the
    merge, and at a doubt's stop after green, no new commit is made,
    since a new commit would run the required check again; the message's
    items then go in the body's Notes (section 8); a doubt found after green goes in
    the body's Notes, the close comment (a ticket's, edited to name it
    when already posted) and the last message, where the entry "A session
    re-scopes or cancels an issue itself; the release machinery goes; the
    previous entry's source is named" had a doubt found after the last
    push take an empty commit, pushed;
  - a hold or a doubt that arises after a ticket's close comment is
    posted is named by an edit of that comment and in the body's Notes,
    where no page placed it;
  - a taker of a branch with an open pull request keeps a full table, its
    rounds' receipts standing, and makes the posts left, refilling only a
    table with a blank row, where it read every table as blank and
    refilled it; a successor of held work on another machine writes the
    body again only where no pull request is open, and, with one open,
    writes a ticket's close comment from the body's sections, saying so;
  - a decision text file names the decisions log's entries and the helps
    among its sources by title and command, never copying them, where no
    page said how they are carried;
  - a session whose pick finds no ticket makes the no-work-left stop,
    where the page named that stop for an issue session alone;
  - the adversarial reader's law is `AGENTS.md` and the process page
    whole, since the adversarial read holds the diff against the laws and
    the process, the two pages every change binds to; the other pages
    reach it through the law readers; every law reader reads `AGENTS.md`
    whole beside its document; the reader of a row with no reader of its
    own reads the row's documents and `AGENTS.md` whole, where a reader
    read, beside its own document, those of the `ls` list its brief
    named.
- The page budget per page: 650 lines for `AGENTS.md` and 650 for each
  topic file of `docs/agents/` (`decisions.md` excluded, as before),
  each one reader's whole read, a signal and never a target; the close
  checklist's page budget item reads the counts at every close, of either
  queue, in the review table's architecture conformance row, and a page
  over its budget has its question (which section would move, which
  copies would go) named there and filed by the filing rule unless one is
  open in the session's own queue, where only a milestone audit read the counts before.
- The law pass's readers are derived from the Read-first table of
  `AGENTS.md`, which gains a third column, Paths that mark the kind (the
  paths column): a document whose paths the diff touches gets a reader,
  each topic page's own path marking its row; `AGENTS.md`, the writing
  page, the process page and the decisions log are in every list (the
  every-round set), since every change binds to the laws, adds words,
  has a pull request body and a close, and engages the log (its reader
  reads the log by heading: every entry's Refused and Doubts lines, by
  the places the change touches when the extract passes about a thousand
  lines, and the entries whose headings name what the change touches, as
  the law pass row says; the first review round's ruling worded it as the
  matching entries' lines alone, the session's error, corrected at the
  second); `package.yaml` and `flake.nix` mark the testing page, whose
  suite stanza and flake check file set they hold, and the `.cabal` file
  and `flake.lock`, built from them, mark none, the Checks section of
  `AGENTS.md` governing them; the list is
  derived at the round's start from the table, never kept by hand, never
  `ls`, never a grep of the diff's words; the sweep tier derives the same
  way over the diff's paths, a re-pass over the delta's, and the design
  round over the paths the decision text's shape reaches; the builder's
  Law slot takes the same derivation over its write set's paths and the
  paths its ripples can reach, since a builder reads what governs what
  it writes. A session also reads first every page whose paths cell the
  paths it will edit touch, since that page's reader judges the change; a gap found
  mid-round is a Read-first table change in the same pull request, the
  readers derived again from the amended table (the paragraph under the
  table); neither rule was on a page before.

Reason: a list written in many places is reached in some of them when a
rule adds an item, and the misses were found by review rounds at the cost
of a round each (the receipt above), with the walk of every list that
pull request 68's close named for its next run, never a page's rule,
still a hand's walk at every change; one home is reached once. The
copies' disagreements were live rules read two ways, each ruled in this
change rather than left for a reader to pick. The budget: the first audit's
entry set the topic budget as a sum while its reason, "each is one law
reader's whole read", bounds one file; a law reader reads its document
and `AGENTS.md`; the per-page figure bounds the document, and
`AGENTS.md`'s own budget bounds the other, so a sum over the topic files
bounds nothing any reader reads. The entry "Two run tiers" refused
"raising the file budgets to fit the growth"; the per-page figure is not
that raise: the first audit's reason sets the grain; 650 per page keeps
the first audit's figure as the grain's number, the headroom it set for
`AGENTS.md` (597 lines plus two pull requests' growth, at the first
audit); the audit item re-reads the budgets; a change is that audit's
entry's, never a fit. The per-page figures add up to more than the old
total and bound nothing as a sum. Four pages are over it: `AGENTS.md`
(786, 736 before this change), `process.md` (1091, 102 of them this
change's), `briefs.md` (1280, 1208 before this change) and `testing.md`
(656, unchanged), read by `wc -l` at the last pass's commit, the one
that fixes the fourth round's findings; a page over asks which section
moves or which copies go; this close files the page-budget item's
question for each page over. `AGENTS.md` grew from 736 to 786 while over
its budget: the paths column and its paragraph, the law line and the
Words list's pointers; the next close weighs it. The ticket "The Four
Topic Files Cross Their 650-Line Budget: Pick the Section That Moves" is
cancelled at this close: its question is asked per page, and the
page-budget item files per page from now on. The signal was crossed one
day after it was set and no close read it for eight days, since only a
milestone audit reads it and none ran; every close reads it now, of
either queue, since the pages grew most in issue runs. The law pass: one
reader per law document, every document every round, read pages whose
laws govern nothing in the diff (a one-command change read by the briefs
reader; a pages change by the architecture, cli and testing readers), and
the grep-derived list of the sweep tier and the re-pass over-hit on words
every page shares (pull request 68's body: all eight law readers hit in
every round) and under-hit a law whose words the diff did not carry (the
Doubts of "Two run tiers" and "The re-pass's rows and cap"); a derivation
by the paths' kinds reads a page whenever its kind is touched, whatever
words the diff uses, which trades the word under-hit for a path
under-hit, now in ticket runs too, and reads none whose kind is
untouched: the every-round four, plus one reader per other row whose
paths the diff touches, eight at most, seven for a one-command change
with its tests, five for a pages change that touches `AGENTS.md`, the
process page or the briefs page.
The every-round set is the four documents every change engages: the laws
bind it, it adds words, it has a pull request body and a close, and it
engages the log. The coherence reader's trigger follows the same
principle: a reader runs when its trigger is live, and a contradiction
between the pages' parts can only enter with a page edit; the body's half
of the row still runs as before.

Refused: a line budget as a check (a number is a signal for a reader,
never a target: the Process law, and the refusal in "The review reads
the decisions log by heading"); the copies kept with the walk of every
list that pull request 68's close named for its next run (a hand's walk
at every change, and pull request 69's rounds still found lists
unreached); the `ls` list kept with the grep-derived list for the sweep
tier and the re-pass alone (the old split keeps both: `ls` over-hits in
ticket runs, the grep under-hits in the sweep tier and the re-pass); a
per-page budget raised above 650 to fit the four pages over it (the
first audit's rule: a budget is not raised to fit); the definitions
restated on any page in this change (the Words list's words defined
again, the nothing-internal list, the output markers, the exits, the dev
loop, the laws restated in topic files and the git isolation recipe),
filed at this close as the ticket "The Topic Pages' Definitions Point At
The Words List" instead, since their failure is a meaning's drift, not a
list unreached, and this diff is already the four pages' rule text (the
survey's kinds left out as template copies, the decisions extract and
the adversarial fallback kinds, are the law line's first exception); a
reader list typed by hand per round (the Read-first table's column is
the list's one source).

Doubts: a law can reach a surface the paths column of the Read-first
table does not name (a cli law about a state file touched by a test
alone); the next page change's coherence reader finds a gap in the paths
column as a contradiction; no audit reads the body's law pass cell today,
a gap for the next audit's rule; the audit's per-row count cannot show a
reader never started, and no receipt counts what the readers now dropped
from a pages change found in earlier runs; the risk accepted, since a
reader per page per round was paid for eleven rounds with no receipt
that a reader of an untouched page found what a touched page's reader
did not; the column names directories and some files outside them, so a
new top-level file or directory marks no kind until a change adds it to
the column; a file in no row but the every-round rows (the `.cabal`
file, `flake.lock`, the formatter's and the markdown linter's configs,
`.gitignore`, `LICENSE`) gets the every-round set alone; a gap found
mid-round is a Read-first table change, as the paragraph under that
table says; the per-page budget was restated by the session that grew
the pages most (the entries of 12-23 and 12-24), the doubt the first
audit's entry named ("a budget set by the session that grew the docs")
realized a second time, the restatement changing the grain and not the
number; the coherence reader's narrowed trigger may lose the findings
that reader made against older text in code-only runs, which the filing
rule carried as sweep lines; the audit cannot show that loss either; the
matrix's cells are short; a context whose trigger needs more words than
a cell holds, the design round's adversarial read, keeps the paragraph
as the words and the cell as the pointer; the sweep run's readability
groups live in the cell alone; the reader template's copies of the
process page's rows, the extract command (the law pass row), the
fallback kinds (the adversarial row) and the coherence Scope (the
coherence row), both templates' copies of the decision-text item's
naming rule (the Every brief core), and both templates' Law slots (the
law item of Every brief: its builder, reader and decisions-log arms),
are the law line's first exception, each with its pointer, which the
coherence row reads as equal and no check ties; the pull request body's
eight sections are the order of pull requests 62, 68 and 69, while 60
and 50 used another set, which the Census heading's read tolerates (it
reads the heading's words after any number); a ticket's run notes named
on the ticket alone leave a successor of held ticket work with no
run-notes name in any commit: on the same machine it finds the notes by
the ticket's comment, which may name the ticket's id, since the tracker
is not public, and which the session writes in its own words; on
another machine it has only what a push made: nothing on the remote
after the hold, under either hold, when the stop came before the close
(a hold given at kickoff leaves nothing there), and, after a close under
a hold on the merge, the branch as the close pushed it and the open pull
request's body.

## 2026-12-25: `commit` commits the named paths alone, refuses what a commit by path cannot do, and reads the commit back

The issue #39 asked for a command that commits the paths it is given and
nothing else, refuses an empty list and a message holding a private
term, commits by explicit pathspec and reads the commit back. The census
counted the generic row `git-commit` in 43 sessions with no command
covering it; the Git and gates law of `AGENTS.md` says a commit names its
files, and a bare `git commit` takes whatever another session or person
staged. The command is `commit --message-file FILE PATH...`, local,
with no request and no state file; the row's cover is now `commit`.

The null, refused with its receipts: doing nothing (the law exists, and
the sessions still type the commit by hand; git's own behaviour breaks a
session that follows the law: a new file named in a commit by path fails
the whole commit unless it was added first, and a rename committed by its
new path alone leaves its deletion staged, both spiked); `scan` (it reads
commit messages at the push, after the commit landed, and checks no path);
a page with the two-call recipe (the handoff paragraph of
`docs/agents/process.md` spells it, and it checks no rename, no unmerged
path and no read-back).

What the design round changed, each from a reader's finding and a spike
on git 2.56.1 (the run notes keep the scripts and their logs):

- The status read forces rename detection (`-c status.renames=true`):
  with `status.renames=false` git shows a staged rename as an added and a
  deleted path, and the rename check would pass a half. A named path has
  a row when it is a row's path or the rename row's old path.
- Each path goes to git as `:(literal)<path>`, never under
  `--literal-pathspecs`: the global option reaches the repository's
  hooks as `GIT_LITERAL_PATHSPECS=1` (a hook printed it), so a hook's own
  glob would stop matching.
- A merge or a cherry-pick in progress is refused before any write (git
  refuses a partial commit during either, exit 128), and so is an
  unmerged path, whose conflict markers would otherwise be committed.
- A path whose removal is staged while its file is on disk (after `git
  rm --cached`) is refused: a commit by path reads the disk and commits
  nothing, and a stage would undo the removal.
- The message goes as `-F` with the file's absolute path (git runs under
  `-C <root>`), not `-m`: a 200,000-byte `-m` failed to start git
  (`Argument list too long`). The committed message is read back and
  checked for the terms again, since a commit-msg hook can rewrite it; a
  hit there is a read-back difference, exit 5.
- Paths are read as git reads them, from the working directory (its
  prefix under the root, then normalised); an absolute path or one with a
  `..` component is refused (review round one narrowed this to a `..`
  that climbs above the root, below).
- A named path git tracks with no change is unchanged, not refused (the
  Errors law: a write equal to what is there is no write); when every
  named path is unchanged nothing is written and the report says so.
- A read-back read that fails after the commit landed is its own error,
  `CommitUnreadBack`, exit 5, its next line `git -C '<root>' show --stat
  HEAD`, so it never reads as a commit that did not happen.
- The failure types of `AgentSessionTools.Git` moved to
  `AgentSessionTools.Git.Failure`, and its answer types to
  `Git.Internal.Output`, since `Git.hs` was at 485 of the 500-line limit.
  The strict UTF-8 decode moved from `pr`'s pre-checks to
  `AgentSessionTools.Text` (`decodeUtf8Text`), the second real instance.

What review round one changed, each from a reader's finding, spiked on
git 2.56.1 with the machine's config kept out:

- A named path is unchanged when its work tree equals `HEAD`, whatever
  its status row says (a change staged, then put back, reads `MM`; a
  new file staged, then deleted, reads `AD`): a new read, `git diff -z
  --name-only --no-renames --ignore-submodules=none HEAD -- <paths>`
  (`dirty` in the place of `none` since review round two, below),
  names the paths that differ, and a path with a row outside it is
  listed as unchanged; on an unborn branch, which has no `HEAD` to diff
  (git exits 128), every tracked named path with a row is a change
  (review rounds two and three changed this, below). Before, such a
  path was committed, and git, finding nothing, exited 1.
- git's stdout is kept beside its stderr when it declines a write: git
  prints `nothing to commit` on stdout, and a hook's output reaches
  stderr; the report echoes both.
- A named path whose deletion is staged is refused whenever a file is at
  its path, read by the disk's kind read, not by a `??` row: an ignored
  file has no row, so `git rm --cached` of an ignored file was undone by
  the commit.
- A named path that is a directory on disk is refused, unless git tracks
  it as a submodule, which is committed as its pointer: an untracked
  nested repository's `?? n/` row was staged as a gitlink.
- The status read, the new read and the read-back's `diff-tree` pass
  `--ignore-submodules=none`: a `.gitmodules` `ignore = all` hid a moved
  submodule from all three (the new read: `dirty` since review round
  two, below).
- A committed path staged again after the commit is a read-back
  difference, exit 5, and leaves the still-staged list: a pre-commit hook
  that formats a named file and stages it leaves the commit holding the
  hook's change and the index the content from before it, so the staged
  entry would undo the change.
- The rename check reads a rename in either column: `mv`, then `git add
  -N` of the new path, shows ` R`.
- A path's `.` and `..` components are resolved against the working
  directory's prefix, as git resolves a pathspec, so `../a.txt` from a
  subdirectory is the checkout's `a.txt`; only a path that climbs above
  the root, or an absolute one, is refused. The rename stop names the
  other half as typed from the working directory, so it runs as printed.
- `commit` reads the checkout root alone, never the origin, and every
  profile without picking one: a checkout with no `origin` commits;
  `--profile NAME` must still name a profile file.
- A declined write is a sum: the stage declined, or the commit declined
  with the paths the run staged, so a declined stage cannot carry
  staged paths (a record around that sum since review round two,
  below).
- The status rows moved from `Git.Internal.Output` to
  `Git.Internal.Status`, with the staged-letter and unmerged rules
  beside them, since `Output.hs` would have passed the 500-line limit;
  and the added-lines read's arguments moved beside their parser: its
  `-c` keys (`core.quotePath`, `diff.suppressBlankEmpty`,
  `log.showRoot`) exist for the parser that reads its output, so the
  argument list and its parser are one topic in `Git.Internal.Output`
  (the 500-line limit of `Git.hs` was the occasion, not the reason).
- A named path whose kind the disk would not give (its stat refused)
  stops the run before any write: `PathUnread`, exit 6, its stop line
  naming the path.

What review round two changed, each from a reader's finding, spiked on
git 2.56.1 with the machine's config kept out (the run notes keep the
scripts and their logs):

- The read of the named paths that differ from `HEAD` passes
  `--ignore-submodules=dirty`, not `none`: a submodule dirty inside
  alone, its pointer unmoved, has nothing a commit by path takes, where
  `none` listed it, so it was planned as changed (git declined it
  alone, exit 1, and beside a change the read-back said `missing`, exit
  5). A moved pointer is still listed, under a `.gitmodules` or a
  `.git/config` `ignore = all` too. The status read and the read-back's
  `diff-tree` keep `none`.
- A file where a directory of a named path should be (the stat's
  not-a-directory) is nothing on disk at the path, not `PathUnread`: a
  tracked directory `d` replaced by a file commits with `d` and its
  removed files named, as git commits it (`git add -- d`, then `git
  commit --only -- d d/x`, exit 0).
- A new named path where git tracks a file or a link at one of its
  directories, or entries under it (a file and a directory swapped),
  displaces them: git's stage of the new path takes them out of the
  index, and the commit holds their removal (`f/y` staged over a
  tracked `f`, then `git commit --only -- f/y`, exit 0, the commit
  holding `D f` and `A f/y`). The plan counts them as displaced, never
  passed to git, and the read-back reads them as planned, not as paths
  not named. A tracked file or link that a directory now replaces stays
  refused as a directory when named, since git commits no such path:
  `git commit --only -- f f/y` exited 128 after the stage (`'f' does not
  have a commit checked out`), and so did `f` alone and a link; naming
  the directory's files, as the stop says, commits the removal with
  them (for a staged rename too since review round three, below).
- A named path whose deletion is staged while anything is at its path
  (a directory after `git rm --cached` of a submodule among them; git
  then exits 1, `nothing to commit`) is the removal refusal, checked
  before the directory refusal, whose advice cannot work there; a row
  that is unmerged (`DD`) stays the unmerged refusal.
- On an unborn `HEAD`, a row added in the index and deleted in the work
  tree (`AD`) is unchanged: git finds nothing to commit at it (round one
  counted every row there as a change; review round three read it from
  the disk, below).
- A path given with a closing `/` or `/.` names a directory and is
  refused as one, whatever is on disk, the ending kept in the refusal:
  the placement dropped the slash, so `a.txt/` committed `a.txt`, where
  git matches no file by `:(literal)a.txt/` or `a.txt/.` (exit 1).
- A declined write is a record of git's answer and a sum of which write
  git declined, the stage or the commit (with the paths the run staged),
  so git's answer sits once, outside the sum (the Types law).
- The text form of a read-back that differs puts a `committed:` line
  over the committed paths, which otherwise read as an item of the last
  difference. The fake's read of the paths that differ from `HEAD`
  answers as git's does, from the status rows: no untracked, ignored or
  unchanged path.

What review round three changed, each from a reader's finding, spiked
on git 2.56.1 with the machine's config kept out (the run notes keep
the scripts and their logs):

- A file moved into a directory at its old path and staged (`git mv f
  t; mkdir f; git mv t f/y`, the row `R  f -> f/y`), or a rename whose
  old path is now a directory holding a named new path (`a` renamed to
  `b`, a new `a/y`), commits by its new paths alone: the rename check
  asks for no other half a named path displaces, and the plan counts
  that half as displaced, a staged rename's old path being an entry git
  held. Before, the rename refusal asked for `f` and the directory
  refusal for `f`'s files, each stop sending the caller to the other,
  where `git commit --only -- f/y` exits 0 holding `D f` and `A f/y`
  (review round four narrowed the check, below).
- Every changed named path counts for the displacement, whatever its
  row's letters: round two counted an untracked path and an index `A`
  alone, so a rename's new path (`R  a -> f/y` beside `D  f`) and an
  intent-to-add path (` A f/y`, after `git add -N`) committed as planned
  and read back `also committed, not named: f`, exit 5. A tracked entry
  and a path under it are never both in git's index, so a changed path
  that collides with an entry git held is a new one, and no kind filter
  is needed: a submodule added where a tracked directory was (`git rm -r
  d`, then `git submodule add` at `d`; rows `A  d`, `D  d/x`), a
  directory on disk, commits by `git commit --only -- ':(literal)d'`
  holding `A d` and `D d/x` (a spike), so `d/x` is displaced too
  (review round four found the premise false for a removal and narrowed
  the displacement to a path with something on disk, below). The
  status read shows no copy row: `-c status.renames=true` overrides a
  repository's `copies` (a spike: a plain `git status` showed `C  a ->
  b`, the tool's read `M  a`, `A  b`), a copy's new path reading `A`.
- On an unborn `HEAD`, a named path with a row and nothing on disk is
  unchanged, read from the disk's kind read in place of the row's
  letters: an intent-to-add path then removed reads ` D`, not `AD`, and
  was planned as changed (git committed the other paths, and the
  read-back said `missing`, exit 5).
- Nothing to commit lists the named paths still staged under a `WARN`
  line, as the committed report lists the staged paths it left out: a
  change staged, then put back on disk (`MM`), printed no word of the
  staged change. The report's data is a record (`NothingToCommitData`),
  its JSON form with it.
- A path refused for its closing `/` or `/.` is a refusal of its own,
  `PathGivenAsDirectory`, printed as typed and saying the path names a
  directory: round two printed it from the root and said it is a
  directory, false for `a.txt/` over a file. The refusal of a removal
  staged with something at its path is `RemovalStagedPathOccupied`, a
  name that covers a link and a directory there too.
- The help, the README and `docs/agents/cli.md` give, after exit 5, the
  amend with the named paths alone, `git commit --amend --only -F FILE
  -- PATH...`, and `git commit --amend --only -F FILE` for the message
  alone (git-commit(1) of git 2.56.1, `--only`: "If this option is
  specified together with --amend, then no paths need to be specified,
  which can be used to amend the last commit without committing changes
  that have already been staged."). A
  bare `git commit --amend` took another staged path in (a spike), and a
  term in the committed message is amended out before a push, since the
  pre-push `scan` reads the messages of the commits about to leave. The
  path form also brought a path staged again after the commit back to
  the commit's content (the same spike: the stale `MM` entry gone, the
  other staged path still staged), so no `git restore --staged` step is
  given (review round four replaced both amends, below).
- The help, the README and `docs/agents/cli.md` name a displaced
  entry's removal as the one exception to "the named paths and nothing
  else", and as no difference.

What review round four changed, each from a reader's finding, spiked
on git 2.56.1 with the machine's config kept out (the run notes keep
the scripts and their logs):

- The rename check excuses an other half only when it is the old path,
  the named path is the rename's new path with a file or a link on disk
  there, and a named path with something on disk collides with the old
  path: the new path itself (`R  f -> f/y` by `f/y`; `R  d/x -> d` by
  `d`, which `git commit --only -- d` commits as `R100 d/x d`), or
  another named path (`R  a -> b` beside a new `a/y`, by `b` and `a/y`).
  Round three excused a half that any named path collided with, so
  three calls committed half a rename and exited 0 (on the round-three
  build): `git rm d/x; git mv a d`, then `commit a d/x`, committed `D a`
  and `D d/x` and left `d` staged; `R  d/x -> d`, then `commit d/x`,
  committed `D d/x` alone; `git mv a b` beside an `a/y` added then
  removed (`AD`), then `commit b a/y`, committed `A b` alone and left
  `D  a` staged. Each is now the rename refusal, exit 3.
- Only a changed named path with something on disk (a file, a link, or
  a submodule, the one directory a named path can be) displaces an
  entry: a removal stages nothing, so it takes nothing out of the index.
  Round three's premise, that a tracked entry and a path under it are
  never both entries git held, is false where the path's removal is
  staged: `heldEntries` counts a staged deletion's path, so a removed
  `d/x` collided with a newly staged `d`, and `d` was planned as
  displaced.
- The still-staged list subtracts the paths the commit holds, not the
  planned ones: a path a pre-commit hook staged into the commit (`git
  add extra` in the hook, the index left with `D  extra` after the
  commit) was listed under `committed:` and again as left out of the
  commit. It reads back as `also committed, not named` alone.
- After exit 5, the help, the README and `docs/agents/cli.md` give `git
  reset --soft HEAD~1` and a second run of `commit` with the paths
  meant, after a check that `HEAD`'s sha begins with the one the `FAIL`
  line prints, in place of round three's two amends. The path amend
  failed on a removed named path (`error: pathspec 'g' did not match any
  file(s) known to git`, exit 1), replaced an unchanged named path's
  staged content with the disk's, and kept a path the commit holds that
  was not named; both amends run the hooks again. The spikes: after a
  hook added `extra` to a commit of `a` and the removed `g`, the hook
  removed, the reset (exit 0) left `M  a`, `D  g`, the other staged `M
  s` and `?? extra`, and `commit a g` committed `M a`, `D g`, exit 0,
  `s` still staged with its content; after a commit-msg hook appended
  the attribution trailer, the hook removed, the reset and `commit a`
  committed the message alone; the reset kept an unchanged named path's
  staged content (`git show :a` read `two`); on a first commit `git
  reset --soft HEAD~1` exits 128 (`ambiguous argument 'HEAD~1'`), so the
  pages say a first commit is redone by hand. The message-only amend
  went with the path amend: the reset covers a message, and one recipe
  is given.
- A path given as `x/` and as `x/.` is refused once, under the first
  spelling: the plan keeps whether a path was given as a directory, a
  `Bool`, not the ending's text, which nothing read, so the two endings
  were two refusals of one path.
- The nothing-to-commit `WARN` line's reason is `with no change on disk
  to commit`, which reads for one path and for several, and names no
  `HEAD`, which an unborn branch lacks.

The refusals print in one order: the message's (not UTF-8 alone; else
empty, then each term hit by line), the operation in progress, then one
refusal per named path in the order given, a path named twice kept
once, the first of: absolute or climbing out of the checkout, given
with a closing `/` or `/.`, a removal staged with something at its
path, a directory, unmerged, one half of a rename, unknown.

Why a declined write is a report with exit 1 and not a stop line with
exit 3: the pre-checks passed, so git declining the write is about the
content or the checkout (a hook failed, or git refused: a held
`index.lock` exits 128), and git's output, which names the cause, is
what the session fixes from, which a report carries as an echoed block
where a stop line carries one line; GitHub's `Rejected` (exit 3)
refuses the call itself. Why the writes answer `GitFailure`,
whose one constructor a write can return is `GitUnavailable`: the Errors
law gives one failure sum per effect. Why the flag is `--message-file`:
a positional `FILE PATH...` would read a forgotten message's first path
as the message, `pr open`'s `--body` names only a message's body, where
the file holds the whole message, and git's own `--message` takes the
text. The flag is the sixteenth of `ModuleRulesTest`'s flag budget of
sixteen, so the next change that adds a flag retires or merges one. The
read-back's `diff-tree` takes no `--no-renames`: diff-tree finds a
rename only under `-M`, whatever `diff.renames` says (a spike), so
`--no-renames` there changed nothing a test could see (the build's one
clause whose inversion no test caught).

This entry also engages "A write's failure exits by its failure; every
differing field is named", whose Refused line refused the client's exit
5 for a write with no clear answer, since the exit table's 6 says
retry: here git exited 0 on the commit, so the write is known to have
landed and only its read-back failed, which is exit 5's meaning (check
by hand); a rerun makes no second commit of what landed: the paths kept
on disk read as unchanged, a removed path or a rename's old name is
refused as unknown, and nothing is written.

The reader template of `docs/agents/briefs.md` changed with it: every
run of the built binary carries `GIT_CONFIG_GLOBAL=/dev/null` and
`GIT_CONFIG_SYSTEM=/dev/null`, since `commit` is the first command that
writes through git and would otherwise commit under the machine's
identity, hooks and signing, its probe repository setting its own
identity; and the no-profile kind names `commit` beside `scan`, as a
read that runs on with no profile and writes in the probe repository
alone. Review round two made that identity's receipt one that can fail:
the probe repository's own config is set by `git config --local` calls,
since the built binary's git calls take no `-c` of the reader's, and
read back by `git config --show-origin --list --local`, which lists the
repository's file alone, each key from `file:.git/config`; review round
three corrected the reason given here, that an inline identity reads
back as `command line:`, which holds for a read without `--local` only
(a reader's spike: `--list --local` under an inline `-c` listed no
`user.*` key).

This entry engages "`--dry-run` and the printing interpreter are for what
posts to GitHub", whose Doubts said the first local write that is hard to
undo engages it: a local commit is undone by `git reset --soft HEAD~1`
while unpushed, the tool never pushes, and every pre-check reports
before any write, so `commit` has no `--dry-run`.

Refused: a positional message file (above); reusing `--body` (above);
`-m` with the checked text (the argument cap); undoing the stage when git
declines the commit (a third write for a state the session reruns from:
the staged paths are listed in the report); a status read limited to the
named paths (it shows a staged rename as an added path); a refusal for
an unstaged `mv` (git sees a deletion and an untracked file, no rename);
dropping the directory refusal for a tracked file or link a directory
now replaces (git exits 128 on a commit by path naming it, staged or
not: review round two's spike); counting the displacement by a row's
letters, or by the kind on disk (review round three: a rename's new
path, an intent-to-add path and a submodule displace too; review round
four counts a changed path only when something is on disk at it,
whatever its kind, since a removal displaces nothing); after exit 5,
an amend by the named paths, or by none (review round four: the path
amend fails on a removed path, replaces an unchanged path's staged
content and keeps a path not named, and the soft reset with a second
run covers a message too).

Doubts: a commit another session or person lands between this run's
commit and its `HEAD` read shows only as a read-back difference; a commit that signs
(`commit.gpgsign`) may wait on a pinentry with stdin closed, unchecked,
and the session that makes the first such commit records what it saw
here; an unstaged
`mv` named by its new path alone leaves its deletion unstaged with no
warning (the help says to name the old path too); the census row
`git-commit`'s cover also matches forms `commit` does not do (`--amend`,
the pathspec-less commit that ends a merge, a commit of staged hunks),
which read as covered until a close judges the row and splits it (the
Doubt of the entry "The close checklist's census item runs over every
session and the whole notes root, and a ticket carries a row's name and
counts, never a sample"); git may pair another session's staged deletion
with this run's staged addition of like content as a rename (a reader's
probe), so `commit` of the new path is refused naming the old one, and
following the stop commits the other deletion too; a session that meets
it asks whose the deletion is, and when it is not its own, commits the
new path by hand with `git commit --only -F FILE -- PATH`, which leaves
the deletion staged; a rename whose old path is now an empty directory
still sends the two stops to each other (`commit b` asks for `a`, and
`commit a b` refuses `a` as a directory with no file in it to name):
put a file in the empty directory and name it, or remove the empty
directory, then commit as the stop says; a term a commit-msg hook adds
comes back on every commit that hook runs for, the second run after
`git reset --soft HEAD~1` included (a spike: an amend with the hook in
place kept the trailer), and the hook's own text is the repository's
to change, so a session that meets it mends the hook before the second
run, or stops and asks whose the hook is.

## 2026-12-26: `pr update` merges a behind pull request's base only after showing what the base gained, and `watch` reports `behind` once per head

The issue #14 asked for a command that brings a behind pull request's
base into its branch, and the issue #28, which it overlaps, asked that
the agent first see what the base gained since the merge base. A
repository that requires an up-to-date branch puts every other open pull
request behind at each merge, and auto-merge then waits for an update no
one makes; the issue's receipts show sessions doing the update by hand
five, seven, ten and fifteen times in one sitting, once pushing a merge
that stopped on two conflicts and once refused as non-fast-forward
because the remote branch held GitHub's own update merge. The census row
`git-merge-resolve` (42 sessions) is an upper bound on the procedure,
since its pattern counts any `git merge`, `conflict` or `--ours`; the
issue's receipts carry the recurrence.

What was built:

- `watch` reads GitHub's merge state (`mergeStateStatus`, the vendor
  enum `MergeStateStatus`, eight values, `DRAFT` deprecated and kept)
  and reports a `behind` item when the state is `BEHIND` and the head
  read is not the head the last `behind` item was reported at (the mark
  `behindReportedHead` in `watch/<pr>.json`, which stays version 1, the
  field optional on read). The mark is per head, so a pull request that
  goes behind again after an update and a push is reported again; a
  merge-state baseline would have stayed `BEHIND` across the push and
  printed nothing, the design round's finding. `--wake decisions` wakes
  on it, and the item and a `CONFLICTING` one print `pr update N` next.
- `pr update [N...] [--dry-run]` (none given: the signed-in user's open
  pull requests) refuses a pull request not open first, then skips one
  whose merge state is not `BEHIND` or `DIRTY`, then, over the pull
  requests left, refuses before any write (a head in another
  repository, no worktree holding the head branch, a worktree with a
  tracked change or a merge in progress there), fetches the bases and
  heads by explicit refspecs, and then, per pull request in its own
  worktree: shows what the base gained (the commits `HEAD` lacks, the
  files the base changed marked when the branch, in `HEAD` or in
  `origin/<head>`'s commits `HEAD` lacks, changed them too or a
  `[repository] rule-paths` entry names them, the definitions the
  profile's `[repository] definitions` patterns find) and the local
  commits the push would send, saving the two tips and the `HEAD` it
  showed to `updates/<pr>.json` once every pull request's step has ended
  (the run's last writes, and only for a show whose head part the text
  printed); or, on a later call that reads the same tips and `HEAD`,
  merges the remote branch, then the base (`git merge --ff --commit
  --no-squash --no-edit`), reads the message of every commit the push
  would send for the private and attribution terms, and pushes (never
  forced, no tag, no submodule, the hooks run, its `--porcelain` line for
  the ref read back) through the push's own posting effect
  (`AgentSessionTools.Git.Push`).
  A conflict stops that pull request with its files named and no push.
  `--dry-run` runs the reads, the fetch and the pre-checks and makes no
  merge, no push and no state file, its report naming each merge and
  push it would make.

The null, refused with its receipts: `watch --wait` (no event for a
behind branch: `mergeable` reads `MERGEABLE` on one, #14's first
comment); `gh pr update-branch` (it updates on GitHub's side, shows
nothing first, refuses a conflict and leaves the local branch behind its
remote, its help and the non-fast-forward receipts); a hand fetch, merge
and push (the chain that reached the push with two conflicts). The state
file's null, a stateless `--shown <sha>` flag: refused, since one flag
cannot carry a tip per pull request and a caller that repeats a printed
line blindly repeats a flag as blindly as a bare call, while the state
file is the tree's own read before a write compared by equality (the
entry "`pulls/<pr>.json` holds the body verbatim; no hash").

What the design round changed (nine readers, 97 findings, 32
dispositions under the run notes): the pickup had read #14's comments
alone (`gh issue view N --comments` prints no body), and the body's asks
(several pull requests, the merge state as the gate, the pull request's
own worktree, the push, one line per pull request) entered the design;
the `behind` mark per head; the show's printed form cut on a line
boundary over every show of the run, each head part placed whole first
(the first whatever its size, review round two), then the tails, the
whole kept in the state file (review round one dropped the second place
a cut line named, the whole under `--json`, since a second call with
`--json` reads the saved tips and merges, so it shows nothing);
the show's exit 0 with its next line, never 4, so a loop that calls
again on 4 cannot merge what it never read; every refusal before the
fetch, a missing merge base after it an outcome of exit 1; exit 5 for a
read that fails after a write of the run (review round three narrowed
it to a merge, a push or a saved state file, below); `--ff` on both merges (a
reader's spike: under `merge.ff=only` a diverged merge exits 128);
`GIT_TERMINAL_PROMPT=0` on the fetch and the push, `--no-tags` on the
fetch; a
fork's pull request refused (`isCrossRepository`); the next lines through
`pullCommandNext`, so `--profile` rides them; the size limits met by
splits (`GitHub.Repository`, `GitHub.ApiPath`, `Git.Effect`,
`Git.Internal.Diff`, `Render.Stop.PullUpdate`, `Cli.Internal.PullCounts`,
`Console.AgentSessionTools.PullInput`), the wiring limit not raised.

The entries engaged: "UNKNOWN decides nothing in watch; the first known
read is news" (followed: `UNKNOWN` is never a `behind` item); "The watch
state is `watch/<pr>.json`, lists of records, version 1" (its refusal of
vendor-spelled JSON followed; the version kept, a field added and none
changed in meaning); "The pushed-branch check reads git without the
network" (its refusal was of the network in a pre-check the local refs
answer; here bringing the remote's tips and pushing are the command's
purpose, as asking GitHub is `checks`'s, and the `Git` header now says
the fetch reaches the remote, and `AgentSessionTools.Git.Push`'s the
push); "`--dry-run` and the printing
interpreter are for what posts to GitHub" (the push writes to GitHub
through git, so review round one gave it a posting effect of its own,
`GitPush` in `AgentSessionTools.Git.Push`, apart from `Git`'s reads and
local writes, with an interpreter for `--dry-run` that runs nothing, and
gave `pr update` the flag; the design round's reading, that the show is
the command's dry run, did not hold where a `HEAD` already holding both
tips was pushed with no show, the round's finding; the merges and the
saves under `--dry-run` are skipped by the command on its mode, since
the merge is a local write with no interpreter of its own, which the
`WriteMode` haddock now says; the push's `--porcelain` line for its
ref, read for its flag, is its read-back); "`commit` commits the named
paths alone, refuses what a commit by path cannot do, and reads the
commit back" (its Doubt on a term a commit-msg hook adds is met for
every commit a push sends: before each push the run reads the message
of each commit no `origin/*` ref holds, its merge commits, a hand-made
conflict merge and a local commit among them, for every profile's
terms and the built-in ones, a hit ending that pull request, exit 1);
"A branch
that adds a file whose name matches the profile's scratch patterns fails
`scan` and is refused by `pr open`" (its Doubt on a single-branch clone
met by the explicit refspecs, with a test; its refusal of raising the
wiring limit kept); "With no merge base `scan` says so on its verdict
line and names the fetch of a branch base" (`fetchBaseNext` reused, and
the outcome is `NoMergeBaseHere`, since `OpenRefusal` holds
`NoMergeBase`).

What the build leaves out of the ask, with the ground
(`docs/agents/process.md`, An issue's design, part 3): the wait inside
the command, since the `Updated` line's next command is `watch N
--wait`, whose `behind` item fires again on a new base move (what exists
does it); the shared order of pull requests across lanes, #64's ask,
and the refusal of an update out of that order, filed as #82 blocked by
#64, on a ground that is none of the three listed in part 3 of that
section: the left-out piece waits on another open issue's build, a case
the pages do not name; `watch`
printing what the base gained, since it prints `pr update N`, which
prints it (the null stands: no receipt shows an agent at a `behind`
item not running the printed line).

Refused: a merge-state baseline for the `behind` news (silent after an
update and a push); exit 4 for the show (a loop on 4 merges unread); the
stateless `--shown` flag (above); a refusal after the fetch (a refusal
comes before any write); raising the wiring limit; `splitDirectories`
for the `rule-paths` check (`a//b` splits as `["a", "b"]`, filepath
1.5.5.0's haddock, so the empty component is unseen; the check splits on
`/` by hand).

Doubts: a live `BEHIND` read is UNCHECKED (the field read `UNKNOWN` on a
merged pull request with no preview header; the enum's introspection
lists `BEHIND`), recorded at the first live run of `watch` or `pr
update` on a behind pull request; whether GitHub reports `BEHIND` rather
than `BLOCKED` while required checks are pending is UNCHECKED, and a
pull request it reports `BLOCKED` is skipped with its state named; the
schema's non-null `headRefName`, `isCrossRepository` and
`mergeStateStatus` rest on an introspection of `PullRequest`'s fields
(the run notes' receipt), the reference pages not fetched; an ssh
passphrase prompt is not covered by `GIT_TERMINAL_PROMPT=0`, and a fetch
or a push over ssh that asks for one waits on it; a definition the base
removed is not listed; after a criss-cross merge `git merge-base`
answers one of two bases, which the file lists use, while the commit
lists use ranges from `HEAD`; a caller that runs the printed `pr update
N` line without reading the show merges unread, which no form of the
gate prevents; a kill between a show's save and the print loses a show
that the next call then merges, the window being the render alone (the
saves come after every other step of the run, review round one's
ruling); a pull request retargeted at another base with its head
unmoved gets no second `behind` item, the mark being per head, and
whether GitHub reports `BEHIND` on a closed pull request is UNCHECKED
(`behindNews` reads no state); a commit held for a term stays in `HEAD`,
and since every later push checks it again it never leaves unmended;
the push's `--porcelain` line is git-push(1)'s OUTPUT form for the git
protocol, local or over ssh, and its form over https is UNCHECKED, read
at the close's live push; a failed save after another prints the report
with every show and exits 5, the saves made named, so a saved show was
always printed, the kill between the save and the print aside (above);
a remote head with no merge base with the base's tip has its files read
from `HEAD`'s merge base, a shape a case of `Pull.UpdateTest` pins (an
orphan commit as `origin/<head>`); an `origin/*` ref this checkout has
not fetched lately holds fewer commits than GitHub's branch, so a
commit GitHub already holds there can hold the push, the next fetch of
that branch clearing it.

Review round two (its dispositions under the run notes) changed the
behaviour, each change seen red first: a save that fails answers with
the report, printed before its stop line; the files the branch changed
are read from each side's own merge base with the base's tip, so a base
file GitHub's update merge on `origin/<head>` brought in is never marked
"changed on both sides"; the first show's head part is placed whole
whatever its size, so a pull request shown alone is always saved and
can merge on the next call, where round one's cut left such a show out
on every call; under `--dry-run`, which saves nothing, a cut line names
the dry run's `--json` in place of the state file; the push is `git push
--porcelain --no-follow-tags`, its line for the ref read for its flag (a
missing line or another flag a refused push), so no tag the shows never
named is pushed under a `push.followTags` setting; the terms are read
in every commit the push would send (`HEAD --not origin/<head>
origin/<base>`, read whole), before every push, merges or not, in place
of round one's read of the run's own merge commits, which missed a
local commit and a hand-made conflict merge; a merge that only
fast-forwards `HEAD` to `origin/<head>` is up to date with no push (the
Errors law's unchanged write), and the dry run, which reads whether the
merges would only fast-forward `HEAD` to `origin/<head>`, lists the
base's merge only when neither `HEAD` nor the remote
head holds the base's tip (round one's Doubt on that list closed); a
worktree git lists whose directory is gone, a locked one included, is
the `NoWorktree` refusal. The push effect answers a failure sum of its
own, `GitPushFailure`, as the Errors law's one sum per effect asks.
Splits by topic met the size limit, never a cut of text: what git
answered a write (`Git.Internal.Answer`, from `Git.Internal.Output`),
the update's text (`Pull.Update.Render`, from `Pull.Render`), its help
(`Cli.Internal.PullUpdate`, from `Cli.Pull`) and its read of what the
base gained (`Pull.Internal.ReadGained`, from `Pull.Update`). A practice
line of `AGENTS.md` changed with them: an effect's operations and its
real interpreter may sit in two modules when the size limit asks it,
the interpreter's module re-exporting the operations, as `Git.Effect`
and `Git` do, since the effect line's "one module" was false of `Git`
once the first build split it for size.

Review round one's reading of `Console.AgentSessionTools.PullInput`: it
builds the `pr` commands' inputs from values the wiring read and runs
no IO, a helper beside `Console.AgentSessionTools.Setup`, not a second
wiring module of the group, so the wiring limit binds
`Console.AgentSessionTools.Command.Pull` alone and the law line "one
wiring module per command group" stands as written. Review round three
moved `pr body N --current`'s input there too (`currentInput`), since it
carries the state dir beside the repository and the number, the
module's own rule for what it holds; that move, and no import form,
keeps the wiring module under its limit, the second, qualified import
round two had used for one field gone.

Review round three (its dispositions under the run notes) changed the
behaviour, each change seen red first. Exit 5 follows a merge, a push or
a saved state file alone: a failure after the fetch alone, which moves
the remote-tracking refs and `FETCH_HEAD` and nothing of the user's,
exits as its failure does (6 for git, `doctor` next), its stop line the
failure's own. This engages "A write's failure exits by its failure;
every differing field is named", whose Refused line refused exit 5 for
a write with no clear answer, the exit table's 6 saying retry: here 5
follows writes git took or the disk holds, which the next call reads
(the saved show, a moved `HEAD`), so the hand check comes first, while
after the fetch alone the retry is safe, the next call fetching again;
a dry run, which merges, pushes and saves nothing, never exits 5. The
held-term line names no amend: it names each commit holding a term and
the term, to be reworded by hand, only commits no `origin/*` ref holds
being named, so the rewording rewrites nothing pushed. This engages the
entry "`commit` commits the named paths alone, refuses what a commit by
path cannot do, and reads the commit back": its Refused line refused an
amend as the way out after a commit's bad message, and its Doubts
record that an amend with a commit-msg hook in place kept the hook's
term; a reader's spike found a bare `git commit --amend` under the
harness's `GIT_EDITOR=true` keeping the message as it was, so the line
names the rewording and says a hook's term comes back until the hook is
mended. A failed save's report opens `FAIL`, naming the save that
failed and the saves not tried (`UnsavedReport`, its `--json` form a
golden), and the cut line of a show not saved names no state file. The
show's local commits are read whole (`git log HEAD --not
--remotes=origin`), never by first parent, so a side branch merged
locally is shown before the push sends it. The push passes
`--no-recurse-submodules` over a `push.recurseSubmodules` setting,
which would push submodule commits no show named (a reader's spike).
The term check reads the commits no `origin/*` ref holds (`HEAD --not
--remotes=origin`), in place of round two's `HEAD --not origin/<head>
origin/<base>`, so a commit already on another GitHub branch, which no
rewording may touch, is never held. The dry run's merges and push are a
pure decision (`dryRunPlan` in `Pull.Internal.Update`, beside
`heldCommits`); the dry run reads two ancestries a real run does not
(whether `HEAD` is an ancestor of `origin/<head>`, whether
`origin/<head>` holds the base's tip), round two's ruling on its plan,
so its report names no push the real run would not make. The refusal
types moved by topic to `Pull.Update.Refusal`, re-exported by
`Pull.Update.Types`, which the failed save's report took past the size
limit.

Two practice lines of `AGENTS.md` record the splits for size: a group
may keep its exit lists and request counts in a `Cli.Internal.*` counts
module the spec module re-exports (`Cli.Internal.PullCounts`, the
Modules law's derive line and the command artifact line), and a
command's help text in a `Cli.Internal.*` module
(`Cli.Internal.PullUpdate`, the command artifact line), since
`Cli/Pull.hs` passed the size limit with `pr update`'s help and the ties'
lists, and a split by topic, never a cut of text, met it.

## 2026-12-26: A reader names its repository by `-C`, a lane mends a red its edit raised on an older line, the design round fills every slot and keeps its reviewed text, a split that waits on another issue is a fourth ground, a second issue an issue session's text covers is an overlap claimed by no rule, its shared need built as the first issue's own ask, the handoff commits through `commit`, and the merge law runs through `pr update`

This entry records the pages' lessons from two runs of the owner's own
sessions: the issue-39 run (pull request 79) and the issue-14 run (pull
request 87). The readers of this pass, the third pass over the pages,
read those two merged changes. Two earlier runs are named below by
their issues too: the issue-32 run (pull request 41), whose lessons are
the entry "The re-pass's rows and cap, the readability grain, one brief
file per lane, the session's lane duties and the context floor land on
the pages, from the first issue run" (named below as the issue-32
run's entry), and the issue-42 run (pull request 57), whose lessons
are the entry "A
second run on the owner's word, a hold on the owner's word, a session
with no context figure, a lane's red on its own line, a row per
disposition, generated briefs, the edit rule bound to the tree, the
adversarial fallbacks in the template, the body's coherence read, the
sweep line's number, a census verdict kept and the decisions reader's
bound land on the pages, from the second issue run" (named below as
the issue-42 run's entry; landed by pull request 60, the change of the
second pass, which reviewed the issue-42 run's merged change; that
change wrote the entry). The page
changes, one bullet each below, land on `docs/agents/briefs.md`,
`docs/agents/process.md` and `AGENTS.md`, with this entry. The change
closes issues #76 (the handoff through `commit`), #78 (a reader's `-C`
rule, and a lane's mend of a red on an older line) and #85 (the
fallback probes of a read that asks GitHub first, the law pass row's
copy, and the probes that need the placeholder login), three page
changes those runs filed. The null, do nothing, was argued and
refuted: the three issues would stay open for the owner's own
sessions' queue, and the runs' `friction.md` files (the friction list
item of the Words list of `AGENTS.md`) would stay records, where a page
gap left for a later session costs that session the readers' pass
again. Where the pages already say what the runs missed, the change
adds a pointer where the sessions write, a rule in one row, or
nothing: the readings table's four tracker items get a pointer in the
body's section 5 cell; the TODO age's anchor is a rule added to the
readings table's row for it, and that cell points at the row; the
per-lane push and
the handoff-message commit for a session with no remaining-context
figure, and the census's kept candidates as one sentence, get no line,
each refused below for its own reason.

`docs/agents/briefs.md`:

- Every git call a reader makes names its repository by `git -C` with
  the absolute path, the copy's or a probe repository's, never by the
  shell's working directory; the detach step runs on the copy by its
  `-C`, a printed `git` line with no `-C` gains `-C <the copy's path>`,
  and the git-config reason bullet carries the reason. Reason: a `cd`
  that fails outside an `&&` chain leaves the next git command in the
  shell's directory, which can be the real checkout, where no isolation
  setting reaches; one round-one reader of the issue-39 run detached the
  real checkout's HEAD by a step that named no directory, and one
  design-round reader of the issue-14 run fetched into it. This engages
  the issue-32 run's entry, whose reader template ran a printed `git` line
  "from the copy's root when it has no `-C`": the root is reached by a
  `cd`, and the `-C` form reaches it without one. `git -C <the copy's
  path> init -q` for the copy's first call was spiked by the session on
  git 2.49.0: `git -C <a new directory> init -q` exited 0 and made the
  repository there, and `git -C <that directory> rev-parse
  --show-toplevel` printed it, a reader's spike agreeing. Closes the
  first half of #78.
- The builder template's Gate line classes a red of a compile-time
  check or lint (a warning as error, hpack's `.cabal` check) whose
  message names a thing the lane's diff added or changed (a name, a
  module or a file), in any file, as the lane's to mend (a warning an
  added import raises on an older line; `-Werror=ambiguous-fields` on
  a record update the lane never touched, after its edit of the
  record; the `.cabal` check naming a module the lane added), once
  per dispatch as any mend. The stop list now reads: a test the lane
  neither wrote nor changed, failing when run (a run-time red); a
  check whose message names nothing of the lane's; a red naming a
  thing of the lane's beside one not the lane's, in one check's
  message or across its checks (a mixed red stays a stop, since a red
  is the lane's to mend only when every failing check fits a mend
  case). The Gate line's reason bullet carries the case with the link
  the template states, that the check's message names a thing the
  lane's diff added or changed. Reason: the message ties the red to
  the lane's edit, read beside that diff, which is the one receipt the
  mend rests on; the untouched tree's build (the BLOCKED line's,
  `cabal build all --enable-tests`) is no receipt for it, since the
  dev loop's build runs without `-Werror`, so an older line that
  warned before the edit built green there (the first round's C29
  ruled so, and the third round's fix had rested the mend on that
  build, which the fourth round found); a run-time red of a test the
  lane neither wrote nor changed has no receipt tying it to the edit,
  so it stays a stop; two runs mended such a red and their sessions
  ratified the mend, the issue-42 run under the Gate line's earlier
  words and the issue-39 run under the rewrite of pull request 60,
  merged before that run began, so a stop the page made was waived
  twice. This widens the red-on-its-own-line class of the issue-42
  run's entry (pull request 60), which rewrote the Gate line and put
  "the red's place decides" in its reason bullet, where it stays, the
  place now read through the check's message: the class changes, the
  reason's words stand. It engages that entry's refusal of "a lane
  mending any red within one dispatch (a red elsewhere is a defect
  the lane was not briefed for" (the refusal's parenthesis goes on to
  a second red and a mend's own red, which stay stops here): the
  refusal's reason holds where the lane's diff is not in the cause,
  and a red the lane's edit caused is inside its brief. It keeps that
  entry's ruling that a red naming a line of the lane's beside one
  not the lane's stays a stop: the mixed red is in the stop list by
  that ruling's words. Closes the second half of #78.
- The design-round arm fills every slot of a design-round brief, each
  value naming the clause or sentence it replaces by its first words
  and giving the whole replacement. Two Seed sentences, the
  readability one and the one for the reader of a row the table gives
  no reader of its own, are replaced together by the one sentence
  `none: a design round starts no readability reader and no reader of
  a row the table gives no reader of its own`; the `none` values of
  the diff slot, the builder's report and the settled-decisions slot
  each replace their slot and the fixed words after it, which are
  dropped, the fixed words before a slot standing; the adversarial Scope's
  fallback text is dropped, with `no read: the change is not built
  yet, so no fallback probe runs` in its place; the Findings line's
  clause on the fallback probes reads `the copy for a help read is no
  spike`; the Stop sentence reads `Stop at two consecutive tool
  failures, or at any experiment beyond the one spike per finding and
  the copy for a help read, and report.`, the clause of that sentence
  on a fallback run's expected exit dropped with it; the READ-ONLY line stands, its
  fallback-probe-repository clause reading `a fallback probe
  repository: none in a design round` and its `pr open` sentence's
  pointer at the fallback text reading `in the copy (none in a design
  round: no fallback shape)`; the decisions reader's "the places the
  change touches" reads `the places the decision text names`; and
  the coherence reader's Scope reads the decision text against the
  pages, for a contradiction and for a list written out twice,
  against the one-home law line. Reason: the issue-14 run's
  design-round briefs carried the two Seed slots unfilled, the arm
  naming no value for them; the arm's "each slot still filled" holds
  only with every value named, and a value that names a clause as a
  sentence, or leaves the fixed words around a `none` standing, leaves
  the filled brief unparsed (this change's own review rounds found
  both); the copy a design-round reader may still build would have
  been, under a Stop sentence that allowed no probe copy, an
  experiment beyond its brief; and a coherence reader given pages and
  a text with no reading of one against the other has no task.
  This engages the entry "An issue session triages by a stated rule,
  its decision text is the design, and a feature issue's design round
  runs before the build", which made the arm: the arm's values stand,
  and these are added; and the entry "One home per enumerated list,
  the page budget per page, and the law pass by the Read-first table",
  which derived the round's law readers: that derivation stands, the
  Law slot's documents unchanged.
- The design-round arm's READ-ONLY clause: a design-round reader may
  build the binary at REVIEWED from the copy and read a help there,
  and a spike that runs it with a write runs under the line's own
  recipe, the profile copy and `doctor` first, which are that spike's
  own stage; the arm's Stop sentence counts the copy for such a spike
  among what it allows. Reason: a design-round reader's build can
  write as any reader's can, so the receipt the READ-ONLY line asks
  for is owed there too; under a Stop sentence that allowed the copy
  for a help read alone, the recipe's build, profile copy and `doctor`
  run read as the experiment the sentence forbids (the fourth round's
  readers), where the Scope's one spike per finding counts a probe
  repository, a mechanism's stage, as no second experiment.
- The slot `<your dir>` is written on one line at every place (a wrap
  had split it as `<your` and `dir>` at three places), and so is every
  slot or placeholder name a generator replaces as one token
  (`<run notes>` at its four places, and the placeholders this change
  adds), while a descriptive slot is replaced whole and its value of
  several lines wraps as text does; the reader preface names the
  placeholders the reader fills from its own reads, `<the example base
  branch>` where a quoted fallback recipe names it, `<the copy's path>`,
  `<the probe repository's path>`, `<the base hash>` in the provenance
  command, and `<its path>` and `<the run>` in a `cd` chain, where the
  `<the reviewed hash>`, `<base branch>` and `<the base hash>` of the
  first line's commands
  are the session's, so the session's read of a filled brief takes
  those placeholders as the reader's to fill, not as a misfill; the
  builder preface names `<n>`, `<each new file>`, `<file>` and
  `<paths>` as the lane's. Reason: a generator's whole-slot replace
  misses a wrapped name, and two runs' briefs carried the wrapped form
  unfilled; the read of every generated file before the dispatch,
  which the issue-42 run's entry set, had no list of the placeholders
  a reader fills; the provenance placeholder was `<base>`, the name of
  the session's slot in the diff command, so one whole-slot replace
  filled both, and it is `<the base hash>` now, which the BASE slot of
  the first line takes too, so the two slots carry one value, and the
  diff command beside it names it, where it named `<base>`; and the
  first line's REVIEWED slot, which the merge-base, archive and diff
  commands repeat, was `<hash>` with BASE's, one name for two values,
  and is `<the reviewed hash>` now. The preface teaches `<the run>` as
  the command line of a run of the built binary, with its settings,
  and gives the reader's base-branch placeholder its own name,
  `<the example base branch>`, at the no-merge-base shape's three
  places, with one value, the example profile's `default-base`,
  `master`, whatever the session's base is, since the reader runs
  under `--profile example` and the tool takes its merge base against
  `origin/<default-base>`; the first line's `<base branch>` is then
  the session's alone, so a generator's whole-token fill of either
  name fills one owner's places (a draft of this change kept one name
  for both, where a session whose base is not `master` could fill
  neither whole: the fourth round's readers).
  `<the probe repository's path>` is this change's own placeholder,
  since the `-C` rule needs a name for a probe repository's path where
  the template had none.
- The logs with no step word are named:
  `receipts/<round>-<lane>-red-first-<n>.log` per bug fix,
  `receipts/<round>-<lane>-flip-<n>.log` per decision clause flipped,
  and `receipts/<round>-<lane>-build-untouched.log` for the BLOCKED
  line's build, with their build-lane forms, which drop the `<round>-`
  part, the first two taking
  `-resumed` for a resumed lane and the third none, since a resumed
  lane makes no untouched build; the READ-ONLY line's gh list gains
  `gh pr view`; and the Commits reason bullet teaches the census row
  it names. Reason: the pre-fix red, the flips and the untouched build
  had no step word, and the untouched tree's log collided with the
  post-edit build log under one name (the name this change's own run's
  lane took); a lane with two bug fixes had one red-first log for
  both; `gh pr view` was a read this change's own run's briefs added
  by hand; "census row" was a
  coinage with no teaching.
- The git-config reason bullet resolves its two sentences on the
  excludes file: the built binary's runs carry the two git variables
  (`GIT_CONFIG_GLOBAL` and `GIT_CONFIG_SYSTEM`, each `/dev/null`) and
  no excludes override, and the default excludes file the two variables
  leave in force is `$XDG_CONFIG_HOME/git/ignore` under the reader's
  scratch `XDG_CONFIG_HOME`, a file the reader never makes, so a
  `commit` probe reads no excludes file of the machine's (one reader's
  spike: `!! a.patch` under an XDG dir holding `git/ignore`, `?? a.patch`
  under an empty one). Reason: the bullet said the two variables leave
  the default excludes file in force and that the binary's runs carry
  the two variables alone, and a reader of this pass read the two as a
  gap. This engages the entry "`commit` commits the named paths alone,
  refuses what a commit by path cannot do, and reads the commit back",
  whose reader-template change put the two variables on the binary's
  runs.
- The findings form quotes its provenance read in a report without the
  checkout's path, `git show <the base hash>:<file> | grep -F`, and the
  Nothing-internal bullet of Every brief, with both templates' lines,
  says a git command a report quotes drops its `-C <path>`. Reason: the
  path is a private path the line bars, and eleven reports of one run
  carried it. This engages the entry "A session of either queue claims
  an issue the same way, the close checklist reads without the tracker,
  and the briefs have a page", which made the reader template's
  findings form.
- Every brief gains the agent item: a brief assumes an agent with a
  shell and the file-editing tools, since its first lines run `md5sum`
  and `git -C` reads, a decisions reader's extract runs through the
  shell, and a builder's edits go through the tools; the session's pick
  of the agent kind at dispatch, as it picks the model, goes to the row
  `a lane` of the session process. Reason: the issue-39 run's readers
  ran as the harness's subagents after the harness's read-only agent
  kind could not run a brief. The pick is a session duty, so it lives
  on the process page. The issue-32 run's entry refused the session's
  duties around a lane on the briefs page; placing the pick's duty on
  the process page's row, and not on the briefs page, engages that
  refusal: the item on the briefs page says what a brief assumes, a
  fact about the brief, and the duty is the lane row's.
  The entry "A review's readers run on a model other than the builder's"
  is not crossed: the kind is the agent's tools, not its model, and the
  session sets both at dispatch.
- The snapshot sentence says the archive command is the session's, run
  once before the dispatch and never by a reader. Reason: one reader
  re-ran it over the shared snapshot, which every reader of the round
  reads. This engages the entry "A session of either queue claims an
  issue the same way, the close checklist reads without the tracker, and
  the briefs have a page", which made the reader template's snapshot
  sentence.
- The adversarial Scope's fallback text, the template's own words, says
  a read whose first call is GitHub's (a pull request read before any
  git work, as `pr update`'s is) cannot run live, without a token,
  the kinds that come after that call (no merge base, a shallow
  clone, no `[scratch]` table), so the reader reads those kinds in the
  suite's fakes and the command's tests, the methods line naming the
  cases and a kind no case reaches reported as a coverage gap, while
  its no-profile kind runs live by the template's recipe, since the
  wiring reads the profile before the token and before any request and
  stops there with a profile error, exit 2; the Scope slot, which the
  session fills,
  holds for such a read the words `no profile live, the other kinds in
  the fakes` and no teaching; the adversarial row of the review table
  says the same in one clause. The text also says the `pr open` probe
  is the one probe that needs the placeholder login (it reads a token
  before any pre-check, and the tool runs gh without the token
  variables, so the stored login is the one read), in the copy and in
  a no-merge-base or shallow shape alike, and that it runs on a
  detached HEAD in every shape, by the detach step the template gives
  once, since on a branch `pr open` lists the branch's open pull
  requests before its plan, where on a detached HEAD the listing call
  is not made and the merge-base and scratch checks still report;
  every other read of the forge is read in the fakes. The template's
  copy of the law pass row carries the row's tail too (the entries
  whose titles name the places the change touches; the finding a
  reason, not a block), word for word with its home. Reason: the
  issue-14 run's adversarial readers found the fallback probes stopping
  at GitHub's first call for `pr update`, so a probe there would report
  a kind as run that never fired, where the no-profile kind never
  reaches that call (`pr update`'s wiring runs `located`, the profile
  read, before `gitHubClient`, the token read, in
  `Console.AgentSessionTools.Setup`); #85 asked three things, the
  read-in-the-fakes value, the copy equal to its home, and which probes
  need the placeholder login, and each is met above, the first narrowed
  to the kinds the forge's call gates; the sentences are the
  template's duty, since a brief is filled from the template. This
  extends the fallback row the entry "With no merge base `scan` says so
  on its verdict line and names the fetch of a branch base" added, and
  keeps the issue-42 run's entry's refusal of a live probe of the
  forge's kinds: the `pr open` probe stands outside that refusal, since
  its detached-HEAD receipt shows nothing sent. Closes #85.
- The two restatements of the coherence row on the page are now one
  copy and one pointer: the Scope slot's copy is the row's words,
  verbatim to the row's end, with its pointer, and the design-round
  arm's Law slot names the pages the row names and points at the row.
  Reason: a template copy unequal to its home is the coherence row's
  own finding, by the one-home entry named above, whose first exception
  wants a verbatim copy with a pointer where a slot must carry its
  home's text.
- The builder template's Spikes line lets a fix lane run one spike of a
  ruling's premise it doubts while it drafts its list of fixes, named in
  the list's `Questions` section with its receipt, and keeps any other
  experiment beyond the line a stop; its reason bullet says why. Reason:
  the two-phase list is where a premise doubt reaches the session before
  any edit, and the `Questions` section is where the session rules on
  it; the issue-39 run's round-two lane ran two such spikes, the session
  accepted them after the fact, and the page's line made them a stop.
  This engages the Spikes reason of the entry "A session of either queue
  claims an issue the same way, the close checklist reads without the
  tracker, and the briefs have a page", that an experiment the session
  did not ask for is a decision the lane took: a fix lane's one spike
  of a ruling's premise reaches the session as a question before any
  edit, so the lane decides nothing by it.

`docs/agents/process.md`:

- An issue's design, part 3, gains a fourth ground: a part of the ask
  whose build needs another open issue's build first (a part that needs
  a command another open issue builds: the issue-14 run filed #82 so,
  blocked by #64) is left out as a split filed `blocked by #M`, the
  decision text naming the issue it waits on; and the design round
  paragraph says a split filed by the round's rulings is a re-scope the
  round made, so the decision text's `rd:` line, in the design round
  paragraph and in part 3, takes the value the page already had for a
  re-scope, `rd: re-scoped, amended` (the value is unchanged; what
  changes is that a split counts as a re-scope, since a ruling that
  files a split changes the text, as any re-scope the round makes
  does, which is what `amended` records). Reason: the
  issue-14 run filed #82 on none of the three grounds and named the gap
  in its entry. This engages the
  entry "A session re-scopes or cancels an issue itself; the release
  machinery goes; the previous entry's source is named", which set the
  three grounds.
- The two queues gain no claim rule for a second issue. The readings
  table's overlap row gains one sentence: a second open issue whose
  ask, whole or in part, the decision text comes to cover is not
  claimed; the text names it as an overlap, `#M` beside the session's
  own `#N` in the issue item of part 2, with the part of `#M`'s ask
  the build covers, which the body's section 4 quotes, so the merged
  pull request names `#M`; `#M`'s state in the pick's file decides the
  rule: with `#M` unassigned and not labelled `handed-off`, the need
  the two asks share is built as the first issue's own ask, and what
  the build covers of `#M`'s ask beyond that need is a widening (part
  3); with `#M` assigned or labelled `handed-off`, a build under way,
  the part that needs the shared thing is the fourth ground's, a split
  filed `blocked by #M`; the second issue is left to its own session,
  which judges `#M` by part 3's first ground, reading the tree (what
  exists already does it: after the first issue's merge the tree
  holds the shared need); and no `Closes #M` is written. Reason: the
  issue-14 run claimed #28 as its second issue
  with no page line, the body of pull request 87 saying `Closes #28`;
  this change's first draft wrote a claim rule for a second issue,
  and its two review rounds showed what such a rule would need (a
  handoff whose comment names another issue's branch and a successor
  that reads it, a lost recheck's outcome, a partly covered ask, a
  cancel of the first issue, the merge of a second decision text: one
  HIGH and a dozen MED findings per round), where the widening the
  page already has covers the need with no new rule once the first
  issue's pull request has merged, and before that merge no read
  shows the overlap to a session that picks `#M` (a draft of this
  change had that session find the merged pull request that names
  `#M`, which no read the pages give it finds: the pick reads bodies,
  part 2 reads a body and its comments, and a body's `#M` reaches the
  issue as a timeline cross-reference alone, a reader's spike of the
  fourth round), a gap the Doubts below name with its cost; this
  pass's audit of that run, under the
  reviewing session's run notes, records its claim of #28 as the
  divergence it was. The refusals of the entry "A session of either
  queue claims an issue the same way, the close checklist reads
  without the tracker, and the briefs have a page" of a free branch
  name in the handoff comment and of an issue comment as the
  handoff's filter, and its Doubt that a handed-off issue's branch is
  not lost, stand uncrossed, since the handoff comment keeps naming
  the issue's own branch; and the Process law's "at pickup" now names
  the queues whose overlapping issues are claimed, a ticket and a
  change with neither (the bullet under `AGENTS.md` below), so an
  issue session's second issue is outside it.
- Part 2's ask item reads the ask from the body (the pick's own file,
  which holds the bodies, or `gh issue view N --json body` for an issue
  the session was given, which runs no pick) and from the issue's
  comments, read apart. Reason: `gh issue view N --comments`, the
  command a session reaches for, prints the comments alone in a shell
  with no terminal (two readers' spikes of this pass: with
  `--comments`, seven lines, the one comment; without it, twenty-one
  lines, the body among them), and the issue-14 run designed from the
  comments with the body unread until its design round said so. This
  engages the entry "An issue session triages by a stated rule, its
  decision text is the design, and a feature issue's design round runs
  before the build", which set part 2's ask item.
- The design round paragraph is the one home of the decision text's
  series: the pinned text is never rewritten; a text no brief has
  pinned yet (a design narrowed before its round) is amended in place,
  since no lane has read it; the round's result is the next free file,
  `decision-text-2.md` after a pinned first file, the whole decision
  text as amended, or, for a round ruled `unchanged`, a copy of the
  pinned text with the `rd:` line alone changed; every later amendment
  of any decision text between lanes (a question a build lane floated,
  once ruled; a review round's ruling that changes the text) is the
  next free number, each file the whole text as amended and never a
  delta, so a successor adopts the last file alone, written as
  `decision-text.md` under its own run notes; the `rd:` line is in the
  series' last file; each lane's brief pins the file it was given; the
  body's section 4 cell names the last file of the series as what it
  holds; and the subsection "A lane the session restarts", step 1,
  names the series' next free number in the place of its fixed
  `decision-text-2.md`. Reason: a text rewritten in
  place under several
  md5s leaves the record unable to say what each lane was told; the
  issue-39 run's pre-round text is unrecoverable, the issue-14 run's
  one path carried six md5s, and that run kept its reviewed text as a
  renamed copy, `decision-text-as-reviewed-rd.md`, a form the series
  supersedes. This change's own run wrote its second and third files
  before the rule, as deltas (the second adds one clause, withdrawn by
  the first round's C1; the third holds the rounds' rulings on the
  first file's clauses), which its pull request body's Notes say; the
  first file is read with the third's rulings, and the second's clause
  does not count. This changes the design round
  paragraph's "amends the
  decision text before the build starts", which came with the entry
  "An issue session triages by a stated rule, its decision text is the
  design, and a feature issue's design round runs before the build":
  the amendment stands, and it goes to the next file. It takes up the
  Doubt of the issue-42 run's entry that left "a decision text
  rewritten in place after a brief pinned it, the lane ended" for a
  later pass, and extends the restart subsection's rule, written for a
  live lane's text, to a text between lanes.
- The pull request body's section 5 cell points at the readings table's
  four tracker items, each written `no tracker` for an issue session,
  and at the TODO age's anchor, a rule this change adds to the readings
  table's row for the Debt item's TODO age: the previous sweep run's
  merge, or `none yet` when no sweep run has merged. Reason: four runs
  in a row left the four unnamed and the age unjudged, the readings
  table's rows unread at the body's writing. The cell points and copies
  no item, and the anchor's case lives in the row, as the one-home law
  line of the entry "One home per enumerated list, the page budget per
  page, and the law pass by the Read-first table" says. The row came
  with the entry "A session of either queue claims an issue the same
  way, the close checklist reads without the tracker, and the briefs
  have a page", whose "the previous sweep run" stands, its merge now
  named as the anchor and the case of no sweep run given a value.
- The matrix's re-pass column, the readability row: a re-pass over a
  delta of more than ten pages and helps (a help: a command's `--help`
  text, which the readability row reads as a changed file; the ten
  counts pages and helps together) runs one reader per group a reader
  can read whole in a sweep run and the pair per group in a ticket run,
  as round one's grain, the groups named in the body's cell (section
  2, the review table). Reason: the issue-14 run's rounds two and three
  grouped so, with no column to
  say it. This engages the readability grain of the issue-32 run's
  entry and its Doubt on the grain.
- The handoff's commit, and a lane's diff the session commits, go
  through the tool's own `commit` where the installed tool has it (the
  read: `agent-session-tools commit --help` exits 0), the hand recipe
  standing where it lacks it (`git add` of each new file first, as the
  handoff's spike shows, then `git commit -F <file> -- <paths>`, the
  one hand form, in the law and in the handoff), and the empty commit
  stays git's, since `commit` has no empty form; the Git and gates
  law's pathspec bullet names the command and the hand form, the
  handoff and the builder template's Commits line pointing at it; the
  cli page's `commit` bullet is the one home of what `commit` stages,
  refuses and reads back (a command's writes and messages are the cli
  page's, by the Read-first table), the pathspec bullet, the handoff
  and the Commits line pointing at it, the handoff naming beside its
  pointer only the new path `commit` stages, the Commits line naming
  the message file under `receipts/` and the `--help` read; the Words
  list's durable homes item is the one home of a commit message's
  rules (the subject bullet of the Git and gates law for the subject,
  the nothing-internal bullet of the Output law, which binds a commit
  message as it binds every text, and the cli page's `commit` bullet
  for the terms a message may not carry), the fixed texts table's
  opening pointing at it and listing nothing, since the help holds no
  subject rule and a list written twice drifted (the fourth round
  found the two copies unequal); the law's two
  bullets on a commit are named by their own words, the pathspec
  bullet and the subject bullet, at every pointer, since "the commit
  bullet" named either. Reason: the hand recipe is the procedure the
  census row `git-commit` counts (a row of the procedure table: the
  Words list of `AGENTS.md`, The census), which `commit` now covers,
  so a session that types it by hand types the procedure the command
  exists to retire; the issue-39 run, which built `commit`, committed
  its lanes' diffs by the hand recipe, the JUDGMENT finding of its
  review that filed #76; a hand form with no message flag commits
  nothing under this harness's `GIT_EDITOR=true` (a reader's spike of
  this pass: `Aborting commit due to empty commit message.`, exit 1).
  This replaces the handoff recipe the entry "A session of either queue
  claims an issue the same way, the close checklist reads without the
  tracker, and the briefs have a page" set and the issue-32 run's entry
  rewrote. Closes #76.
- The session process's row `a lane`: a slip of the edit rule that a
  lane's ledger names (a line of the tree edited with `sed` or a
  script) is re-made by the session with the edit tools, the slipped
  lines reverted and made again before the session's commit of a fix
  lane's diff; for a build lane, which committed its own, the session
  re-makes them and commits where the re-made text differs from the
  committed text, else records the slip alone; the slip and what the
  re-make found are named in the body's Notes. Reason: the issue-14
  run's round-three lane edited two comment lines with `sed`, the
  session read the diff and committed them, and no page line said what
  to do; the Git and gates law of `AGENTS.md` (the edit tools, never
  sed or a script) stands and binds the tree, so the session makes the
  edit the tools would have checked, and a read of the diff is no such
  check; a re-make that lands the committed bytes again has nothing to
  commit (two readers' spikes: a committed line reverted and written
  again to the same bytes left `git status --short` empty, and `git
  commit -m remake -- f.txt` printed `nothing to commit, working tree
  clean`, exit 1; `commit`'s help says nothing is written when every
  named path is unchanged), so the follow-up commit is made where the
  text differs and the record alone where it does not; a lane's ledger
  arrives with its final report, after the lane has returned, so no
  clause stops a running lane on a second slip. The duty is the
  session's, so it lives on the process page, as the issue-32 run's
  entry's refusal of a session's lane duties on the briefs page has
  it; the issue-42 run's entry bound the edit rule to the tree.
- The pick's file (An issue's design, part 1) is a file of the
  session's own under /tmp. Reason: the run notes, named for the
  issue the pick finds, do not exist at the pick, and part 1 named no
  place for the file.

`AGENTS.md`:

- The Process law's claim sentence reads "or, for a ticket or a
  change with neither, each open, unassigned issue it overlaps"; the
  claim rule's opening, the pickup row, the pickup's-half table, the
  per-queue table's ticket row, the paragraph on a change with neither
  and the body's section 1 cell read "each" the same way; and the
  pickup's-half table gains one paragraph for a ticket with several
  overlapping issues: every issue's row is read before any claim, a
  skip row wins before any claim is made, and a lost recheck on one
  issue after a claim on another skips the ticket and hands off each
  issue already claimed by the per-queue table's issue row. Reason:
  this change, a ticket run, claimed three overlapping issues (#76,
  #78, #85), the claim rule applied to each, where the sentence spoke
  of one; the sentence names the queues whose overlapping issues are
  claimed, since an issue session's second issue is the readings
  table's overlap row's, not claimed (the bullet under
  `docs/agents/process.md` above); and a table read per issue with no
  order gave one ticket opposite acts (a claim on one issue, a skip on
  another, the claimed issue left held by a session with nothing),
  which the fourth round's readers found. This changes the rule of
  the entry "A session of either queue claims an issue the same way,
  the close checklist reads without the tracker, and the briefs have
  a page", which set the table for a ticket with one issue: its rows
  stand, and the order across issues is added; the cost, a handoff
  comment per claimed issue on a lost recheck, is a Doubt below.
- The Git and gates law's merge item names `pr update` as the way to
  merge the base for an open pull request the command acts on, the
  `pr update` bullet of `docs/agents/cli.md` the one home of which it
  acts on, skips and refuses, the item pointing at that bullet for the
  list and naming the session's own conduct alone. The item names the
  command's condition, a branch a worktree of the repository holds
  (`git worktree list` the read) with no tracked change there, since
  the command acts on a branch a worktree holds; the session's own
  tracked changes are committed first, a lane's diff the session holds
  among them, its new files included, so the lane's commit comes
  before the update; a row the session did not make is another
  hand's, the dirty-tree stop's, as a file changed before the pickup
  is, never committed or stashed, which keeps the refusals of the
  issue-32 run's entry of a handoff and of a fresh worktree over a
  file found modified at pickup (the stop keeps the session off a
  tree nobody verified). A refusal the command prints names a state
  the session clears, then calls the command again, since a refusal
  prints no next line: a tracked change of the session's own
  committed; a branch no worktree holds checked out as the hand path's
  steps 1 and 2 do it, the fetch of `origin/<head>` first, since the
  command refuses before its own fetch; a merge in progress that is
  the session's own conflict stop finished by the conflict steps; a
  merge or a cherry-pick in progress the session did not start another
  hand's, the dirty-tree stop's. An `UNKNOWN` skip waits for a later
  call, since GitHub has not determined the state yet (the bullet's
  own reason). A head in another repository gets no clause of the law:
  the command's own stop line names its way out, a clone of the fork.
  A merge the command does not make (for a branch with no open pull
  request, or for a pull request skipped by a state that is not
  `UNKNOWN`) follows a numbered hand path, its steps 1 and 2 in the
  checkout and its steps 3 to 9 in the worktree that then holds the
  branch (`git -C <worktree>` where the shell is elsewhere, since the
  branch may sit in a worktree that is not the session's own), the
  session's own tracked changes committed first as under the command:
  the fetch by explicit refspecs first (so a single-branch clone's
  `origin/<base>` moves, and `origin/<head>` is here for step 2: a
  checkout before the fetch fails in a single-branch clone, a reader's
  spike of the third round), the checkout, which where no local branch
  `<head>` exists starts it at the fetched ref
  (`git checkout -b <head> origin/<head>`, or
  `git worktree add <path> -b <head> origin/<head>`), since after the
  fetch git guesses a local branch
  from the remote one only through the clone's fetch refspec, which in
  a single-branch clone names the base alone (three readers' spikes of
  the fourth round and the last fix lane's, git 2.49.0:
  `git checkout <head>` printed `pathspec '<head>' did not match any
  file(s) known to git`, exit 1, and `git worktree add <path> <head>`
  printed
  `invalid reference: <head>`, exit 128, where the `-b` forms exited
  0; the third round's fix had rested the plain forms on the fetch
  alone, an untested premise), `origin/<head>` merged where it holds
  commits `HEAD` lacks (as the command does), the first direction's
  read before the merge, `git merge origin/<base>`, the second
  direction's read, the gate, a change needed by the gate or either
  read as a commit of its own after the merge, gated again, and before
  the push, and the push, `git push origin <head>`, never forced; a
  conflict at either merge takes the conflict steps, and the hand path
  goes on from the step after the one that stopped; `<base>` is the
  pull request's base (`gh pr view N --json baseRefName`), else the
  profile's `default-base`, else, where the profile names none, the
  remote's default branch, read by `git ls-remote --symref origin
  HEAD` as the `scan` paragraph of `docs/agents/cli.md` names the read
  (a draft of this change fell back to `origin/HEAD`'s branch, which a
  single-branch clone leaves unset: the Doubts of the entry
  "`[repository]` is the only required table, and the default base
  falls back to `origin/HEAD`", and the Refused line of the entry
  "With no merge base `scan` says so on its verdict line and names the
  fetch of a branch base", which refused the fetch of a branch as the
  `origin/HEAD` way out since it creates no `origin/HEAD` in a
  single-branch clone; two readers of the fourth round read
  `remotes/origin/<base>` and `remotes/origin/<head>` alone in such a
  clone's `git branch -a`). The law's two-way read is the session's
  under either path: the first direction in the command's show, or by
  hand after the fetch and before the merge (`git log <merge
  base>..origin/<base>`, which prints nothing once the base is
  merged); the second after the merge, in `git diff origin/<base>
  HEAD`. A change needed either way goes in a commit of its own, named
  in its message, under either path, where the law's text before this
  change put a hand merge's change in the merge commit: the pathspec
  bullet has that commit stage only the merge's own files, read by
  `git status --short` first, so a change of the branch's own has no
  place in it; by hand the commit comes after the gate and before the
  push, and the gate runs again over it, since a merge whose gate read
  red is not pushed red and a fix no gate read would be pushed
  unchecked; under the command it comes after the push the command
  made, gated the same way, and is pushed by `git push origin <head>`,
  since the command skips a pull request no longer behind its base.
  The gate after either merge is the one the bullet "The gate matches
  what the diff can break" names, over the files the merge brought:
  before the hand push, and after the command's push for a merge the
  command made clean, as for any change the tree took, since a clean
  merge the command pushed ran no gate. A clean merge needs no marker
  count under either path, since git writes a marker only where a
  merge stops on a conflict. A merge that stops on a conflict takes
  the conflict steps: under `pr update` the session resolves each path
  and commits the merge with the two git commands that pull request's
  line of the report prints (a conflict prints no `next:` line), which
  is the conflict step 1, then counts over that merge commit alone,
  the one that stopped, the command's own clean merge before it
  needing none, then runs the gate over the resolved merge and commits
  what it needs, before the call that pushes, since the session's own
  resolution is pushed by the command's next call and would otherwise
  reach the remote unread by any gate (the third round's text ran the
  gate after that push, the fourth round found); then calls `pr update
  N` again, which shows what is left and pushes on the call after; by
  hand the conflict is committed by the same two commands,
  `git add -- <paths>` then `git commit --no-edit` (the conflict step
  1), and the push is the hand path's step 9. The item names its two numbered
  lists apart, as the hand path's step N and the conflict step N,
  since a bare "step 1" named either. The conflict steps' step 5 reads
  `git status --short` before its amend and takes a staged file that
  is not a mended one out of the index by path, so only the mended
  files are staged, since a merge's amend takes no pathspec. Reason:
  the hand merge is the
  procedure the entry "`pr update` merges a behind pull request's base
  only after showing what the base gained, and `watch` reports `behind`
  once per head" built the command to retire, and the law named the
  hand steps alone; the audit of the issue-42 run (the second pass)
  listed the merge's method among the improvisations left for a later
  pass (the Doubts of the issue-42 run's entry); a plain `git fetch
  origin` does not move `origin/<base>` in a single-branch clone, which
  the Doubts of the entry "With no merge base `scan` says so on its
  verdict line and names the fetch of a branch base" record, so the
  hand fetch takes the refspec the command's own fetch uses; the first
  direction's log is empty after the merge (two readers' spikes:
  `git log <merge base>..origin/<base>` printed the base's commit
  before `git merge` and nothing after it), so the read comes before
  the merge; a conflict prints its two commands in that pull request's own
  line of the report and no `next:` line (`Pull.Update.Render`: the
  conflict's line, and `againAfter`, which gives a conflict no next
  call); the count after the command's conflict stop runs over one
  merge commit, since the command may have made two, the first clean.
  This engages the issue-32 run's entry, which put the two-way read
  and the marker count in the law.
- The Output law's attribution bullet says each check by its word: the
  scan prints `FAIL` on a hit (exit 1; the pre-push hook then stops the
  push); the pull-request pre-checks refuse (exit 3, before any write);
  `pr update`'s check reads the commits on `HEAD` that no `origin/*`
  ref holds and makes no push for that pull request on a hit (exit 1;
  the other pull requests' pushes of the run are unaffected), the
  commits the check names reworded by hand as the `pr update` bullet
  of `docs/agents/cli.md` says, the law naming no method; `commit`'s
  pre-checks refuse (exit 3), and its read-back reports a term found
  in the committed message (exit 5). Reason: the bullet read "the
  scan, the pull-request
  pre-checks (the checks a writing command runs before it posts), `pr
  update`'s check of every commit its push would send, before each
  push, and `commit`'s pre-checks of its message refuse both", one verb
  for four checks, where the Words list's refusal is exit 3 before any
  write and the scan and `pr update`'s check exit 1 after their reads
  (`scan`'s help; the `pr update` entry); "refuse" for the pre-push
  hook's exit would spend the Words list's word on a hook, so the hook
  stops the push; the rewording of the commits the check names is the
  way out `pr update`'s own line names, and no line of the law may
  read as forbidding it. The law names no method, which engages the
  ruling of the entry "`pr update` merges a behind pull request's base
  only after showing what the base gained, and `watch` reports
  `behind` once per head" that the terms line (the line `pr update`
  prints naming the commits holding a term) names no amend, and
  the refusal of the entry "`commit` commits the named paths alone,
  refuses what a commit by path cannot do, and reads the commit back"
  of an amend as the way out after a bad message, which that ruling
  engaged: a bare `git commit --amend` under this harness's
  `GIT_EDITOR=true` keeps the message as it was (that entry's spike)
  and commits everything staged (`commit`'s help, the `commit` bullet
  of `docs/agents/cli.md` and the README), a commit-msg hook puts its
  term back on every rewrite until the hook is mended, and the
  commits the check names sit under the merge commit the command made
  before its check, where a plain `git rebase` drops that merge and
  re-makes the base's commits on the branch under new hashes, which
  the next push would send (two readers' spikes of this pass). A
  draft of this change named an amend and a rebase in the law,
  crediting them to the cli bullet that names neither; this change's
  third review round found it.
- The merge item's conflict step 5 says its amend of an unpushed merge commit
  rewrites unpushed history, which the law's first bullet leaves free,
  as it leaves the rewording of the commits `pr update`'s check names,
  which the command makes no push for, and that the "never a bare `git
  commit --amend`" of `commit`'s help, of `docs/agents/cli.md` and of
  the README speaks of a commit `commit` made (the recovery after
  `commit`'s exit 5), so that line and the law no longer read as a
  contradiction. Reason: a reader of this pass read the two as a
  contradiction, and a reader of the next round read an earlier draft
  of the step, which called its amend the one amend the law makes (a
  wording no merged page holds), as forbidding the rewording `pr
  update`'s line asks for. The `commit` entry's refusal of an amend
  after exit 5 stands: the merge amend is of a merge commit `commit`
  never made.

This paragraph records a check and changes no page line: the Git and
gates law's rename clause, "a rename commit names both paths", is met by
`commit`'s read of a rename row: a staged rename named by one path alone
is refused naming the other, and where a named path displaces the old
path the commit holds both halves (the issue-39 run's round-four shape:
a file `a` renamed to `b` and staged, and a new file `a/y` under a
directory made at the old path; spiked there with git's own command,
`git commit --only -F msg -- b a/y`, the call `commit` makes: the
commit held `D a`, `A a/y` and `A b`, nothing stranded), so the
handoff's commit through `commit` keeps the clause.

Corrections to the entries of pull requests 79 and 87. The vendor page
for `mergeStateStatus`, `headRefName` and `isCrossRepository` is
GitHub's GraphQL reference, its pulls page
(`docs.github.com/en/graphql/reference/pulls`, which holds the
`PullRequest` object and the `MergeStateStatus` enum), fetched by a
reader of this pass, which shows the three fields non-null (`String!`,
`Boolean!` and `MergeStateStatus!`) and lists `MergeStateStatus`'s
eight values with `DRAFT` deprecated; the pull request 87 entry's "the
reference pages not fetched" Doubt is closed by it. The issue-14
decision text's claim that the `rule-paths` check uses
`splitDirectories` is stale against the hand split `RulePaths` makes
(`src/AgentSessionTools/RulePaths.hs`, line 50, `T.splitOn "/"`),
which that entry's Refused line records: the entry stands, and the
text under the run notes is the stale one. The pull request 79 entry's
Doubts line on another session's staged deletion paired by git with
"this run's staged addition" rests on a false premise: the status read
precedes the stage (`src/AgentSessionTools/Commit.hs`, the status read
at line 99, the stage at lines 128 to 131), so the pairing shows for
an addition the session staged by hand before one call of `commit`,
never for one that call staged. The push's `--porcelain` form over
https stays UNCHECKED: the pull request 87 close's push was a plain
`git push` over ssh (that run's push log, `receipts/push.log` under
the issue-14 run's notes), not the read its Doubts named, so the first
observation is the first https push `pr update` makes. The `behind`
item's tie order is no vendor fact: it is the tool's own, the order
the news deciders run in (the haddock of `AgentSessionTools.Watch.Types`,
line 143), which `AgentSessionTools.Watch.DecisionsTest` pins (its
case "items at one time keep the kinds' order: thread, head, checks,
mergeable, behind, closed"), so no observation is owed for it. The
premise that `CONFLICTING` coincides with `DIRTY` has no source but
the build: UNCHECKED, its observation the first live `CONFLICTING`
read, which no filed issue names; the entry of the run that first
reads one records whether the two coincide.

Refused: a page line dropping the per-lane push and the handoff-message
commit for a session with no remaining-context figure (both runs made
one push at the close; the duty's reason stands, since a session with
no figure cannot see its floor, and the cost it asks, a push and a
message per lane, is named in the Doubts below); a page line allowing
the census's kept candidates as one sentence (the per-candidate line
stands: the body that first judged a candidate falls out of the fifty
merged pull requests the readings table's read covers, so each
candidate's line restates its verdict with the counts beside it, never
re-judged alone, the Census item's own reason); the fallback recipes
moved out of every reader's brief (the page's reason stands: a slot
that holds its own teaching cannot be told from the words that fill it,
and a brief is filled from the template); a trim of any page to its
budget (the pages' line counts rise with this change, a signal and
never a target, recorded at this change's close by the page budget
item); a claim rule for a second issue an issue session's text covers
(drafted in this change's first text and reviewed in its first two
rounds, then withdrawn: the bullet under `docs/agents/process.md`
above names what such a rule would need, and the readings table's
overlap row stands in its place).

Doubts: whether the per-lane push duty's cost is why two runs with no
remaining-context figure skipped it, which the next such run's record
reads; whether `commit` should check the subject (Title Case, no ticket
id: the Git and gates law's subject rule, which `commit` does not
enforce; a reader of this pass committed a lowercase subject with an
id-shaped token through `commit`, exit 0): a profile term could cover
a ticket-prefix form, while Title Case would need a rule of the
command's own; whether a fix lane's one spike of a ruling's premise
grows into experiments the page did not ask for, the list's
`Questions` section being the check; whether a session that picks a
second issue an open pull request's decision text covers, before that
pull request merges, builds the shared need twice (no read shows it
the overlap: the pick reads bodies alone, and no comment or label
marks the second issue; after the merge the tree holds the need,
which part 3's first ground reads; the first double build, a
duplicate pull request or a conflict at the merge, is the record);
what the second issue's later close costs, a session its pickup, its
claim, its decision text and a cancel pull request with its entry and
its review, the price, with the gap above, of no claim rule for a
second issue, which would need the rules the two rounds showed, a
cost above the gap's; and whether a ticket's lost recheck on a later
overlapping issue, which hands off each issue the ticket claimed
before it, costs more than the order buys (a handoff comment per
claimed issue, each read by the next pick, where a ticket with two or
more overlapping issues has run in this change alone).

## 2026-12-26: A wait's read that fails for the network is read again at its next poll, and `--bound` takes up to two hours for a background call

The issue #25 asked for one wait on a pull request that runs past the
600 s foreground ceiling, from a background command, until a decision,
a close or a merge, in place of the loop sessions typed around
`watch --wait` (the census row `bounded-poll-loop`, 44 sessions, the
largest row an open issue covers); its comments added that the loops
broke: a red read from the printed text missed one red and read a
branch name and a title as red, a failed read was taken for a merge, and
a short network outage ended two waits in seconds.

What was built:

- `--bound SECS`, the one parse `gate wait` and `watch` share
  (`parseBoundFlag`), takes 1 to 7200 (`longestBound`, two hours, a cap
  on a mistyped bound, set at the longest the harness's REPL tool awaits
  one shell command: its `$` documents a timeout of at most 7200000 ms).
  A bound at or over the 600 s ceiling is for a background command,
  which the tool cannot tell from a foreground one, so `--bound`'s help,
  `--wait`'s and the Waiting rule of `docs/agents/cli.md` carry the
  rule, with the two background forms. The profile's `bound-seconds`
  keys keep the ceiling (`parseBound`), since a call with no `--bound`
  runs as a foreground command. `gate wait` takes the same range, a
  widening: the parse is one, and a long build's wait has the same need;
  its next line names no bound, as before, which its page and the
  Waiting rule now say.
- Under `--wait`, a read that fails for a reason that may pass
  (`transientFailure`, beside `ApiFailure`: `NoReply`, `ServerError`,
  and three `PagingBroken` problems: `SearchIncomplete`, GitHub's own
  search timeout, and `CountMismatch` and `PageCountMismatch`, a
  listing that changed while it was walked, which the entry "A
  listing's count is checked against the API's stated total" says, in
  its Doubts, is run again), after the request layer's own retries where it makes them,
  does not end the wait. A pull request's activity read that so fails
  leaves the pull request as it was before the poll (its carried state,
  its last answered read with the items held and its title) and is read
  again at the next poll. Each such failure reaches stderr once, logged
  (`WaitReadFailed`, a new `LogEvent` constructor, with
  `AfterFailedRead`: read again at the next poll, or the wait ended
  first) at the step, or when a later read of the same poll fails for a
  reason that will not pass and ends the run, but the one the run ends
  with, which is the stop line. The step (`nextWatchStep`) takes the
  failed reads as a fact (`WaitFacts`'s `failedRead`, the failed pull
  requests' reads in number order) and carries them in
  `ReportFailedRead`, so no branch is unreachable: an item that wakes the
  wait wins, the failed reads beside it logged; nothing read open with a
  read failed is no `ReportNothingOpen`, since a failed read is never
  taken for a close; and the bound reached with a read failed at that
  poll ends the run with the first failed pull request's failure in
  number order (`ActivityUnread`, exit 6), the others logged. The
  search (no number given) is read again the same way, after the wait
  `untilNextPoll` gives, until the bound. Any other failure, and any
  failure of a single poll, ends the run at once, as before. A run that
  ends with a failed read prints and writes nothing, as before (a failed
  state write leaves the files before it written); a later call reads
  the pull requests again from the state saved before.
- The step is timed from the end of the poll's reads (`WaitClock`, its
  `steppedAt` read from the clock after the reads), and the wait before
  the next poll has one pure rule (`untilNextPoll`), which the step and
  the search's read again both follow, so a slow or failing read
  shortens the next wait and the last poll still falls at the bound; the
  entry "The wait holds its news, keeps its window, and exits 4 on the
  bound" had this as a doubt (the reads' own duration not counted),
  which a failed read made real: a read that gets no reply takes the
  request layer's timeouts and retries (about 91 s, round one's
  adversarial reader's reading of the code), and under a 540 s bound
  timed from each poll's start the poll after the fourth started past
  600 s.
- A state file is written with its `since` the whole second before the
  start of the last poll that read its pull request (`LastRead` on
  `WatchedPull`, which holds the title and the items held, so an item
  cannot be held without a read that answered), and a pull request no
  poll of the run read keeps its file: saving at the last poll of the
  run would move the window past a poll whose read failed, and an item
  of that span would fall before every later window. `Polled` no longer
  holds the title (that entry named `Polled` as the pull request, the
  title and the fresh items), since a failed read has no title of its
  own to hold.
- The fakes: `callFailures` on `World`, the successive calls the GitHub
  fakes answer failing or answering in order, and a scripted read
  (`activityReads`, `pullReads`) consumed only by a read that
  answered, one rule for both.

What exists already does the rest of the ask, so it was not built (An
issue's design, part 3, its first ground): red is read from the typed
check states (`wakes` over `CheckSummary`); behind and conflict wake
the wait (the entry "`pr update` merges a behind pull request's base
only after showing what the base gained, and `watch` reports `behind`
once per head"); a cancelled run of a superseded head is never read,
since the checks are the head commit's rollup alone, `commits(last:
1)`, read in the query that reads the head
(`GitHub/Internal/Activity/Query.hs`, the haddock at its lines 88-89);
the tool reads nothing of how it was started, so both backgrounding
forms run it alike; and the report names every item with its kind and,
for a `behind` or `CONFLICTING` item, its next command, where an exit
per kind of wake would give exit 0 several meanings.

The entry "The waiting rule is settled by a spike" said a harness that
changes the ceiling changes that entry; the ceiling on a foreground
command is unchanged, and the harness now runs a command past the
ceiling in the background (its Bash tool's `run_in_background`; its
REPL tool moves a command to the background once the command's own
timeout passes), so a bound past the ceiling serves that call, the
foreground rule standing for the foreground call, and its refusal of the
monitor tool is not engaged, the tool's wait staying the mechanism. The
entry "A request's read/write kind, not its verb, decides retry, the
rate-limit wait and the spacing" stands: the request layer's retries are
unchanged, and the wait's read at its next poll is a second layer, over
reads alone.

Refused: a flag such as `--until-done` that loops past the bound (a
second bound beside `--bound`, for the one need a longer `--bound`
meets); a flag declaring the call a background one (the tool cannot
check it, so it would only restate the caller's word, which the help
already asks for); an exit code per kind of wake (exit 0 would mean
several things, against the exit table); a rate limit read again at the
next poll, which round one built and round two's adversarial reader
found asks GitHub every poll until the reset (GitHub's pages "Best
practices for using the REST API", section "Handle rate limit errors
appropriately", and "Rate limits for the REST API", section "Exceeding
the rate limit": a client is not to retry before the limit's reset, and
"Continuing to make requests while you are rate limited may result in
the banning of your integration."), so a limit the request layer does
not wait out ends the wait, its stop line naming GitHub's wait; waiting
out GitHub's stated reset inside the wait (a reset can be up to an hour
away, past every foreground bound, and the request layer already waits
out a short limit; for a background wait it would serve, a change of its
own); a GraphQL error, or a page GitHub should not have sent
(`ForeignLink`, `RepeatedLink`, `EmptyPageWithNext`,
`NextPageWithoutCursor`: a link off the API, a link repeated, an empty
page that names a next, a next page with no cursor), read again (each
says the query or the listing is wrong, which a read a minute later
does not change); the read again inside the poll, before the step (the
poll would stop on one pull request's failed read while the others wait
their turn, and the step would still have to be timed from the end of
the poll's reads); saving the state of the pull requests that were read before a
failure's exit 6 (a held item's mark is in the carried state, so a save
without the report's print would mark the item reported unseen); no cap
past the ceiling (a mistyped bound would hold a background call for
hours with no end the tool names).

Doubts: a bound past the ceiling given to a foreground call is not
refused, since the tool cannot see the call's form; the harness then
moves the command to the background (its REPL tool does so) or stops it
at its timeout (UNCHECKED for its Bash tool: no run of this change
passed that timeout in the foreground; the first foreground call that
does records it), and a stopped wait writes no state, so its held news
prints at the next call; a poll's reads run past the bound when the last
poll starts near it: about 91 s for each pull request read in turn that
gets no reply, and up to two rate-limit waits of two minutes each for
each request the request layer waits out (a paged read makes several), so a foreground wait whose bound sits
within that of the ceiling can still be stopped by the harness, which
the pages answer with "leave room for the last poll's reads", not a
number; `ServerError` is every 5xx, a 500 among them, and a `NoReply`
that lasts (a broken proxy setting) is read again until the bound, one
logged line per failed read; whether GitHub can answer a head's rollup and its
`headRefOid` from two different moments is UNCHECKED, the query reading
both in one request (the first wait whose report shows a check of an
older head records it).

## 2026-12-26: A wording sweep: forty-six lines, forty-two applied, eight of them widened, four left out

A sweep run over the wording ticket's forty-six lines, each a sentence a
cold reader read twice or a false or incomplete statement, with its
rewrite: forty-two land, eight of them widened to sites the line did not
name, and four are left out. No behaviour changes, no help string, no
golden; the receipt is the flake check, green on the change (the suite
runs in it), which the pull request's required check runs again. Reason:
the filing rule of the close checklist (`docs/agents/process.md`) sends
a one-line wording fix to a sweep ticket, and the sweep tier takes the
ticket as one pull request; each fix serves the law its line names, most
of them the plain words rule of `docs/agents/writing.md`, Prose, and the
intrinsic facts rule of its Haddocks list.

Four lines change a practice, and two record one the pages already held;
each has its reason. The theorem sentence of `AGENTS.md` names three
domains (a GitHub repository, its git checkout, or its own session) in
place of three artifacts. The domains are the subjects of the design's
re-worded theorem; that theorem is the owner's ruling, which the
ticket's line records, outside the tree; and the file's own first
sentence already used them. The readability row of
`docs/agents/process.md` defines a file group for every tier where it
read "one directory": a command group's modules, a subtree under `src/`
or `test/` a reader can read whole, the changed pages, or the remaining
touched files as one group, the session picking where these overlap and
the body naming each group; the sweep tier's readability cell points at
the row's groups and says where a directory holding one touched file
goes. The reason is the sweep ticket's line: the headers sweep had to
interpret the cell before it could act, read "one directory" as a
subtree and merged the one-file directories with the top-level modules,
a cost choice the row did not state (that sweep's grouping is in its run
notes, outside the tree); the groups are now the session's, named in the
body, so a sweep run's grouping is read there, not chosen twice. The
Prose list of `docs/agents/writing.md` says which of its rules bind a
pull request body and a decisions entry, plain words and nothing
internal, with the tables bullet's own reach, since the two are read by
the same readers as a page and are quoted into each other, and the body
is public as the repository is; a commit message's rules stay in their
one home, the durable-homes item of the Words list of `AGENTS.md`
(adding the Prose list there would be a practice change no line asked);
the list otherwise binds a doc or a comment. The line-length law of
`AGENTS.md` is scoped to code, since `ModuleRulesTest` checks the
Haskell trees (`app`, `src` and `test`, the test files on its
`knownLongLines` list excepted) and no page, and the writing page
restates the law with that scope. The two records: the Conduct law's
plain-words line of `AGENTS.md` says that, in a doc, a term of the Words
list is taught there, which the Words list's own heading ("each defined
once") and every page already read so; and the Words list's block item
says a sweep ticket's lines and a `Sweep:` issue's stand as its block,
which the pickup row and the readings table of `docs/agents/process.md`
already read so.

The lines left out, each with its reason: the scratch rule of
`docs/agents/testing.md`, which the ticket's line quoted as "the
machine's git config and hooks never reach a test", already scoped at
this sweep's base to the scratch helpers' own git calls, the page
reading "so the machine's git config, hooks and ignore file never reach
the helpers' own calls" and naming the tool's own reads as still reading
the machine's config, so the tree holds the fix; the stepping case's
name in `test/AgentSessionTools/DoctorTest.hs`, which already says what
its body runs (the healthy world, both dir lines refused, no `[gate]`
table); the pickup entry's Doubts line on the law pass's decisions
reader as the loop for an entry a title grep misses, since the ticket
line's premise, that a sweep run has no decisions reader, is false and
that Doubts sentence stands (the last sentence below); and the ragged
line wraps of the doctor entry of 2026-12-23, since the log is
append-only (the milestone audit item of `docs/agents/process.md`: "not
`decisions.md`: append-only and read by heading") and a rewrap of an
old entry is an edit of it. The ticket line on the doctor entry's ragged
wraps also named one over-wide line of `docs/agents/cli.md`, which is
wrapped.

The widenings, the same phrase at sites the line did not name, fixed in
the same edit. "ranges over" and "range over" go from every exit-list
haddock that carried them, seventeen across `Cli.Doctor`, `Cli.Checks`,
`Cli.Threads`, `Cli.Gate`, `Cli.Watch`, `Cli.Transcript` and
`Cli.Commit`, in three wordings by the functions a list names: "maps a
report to" at the eleven lists of one report function (`Cli.Doctor`'s
two, `Cli.Checks`'s status and classify, `Cli.Threads`'s, `Cli.Gate`'s
run, status and ps, `Cli.Watch`'s, `Cli.Transcript`'s two); "map a
report, a refusal or an error to" at `Cli.Gate`'s launch and forget and
`Cli.Checks`'s rerun; "map a report or a refusal to" at `Cli.Gate`'s
wait and log and `Cli.Commit`'s one. The `pullStateFileHelp` haddock in
`Cli.Pull`, the line's site, and the `updateStateFileHelp` haddock
beside it, the widening, each name the function that builds the path and
drop the clause on what the suite ties, as `gateStateFileHelp`'s does.
The commit id is dropped from the `wiringLimit`, `sizeLimit` and
`knownLongLines` haddocks of `ModuleRulesTest`: from the first two with
the re-measure clause that named it, each haddock keeping its first
measure and its reason as `fanInLimit`'s does, and from the third with
its clause naming the fix pass after that commit. Six renderer headers
take "The first line is the verdict.": five ended "The first line
answers." (`Ps/Render.hs`, `Threads/Render.hs`, `Transcript/Render.hs`,
`Watch/Render.hs`, and `Doctor/Render.hs` beside the five the line
named), and `Checks/Render.hs`'s held the phrase before its semicolon
clause, the next-command clause (a next command follows the lines on its
own, exact since it runs as is), which it keeps; `Checks/Render.hs`'s
adds "or classify's count line", since classify's first line is a count.
`Gate/Render.hs`'s keeps its own form, "Each report but the log opens
with its verdict", since the log's first line is echoed, not a verdict,
as the headers sweep set it. "every line doctor times" lands at a third
site, the `runDoctorStepping` haddock of `DoctorTest.hs`, beside the two
the line named, that test's header and the Fake World bullet of
`docs/agents/testing.md`, where it replaced "every timed line's cost"
and "a timed line's cost is the step". The next-command fact of the cli
and testing pages (where the verdict-only assertion is used) lands at a
third and a fourth site, the `assertPlainAscii` and `assertVerdictAscii`
haddocks of `test/AgentSessionTools/Assert.hs`. The profile path of
`AGENTS.md` lands at a second site, the comment of
`profiles/example.toml`, and its fallback clause (`~/.config` when the
variable is unset or not an absolute path) lands, with the state dir's
twin, in the State section of `docs/agents/cli.md` and in Where the
files are of `docs/use/gate-and-ps.md`. The Words-list carve-out of the
writing page's plain-words bullet lands in its home, the Conduct law's
plain-words line of `AGENTS.md`, a record of existing practice (above).
Each widened site carries the phrase its line names, so it is reviewed
against that line's text. A sweep line's fix at every site of its phrase
is that line's own fix, the sites named here, not the fix inside another
ticket that the entry "Two run tiers, a filing rule for small findings,
the theorem read at milestone closes, and a shipped design section stops
being patched" refused. Each set is fixed whole for the reason the entry
"A header says what its module holds, not who uses it" gave when it
changed four renderer headers beside its line's two: copies left in the
old form would state one fact two ways.

Engaged: the Doubts of the entry "The review reads the decisions log by
heading, and a help's reader reads its usage page with it" (a grep for
the place may miss the same thing under a new name) bear on the grep
sentence of the Review table section of `docs/agents/process.md`. That
sentence is reworded and greps the same names as before, so the doubt's
case, a thing under a new name, does not arise here. The State section
of `docs/agents/cli.md` corrects a false claim: the base said the
goldens check the state file names a help carries ("Checked by the
goldens that pin each state file's shape"), where the goldens pin a
file's shape and not a name. It names `CliTest`'s help case for the
`State files:` line every help carries, and points at the Modules line
"Derive before hand-keeping" of `AGENTS.md` for the tie of a help's
state file to the function that builds its path, restating neither. The
pointer was this sweep's choice: a restatement drifts, as the "goldens"
claim had, where the one-home law line's exception (b) would let one
stand. The entry "One home per enumerated list, the page budget per
page, and the law pass by the Read-first table" refused deduplicating
the restated definitions in its own change and filed them as a ticket,
which this sweep follows; the four tie clauses the testing page gains
stand under that exception (b). The Refused of the entry "Line length is
checked in two halves" (no check: a limit nobody checks is a wish) rules
the writing page's new line on doc prose: the page states no column rule
for prose, since none is checked, and says so, the 80, 100, 120 line
being code's. The Doubts of the entry "Doctor's seventh line is the gate
log dir, skipped without a `[gate]` table" (the line is not the
isolation receipt, since its probe writes first, and a session proving a
sandbox sees the dir before any launch) and of the entry "A session of
either queue claims an issue the same way, the close checklist reads
without the tracker, and the briefs have a page" (doctor's own probe
write precedes the receipt it prints, so that write rests on the values
set before it) hold: the sandbox sentence of `docs/use/gate-and-ps.md`
now says that the probe's write comes first and has a session set the
profile's `[gate] log-dir` under the sandbox's root before it runs
`doctor`. The readability row's grain, more than ten files, is the entry
"The re-pass's rows and cap, the readability grain, one brief file per
lane, the session's lane duties and the context floor land on the pages,
from the first issue run"'s, whose Doubts leave the grain untested
between eleven and twenty-one files; this sweep changes the groups'
definition and not the grain, and that doubt stands.

Five sentences the lines ask of this entry, the old entries untouched:

- The ban on an attribution trailer or an attribution line is this
  repository's own law, the Output law of `AGENTS.md` ("No AI
  attribution trailer or attribution line anywhere: not in a commit, a
  pull request or a file"), whoever the line or trailer names; the
  "owner's law" of the entry "The attribution line joins the trailer as
  a term held in code, each pinned against an independent spelling" is
  read as that line. This entry makes no claim about other repositories.
- A next command is never folded: the raw next command has held for
  every command since the stop-line fold (`Render/Stop.hs`: the next
  command is exact, since it runs as is). The entry "An echoed line
  keeps its characters; only a control that breaks a line is folded" set
  the fold for echoed lines and says nothing of a next command; the
  Refused of the entry "Doctor's seventh line is the gate log dir,
  skipped without a `[gate]` table" is the log's first statement that a
  next command is never folded. The sentence of `docs/agents/cli.md`
  names both now.
- That doctor entry's refusal of "each dir is made when missing" in the
  help rests on one ground alone, the refusal of more help text by the
  entry "A usage page for gate and ps shows one real session beside the
  help". The list of the entry "The review reads the decisions log by
  heading, and a help's reader reads its usage page with it" names the
  kinds of "the help does not say" finding that stay the help's; it does
  not bound what the help holds.
- "Engaged", in the pickup row and in the entry "The pickup reads the
  decisions log by heading for the ticket's command before the first
  build", has one reading, the row's: the row is the practice's one home
  (the one-home law line of `AGENTS.md`) and an entry is a reason for
  the practice, never a second statement of it, so where the two differ
  the row's words govern and the entry is read by them. By the row, a
  hit is engaged when the change's entry says why it does what the
  refusal refused; re-scoping the ticket's block (a sweep ticket's lines
  stand as its block, as the Words list says now) is the alternative,
  not part of engaging. The row's "a hit" is a Refused or a Doubts line,
  and its gloss speaks of a refusal; this sweep answered its four Doubts
  hits as it answers a refusal, saying why it does what the doubt
  doubted, or that the doubt holds and what the page does about it (the
  Engaged paragraph above).
- That pickup entry's Doubts names the law pass's decisions reader as the
  loop for an entry a title grep misses; the reader's place in every
  round's list is fixed by the every-round set under the Read-first
  table of `AGENTS.md`, whatever words its read picks, so the sentence
  holds for a sweep run too.

Refused: a rewrap of the doctor entry's ragged lines (an edit of an old
entry, above); a restated definition of the state-file ties on the cli
page (a restatement drifts, as the "goldens" claim had; the one-home law
line's exception (b) would let one stand, above); a column rule for doc
prose (a limit nobody checks); the commit id in `test/Main.hs` dropped
as `ModuleRulesTest`'s was (the entry "A header says what its module
holds, not who uses it" keeps the file's evidence under the Tests law,
and no line names it).

Doubts: the exit-list haddocks hold one rule in three phrasings, by the
functions each list names, where the sweep aimed at one wording for
every site; the scan and doctor bullets this sweep adds to the list "The
suite, as it is" of `docs/agents/testing.md` are written from the test
files' headers and from that list's wiring bullet (its paragraphs on the
lines that feed `scan` and `doctor`), which a later change to either
leaves stale, the modules-against-headers read of the close checklist
being the loop.

## 2026-12-27: Every ticket filed carries a priority, a size and its blockers as blocking relations, and the pickup reads the priority before the number

The filing rule of the close checklist (`docs/agents/process.md`) now
says that every ticket a session files, at a close, as a split or from
the census, carries a priority (`Medium` or `Low`), a size (`XS`, `S`
or `M`) and each blocker as a blocking relation in the tracker, a
split's and a census ticket's by the same rule, since the pickup reads
every ticket the same way. Each field is read by a rule: one filed
without a priority is ranked below every `Medium` by the tracker's
default (UNCHECKED: the tracker's page was not read; the first pickup
that meets a ticket with no priority records where the tracker ranks
it), one without a size has no place in the audit's order, which
places a ticket by its size, and one whose blocker is a plain relation
is picked while its blocker is open. The Debt cadence paragraph's
non-sweep pick takes the milestone's Ready ticket of the highest
priority with no open blocker (a blocking relation to a ticket that is
neither Done nor cancelled: a Done blocker's work has landed and a
cancelled one's never will, so neither blocks; a blocker marked a
duplicate blocks while the ticket it duplicates is open, since its work
lands in that ticket's run, as a Debt ticket folded into a sweep ticket
as a line lands in that sweep's run), the lowest number among equals;
the tracker's pickup rule states the same for the earliest open
milestone (the two are kept in step by hand, below). Reason: the habit
had decayed. The owner asked why the filings
had lost the three fields; the ruling session's answer, from the pages,
named the cause below, and the owner's ruling made the rule (the
exchange is in that session's run notes, outside the tree); the reading
that follows is the ruling session's. The tickets the shaping filed,
the first thirty-eight, carry all three; of the seventy-two the closes
filed since, none carried a size, seven a priority, and every blocker
was filed as a plain relation (the counts: the project's tickets, every
state, exported whole from the tracker in two parts (two files, as the
two md5s show) at the run's start on 2026-12-27, md5 90798501e3f4c892d4755d267cce0305 and
5362c65d529df260d6fd4a1dd5a65901, listed by milestone with their
priority, size and relations; the export is kept with the table in the
ruling session's run notes, outside the tree; 38, 72 and 7 are that
table's, and a query made after the backfill does not reproduce them,
since the fields were filled). The cause was the pages: the close checklist named
"a ticket with its blockers" and no priority or size, the pickup rule
read the milestone and the number alone, so nothing made a session set
them and the habit decayed; and "with its blockers" was read as any
relation, where the pickup's test for an open blocker reads blocking
relations alone, so the one load-bearing field, the blocker relation,
was filed in a form the test cannot see. The owner ruled that the three
be named at filing and read by a rule, and the seventy-two were
backfilled by the ruling session from the rubric the shaping's tickets
set, which is now the filing rule's table (the backfill's table is in
the ruling session's run notes, outside the tree). The size is read by
the milestone audit, each closed ticket's against its time table: a
size predicts an order (`XS` under `S` under `M`) across the
milestone's closed tickets; the figure is the sum of the stage rows'
wall times of the ticket's time table (no total row is added); the
audit places each closed ticket whose one close's time table covers its
whole work by its size and its sum, and a ticket whose sum exceeds the
smallest sum of a larger size is the audit's finding against the
rubric, naming both tickets; a ticket handed off, closed with no close
run (a duplicate marked at a pickup or a close, a ticket cancelled at
the theorem read) or closed in a bundled pull request is listed as not
placed, with which of these it is; a size is never a budget. A ticket
no row of the rubric fits takes the nearest row; the ticket names the
row taken, the filer's judgment of the nearest.

Refused: a priority or a size no rule reads (a field no rule reads is
decoration; the pickup reads the priority, and the milestone audit reads
each closed ticket's size against its time table); `High` and `Urgent`
(the shaping used two values, and the rubric has no case a third would
cover: a defect that stops every session is not a priority of a ticket
but a stop, which the session that meets it makes first: for a red
master or a secret, the incident row of the session process; for any
other, the owner's word, asked for by naming the defect in the close
comment or in the pull request body and stopping; a defect that
misleads every session short of stopping it, or a ticket other work
waits on, is the `Medium` row's, the rubric's two cases, and the rest
the `Low` row's); a size on a sweep ticket's lines (a line is a fix,
not a ticket).

Doubts: a priority set at filing is the filing session's guess at what
the next runs depend on, which the pickup then obeys; a milestone whose
`Medium` tickets are the stale ones is picked in a stale order, and no
checklist item re-reads a priority (the theorem read re-reads a ticket's
scope, not its priority), so the close that finds one stale changes it
by hand. The pickup rule itself is the tracker's, outside the tree, so a
session with the page alone reads that the tracker's pickup rule states
it and trusts it; the two are kept in step by hand.

## 2026-12-27: `mutate` runs a mutants file against the suite in a worktree of the checkout, each mutant under a limit derived from the unmutated run

`mutate FILE` takes a TOML mutants file (one or more `[[mutant]]`
tables: `name`, `file`, `from`, `to`, and the optional `arguments` and
`repeats`). The pre-checks run over every mutant against the checkout's
files as they are on disk: the file is a regular file git tracks or
lists untracked, its bytes are UTF-8, the text to replace is non-empty
and in the file exactly once, the replacement differs, and the name is
unique across the file; beside them the read of the processes running
under the worktree, which refuses the run when any process runs there.
A refusal of either kind, a mutant's pre-check or the worktree in use,
refuses the run whole, every refusal printed at once, exit 3. A name
too long for its log's
name is a fault of the file's parse, exit 2, as a gate name over its
limit is a usage error (the entry "A gate name is one word", whose
bound this one follows: 231 characters, the file name's limit less the
log suffix). A mutants file that is not UTF-8 or does not parse is the
call's to fix, exit 2: the file is the call's argument and part of no
write the command makes, so a fault in it is a usage error, as a gate
name over its limit is; the pre-checks judge the checkout's files and
refuse before any write, exit 3. `commit` and `pr body` refuse a
message or body file that is not UTF-8 with exit 3 for a reason that
holds against their code: the message and the body are part of the
write each command makes (the commit's message, the pull request's
body), so a fault in either is judged in the command's plan beside its
other refusals, where the mutants file is written nowhere. Then the
suite runs in a
detached worktree of the checkout under the state dir
(`mutate/worktree`, kept between runs for its build tree), never in the
checkout. The isolation receipt comes first, before any reset: the
worktree's own root read, git's top-level answer (`rev-parse
--show-toplevel`) asked from inside the worktree, made canonical, is
compared with the worktree's path, made canonical, and must equal it,
else the run stops with exit 6: a directory with no `.git` of its own
resolves git calls to the repository enclosing it, so a reset there
would have reset the checkout (the design round's adversarial spike: a
`git reset` in a plain directory reset the enclosing checkout); then
the worktree is reset to `HEAD` and cleaned, the files the checkout's
status rows name are copied over it with their bytes and permissions
and a fresh modification time, and the paths the rows list as deleted
or renamed away are removed in it. A changed path the overlay (the
checkout's changed files copied into the worktree, its deleted and
renamed-away paths removed there) can neither copy nor remove is left
as the reset to `HEAD` left it and listed as skipped with one of three
reasons, `OverlaySkipReason`'s: another kind on disk than a regular
file (a link, a directory, a submodule's path, a socket); gone from the
checkout since the status read; a removed path with a directory at it
in the worktree (a staged submodule removal), so it was not removed. A
removed path already absent in the worktree needs nothing and is not
listed: the reset left it absent, the end state the checkout's, and the
removal reads it back absent, no failure. A row whose status code
(git's two letters, the short format of git-status(1)) names no
deletion (a change, an add, a rename's new path, a type change, a copy)
copies the file on disk, since the overlay copies what the checkout
holds. An unmerged row is never read as a deletion by its code: what is
on disk decides, as for those rows. Of the three unmerged pairs
git-status(1) prints with a `D`, `DU` (deleted by us) and `UD` (deleted
by them) leave a version in the tree, which git's own conflict line
names (`Version <side> of <path> left in tree`): the file there is
copied, and nothing there is removed; `DD` (both deleted) leaves
nothing and is removed. Where the worktree's path is absent, the
worktree is added under `--force` (`git worktree add --quiet --detach
--force`): a worktree directory removed by hand stays registered, and
git-worktree(1) says `--force` overrides the refusal of a path
registered but missing, the one safeguard it lifts on a detached add
(a missing but locked path needs it twice, which the tool never gives,
so a lock stops the run with git's `fatal:` line, which names the lock
and its way out; the add runs under `--quiet`, so git's progress line
never stands first in the failure's line, and the stop's own way out
names the unlock); the review's two spikes disagreed on whether a
plain add is refused at such a path, one add exiting 128 and one 0,
for a cause not found, so the add is forced under either. The fake's
add carries no flag and models git's forced add: a path with anything
on the disk under it is refused with git's own line, a registered path
with nothing under it is taken again; the receipt for the force is
`GitTest`'s real-git worktree case, red without `--force` on a git
that refuses the plain add (the review's flip), and `MutateTest`'s
case of a worktree directory gone from the disk while git still lists
it pins the order alone: the add, with no prune, then the run. A prune
of the
repository's worktree list is not run: it drops the record of every
missing worktree of the user's repository, a write beyond the tool's
own files (a worktree on a device not always mounted among them, which
git keeps only by `git worktree lock`). The suite runs once with no
mutant applied under its own limit (3600 s, `unmutatedLimit`); each
mutant's run then gets a limit of three times that run's wall time in
whole seconds rounded up (`ceiling`: the limit's base is never under
the measured run, and every shown time is whole seconds rounded up by
the same rule, so the times a line prints and the limit derived from
them agree; `unmutatedMultiple`), at least 3 s (`limitFloor`), at which
its process group is sent TERM; the grace (5 s, `killGrace`) is a wait
on the leader alone, and KILL goes to the whole group when the leader
ends or the grace runs out, whichever is first. A suite run that
reaches its limit has its group ended and reads as timed out, a run
outcome that counts as caught beside caught runs; a mutant whose every
run timed out gets the verdict timed out, which neither fails the
`mutate` run nor counts as a survivor. A suite run that exits nonzero
with no
line the profile's `failed-test` pattern matches is untested, not
caught, and a mutant with such a run is untested, which fails the
`mutate` run with exit 1, as a survived or a flaky mutant also does. A
mutant's verdict from its runs, the first clause that fits: any run
untested, so untested; every run survived, so survived; every run timed
out, so timed out; every run caught or timed out, so caught; else
flaky. The mutated file in the worktree is restored from the bytes the
pre-checks read and read back, bytes and kind, after every run (exit 5
on a difference, or when the read-back fails); the processes left under
the worktree are listed on the mutant's line, none ended, with the
count of the machine's processes `ps` could not read, which never
moves the verdict; a mutant with several runs prints one line with its
runs' wall times summed, each leftover once by identity, and the last
run's unreadable count; the reasons: the line is the mutant's and its
logs list the runs, so one figure per line; a process two runs
outlived is one process; and the count is machine-wide, so a sum over
the runs would count one state several times. The survived and flaky
mutants are written as a mutants file, `mutate/survivors.toml` under
the gate log dir, for a rerun; each run empties the `mutate` logs but
the survivors file and the mutants file given (when it lies there), a
link there one entry, removed itself and nothing under its target
touched, each removal read back
(exit 5 when a file is still there, the stop naming `rm -f` on it as
the gate's does), and a stale survivors file is removed when nothing
survived.
Reason: the class of procedure, a test command run under a variation of
the code, repeated over a list of variations, each undone, passed the
theorem's three tests. Recurrence: the census row `mutation-harness` at
12 sessions and 26 commands (`census commands` at the checks run's
close, the ticket's 2026-12-19 comment) and the twelve receipts on the
repository's issue (#19) over six days. Law: the hand version's six
failure kinds, each observed in a receipt of #19 and each enforced here:
a mutant left in the source after a stopped run (three receipts; the
checkout is never written: `MutateTest`'s run case asserts from the
fake disk's log of the `Files` effect's writes that none landed under
the checkout root at any time, and from the disk's end state that every
file, bit and link under the root is as it was, since the fake git's
clean and a run's appends and leavings change the disk unlogged; its
case that stops between a mutant's write and its restore asserts the
same from the log); a text to replace no
longer in the file read as a verdict (four; `TextAbsent` refuses before
any run); a build failure counted as killed (three; `Untested` fails
the run); a hung mutant with no limit (two; `TimedOut` under the
derived limit); a reused list whose stale texts surface one per run
(two; every mutant is checked at once, so one round fixes them all);
the restore unverified (two; the read-back of bytes and kind).
Generic: the project facts are two profile keys, `[mutate] suite` and
`failed-test`. The null was refuted by a read of the tree: no command
applies an edit or classifies a suite's output (`gate launch` runs a
command, `scan` reads files; nothing under `src/` replaces a text in a
file or reads a `FAIL` line), and an edit in place with a restore in the
tool cannot survive a stop the tool never sees (the issue's 2026-12-24
receipt), where a worktree makes every restore mechanism for the
checkout unnecessary. A worktree and not a plain copy or `git archive
HEAD`: a plain copy has no `.git` and resolves git calls to the
enclosing repository, and an archive of `HEAD` misses the reader's
uncommitted edit and the untracked test module a mutant is meant to be
killed by. The limit is derived and not a key. The steps: the unmutated
run rebuilds what the checkout's changed files touched, then runs the
suite; a mutant's run rebuilds the mutated module and its dependents,
then runs the same suite; the second rebuild is no larger than a build
of the checkout's changes in the common case, so a mutant's run three
unmutated runs long is waiting on something, not building; the floor
keeps a sub-second suite from a limit no rebuild fits. The live runs of
this repository's suite under one mutant, run on 2026-12-27 through the
built binary (their logs in the run notes of the session that ran this
ticket's review rounds, outside the tree): a cold unmutated run of 129
s, a limit of 387 s, and a mutant's run after it of 43 s; a warm
unmutated run of 41 s, a limit of 123 s, and a mutant's run of 43 s,
about 1.05 times the warm unmutated run, so the multiple held in both
cases; the longest suite run observed stays 155 s, an earlier tree's
cold unmutated run. The
command line is one word with one argument, the mutants file, and no
flag: the flag budget stands at 16 of 16 and the command words at 30 of
31 (`ModuleRulesTest`'s count line, "the command words and flags as
counted"; the engaged entry's title says 31 of 31 under the older
counter, re-measured by the entry "The command-word counter counts each
command path once"), and every hand runner on the issue took a list.
The help is written to the contract (the entry "A usage page for gate
and ps shows one real session beside the help"): what it prints, when
to run it and through which gate commands, the keys, the exits, the
request count, the state line, the tables; no figure of a limit in it,
since the entry "What review round two found in the census commands"
refused a figure in the help (the contract keeps the figures out); the
mechanics go on the `docs/use/` page a ticket of the close files.

The shape: `Mutant`, `MutantRun`, `SuiteOutcome` (timed out, survived,
caught, untested, the precedence `suiteOutcome` reads), `MutantVerdict`
(the clauses above), `SkippedPath` (a skipped path with its
`OverlaySkipReason`), `MutateReport` with `mutateVerdict` (the verdict
line's word from the typed facts: `FAIL` when a mutant's verdict fails
the run, else `WARN` when a run left a process or a path was skipped,
else `OK`), and, in `Mutate.Failure` (split out of `Mutate.Types` at
the size limit, as `Gate.Failure` is), `MutateRefusal` (one refusal: a
mutant's, or the worktree in use; one refusal sum in the Errors law's
`<Op>Refusal` form, accumulated as a `NonEmpty`, as `commit`'s and
`pr`'s are) and `MutateError` (the mutants file, git in the checkout
or in the worktree, a worktree not isolated, a file, the suite's start
(the stop line names the program, or the log it could not open, read
from the failure, with no stored field, and its why leaves the one
named out), the unmutated run,
the leftovers' read, a restore, a removal that did not take), with the
exit functions beside them; the helpers over these sums' constructors
(`outcomeCaught`, `verdictFails`, `verdictReruns`) beside the sums,
used by every consumer. `MutantsFile` is the parse's answer and
`renderMutantsFile`'s argument: the parse returns one, the survivors
file is rendered from one, and both reach the mutants through
`unMutantsFile`. The pure decisions are `Mutate.Internal.Plan`
(whether a mutant's file is one the tool may mutate, from the tracked
files and the rows, and what its kind read on disk makes of it, its
answer carrying the kind read whole, `PathKind`, as the source's own
kind field does, though only the two file kinds reach either: a
two-constructor kind for the two would narrow both for no consumer,
and `sourceStep`'s haddock says which kinds it answers; the
pre-checks' verdict over the sources read, each ready mutant carrying
its source so the run looks none up again, joined with the read of the
processes running under the worktree into the run's refusals; the
overlay's step per status row and per path it would remove (the
overlay: the checkout's changed files copied into the worktree); the
restore's read-back), `Mutate.Internal.File`, `Mutate.Internal.Apply`,
`Mutate.Internal.Outcome` and `Mutate.Internal.Limit`. `Process` gains
`RunBounded`: a process group under a limit; at it, TERM to the group,
then a wait on the leader bounded by the grace, then KILL to the whole
group when the leader ends or the grace runs out, whichever is first.
The grace's timer is interruptible, which is what lets a stop of the
tool arriving during the grace be caught, KILL and the reap still
running (below). The wait is wrapped so an interruption ends the group
too.
Handlers for SIGTERM, SIGINT and SIGHUP are installed for the wait and
the limit's group end, each throwing `SignalStop` with its signal to
the waiting thread (an exception of `Process`'s own, in
`Process.Signal`), so a stop of the tool by any of the three ends the
suite's group before the stop reaches the top of the program; a stop
thrown during the grace is caught, KILL and the reap still run, then it
is rethrown. At the top the wiring's `Finish` catches the stop around
the dispatch (`Main` runs the dispatch inside `dyingBySignalStop`,
which catches it), restores the signal's default disposition and
raises it to the tool's
own process (`dieBySignal`, beside `finish`, since the wiring is the
layer that exits), so the tool dies by the signal as any program does
and mints no exit code, and the one-place law for exit codes holds
(spiked through the built binary for the three signals, the shell
reading 143, 130 and 129 with no process of the suite's group left).
Any other signal (KILL,
QUIT) is not caught and leaves the group, and the next run refuses
(exit 3) naming the processes it left. The limit is base's
`System.Timeout.timeout` around the process library's `waitForProcess`,
which fires only under the threaded runtime (the review's spike on the
built binary: unthreaded, no limit ever fired), so the executable is
built `-threaded` as the suite is. A law case reads the `.cabal` file's
executable options for it (hpack's output from `package.yaml`, read
since the flake's file set carries the `.cabal` file and leaves
`package.yaml` out; the suite reads the file, not the runtime's
behaviour, which the close's live run checks). This bound is outside
`Clock`: the Output law's line gains "a bound a real
interpreter puts on a child's wait is no timed wait of the tool's: it
is that operation's own, outside `Clock`, and its fake scripts the
outcome, so no test of a command waits on it; only the real
interpreter's own cases wait a limit of their own", since the bound is
the child's and no caller reads the clock for it, while the real
interpreter's own cases wait it, and `.hlint.yaml` fences `timeout` to
`Process` as it fences `threadDelay` to `Clock`. `Files` gains
`CopyFile` (`copyFile` then `copyPermissions`: bytes and permissions,
never times, so the copy carries a fresh modification time and a build
tool that judges by it rebuilds; `copyFileWithMetadata` would keep the
checkout's older time) and `canonicalPath` (`canonicalizePath`, for the
receipt and the read of the processes running under the worktree, so a
state dir reached through a link reads as the worktree git names), and
`writeBytes` keeps an existing target's permissions, so a restored
executable keeps its bit, which the kind read-back checks; `listFiles`
lists a symbolic link as one entry and never walks a link to a
directory (the entry "`Files` answers a path's kind without following
a link" is the rule; the walk read a link to a directory as a
directory, `doesDirectoryExist` following it, so the logs' emptying
would have removed the files under a link's target, outside the log
dir), and its two consumers, the profiles directory's read and the
logs' emptying, share the one walk, so the profiles directory's read
now lists a link to a directory named like a profile as an entry and
refuses it as unreadable (a read of a directory), a layout no reader
has. `Git` gains
`WorktreeAddDetached` (under `--force`, above), `ResetHard` (its sha
followed by `--`, since a file named like the commit makes the bare
argument ambiguous, which the `GitRead` enumeration case found) and
`CleanUntracked`; the three operations report failures through
`GitRead` as the reads do. `Profile.Pattern` (split out of
`Profile.Types`) gains three things: `GroupedPattern`, a newtype over
`Pattern` whose parser beside it refuses a pattern with no group (the
Types law's "a value with rules is parsed once into its own type"),
which `MutateProfile.failedTest` holds, exported abstract, as `Pattern`
is, with a reader for the pattern inside, so a record update cannot
put a group-less pattern in; `patternGroup`, which takes one
and answers what its first group captured (regex-tdfa's `match` at the
`(Text, Text, Text, [Text])` instance; `MutateTest`'s law case is the
receipt: the first group is the leaf's name, a name holding a colon
captured whole); and, inside the module, the group count the parser
checks (regex-tdfa's compiled `regex_groups`). The example's value is
anchored at the line's end, with tasty's optional timing, so a passing
leaf whose own name holds `: FAIL` never matches. The size limit asked
for seven modules from five files, each split by topic in a pattern the
tree already had: `Process.hs` crossed it with the bounded run, so the
`/proc` identity readers went to `Process.Identity`, the failure sum to
`Process.Failure` (as `Git.Failure`) and the signal stop with its
handlers' signals to `Process.Signal`, since the module stood near the
limit before the handlers; `Git.hs` crossed it with the worktree
writes, so the longer argument lists went to `Git.Internal.Arguments`;
`Render/Stop.hs` stood at the limit and the readers' new import crossed
it, so `ps`'s stop builder went to `Render.Stop.Ps`; `Profile/Types.hs`
crossed it with `MutateProfile` and `patternGroup`, so the pattern type
went to `Profile.Pattern`; and `Mutate/Types.hs` crossed it with the
mutate types' records (the skipped paths and the leftovers among them),
so the refusal and error sums went to `Mutate.Failure`.

The entries engaged, one each:

- "The budgets land at 31 of 31 words and 14 of 16 flags": the one-word
  command and the mutants file, no flag.
- "`--dry-run` and the printing interpreter are for what posts to
  GitHub": `mutate` posts nothing to GitHub, so it has no `--dry-run`:
  the worktree writes nothing to the checkout's files; it is registered
  in the repository (`git worktree list`), its files the tool's own,
  removable by one git command the help names.
- "The detached start makes the log's directory, and launch's record
  wait is the profile's bound": its refusal of a constant bound is
  departed from for four named constants, each with its reason:
  `unmutatedMultiple` and `limitFloor` (above), `unmutatedLimit` (a hung
  unmutated suite would otherwise hold the run forever, and nothing
  outside the tool ends a child; an hour is past the longest suite run
  observed, 155 s, an earlier tree's cold unmutated run of this
  repository; a suite past an hour is UNCHECKED, the first such run
  recording it) and `killGrace`
  (a build or a runner ends cleanly on TERM in the common case, and KILL
  is for the hung; the grace is the leader's, the program the profile
  names, and a member still running when its leader has ended on TERM
  is sent KILL at once, the cost named in the Doubts); the limit itself
  is derived.
- "A signal-killed command exits as the shell shows it, 128 plus the
  signal": timed out is decided from the bounded run's own `Killed`,
  never the exit code; a stop of the tool by TERM, INT or HUP mints no
  code at all: the tool dies by the signal, and the shell applies that
  entry's rule itself.
- "`scan` reads the tracked files as they are on disk": the status rows
  are taken as on disk and the other kinds skipped.
- "No profile for the origin, and no `[gate]` table, are profile errors
  naming what to add": the `[gate]` requirement, for the log dir.
- "What review round two found in the census commands": its refusal of
  a figure in the help (the contract keeps the figures out), for the
  limits' figures.
- "A gate name is one word": the mutant name's bound follows its
  reading of the file name's limit (above).
- "Profile values stay `Text` until each consumer lands": `[eval] wait`
  is parsed and not read by `mutate`: the suite command's home is
  `[mutate]`.
- "A flag may narrow a report to the items that still need the agent's
  action": the per-mutant `arguments` and `repeats` live in the file,
  not in flags.
- "`ps` counts the processes it may not read, and leaves out kernel
  threads and processes gone mid-read": the leftovers reuse `ps` with
  its count, carried as `ps` labels it, machine-wide, and never in the
  verdict.
- "The gate's supervisor starts its command through the process
  library, not typed-process": the bounded run is the first operation
  that ends a child; `runLogged` and the supervisor are unchanged.
- "The watch's four flags are decided scope" and "The census command
  line: `scripts [DIR]`, `commands [SESSION...]`, no flag, the session
  parse lifted": the no-flag line with an argument.
- "`Files` answers a path's kind without following a link": the
  overlay's kind read, the overlay being the checkout's changed files
  copied into the worktree.
- "A file still there after its removal exits 5": the restore's
  read-back, and each removal's.
- "Failures are returned in `Either`, never thrown": a stop of the tool
  by a signal is no failure of an operation (nothing is rendered and no
  exit is minted; the tool dies by the signal), so no `Either` carries
  it; the throw is how the runtime reaches a thread blocked in a
  foreign wait (the bounded run's `waitForProcess`: base's
  `Control.Exception` page, `throwTo`, says a foreign call annotated as
  interruptible is made to return by a `throwTo`; that `waitForProcess`
  is such a call is UNCHECKED, the process library's page saying
  nothing of it, and `ProcessTest`'s interrupted-wait case is the
  observation), which no returned value can interrupt; the one catch
  that ends the stop sits at the top, in the wiring's `Finish`, since
  the stop must unwind every handler on its way (the wait's, which ends
  the group; the grace's catch, which rethrows after KILL and the reap),
  which a value returned from the wait could not do while the wait
  blocks. That entry's Refused line, "throwing in the wiring alone (a
  throw with one catcher is an `Either` with extra steps)", speaks of a
  failure a wiring would throw and catch in the place of an `Either`;
  this throw's one catcher is the wiring's too, and the difference is
  the unwinding: an `Either` cannot leave a blocked wait, where the
  throw does.
- "A usage page for gate and ps shows one real session beside the help":
  the help to the contract.
- The Errors law's "no library exception, and none of its wording,
  crosses the boundary": departed from, as the profile's parse departs
  from it (`Profile.Internal.Toml`, the one home of TOML errors in the
  tree): the mutants file's parse error carries toml-parser's own line
  as written, its position and the key it names, since a restatement in
  the tool's words would print the position and the key again beside
  the parser's own line, a second copy of the parser's reading to keep
  in step; this entry records the departure with that reason.
- The Output law's timed-wait line: amended here, above.

#19's asks: 1, 3, 4, 6, 7, 9, 11 and 12 built as asked (the list, the
limit and timed out, untested, the filter, the repeat count, the
leftovers, the refusal before any run with every bad mutant named, the
survivors file); 8 (the restore verified byte for byte) built where it
has a subject (the worktree's file, bytes and kind); 2 (the source
restored on every exit path), 5 (a refusal on foreign changes or a
stale backup) and 10 (the build tree rebuilt from the restored source)
met otherwise, by the worktree (the checkout is never written, so no
restore, no backup and no rebuild of its build tree is needed); 13
(the restored file's time touched) met otherwise, by the copy's and
the restore's fresh modification times; 14 (the failing test's message line
beside its name) left out, a re-scope of #19 on the null, the third of
the four grounds of An issue's design, part 3, in
`docs/agents/process.md`: the simplest alternative, use what exists,
stands, since the per-run log holds the message one read away, and a
second line form would be a second profile key. The design round ran on
a ticket run, a departure from the pages, which give the round to a
feature issue (the design round paragraph of the Review table section
of `docs/agents/process.md`): the ticket claimed a feature issue whose
asks the ticket's own comment routed to the design gate, so the round
served the issue's asks; the pages are not changed, since this run is
the first case seen of a ticket claiming a feature issue, and a page
rule written from one case would guess at the next; the entry records
the case, and the next such run writes the rule with two. The review
rounds' rulings and spikes live in the run notes of the session that
ran this ticket's review rounds (the ruling session), outside the tree,
and this entry carries what binds the tree.

The review rounds' rulings and the builder's defaults, each with its
reason: an overlapping text (`aa` in `aaa`) counts every place it
starts, so it is refused as not unique rather than read as one
occurrence whose replacement would be ambiguous (the builder's default);
a worktree that is not isolated prints no next command, since no one
command clears both a plain directory and a registered worktree, the
stop naming both removals (the review's ruling).

Refused: `mutate run --file --from --to` (a group of one leaf spends a
word on no distinction, and three flags the budget has no room for);
`--keep` and a copy removed after each run (the worktree is kept by
design, for its build tree); `git archive HEAD` as the tree (the
uncommitted edit and the untracked test module missed); a plain copy of
the tree (no `.git`, so the suite's git calls reach the enclosing
repository); an edit of the checkout with a restore and a backup (a
stop the tool never sees leaves the mutant); copying every file, or a
link, a directory or a submodule (the worktree's checkout of `HEAD`
holds each as git makes it; `scan`'s entry refused following links and
submodules); a JSON list of mutants (code fragments carry quotes and
backslashes, which TOML's literal strings hold unescaped); refusals one
at a time (a reused list with two stale texts is fixed in one round);
`gate launch` alone (it runs a command; nothing applies, classifies or
undoes a mutant); a time limit from a profile key or the file (a knob
no one asked for); a `Signalled` exit or the exit code as the sign of a
timeout (the bounded run's own `Killed` says it); a default log dir
(the `[gate]` entry); `[eval] wait` as the suite command (a key read by
two commands with two meanings); a restore, a backup and a rebuild for
the checkout (never written); the restored file's time touched as a
step of its own (the copy's write gives it); the failing test's message
line (the re-scope above); a `Mutation` name for the types (the tree's
word for a GraphQL write); a poll in place of `timeout` for the limit
(the design round's ruling: a poll of the process table reads a
zombie, a child ended but not reaped, as live, so every mutant would
time out; the bounded run's bound around the reap sees the real end);
an uninterruptible mask over the group's end (it would hold the grace's
timer until the leader exits on its own, so KILL would never come for a
leader that ignores TERM: the review's masked tree ran to the sleep's
end); a wait on the group's end in place of the leader's (no blocking
form waits on a process that is not a child; the alternative is a
timed poll of the process table beside the fenced `threadDelay`, a
second mechanism); a lock on the worktree for the run's length (the
Doubt below
names the window and its signs; a lock file would be a state file, and
the design keeps none); a next command for the not-isolated stop
(above); a figure of a limit in the help (above);
`copyFileWithMetadata` for the overlay (it keeps the checkout's older
modification time, so a build tool judging by it keeps a stale build);
a mutant whose replacement equals its text read as an unchanged write
(the Errors law's first clause would report it as unchanged, a write
equal to what is there; `mutate` departs from that clause here, since
a mutant that changes nothing would read as a survivor, the receipts'
silent no-op case, so it is a pre-check refusal, and this entry
records the departure with that reason); a two-constructor
outcome, caught or survived, as the ticket's block held (a hang, a
build failure and a race have no name there); a prune of the
repository's worktree list before the add (it drops the record of every
missing worktree of the user's repository, a write beyond the tool's
own files; a worktree on an unmounted device is kept only by `git
worktree lock`); the prune's remedy named in the stop alone (the run
would stop every time until a hand pruned); exit 3 for a mutants file
that is not UTF-8 or does not parse (the file is the call's argument
and part of no write, so its fault is a usage error; the pre-checks
judge the checkout's files).

Doubts: a second run started in the window from the first run's read of
the processes running under the worktree to the first run's end
(between that read and the first suite run, or between two of its suite
runs) passes that check and resets the worktree under the first; the
signs that fire: the other run's suite on a leftovers line of the first
run's report, the first run's named logs emptied by the second (a log
the report names that is not there), and the second run's unmutated run
failing on the first's mutant; no lock is built, since a lock file
would be a state file, which the design keeps none of, and the read of
the processes running under the worktree at the start is its check. The
contrast with the entry "launch's record wait ends in 6, not 4, and a
live supervisor without a record refuses a second launch": that entry
moved its marker (a marker: what a second run's start-up check reads
to see the first), the supervisor's header line, ahead of its slow
tree-state read and left a window of milliseconds, and refused a lock
for its own reason (one more file for `forget` to remove, with the same
window at its own creation); `mutate`'s marker, a suite process under
the worktree, comes after the reset, the clean and the overlay, so its
window spans the run, and the signs above are what shows it. The
limit's multiple has two receipts, this tree's live runs of 2026-12-27
(above): a cold unmutated run (129 s, a limit of 387 s, the mutant's
run after it 43 s) and a warm one, the incremental run later runs make
(41 s, a limit of 123 s, a mutant's warm run 43 s, about 1.05 times
it); a mutant of a
widely imported module may honestly rebuild past three unmutated runs
and read as timed out, a verdict that does not fail the run, so a real
survivor can hide there; the tripwire is a timed-out run whose log
shows the build still running, which the next such run records. The
worktree's first build is cold, and a build directory outside the
worktree (shared across worktrees) takes the mutant's build and is not
reset by the tool, so a suite whose build directory lies outside the
worktree sees stale builds; the help says to give the suite one inside
the worktree. A filter
(the mutant's `arguments`) that selects no test reads as a survivor,
since the suite exits 0 with nothing run (UNCHECKED: the first such run
records what the runner prints, the survivor's log one read away). A
kill mid-build may leave the worktree's build tree in a state the next
build cannot use, read as an untested mutant after a timed-out one; the
grace before KILL is the leader's alone, so a leader that ends on TERM
at once (a shell, as the signal case's leader does) while a member
builds has the member killed
with no grace, and the sign would be a build directory left
half-written, rebuilt by the next run's unmutated run (UNCHECKED: the
first such pair records it, and the untested line names its log). A
failed hedgehog property's
leaf line is unchecked against the `failed-test` pattern (UNCHECKED:
the first observed failure records it; a miss reads as untested, which
fails the run and names the log). A suite that reads an ignored file of
the checkout (a local config the build needs) runs without it in the
worktree, since ignored files are not copied over; a project whose
suite needs one gives its suite command a step that copies the file in
or points the build at it (a path under the checkout, read at the
worktree's run). A KILL or a QUIT of the tool, which the handlers do
not catch, leaves the suite's group running; the next run refuses (exit
3) naming its pids. The leftovers
are listed and never ended; the reader ends them by pid before the next
run, which refuses while they run. No `docs/use/` page in this change;
the close files its ticket.

## 2026-12-28: A re-pass groups its law readers into the code laws' and the prose laws', its readability pairs by the kind of file, its own-read rows share one reader on a large delta, and the body's column head carries the delta's size

A re-pass starts fewer readers. Its law pass reads the documents the
delta's paths name, derived as before from the paths column of the
Read-first table of `AGENTS.md`, the every-round set in every list, by
three readers at most: one over the code laws the delta marks, one over
the prose laws it marks, and the decisions reader. Each of the three
reads `AGENTS.md` whole as its first document and holds the delta
against `AGENTS.md`'s laws, so `AGENTS.md` has no reader of its own in
a re-pass, and the earlier rounds' reports of the `AGENTS.md` law
reader go to each of the three. The code laws and the prose laws are
defined once, in the law pass row of the review table of
`docs/agents/process.md`, by the table's paths column: a code law is a
document of the Read-first table whose paths cell names `src/`, `app/`
or `test/` by name, where the every-round rows' every path and every
change name none (today the architecture, cli and testing pages); a
prose law is every other document of that table's Read first column but
the decisions log (today the writing, process and briefs pages). So a
new topic page is a code law or a prose law by its paths cell, and no
list is kept by hand. A group none of whose documents the delta marks
starts no reader: the prose laws' reader and the decisions reader run
on every re-pass, since the writing and process pages are in the
every-round set and every change engages the log; the code laws' reader
runs when the delta carries a path a code law's cell names. Their lane
names are `law-code`, `law-prose` and `law-decisions`. Round one and
the design round keep one reader per document. The matrix's law pass
row is the one home of how many law readers each context starts and
over which documents; the law pass row of the review table keeps the
definitions of the two kinds of law and the derivation, and points at
the matrix's row; the law pass sentence of `AGENTS.md` and the process
page's opening carry no count.

The readability row of a re-pass starts a group per kind the delta
edits, a kind split by the read-whole bound below, a pair per group in
a ticket run and one reader per group in a sweep run, as before. A kind
is the files one instruction reads, the instruction naming its audience
per file. The pages kind is the pages of the one-home law line
(`AGENTS.md` and the topic files of `docs/agents/`, the log excluded)
with `README.md` and `profiles/example.toml` beside them; its one
instruction names the audience per file, a session for a topic page and
`AGENTS.md` and a person for `README.md` and the example profile, and
the kind stays one group, one pair. The entries kind is the entries the
delta adds or edits in the log, read as the next session reads a
reason. The helps kind is each command whose rendered `--help` the
delta changes, with its `docs/use/` page, and a `docs/use/` page the
delta edits even with no help changed, read as the agent that runs the
command reads it. A kind the delta does not edit starts no reader, and
any other file (a module, a test) starts none, the law readers' and
adversarial's read covering it. A group is what one reader can read
whole, a signal of about four thousand lines, never a target: the
largest group one reader read whole in this run, its second round's
pages kind, held 3,898 lines by `wc -l`. Above the signal the session
splits the kind by file into groups under it, each group's lane named
as the briefs page's report item says and each group named in the
body's cell. Each kind's members are read from the delta, never from
memory. The pages kind's are the kind's files among the paths `git diff
--name-only` over the delta lists. The entries kind's are found by
mapping each changed line of the log's diff to the `## ` line above it
in its file, the reviewed commit's for an added line and the previous
round's reviewed commit's for a removed one, never one entry per hunk:
two edits three lines apart share one hunk (the adversarial reader's
spike in this run's second round). The helps kind's are the commands
whose `--help` renders differently from the reviewed commit's build and
from the previous round's reviewed commit's build, the two ends of the
delta, with the `docs/use/` pages the delta edits. No member is derived
from the modules a path falls under, since the shared spec module, the
exit list, the profile's bound and a group's counts module all render
into helps. The script that generates the briefs, where the session
keeps one under the run notes, makes the lists; else the session runs
the same reads. An unsplit kind's lanes keep their names,
`readability-pages-a`, `readability-entries-a`, `readability-help-a`
and their `-b`; a split kind's lanes take the part the report item
gives.

In a re-pass whose delta is larger than the session can read whole, a
signal of about a thousand lines, the rows the matrix gives the
session's own read and whose trigger the delta lights share one reader,
the rows' reader, named `rows`, in the place of the one reader per row
that round one may start. In a re-pass the rows' reader is a duty, as
the matrix's cells say, while round one's reader per row stays the
session's option. It starts on the delta's size, the readers
paragraph's figure, a signal in lines. Its brief takes, for each row,
the row's text and its re-pass cell of the matrix in its Seed slot, and
each row's documents in its Law slot, and the body's cell of each row
it read names it. Its reasoning effort is set at dispatch and named in
the body, as every reader's model is (Engaged, below). This is the
session's extension beyond the owner's word: the word counts these rows
among a re-pass's readers and asks why nineteen. Each re-pass of the
previous ticket's run ran 19 lanes, 16 readers and 3 auditors, and
three of the 16 were own-read rows' readers (decided scope, test
honesty, and the shape check with the coinage report). The sharing is
of the same kind as the law pass's grouping, one read over one delta
with several texts to hold it against.

The pull request body's review table gives each re-pass column a head
carrying the count of files its delta changes, `rr2 (48 files)`, so an
audit reads reader counts against delta sizes with no second table. In
a re-pass's column the law pass cell names the law reader that read
each document, and the rows' reader's cells are as the paragraph above
says. Section 2 of The pull request body, on the process page, holds
these, and the opening paragraph of the process page's Review table
section points at it for the head. The re-pass paragraph of the process
page is now the one home of a re-pass's read: the delta is read whole
and the diff for context alone; a law reader's documents are read
whole, as in every round; a readability reader reads its group whole
(the pages kind's files, the entries kind's entries, the helps kind's
rendered helps with their pages), its stops being the delta's lines,
and a stop on an older line its read reaches is reported under
JUDGMENT; coherence's reader reads the pages whole. The first clause
lived alone in the reader template's diff line before, and the rest is
new; the diff line now carries the widened sentence verbatim with a
pointer at the paragraph, by the one-home law line's exception (a). The
review table's opening paragraph defines the delta, at its first use on the page: the diff from the
previous round's reviewed commit to this round's. The sentences that
counted one reader per document now give the readers by round or by
pointer: the law pass sentence of `AGENTS.md`, the process page's
opening and its law pass row, the briefs page's sentence on generated
briefs, both copies of its Law slot, the lane names, and, in the reader
template, its opening line, its Re-pass, Seed and Scope slots, and four
of its reasons: the Re-pass slot's, the scope's, the readability
pair's, and the reason on the rows the table gives no reader of their
own, with their reader's Seed.

Reason: the owner's word, 2026-12-28, verbatim: "why 19 lanes, re-pass
should do deltas unless their review needs to be holistic across the
PR, laws could be grouped up depending on diff size so we're not
kicking off 19 lanes". A second word the same day: "i think you can do
a bit less grouping, like instead of defaulting to 1 reader, have like
minimum 5 - still much less than 19 for every single change. and
readers can drop out of future rounds if no longer necessary". And a
third, the same day: "less could e justified depending on PR content,
like docs only changes don't need code laws reviews do they". The
receipt is the previous ticket's run, the mutate command's, whose three
re-passes, its rounds two to four, each ran 16 readers, 3 auditors and the collator over deltas
of 48, 43 and 37 files, each mixed (code, tests, pages and entries) and
each marking all eight law documents. The eight law readers cost
$31.97, $31.99 and $28.37 of each re-pass's $64.50, $72.36 and $68.25 of
reader spend (50%, 44% and 42%). Each re-pass found one HIGH. The
second round's was found by three law readers alone, the readers of
`AGENTS.md`, the process page and the writing page; under this grouping
those three documents are the prose laws' reader's, `AGENTS.md` being
every grouped reader's, so one grouped reader holds all three. The
third round's was found by five readers, two of them law readers. The
fourth round's took its HIGH grade from the testing page's law reader
alone, while three readers outside the law pass and the decisions
reader found the same defect at MED. So each re-pass HIGH of that run
was found by three or more readers or by a reader outside the law pass.
The grouping drops no document, so that receipt bears only on which
other readers found each HIGH. Whether one grouped reader would have
found the second round's HIGH, which three per-document readers found
and no reader outside the law pass, is a judgment the receipt cannot
settle (a Doubt below). The ticket's
block gave its cost as about 21M reader tokens against 4.5M for the
five builder lanes: those figures are the harness's per-agent context
sizes (each agent's last call's context, summed), not spend. Priced
from the transcripts' usage at the prices read on 2026-12-28 on the
vendor's pricing page
(https://platform.claude.com/docs/en/about-claude/pricing), the readers
cost $302.71 across the run's five rounds (the design round, round one
and the three re-passes), the builders $258.39, the
collators $21.81, the other lanes $16.06 and the session itself
$343.71: the run's $942.68.

The kinds are the readability grouping's unit, since a kind is the
files one instruction reads. That instruction names its audience per
file: for the pages kind a session for a topic page and `AGENTS.md` and
a person for `README.md` and the example profile, for the entries kind
the next session reading a reason, and for the helps kind the agent
that runs the command. The previous ticket's re-passes already ran three such
pairs, where the row said one per page or help the delta edits, and
each pair found stops of its own kind in every round (first readers'
stops per re-pass: the entries 18 to 20, the pages 12 to 25, the help 3
to 7). Its one slip came from a group typed by hand: the second round's
pages reader was not given the writing page, which its delta edited by
four lines. The slip reached no reality as the Words define a miss (no
red check, no revert, no reopened ticket), so it is no miss, and the
miss loop row counts zero; its mend is the derivation the row's re-pass
cell now writes, each kind's members read from the delta by named
reads. Seen on the slip by this run's read: the pages kind's derivation
over that round's delta lists eight members, the example profile among
them, where that round's typed list held seven; the writing page is the
one missing. The lists are read from the delta, never written from
memory, since no test in the tree would catch a list written from
memory, the script being run-notes machinery outside the tree. Issue
#113 asks that one reader
per page be weighed against the null of the pair where the delta's edit
to a page is small, with the rounds' counts as receipts. Weighed here,
the pair stands: the previous ticket's auditors added 8, 4 and 6 stops
over the pages in its three re-passes and 9, 10 and 11 over the
entries. That receipt counts the auditors' stops per round over the
pages group and the entries group, not per page nor by the size of a
page's edit, of which that run kept no count; so the issue's small-edit
case is weighed on the log's receipt (the re-pass entry's 27 auditor
stops beside 58) and the readers' entry's reason alone, both entries
named under Engaged below. This run's body records each readability
reader's count per file in round one and per group in a re-pass; a
count per file in a re-pass, which the small-edit case needs, is for a
later run to keep. The lever on cost is the group, one pair over every
edited page of a kind up to the read-whole bound, whatever their
number, not the auditor. The pull request closes that issue: its ask
was the weighing, through the matrix and an entry, and that is done
with its gap named.

The triggers are what drops a reader from a later round, as the
owner's second word asks ("readers can drop out of future rounds"):
each group's trigger is the delta's paths, read as the matrix says. No
number of readers is written, though the second word names five: the
Process law of `AGENTS.md` ("A number is a signal for a reader, never
a target") and the refusal of "a vote per row on whether to run it" in
the entry "Two run tiers, a filing rule for small findings, the theorem
read at milestone closes, and a shipped design section stops being
patched" make the count the sum of the triggers the delta lights,
never a figure a session fills; the third word says the same of
content. On the receipt's deltas the rule gives 9 readers and 3
auditors where 16 readers and 3 auditors ran: a mixed delta that edits
pages, entries and a help, large enough to take the own-read rows to a
reader, starts the 3 law readers, adversarial, coherence, the rows'
reader and 3 readability pairs. A delta that edits topic pages alone
(none of `README.md`, a usage page, or a code law's own page) starts
the prose laws' reader, the decisions reader, adversarial, coherence
and one pair: 5 readers and 1 auditor on a delta the session reads
whole, 6 readers and 1 auditor with the rows' reader. A code-only delta
with no help and no page starts the code laws' reader, the prose laws'
reader (the writing and process pages are every-round), the decisions
reader and adversarial: 4 readers and no auditor on a delta the session
reads whole, 5 with the rows' reader.

Five departures from the ticket's block, each with its reason. The
first: the block grouped the law documents by the diff's size, one
reader under about twenty files and two above, with `AGENTS.md` among
the code laws and the decisions log among the prose laws. The grouping
here is by content alone. The receipt covers mixed deltas of 37 to 48
files, each re-pass HIGH found by three or more readers or by a reader
outside the law pass (above), while a smaller or a docs-only delta
triggers fewer groups by its paths; so a file-count threshold would be
a second rule for the same thing, with no receipt under twenty files.
`AGENTS.md` is in the every-round set and read whole by every law
reader, so it belongs to no group. The decisions reader keeps its own
lane: its read is by heading, over the Refused and Doubts extract and
against the entries whose titles name the delta's places, a method no
other document has. Four MED findings it found alone, in the third and
fourth rounds, read as coming from that extract (a reading of its
reports, not a claim for every re-pass), and the prose laws' reader,
over three pages and `AGENTS.md`, would have to make that extract
beside its pages. The block's "one reader per document only for a
round-one read of a large diff" is a reading taken, not a departure:
round one at one reader per document whatever its size, since a small
diff's round one marks few documents by its paths and needs no second
rule; round one's six HIGHs came from adversarial, test-honesty and law
readers in combination, the law readers of `AGENTS.md`, the cli page
and the log among them, and the receipt is of re-passes alone. The
second: the block gave the readability row one pair when the delta
edits fewer than three pages or entries and a pair per group above. The
kinds give a group per kind, one pair over the pages however many up to
the read-whole bound, one over the entries and one over the helps; so a
delta that edits one page and one entry starts one pair under the
block's count ("fewer than three pages or entries", counted together)
and two here. The reason is the kinds' (above): an instruction per
kind, not an audience per kind. The third: the block reads the owner's
third word as "a docs-only delta triggers the prose laws (writing,
process, briefs, decisions by heading) and no code-law reader
(architecture, cli, testing)". Here the Read-first table's paths
decide: `README.md` and a `docs/use/` page mark the cli row, and a code
law's own page marks its row, so a delta that edits one of them starts
the code laws' reader with that page among its documents. That read is
right, since the cli law governs the README and the usage pages, and
the owner's word is read as a delta that marks no code law starting no
code reader. The fourth: the block's first bullet keeps the shape check
and the coinage report reading the whole change on a re-pass, where the
matrix gives both the delta's new shapes and nouns, since a shape or a
noun the delta did not add was read by the round that saw it, and the
body's section 3 lists every shape of the whole change at the close.
The fifth: the block's first bullet runs a re-pass's lanes
delta-scoped only, keeping a whole read for coherence, the shape check
and the coinage report alone. Here a readability reader reads its group
whole, so its read is whole while its stops and its findings are the
delta's: a stop needs the lines around it, and the previous ticket's
re-pass pairs read their pages whole.

Engaged. The entry "One home per enumerated list, the page budget per
page, and the law pass by the Read-first table" priced the law pass at
one reader per document and gave the page budget its reason, each page
one reader's whole read. That reason bounds a round-one reader's read,
one page and `AGENTS.md`, and so a page, and the budget stays per page.
A grouped reader's read is three pages and `AGENTS.md`, about 3,200 to
4,100 lines beside the delta, which the reason does not bound: a Doubt
below, with the body's counts per round and the audit's read against
the delta's size the receipt to come. That
entry's refusal of a reader list typed by hand per round holds: the
groups and their documents are derived from the table's column, and the
readability groups' members from the delta. The refusal of "a vote per
row" (above) holds: each group starts or drops on the delta's paths,
and the rows' reader on the delta's size, the readers paragraph's
figure, a signal in lines. The entry "A review's readers run on a model
other than the builder's" (the readers' entry) kept the effort high for
the two lenses whose job is to doubt (adversarial, test honesty) and
medium for the rest. The entry "The re-pass's rows and cap, the
readability grain, one brief file per lane, the session's lane duties
and the context floor land on the pages, from the first issue run" (the
re-pass entry) refused "the readers' model fixed on a page (a cost the
owner sets; the pull request body names it instead, so an audit can
weigh a round)". That refusal holds for the rows' reader's effort: no
page fixes it; it is set at dispatch and named in the body's review
table, as every reader's model is. This run set it high, the readers'
entry's setting for the two doubting lenses, since decided scope and
test honesty are its rows on most large deltas and one reader takes one
setting; the body names it. The refusals of dropping the readability
row's second reader hold, engaged by the weighing above, which keeps
the pair: the readers' entry ("the audit is the law's, the model is the
lever"), and the re-pass entry, which refused "one readability reader
per page in a re-pass, no auditor" against its second round's 27
auditor stops beside the first readers' 58. The
re-pass entry's Doubt that more than ten files may be the wrong
readability grain no longer bears on a re-pass, whose grain is the
kind, not a count; for round one it stands. The paragraph on readers of
the process page, one reader per own-read row on a large diff, is kept
for round one, an option there, and gives a re-pass one shared reader,
a duty on a large delta. The Doubt of the entry "The
process sections move to their own page, and a text finding carries its
replacement" that each new law document adds a reader to every law pass
holds for round one; in a re-pass a new page joins a group by its paths
cell.

Supersedes, in part: the readability cell of the matrix's re-pass
column as the re-pass entry above set it ("per page or help the delta
edits") and as the entry "A reader names its repository by `-C`, a lane
mends a red its edit raised on an older line, the design round fills
every slot and keeps its reviewed text, a split that waits on another
issue is a fourth ground, a second issue an issue session's text covers
is an overlap claimed by no rule, its shared need built as the first
issue's own ask, the handoff commits through `commit`, and the merge law
runs through `pr update`" grouped it above ten pages and helps, now a
group per kind, split by the read-whole bound; that entry's bound, a
group being what one reader can read whole, stands, now with its signal
of about four thousand lines: the grain changes, not the bound; for
a re-pass, the law pass of the entry "One home per enumerated list, the
page budget per page, and the law pass by the Read-first table", one
reader per document, now one reader over the code laws, one over the
prose laws and the decisions reader; and, for a re-pass, the paragraph
on readers' one reader per own-read row on a large diff, now one shared
reader.

The pages touched were over their 650-line budgets before this change
and grow by what the rule needs: `AGENTS.md` from 992 lines to 994,
`docs/agents/process.md` from 1215 to 1239 and `docs/agents/briefs.md`
from 1618 to 1696, by `wc -l`; nothing is trimmed to fit, since the
entry "A reader names its repository by `-C`, a lane mends a red its
edit raised on an older line, ...", named in the Supersedes paragraph
above, refused a trim of any page to its budget.

Refused: a readability reader without its auditor in a re-pass (the
shape issue #113 weighed; the re-pass entry's 27 and 58 and the
readers' entry stand, above); a number of readers written as a
floor (a number is a signal, never a target; the count is the triggers'
sum); a
file-count threshold for the grouping (the content triggers the groups;
the receipt covers 37 to 48 files, and a smaller delta triggers fewer
by its content); the law readers' grouping and the readability groups
by kind in round one or in the design round (round one's diff is whole
and new, and the receipt is of re-passes alone; the design round reads
a decision text no round has read before, as round one reads a diff,
and has no re-pass); a
judgment per lane on which reader runs (the triggers are the delta's
paths); the decisions reader merged into the prose reader (its extract
is a read of its own, and the four MED findings it found alone in the
third and fourth rounds are read as its extract's); a reader list, or a
readability group's files, written from memory (the second round's
pages reader was not given the writing page so).

Doubts: the receipt is one run's three re-passes, all mixed and all of
37 to 48 files, so a re-pass that edits pages alone and a delta outside
37 to 48 files are untested; a grouped reader reads three pages and
`AGENTS.md`, where the page budget's reason bounds one page and
`AGENTS.md`, and its attention per document is unmeasured: under the
grouping the second round's HIGH, which three per-document readers
found, rests, for the process and writing pages, on the prose laws'
reader alone, and, for `AGENTS.md`, on each grouped reader that ran,
and the fourth round's HIGH grade, which the testing page's reader alone gave, would rest on
the code laws' reader with three pages in its read, and whether either
would be found or graded so is unmeasured; the rows' reader's several
texts (up to six rows) in one read are unmeasured, the body's cells per
round the receipt to come; whether, when the delta changes a help and
its `docs/use/` page beside pages of the pages kind, the helps pair
should fold into the pages pair, one pair then holding two
instructions, is open; the
session's own cost ($343.71 of the run's $942.68) is outside this rule.

## 2026-12-28: A second wording sweep: two hundred and twenty-six lines, two hundred and twenty-three applied by four lanes, twenty sites widened, three left out

A sweep run over the second wording ticket's two hundred and twenty-six
lines, each a sentence a cold reader read twice or a false or incomplete
statement, with its rewrite, filed at two closes (the first wording
sweep's review and the mutate command's close): two hundred and
twenty-three land, twenty sites beyond the lines' own are widened, and
three are left out. No behaviour changes, no help string, no golden; one
printed string changes (below). The receipt is the flake check, green in
each lane's checkout and on the landed tip, which the pull request's
required check runs again. Reason: the filing rule of the close checklist
(`docs/agents/process.md`) sends a one-line wording fix to a sweep
ticket, and the sweep tier takes the ticket as one pull request; each
fix serves the law its line names, most of them the plain words rule of
`docs/agents/writing.md`, Prose, and the one-clause and intrinsic-facts
rules of its Haddocks list. The build ran as four builder lanes with
write sets disjoint by file (`AGENTS.md` with the writing, architecture
and briefs pages and the gate usage page; the cli and testing pages with
the README and the example profile; the process page; the modules and
test files), each in a checkout of its own, landed by rebase and
fast-forward, since two hundred edits outrun one lane's context; the
pages lanes ran the doc lint and the flake check and no cabal build,
test, hlint or fmt step, by the Git and gates law's "the gate matches
what the diff can break", a departure from the builder template's
dev-loop line that the template does not yet allow for (Doubts).

Seven lines move or state a rule, each with its reason. The sentence "An
item routed to the owner quotes the ruling that makes it the owner's;
without one it is the project's call" moves whole from the end of the
hold-on-merge paragraph of `docs/agents/process.md` to the owner's line
paragraph, since it is about routing in general; the decided-scope row
and section 4 of the body table keep their own copies, each stating the
row's duty. The design round's count (`Design rounds: <n> since #<M>, <k>
amended`) and its rule that retires the design round once two sweep
runs' windows held design rounds and none amended move from a cell of
the readings table, which only an issue session reads, to the design
round paragraph of the Review table section, the cell pointing there;
the rule is scoped to a sweep run of the issue queue, as the cell was, so
no ticket sweep gains a duty; the move serves plain words (a rule found
only in a cell of the readings table is read by no project session), not
the one-home law line the ticket's line cited, since that line binds a
list written in more than one place and this rule sat in one. The
readability row's auditor sentence gains a pointer at the matrix's
readability row for which runs have the second reader; no auditor is
dropped anywhere. The theorem-read row and part 3 of An issue's design
now say the sweep run's read files no split and names one among the
re-scopes in its body, the split being filed by the session that later
makes the re-scope; the page had left that open. The claim rule's step 3
names the lost claim's outcome per kind of work: an issue session picks
again, as the page said; a ticket session skips the ticket as the
pickup's-half table says (the line's own pointer, the readings table,
was the issue session's); and a session whose work is a change with
neither ticket nor issue, a case the page had left open, holds no claim
on the lost issue and goes on with its change, naming the issue in its
pull request body's section 4 as an overlap it did not claim, with no
`Closes #M`. The Writes section of `docs/agents/cli.md` now says a dry
run exits as the real run would before its write: 1 or 3 where the real
run would end so, 0 otherwise, a run with nothing to send included,
which `pr update --dry-run` already did (exit 1 for no merge base or a
held term, 3 for a refusal); the entry "A pull write answers the request
it did not send, built once for both interpreters" stands for every dry
run that reaches its write. The narrower module set
`Console.AgentSessionTools.Command.*` is named "the command wiring
modules" wherever a page or a haddock means it (`AGENTS.md`, the
architecture and testing pages, `ModuleRulesTest`, the dispatch table and
the `pr` input module), taught at its first use on each page; "the wiring
modules" keeps the Words list's sense, every `Console.*` module. Two
builder defaults the session accepted state a rule too: a readability
reader with no pair takes no letter in its lane name
(`readability-briefs`), and a build lane counts its bug fixes for its
red-first logs in the order its decision text asks for them. Two
restated lists stand under the one-home law line's exception (b), a
definition restated, each with its pointer at its home on
`docs/agents/process.md`: the commits that carry the last commit
message's items, in the Words list's run notes item, and the matrix's
columns, where the paragraph under the Read first table teaches the
matrix.

The lines left out, each with its reason: the State item's pointer in
`docs/agents/cli.md` (the page already points at the `updates/<pr>.json`
item); the close checklist's filing sentence of `docs/agents/process.md`
(it already reads "goes by the filing rule below"); and the briefs page's
"every entry the range adds" (gone from the page, the four slots reading
the singular). Two lines are half moot: the count of the commands block
under the readings table (two, as the page says; the line's "three"
predates a removal), its other half applied (the paragraph names the
command that saves); and the owner-routing line filed twice from two
reviews, served by one edit.

The widenings, the same phrase or the same defect at sites the line did
not name, fixed in the same edit:

- the owner's word as a block's stand-in at the Words list's block item
  of `AGENTS.md`, beside the run item;
- the same stand-in at the change-with-neither bullet of
  `docs/agents/process.md` (The two queues) and at its three sibling
  sites on that page: the decided-scope row, the handoff's message list
  and section 1 of the body table;
- the conflict-steps resumption wording at the hand path's "By hand"
  twin;
- the marked row name `one run per session` at the two `briefs.md` sites
  and the two `process.md` sites, beside the `AGENTS.md` site;
- the pathspec bullet's exceptions named at conflict step 1 (the first
  exception), beside the bullet, which counts three since the review
  (the third being conflict step 5's amend);
- the term "command wiring modules" at `AGENTS.md`'s What-a-change-adds
  item, the architecture page's `Main` bullet and the three
  `src/Console/` sites (the dispatch table's header and `dispatch`
  haddock, the `pr` input module's header), beside the sites the line
  named;
- the `docs/agents/decisions.md` bullet of the Every brief law item,
  gaining "(a readability reader has none)" so the reader template's new
  `none` arm stays equal to its home;
- a check named on the Waiting section's first bullet of
  `docs/agents/cli.md`, beside the three bullets the line named, so the
  page's opening sentence (each rule says where it is checked) holds;
- "then one next line when one exists" at the general stop-line rule of
  that page, beside the `pr open` bullet;
- the pointer in the paragraph under the readings table that names the
  three reads of merged pull request bodies, following the design round
  count's move.

Each widened site carries the phrase its line names, so it is reviewed
against that line's text; a sweep line's fix at every site of its phrase
is that line's own fix, the sites named here, as the first wording
sweep's entry set it.

Eleven sites pair with a bullet of the public sweep issue #46 (the same
defect at the same site):

- the `without its marker` clause of the cli page;
- the derived-fixtures list name of the testing page;
- the quoting-case sentence of the testing page;
- the decisions reader's paragraph in the matrix's design-round cell;
- `withWait`'s haddock;
- the exit-1 comment of `Git.hs`;
- `GitExitedData.line`'s haddock;
- `afterReads`'s haddock;
- `commandPath`'s haddock;
- the dry-run exit sentence of the cli page;
- the rename exception's sentence of the cli page, and of the README.

Each is built here as the ticket's own line; #46 is not claimed, and the
pull request body names each pair so a personal session that picks #46
finds the defect mended; a bullet's further ask beyond the line (a
quoted verdict of each kind; `pr update --dry-run` printing no request;
a rename of `afterReads`; the help's and `Commit/Internal/Plan.hs`'s
copies of the rename exception) stays the issue's. Twenty-four more
bullets of #46 and four of #47 edit a sentence a line of this sweep also
edits, for a different defect; the sentence moved and the bullet's
defect stays its queue's.

Engaged, the Refused and Doubts lines the pickup's read found bearing on
a line's fix (none refuses one), each fix's standing beside the entry in
one sentence:

- "`commit` commits the named paths alone, refuses what a commit by path
  cannot do, and reads the commit back": the reconciliation of the
  conflict-step amend with the "never a bare `git commit --amend`" line
  moves to the first bullet of the Git and gates law, and its subject, an
  unpushed merge commit that `commit` did not make, is not the amend
  after `commit`'s exit 5 that entry refused; the commits `pr update`'s
  check names are still reworded by hand with no method named.
- "One home per enumerated list, the page budget per page, and the law
  pass by the Read-first table": the Words list names the commits whose
  messages carry an issue's or a change's run-notes name and leaves a
  ticket's run notes named on the ticket alone, so its Doubt on a held
  ticket's successor stands; both page-budget sites name the one figure
  it set, 650 lines per page, and no budget is raised; the coherence
  Scope arm of the reader template keeps its verbatim copy of the
  coherence row, now reworded on both, with the marker of the session's
  own duty outside the copied words.
- "`gate status` exits 4 while a gate runs, and prints a verdict line
  first": the usage page now says what that entry decided, exit 4 while
  a gate runs and 0 otherwise, `FAIL` included.
- "Two run tiers, a filing rule for small findings, the theorem read at
  milestone closes, and a shipped design section stops being patched":
  the second reader's new `none` arm is the sweep run's one readability
  reader, whose dropped auditor that entry engaged; a sweep ticket's
  tier is now named at the Debt cadence (a sweep run for a sweep ticket,
  a ticket run for every other ticket).
- "A second run on the owner's word, a hold on the owner's word, a
  session with no context figure, a lane's red on its own line, a row
  per disposition, generated briefs, the edit rule bound to the tree,
  the adversarial fallbacks in the template, the body's coherence read,
  the sweep line's number, a census verdict kept and the decisions
  reader's bound land on the pages, from the second issue run": the read
  of every generated brief for an earlier round's figure stands, an md5
  a read at this dispatch gives again being an expected hit; the
  reordered generator sentence keeps the files as the record and the
  script as how they were made; the body's read stays the session's own;
  the one-run row's shared `<run>` is reworded, not changed; the Census
  item's kept rule is split into three cases and a closure test with the
  same content, no session's closure kept and no cancel taken as
  settled; the hold's-stop row lists its one pushed case and the
  unpushed ones, adding no push under a hold on the push.
- "The re-pass's rows and cap, the readability grain, one brief file per
  lane, the session's lane duties and the context floor land on the
  pages, from the first issue run": both instructions on a wait the
  harness moved carry that entry's Doubt in their own words (the closing
  line one spike's observation; the first line alone at the bound how
  such a wait is read); the briefs page states the duty its refusal of
  conduct item 10 implies, a resumed lane committing no finished work
  early, before it cites the entry; the readability row's auditor
  pointer drops no auditor.
- "A session re-scopes or cancels an issue itself; the release machinery
  goes; the previous entry's source is named": a doubt's stop counts as a
  hold's stop in three things (it ends the run as a hold's stop on the
  merge does, the work stays claimed, the owner's later word decides), as
  it ruled; the claim rule's step 3 names the lost claim's outcome per
  kind of work, a lost claim being no release; the theorem read keeps
  acting on no issue.
- "An issue session triages by a stated rule, its decision text is the
  design, and a feature issue's design round runs before the build": the
  issue session's pick again after a lost recheck is no pick after a
  release, which its Refused names ("picking again in the same run after
  a release"), a lost claim being no release.
- "A reader names its repository by `-C`, a lane mends a red its edit
  raised on an older line, the design round fills every slot and keeps
  its reviewed text, a split that waits on another issue is a fourth
  ground, a second issue an issue session's text covers is an overlap
  claimed by no rule, its shared need built as the first issue's own
  ask, the handoff commits through `commit`, and the merge law runs
  through `pr update`": the ticket session's skip after a lost recheck,
  whose cost on several issues its Doubt names, is unchanged.
- "`Cost` is `Micro` and the report's model is the profile's
  `ModelName`": the cli page names the verdict's `OK` when the one-hour
  tier alone makes the cost a floor, and names aeson's `Data.Aeson` page
  as the entry holds it.
- "Doctor's seventh line is the gate log dir, skipped without a `[gate]`
  table": the cli page names what `--help` lists (the command's own
  exits beyond 2 and 6, and the request count) inside the help contract
  its Refused quotes, adding nothing to any help.
- "A wait's read that fails for the network is read again at its next
  poll, and `--bound` takes up to two hours for a background call":
  `watch` exits 0 on a wake even when a red check woke it, the one exit 0
  that entry kept; a run a wake ends writes the watch file even beside a
  failed read; "up to two rate-limit waits, each up to two minutes" is
  its Doubts restated on the page.
- "`TextRefusal` is one scan with four constructors; the size limit is a
  constant with an uncertain unit": the reworded size sentence stays one
  of the three places that retire with the unit doubt and now says what
  `bodyNamed`'s stop line asks for.
- "The already-open refusal's next command follows the saved body" with
  "A branch that adds a file whose name matches the profile's scratch
  patterns fails `scan` and is refused by `pr open`": the `pr open`
  bullet states the next line's order as the second entry set it, one
  runnable next line per run.
- "The census fixture session is written from real files, and the
  ticket's miss is its first case" with "The by-head listing's fixture is
  a list item": the testing page's rule keeps its substance, a capture's
  unread key staying and its reader named once a decoder reads it, the
  note now named as the test home's group haddock.
- "A pull write answers the request it did not send, built once for both
  interpreters": above.
- "The example profile lists no private term" with "A profile's allow
  entries scope one of its terms to named paths of the checkout it is in
  use for": the allow sample stays commented out with no term, only its
  lead-in's colon becoming a period; the allow entry's haddock spells
  "matches the same lines" as the same text in any letter case with the
  same word end, keeping the Doubt that a different word end is a
  different term; the stop builder's comment says reaching a file-kind
  or link case is a bug of the tool's, that entry's reason.
- "A wording sweep: forty-six lines, forty-two applied, eight of them
  widened, four left out": `DoctorTest`'s header keeps its coverage-gap
  evidence and names what checked the two lines, a live doctor run made
  by hand at the close of the change that added them.
- "The token is read through the `Process` effect, inside the command
  that needs it": the `set` field's haddock says each pair replaces any
  inherited variable of its name.
- "The detached start makes the log's directory, and launch's record wait
  is the profile's bound": `readGate`'s haddock states its read order:
  `readGate` keeps the standing before the log for the reason that
  entry's Refused gives for the record, which `launch` reads after the
  standing (a supervisor that wrote and exited between the two reads
  would read as gone).
- "`ps`'s decisions live in `Ps.Internal.Proc`, and its text in
  `Ps.Render`": `Cli.Gate`'s header keeps its sibling pointer to
  `Cli.Doctor` and adds the reason on record there (a lone command's spec
  joins the module of the group it landed with, and `ps` landed with the
  gate group, which it serves), so no right sibling pointer is dropped,
  as "A header says what its module holds, not who uses it" refused;
  that entry's warning on drifting figures is why
  `rerunRequestsAtMost`'s haddock drops its figures and the total, naming
  the constants in their roles.
- "A review's readers run on a model other than the builder's" and "A
  re-pass groups its law readers into the code laws' and the prose
  laws', ...": the auditor pointer above drops nothing.

Three haddocks say what the code does where the line's words did not:
the allow entry's matching rule (the same text in any letter case and the
same word end, after `matchesAlike`, not the line's "up to a word end");
`GitExitedData.line` (the first non-empty line git wrote to stderr,
`(no message)` when there is none); and the `first-path` key of the
`[eval]` table, read from the design document's eval section (the
command the designed `eval run` tries first, before it appends an eval
comment, kept as profile data so the ordering is the project's; `eval
run` is not yet shipped), since nothing in the tree said what it names.
The one printed string changed: the `ChildIdentityUnread` failure of
`Process.hs` reads "the child has no pid; it was already reaped" for "it
was never started", which was false once `createProcess` had returned;
no test pins it. That change engages the Refused of the entry "The
process sections move to their own page, and a text finding carries its
replacement", which refuses a fix of a printed string applied with no
red seen first. No red can be seen here: the branch is a written
coverage gap of `ProcessTest`, since a started child has a pid right
after `createProcess`, so no test reaches it. The change departs from
the decision text's "No behaviour change", and the pull request body's
section 4 names the departure.

`wiringLimit`'s haddock in `ModuleRulesTest` names the client as the
source of its comparison figures. The haddock the first build wrote
there, removed since (`git show 4070e35:test/ModuleRulesTest.hs`), named
the measured tree as a GitHub client read before the first module was
written: the tool the Words list calls the client.

Refused: a rewrap of `RunProgram`'s haddock in `Process.hs` (`:116`, 81
columns) onto two lines. The module stood at exactly its 500-line limit,
and the rewrap took the suite's size case red, so the line stays on one
line, as the base had it, under the writing law's 100-column bound to
consider (`runProgramIn`'s at `:176` is 76 columns). Three entries met
the same red: "`Gate`, `Gate.Types` and `Render` split by topic at the
size limit", "`bucketOf` lives beside `Bucket`, and a red check is Fail
or Cancel" and the `pr` wiring paragraph of "A branch that adds a file
whose name matches the profile's scratch patterns fails `scan` and is
refused by `pr open`". This case differs from them: a wording sweep
leaves the module's shape as it is, and the line was never wrapped to
pass a check. The split is filed by the filing rule at the close as a
ticket of the Debt milestone ("Process.hs stands at its size limit:
split by topic before the next line is added"), so the signal those
entries called right gets its loop. Refused too: a trim of any page to
the 650-line budget (`AGENTS.md`, the briefs, cli, testing and process
pages grew by forty-nine, forty-three, fifty-three, twenty-six and
twenty-six lines, every one already over, the ticket "Four Pages Over
Their Budget" holding the sections that would move); a claim of #46 for
the eleven shared sites (two hundred personal-queue bullets for eleven
sentences); the `pr update` dry run's "prints the exact requests" (a
second defect in the dry-run clause that no line of this sweep names,
#46's); a rename of `afterReads` (#46's remedy for the defect this
sweep's line mends by its haddock).

Doubts: the builder template's dev-loop line gives every lane the whole
loop, where a pages-only lane's diff can break the doc lint and the
flake's own checks alone; the four lanes ran under the Git and gates
law's gate-matching bullet with the flake check still their gate, and
whether the template should carry a per-kind dev loop is the next
process change's call, with this run's receipt (three pages lanes green
on the lint and the flake, the code lane on the whole loop). A rule
copied verbatim into a template slot (the one-home law line's exception
(a)) can be reworded by one lane while its copy sits in another lane's
file; this sweep's process lane named the ripple and the session made
the copy equal by hand before the review round, which the Write set line
of the builder template in the briefs page does not provide for. Two
rewrapped haddock lines ran past 80 characters and under 100
(`Cli/Pull.hs`, `Render/Stop.hs`); they were rewrapped to their
neighbours' width in the review's last pass. The term "command wiring
modules" is taught at its first use on each of the three pages, and in
`ModuleRulesTest`'s header; the Words list of
`AGENTS.md` does not list it, since the wiring item there defines the
wider set, and whether it should is the coherence row's to read. A
reader's spike on git 2.49.0 found that the amend of a merge commit
takes a pathspec (exit 0, both parents kept). Conflict step 5 keeps its
form with no pathspec, the index holding the mended files alone first; a
pathspec form of that amend is a later change's, which would engage the
refusal of path amends in the entry "`commit` commits the named paths
alone, refuses what a commit by path cannot do, and reads the commit
back".

Amended at this sweep's review, on the owner's word. Round one of this
sweep started twenty-five readers: eight law readers, one per document
the diff's paths name, as the matrix's round-one cell then said; nine
readability readers by file group; the adversarial and coherence
readers; and six readers for the rows the matrix gives the session's
own read, one per row, which the paragraph on readers allowed on a
large diff. The owner, told the count, ruled, verbatim: "grouped rule
applies for all reviewers", and then: "since this is a wording PR, you
just wanna put that "consider grouping of all review rounds" note in
here as well instead of going through motions for another PR?". So the
grouping the entry "A re-pass groups its law readers into the code
laws' and the prose laws', its readability pairs by the kind of file,
its own-read rows share one reader on a large delta, and the body's
column head carries the delta's size" gave a re-pass now holds in every
review round, round one and the design round included: the law pass is
three readers at most (the code laws' reader when the diff marks one,
the prose laws' reader, the decisions reader, each reading `AGENTS.md`
whole first), and the rows the matrix gives the session's own read
share one reader, `rows`, on a diff the session cannot read whole,
never one reader per row. The pages changed in this pull request, by
the session's hand after the stopping round and under the owner's word
for that: the matrix's law pass row (its round-one cell and its reader
column), the paragraph on readers of the Review table section, the six
own-read rows' reader column, and the briefs page's law reader's
documents and lane names; the readability row's grouping is unchanged
(it already grouped by kind of file in a re-pass and by file group in
round one). Reason: the owner's words above; the receipt for the cost
is this round's twenty-five lanes where thirteen would have read the
same diff. Refused, by this amendment: a separate process pull request
for the change (the owner's second word). Doubt: the change rode a
closed review round and was read by no reader of its own; the next
round under it is its receipt.

## 2026-12-29: The audit runs at the close of the Debt cadence's run, over the window since the last audit

Supersedes, in part: the entry "The first milestone audit, one ticket
late" (its loop, the close checklist's milestone item as the audit's
trigger, now the close of the Debt cadence's run; the milestone item
stays, for the theorem read); the answer added to the Doubts of the
entry "How the project governs itself" (the milestone item as the
audit's trigger; its rule, that a duty needs its trigger on the path a
session walks, stands, since the close of the Debt cadence's run is on
that path); and the entry "Every ticket
filed carries a priority, a size and its blockers as blocking
relations, and the pickup reads the priority before the number" (its
placement across the milestone's closed tickets, now across the
window's tickets).

The audit item of the close checklist (`docs/agents/process.md`) now
runs at the close of one run, the Debt cadence's run: the run the
pickup draws from the Debt milestone every third run, whatever its tier
(a sweep run, or the Debt milestone's ticket as a ticket run). Its
window runs from the last audit's entry: the pull requests merged after
the merge that added that entry, of either queue, and the tickets whose
pull requests those are, a ticket closed with no pull request counted
by its close time. A ticket moves to Done after its pull request
merges, so a bound by completion time would take in the last audit's
own tickets. The entry names its window's bounds. It ran before at the
ticket close that brought a milestone to 100%. The milestone item still
reads the closing ticket's milestone at every ticket close, and a 100%
close runs the theorem read alone. The close checklist's opening names
the two closes that run more, the 100% close (the theorem read) and the
close of the Debt cadence's run (the audit). The Debt item ages a TODO
by the last audit's entry for a project session, where it aged it by
one milestone, which no open milestone reaches while the project files:
a ripple of the trigger's move (the readings table's row for an issue
session stands). The phrase "the milestone
audit" becomes "the audit" on the pages (`AGENTS.md`,
`docs/agents/process.md` and `docs/agents/briefs.md`), taught once in
the Words list of `AGENTS.md` beside the milestone; the entries of this
log keep their titles and their words, and a page's pointer keeps an
entry's title verbatim. The audit item places each of the window's
tickets by its size and its time table, where it placed each closed
ticket of the milestone; its other bullets stand, and the two windows
of its per-row rule are now cadence windows (a cadence window: the
window one audit reads, from the last audit's entry to the close of the
Debt cadence's run that writes the next). The readings table under The
two queues of `docs/agents/process.md` named "the milestone audit" in
its last row, among the four items an issue session writes `no
tracker`; that row now names the audit item. This change has neither ticket nor issue: its block is
the owner's word at the close of the second wording sweep, "we were
supposed to do something at milestone close, but you keep throwing
tickets into the miletsones so we're further from that then when we
started?" The session's answer proposed the change: "What I would
change, as the project's own process change: the audit runs on the Debt
cadence (at every sweep run's close, every third run) instead of at
100%, over the window since the last audit; a milestone's 100% close
still runs the theorem read, but the audit no longer waits for it. The
first one is overdue, so the next session runs it first." The owner's
next word, "try it", is the ruling. The page's words differ from the
proposal's parenthetical, "at every sweep run's close, every third
run": the two are not the same run when no sweep ticket is Ready (the
Debt cadence paragraph then takes the milestone's Ready ticket as a
ticket run), and the cadence, every third run, is the substance the
owner ruled on, so the page names the cadence's run whatever its tier.
The owner's "try it" is read as running the overdue audit in this
session, since the first audit refused "an audit left for a fresh
session" (the entry "The first milestone audit, one ticket late"): the
evidence is one read away. So the overdue audit runs in this change, as
the next entry, on that word and outside the cadence: this run is a
ticket run (a change with neither ticket nor issue, by the tiers
paragraph) and not the Debt cadence's run, so the audit item's trigger
does not fire here. The next audit, at the close of the next Debt
cadence run, takes its window from that entry.

The dev loop bullet of the Checks section of `AGENTS.md`, the loop's
one home, now gives a builder lane whose write set is Markdown files
alone (the pages, `docs/use/`, `README.md` and the log's entries) the
doc lint alone as its dev loop. Such a lane drops the build, the suite,
`hlint` and `nix fmt`. It keeps `hpack`, with its `.cabal` diff read,
when it adds, removes or renames a page, since `package.yaml`'s
`extra-doc-files` key lists `AGENTS.md` and `docs/agents/*.md`: a page
added with no `hpack` run left the `.cabal` file stale at pull request
38's gate, the receipt that narrowed the clause from "a lane whose write
set holds no module" (that wording also took a lane editing
`package.yaml`, `flake.nix` or `.hlint.yaml`, files the suite and the
flake read). The flake check whole stays every lane's gate, and every
other lane keeps the whole loop. The builder template of
`docs/agents/briefs.md` points at that bullet from its dev-loop
sentence, its BLOCKED line (the doc lint on the untouched tree, under
the same log name), its mend and the report item's log name, and the
reasons after the template say why. The entry "A second wording sweep: two hundred and
twenty-six lines, two hundred and twenty-three applied by four lanes,
twenty sites widened, three left out" left that, in its Doubts, as "the
next process change's call", and this is the next process change, so it
is taken here. The receipts: that sweep's three pages lanes, green on
the lint and the flake check (its Doubts), and this change's own page
lane, each running the doc lint alone as a ledgered deviation from the
template's line, under the gate-matching bullet of the Git and gates
law of `AGENTS.md` ("a doc change runs the doc lint"); a deviation the
law's own reading makes on every pages lane is the template's gap, not
the lanes'.

Reason: the trigger did not fire while the project filed. One audit has
run since the project began, the first, merged on 2026-12-17 as pull
request 2, and twenty-nine pull requests merged after it, numbered from
3 to 122, with no audit (the repository's issues and one closed
unmerged pull request, 20, share that numbering; this run's file of
merged pull requests, the one
the readings table's first command saves:
`jq '[.[] | select(.number >= 3)] | length'` over it prints 29). The
four milestones read 100%, 34%, 69% and 4% in the tracker on
2026-12-29, the first being the one the first audit covered. The filing rule (the entry "Two run tiers, a
filing rule for small findings, the theorem read at milestone closes,
and a shipped design section stops being patched") files a close's
larger findings as tickets, and the three open milestones took
eighty-six tickets created on or after 2026-12-18, the day after the
first audit (twenty-seven in the Commands milestone, five in Process,
fifty-four in Debt: the session's read of the tracker, 2026-12-29),
against eighteen tickets closed in the window (the next entry), so a
milestone that takes findings is a queue, not a set, and its figure
falls as often as it rises. The 100% trigger fires only for a milestone
that takes no findings, which none of the three open ones is. The pages
grew past their budgets after the first audit set them: `AGENTS.md`,
632 lines at that audit against its 650, stood at 1052 after this
change's page edits, and five of the seven pages stood over 650 then
(`git show 6a7db48:<page> | wc -l` for `AGENTS.md` and each topic file,
the log left out; 6a7db48 is the commit of those edits). The page budget item
reads the counts at every close; the audit is the loop that reads
whether a count falls across closes, and none has read it since. The
null, keeping the 100% trigger, is refuted by those counts. A counter
of its own (every N closes, every N days) is refuted by the cadence
already there: two ticket runs, then a Debt run (the Debt cadence
paragraph of the close checklist, and the tracker's pickup rule), which
the theorem read already rides; a second counter would be a second
schedule to keep in step by hand. The loop this change ships is the
audit item's trigger, a page's. What was seen before the fix is the old
trigger not firing: the tracker's milestone figures, with no audit
entry in this log since the first. The new trigger would have fired at
the closes of the window's three runs drawn from the Debt milestone,
its sweep runs (pull requests 21, 116 and 122: the tickets reader's
table gives their milestone as Debt). A missed audit reached no
reality, so this change fixes no miss in the Words list's sense; no
behaviour changes, so no red is owed.

Refused: keeping the 100% trigger with a floor beside it (every N
closes), or any second counter beside the cadence (two schedules kept in
step by hand, where the cadence exists and the theorem read rides it);
closing the milestones to filings so they can reach 100% (the filing
rule is the owner's ruling on cruft, "seems like cruft is building up
and you continue to defer via new tickets instead of address", quoted
in the entry "Two run tiers, a filing rule for small findings, the
theorem read at milestone closes, and a shipped design section stops
being patched", and a milestone that takes a command ticket is a queue
by design); raising a page budget (the first audit's rule, restated by
the entry "One home per enumerated list, the page budget per page, and
the law pass by the Read-first table": a budget is not raised to fit,
and this change moves no budget); editing an entry's title, the first
audit's among them (the log is append-only, and the pages cite the
entry "The first milestone audit, one ticket late" by that title).

Doubts: a cadence window holds about three pull requests (the cadence's
three runs, two ticket runs and a Debt run, each merging one, beside
the issue runs of the owner's sessions merged in the same days: six of
this window's twenty-nine), thin for the per-row rule, which two windows decide, beside the first audit's own
doubt ("one window of two receipts is thin for the per-row rule"), so
the next two audits read the rule's verdicts as a signal; the audit
lengthens the close of the Debt cadence's run, which the time table's
close stage shows and the next audit's wall-time bullet reads; the
theorem read keeps its trigger, a milestone's close and a sweep run's
close (the item Tickets against the theorem, outside the owner's word),
so a Debt cadence run that is a ticket run writes the audit and runs no
theorem read, a gap left for the next process change; the audit item
finds the last audit's entry by its title's opening, `The <ordinal>
audit` (the second audit's title has it, and this entry's, which names
the audit and is none, does not: the item's grep over this log prints
the first audit's heading and the second audit's alone); the grep reads
the opening alone, so the title rule, not a check, keeps another entry
from opening so; the design document's process section still names the
milestone trigger and is not patched here; the two process changes
before this one (the one-home change of 2026-12-25 and the re-pass rule
of 2026-12-28) patched no design text either, so that section lags the
pages by those two changes and this one at least, and the close files
it by the filing rule where no ticket covers it; the tracker's pickup
rule does not state a Debt turn that finds no sweep ticket and no Ready
ticket in the Debt milestone; the session that meets it reads it as the
next ticket by the pickup's rule, whose close writes the audit, since
the cadence counts runs; the docs-only dev loop's receipts are pages
lanes' (this change's page lane wrote an entry beside its pages), so a
lane whose write set is entries alone, which the bullet's clause also
covers, has not yet run it.

Checked by: the close checklist's audit item (its trigger), read at the
close of every Debt cadence run; the next audit's entry; for the dev
loop, the dev loop bullet of the Checks section of `AGENTS.md` and the
builder brief's BLOCKED and Gate lines, read by every lane.

## 2026-12-29: The second audit, on the owner's word, twelve days after the first

This is the audit (the Words list of `AGENTS.md`), the second since the
project began. It runs here on the owner's word and outside the cadence:
the session's proposal at the second wording sweep's close ended "The
first one is overdue, so the next session runs it first", and the
owner's ruling on that proposal was "try it" (both quoted in the
previous entry). This run is a ticket run, a change with neither ticket
nor issue, and not the Debt cadence's run, so the audit item's trigger
does not fire here; the next audit runs at the close of the next Debt
cadence run, its window from this entry. The window, as the audit item
of the close checklist in `docs/agents/process.md` sets it, runs from the
merge of pull request 2, which added the entry "The first milestone
audit, one ticket late" (the base branch's commit eb75a6c, 2026-12-17
19:12 EST), to this close. It holds the pull requests merged after that
merge, of either queue: twenty-nine, numbered from 3 to 122, the issues
and one closed unmerged pull request (20) sharing the numbering (`git
log --first-parent --format=%h eb75a6c..4749e88 | wc -l` prints 29,
4749e88 being pull request 122's merge). The run's file of merged pull
requests reaches that merge: it holds all thirty-one merged pull
requests, pull request 2 among them (`jq length` over it prints 31). It
holds the window's tickets, each ticket whose close's pull request is
among the twenty-nine: eighteen, the last the second wording sweep,
"Sweep: Wording (2)", completed 2026-12-29 02:40 UTC; none closed with
no pull request (the tickets reader's sections 1 and 4). Four more
tickets completed after that merge (the run conduct, usage page, fold
and module map tickets) closed with pull request 2 itself, the first
audit's own run, and are outside the window.
The receipts are two readers' reports under this run's notes, outside
the tree. One read the twenty-nine pull request bodies (their review
tables cell by cell, their time tables, their miss words) and the base
branch's CI runs; the other read the tickets completed in the tracker
after that merge (twenty-two: the window's eighteen and those four)
(sizes, time tables, census lists, state histories). Their figures are
the readers': each cell's class is one reader's hand reading, under the
review table's own rule that a cell states a count or a skip with its
reason. The tree's figures are this lane's, each with its command.

The numbers, measured on this branch's tree at commit 6a7db48, after the
previous entry's page edits (the window's last merge, 4749e88, beside a
page it differs on), the log's rows at 5a3fbe4, the commit that
appended this entry, each command after the table and each budget's
reason after the commands:

| measure | now | earlier (the first audit's "now") | budget |
| --- | --- | --- | --- |
| modules in `src` | 191 | 62 | none: a signal |
| the median module | 166 lines (the 96th of 191) | 156.5 lines | none: a signal |
| the largest module, `Process`, the process effect | 500 lines | 499 (`GitHub.Internal.Http`) | 500, the size limit |
| fan-in past 10 | 28 modules | nine modules | 10, printed for review, never failed |
| command words | 30 | 15 (10 by today's counter) | 31 |
| flags | 16 | 3 | 16 |
| lines of `AGENTS.md` | 1052 (1043 at 4749e88) | 632 | 650 |
| lines of each topic file of `docs/agents/` | `briefs.md` 1755 (1738 at 4749e88), `process.md` 1280 (1266 at 4749e88), `testing.md` 1169, `cli.md` 857, `architecture.md` 257, `writing.md` 251 | 546 for the four together (`architecture.md`, `cli.md`, `testing.md` and `writing.md`, 2534 lines now; `process.md` and `briefs.md` came after the first audit) | 650 per page |
| rows of the review table | 11 | 11 | 11 |
| the decisions log | 13569 lines, 212 entries, this entry included | 2267 lines, 93 entries | none on its lines |
| entries per pull request | 117 entries over the window's 29, about four | 17 at the first docs commit, 36 in the rest of the core ticket, 34 in the gate ticket's pull request | none: a signal |
| `Supersedes` paragraphs naming what they supersede | 13, each naming it, one entry by its place alone | "whether an entry that supersedes another names it, as the fold's entry does" (the first audit's words, no count) | none: a signal |

The commands, one per measure:

- Modules: `find src -name '*.hs' | wc -l` prints 191.
- The median: `find src -name '*.hs' -exec wc -l {} + | grep -v ' total$' | awk '{print $1}' | sort -n | awk '{a[NR]=$1} END {print a[(NR+1)/2], NR}'` prints `166 191` (191 is odd, so the median is the middle one).
- The largest: `find src -name '*.hs' -exec wc -l {} + | grep -v ' total$' | sort -n | tail -1` prints `500 src/AgentSessionTools/Process.hs`.
- Fan-in: `fanIn` in `test/ModuleRulesTest.hs`, its haddock: "Each module with more importers outside its own tree (the module and its submodules) than the fan-in limit, with the count"; an importer is a module with a line starting `import ` (then an optional `qualified `) that names the module (`imports`, in the same file). The same rule over `src/`'s import lines: `grep -rH -E '^import ' src --include='*.hs' | sed -E 's#^src/([^:]*)\.hs:import +(qualified +)?([^ (]+).*#\1 \3#' | awk '{gsub("/", ".", $1); print}' | sort -u | awk '$2 ~ /^(AgentSessionTools|Console)\./ && $1 != $2 && index($1, $2 ".") != 1 {c[$2]++} END {for (m in c) if (c[m] > 10) print c[m], m}' | sort -rn` prints 28 lines: `GitHub.Types` 102, `Text` 61, `Profile` 52, `Files` 44, `Exit` 42, `Git` 41, `Cli.Types` 29, `Process` 28, `State` 25, `GitHub.Pull` 24, `Private`, `GitHub.Failure` and `GitHub.Checks` 22 each, `Log`, `GitHub.Write` and `Clock` 16 each, `Transcript.Types`, `Pull.Types` and `GitHub.Activity` 15 each, `Render` and the wiring's `Finish` 14 each, `GitHub.Effect.Pulls` and `Cli.Internal.Spec` 12 each, and the wiring's `Stack`, `Setup` and `Print`, `Watch.Types` and `Gate.Types` 11 each.
- Command words and flags: the test counts them from the program's `--help` (`AgentSessionTools.HelpText` in the test tree): the words are `wordPaths`, "the distinct non-empty prefixes of the command paths the help lists", each group's word once and each command's word once; the flags are `programFlags`, "Every distinct long flag of the program and its commands, from their helps", cmdargs' own (`--help`, `--version`, `--numeric-version`) left out. The same rules were run over the installed tool's helps. The installed tool is built from pull request 117's merge (53efde5, the nix profile's locked revision), and `git diff 53efde5 HEAD -- src/AgentSessionTools/Cli src/Console src/AgentSessionTools/Cli.hs` changes haddocks and comments alone, so no command or flag changed since. The words: doctor, scan, gate and its six (`gate run` among them), ps, threads, checks and its three, watch, pr and its five, transcript and its two, census and its two, commit, mutate. The flags: `--profile`, `--json`, `--bound`, `--unresolved`, `--all`, `--dry-run`, `--since`, `--wait`, `--wake`, `--title`, `--body`, `--base`, `--draft`, `--current`, `--last`, `--message-file`. The suite's own lines, in the log of this change's flake check, print the same: `30 of 31 command words, one per path (...)`, `16 of 16 flags (...)`, and the fan-in line names the 28 modules above with their counts. The first audit's 15 was its day's counter, which counted a group's word once per command; today's counter (the entry "The command-word counter counts each command path once") reads that tree's commands as 10.
- The pages: `wc -l AGENTS.md docs/agents/*.md`, `decisions.md` left out of the budgets; at the window's last merge, `git show 4749e88:<page> | wc -l`; the first audit's four: `git show eb75a6c:docs/agents/` lists them beside `decisions.md`.
- The review table's rows: `awk '/^\| pass \| what it checks \|/{f=1; next} f && /^\| ---/{next} f && /^\|/{n++; next} f{exit} END{print n}' docs/agents/process.md` prints 11.
- The log: `git show 5a3fbe4:docs/agents/decisions.md | wc -l` prints 13569 and `git show 5a3fbe4:docs/agents/decisions.md | grep -c '^## '` prints 212, this entry included.
- Entries per pull request: `git show eb75a6c:docs/agents/decisions.md | grep -c '^## '` prints 93 and `git show 4749e88:docs/agents/decisions.md | grep -c '^## '` prints 210: the window's twenty-nine pull requests added 117 entries, about four each (the previous entry and this one are this branch's, unmerged).
- Supersedes: `grep -n '^Supersedes' docs/agents/decisions.md` prints thirteen lines, twelve in the window's entries and one in the previous entry. Each names the entry it supersedes by its title, but one reference: the Supersedes paragraph of the entry of 2026-12-28 on the re-pass's grouped readers names "the re-pass entry above" by its place alone; two others also name "the first entry" by its place in the log. `grep -n 'Supersedes' docs/agents/decisions.md` adds three lines mid-paragraph: a second clause inside the entry "A session re-scopes or cancels an issue itself; the release machinery goes; the previous entry's source is named", naming its entry, and two pointers at a Supersedes paragraph. An entry that supersedes another without the word is invisible to this grep.

The 500, 10, 31 and 16 are the named constants `sizeLimit`, `fanInLimit`, `commandWordBudget` and `flagBudget` in `test/ModuleRulesTest.hs`, each with its reason in its haddock there: a module past 500 holds more than one topic; 10 is an estimate kept at the first measure, printed and never failed, since a shared type is meant to be imported widely; 31 is the design's map, 24 commands under 7 groups; 16 is the design's usage lines. The 650 per page: the first audit set it for `AGENTS.md`, and the entry "One home per enumerated list, the page budget per page, and the law pass by the Read-first table" restated it per page, each page being one reader's whole read. The 11 rows: set by the first audit, since each row is a fresh reader at every close. No budget on the log's lines: it is append-only and read by heading (the first audit's refusal).

What the numbers say. The largest module sits at the size limit, which fails a module only past it, so the next line added to `Process` splits it by topic (its split filed at the second wording sweep's close, by the session's read of the tracker at this run's start): the rule working as written, as the first audit found the request layer one line under it. The flags stand at their budget, so the next flag retires or merges one, the budget's own reason. The command words stand one under theirs, `gate run`, the supervisor's internal command, still counted (the Doubts of the counter's entry). Fan-in past 10 rose from nine modules to 28 and its widest from 32 importers to 102; the limit prints and fails nothing, and its haddock calls it an estimate. Every `Supersedes` paragraph names what it supersedes, one entry by its place alone ("the re-pass entry above"), which a reader still finds; an entry that supersedes another without the word is invisible to the grep, so the measure reads the paragraphs and not every supersession. The counts that did not fall are the pages, and a count that does not fall across audits is a finding against the loops. `AGENTS.md` stood at 632 against 650 at the first audit. The loop that moves a section ran once in the window, under the old budget: the process sections left `AGENTS.md` on 2026-12-21, 770 lines to 587 (the entry "The process sections move to their own page, and a text finding carries its replacement"). Since the budget became per page (2026-12-25), the page budget item has read the counts at every close and filed each page over by the filing rule, so the loop that files fired; no section has moved, and every page then over has grown: `AGENTS.md` 786 then, 1052 now; `process.md` 1091, now 1280; `briefs.md` 1280, now 1755; `testing.md` 656, now 1169 (the then figures are that entry's). Five of the seven pages are over 650, two under. The ticket that moves the sections was filed at Low (the session's read of the tracker at this run's start), and the pickup reads the priority before the number, so it waits behind every Medium ticket in the pickup's order: the finding is against the filing's priority, not the budget. The priority goes to the close that finds it stale, by hand, since no checklist item re-reads a priority (the priority entry's Doubts: "no checklist item re-reads a priority (the theorem read re-reads a ticket's scope, not its priority), so the close that finds one stale changes it by hand"): this run's close raised it to the rubric's Medium row, "its defect misleads every session", a page over its budget being read whole at every session's start, this finding the reason in its comment; the audit itself sets no priority. The definitions ticket the one-home law line names, "The Topic Pages' Definitions Point At The Words List", has not landed either: until it does, that line (the Process group of `AGENTS.md`) keeps its exception (b), which lets a definition restated (a word of the Words list defined again, the dev loop and the other items it lists) stand on any page.

Each ticket closed in the window placed by its size and its time table's sum, the sum of the stage rows' wall times as each close comment gives them, overlapping rows summed as written (the tickets reader's sums, re-added from its rows):

| size | ticket (pull request): the sum in minutes |
| --- | --- |
| `XS` | Sweep: Headers (21): 136; Sweep: Wording (2) (122): 169; Sweep: Wording (1) (116): 214 |
| `S` | One Home Per List (72): 167; A Re-Pass Runs Delta-Scoped Lanes Alone (121): 186; The Second Pass (60): 188.25; Add the Threads Command (3): 239; The Third Pass (103): 298; Show the Gate Log Dir in Doctor (35): 318; Add the Pull Request Commands (10): 463.33; Add the Census Commands (30): 502 |
| `M` | Add the Watch Command (5): 390; Add a Mutation Run Command (117): 674 |

Thirteen placed. Four pairs are findings against the rubric (the filing rule's table), each ticket's sum over the smallest sum of a larger size: Sweep: Wording (2) over One Home Per List, 169 against 167; Sweep: Wording (1) over One Home Per List, 214 against 167; Add the Pull Request Commands over Add the Watch Command, 463.33 against 390; Add the Census Commands over Add the Watch Command, 502 against 390. So the order the sizes predict holds for `XS` under `M` in every case, fails for two `S` tickets against the smaller `M`, and fails between `XS` and `S` for the two wording sweeps, whose lines (two hundred and twenty-six in the second) are a sweep's, not a one-module fix's. The rubric's `XS` row names "a sweep ticket of any kind", so the finding touches that row; the close's reading of its findings judges whether it is one to file, by the filing rule, since no checklist item reads it, and the audit files nothing. One Home Per List's and The Second Pass's tables gave clock spans, not minutes: their figures are the reader's differences of the spans, and the first pair holds by those two minutes. Five are not placed, each with its case: The Command-Word Counter and Add the Transcript Commands (16), one table for the two, closed in a bundled pull request; and Add the Checks Commands, Give Scan Its Render Module and The Activity Query's move (4), one table for the three, bundled. No ticket closed with no close run. The ticket comments give a tier word from the headers sweep on; the eight tickets of the window before it, none a sweep ticket, are ticket runs by the tiers paragraph, and One Home Per List's comments name none while its body (72) says "a ticket run".

Per review row, across the twenty-nine bodies, by the tier of run, a row counted where it fired in any column (the receipts reader's table; the issue runs are 41, 57, 62, 79, 87 and 104, the sweep runs 21, 116 and 122, and the rest ticket runs, eight of them process changes):

| row | ticket runs (20) | sweep runs (3) | issue runs (6) | all (29) |
| --- | --- | --- | --- | --- |
| law pass | 18 | 3 | 6 | 27 |
| readability | 18 | 3 | 6 | 27 |
| coherence | 18 | 3 | 6 | 27 |
| adversarial | 17 | 3 | 6 | 26 |
| decided scope | 10 | 2 | 3 | 15 |
| miss loop | 12 | 0 | 3 | 15 |
| test honesty | 8 | 2 | 3 | 13 |
| coinage report | 10 | 2 | 0 | 12 |
| shape check | 7 | 0 | 0 | 7 |
| compile the samples | 1 | 0 | 0 | 1 |
| architecture conformance | 0 | 1 | 0 | 1 |

The per-row rule (the audit item's second bullet: a row that never fires across two windows is mechanized or retired, and one that always fires across both becomes a check) names no row this time. Every row fired at least once in each window: the first audit found every row firing at least once, and each row fired here too, the rarest once (compile the samples in pull request 23's third round, three of its 71 samples failing; architecture conformance in 21's theorem read, five tickets re-scoped). Whether a row always fires is undecided on this window: the three that fired most, the law pass, readability and coherence, are blank in two bodies, 18 (cells naming what was read, with no count) and 117 (reader counts alone, "8 readers", "7 pairs by file group"), and a blank cell is a skipped duty (the review table's opening in `docs/agents/process.md`), not a row that found nothing. So the next window decides it, and no row becomes a check on one window either way. The cells of 117 are blank to the audit by the review table's rule, and its findings sit in a `collated` row of its own (383, 205, 169 and 149 by round): a finding against the body's form, not against its readers, for the close's filing rule. This window, run outside the cadence, counts as the first of the rule's two cadence windows (the previous entry teaches the term), so the next audit's window makes the second. The signals for it:

- The three rows that fired least. Compile the samples fired once: its trigger is a code block in a block or a design section, which the window's changes seldom carried (eighteen bodies write `no trigger` in every column). Architecture conformance fired once: its cell is the close checklist's log, which the bodies from 41 on carry as a pointer to section 5 (thirteen round-one cells), and a pointer is blank to the audit: the row's round-one cell is blank in twenty-four bodies, and blank in every column in twelve (the receipts reader's rows, counted by `awk` over that row's cells), so the row reads the checklist's results and seldom names a finding. The shape check fired in seven ticket runs, all merged by 2026-12-23 (3, 4, 5, 10, 16, 30, 35); the later changes were pages, process and issue fixes that minted no type.
- The miss loop fired in fifteen bodies up to pull request 62 and in none of the eleven from 68 (merged 2026-12-24 20:32 EST, 31dd8be) to 122 (68, 69, 72, 79, 87, 103, 104, 116, 117, 121 and 122): ten read zero, and 117's table has no such row.
- Decided scope, test honesty and the coinage report fired in 15, 13 and 12 bodies. From pull request 38 on, a decided-scope cell that is the session's own read carries no count in eleven bodies (38, 41, 50, 60, 62, 68, 69's round one, 72, 104, 116, 121); the reader lists cells of the same kind for test honesty (a trace of every pin, no count) and for the coinage report (a list of taught nouns, no finding). The review table's cell rule already forbids such a cell, so the signal is the cells' form, not a retirement.
- The re-pass rule's grouped readers (the entry of 2026-12-28) ran in one re-pass of the window, 121's second round over four files with two law readers, and the grouped rule for every round landed in 122 itself: one receipt, for the next audit's read of reader counts against delta sizes.

The sweep tier against the ticket tier, which the entry "Two run tiers, a filing rule for small findings, the theorem read at milestone closes, and a shipped design section stops being patched" routed here. The three sweep runs' round one fired the law pass, readability, adversarial and coherence each time, the four rows a sweep keeps whole, and never the shape check, compile the samples or the miss loop, which a sweep's one-line fixes cannot trigger. Two of the three had a re-pass (21, 116; 122 had none), and in each the same four rows fired again, 21's later re-passes over smaller deltas firing fewer (its third round the law pass, adversarial and test honesty, its fourth adversarial alone). No defect of the tree reached the base branch from a sweep run or from a ticket run; one record's figure did, in the doctor ticket's (35) squashed commit 9fd5033, its red count "seven" where its follow-up comment counts nine of 1281 (the tickets reader's section 7). The sensors are three (a red check, a revert, a reopened ticket) and read zero over the whole window, so the comparison rests on the bodies' own miss counts: by them, the sweep tier's lens set lost nothing the receipts can see.

Observed misses by class. By the three reality sensors, zero. CI on the base branch: 32 runs, every one completed with success, 29 of them the window's merges; the other three precede the window: a commit pushed to the base branch before the first pull request (8694b8d), pull request 1's merge and pull request 2's, the first audit's (the receipts reader's `gh run list --branch master --limit 100 --json databaseId,conclusion,status,createdAt,headSha,displayTitle,workflowName`). Reverts: none (`git log --format='%s' eb75a6c..4749e88 | grep -ic revert` prints 0, and the reader found no title or body that reverts another pull request). Reopened tickets: none (the tickets reader: no state history shows a completed state followed by another). Below the sensors, the classes the bodies and the close comments name, with the loop each names, counted as the first audit counted its five:

| class | pull requests | the loop |
| --- | --- | --- |
| a defect that reached the base branch through a merge and was found by a later change's reader, which no sensor counts | 41's merge, found by 57 and 62 | 57: the verdict's clause and its tests, red against the pre-fix build, and the adversarial row's fallback line as the standing check; 62: the enumeration case, red against the pre-fix reads |
| a record's figure on the base branch, mended by a later comment, which no sensor counts | 35 (its squashed commit 9fd5033 says "seven" red cases where the follow-up comment counts nine of 1281) | none: no code loop |
| a lane's gate red raised by its own edit, on its lines or older ones, mended before any push | 30, 57, 79 (and 104's `-Werror` shadowing, caught before any push) | the Gate line's mend test of the builder template (the entries "A second run on the owner's word, a hold on the owner's word, ..." and "A reader names its repository by `-C`, a lane mends a red its edit raised on an older line, ...") |
| a reader writing in the real checkout | 79 (a `git checkout --detach`), 87 (a fetch after a failed `cd`) | `-C` on every git call (the second entry above); issue #78 |
| the decision text edited under the lanes' md5 pins | 117 (twice, each reverted within the minute) | the hash pin of the reader template in `docs/agents/briefs.md`, its clause "the dispatch batch included", which 117 shipped (the series rule of the design round paragraph landed with 103, before 117) |
| a push chained after other commands | 69 (the session's own) | none new: the Git and gates law already said it |
| a line of the tree edited with `sed` by a lane | 87 | the row `a lane` of the session process: the session re-makes the slipped lines |
| a worklist typed by hand that omitted items | 10 | the fix brief's worklist derived by grep (10's named change) |
| a gate wait piped into `head` | 62 | the builder template's gate reasons: a gate's commands never cut with `head` (`docs/agents/briefs.md`) |
| a template slot wrapped across a line, missed by a whole-slot replace | 87 | the read of every generated brief before the dispatch (the row `a lane`) |
| a stale generated file at the gate, the cabal file after a new page | 38 | the builder template names `hpack` after a new file under the globs |

The first audit's five classes were seen once each; this window names eleven, the gate red three times (four with 104's) and the real-checkout write twice, the rest once. A gate red mended before the push, and a slip of a lane's, reached no reality, so neither is a miss as the Words list defines one; they are named apart from the first two rows, a defect and a record's figure that reached the base branch. The census: the last three closes judged 28 candidates each, none new; three tickets were filed from the census in the window (at the closes of the census commands, the pull request commands and the threads command), per the close comments.

Close work against ticket work, in wall minutes from the time tables. By the rows' own names (the close, the close checklist, the census, the posts, the check to green), the thirteen placed tickets spent 215.33 of 3944.58 minutes in close stages, 5.5%; counting the body, the theorem read and the close-filer rows as close work too, 372.33, 9.4%. With the two shared tables of the not-placed tickets (the transcript pair's and the checks three's), each counted once, 336.33 of 4884.58 by the names, 6.9% (the tables' sums the tickets reader's: 522 and 418 minutes, 25 and 96 in close stages). The issue runs' bodies, the one source for their times, give 115 of 1009, 11.4%. The bodies written before the close comments carried the tables, the ticket runs 10, 16, 17, 18 and 30 and the sweep run 21, write their close rows as `?`; the close comments of the tickets among them carry the times read above, and 17's and 18's, process changes with no ticket, are in no record. The first audit's figures, the close two fifths of a build run at the core and three fifths at the gate ticket, counted the review and fix stages as close work, before the time table split them into stages. Read like for like, the close in that sense (review rounds, fix lanes and the close) is still most of a run: Add a Mutation Run Command spent 521 of its 674 minutes so (its rounds 150, its fix lanes 346, its close 25), beside its kickoff 43, its design round 23 and its build lane 87 (the sums this lane's, of the reader's rows). The time table item's stages name no close row but the check to green, so the close's share rests on each table's own row names, and the next audit reads them the same way.

The doubts routed to this audit, answered:

- The first audit's Doubts: "one window of two receipts is thin for the per-row rule". This window holds twenty-nine receipts; a cadence window holds about three (the previous entry's Doubts), so the rule's next windows are unlike this one in size.
- The first audit's Doubts again: "the numbers are the follow-ups branch's, not the milestone's tree's". This audit measures this branch's tree after the previous entry's page edits, named so, with the window's last merge beside each page that differs.
- The entry "Three budgets of the milestone audit wait for the first audit", in its Doubts: "a budget set at the first audit is set by the session that just grew the docs; the second audit reads the first's number as a signal, not a target". Read so: two of the seven pages are within 650, and the finding is against the loop that moves sections, not against the number.
- The tiers entry of 2026-12-20: "the next milestone audit counts the misses found in sweep pull requests against those found in ticket runs". Answered in the sweep paragraph above.
- The tiers entry again: "a law whose words the diff does not carry goes unread in a sweep, and the next audit's miss count says whether that matters", with the same doubt for a re-pass (the entry "The re-pass's rows and cap, the readability grain, one brief file per lane, the session's lane duties and the context floor land on the pages, from the first issue run"). The grep derivation went at pull request 72, which derives the documents from the Read-first table's paths column, and no miss reached the base branch from a sweep or a re-pass. The round-one law pass cells name their documents in 19 of the 29 bodies and the paths that put each there in 8, every one of the 8 merged after 72. So after 72 a body shows which law it read against its diff's paths, and the next audit can count a law unread; for the earlier twenty-one this one cannot.
- The one-home entry's Doubts (2026-12-25): "no audit reads the body's law pass cell today, a gap for the next audit's rule; the audit's per-row count cannot show a reader never started", and, of the coherence reader's narrowed trigger, "the audit cannot show that loss either". This audit read the cells (the figures above). A reader never started is still invisible to a per-row count, and the paths the cell names are what lets the next audit hold each round's documents against its diff's paths. The coherence loss stays unseen: no receipt records what a reader not started would have found.
- The header entry of 2026-12-21, "A header says what its module holds, not who uses it": "a sweep run has one reader over the fixes where a ticket run's new text has two, and here the round's readers found fifty-four of sixty headers wanting a second pass, which the next milestone audit weighs against the tier's saving". The headers sweep (21) ran four rounds, its readability stops 90 in round one and 14 in round two, but no receipt gives the second pass's cost apart from the rest of its run, or what a ticket run's pair would have cost there, so the weighing the doubt asks is unread here; whether the first pass sufficed, read from header lines filed since, is in neither report either.
- The issue-design entry of 2026-12-24: "the next milestone audit's per-row count says whether its findings changed any build", "its" being the design round's; and the design round retired on one window, refused (the re-scope entry of 2026-12-25). Three runs ran a design round. In the issue runs 79 and 87 its law pass found 71 in each, adversarial 11 and 16, coherence 13 and 10, each column headed `rd (amended)` by the reader's reading. In 117 its cells give reader counts alone (nine law readers, one adversarial reader), blank to the audit. The round changed both counted designs before their builds, so it stands; its retirement count is the issue queue's sweep run's (the design round paragraph of `docs/agents/process.md`), not this audit's.
- The priority entry of 2026-12-27: "the milestone audit reads each closed ticket's size against its time table". The first placement is above.
- The entry "A review's readers run on a model other than the builder's": "the next milestone audit reads the sidecars' auditor verdicts (agree, widen, disagree, counted per round)". Neither report counted the verdicts, so this audit does not answer it, and it stands for the next.
- The re-pass entry of 2026-12-24: "the readability pair on a ticket run's re-pass is a cost no run has measured against one reader's". The entry of 2026-12-28 weighed it on its run's counts and kept the pair. The receipts reader's report (its section 2) gives the readability readers per round of each body, pairs in the re-passes of 50, 60, 72, 117 and 121, but no body gives a time or a finding count per reader, so those counts say how many readers ran and not what a pair cost against one reader; this audit adds no measure.
- The entry "The re-pass's rows and cap, the readability grain, one brief file per lane, the session's lane duties and the context floor land on the pages, from the first issue run", in its Reason: five findings of the audit of pull request 41's close, noted "for the next audit's verdict" (that pull request's test-honesty cells, its architecture row's fourth `no tracker` line, its TODO age unjudged, its time rows overlapping, the owner's own move of that run's notes after the run). The test-honesty cells are a case of the cells' form named above. The fourth `no tracker` line stands, since the readings table's last row still names four items. The TODO age now has a bound that closes, the last audit's entry for a project session (the previous entry), an issue session's anchor staying the readings table's. Overlapping time rows are summed as written, the Doubt below kept. The notes' move was the owner's, outside the audit's sensors.
- The first audit's open question: "Whether sessions merged carefully when nothing watched ... The next audit asks again". Twenty-nine merges on green, every one under the one login that every session and the owner share, so GitHub records no second merger (`gh pr list --state merged --json number,mergedBy` prints one group of twenty-nine: the adversarial reader of this change's first review round). The bodies and the close comments put the owner present at some closes by their own words (122's time table holds a row for the grouped rule on the owner's word; 69's body waits 84 minutes on the owner's ruling), and which merges the owner watched is unread in this window. The sensors read zero over it: no red on the base branch, no revert, no ticket reopened; two defects reached the base branch through one merge (41), found by the next issue runs' adversarial readers (57, 62), each with its loop shipped. That is a partial data point, where the first audit had none.

Debt swept. No test is marked expected to fail: `grep -rn -i -E 'expect.?fail|ignoreTest|xfail' test` prints nothing. `grep -rn 'TODO' src test` prints three lines. The first audit's TODO, the GitHub types becoming their own package at a second consumer (`src/AgentSessionTools/GitHub/Types.hs:113`), is swept and kept: no second consumer exists. A TODO added by pull request 23 and moved by 87 (`src/AgentSessionTools/Git/Internal/Diff.hs:170`: a path git quotes keeps its quotes in the diff header's parse, so no allow entry matches it, until a profile first needs one) is swept and kept, its trigger named in it and in the Doubts of the allow entries' decision. The third line is a test comment (`test/AgentSessionTools/ScanTest.hs:838`) naming that TODO's module before the move, `Git.Internal.Output`, stale since 87: a one-line wording fix for the close's filing rule. The census's candidates are the close's Census item's, not the audit's.

Refused: retiring or mechanizing a review row on this window (two windows decide, and this is the first cadence window: the previous entry); a budget on anything, a priority among them (the audit reads numbers as signals and sets none); re-reading the readers' cells by a second hand (the reader's classes stand under the review table's cell rule, and its uncertainties are named in its report); patching the rubric's `XS` row (the close's filing rule judges whether the pairs are a finding to file).

Doubts: the first cadence window is twelve days and twenty-nine receipts, where the next will be about three, so the per-row rule's two windows are unlike in size; each cell's class is one reader's hand reading, and the reader names the readings a second hand might make otherwise (a list of taught nouns read as blank, a "(count 0)" read as zero); the close share depends on which rows count as the close, which is why it is given two ways; the wall-time sums count overlapping rows as written, so a wall-clock span would be smaller, and the first pair against the rubric holds by two minutes of a subtraction of clock spans.

## 2026-12-29: Threads, checks and watch get a usage page from a staged pull request, their helps are cut to the contract under a budget, every listing shows one line per command, `page` prints a shipped page, and the README and the repository description say the purpose

The commands that read a pull request, `threads`, `checks` and `watch`,
get one usage page. `docs/use/threads-checks-and-watch.md` shows one
session's `threads`, `checks status`, `checks classify`, `watch` and
`watch --wait` on pull request #124 of this repository, which the
session opened for the page and closed unmerged before this change
merged: no earlier pull request of this repository had a review thread,
and no check of it had ever been red (thirty-three pull requests by `gh
pr list` and seventy-three green workflow runs by the Actions runs
listing, read before the staging: the run notes' reports/recon-github.md),
so the route the ticket "A Usage Page for the GitHub-Reading Commands,
the Helps Cut to the Contract, and a README & Repository Description
That Say the Purpose" set, a session on a public pull request with
threads and a red check, had no pull request to run on. Its first commit
added two trailing spaces to a README line, which the doc lint allows,
so its check passed (the design's draft had taken them for a lint red);
its second commit marks a README bullet with an asterisk, which the doc
lint refuses, so the required check fails on it; its third restores the
dash. The owner's account wrote its review, its two threads, the reply,
the resolutions and its one conversation comment; the page says all this
and keeps the repository's name, the owner's login and the check name as
the outputs print them, since the repository is public and the README's
Install section names it, with one placeholder for the state dir. The
Output law's nothing-internal line now states the reading the entry
"The package's author field is the owning account" made of that field,
an account already public as the repository's owner: a value the
repository already makes public (the README's Install section, the
package file's author field) is not internal, and a `docs/use/` page's
quoted output may carry the repository's name, its owner's login and
its check names. A staged commit that changed a test expectation was
made and never pushed (receipts/samples/commit-a-test-expectation.patch
under the run notes; no push capture holds it). The pre-push hook runs
`scan` through `nix run .#agent-session-tools` outside the dev shell,
which builds the package with its suite, and through `cabal run` inside
it, which runs no suite; the staged pushes ran outside it
(receipts/samples/push-a.out under the run notes, its `fetching git
input` line), so a tree whose tests fail could not push by that arm,
while a lint red could, since the hook's build runs the suite and not
the doc lint, a flake check of its own; the README's place in the
flake's file set (below) matters to `CliTest`'s README case alone, so a
README edit that breaks the table cannot push by that arm. The page's
sections, after the session itself ("One session, start to end"), are
titled by the question each answers (what a first poll prints; the item
kinds; the wake rules; how to call a wait under the harness's timeout;
how `--since` widens; the classes and the evidence lines; the next
command after each verdict; where the files are). The wake rules section
states the rules in the cli page's words and the Words list's, each with
its home, and states first, where no page said them yet, five: that
each item prints once, so a state already reported never wakes a later
wait; that only the required checks are watched; that a pull request
with no required check never wakes on checks; that a woken wait prints
no resume line (the `next:` line a bound prints, the same wait again),
its only next lines `pr update N`, one after each `behind` or
`CONFLICTING` item; and that a push makes the new head's checks a first
sighting.

`docs/use/scan.md` holds the way out of a missing merge base, moved from
the README's `scan` item word for word (de-indented, one blank line added
for the lint) under the section "When scan finds no merge base", which
`scan --help` and `pr open --help` now name in place of "the README's scan
section". The section also takes the cli page's own routes (the merge's
place after the fetch and the shallow check with its reason, the
`git-merge(1)` citation, the `set-head` route for a profile with no
`default-base`), so
the cli page keeps the tool's behaviour in that case alone and points at
the page for every route. This is the move the entry "With no merge
base `scan` says so on its verdict line and names the fetch of a branch
base" deferred to the day a usage page landed.

The `watch`, `checks status` and `checks classify` helps are cut to the
contract, the list the readability row of the review table
(`docs/agents/process.md`) and the ticket's Also bullet hold, the rule
the entry "The review reads the decisions log by heading, and a help's
reader reads its usage page with it" set: the flags, the argument forms
(`N`, `JOB`), the exits, the next command, the request count, the state
files and the line that says when to run the command; to these the help
adds what the command prints, the ticket's Route, and one line naming
its page and section, the row's last clause. The page line's tail has
one home, `Spec.pageLine` (`docs/use/<file>.md, section "<Section>";
agent-session-tools page <word> prints it.`), and each help writes the
words before it: `Its docs/use page is ` where a help names its own
command's page, and the sentence it closes where `scan` and `pr open`
name the scan page for the cases they leave to it; `threads` gains the
page line alone. The cut departs from the ticket's drawn target where
the contract or a ruling asked, each with its reason: "the logged-in
user's" for "the signed-in user's" (the word the entry "The fix pass's
renames" ruled); `--profile` and `--json` keep their one shared text;
`--bound`'s text, shared with `gate wait`, is cut for both with no
figure of a limit ("under 600", 600 s being the harness's foreground
timeout, would contradict the two-hour bound a background call may
take); the figures (the 400-character body cut in text, the 24-hour
first window, the bound a background call may take) go to the page; the
kinds are twelve, `behind` among them, which the target left out
(`kindWord` in `Watch.Types`); the verdict is named as printed, `OK (WARN
on the bound)`, where the target said "a verdict", since the help says
what the command prints; exit 4's meaning says "the news that did not
wake the wait", since review round one found "held" taught nowhere in
the help; the page line takes the one form above and names the section
a reader of the help lacks, "What a first poll prints", where the
target named "(Watch)", no section of the page; `watch` gives the
request count of the open-pull-request search beside the
per-pull-request cost (the Output law's measured cost); and the helps
keep their next commands, which the target left out (`checks status`
names `checks classify N` after a red head, the `git merge` of the base
it prints after a conflicting one and `watch N --wait` after a pending
one or one with no required check registered; `watch` names `pr update
N` after a `behind` item or a `mergeable` item reading `CONFLICTING`;
`checks classify`, which prints no next line, says `checks rerun N JOB`
is the command to run next after a class that allows one): the target
drew the form, and the contract's list is the law. This engages the
entries "The checks' next lines name `watch N --wait`" and "The review
reads the decisions log by heading, and a help's reader reads its usage
page with it" by name. Of the two help literals the first of these
entries set, the description's sentence is now the one help line naming
`watch N --wait`, and the pending exit's `(watch N --wait waits for the
change)` went with the exits cut to the target's words. Issue #105
("Add A Watch Usage Page Saying What Wakes A Wait"), which this change
closes, has its two help asks in the flag entries: `--wait` says only an
item not yet reported wakes the wait, and `--wake` that only the
required checks are watched. The `--wake` entry names its two values,
`decisions` and `all`, and the page's section "The wake rules"; the list
of the events `decisions` wakes on, which the entry "The wait holds its
news, keeps its window, and exits 4 on the bound" gave one spelling
(`wakeRuleHelp`) for the help and the cli page, keeps its prose in the
cli page and in the threads page, which quotes it, and `wakeRuleHelp` is
deleted in this change. `gate wait`'s help gains its page line, the gate
page's section "The three rules under a tool timeout", and the shared
`--bound` text names a section of each command's page for the bound's
cap and a background call (`watch`'s, the threads page's "How to call a
wait under the harness's tool timeout"), which the entry "A wait's read
that fails for the network is read again at its next poll, and `--bound`
takes up to two hours for a background call" put in the helps; its
Refused line's "which the help already asks for" now holds through the
page. That section's heading named "the harness's 600 s tool timeout"
until review round two; a help names a section by its exact title and
holds no figure of a limit, so the heading lost its figure, and the
section's text keeps its figures. A help budget in `CliTest` holds
every command's description paragraph within `descriptionLineBudget`
(14) and every flag entry within `flagEntryLineBudget` (3), each the
measure of the cut `watch --help` as rendered. The red-first run before
the cut took the ticket's drawn target, 12 and 3
(receipts/build-red-first-1b.log under the run notes, its first line
naming them), since the cut help came after that red; it was red on
`watch`, `checks status` and `checks classify`. The first measure of the
cut help, 11 (the run notes' reports/build.md), was of a help short of
two contract items, the next command and the request count of the
open-pull-request search; review round one restored them, and the help
cut to the contract measures 14. This engages the refusals of a budget
raised to fit, in "The first milestone audit, one ticket late", "Two
run tiers, a filing rule for small findings, the theorem read at
milestone closes, and a shipped design section stops being patched" and
"One home per enumerated list, the page budget per page, and the law
pass by the Read-first table": a constant set from the measure of a help
cut to the contract is not raised to fit, and keeping 11 with `watch` on
the known list would leave the budget binding no cut help. Thirteen
helps beside the three were over a budget at the base, `gate wait`
among them, its `--bound` entry 11 lines (reports/build.md); `gate
wait` came off with the cut of the `--bound` text it shares with
`watch`, so `knownLongHelps` in `CliTest` lists twelve (scan, checks
rerun, `pr open`, `pr ready`, `pr body` and `pr update`, the two
transcript helps, the two census helps, commit, mutate), each coming off
the list when its help is cut, in the form of `knownLongLines` in
`ModuleRulesTest`. The page line is given to the helps this change cuts
or re-points, and to `gate wait` (above); `gate launch`, `gate status`,
`gate log`, `gate forget`, `ps` and `checks rerun` have a page and no
line yet, listed as `pagelessHelps` in `Page.DecisionsTest`, and the
close files the ticket "Every Help Whose Command Has A Page Names It In
One Line: The Gate Leaves, ps And checks rerun" for them; `gate run`,
the supervisor `gate launch` starts, whose help opens "Internal:", owes
none, and the test passes over it.

Every listing, the program's help and each group's, shows one line per
child, in the order the program's help, or its group's, lists them: the
command word and its summary, `summary`, a new field of the spec and an
argument of `group` (the child node's `shape`, the mode a listing shows,
is built from it, while the cmdargs mode a command's own `--help` comes
from keeps the whole help);
the program's help says `COMMAND --help` holds the contract, its items
listed once there, or, for a group, lists its commands, and that `page
COMMAND` prints the page, and fell from 369 lines to 32 (`agent-session-tools
--help | wc -l` at the base and at the change); the listing case was seen
red first (receipts/build-red-first-2.log under the run notes).

`page COMMAND` prints the `docs/use/` page of a command's word as the
shipped file holds it (the pages are cabal data files, read through the
`Paths_` module the tree already imports for its version; the flake's
file set gains `./docs/use` and `./README.md`), exits 0 when printed and
3 when the word names no page: a word no command of the program's listing
has is refused with `agent-session-tools --help` next, a command with no
page with `COMMAND --help` next, its stop pointing at the program's help
for what that help's contract holds, and a group with no page with the
same next command, its stop saying the group's help lists its commands,
each with its own help (the first build of `page` refused every word one
way, and its next line for a word no command has exited 2:
receipts/rr1-fix-red-first-1.log under the run notes). It reads no
profile, makes no request, keeps no state and adds no flag of its own:
the shared `--profile` and `--json` are accepted, `--profile` ignored
(the flags stand at 16 of 16 on `ModuleRulesTest`'s count line, which
counts a long flag once however many commands take it, so a command with
the shared flags alone adds none, as the entry "`mutate` runs a mutants
file against the suite in a worktree of the checkout, each mutant under
a limit derived from the unmutated run" read the same count for a
command with no flag of its own). The name is `page`, not the ticket's
`usage`, which collides with `transcript usage` and with the "usage
error" phrase of the exit-2 stops. The table lives in
`AgentSessionTools.Page.Internal.Table`, called by
`AgentSessionTools.Page` and `Page.Render`, and the wiring hands the
command the program's listing, each word with whether it is a group.
`Page.DecisionsTest` ties the mapping to the files both ways (every
target a shipped file, a page on `pagesNotYetLanded` passing while its
file is missing and failing once it lands; every shipped file a target),
and every section a help names, in its page line or a flag entry, to a
`## ` heading of the page its page line names, that page the one its
word's row gives; and the suite reads the shipped page through the real
data directory in the flake's check phase. `PageReport` carries the
page's file for the `--json` form, though the command's word determines
it: the file is the next read of whoever reads the JSON, and a report
carries what every consumer would compute the same way
(`docs/agents/cli.md`: a field joins the report so every consumer gets
it computed once), as the entry "A session is found by its id under
every project dir, and `SESSION` parses at the command line" keeps the
id beside the file. The command words stand at 31 of 31 on the same count
line, so under the entry "The command-word counter counts each command
path once" the next new command retires or merges one.

The README is the ticket's target text extended: one row per top-level
command of the program's help (`programCommands`), in its order
(thirteen, with `page`), the question each answers and where to read on
(a page's link where one exists, else the help); a test holds the table
equal to those words, in order, with no cell past `readmeCellLength` (76,
the target's longest), seen red against the old README
(receipts/build-red-first-3.log under the run notes; 427 lines in all
then, 71 now); the purpose paragraph's last sentence says what the
commands answer today; the Install sentence that said every command but
`doctor` runs inside a checkout names `page` too; the way out and every
command item are gone. The law pages follow: the Read-first paragraph's
reasons for `README.md` and `docs/use/` marking the cli page and the
testing page, and the testing row's paths; the dev loop bullet of the
Checks section of `AGENTS.md`, on which a lane of Markdown files alone
also runs the build and the suite when it edits a `docs/use/` page or
`README.md`, and keeps its hpack reason, with the briefs page's
sentences on that lane's loop and its untouched-tree build; the Git
law's gate-matching example, where a page the suite reads runs the suite
too, and its mention of the README among the homes of `commit`'s amend
rule; a new command's README row and summary, and a command with a
page's `pageTable` row and page line; the Output law's nothing-internal
line and the writing page's restatement of it; the Layout lines for the
README (its command table) and the three pages; the cli page's `page`
bullet, its help budgets and page-line rule, its scan pointer and its
exit table's row for 6; the testing page's files the suite reads, its
help tests and its wiring paragraph for `page`; the map's lines for the
`Page` modules; and the audit's numbers sentence, which now reads each
help's description paragraph and flag entries against the two help
budgets and counts the helps on `knownLongHelps`. The close sets the
repository's description after the merge to "One command for each
question a coding agent keeps asking about a GitHub repository, its
checkout or its own session: a report as text or as JSON, one meaning
per exit code, the rule the
hand-typed version kept breaking enforced, generic over any repository
through a profile on the machine." and adds the topics `coding-agents`
and `developer-tools`; the README's first paragraph and it say one thing.

Reason: a help is read whole by the agent on every call, so its length is
a cost paid per call, where a page is opened once, when the session is
about to run the command; the entry "A usage page for gate and ps shows
one real session beside the help" refused more help text, and the watch
and checks helps had grown past it through "the help does not say"
findings routed into the help. One home per workflow (the page) and per
contract (the help), and the listing and the README's table derived from
the program's commands rather than kept by hand (the bullet "Derive
before hand-keeping" of the Modules law in `AGENTS.md`),
since the README had drifted into a third hand-kept copy of each contract
checked by nothing. One page serves the three commands, as the entries
"No usage page in this change; the pr helps are written to the contract"
and "No usage page in this change; the transcript helps are written to
the contract" allow, and a help wording a test pins moved with its test,
the Doubt of "The process sections move to their own page, and a text
finding carries its replacement". The budget engages "One home per enumerated list, the
page budget per page, and the law pass by the Read-first table", which
refused a line budget as a check: the page budget stays the close's
signal, a page being read once by a reviewer, while a help's cost is per
call, and the tree already holds line budgets as checks over what an
agent reads (`lineLengthLimit`, `sizeLimit`); "The review reads the
decisions log by heading..." already said the budget lives in the test
with its reason. The README test engages the refusal in "The re-pass's
rows and cap, the readability grain, one brief file per lane, the
session's lane duties and the context floor land on the pages, from the
first issue run" of a test that guards a page's text: this test guards no
quote and no wording; it holds a derived listing equal to its source, as
the hpack check holds the committed .cabal equal to package.yaml, and the
refusal in "The module map goes; a module's header is its map entry" of a
parser for a header's wording is engaged the same way (the test parses
cells, never words). The figures stay out of the helps ("What review
round two found in the census commands", and the entry "`mutate` runs a
mutants file against the suite in a worktree of the checkout, each
mutant under a limit derived from the unmutated run"). The staged pull
request engages the entry "A usage page for gate and ps shows one real
session beside the help": its Doubt that pasted output ages is
inherited, the version and the date on the page; the staging is one
real session in that title's words: the outputs are pasted from
actual runs, and the threads were written by the owner's account for
the page, which the page says; a departure from nothing. The samples
could not come from the run's own pull request, which opens at the close
after the rounds, and a draft opened by hand for them would be the
hand-typed `gh pr create` that `pr open` retires.

Refused: keeping the README's command items (the README is for people
and holds no rules); a help sentence per wake rule (the page's); `usage`
as the word (the collisions above); file-embed or a generated module for
the pages (a dependency and an extension, or two copies); the budget
with no list of the helps over it today (twelve more helps would go
red: the thirteen over a budget at the base, less `gate wait`, cut with
the shared `--bound` text); a figure of a limit in a help; a draft
pull request opened by hand for the samples; the run's own pull request
as the samples' source; a page line in the other gate helps, `ps` and
`checks rerun` in this change (the ticket "Every Help Whose Command Has A
Page Names It In One Line: The Gate Leaves, ps And checks rerun", filed
at the close); `<checkout>` as a second placeholder (the state
dir's placeholder covers the whole path).

Doubts: a staged thread reads as staged, and the page says so; the
mechanism by which the suite reads a data file in the check phase (the
test runner setting the package's data-dir variable) is observed, not
read in Cabal's source; the thirty-one summaries are counted by the
test, not read, so a summary that drifts from its help is a reader's
finding; the help budget's two numbers are the cut watch help's measure,
and a help cut later may sit above or below them for a reason the
numbers do not know; the twelve helps on the known list stay over the
contract until their cut; the pages kind and the helps kind of the
readability row of the review table (`docs/agents/process.md`, the
matrix's re-pass column) both fire on a change like this (a help, its page and
the README together), and whether they fold into one pair is open; the
first wait's capture was overwritten by a later capture under the same
name and restored from the session's transcript of its output, so that
one block rests on the transcript, not on a file written at the run; the
`page` word's other sense on the law pages (the pages of `AGENTS.md` and
`docs/agents/`) is a prose ambiguity each page manages in its sentence.

## 2026-12-30: A 401 or 403 carries GitHub's words and the reply it came in, and the rerun's stop names doctor for a 401

`Challenged` carries a `Challenge`: how GitHub refused, and GitHub's
words. How GitHub refused is the field `how`, a `ChallengeReply`:
`Unauthorized`, a 401; `Forbidden`, a 403 that is not a rate limit as
`rateLimitOf` reads one (no `retry-after`, and no remaining budget of
zero); `GraphQLForbidden`, an HTTP 200 whose GraphQL errors hold at
least one typed `FORBIDDEN` or `INSUFFICIENT_SCOPES` and none typed
`RATE_LIMITED`. GitHub's words are the field `said`: the top-level
`message` of a 401's or 403's body, whatever the request, or the
messages of the forbidden GraphQL errors that carry one, joined by `; `.
It is `Nothing` when the body is not a JSON object with a `message`
string, when no forbidden error carries a message, or when every message
is empty or white space alone; `saidOf`, beside `Challenge`, holds that
last rule for both readers. The refusal's types and its words sit in
`GitHub.Failure.Challenge`, which `GitHub.Failure` re-exports, since
`GitHub.Failure` passed the size limit with them (520 lines against 500,
`ModuleRulesTest`). `classify`, in
`GitHub.Internal.Http.Status`, reads the words beside the status through
`decodeMessage` (`GitHub.Internal.Wire`, beside `decodeRejectedWrite`),
as it reads a write's 409 or 422 body. `graphQLData`, in
`GitHub.Internal.Http`, reads them from the forbidden errors; a
forbidden error with no message adds none. `decodeMessage` reads a
captured fixture, `test/fixtures/github/challenged-401.json`: the body
of the 401 GitHub answered to a placeholder token's `gh api -i /user`,
read 2026-12-30, its documentation URL's host neutralized as
`rejected-write.json`'s is, since no fixture holds an actual host (the
testing page). `GitHub.WireTest` decodes it, and `GitHub.HttpTest`
serves it in its two 401 cases.

`describeApiFailure` names the reply's status (401, 403), or the GraphQL
error's two types, where it had said `401 or 403`. It marks GitHub's
words off as GitHub's, ending the line: `GitHub refused the token or the
account (401); GitHub said: Bad credentials`. The line no longer ends
with `; run doctor`: every stop that prints it names `doctor` on its
next line (`gitHubStop`'s next; the rerun stop's 401 and GraphQL
refusals), so the advice printed twice, the first time without the
profile. `checksRerunStop` says a refused post's refusal once, its what
`GitHub refused the rerun` for every refusal. A 403's why is the two
refusals the job rerun post's page lists, then GitHub's words after
`saidAfter`'s marker: `agent-session-tools: checks rerun: GitHub refused
the rerun (GitHub); a 403, the token lacks the scope, or the run cannot
be re-run; GitHub said: Resource not accessible by personal access
token.`, then `next: agent-session-tools checks status N`, as before. A
401's why is `challengedWords`, beside `Challenge` as `rejectedWords` is
beside `RejectedWrite`: `agent-session-tools: checks rerun: GitHub
refused the rerun (GitHub); a 401, the token was not accepted; GitHub
said: Bad credentials.`, then `next: agent-session-tools doctor`, the
profile carried. `challengedWords` holds no endpoint's reading of a 403
(`a 403; GitHub said: <words>`); the two documented refusals are the
rerun post's alone, so the rerun stop composes that why itself. A REST
post never receives the GraphQL refusal; the stop still names it, with
`challengedWords` and `doctor` next, because `ChallengeReply` admits it.
Every other site matches `Challenged _` and keeps its answer:
`gitHubStop` names `doctor` next; `rerunErrorExit` answers `Refused`,
exit 3, for a refused post; `writeFailureClass` answers `WriteRefused`;
`apiFailureExit` answers `Unreachable`; `transientFailure` answers
`False`. No exit changes: `ChecksTest`'s rerun exit table holds every
reply with words and without, and its classify exit table holds the
refused read.

Reason: before this change, `classify` mapped a 401 and a 403 both to
one `Challenged` with no payload. The status was lost, and the body was
never read. So two lines named the kind of refusal and not what GitHub
answered: `describeApiFailure` printed `401 or 403` for both, and the
rerun stop guessed `(403)`, with the two documented refusals as its why.
The Output law says a refusal names the fact it found. Its refusal is
the tool's own stop, exit 3; a stop for GitHub's refusal of the token
exits 3 too, and the same line binds it. The rerun stop's old form was
read from the code, not seen live: `RerunPostFailed Challenged -> gitHub
"GitHub refused the rerun (403)" ...` printed `(403)` and `checks status
N` for every `Challenged`, a 401 among them (receipts/build-red-first-2.log
under the run notes holds the red). That stop differs from a read's only
where GitHub accepted the token for the rerun's two reads and refused it
at the post: the rerun reads the checks and the run before it posts
(`ChecksTest`'s call list), and a read's 401 already named doctor. The
ticket's block asks that doctor stay the next command for a 401, so
`Challenge` keeps the two facts the reply carries. The 403's why keeps
the two refusals the job rerun post's page lists ("Re-run a job from a
workflow run", the 403 Forbidden row). The entry "The rerun decision is
pure, refuses an unclassified job, and records the post before the poll"
had cut that why to those two, so as to carry no reason its source, that
page, did not give; GitHub's words come from the reply itself. That
entry's fix-pass amendment ruled `checks status N` next for
`RerunPostFailed Challenged` on the premise of a 403; the 401 parts from
it there, and the 403 keeps it. The one-refusal form is the form the
entry "A write's failure exits by its failure; every differing field is
named" settled for a rejection: the what says the refusal, and the why
is the reply, then what GitHub said. The entry "The GraphQL error `type`
field, and what each classified value rests on" doubted that an
unreceipted value's message may matter more than its class; the message
now rides the challenge. `INSUFFICIENT_SCOPES` is still read as a
refusal from its name alone, its live receipt still open, as that entry
says; its "challenged says run doctor" now holds through the stop's next
line. The words are GitHub's or absent, never the tool's: the tool's
placeholder `an error with no message` stays the `GraphQLErrors` line's,
which names what the tool did not get. The build's first form put the
placeholder in the words; the HttpTest case "a GraphQL refusal whose
forbidden errors carry no message carries no words ..." was seen red
first (receipts/session-red-first-1.log under the run notes). A message
empty or white space alone is no words either, since a line ending
`GitHub said: ` names nothing; that fix was seen red first too
(receipts/rr1-fix-red-first-1.log under the run notes).

Refused: `Challenged (Maybe Text)`, the words alone. The rerun stop
could not then tell a 401 from a 403, and the ticket's block asks for
doctor next on a 401. The only true line that shape could print would
read `(401 or 403)` for both, and it would lose doctor on a 401. A
`Forbidden` for the GraphQL challenge: an HTTP 200 printed as a 403, the
false word in the stderr line that the entry "The request-failure sum
keeps the design's six constructors and adds three" refused. The two
GraphQL types as a vendor enum: GitHub does not document the `type`
field as a closed list (that entry's Doubts), and the tree reads both
types as one fact. A fold or a cut of GitHub's words in `said`: `said`
is kept as sent, as `GitHubSaidData.message` is. The stop line already
shows a control as `?` (`renderStop`'s `plainText`); a cut, a length
limit like `UnshapedBody`'s 200 characters, is not added. Whether the
two fields' words are folded or cut before the stop is one question for
both; it is left to the close's filing rule (the close checklist of
`docs/agents/process.md`), and this entry files nothing. The
`X-Accepted-GitHub-Permissions` header: a second fact with its own
shape, outside the ticket's block.

Doubts: that a 401's body is a JSON object with a `message` string rests
on one capture, the fixture above. That a 403's is too is UNCHECKED: the
page "Troubleshooting the REST API" names the message for "Resource not
accessible" and shows no example body. The first live 403 on a rerun
post records it, copied into a fixture by the session that meets it. A
body of another shape loses only the words; the line still names the
reply and the next command this change gave it. The
`X-Accepted-GitHub-Permissions` header of a 403 names the permissions
the token lacks, the next fact a session may want on the line. The page
"Troubleshooting the REST API" ("Resource not accessible") names it;
that GitHub sends it on a rerun post's 403 is UNCHECKED, and the same
first live 403 records it. Some of GitHub's messages end with a period.
GitHub's words end the line, so `renderStop` drops that period before it
adds its own, and the line ends with one. No gloss before `; GitHub
said: ` ends with a period, so no `.;` appears there; the one left is
between GitHub's joined GraphQL messages where one ends with a period,
as in a rejection's words. The 403's next stays `checks status N`. The
tool cannot tell the two documented refusals apart without matching
GitHub's words, and no page fixes them; the agent reads the words, now
on the line, and runs `doctor` itself when they name the token. GitHub's
secondary rate limit may come as a 403 with neither header; it reads as
`Forbidden` with GitHub's words, as it read as `Challenged` before. A
class for it is outside the ticket's block and is filed at the close.
The pull request writes' refused line still doubles the refusal
(`GitHub refused the write (GitHub); GitHub refused the token or the
account (403)...`); that text is older than this change, and it is filed
as a wording-sweep line naming `challengedWords` as its fix.

## 2026-12-30: A one-line-fixes sweep: sixty-one lines, fifty-six applied by three lanes, twenty-three sites widened, five left out

A sweep run over the one-line-fixes sweep ticket's sixty-one lines (the
first sweep ticket under the filing rule: its description's twenty-seven
lines and the thirty-four lines three closes appended as comments), each
a haddock, a header, a comment, a case name, an export, a rename, a pin
or a page clause a review found outside its own change, with its fix:
fifty-six land, twenty-three sites beyond the lines' own are widened,
and five are left out. Three printed texts change: the shared `--json`
flag's help, "Print the report as JSON instead of text", in every
command's help, pinned by no test; the `pr update` help's paragraph,
which takes the renames entry's word, "the logged-in user's", pinned by
no test; and the census text's cover column, which prints `watch` for
the `gh-bot-comment-poll` row, the one data row that changes, its three
pins and its golden edited by hand to the new value, never written by
the suite. No other behaviour changes. The receipt is the flake check, green in
each lane's worktree and on the landed tip, which the pull request's
required check runs again, and the test lane's eight red-first logs
(each a strengthened case seen red against a defect injected by hand
for one suite run and reverted, or a pin seen red against the old row).
Reason: the filing rule of the close checklist (`docs/agents/process.md`)
sends a one-line fix to a sweep ticket, and the sweep tier takes the
ticket as one pull request; each fix serves the law its line names,
most of them the intrinsic-facts rule of `docs/agents/writing.md`,
Haddocks, the Tests law's "every assertion names its claim", or the
plain words rule of its Prose list. The build ran as three builder lanes
with write sets disjoint by file (the modules with the two test files
their fixes reach; the test files with the five modules their fixes
reach; the pages), each in a linked worktree, landed by rebase and
fast-forward as the second wording sweep's were; the pages lane ran the
doc lint as its dev loop, the form the builder template now carries.

The rulings that state a rule or pick a form, each with its reason. The
briefs page's lane names: where two touched files share a part (the
base name in lower case, without its extension, so `cli.md` beside
`Cli.hs`), the one with the shorter path keeps the plain part and each
other file's part joins its directory's name (`cli-doctor` beside
`doctor`), and every file of the shared part joins its directory's name
where no single path is shortest, a mechanical rule a generator can
apply, two joined names alike left unhandled; the rows' reader is named
`rows` in every round at every site of the briefs page that still gave
round one a reader per row, and the reader template's Scope slot gains
its round-one arm, since the process page's readers paragraph is the
rule's home; the rows' reader's Law slot carries the decisions log's
Refused and Doubts extract, with the law pass row's command and its
bound, at its home, the process page's readers paragraph (its round-one
and re-pass sentences), and at the briefs page's two copies, since a
budget raised to fit is a Refused line's finding (the line's ruling
named the Every brief law item as the home; round one's readers found
the briefs page's own pointer naming the process page); a changed command's
rendered help is read with its usage page in round one's Seed and Scope
arms, as the readability row requires; `commit` joins the step words
and the Commits line names its log, in the raw-exit form with no
`-mend` and no `-2`, since the line named no log for the commit's
receipt (a template slot with no fill) and a lane commits once; a
dev-loop step run again before the gate, when the run is no mend, logs
under `-2` (`-3` for a third run) with the first log kept, since a
rerun written over its first log loses that run's receipt; a step the
harness moves to the background is read from its own log once its
`EXIT=` line is there, since the step writes into that log and the
harness's output file holds only the harness's own exit line (round
one's prose law reader backgrounded such a step: the harness's output
file held 22 bytes, a blank line and its `[exited with code 0]`, and
the step's log held the step's output and its `EXIT=0` line); a fix
lane's brief's md5 is read at its dispatch, by the script where one
generates the brief and else by the session, never carried over from
an earlier brief, and the opening's expected hit and misfill sentence
name the builder brief's decision-text md5 beside the reader template's
artifacts slot, since two briefs of the usage-page change promised an
md5 and gave none; a decision moved behind a fence brings its test's
home as a flagged ripple, an existing module the report names as it
names a file the compiler forces, and the restart's discard lists both
among its ripples, since that change's first fix lane had to ask for
the fenced decision's test module. Each of these five clauses gains its
reason in the builder template's reasons list too. The Read-first table's
architecture row says a failure, error or refusal type's shape rules
are the Errors group, with the Types group's line on a refusal's
payload and the Bindings and docs group's line on a refusal sum's
haddock, and that the architecture page's Exits bullet holds the rule
for an error or a refusal type's exit function, since the page holds no
shape rule for them and its Exits bullet names no failure type. The
readability cell of a re-pass records each reader's stops per file of
its group, at the matrix cell and the body table's section 2, closing
the gap of the entry "A re-pass groups its law readers into the code
laws' and the prose laws', its readability pairs by the kind of file,
its own-read rows share one reader on a large delta, and the body's
column head carries the delta's size"; a stop counts once per reader, a
pair's second reader counting only the stops it adds, the group's count
being the sum, and the process page's readability row teaches a stop in
the readability sense, since a count nobody can follow for a pair
accrues nothing and the page's word "stop" names a session's stop
everywhere else. The owner's line's hold-on-push sentence says the body
is written again, on another machine, from only what the pushes made
before the hold left there, and that where no push came before the hold
the work is on the stopped session's machine alone, since under a hold
on the push nothing is pushed (every claim carries a receipt); the
handoff's message list and the body's section 8 take the same
narrowing. The dry-run sentence of the cli page names a failed read's
or call's exit as the exit table gives its failure (6, or 2 for what
the call named and GitHub or the disk lacks), checked by each writer's
error-exit function and its enumeration case, since round one's readers
found the `pr update` bullet's words narrower than the writers' exits
(a missing body file's 2; `pr ready`'s 3); a profile error's exit 2 is
every command's and stays in the top help. The architecture page says
`Pull.Internal.Read` holds, beside its reads, the write `pr open` and
`pr body` share and a pure function three `pr` commands use, and why
they sit there, since the page named only `Gate.Internal.Read` as
holding more than reads, and a doc changes with the code it describes;
the testing page's gate and ps bullet names the exits tied to each
command's help list, since every sibling bullet names its own tie and a
doc says what the suite holds. Round one's dispositions add two more:
the helps kind's lane part, `help`, now names round one's reader of the
changed commands' helps too, since the page named a part for a file, a
group and a re-pass's kind alone; and the decisions-reader paragraph
says which of its words bind the rows' reader, the extract's command
and its bound, since the paragraph told that reader it was the
decisions reader. In the code: the four
path placeholders take the tree's eighteen siblings' spelling,
`{owner}/{repo}` and `{number}`, one name per thing; `dirtyRowsShown`
and `binaryWindow` leave their export lists, each a public export with a
test or a haddock link as its one visitor (the in-module links stay: a
haddock warning, which fails no check; their count is under Doubts);
the request client's field is `reservedStart`, what it holds; the
launch renderer's haddock says a row's two status letters are git's
and a renamed or copied row's `(from OLD)` suffix the tool's own, git
2.56.1's git-status(1), Short Format, spelling a rename
`<xy> <orig-path> -> <path>` (the code lane's quote from `git help -m
status`), which the haddock writes as `XY ORIG_PATH -> PATH`, the form
being the same; `Padding` and `aligned` move from the census renderer to
`AgentSessionTools.Text`, the shared helpers' one home, and the
transcript renderer lays every model row out through one call and cuts
the lines back by group, since one set of widths aligns the session's
and the subagents' rows, a set its per-row layout had shared between
them by hand; the
pull request refusal builders and the census stop builders take plural
names, `pullOpenRefusalStops`, `pullBodyRefusalStops`, `scriptsStops`,
`commandsStops`, and a sentence under `Render`'s stop-lines section
head names the builders that return several (a doc chunk inside an
export list, the tree's first, which the build, the formatter and the
haddock check accept); the census cover sum gains `WatchCover`, the
bot-comment row's cover, since the row's first alternative, a poll of a
pull request's own comments for a bot's, is what `watch N --wait` does
under the profile's `[watch] bots`. In the tests: the fake's activity
call carries a named record, `GotActivityData`, at its twenty-five
sites; the doctor fold case's note holds an ESC beside the carriage
return, so a fold of one control alone fails; the two next-command pins
carry a newline, the refused line read from its cost column to the
text's end and each stop pinned whole, since a next command prints raw
and the newline splits its physical line, which the pins now show; the
doctor stepping case gains a third world (a broken login, token and git
line on the stepping clock), keeping its name's claim over narrowing
it; the carriage-return case runs over all six file problems; the
help-lists case pins the listing's words exactly and in order through
`commandWords`, since `assertContains` is a substring check and a bare
word passes inside another summary; `exited` goes from the launch
cases, `Build`'s `launched` taking its uses, since the launch renderer
never read the exit it carried.

The lines left out, each with its reason: the testing page's
`transcriptKeys` clause (no sentence of the page says it; the pickup's
read, a grep of the page); the Layout's README line against the
Read-first paragraph (both say "the command table" since the entry
"Threads, checks and watch get a usage page from a staged pull request,
their helps are cut to the contract under a budget, every listing shows
one line per command, `page` prints a shipped page, and the README and
the repository description say the purpose"); `parseAbsoluteDir`'s
haddock (it names its three users since the entry "`notes-root` is
absolute, `procedures` and `skip-dirs` are optional, and `[census]` is
required only by `census scripts` without a `DIR`"); the design round
for a ticket that claims a feature issue (below); and the written
coverage gaps for the pull request writes' not-found cases and `pr
update`'s shallow clone (Refused, below). Three lines are applied in a
residue smaller than their words: the `NonEmpty Stop` return the pull
request refusal builders already have, leaving their plural names and
the stop-lines sentence; the `isBinary` and `binaryWindow` move to
`Text` that the entry "What `census scripts` counts, and what a row
carries" already made, leaving `binaryWindow`'s export; and the dry-run
exit sentence of the cli page, which the second wording sweep rewrote
with the failed read's exit unnamed, leaving that exit, which this
sweep names.

The widenings, the same phrase or the same defect at sites the line did
not name, fixed in the same edit: "the logged-in user" at five `pr
update` sites (the help among them), the watch wait's search haddock in
`Log.hs` and a test case name the line predates, beside its four open
sites (eleven in all); the plural names at the two
census stop builders, beside the two pull request builders; the
`Git/Effect.hs` header's rewrap, beside `Git.hs`'s; the rows' reader
at the reader template's preface, its Scope reason bullet and its
design-round arm's quoted sentence, its Scope slot and the body table's
section 2, beside the five sites named; the decisions-reader paragraph
saying the rows' reader takes the extract, beside the line's home and
its two copies; the per-file stops at the body table's section 2,
beside the matrix cell; the hold-on-push sentence of the owner's line,
the line's named site being done already; and, in round one's last
pass, the same narrowing at the handoff's message list and the body's
section 8, beside the hold-on-push sentence; the launch renderer's case
name, beside its haddock; and the rows' reader's earlier report at the
reader template's Re-pass slot and its reason, beside the five sites
named. Each widened site carries the
phrase its line names, so it is reviewed against that line's text; a
sweep line's fix at every site of its phrase is that line's own fix, as
the two wording sweeps' entries set it.

Four sites pair with a bullet of a public sweep issue (the same fix at
the same site): the help-lists case's command list (#47), the step
words and the Commits line's log (#47), the dry-run exit sentence of the
cli page (#46), and the Gate line's rerun log name (#47). Each is built
here as the ticket's own line; neither issue is claimed, and the pull
request body names each pair so a personal session that picks the issue
finds the defect mended; a bullet's further ask beyond the line (the
`launch` and `wait` step words; "prints the exact requests" for `pr
update`; the lane's course on a dev-loop red) stays the issue's. About
a hundred and thirty more bullets of #46 and thirty of #47 edit a file
a line of this sweep also edits, for a different defect (the counts of
the pickup's reading lanes, approximate); the file moved and the bullet's defect
stays its queue's.

Engaged, the Refused and Doubts lines the pickup's read found bearing on
a line's fix (none refuses one), each line's standing beside the entry
in one sentence, the three left-out lines' entries last:

- "A dirty tree prints its count and ten rows": the ten-row constant
  and its haddock stay beside the renderer; only its export goes.
- "The GitHub fakes live inside the GitHub fence": its reason, a
  test-only export is a public export with one visitor, is why
  `dirtyRowsShown`'s and `binaryWindow`'s exports go, the scan test
  pinning the window through `isBinary`'s edge rows.
- "The fix pass's renames": its ruled word, "the logged-in user", is
  carried to the eleven sites still saying "signed-in"; its `*Stop`
  stem stays, a builder that returns several taking the plural as
  `scanStops` did.
- "Threads, checks and watch get a usage page from a staged pull
  request, their helps are cut to the contract under a budget, every
  listing shows one line per command, `page` prints a shipped page, and
  the README and the repository description say the purpose": `--json`
  keeps its one shared text, now in plain words; the watch help it
  moved to "logged-in" is finished elsewhere; the help arm of the reader
  template adds no help text.
- "The title parses at the command line; the remaining refusals
  accumulate": the builders of those accumulated refusals say so in
  their names; its every-refusal-at-once rule is unchanged.
- "A branch that adds a file whose name matches the profile's scratch
  patterns fails `scan` and is refused by `pr open`": its Doubt on
  `pullOpenRefusalStop`'s two bare `FilePath`s stands under the new
  name (#47's newtype bullet stays #47's).
- "What `census scripts` counts, and what a row carries": `isBinary` and
  `binaryWindow` stay in `Text`, where it moved them.
- "The transcript text forms and their words": the counts stay
  right-aligned and the cost as it is, its refusal of a left-aligned
  cost column holding under the moved helper.
- "A profile's allow entries scope one of its terms to named paths of
  the checkout it is in use for": `aligned` moves unchanged and no other
  renderer's alignment (scan's allowed line among them) is converted;
  the scan test's comment points at the TODO in `Git.Internal.Diff`,
  which that entry's Doubts named under `Git.Internal.Output`.
- "What review round one found in the census commands": the cover stays
  a closed-sum constructor, as its Refused keeps it; its cover set left
  the bot-comment row coverless ("as every other row has none") though
  `watch` had shipped three days before (02626c8 on 2026-12-19, round
  one 898898f on 2026-12-22: this sweep's fix lane's spike, `git log`
  and `git merge-base --is-ancestor 02626c8 898898f` exiting 0, its
  receipt under the run notes), and this change reverses that judgment
  for the row alone, since the row's first alternative is what `watch N
  --wait` does under the profile's `[watch] bots`; its other coverless
  rows keep none.
- "The close checklist's census item runs over every session and the
  whole notes root, and a ticket carries a row's name and counts, never
  a sample": a row that names its covering command is the theorem met,
  so the bot-comment row leaves the candidates at the next close.
- "What review round two found in the census commands": the cover names
  the row's first alternative, a pull request's own comments; the
  comments of the issues a pull request names, which the pattern also
  matches, stay the public issue #27's ask, for a close to judge as that
  entry's split rule says.
- "An echoed line keeps its characters; only a control that breaks a
  line is folded": the note's pin now holds an ESC beside the carriage
  return, so the rule is pinned as written.
- "Doctor's seventh line is the gate log dir, skipped without a `[gate]`
  table": the next command stays raw, as its Refused rules, now pinned
  with a newline too, so the cost its Doubts name shows in the pins as
  one next line printing on two physical lines.
- "The re-pass's rows and cap, the readability grain, one brief file per
  lane, the session's lane duties and the context floor land on the
  pages, from the first issue run": a report is still named after its
  file's part, the directory joining only where two files of one change
  share it; its Refused of a resumed lane's early commit stands (the new
  log names the one commit's output); its Doubt on reading a
  backgrounded wait's file is not widened, since a dev-loop step the
  harness moves is read from its own log, which ends with the step's own
  `EXIT=` line, and never from the harness's file.
- "One home per enumerated list, the page budget per page, and the law
  pass by the Read-first table": the lane names keep their one home; the
  process page's readers paragraph stays the rows' reader's home and now
  names the extract, the briefs page's two sites being its copies; its Doubt on a held push's
  successor is now said at the hold-on-push paragraph too; the two Law
  slots stay its exception (a), equal to their home word for word.
- "The review reads the decisions log by heading, and a help's reader
  reads its usage page with it": its rule now reaches round one's Seed
  and Scope slots; its Refused of a reader per entry stands, the extract
  being one command over every entry's lines.
- "A re-pass groups its law readers into the code laws' and the prose
  laws', its readability pairs by the kind of file, its own-read rows
  share one reader on a large delta, and the body's column head carries
  the delta's size": its gap, a count per file in a re-pass, is closed;
  its Refused of a readability reader without its auditor stands, and
  so does its Refused of merging the decisions reader into the prose
  reader; its open Doubt on folding the helps pair into the pages pair
  stays open.
- "A second wording sweep: two hundred and twenty-six lines, two hundred
  and twenty-three applied by four lanes, twenty sites widened, three
  left out": its grouped rule now reaches the briefs page's lagging
  sites; its dry-run exit sentence gains the failed read's exit, its
  Refused of the "prints the exact requests" fix staying #46's; its
  Doubt on a template copy rippling across lanes' files stays open, this
  fix adding a fenced move's test home, a different ripple.
- "A second run on the owner's word, a hold on the owner's word, a
  session with no context figure, a lane's red on its own line, a row
  per disposition, generated briefs, the edit rule bound to the tree,
  the adversarial fallbacks in the template, the body's coherence read,
  the sweep line's number, a census verdict kept and the decisions
  reader's bound land on the pages, from the second issue run": its
  Doubt's older wording ("the branch and the last commit's message
  alone") is the text the fix narrows; its Refused of a script as the
  record holds; its Refused of a second copy under one path is kept, a
  rerun taking `-2` with the first log kept, and a rerun before the gate
  is no mend.
- "The checks reads the commands share live in `Checks.Internal.Read`"
  and "The pr modules follow the checks group; `WriteMode` moves to
  `GitHub.Write`; `Title` lives on `NewPull`": the shared-reads rule
  stands; the page now names the one write and the pure function
  `Pull.Internal.Read` holds beside its reads, as it names
  `Gate.Internal.Read`'s path builders.
- "A pull write answers the request it did not send, built once for
  both interpreters": its "a dry run is done, exit 0" holds for a dry
  run that reaches its write; a read that fails before it exits by its
  failure, as the real run does.
- "Two run tiers, a filing rule for small findings, the theorem read at
  milestone closes, and a shipped design section stops being patched":
  the rows' reader now holds a budget raised to fit against its Refused
  line, with the extract in its brief.
- "The GraphQL error `type` field, and what each classified value rests
  on" and "A 401 or 403 carries GitHub's words and the reply it came in,
  and the rerun's stop names doctor for a 401": the `GraphQLErrors`
  haddock now names the classes they set, `INSUFFICIENT_SCOPES` still
  resting on its name alone; the checks case name keeps the 403's
  `checks status N` next and states the refused read's doctor next.
- "The token is read through the `Process` effect, inside the command
  that needs it": doctor's header says what it built, `readGhToken`
  through `Process`, where it had named a `Token` effect doctor lacks.
- "Doctor's lines and next commands when the machine is off the happy
  path": the profile line's haddock matches its next command per cause,
  pointing at `originNext`.
- "The request layer splits: `Http.Request` holds the request, `Http`
  the reads and writes over it" and "A job's log is a
  redirect to GitHub's storage, fetched without the token": `send`'s
  haddock names the classifier `fetchWith` takes, the redirect's own
  among them.
- "The detached start makes the log's directory, and launch's record
  wait is the profile's bound": the gate stop's haddock says the wait is
  printed only while the supervisor is live, as its standing-first read
  makes it.
- "A record the tool cannot read, and a file still there after its
  removal, name `rm -f` as next" and "`WatchError` gains
  `WatchStateUnusable`": the watch stop's haddock names both `rm -f`
  cases through `stateStop`.
- "The wait holds its news, keeps its window, and exits 4 on the bound":
  the renderer's haddock says the next line on the bound carries the
  call's `--bound` and `--wake all`.
- "A body's lines are split on the newline, a carriage return before it
  dropped": "normalized" says what the amendment's "stripped" meant,
  the entry's own text staying as written.
- "`checks status`'s exit: red, conflicting, pending, empty, else done;
  UNKNOWN decides nothing": the header names the per-check
  `checks classify N JOB` line under `--all`.
- "Doctor tells a program that does not answer from one that is
  missing": the present line's haddock says what each broken line
  carries, the exit code and the first stderr line for either program.
- "A header says what its module holds, not who uses it": `fanInLimit`'s
  haddock keeps the first measure and no later figure, now reading as
  set below that measure's widest module.
- "With no merge base `scan` says so on its verdict line and names the
  fetch of a branch base": the case name says what the text form prints,
  the clause closing the verdict and the scratch clause following it.
- "`gate status` exits 4 while a gate runs, and prints a verdict line
  first": the name carries its Refused, "FAIL outranking WARN", as
  "FAIL when any failed and none runs".
- "A thread's resolver rides its resolution": the activity test's header
  names `decodeReviewThread` as the reader of the captures'
  `resolvedBy`, as the wire test's group has since that entry.
- "An issue session triages by a stated rule, its decision text is the
  design, and a feature issue's design round runs before the build": the
  design round stays a feature issue's, as that entry gives it; the line
  asking a ticket that claims a feature issue to run it too is left out,
  by the mutate entry's one-case reason (below).
- "A reader names its repository by `-C`, a lane mends a red its edit
  raised on an older line, the design round fills every slot and keeps
  its reviewed text, a split that waits on another issue is a fourth
  ground, a second issue an issue session's text covers is an overlap
  claimed by no rule, its shared need built as the first issue's own
  ask, the handoff commits through `commit`, and the merge law runs
  through `pr update`": its rule that a kind no case reaches is reported
  as a coverage gap stands; the line's written gaps for the pull request
  writes are refused, the not-found path being reachable on the fakes
  (Refused, below).
- "`notes-root` is absolute, `procedures` and `skip-dirs` are optional,
  and `[census]` is required only by `census scripts` without a `DIR`":
  `parseAbsoluteDir` took the notes root as its third user there, so the
  line asking its haddock to name the notes root is left out as done.

Two rulings in entries' bodies are engaged by name. The mutate entry
("`mutate` runs a mutants file against the suite in a worktree of the
checkout, each mutant under a limit derived from the unmutated run")
chose not to write, from one case, the rule that a ticket claiming a
feature issue runs the design round: "the next such run writes the rule
with two"; the sweep's line asked for that rule, filed on the owner's go
to file it; no ticket has claimed a feature issue since (the ticket of
the entry "Threads, checks and watch get a usage page from a staged pull
request, their helps are cut to the contract under a budget, every
listing shows one line per command, `page` prints a shipped page, and
the README and the repository description say the purpose" claimed a
page issue, with no design round), so the count stands at one and the
line is left out, that entry's own sentence its trigger; the entry "A
session re-scopes or cancels an issue itself; the release machinery
goes; the previous entry's source is named" keeps its "Only issues have
design rounds", which stands with it.
The census-scripts entry moved `isBinary` and `binaryWindow` from `Scan`
to `Text` at their second consumer; the sweep's line, filed before that
move, asked for a move under `Scan.Internal`, which would undo it; the
line is re-scoped to what the dirty-tree entry's reason leaves:
`binaryWindow` leaves `Text`'s export list, its one outside reader, a
test's assertion of its value, going with it, the window's edge still
pinned through `isBinary`.

Refused: a written coverage gap for the pull request writes' not-found
cases (the sweep's line): the path is reachable on the fakes (the fake
GitHub answers not found for a pull request it does not hold, and
`failOn` scripts any failure on any call), so a note claiming no test
can reach it would be false, and the Debt ticket for the not-found
cases of `checks classify`, `pr open` and `pr body`, filed at the close
of the change the entry "A 401 or 403 carries GitHub's words and the
reply it came in, and the rerun's stop names doctor for a 401" records,
builds the cases themselves; the `pr
update` shallow-clone half, whose reachability is UNCHECKED, goes to
that ticket as a comment, so one ticket holds both. Refused too: a
claim of #46 or #47 for the four shared sites (two hundred and
sixty-odd personal-queue bullets for four sentences, the two wording
sweeps' reason); the lift of every column-aligning renderer onto the
one helper (the eight per-column sites spell their widths inline, not
the helper's rows-of-cells form; the second real instance, the
transcript's inline copy of the census helper, is the one the Design
law's rule reaches, and the rest are a line filed at this close on the
one-line-fixes sweep's next ticket); a move of the
`isBinary` cases from `ScanTest` to `TextTest` (the line asked for a
move under `Scan`, now moot, and `ScanTest` covers the helper on its
own); a rename of `exited` to a launch-record name in `RenderTest` (the
binding goes, since the launch renderer never reads the exit it
carried); the narrowing of the doctor stepping case's name (the third
world keeps the name's claim, which the suite can hold); a profile
error's exit 2 in the dry-run sentence (every command's, said once in
the top help); a trim of any page to the 650-line budget (the page
budget item of the close checklist files a page over its budget by the
filing rule, never a trim to fit; the counts stay in the body's
section 5).

Doubts: GitHub's own spelling of the pull request number's placeholder
(`{pull_number}` on its REST reference, UNCHECKED here) differs from the
tree's `{number}`, which the four haddocks now spell with their eighteen
siblings; a line filed at this close on the wording sweep ticket
weighs the vendor's word for the number, with the page as its receipt.
The `gh-bot-comment-poll` row's cover, `watch`, covers the row's first
alternative (a pull request's own comments) and not the whole of what
the public issue #27 asks (the comments of the issues a pull request
names); that alternative's pattern also counts a comment posted
through `gh api` to the same path (round one's adversarial reader's
spike), which `watch` does not make; a close that splits the row keeps
the cover on the reads of a pull request's own comments. A doc chunk
inside an export list, under a section head, has no precedent in the
tree and no rule on the writing page; whether the page should say so
is a line filed at this close on the wording sweep ticket. An
in-module haddock link to an unexported name is a haddock warning: the
session's gate log of the landed tip lists 254 unresolved link names
under its "could not find link destinations" warnings, 38 of them
hand-written links to unexported names and the other 216 generated
`Rep_` names; a check that counts them would make the three links this
sweep leaves (and the others before them) a finding. The builder
template's stop rule, "two consecutive tool failures", was read by two
lanes as not counting the harness's read-before-edit refusal of an
edit tool, which applies nothing; the rule's words do not say so, and
a line for the briefs page is filed at this close as a sweep line.

## 2026-12-30: The command-word and flag budgets are decided by the change that crosses them, and an agent's use of the tool outranks them

The owner's ruling, on the issue run that hit the word budget at 31 of
31: "you have freedom to decide unless you want me to make the project
session do that, you could also decide to do whatever with that internal
gate cmd you mentioned, its up to you, just don't hurt an agent's ability
to use this program or it's ux or discoverability because of internal
rules like "no more than 31"". The budgets (`commandWordBudget` and
`flagBudget` in `test/ModuleRulesTest.hs`) were set at the first command
line, 31 from the design's map and 16 from its usage lines, and are
"re-read by the next audit" (the close checklist's audit item in
`docs/agents/process.md`); each audit reads them and none sets one: the
audit, which runs at the close of the Debt cadence's run since the entry
"The audit runs at the close of the Debt cadence's run, over the window
since the last audit", read both budgets in the entry "The second audit,
on the owner's word, twelve days after the first" and refused "a budget
on anything, a priority among them (the audit reads numbers as signals
and sets none)", and an issue session runs no audit at all (the readings
table under The two queues gives the audit item to the project's
sessions alone). So the re-read the budgets wait on never decides a
budget; the path that does fire is the budget's own test, which fails
on the change that adds the word or the flag. So that change decides: it retires or merges a
word or a flag where an agent loses nothing by it, and otherwise raises
the constant in the same pull request, its entry saying why the new word
serves an agent better than a field of an existing command (the cli
page's "Commands grow by field within a subject, never by shape" read as a
question about the agent's use, not as a count), the constant's haddock
naming this entry. A word or a flag is never squeezed into another
command's shape to stay under the number, since the ruling puts an
agent's use of the tool, its ease and its discoverability, above the
count. This engages two refusals: "raising the constant here (a number
read as a target)" (the entry "The budgets land at 31 of 31 words and 14
of 16 flags") and "raising the constant to pass" (the entry "The
command-word counter counts each command path once"). Both refused a
raise whose reason was the red test; a raise under this entry carries the
agent's case for the word, and a raise with no such case is still the
refused one. The budget's first reason, the design's map of 24 commands
under 7 groups, no longer bounds the help: the program's help lists
five groups and the leaves beside them, and the open issues propose
commands beyond the map.

Refused: a print-only budget, as the fan-in limit is (a crossing would
then pass unread, where the red asks the crossing change for its case);
leaving the decision with the audit (it reads numbers as signals and
sets none, and an issue session runs none); retiring `gate run` from the listing only to free a word for this
change (a help an agent never runs is a fair thing to hide on its own
merits, which is its own ticket's, not a word bought for another
command).

Doubts: the agent's case for a word is a judgment the review rounds read,
with no test; the cli page's budget sentence, both constants' haddocks
and the test's over-budget message change with the command that first
crosses the word budget under this entry.

## 2026-12-30: `pr finish` closes out a merged pull request in this checkout, acting by default; the word budget is 32 and the wiring limit is 170

`pr finish N...` (#11) confirms each pull request merged, refuses every state
it cannot finish before any write, fetches the base, the head's ref
pattern and the pull request's head ref in one call with `--prune`, then
ticks the boxes its body's `- Ticks: #M <opening words>` items name (each
issue read once and written once per run, read back), copies each
scratch file of the head's worktree to the main checkout's state dir
under `finished/<pr>/` and removes it, removes the linked worktree or
switches the main checkout to the base, deletes the local branch only
when its tip is carried by the pull request's head, and fast-forwards the
local base. Every git call after the worktree listing names a path the
listing gave (the main checkout for the fetch, the reads of refs and
commits and every write; the worktree it reads for a status; the base's
worktree for a fast-forward), so none after a removal names the removed
worktree, since the root the wiring locates is that worktree when the
tool ran from inside it (the design round's readers' spikes: by `-C`
the removed path, exit 128; by `-C` the main checkout, exit 0). It acts by default:
every write it makes is recoverable (the copies, the branch on its proof,
the fast-forward, a tick an edit undoes) or is the one git's own removal
makes by hand, the ignored entries of a linked worktree, each named in
the plan; `--dry-run` prints the plan and the issue writes' requests and
writes nothing local but the fetch's remote-tracking refs and
`FETCH_HEAD`. The issue's body asked for a dry run by default; acting
by default is this session's own decision, on these reasons: every write
is recoverable or git's own, a default dry run would cost every finish
a second call, and it would teach agents to pass the acting flag
unread. The owner's ruling on this run is about internal counts (the
budget entry above) and is not this decision's ground. This engages the
entry "`--dry-run` and the printing interpreter are for what posts to
GitHub", whose Doubt says "a local write that is hard to undo (none
today) would argue for a dry run of its own; the first one engages this
entry": the removal and the deletion are that first one, and they are
withheld by the command itself on the posting command's `--dry-run`
(the `WriteMode` haddock in `AgentSessionTools.GitHub.Write`), with no
local dry-run interpreter, the fetch still run, as `pr update` skips its
merges. The merge proof is GitHub's `merge_commit_sha` on
`origin/<base>` (the commit on the base for a merge commit, a squash and
a rebase: the REST page "Get a pull request"), so the tree-match proof
the body offered is not built; the branch proof covers what a tree match
cannot, a local commit the pull request never carried. GitHub keeps
`refs/pull/<n>/head` after the head branch is deleted (the build lane's
spike over this repository's merged pull requests), which the branch
proof reads. The finish's git work is a local effect of its own,
`AgentSessionTools.Git.Worktree`, its reads and its writes together, run
over `Process` as `Git.Push` is, since `Git`'s interpreter stood at 488 of
the size limit's 500.

A tick uses the task list's own mark, `[x]`, and appends the pull
request's number, no word of the filer's changed, which engages the
refusal of "a re-scope that edits the issue's body" in the entry "A
session re-scopes or cancels an issue itself; the release machinery
goes; the previous entry's source is named": that refusal keeps the
filer's text, and a tick keeps every byte of it but the box's mark. It
also engages the entry "A body's lines are split on the newline, a
carriage return before it dropped": a body sent back must keep its
bytes, so the tick's lines keep the carriage return
(`linesKeepingReturns`, a name of its own beside `bodyLines`) and the
number lands before it.

The overlap with #34: the part this build covers is the need the two
share, a box a merged pull request finished, ticked with its number and
named by its opening words, nothing written when a name matches no box
or several; the rest of #34's ask stays #34's.

Widened past the issue's ask, each for an agent's next step: `watch`'s
merged item names `pr finish N` as its next line; the `cd` line when
the tool's working directory was in the worktree it removed; the
README's `pr` row.

The word budget rises from 31 to 32 under the budget entry above: `pr
finish` is the word that crosses it. An agent that has a merged pull
request asks what to do with its worktree, its branch, its base and its
issue's boxes, and no existing command's field holds that: `pr update`
is named for a merge of the base. No word was retired
or merged for it: `gate run` is the one candidate the budget entry
named, and it refused that as a word bought for another command.

Two helps join `knownLongHelps` in `test/AgentSessionTools/CliTest.hs`.
`pr finish`'s description runs past the budget of 14 lines since it
holds the contract an agent acts on without a page (what each proof
keeps, which writes are made on which proof, the dry run's one local
write, the `cd` line), and its usage page is #54's, not built here.
`watch`'s description reaches 15 lines with the merged item's next
line, and a cut of its older sentences is not this change's.

Re-scoped (An issue's design, part 3): ticking every remaining box of a
closed issue is not built, since it enforces no rule and breaks the one
the ticks serve, a ticked box being a finished one (#24's receipt of a
criterion closed unmet); the tracked diff is not saved, since a tracked
change in a linked worktree refuses, so the diff is empty whenever a
removal runs. The rest of #34's ask stays #34's.

The wiring limit rises from 150 to 170. The `pr` group's wiring module
stood at 149 with five chains and no helper to move; after the finish's
input building moved to `Console.AgentSessionTools.PullInput`, as `pr
update`'s had, the sixth chain left it at 169. The limit's reason is that
a wiring module past it "holds a decision that belongs in a command
module", and each chain calls a command on an input built elsewhere and
prints its answer, so the sixth chain is wiring, not a decision. This
engages the two refusals of a raise: "raising the wiring limit" in the
entries "A branch that adds a file whose name matches the profile's
scratch patterns fails `scan` and is refused by `pr open`" and "`pr
update` merges a behind pull request's base only after showing what the
base gained, and `watch` reports `behind` once per head". Each refused a
raise when something could move out first: the scratch entry moved a
decision out of the wiring, and the `pr update` entry moved the
building of its input to `Console.AgentSessionTools.PullInput`, which
runs no IO; here both kinds of move were made and what is left is
chains, a count that grows by one per leaf of the group.

Refused: `pr update N` taking the merged pull request (no new word, but an
agent looking for the close-out would not look in a command named for a
merge of the base); a show before the act, as `pr update` merges only
after one (a merge brings code to read, a close-out none); `git worktree
remove --force` (it would take untracked files the guard exists for); the
wildcard `refs/heads/*` prune (in a single-branch clone it tracks every
branch of the remote); a Markdown parser for the boxes (the entry "The
wrapped-paragraph refusal is added, lifted from the client's rule" refused
one as a dependency, and that stands: the boxes are read by a hand parse
over `Text`'s fence rule); a second wiring module for the `pr` group (one
per group is the layout's rule, and the raise costs less).

Doubts: an issue body another session edits between this run's read and
its write is overwritten with the read text and the ticks; ignored
entries go with the worktree uncopied, as by hand, and a scratch-named
file inside an ignored directory goes uncopied with it, since the
ignored listing is git's matching one (`--ignored=matching`), which
names such a directory once (the traditional listing names every file
under it, the lane's spike); a process other than the tool's own
sitting in the removed worktree loses its directory, a check `ps` could
make, filed at the close; a box inside a list item indented four spaces
or more, or in a block quote, is read by the code-fence rule, which
reads lines, not container blocks (the census entry's Doubt), so such a
box can be ticked, the none-or-several refusals its only guard; every
untracked file of a linked worktree under a profile with no `[scratch]`
pattern is a stop line of its own, uncut (the entry "A dirty tree
prints its count and ten rows" refused every row for the gate's
launch); the wiring limit will cross again at the group's next leaf.

## 2026-12-31: The pickup orders by priority then number across the milestones, the Debt cadence draws a Medium ticket first, and the audit reads the tracker

Supersedes, in part: the entry "Two run tiers, a filing rule for small
findings, the theorem read at milestone closes, and a shipped design
section stops being patched" (here, the tiers entry): its Debt
cadence's draw, "the fullest sweep ticket first", now second to a
`Medium` ticket of the milestone; its cadence's count, "two ticket
runs then one sweep run", now two runs that were not the cadence's,
then the cadence's run; its Doubt that the cadence (two then one) "is
read from the two newest Done tickets", now read from the two most
recently picked tickets whose runs ended or are under way; and its
theorem read "at every sweep run's
close", now at the close of the Debt cadence's run, whatever its tier.
The entry "Every ticket filed carries a priority, a size and its
blockers as blocking relations, and the pickup reads the priority
before the number" (here, the priority entry): its sentence that the
tracker's pickup rule "states the same for the earliest open
milestone", the same order (priority, no open blocker, the lowest
number) inside one milestone, where the rule now orders a ticket run
across the open milestones but two. And the entry "The audit runs at
the close of the Debt cadence's run, over the window since the last
audit" (here, the audit-cadence entry): its definition of the
cadence's run, the run the pickup "draws from the Debt milestone every
third run", now a run that may take the fallback's ticket from
another milestone; its count, "two ticket runs, then a Debt run", now
a count of whether a run was the cadence's; its reading that a missed
audit "reached no reality", now a miss (the paragraph that opens "What
was seen"); and two of its Doubts, the
Debt turn that finds no sweep ticket and no Ready ticket in the Debt
milestone, which the Debt cadence paragraph now decides, and the
theorem read's gap at a Debt cadence run that is a ticket run, "a gap
left for the next process change", which this change closes. The
priority entry's two Doubts stand: "no checklist item re-reads a
priority", and the tracker's pickup rule and the page "are kept in
step by hand"; this entry's Doubts name the loop this change puts
beside the second.

Three rulings of the project, each on the owner's question, land here
as reasons. The tracker's half of each ruling landed in the tracker's
project description before this change; the page's half is this
change. Clauses the description lacked went into it during this run,
each the project's call: the Debt cadence's fallback, at this run's
pickup, widened after review round one to a milestone whose Ready
tickets all wait on an open blocker; the `Medium` step's exclusion of a
sweep ticket, after that round; the cadence's count by whether a run
was the cadence's, after that round (the description's own updated-at
stamp, 14:04 EST on 2026-12-31); after review round two, the count's
readings of the runs it could not read (the paragraph that opens
"Round two's readers found"; the first of them stamped 14:29 EST and
the last 14:45 EST, and all of them read in the description whole at
14:56 EST, the session's read); after review round three, the count's
two most recent pickups, the ticket the owner's word gave and the
ticket the owner closed with no session's pickup (the description's
stamp 15:11 EST), and the pickup's read of a skipped audit (its stamp
15:16 EST); and, after review round four, that read taken from the
last close's pull request, a held run's audit owed at its own close
after the lift, and the test of when the owner's word gives a ticket
(its stamp 15:47 EST). Round four's other mends are the page's alone.
The clauses of rounds three and four are in the paragraph that opens
"Round three's readers found".

First, the pickup's order (ruled 2026-12-30, at the close of the change
the entry "A 401 or 403 carries GitHub's words and the reply it came in,
and the rerun's stop names doctor for a 401" records, on the owner's
question whether the Commands milestone ever closes). The tracker's
pickup rule ordered a ticket run by the earliest open milestone, then by
priority and number inside it. The Commands milestone never closes: the
census and the filing rule route every command into it (the Debt
milestone's description in the tracker says so, "so the Commands
milestone measures commands"). So while it held any Ready ticket, the
Process milestone's Ready tickets were never reached: two stood Ready
there at that close, one of them filed by the shaping session (this
log's first entry, "How the project governs itself", records the
shaping). The rule now orders a ticket run by priority, then the lowest
number, across the open milestones but two: the Debt milestone, which
the cadence draws from, and the milestone of the owner's
work-repository procedures, which is independent of the tool. That
milestone is named here by its description, since its name is an
internal repository's abbreviation, which the Output law of
`AGENTS.md` keeps out of the tree. A milestone no longer orders the
pickup. A milestone's close stays what the close checklist says, the
theorem read at 100%, and every milestone's figure is a signal (the
third ruling's paragraph). The owner made two suggestions, and each was read
against the simplest change and not taken. The first suggestion was a
cadence for the milestone close's duties. That cadence is already in
force: the audit at the close of the Debt cadence's run since the
audit-cadence entry, and the theorem read at that same close, whatever
its tier, from this change (the paragraph that opens "Two of the
project's own calls" says why). The second suggestion
was a frozen milestone, with the later tickets in dated cohorts under
a label, which would make milestones close. But the close's one
remaining duty already runs on the cadence, so the layout buys the
figure alone, at the cost of freeze and cohort rules and the move of
twenty-five open tickets (the Commands milestone's open tickets at the
2026-12-30 close, that close's read of the tracker). The trigger for
revisiting the layout is the audit's tracker count, as the ticket's
block set it: when the open count has risen at two consecutive audits,
three audits read, the question reopens. The open count will rise
while the closes file more tickets than they close: the three open
milestones took eighty-six tickets after the first audit against
eighteen closed in that window, by 2026-12-29 (the audit-cadence
entry's reading). That rise is the finding the audit's rule means,
against the loops that file and close tickets, never against the
sessions, and one audit's rise alone leaves the layout question
closed. The reopened question is whether to close the milestones to
filings, which the tiers entry refused. The entry of the third audit
read decides it with the rise's cause in hand, since the count itself
proves nothing about the layout, and where the answer is a change the
closing session files a ticket by the filing rule, as the audit item
says (round four's prose and adversarial readers).

Second, the Debt cadence's order (ruled 2026-12-31, at the close of the
first one-line-fixes sweep, on the owner's question whether the
long-help and page-budget tickets should be grouped and raised,
"doesn't every session pay that cost?"). The Debt cadence's run drew the
fullest sweep ticket first, and the closes' filings refill the sweep
tickets. So a `Medium` Debt ticket was unreachable: every third run
went to a sweep, and the `Medium` tickets waited behind a queue that
never emptied. There were six, the Debt milestone's `Medium` Ready
tickets at this run's pickup (the session's read of the tracker at
13:39 EST on 2026-12-31), of four kinds: a usage page, a help over its
contract, a page over its budget and a loop that misleads every
session. The draw is now, first, the milestone's
`Medium` Ready ticket with no open blocker that is not a sweep ticket,
the lowest number among equals, as a ticket run; else the fullest
Ready sweep ticket with no open blocker, at any priority, as a sweep
run; else the milestone's remaining Ready ticket with no open blocker,
the lowest number first, as a ticket run. The reason: the rubric's
`Medium` row has two halves, other work waiting on the ticket and a
defect that misleads every session, and the project reads the second
half as a defect every session reads, so its cost is every session's;
the Debt milestone's `Medium` tickets are of that half, each of the
four kinds. A page over its
budget costs every run that reads it whole: `AGENTS.md` and the
process page are read in every law pass, the process page at every
run's pickup and close too (the Read-first table of `AGENTS.md` and
the paragraph under it), and `AGENTS.md` at every session's start, as
the second audit's entry says. A help over its contract costs every
session that calls its command with `--help`, the first read the
README's reading table gives a session that uses the tool. A usage
page is the read that table gives next, and the help's page line sends
the agent there. A broken loop is the row's own example. A sweep
ticket's lines are one-line fixes, one line, one header or one export
each, fixed in its sweep run (the filing rule's words). So a
`Medium` ticket outranks a sweep ticket. A sweep ticket
is left out of the first step since its lines are fixed in its sweep
run, which the second step gives it at any priority. The Debt cadence
paragraph of the close checklist follows the description's words in
this change. It gains the fallback the description left unstated until
this run: a Debt cadence run that finds no ticket its steps take (no
Ready ticket in the milestone, or every one waiting on an open blocker,
and no Ready sweep ticket with no open blocker) takes the next ticket
by the project's rule in the tracker, its close still running the
theorem read and writing the audit, since the run is the cadence's.
The audit-cadence entry's Doubts read the audit half of that and the
case of an empty milestone alone; the case where every Ready ticket
waits on an open blocker is round one's readers', and the theorem read
at that close is this change's (the paragraph that opens "Two of the
project's own calls").

Third, the audit reads the tracker (ruled 2026-12-30 with the first, on
the owner's question "do you need a project management duty cycle at
every session close or on a cadence"): on the cadence, as one bullet of
the audit, not a new item at every close. One close sees one point and
no trend; the close checklist is long already; and the audit runs every
third run with a window and the rule that a count which does not fall
across audits is a finding against the loops, which this change
qualifies below. No loop on the path a
session walks read the backlog's growth. The close checklist's
milestone item asked only whether this close brings the figure to
100%, and the audit's numbers held no tracker count, so the tiers
entry's reading ("Of 76 tickets, 57 were open ... the backlog grew by
about 7 a day") was never read again. At the filing of this change's
ticket, on 2026-12-30, the tracker held 126 filed and 87 open, 69 Ready
and 18 Planned; at this run's pickup it held 131 filed and 89 open, 81
Ready and 8 Planned (the session's reads of the tracker, each date's).
Three tickets closed between: the triage of 2026-12-30 closed two
Planned tickets, after promoting eight to Ready, and the one-line-fixes
sweep closed on 2026-12-31. The audit item's numbers bullet gains the
tracker's counts: the tickets open at the audit, Ready, In Progress and
Planned by milestone; the tickets filed and the tickets closed in the
window; and each milestone's figure against the previous audit's
entry's. The open count is the one of them a loop should bring down,
read under the audit's rule; its rise is the finding the first
ruling's paragraph names. The filed and the closed counts are signals
read together as the window's growth, the filed count less the closed.
The filing rule raises
the filed count at every close by design. The closed count alone
measures the window's length: a window holds about the three runs the
cadence gives it, and a close closed one to four tickets in the tiers
entry's reading ("each close had filed 4 to 11 and closed 1 to 4"). No
milestone's figure is a finding. Every figure is a signal with no
direction, since every open milestone takes filings and its figure
"falls as often as it rises" (the audit-cadence entry): the Process
milestone took five of the eighty-six tickets that entry counts, and
its figure fell from 69% on 2026-12-29 to 58% at this run's pickup.
The audit item's general rule and the Words list's definition of the
audit say that a figure is a signal: the rule binds the counts a loop
should bring down, which the audit item names (the open count and the
misses by class), and every other number is read as its own bullet
says, the pages' lines and the helps against their budgets, the
window's tickets against the rubric, the review rows by their own
rule, and the rest as signals read across audits. The pages' lines
left that list, since the page budget item reads them as a signal and
files each breach, and the helps over their budgets are read beside
them as signals, their breaches filed by the filing rule (round four's
coherence, pages, decisions and adversarial readers); a help over its
contract still ranks with a page over its budget in the second
ruling's reason. A milestone's 100% close stays the theorem read's
trigger. The first comparison takes the figures the
audit-cadence entry records in passing, "100%, 34%, 69% and 4% in the
tracker on 2026-12-29", of which that entry names only the first, as
the milestone the first audit covered; this run's pickup read them as
the Spike & Core, Commands, Process and Debt milestones (100%, 38%, 58%
and 6% at this pickup, in that order). A new bullet holds the tracker,
read at the audit's close: its state as it stands for the counts, the
triage and the pickup rule's read, and its history for the starvation
read. It holds four reads. The first is starvation, in two halves.
The order check reads the first comment of every ticket picked in the
window, Done or In Progress at the audit, each naming the rule's draw.
It holds each draw, as its comment states it, against the tracker's
state history where that history reaches: the session's read of this
run's ticket at its pickup, between 13:40 and 13:45 EST on
2026-12-31, listed each state with its start and end times. The rest
is taken as the comment states it, unchecked (round four's entries
and pages readers); the fact left unchecked is in the Doubts. A pickup
handed off, or of held work, is read by its first pickup's draw; one
the owner's word gave stands outside the order and is passed over; a
first comment written before this change with no draw is passed over
too (round three's prose, decisions, coherence, pages and adversarial
readers). A draw the order would not have made is
the finding against the pickup rule. The age figure names
the oldest Ready ticket of each milestone the pickup draws from, the
ticket run's order's and the Debt milestone, never the independent
milestone of the owner's work-repository procedures, which nothing
draws from (round three's decisions reader), with the ticket's age in
audits, its Ready date in the tracker's state history the receipt. The
Debt milestone's age figure is read beside the cadence's own order: a
`Low` ticket there waits behind the sweep tickets, which the closes
refill. The age figure is a signal with no finding of its own, read
across audits as every signal is, since a ticket that waits across
audits is the normal case under the order: about three runs fall in a
window, two of them drawn by the order, against 81 Ready tickets at
this pickup, and the three open milestones took eighty-six tickets
after the first audit against eighteen closed, by 2026-12-29 (the
audit-cadence entry's reading). The
draw's place on the first comment follows: the pickup row's list gains
it, and the readings table gives it no place for an issue session or a
change with neither, whose pick is not the tracker's rule. The second
read is the Planned triage, whose outcomes are tried in order:
promoted to Ready when the ticket's block passes the theorem read and,
where a trigger is written on it, a trigger that promotes has arrived;
cancelled, with the test named on the ticket, when a trigger that
cancels has arrived, or when a test fails and no written fact can pass
it; else kept with a named trigger (a fact written on the ticket with
the outcome its arrival brings, promote or cancel), the trigger read at
each audit. A command ticket's recurrence test passes at a second
session's receipt. The triage never cancels a ticket for a test its
trigger waits on, so a ticket short of a second receipt is kept, which
is what the state is for (round four's pages reader found a cancel
trigger that arrived would have promoted). The Process law of
`AGENTS.md`, the states' one home, gains `Planned`, the state this read
reads, and says who may promote a ticket: any session, at a later
filing that brings its trigger, at a close that touches it or at the
audit's triage (round four's entries, pages, coherence, prose and
decisions readers found the theorem item left promotion to the audit
alone). The filing rule says a filed ticket is Ready unless it is
Planned: a command ticket filed on one session's receipt, short of the
two sessions its recurrence test asks, its trigger a second session's
receipt, written at the filing; or a ticket that waits on another
named trigger. A defect, a page or a process ticket is filed Ready
unless it waits on a named trigger, since the theorem read judges such
a ticket by whether it mends what the tree holds, and the three tests
judge a command ticket alone (round three's adversarial reader found
the earlier wording made every ticket filed from one session Planned;
round four's readers found the theorem item still held every ticket to
a recurrence). The theorem read judges a Planned ticket by its written
trigger, never by the test that trigger waits on, and takes it through
the triage as any close that touches it may, so the read at every
close of the cadence's run cannot cancel what the triage keeps. The
third read is the tracker's pickup rule against the tracker as it
stands, a state the rule does not decide being a finding. The fourth
is the items routed to the owner in the window, read from the window's
close comments, whose one list now names each such item with its
ruling, and from the pull request bodies' section 4, Decisions and
deviations, which holds each item routed to the owner; a close comment
written before this change names none, so the read takes its pull
request's section 4 for it. Its test is the
owner's line's own: an item routed with the ruling that makes it the
owner's quoted is no finding, so a question stamp, a decision point's
result or a doubt's stop counts as none; one routed with no ruling is
a finding against the loop that should have decided it. The fourth
read counts the class the owner named on 2026-12-30, "why do you keep
deferring your responsibility to me". That day held three deferrals,
each a project's call handed back to the owner: the skill clause (the
project description's sentence naming the owner's skill that starts a
session, which the project settled itself), the milestone layout (the
project's call on the owner's suggestion, above) and the Planned list.
Apart from them, one ticket shows two instances: the theorem read of 2026-12-27 routed its
close to the owner, and the triage of 2026-12-30 kept it Planned as the
owner's item without reading its comments, which showed its work done;
both are recorded on that ticket. The milestone item now says its
figure is read for the 100% test alone; it names the audit's numbers
bullet as the home of the figure's trend and the tracker's counts, and
the tracker bullet as the home of the four reads. The Words list's
definition of the audit in `AGENTS.md` names the tracker as a third
source, beside the counts and the receipts, since that list is the
definition's one home.

Two of the project's own calls follow from the second ruling, made
after review round one. The theorem read (the item Tickets against the
theorem) now runs at the close of the Debt cadence's run, whatever its
tier, and at a milestone's 100% close as before. It rode a sweep run's
close alone among the cadence's runs, and the `Medium`-first draw makes the cadence's run a
ticket run while the Debt milestone holds a `Medium` ticket: six at
this pickup, so about eighteen runs. The audit-cadence entry's Doubts
left the gap, "a Debt cadence run that is a ticket run writes the audit
and runs no theorem read", to "the next process change"; this is that
change, and the gap would otherwise have widened to the whole stretch.
The close checklist's opening, the theorem item and the milestone item
say so. The read keeps the cadence that exists, so the refusal of a
second schedule, below, holds for it too. And the cadence's count reads
whether a run was the cadence's, not its tier. A `Medium` Debt ticket
drawn by the cadence closes as a ticket run, and so does the fallback's
ticket. So a count of two ticket runs would take the cadence's own run
for one of the two and draw from the Debt milestone again at the next
pickup, every run becoming the cadence's. The close comment now names
the run's tier and whether the run was the cadence's (a run the
cadence's fallback gave is the cadence's: the posts item).

Round two's readers found five kinds of run the count could not read,
and the project decided each; the tracker's description carries the
same clauses (the session's read of it whole at 14:56 EST on
2026-12-31). The count reads runs through their tickets, each from a
different run, since a bundled pull request closes several tickets in one run and would
otherwise count as two (the coherence and prose readers); a bundle is
read from the comment on the ticket whose id names its run notes. A
run ends at its close or at a hold's or a doubt's stop, which leaves
its ticket In Progress; the stop's comment names the run's tier and
whether it was the cadence's, as the close comment does, since a count
of Done tickets alone would give the cadence a second turn while its
first run waits on the owner (the second reader of the pages). A close
comment written before this change, which does not say, was read at
round two by the run's tier, a sweep run the cadence's and a ticket
run not, since every cadence run before this change drew a sweep
ticket (the pages, prose and decisions readers); round three narrowed
the tier reading to a ticket whose first comment names no draw, and
the paragraph that opens "Round three's readers found" states the
reading in force. The tier reading's receipt: the one-line-fixes sweep
was the last cadence run before this change's pickup, by the tracker's
Done list at that pickup and the two tickets' first comments, and this
run was drawn by the ticket run's order, so no cadence run fell
between the `Medium`-first ruling and this run's pickup. A pickup made
after it, before this change's merge, is UNCHECKED, and is read by the
draw its first comment names where it names one (round four's
decisions and adversarial readers). The Words list makes a run one
session's work and a handoff one of a run's ends, so a handed-off
ticket is two runs' work. This change rules that the ticket's cadence
standing is its first pickup's draw, which its first comment names,
whichever session closes it: a successor of handed-off or held work
carries that draw into its close comment, and its close runs the
theorem read and writes the audit where the draw was the cadence's.
The reason is the count's: a ticket's standing must not change hands
with its session, or the count would read one ticket two ways (round
three's entries, prose, decisions and adversarial readers found the
earlier reason cited the Words list for the opposite; the pages,
coherence, prose and decisions readers asked for the successor's
rule). A change with neither ticket nor issue closes no
ticket, so the count never sees it and it is never the cadence's; the
audit-cadence entry's own run was one (the prose reader).

Round three's readers found four more states the count misread, and
the project decided each, round four's readers mending three of the
decisions; the tracker's description carries the clauses the
paragraph on the description's clauses names, and round four's other
mends are the page's alone. A pickup made while a cadence run was
under way would have drawn the cadence again, since the count read
only runs that had ended (the pages and adversarial readers), and
"newest" named no order (the entries and pages readers). The count now
reads the two most recently picked tickets, by the times of their
latest pickups' first comments, which every counted ticket has, whose
runs ended or are under way: Done; In Progress under a hold's or a
doubt's stop; or In Progress with no `Handed off` label and under no
stop, a run under way, read by its first pickup's draw. A ticket taken
from a handoff, or as held work, is placed by its successor's first
comment, so a cadence run taken up again stays among the two most
recent and is not drawn a second time (round four's prose and pages
readers found the last two classes overlapping, and every reader of
round four but the entries' found a handed-off ticket's two first
comments unordered). A ticket under a handoff is not read until its
successor's run ends or is under way. A comment that does not say is
read by its ticket's first comment's draw where that names one, else,
for a ticket picked before this change, by the run's tier, the reading
in force; a ticket with no first comment, one the owner closed with no
session's pickup, is no run's and is not counted (the prose and
adversarial readers). A ticket the owner's word gave at its first
pickup was read three ways across the pages (the prose, decisions,
coherence and adversarial readers), and round four's readers found the
first mend's "a second run on the owner's word" took in every second
run and held work's successor. The owner's word now gives a ticket
only where it names, for that first pickup, work other than the ticket
the rule draws; the count reads such a ticket as any ticket, it is
never the cadence's, and its first comment names the owner's word in
the draw's place, the Debt cadence paragraph being that reading's one
home. The order check's inputs are the third ruling's paragraph's. And
the audit's trigger had gone by once with no read noticing it: the
one-line-fixes sweep, the cadence's run after the second audit, closed
without writing the audit (its close comment names none, and the log
holds two audit titles), which the adversarial reader found and the
session checked. The pickup's first comment now names the most recent
run of the cadence's that has ended, whichever ticket it was, and
whether its pull request, where merged, added the entry the audit
item's grep prints last, since an entry's heading carries a date and
no time. The read runs at every pickup, outside the draw, so a
handoff's pickup makes it too (round four's pages, coherence, prose,
decisions and adversarial readers found the first form read only the
newer counted ticket, which a cadence run under way at one pickup and
older at the next escapes). A missing audit is named there and written
at the next close of the cadence's run, whose window still runs from
the last audit's entry, so the harm is a delay and not a loss. A run
ended at a hold's or a doubt's stop owes its audit at the lift, and the
read names it as owed, not missing, since the lift continues that run
to its own close, which writes it. The reason: the next pickup is the
read that walks past a skipped audit.

The null, argued and refuted. Do nothing: the tracker's half of each
ruling had landed, so a session's pickup followed the first two
rulings. But the description lacked the fallback, the `Medium` step's
exclusion of a sweep ticket, and the count above with its readings of
a close comment that does not say, a handed-off ticket, a bundled pull
request, a change with neither ticket nor issue, a run ended at a stop,
a run under way and a ticket the owner's word gave; the next pickup had
no read of a skipped audit;
the page's Debt cadence paragraph contradicted the description at every
pickup (a session that reads the page first draws a sweep where the
description draws a `Medium` ticket); the theorem read would have gone
unread for about eighteen runs; the audit held no read of the tracker,
so the next count of open tickets would be read by no one, as the
2026-12-20 reading was not; and the deferral class had no counter. A
per-close item in the place of the audit's bullet: refuted by the
ticket's own reason, one close sees one point. The audit's bullet
alone, without the first comment's draw: the order check would then
have no record of which step of the rule each pickup took, which the
tracker's state history, the age figure's record, does not hold. The
two runs before this one named the draw unasked (their first
comments on the tracker), so the list writes down what the sessions
did.

What was seen before the fix: the two Process tickets unpicked from
their filing to the 2026-12-30 close while Commands held a Ready
ticket; the `Medium` Debt tickets unreached across the Debt cadence's
runs, every one a sweep (the second audit's three sweep runs and the
one-line-fixes sweep after them); the 2026-12-20 backlog reading with
no later reading of the count; the one-line-fixes sweep's close, the
cadence's run, with no audit written. The fourth read is the counter
for a class no sensor counted, the deferral to the owner. The skipped
audit is a miss, by the project's ruling at round four: it is a defect
that reached the record, the class the first audit's entry counted
when it read its late audit as a miss, with the loop that would have
caught its class seen firing on it. The audit-cadence entry read its
missed audits as reaching no reality, and this entry follows the first
audit's reading (the Supersedes paragraph). The second audit's entry
read a gate red mended before the push and a lane's slip as no miss;
those reached no record, where a skipped audit reached it. The
pickup's read of the last close of the cadence's run is the skipped
audit's loop, seen firing on that close before the fix: the session
ran it against the one-line-fixes sweep, whose pull request, 129,
added no line the audit item's grep matches (`git diff e9cc647^1
e9cc647 -- docs/agents/decisions.md`; the last audit title came with
pull request 123). The two starvations, the unread count of open
tickets and the deferral reached no reality. No behaviour of the tool
changes, so no red is owed; the miss loop row reads one, its loop seen
firing.

Refused: a milestone layout that closes (the frozen milestone with
dated cohorts, the owner's second suggestion, read above: the figure alone for
the cost of freeze and cohort rules and the move of those twenty-five
tickets; the audit's count is the trigger for reopening it); a cadence
of its own for the project's management or for the theorem read (a
second schedule beside the Debt cadence, kept in step by hand, where
the audit and now the theorem read ride the cadence: the audit-cadence
entry's refusal of a second counter, applied); a milestone's figure
read as a finding (every open milestone takes filings, the Process
milestone among them: the third ruling's paragraph, from round three's
prose, decisions and adversarial readers); a per-close management
item (one close sees one point); a priority set by the audit (the
second audit's refusal stands: the audit reads numbers as signals and
sets none, and a stale priority is changed on the ticket by the hand of
the close that finds it); the Debt turn's fallback left to the pickup's
reading (the audit-cadence entry's Doubts named the reading, and a rule
read from a Doubt is a rule the page should state); the design
document's process section patched here (the audit-cadence entry's
Doubts name its lag: the two process changes before that entry, and
that entry itself, patched no design text; a ticket of the Process
milestone holds the question whether to mark it history).

Doubts: the order check depends on every first comment naming the
draw, which no command checks: the fixed texts rule binds a public
issue's comments alone, and the tracker is not public; a first comment
written after this change with no draw is a missing receipt, which the
order check names. Whether the tracker's history shows a ticket's
priority and its blocking relations as they stood at a past pickup is
UNCHECKED, since no read this session made showed them; the next
audit's order check is its first observation, and records whether the
history shows them. The cadence's count depends on every close comment
and every stop's comment saying whether its run was the cadence's,
which no command checks either; the audit's read of the window's close
comments for it is the check, and a close comment that does not say is
a missing receipt that read names. The count reads a run under way
from a ticket In Progress with no `Handed off` label, a label the
Doubts of the entry "A handoff is a label on an In Progress ticket, not
a move back to Ready" say comes off by hand with no check reading it;
that label is the pickup's own filter already (the tracker's project
description's first sentence), and the first comment and the handoff
comment say which run holds the ticket, so this change adds no check
for it (round four's decisions reader). The `Medium`-first draw moves the Debt
milestone's wait: its `Low` tickets that are not sweep tickets wait
behind the sweep tickets, which the closes refill, and the sweep
tickets wait behind the `Medium` tickets, which the closes may file
too; the age figure is where both waits show (the Debt milestone's
oldest Ready ticket's age in audits), a signal read across audits. The
theorem
read at every Debt cadence run's close lengthens that close, which the
time table's close stage shows and the next audit's wall-time bullet
reads. The Planned triage at the audit re-reads every Planned ticket,
eight at this pickup, every third run, a cost read the same way. A
state the
rule does not decide is met by the session that meets it, so the
audit's read of the rule against the tracker catches it after the
fact, where the audit-cadence entry's Doubt foresaw the Debt turn's
case before a run met it. The deferral count depends on the window's
sessions naming each item routed to the owner (the close comments'
list and the bodies' section 4 name them; a question asked in chat
alone is in no record but the transcript, which the audit does not
read). The first comparison of the
milestones' figures takes figures an entry recorded in passing, not an
audit's, so its span starts at that entry's date, 2026-12-29, not at an
audit's; and the pickup's reading of which figure is which milestone
rests on the order the tracker lists them in. The Words list's clause
names a source the audit item's bullet details, and the two are kept
equal by the coherence reader, not by a check. The first comment's new
item makes every first comment longer by a sentence, a length no bullet
of the audit measures. The pickup rule's description and the page's
paragraph are still two texts kept in step by hand (the priority
entry's Doubt, standing). Beside it this change puts one loop, the
audit's read of the rule against the tracker, which reads the rule and
not the page, so a drift between the two texts shows only where the
tracker shows the rule failing; else it is the next session's friction
line to find, since the coherence reader reads the pages and cannot
read the tracker.

Checked by: the Debt cadence paragraph, the theorem item and the audit
item of the close checklist, read at every pickup and at every Debt
cadence close; the next audit's entry, whose tracker counts and four
reads are the first receipt; the pickup row's list, the posts item's
close-comment list and the stops table's hold's-stop and doubt's-stop
rows, read at every pickup, every close and every such stop; the coherence
row over `AGENTS.md` and `docs/agents/process.md`.

## 2026-12-31: `diagram render` prepares the source with the profile's init line, runs the renderer as an argv and reads the output back

A new command group, `diagram`: `diagram render SRC [-o OUT]` reads a
Mermaid definition, prepends the profile's `[diagram] init` line when
the source's first non-blank line neither starts with `%%{init:`
(Mermaid's init directive) nor is `---` (the opening of front matter),
writes the prepared source and the settings file (the profile's
puppeteer settings as the JSON file the renderer reads) under the state
dir's `diagrams/`, runs the profile's renderer as an argv with `-i`,
`-o` and `-p` (never a shell), reads the output back and prints its
size. The census row `mermaid-render` is the recurrence: four sessions
and 134 commands at the filing (the design's census row 57), seven
sessions and 256 commands at this run's kickoff (`census commands`, its
log under the run notes' receipts, quoted in the close comment); each
session re-found the renderer's flags, re-wrote the browser settings and
forgot the profile's init line, so the diagram came out in the wrong
style and was rendered again. The law the hand form broke: the
read-back as the receipt, and the diagram's style as profile data,
never in a session's head. The null, the one-line `nix shell` call by
hand, is what the census shows and what each session re-derived (the
filing's samples were a flag probe and a five-attempt retry loop; the
row's two sample lines in that `census commands` report, under the run
notes' receipts, are a version probe and a grep), so it stands refuted
by the row itself.

Four readings go beyond the ticket's block, each for a law of
`AGENTS.md`. First, the renderer's nonzero exit is the report's second
outcome, `RendererFailed`, and not an error: the exit table's 1 is "the
subject failed", and the subject is the render, failed by a fault in
the diagram, in the renderer or in its browser (a valid graph with `-o`
into a missing directory exits 1 too, a reader's spike); a twenty-line
stderr tail is report detail (the lines printed after a `FAIL:` verdict,
as `gate wait` prints a failed gate's tail) that no one-line stop holds;
the `source` and the `initLine` the block kept in its `Rendered` record
are lifted into the report, since the failed outcome carries them in the
same role (the Types law), and the `WARN` line that names the profile's
init line prints right after a `FAIL` verdict line as after an `OK` one,
when the profile's line was prepended, since the renderer read the
source with that line before it. Second, the error sum wraps each read's
failure whole (the Errors law): the block's `RendererMissing FilePath`
is `RendererNotStarted ProcessFailure`, so a renderer that is not
installed and one that could not start keep their own lines, which the
stop line's reason prints (`describeProcessFailure`), as the entry
"Doctor tells a program that does not answer from one that is missing"
keeps them apart, while its what, "the renderer did not run", and its
site, "the renderer", are one for every failure, so `Diagram.Render`
holds no match on `ProcessFailure`'s constructors; the block's
`OutputMissing FilePath` is `OutputUnread FileFailure` (absent, or
unreadable) beside `OutputEmpty FilePath`; the source that cannot be
read and a working file that cannot be written are errors of their own.
The exits: 2 for the source not there, as `mutate`'s missing mutants
file; 5 for the output unread or empty; 6 for the source unreadable, a
working file unwritten or the renderer not started. Third, the
profile's `renderer` key becomes optional, its default the argv `mmdc`,
as the block declares and as the example profile's own comment said
before any command read the table; `init` and `puppeteer` stay
required, since a `[diagram]` table exists to carry the style. The
default engages the two entries that refused a default for a profile
value as a hidden knob, "No profile for the origin, and no `[gate]`
table, are profile errors naming what to add" (a default log dir) and
"`projects-dir` is absolute, and `[transcript]` is required by both
transcript commands" (a default projects dir): those refused a path of
the machine that the tool would guess, where this default is the
renderer's own program name, looked up on the PATH, declared by the
block and printed by the help, so nothing about it is hidden. Fourth,
the command crosses both budgets, at 34 command words (`diagram`,
`diagram render`) and 17 flags (`output`) against 32 and 16, so the
constants rise to 34 and 17 with this entry as their case, as the entry
"The command-word and flag budgets are decided by the change that
crosses them, and an agent's use of the tool outranks them" asks. Every
word and flag of the program's listing was read for one to retire or
merge, and none is one an agent would not miss; `gate run`, the one
candidate that entry named, stays for the reason it gives. The case: a
render is a new subject, an image made from a source file, which no
existing command's report carries as a field; the group word keeps the
design's later diagram commands discoverable under one listing; and
`-o` is the renderer's own flag (`mmdc -h` of mermaid-cli 12.2.0), so an
agent that knows the renderer knows the flag. A positional `OUT` after
`SRC` was weighed and refused: a second path after the source reads as
a second source, the usage line would say less than the renderer's own,
and a positional taken to stay under the flag budget is a flag squeezed
into another shape to stay under the number.

The working files are not state. Each is keyed by the source's
canonical path with every `/` as `-` (`State`'s `checkoutKey` over the
path `Files`'s `canonicalPath` reads after the source is read): the
prepared source is `diagrams/<key>.mmd`, the settings file
`diagrams/<key>.puppeteer.json`; each is written over by the next render
of the same source, earlier sources' files stay, none carries a
version, and no later run reads one. Two renders of different sources
so share no file and no temporary of a write (a reader's spike, before
this keying: two renders at once of sources of one file name in two
directories, both `OK`, one image holding the other's diagram), and
`flow.md` and `flow.mmd` of one directory, whose keys differ, share none
either, since `.mmd` is appended to the key and replaces nothing. The
help names both files, as `mutate`'s names its worktree, and the State
list of `docs/agents/cli.md` gains an item saying the command keeps no
state file, as `mutate`'s item does. The prepared copy is always a
Mermaid definition, its name ending `.mmd` whatever SRC's extension,
since the renderer reads a file whose name ends in `.md` as Markdown
(its help, `mmdc -h` of mermaid-cli 12.2.0: "Files ending in .md will
be treated as Markdown and all charts (e.g. ```mermaid (...)``` or
:::mermaid (...):::) will be extracted and generated") and writes a
numbered image per chart, never OUT (a reader's spike), so the read-back
would read an earlier OUT or none; a Markdown source now fails the
renderer's parse and prints `FAIL` with the tail. The source carries its
own style when its first non-blank line, with a byte-order mark at the
text's start and the line's leading whitespace dropped (since "starts
with" reads the line's text, not its indentation, and a file saved with
a mark still starts with its directive), starts with `%%{init:` or is
`---`, the opening of YAML front matter, which Mermaid ranks as the
per-diagram configuration it prefers to the directive (the Mermaid
documentation, `packages/docs/config/configuration.md` in the mermaid
repository, its section on precedence: "Legacy directives ...
Deprecated inline JSON overrides (still supported for v12
compatibility; prefer YAML frontmatter)"), so a prepended directive
would override it; when the profile's directive is prepended, a
byte-order mark at the source's start is dropped from the prepared
bytes, since the directive takes the text's start and a mark after it
is no mark. A call whose OUT is SRC's own path (`-o SRC`, or a source
named `.png` with no `-o`) or `-`, which the renderer reads as its
standard output (its help: "use `-` to output to stdout"), is refused
before any write, exit 3 (`RenderRefusal`: `OutputIsSource`,
`OutputIsStandardOutput`). This engages the Doubt of the entry
"`--dry-run` and the printing interpreter are for what posts to
GitHub", that a local write hard to undo argues for a dry run of its
own: the one write here that would destroy what the call did not mean
to replace is the renderer's write over SRC, and the refusal keeps it
from happening, so there is still no `--dry-run`; an OUT naming any
other existing file is written over as the renderer writes it, the call
having named it. The renderer runs through `Process`'s `runProgram`, to
its end with no bound: a limit would be a knob the block does not
declare (one new option at most per change), and `doctor` runs its
programs the same way. The command runs in a checkout, as every command
over a profile table does: the state dir's key is the checkout's, and
the profile in use is the checkout's or the named one. The settings
file's keys are puppeteer's own launch options, `args` and `headless`
(puppeteer's LaunchOptions page, pptr.dev/api/puppeteer.launchoptions,
puppeteer 26.3.0), and the renderer's flags are its own (`-i` the input,
`-o` the output, `-p` the JSON configuration file for puppeteer: `mmdc
-h` of mermaid-cli 12.2.0, and the project's README at
github.com/mermaid-js/mermaid-cli).

The profile's `init` value's consumer has landed, so the value takes its
type, as the entry "Profile values stay `Text` until each consumer
lands" says a value does once its consumer says the rule:
`InitDirective`, parsed beside its type in `Profile.Types` by
`parseInitDirective` (a text starting `%%{init:`, the one rule the
command decides by), with `initLinePrefix` beside it as the parser's own
constant, which the command's init-line rule reads too; a profile whose
`init` is no init directive is refused by key, where it was prepended
and rendered in the wrong style under an `OK`. The puppeteer settings'
`headless` stays the profile's text (a Doubt below).

The help's description was cut by the session's hand pass after the
build to the contract (the flags, the exits, when to run it, the request
count and the state files), from nineteen rendered lines to
`descriptionLineBudget`'s fourteen, since every session that calls the
command pays the help's length, and it keeps that budget after review
round one's fixes, which moved the next step after `OK` or `FAIL` to the
command's page, filed at the close. It names the stderr tail's length,
derived from the constant `tailLength` (`show tailLength`, as `gate
wait`'s help derives its own in `AgentSessionTools.Cli.Gate`), which
engages the three entries that kept a limit's figure out of a help,
"What review round two found in the census commands", "`mutate` runs a
mutants file against the suite in a worktree of the checkout, each
mutant under a limit derived from the unmutated run" and "Threads,
checks and watch get a usage page from a staged pull request, their
helps are cut to the contract under a budget, every listing shows one
line per command, `page` prints a shipped page, and the README and the
repository description say the purpose": the contract kept their
figures for a page, where this figure is part of exit 1's own meaning
(how much of the renderer's stderr the report carries), the command has
no page yet, and the figure is derived, so it cannot drift from its
constant. The test helper `codesIn` in `CliTest`, which ties a help's
exit list to its codes, now reads a code as an entry's first word alone,
with a positive-control case, since the exit texts carry digits ("20",
"exited 0") that the old reading took for codes. The stop builders live
beside the text renderer in `Diagram.Render`, as `page`'s live in
`Page.Render`, the second instance, which rules: a new command's stop
builders live in its own `<Command>.Render`, the placement the Doubts of
the entry "The scan renderer and the stop builders move out of
`Render`" foresaw ("a reader who expects every command's stops beside
its report renderers looks in `<Command>.Render` first"); the older
`Render.Stop.<Command>` modules, placed by that entry and by "The gate
stop builders live in `Render`; `Gate.Render` holds the report
renderers", stay, their move a Debt ticket if ever. The renderer's
stderr tail and the gate's log tail take their last lines through one
function, `Text`'s `lastLines`, at its second instance, each caller
splitting its text its own way (the stderr by the one line-end rule,
`textLines`; the gate's log at each newline, as before, so the gate's
tail moves no behaviour), and each keeps its own constant, two
decisions that agree on 20. The census row `mermaid-render` names
`diagram render` as its cover, as `commit`'s change named its row's,
under the entry "What review round one found in the census commands",
which gave each covered row its command.

Refused: the renderer's failure as a stop line (the tail folded into
one line, or dropped); a next command on the stop lines of an output
unread or empty, which would re-run the renderer by hand (the argv with
three paths quoted for a shell is a line the agent can build from the
help, and the block names no next command: those stop lines' reason
names the scratch dir instead); a `--dry-run` (above); a bounded run
with a limit of the tool's (above); a JSON instance on the profile's
`Puppeteer` record (the settings file is the renderer's wire shape,
encoded where the command prepares it, with puppeteer's own keys); a
positional `OUT` (above); the budgets left as they were with the test
red (a raise with no case is the raise the entry "The command-word and
flag budgets are decided by the change that crosses them, and an
agent's use of the tool outranks them" refuses); removing OUT before the
run so the read-back is this run's (the suite's fake renderer writes no
file, so the happy path could then be tested only by teaching the
fake's program replies to land files, a change of the reply type that
reaches every test scripting a program; the read-back as the block
defines it, present and non-empty, stands, with the doubt below); the
help left at nineteen lines on the list of helps allowed past the
description-line budget, `knownLongHelps` in `CliTest` (a help born
over its budget is a cost every session pays); a Markdown source
rendered as Markdown, its charts each prepared and read back (a command
for Markdown files, a later ticket's); a match on `ProcessFailure`'s
constructors in `Diagram.Render`, to name the program as the stop's
site or to word its what (the site and the what are one for every
failure, and the why is the failure's own line).

Doubts: a file already at OUT from an earlier run is what the read-back
reads when the renderer exits 0 and writes nothing, so the read-back
proves a file is there, not that this run wrote it; the trigger for a
check is an image reported `OK` that does not show the source as edited
(a stale image found by eye), recorded in a friction line, and the
check then built is a modification-time read through `Files` (the TODO
beside the read-back in `AgentSessionTools.Diagram`). Mermaid's own
tolerance of whitespace inside the directive (`%%{ init:`) is not read
here, so a source spelling it so gets the profile's line prepended
before it, and the renderer reads two directives; the session that
meets such a source records what it renders in a friction line and
amends this doubt. A renderer that hangs holds the tool until the
harness's own timeout ends it, since no bound is set; the trigger for a
limit is a session's friction line, or a transcript turn, recording a
render the harness's timeout ended (the TODO beside the renderer's
run). The command runs only in a checkout; renders the census shows
typed outside one are the trigger to let it run without (the TODO
beside the wiring's `located` call). Two renders of one source at once
write the same bytes to its working files, through `writeBytes`' one
temporary per target (`AgentSessionTools.Files`), so one rename may move
the other's half-written temporary into place and the other's rename
then fail, its run stopping as a working file unwritten; that is a
user's own concurrency, kept here as a doubt. The profile parser's
module stands at 496 of its 500-line limit with the three `[diagram]`
keys spelled as literals, where the sibling tables name each key in a
constant, the drift held by a test; the module's split by topic is a
Debt ticket of this close, where the keys become constants. The
settings file writes `headless` as a JSON string, as the profile spells
it, so a profile value `true` reaches puppeteer as the string `"true"`;
puppeteer's LaunchOptions page lists `boolean | 'shell'` and no `"new"`,
the example profile's value, so a vendor type would refuse that profile
today; the live run at this close, with the owner's profile's `"new"`,
is the first observation of how the renderer's puppeteer reads it, and
a profile that wants the boolean is the trigger for a type (the TODO on
`Puppeteer`'s `headless`). The profile's `init` is the directive form,
which Mermaid marks deprecated in favour of front matter; a front-matter
form of the key is a later ticket's, filed at this close.
`RenderedData`'s `bytes` is an `Int` the read-back never builds at zero,
as the block declared; a positive-count type would be the Types law's
form, a type for one field with one builder. OUT is held against SRC as
filepath's `equalFilePath` compares two paths (normalised, no link
followed, a `..` kept: the filepath package's `System.FilePath` page),
so an OUT that reaches SRC through a link or a `..` is not refused. The
budgets' constants now carry two entries in their haddocks, this one
and the ruling's; the next crossing adds a third entry to each haddock,
the sign for that change to read whether the budget still serves an
agent or should go.

Checked by: `DiagramTest` and `Diagram.DecisionsTest` (the command on
the fakes and the pure decisions; each of the build's nine decision
clauses inverted in a suite run seen red, the logs
`receipts/build-flip-1.log` to `-9.log` under the run notes, and review
round one's nine the same way, `receipts/rr1-fix-flip-1.log` to
`-9.log`); `CliTest`'s budget, listing and help cases; `ProfileTest`'s
tie of `diagramKeys`, the optional renderer's default and the init
directive's refusal; `Census.DecisionsTest`'s pinned rows; `TextTest`'s
`lastLines`; `ModuleRulesTest`'s budgets; the live runs that
`DiagramTest`'s coverage-gap note lists, made at the close, their
receipt in the close comment's time table and the pull request body's
section 5 (the session amends this sentence with their outcome at the
close, after the runs).
