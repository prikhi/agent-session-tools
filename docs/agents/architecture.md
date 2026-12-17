# Architecture: the three layers, the module rules and the module map (read AGENTS.md first)

## The three layers

The same three layers at every level:

1. Wiring (`Console.*`, the library's wiring modules; `app/Main.hs` calls
   them): call the parser, load the profile and the token, wire the
   interpreters once, print, exit. No decisions.
2. Commands over effects (`AgentSessionTools.<Command>`: `Doctor`, `Scan`,
   `Gate` and `Ps` today; the design's `Pull.*` and `Census.*` groups when their
   tickets land): gather facts through the effects, decide with a pure
   function over the typed facts (a plan or a verdict), carry the plan out
   through effects, return a typed report.
3. Pure decisions, in modules named for what they decide
   (`<Command>.Internal.*`, `GitHub.Internal.Http.*`, `Git.Internal.Output`,
   the wire decoders, `<Command>.Render` composed by `Render`, `Exit`):
   which bucket (gh's word for a check's reading) a check falls in, a
   gate's liveness (whether it is running, passed, failed or vanished) and
   the next step of its wait, the exit code and the rendering today; what
   counts as news and whether a rerun is allowed when their tickets land.
   No IO; the properties and most unit tests live here.

Why these layers and not a flat script: a decision inside IO cannot be tested
without GitHub; the layers are what let the GitHub fake and the fixed clock
stand in for GitHub and time in every test.

## Module rules

The rules the map below rides on, each with what checks it:

- Dependency direction: `AgentSessionTools.*` never imports `Console.*`.
  `.hlint.yaml` fences `Console.**` to itself and the executable's `Main`;
  that fence admits any module named `Main`, so `ModuleRulesTest` checks on
  its own that the suite's `test/Main.hs` imports no `Console.*` module.
- An `X.Internal.*` module is imported only by `X`'s own modules, and by a
  test only when the test's module name sits under `X`
  (`AgentSessionTools.GitHub.Fake` may import
  `AgentSessionTools.GitHub.Internal.Wire.Activity`; `AgentSessionTools.Fake`
  may not); a pure decision called by its public parent lives under
  `X.Internal.*` (a shared piece whose only outside consumer is tests is
  Internal). `.hlint.yaml` fences each Internal tree, and `ModuleRulesTest`
  fails when an Internal module has no fence.
- `Main` is a dispatch table: `Console.AgentSessionTools.Main` parses the
  command line and hands each command to its wiring module, nothing else.
  `ModuleRulesTest` fails when it passes the wiring limit or imports any of
  this package's modules but the wiring modules
  (`Console.AgentSessionTools.Command.*`), `Console.AgentSessionTools.Finish`,
  `AgentSessionTools.Exit`, `AgentSessionTools.Cli` and
  `AgentSessionTools.Cli.Types`.
- One wiring module per command group (`Console.AgentSessionTools.Command.*`),
  each under the same wiring limit as `Main`.
- Every `src` module has one line in the map below, and every line names a
  module that exists; the map changes in the same commit as the module it
  describes. `ModuleRulesTest` checks both directions.
- Size and fan-in: a `src` module over the size limit fails until split by
  topic (the test tree carries no size limit); a module imported by more
  modules outside its own tree (the module and its submodules) than the
  fan-in limit is printed for review, not failed. The limits and their
  reasons are in `ModuleRulesTest`; a number is a signal for a reader, never
  a target.
- Explicit export and import lists; every export documented (the haddock
  coverage check); a value with rules gets a type with its parser beside it; a
  closed set is a type, never a string.
- Exits: `Exit` is the closed exit sum; each report, refusal and error type
  carries an exit function into it, named `<report>Exit` beside the report
  (`doctorExit`); a command's exit list for `--help` lives in the command's
  spec module, tied to that function by tests (the help to the list, and
  the reports' exits to it).

## Module map

One line per module: the module name, two spaces, `--`, the comment.
`ModuleRulesTest` reads the block below (the lines between its fences).

```
-- Commands and pure decisions (the library, AgentSessionTools.*)
AgentSessionTools.Profile                 -- the profile file: closed keys, parsed once into typed values ([repository] required, every other table read when present), picked by the checkout's origin URL (--profile NAME overrides); the profiles on the machine; the bound's one rule (parseBound, under harnessCeiling), lent to --bound; why a profile could not be used (ProfileError: the directory unlisted, a file unreadable or invalid, the named one not found, no profile for the origin, a table the command needs absent) with its exit function; profiles/example.toml is a test fixture
AgentSessionTools.Profile.Types           -- the profile's typed values: one record per table, a parser beside each value with a rule (a price, a pattern, the gate's log dir: an absolute path)
AgentSessionTools.Profile.Internal.Toml   -- the profile file's decoder: every table & key read once with toml-parser's ParseTable; an unknown key, a missing required key or a broken rule is an error naming the key; the gate table's key names (gateKeys), the harness ceiling & the bound's one rule (parseBound), which --bound shares
AgentSessionTools.Private                 -- the private terms of every profile on the machine plus the terms held in code (the attribution trailer, the attribution line), unioned by everyTerm; the pure scan: the first hit in a text & every hit in a text
AgentSessionTools.Token                   -- the token from `gh auth token` run as an argv through Process; a type with no Show, Eq or JSON instance; its one use is the Authorization header; imitated from gh's own token handling, which its test file names
AgentSessionTools.Text                    -- the text helpers every renderer & reader shares: a value shown as Text, the first line of a text, a count with its noun, a number from decimal digits (read as Integer, bounded by Int), a text folded onto printable ASCII, bytes decoded leniently
AgentSessionTools.GitHub.Types            -- the document's Shared types block, as written: the values, the vendor enums, the repository & the path a request names; its check types, its failures & its pull-request records are the three modules beside it; also the tool's own report scalars every command shares (NextCommand, Seconds, NonZeroExit at 1 to 255), whose home is a later move
AgentSessionTools.GitHub.Checks           -- the document's Shared types block, its check types: a check's names & ids on the rollup, the status, conclusion & commit-status enums, the bucket, & what a check on the rollup is
AgentSessionTools.GitHub.Failure          -- the document's Shared types block, its failures: why a request to GitHub failed (ApiFailure, TransportProblem, PagingProblem) & one line for each
AgentSessionTools.GitHub.Pull             -- the pull request as GitHub shows it, the summary a search lists, the files it changes & the pull request the tool opens
AgentSessionTools.GitHub.Activity         -- a pull request's activity as the one query yields it: its facts, the conversation comments within a window, the submitted reviews, the review threads whole, the timeline items since the window & the head commit's checks
AgentSessionTools.GitHub.Client           -- the client every GitHub effect's interpreter shares, built once by the wiring from the base URL, the User-Agent & the token; the public module through which the wiring & the fixture build the client
AgentSessionTools.GitHub.Internal.Http    -- one request layer for REST & GraphQL: User-Agent, spacing (300 ms; a second before a write), retry on reads only (gateway errors & broken connections, twice), rate-limit reading, status classified before decoding, paging (Link for REST, cursors for GraphQL) with the count checked against the stated total; a request's read/write kind, never its verb, decides the three
AgentSessionTools.GitHub.Internal.Http.Types      -- the values the request layer takes: the base URL, the User-Agent the tool sends, a request's read/write kind & the GraphQL document kinds, each value with rules beside its parser
AgentSessionTools.GitHub.Internal.Http.Transport  -- the HTTP library's exception read into TransportProblem; nothing else sees library text
AgentSessionTools.GitHub.Internal.Http.Retry      -- pure: which failures a read retries & how long it waits
AgentSessionTools.GitHub.Internal.Http.Spacing    -- pure: the two spacing floors, the one a request of each kind keeps, & when a request may start after the previous one
AgentSessionTools.GitHub.Internal.Http.Status     -- pure: a reply sorted into ok, not found, rate limited, challenged, server error, unexpected status
AgentSessionTools.GitHub.Internal.Http.Paging     -- pure: the next page from a Link header or a GraphQL pageInfo, the window judge a connection's pages pass through, & the count check
AgentSessionTools.GitHub.Internal.Http.RateLimit  -- pure: the wait a rate-limit reply asks for & whether a read may wait it out
AgentSessionTools.GitHub.Internal.Wire    -- decoders from GitHub's JSON into GitHub.Types & GitHub.Pull, & the encoders of what the tool sends; one fixture per decoder
AgentSessionTools.GitHub.Internal.Wire.Activity  -- decoders from the activity query's reply into GitHub.Activity: the first reply whole, one connection for a later page, each node; the window cut the comments pass through; the fixtures are the query's captured replies
AgentSessionTools.GitHub.Effect.Pulls     -- read effect: one pull request, the logged-in user's open ones (a search, paginated), the files (paginated)
AgentSessionTools.GitHub.Effect.Activity  -- read effect, one GraphQL query per pull request (the query & its variables beside the interpreter): comments newest-first by updatedAt (read until the first older than the window), reviews, review threads, timeline items since the window, the head's rollup with the required flag & run attempt, mergeable; each connection paged on its own cursor, checked against its stated count
AgentSessionTools.Process                 -- effect: run a program as an argv & wait, never a shell, stdin closed, a typed exit; start a detached child in its own session & return its identity (pid & start ticks); run a program with its output appended to a log, its identity handed to a callback while it runs, its exit typed (the gate's command, over the process library, which reaps only when asked); the real interpreter over typed-process for the other two; a process's identity (its pid & start ticks), where its line of the process table is (/proc/<pid>/stat; the own line /proc/self/stat) & the identity a stat line describes, read by gate & ps; the shell's exit code (128 plus the signal for a signal-killed child)
AgentSessionTools.Git                     -- effect over Process: the checkout root & origin URL (less an http(s) userinfo) from a directory, HEAD, whether a branch is pushed & at a commit, the status rows, the tracked entries with their kinds, the merge base with the default branch, & the commit messages & added lines since it; why git gave no answer (GitFailure) & the exit function beside it (gitFailureExit)
AgentSessionTools.Git.Internal.Output     -- pure: what git prints, parsed: the status rows, the index entries, the commit records & the added lines of a patch, each beside the type it reads into; re-exported by Git
AgentSessionTools.Files                   -- effect: read whole, write whole, append, exists, list (a tree whole, or one level, for /proc), read a symlink, remove; the real interpreter
AgentSessionTools.Log                     -- effect: one stderr line per event, never a token; a silent interpreter for the gate's supervisor, whose stderr is the gate's log
AgentSessionTools.Clock                   -- effect: now & a wait; injected, so tests never sleep
AgentSessionTools.State                   -- $XDG_STATE_HOME/agent-session-tools/<profile>/<checkout-key>/ (fallback ~/.local/state): versioned JSON files read & written whole; a file that does not decode stops the command by name
AgentSessionTools.Doctor                  -- the document's doctor block: the six checks in order, each with where it ran & its cost; the input record of what the wiring read first; re-exports the report from Doctor.Types
AgentSessionTools.Doctor.Types            -- the doctor report: one line per check (where it ran, what it cost, what it found), the skip reasons, the broken reasons with their next command, & the exit function beside the report
AgentSessionTools.Doctor.Render           -- the text of the doctor report, composed by Render: the verdict with the counts, then one aligned line per check: the mark, the check, where it ran, its cost, what it found or why it did not run
AgentSessionTools.Scan                    -- the document's scan block: the private-terms scan over the tracked files, the commit messages since the merge base & the lines those commits added, with the union of every profile's terms plus the terms held in code; the exit function beside the report
AgentSessionTools.Gate                    -- the document's gate block, the commands over the effects: launch (refuse while the record's supervisor is live, or the log's header names a live one with no record of its own yet, remove the old log & confirm it, start the supervisor detached, wait bounded for the record its supervisor writes), wait (the log whole every poll, the liveness from the supervisor's standing & the last line, the bound), status, log & forget; re-exports the supervisor from Gate.Supervisor, the types & reports from Gate.Types, the refusals, errors & next commands from Gate.Failure, the header line from Gate.Internal.Run, the paths from Gate.Internal.Read & the supervisor's argv from Gate.Internal.Launch
AgentSessionTools.Gate.Types              -- the gate types: the name & its rules (the charset, the length limit), the working tree's state, a process's standing (live or gone), the launch record (the state file gates/<name>.json, through its codec), the gate a command given NAME acts on, the reports of launch (the record itself), run (how the command exited), wait, status, log & forget with the exit function beside each, the gate's liveness (running, passed, failed or vanished), the tail's length
AgentSessionTools.Gate.Failure            -- why launch & the commands given NAME (wait, log, forget) refuse, why a gate command could not read, list, remove, start or wait for a file (which kinds are the log's fault alone), why the supervisor could not run the command to its end, the exit function beside each, & the next commands (gate wait, status, forget under the run's profile; ps)
AgentSessionTools.Gate.Supervisor         -- the supervisor, gate run, the one gate command that writes where the five others read: its own identity, the log's header first, then the tree state, the command with its output in the log, the record once it runs, EXIT= last, the exit into the record; re-exported by Gate
AgentSessionTools.Gate.Internal.Launch    -- pure: the supervisor's argv, whether a record refuses the launch, whether a log's header names a gate still starting (launch & forget both refuse on it), the record wait's next step & its poll interval
AgentSessionTools.Gate.Internal.Read      -- the record & log paths, & the reads every gate command shares over Files: the record through its codec, the supervisor's standing (live or gone) from its process-table line, the log whole with its liveness (running, passed, failed or vanished; a vanished reading settled by the record's exit, read once more), & whether a log's header names a gate still starting (its supervisor live, by pid, its record not written yet), which launch & forget both refuse on once no record refuses them
AgentSessionTools.Gate.Internal.Wait      -- pure: a process's standing (live or gone) from its process-table line (by identity, or by pid alone for a log's header), the gate's liveness (running, passed, failed or vanished) from the standing & the log's header & last line, the liveness from the record's exit when the log has no EXIT line or cannot be used, the tail & the last line, the elapsed seconds, the wait's next step
AgentSessionTools.Gate.Internal.Run       -- pure: the log's header line & EXIT line, rendered & parsed; whether a log ends in a newline; the tree state from git's rows
AgentSessionTools.Gate.Render             -- the text of the gate reports, composed by Render: the launched line & the dirty-tree warning, the wait's verdict & tail, one line per gate for status, the log whole, what forget removed
AgentSessionTools.Ps                      -- the document's ps step: every process whose /proc cwd is at or under the checkout root, with its identity, its argv & the TCP ports it listens on (the listening rows of /proc/net/tcp & tcp6 joined to the socket inodes under its fd directory), every read through Files; a process the account may not read is left out & counted, a kernel thread & a process gone mid-read are left out; nothing is killed; the report & its exit function; why the listing could not read (PsError: the process table unlisted, a socket table unread, the own line unread or unparsed) & the exit function beside it; Port & RunningProcess re-exported from Ps.Internal.Proc
AgentSessionTools.Ps.Internal.Proc        -- pure: where the process table & the socket tables are; what /proc says, parsed: the pid an entry names, whether a cwd is under the root, the argv of a cmdline, a listening socket's inode & port from a socket-table row (the state 0A), the socket inode an fd link names, & the ports a process's fds hold; Port with its parser beside the row parser; a process's line (RunningProcess), what reading one process found & the reading a failed read settles to (missing: gone, left out; else unreadable)
AgentSessionTools.Ps.Render               -- the text of the ps report, composed by Render: the verdict with the counts, then one aligned line per process: the pid, the ports, the argv
AgentSessionTools.Render                  -- composes the per-command renderers (scan's, renderScan, is still inside the composer rather than beside its command) & the one stderr-line form of every stop line (a refusal or an error), the gate's & ps's stops among them; text only, ASCII only; the JSON form is the typed report itself (aeson's generic encoding; goldens pin it)
AgentSessionTools.Exit                    -- the closed exit-code type, one meaning each; each report, refusal & error type carries an exit function named <report>Exit beside it (doctorExit); exitCode is the one place it becomes a process code
AgentSessionTools.Cli                     -- program: the command groups listed; parse to Invocation; the suite counts the command words & flags from its --help
AgentSessionTools.Cli.Types               -- Invocation: the shared options (--profile, --json) & the Command sum: doctor & scan, gate launch, run & wait each with an options record (the name & the command; the name & the bound), gate log & forget with the name, gate status & ps with none; the command line error & its exit function
AgentSessionTools.Cli.Doctor              -- the doctor & scan specs: help text, one exit list per command, tied to the report's exit function by tests (the help & the reports' exits to it), the request count (a constant with a test against the fakes' call count)
AgentSessionTools.Cli.Gate                -- the gate group's specs: launch, run (internal), wait (--bound SECS), status, log & forget; NAME through the gate name's parser, the command after --; one exit list per command tied to its report's exit function by tests; the request count, none; & the ps spec beside the group (as Cli.Doctor holds scan beside doctor), its exit list (Done alone) & its request count, none
AgentSessionTools.Cli.Internal.Spec       -- the cmdargs Explicit machinery: a Spec per command, leaf & group nodes, the shared flags, the help built from the spec's exits, request count & state files
-- Wiring (Console.AgentSessionTools.*, the library's wiring modules; app/Main.hs calls them)
Console.AgentSessionTools.Main            -- call the parser & dispatch to the wiring module, nothing else (at most 150 lines)
Console.AgentSessionTools.Setup           -- the checkout root & profile for the cwd; the profile as a requirement, its [gate] table & the state dir for a gate command; the token & client for a GitHub command (a local command never asks gh)
Console.AgentSessionTools.Stack           -- the one place every effect gets its interpreter; the silent stack for the gate's supervisor; the printing interpreter's slot under --dry-run is named for the first posting effect (a write to GitHub)
Console.AgentSessionTools.Print           -- print a rendered report or its JSON
Console.AgentSessionTools.Finish          -- exit the process with the report's code; a stop line's stderr line first; a read's failure as that stop line
Console.AgentSessionTools.Command.Doctor  -- the wiring module for doctor & scan (at most 150 lines)
Console.AgentSessionTools.Command.Gate    -- the wiring module for the gate commands (at most 150 lines): the supervisor on the silent stack, the commands given NAME (wait, log, forget) through one runner
Console.AgentSessionTools.Command.Ps      -- the wiring module for ps (at most 150 lines): the checkout root from the cwd, no profile read
```
