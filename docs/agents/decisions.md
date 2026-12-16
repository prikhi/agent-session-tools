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
  next) and moves the ticket back to Ready.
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
clause and a tripwire against being routed around: machinery that exists
only to defend itself. A practice whose absence hurts the next session is
restored by the next session, because it needs it. Kept on purpose, against
the pull of that argument: an explicit, visible process, because a project
with no stated structure is run by whichever early session's habits reached
the docs, unaccountably.

The owner's line, which no session changes: the repository's visibility,
every push and pull request (the owner's word first), and the owner's own
rule store and skills. An item routed to the owner quotes the ruling that
makes it the owner's; without one it is the project's call. The receipt: an
approval of the owner's was once invented for a change outside this
repository, and dissolved the same day.

Doubts: whether sessions do the costly parts (the receipts, the census, the
audit) when nothing watches; the first milestone audit answers it, and a no
is the first receipt against this entry and changes it. Whether "no core"
holds once a session has a reason to route around a practice; the next
session's need is the only defender, by design.

## 2026-12-16: What the first build lifted from the forge client, and what it wrote fresh

The spike that preceded the first build had a rule: a module of the forge
client this code was extracted from is lifted whole when it compiles with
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
argv, with no account flag and no profile key for the account. The forge
client this code was extracted from passes an account flag because its
config names several accounts on several hosts. Here the profile's
`repo.origin` is a slug with no host, so github.com is the tool's host
everywhere, and gh's active account for that host is the one the agent is
signed in as. A profile key for the account is minted at the second real
instance (a machine with two github.com accounts), as the abstraction law
says.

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
`INSUFFICIENT_SCOPES` are challenged, `RATE_LIMITED` is rate limited; the
decoder cites GitHub's page for the field. Reason: those three name facts
none of the six carries; folded into text they would lose their typed JSON
form and put a false word in the stderr line ("server error" for a 301).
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
`/repositories/<id>/pulls?...` under the API root rather than the slug form,
so the link check accepts that spelling.

Refused: trusting the absence of a next link (a page dropped by a transient
error reads as the end).

Doubts: a listing that grows while it is walked can end a page past the
stated last; that reads as broken paging, and the command is run again.

## 2026-12-16: The core reads nothing about the signed-in user

The listing of the user's open pull requests is GitHub's search with
`author:@me`, one request. The client's read of the signed-in user has no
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
document carries it.

## 2026-12-16: The toolchain follows the forge client, with four default extensions

The toolchain follows the forge client this code was extracted from: its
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
a person; the forge client this code was extracted from sets its account the
same way.

Refused: a person's name (the nothing-internal law); an empty field.

Doubts: cabal's `author` field is meant for a person; an account stands in,
which a reader of the package page may find odd.

## 2026-12-16: One cabal package, with the wiring modules in the library

One cabal package with a library, an executable and a test component. The
wiring modules, `Console.*`, compile in the library (`src/`); the executable
is `app/Main.hs`, which calls `run` and nothing else. The design's package
table said two packages, with the executable holding `Console.*`; it is
diverged from. Reasons: hpack maps one source folder per component; a
second package would need its own dependency list and a `cabal.project` for
a boundary the hlint fence (`Console.**` within `Console.**` and `Main`)
already draws; and the suite can test the wiring modules (the profile's
origin match in Setup) only from the library. The executable is named
`agent-session-tools`, the name the design's usage lines use; the `-cli`
name had no referent.

Refused: two packages.

Doubts: the fence is the only wall between the layers now; an import of
`Console.*` from `AgentSessionTools.*` is caught by hlint in
`nix flake check`, not by the build.

## 2026-12-16: A constructor's haddock goes before the constructor

A constructor's haddock is `-- |` on the line before the constructor; a
field's haddock is `-- ^` on the line after the field. Reason: this is the
pinned fourmolu's form; it rewrites a `-- ^` after a constructor into a
`-- |` before it, so any other form is undone by `nix fmt`, and the
formatter is the checker the bindings-and-docs law names. The design's law,
"a `-- ^` on every constructor and field", reads as "every constructor and
field documented".

Refused: the `-- ^` form after each constructor (a diff that never settles).

Doubts: a reader used to `-- ^` after a constructor reads the `-- |` as
belonging to the line below; the form is the same across the tree, so it is
learned once.

## 2026-12-16: The pre-push hook's two paths, and when CI runs

The pre-push hook runs `scan` through cabal only inside the dev shell
(`IN_NIX_SHELL` set and cabal on the path); outside it, through
`nix run .#agent-session-tools`. Reason: a cabal found outside the shell
built the package with another compiler into the build folder, seen during
the scaffold. CI runs on a push to master and on a pull request, one run per
event.

Refused: cabal wherever found (the wrong compiler); CI on every push of
every branch (two runs per pull request, one for the push and one for the
pull request).

Doubts: the first `nix run` outside the shell builds the package, so a push
from outside the shell waits on that build.

## 2026-12-16: Line length is checked in two halves

Decided: fourmolu's `column-limit` stays at 120, and a line-length rule in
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
