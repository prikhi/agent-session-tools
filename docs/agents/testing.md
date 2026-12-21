# Tests: the rules and the suite (read AGENTS.md first)

## Rules

- A bug fix ships its regression test, seen red on the pre-fix code; the
  pull request shows the red run, never only the green after.
- A test double is an interpreter installed at setup: a fake interpreter of
  an effect, wired by the test; never a branch in production code that asks
  whether it is under test.
- Code under test never reads the clock: time comes through the `Clock`
  effect, a test installs a fixed clock, and nothing sleeps (`.hlint.yaml`
  lets only `AgentSessionTools.Clock` call `threadDelay`).
- A golden pins a wire shape (the `--json` form of a report; a decoder's
  input) or a state file, never rendered text. A missing golden fails the
  test; it is never written silently.
- A closed sum is tested by enumeration through its consumer: every
  constructor goes through the function that consumes it, and the test
  states the expected value for each (`AgentSessionTools.ExitTest` maps
  every `Exit` through `exitCode`).
- A flaky test is disabled at once, with its evidence (the failing run)
  written beside the mark; the mark comes off when the code is mended.
- A path no test can reach gets a written coverage gap: a note in the test
  file naming the path and why no test reaches it.
- Every assertion names its claim: the case's name says what holds, and a
  failure says which claim broke.
- Security-critical code imitates a named vetted reference: the token code
  follows gh's own token handling, and its test file names it.
- A fixture is a real reply whose keys and shape are kept while each value
  is replaced by a neutral one. Or it is derived from a captured reply when
  no capture has the read's shape, the derivation named in the test home
  that reads it (`conversation.json`: the conversation group's haddock in
  `GitHub.WireTest`; the paged pairs: the `gh` helper's haddock in
  `GitHub.EffectsTest`, their one reader). Or, where no capture exists
  because the reply is a refusal a test must not provoke, it is written in
  the shape a vendor page documents, the page named in the test home that
  reads it (`rejected-write.json`: the writes group's haddock in
  `GitHub.WireTest`, the REST troubleshooting page's 422). A key a
  capture holds that the tree does not read yet stays in the fixture, and
  the note says so once it is read: the thread nodes of the activity and
  conversation captures carry `resolvedBy`, which `decodeReviewThread`
  reads into the thread's resolution. No actual login, title, body, host
  or repository name, because the tree is public. Or, where no page
  documents the record shapes and a capture would hold private text (the
  harness's transcripts under `test/fixtures/transcript/`: the harness's
  hooks page, https://code.claude.com/docs/en/hooks, "Common input
  fields", names `transcript_path` as a jsonl under the projects dir,
  "written asynchronously and may lag the in-memory conversation", and
  lists no record key), it is written from real files read whole, the
  record kinds, their keys and shapes kept and every value neutral, the
  derivation named in the test home that reads it (the header of
  `AgentSessionTools.TranscriptTest`; the entry "A fixture is written
  from real files where no page documents the shapes and a capture would
  hold private text" in `docs/agents/decisions.md`).
- A GitHub effect's fake and its real interpreter agree: a parity test runs
  the same program through both, the real one against a local fixture
  server, and demands the same result from each.

## The suite, as it is

- One tasty suite, `agent-session-tools-test` (`package.yaml`), with
  tasty-hunit and tasty-hedgehog, built `-threaded` because the fixture
  server answers from its own threads. `test/Main.hs` lists the groups; a
  new test module adds its group there.
- The suite runs on one tasty thread (`NumThreads 1` in `test/Main.hs`, the
  reason in its header): on the default thread count the detached-child
  cases of the Process tests race the child's exit against the read of its
  process-table line (6 of 10 runs red), and a test of a real OS child has
  no clock to fake. The fake-gh scripts the token tests run are written and
  closed by `TokenTest.setup`, each in a directory of its own, before any
  test starts, so the race that first forced one thread is gone; the Process
  race alone keeps the option.
- `nix flake check` runs the suite inside the package build, under
  `-Werror`, with git added to the build (the sandbox has none); in the dev
  shell, `cabal test`.
- The suite reads `.hlint.yaml`, `profiles/example.toml`,
  `test/fixtures/github/`, `test/fixtures/transcript/` and `test/golden/`
  from the working directory;
  the flake's file set carries them, so the check sees the same files as
  the dev shell.
- The fake World (`test/AgentSessionTools/Fake.hs`): in-memory interpreters
  of the local effects (`Files`, `Process`, `Git`, `Clock`, `Log`) over one
  `World` record: a disk, the programs the fake machine has with their
  scripted replies, one checkout, what the fake GitHub holds, and a clock
  that never waits. The world lives in a state effect, so what a program
  writes it reads back; every GitHub call and every program run is logged as
  a typed `FakeCall`, which the request-count tests read. The GitHub fakes
  (`Pulls`; `Activity`, whose activity, conversation and checks reads all
  answer from the next of a pull request's scripted activities (the
  world's `activityReads`, through the fake's `activityFor`), the
  activity read alone consuming it and cutting the held comments at the
  window; `Runs`, answering jobs, logs,
  runs and listings from the
  world's maps, a job held with no log answering nothing as the storage's
  404 does (the entry "A job's log is a redirect to GitHub's storage,
  fetched without the token" in `docs/agents/decisions.md`); `RunWrites`,
  recording the post and doing to the held run what the world's
  `RerunReply` says: raising its attempt, holding it still, or losing
  the run so the poll's read fails; `PullWrites`, recording each post and
  doing to the held pull requests what GitHub would: an opened one joins
  the held ones numbered after them, its head's commit the fake checkout's
  pushed branch's, its author the world's `viewer`, and a head the fake
  checkout's remote lacks is refused as GitHub's 422 would (`Rejected`); a
  draft readied by node id is found among the search's summaries, the
  mutation answering the world's `readyAnswer` (`Ready`, as GitHub's
  payload does; `Draft` for a payload that still shows a draft); a
  replaced body replaces the held one; a pull request read after a write
  answers from the world's `pullReads` when scripted, so a read-back can
  differ) are
  `test/AgentSessionTools/GitHub/Fake.hs`, inside the GitHub fence, so the
  window cut and the conversation's sort are reached as the real
  interpreter reaches them.
- The fixture server (`test/AgentSessionTools/Fixture.hs`): a local warp
  server the real request layer talks to; each test gives a handler, and the
  server records every request it receives with its body, so a test checks
  headers, payloads and counts without timing or shared state; spacing and
  retries run on the fake clock. The parity cases
  (`test/AgentSessionTools/GitHub/EffectsTest.hs`) run the same program
  through the real interpreter against the server and through the fake, and
  demand the same result and the same request count from each; among them,
  the pr writes by mode (under `DryRun` the server sees nothing and each
  answer is the request not sent; under `Post` the server sees each
  request's verb and path, and the mutation's body carries its document
  whole and the node id, so the request shown is the one sent) and a 422 on
  the open, `Rejected` with GitHub's typed facts through both
  interpreters and nothing held. The job
  log's redirect is served by the same server: its API path answers a 302
  whose `Location` is the server's own storage path, and the case asserts
  the second request carries no Authorization header and does carry the
  User-Agent (`GitHub.HttpTest` for the request layer, `GitHub.EffectsTest`
  for the `Runs` effect).
- Goldens (`test/AgentSessionTools/Golden.hs`; the files under
  `test/golden/`): `assertGolden` compares a report's JSON form with the
  stored value as JSON, so the file's layout is free; a missing golden fails
  with the value to store, and the suite never writes one.
- Fixtures (`test/fixtures/github/`): a captured or derived reply per
  decoder, more where paging is tested (a paged connection adds its page
  pair),
  its keys and shape kept and every value neutral; a decoder test reads one
  through `fixtureFile`, and the fixture server serves it in a parity case.
  The checks and Actions fixtures are synthetic in the captured shape;
  their derivation is the checks and runs groups' haddock in
  `GitHub.WireTest`. `rejected-write.json` is synthetic in the shape the
  REST troubleshooting page documents for a 422 (a `message`, an `errors`
  array of entries with a `code`, one of the page's six, the vendor enum
  `RejectedCode` in `GitHub.Failure`; the per-entry `message`, `field`
  and `resource` as the community's captures show them). `pull-listed.json` is
  a pull request as the listing lists it: `pull-open.json` less the twelve
  keys a listing item lacks, the keys of a live listing's item (36, no
  `mergeable`) with neutral values; the derivation is named in the parity
  case that reads it (`listOpenPullsFromHead` in `GitHub.EffectsTest`), and
  the live receipt is the by-head listing's haddock in
  `GitHub.Effect.Pulls`. The twelve:
  - `rejected-write.json`
  - `pull-listed.json`
  - `checks-reply.json`
  - `job-failed.json`
  - `job-skipped.json`
  - `run.json`
  - `run-attempt-2.json`
  - `run-jobs.json`
  - `workflow-runs.json`
  - `job-log-failed.txt`
  - `job-log-cancelled.txt`
  - `blob-not-found.xml`
- Scratch repositories (`test/AgentSessionTools/Scratch.hs`): a real git
  checkout under a temporary directory with a bare `origin` beside it and one
  commit pushed, made through the tool's own `Process` effect; every git call
  carries a fixed identity and a `core.hooksPath` pointing at an empty
  directory made for the call, so the machine's git config and hooks never
  reach a test.
- Builders and assertions: `test/AgentSessionTools/Build.hs` makes the
  values tests put in worlds (a repository, a login, a pull request) from
  what the test varies; `test/AgentSessionTools/Assert.hs` holds the
  assertions that name what they expected (`assertRight`, `assertContains`,
  `assertPlainAscii` over a text the tool wrote whole, `assertVerdictAscii`
  over the first line where an echoed line follows);
  `test/AgentSessionTools/HelpText.hs` reads the command words and the flags
  from the program's own `--help`.
- Hedgehog properties, beside the unit cases: an invocation rendered as
  arguments parses back to itself (`CliTest`); a success is no failure, and a
  rate-limited reply is rate limited for the stated time (`StatusTest`); any
  number of entries comes back whole and in order through the paging
  (`HttpTest`); a launch record encoded and decoded through its codec is
  itself (`GateTest`); a log's header line rendered and parsed is itself
  (`Gate.DecisionsTest`); normalizing a body twice changes nothing, and
  paragraphs of one line each pass the wrap rule while joining two lines
  of one flags exactly that line (`Pull.DecisionsTest`).
- The gate and ps groups: `AgentSessionTools.GateTest` and
  `AgentSessionTools.PsTest` run each command on the fakes through its
  public surface (one case per liveness, refusal and error constructor; the
  goldens of every report and of the launch record), plus one real run each
  on the suite's one thread (a supervised command killed by a signal; a
  child listed from the real `/proc`). `AgentSessionTools.Gate.DecisionsTest`
  and `AgentSessionTools.Ps.DecisionsTest`, named under the trees they test
  so the fences admit them, cover the pure decisions.
- The threads group: `AgentSessionTools.ThreadsTest` runs the command on the
  fakes through its public surface over one pull request's held activity
  (the report and its golden, the comments' order, the selection by
  enumeration of `ThreadSelection` and of `ThreadResolution`, the request
  count, a missing pull
  request's error and exit, the exit list tied both ways, the text form's
  fold); the conversation read itself is covered beside the activity read
  (`GitHub.WireTest` for its reply and sort, `GitHub.EffectsTest` for the
  parity and the paging).
- The checks group: `AgentSessionTools.ChecksTest` runs the three commands
  on the fakes through their public surface over one pull request's held
  head (the six contexts of the checks reply as held checks, the failed
  matrix job, its log and run, the run's jobs, the base branch's runs): the
  reports and their goldens (`checks-status.json`, `checks-classify.json`,
  `checks-rerun.json`) and the state file's (`checks-state.json`), the
  status exit by one world per clause, the classify errors, the rerun on
  the fake with the attempt raised and with it held still (six polls on
  the fake clock summing to the bound, no sleep), the dry run through the
  interpreter that posts nothing (the report carries the request), the
  request counts, the exit lists tied both ways and the text forms.
  `AgentSessionTools.Checks.DecisionsTest`, named
  under the tree for the fence, covers the pure decisions: the class by
  enumeration of `RedClass`, the rerun decision by enumeration of
  `RerunRefusal`, the siblings, the log's tail and the poll's step.
- The watch group: `AgentSessionTools.WatchTest` runs the command on the
  fakes through its public surface over two pull requests whose state
  files from an earlier poll lie on the fake disk (so the first poll shows
  edits and head moves) and one never polled: the report and its two
  goldens (`watch.json` on the first poll, seven kinds;
  `watch-later-poll.json` on a later poll, the thread change, the close,
  the merge and the reopening: the eleven kinds across the two), the
  state file's (`watch-state.json`), the second poll reporting nothing,
  the wait on the fake clock (woken by an approval; the bound with the
  held items, exit 4, the waits' sum; a set with nothing open ending
  after its one poll; a mixed set waiting on; a standing red not waking,
  a second red and a head move waking), `--since`, the saved start the
  whole second before the poll's, the request counts, the failures
  writing no file, the exit list tied both ways and the text form; the
  whole group runs under the tasty timeout `groupTimeout` (the test
  `Fake`'s, shared with the checks' rerun group), since every case that
  runs the command may wait. The world's `activityReads` scripts what
  each successive activity
  read of a pull request answers, the last repeating, so an activity can
  change between two polls of one run. `AgentSessionTools.Watch.DecisionsTest`
  covers every clause of the news functions, one case per clause and per
  clause order, the wake rule by enumeration of `NewsEvent` under both
  rules, and the wait's step.
- The pr group: `AgentSessionTools.PullTest` runs the four commands on the
  fakes through their public surface over one checkout on a pushed branch,
  a body file on the fake disk and the held pull requests: `open` opened
  and read back (the goldens `pr-open.json`, `pr-open-dry-run.json`; the
  state file holding the read-back's body), as a draft and as a dry run,
  each refusal beside the case that passes and several at once, GitHub
  refusing or failing the post, a read-back that differs; `ready`
  (`pr-ready.json`, `pr-ready-dry-run.json`) with its refusals and a
  read-back still a draft; `body` never read, moved, unchanged with
  nothing sent (`pr-body-unchanged.json`), replaced (`pr-body.json`,
  `pr-body-dry-run.json`), a read-back into another base or of another
  readiness after the replace, a draft's body replaced and read back a
  draft, and `--current` (`pr-body-current.json`,
  the state file's `pulls-state.json` with a `\r\n` body, pinning the
  verbatim save; the text form's cut: a long body cut on a line
  boundary with the lines left out counted, the first line counted too,
  a block landing on the limit printed whole); `files` (`pr-files.json`);
  the request counts, the exit lists tied both ways, the text forms. The
  write's failure classes by enumeration and the rejection codes' round
  trip through the page's spelling are
  `AgentSessionTools.GitHub.FailureTest`'s; `renderStops` over three
  stops, each stop's line in order and the next line last and once, is
  `AgentSessionTools.RenderTest`'s. `AgentSessionTools.Pull.DecisionsTest`,
  named under the tree for the fence, covers the pure decisions: the
  UTF-8 decode and the normalization (with its idempotence property),
  every clause of the text checks, the wrap rule's thirteen cases, the
  read-back comparison by enumeration of `ReadBackField`, and the open,
  ready and body plans clause by clause and in order.
- The transcript group: `AgentSessionTools.TranscriptTest` runs the two
  commands on the fakes through their public surface over a disk seeded
  from the files under `test/fixtures/transcript/` (a synthetic session
  in the harness's shapes, laid out as the harness lays one out: the
  jsonl in a directory beneath the fake projects dir, a directory sorted
  before it holding another session, and the subagents dir beside the
  jsonl with an old-form subagent file whose message's usage drifts, its
  meta, and a new-form subagent file with no meta; the main file's
  second message carries 300 one-hour cache-write tokens and the
  new-form subagent's message 40, 340 over the session, and its queued
  message's user record follows its enqueue by 31.2 s, past the 2 s
  join span (`sameMessageWindow`: how far apart an enqueue and its
  attachment may be written and still join into one turn; not the Words
  list's window, the span a read covers), where its attachment pair lies
  1.4 s apart; the derivation in the test's header, since no page
  documents the record shapes). Its cases:
  - `usage` by id and by path against the sums computed by hand (the
    golden `transcript-usage.json`), the one-hour tier summed over the
    main file and the subagent file that carries it; the id under two
    directories read from the first in name order;
  - the ids and paths not found; a projects dir that cannot be listed
    (`ProjectsDirUnlisted`); a line that does not decode and a partial
    last line; a subagents dir absent; a subagents dir that cannot be
    listed (`SubagentsDirUnlisted`), a subagent jsonl that cannot be
    read, a file under the dir
    that is not a jsonl, a subagent file that does not decode; a meta
    unreadable or undecodable; a session with no assistant record;
  - `turns` against the turns listed by hand (`transcript-turns.json`),
    `--since` at its boundary, `--last`, both;
  - the exit lists tied both ways, every error constructor's exit by
    enumeration, the request counts pinned at 0, the text forms (the
    one-hour WARN line and its absence at 0, the verdict's cost summed in
    microdollars over the session's rows alone, the cents through the
    cost cell, the fold over a turn's tab, control and `\r\n` and over a
    model's name and a subagent's description); the stop lines and each
    file kind's words in the what, by enumeration, are
    `AgentSessionTools.RenderTest`'s.
- `AgentSessionTools.Transcript.WireTest` and
  `AgentSessionTools.Transcript.DecisionsTest`, named under the tree for
  the fence, cover:
  - the decoders: the fixture files whole, and hand-written lines for the
    edges (a line that does not decode, a partial last line, an empty
    line, an empty file (no record), a line that is not UTF-8 with the
    byte offset where its valid UTF-8 ends, a text block without its
    text refused);
  - the session reference: the four path rules' examples, the id or path
    from the command-line word;
  - each channel's rule, one case per clause and, where a swap changes
    the answer, per clause order; a record's turn with how it delivers
    the message; the channel's words and JSON form by enumeration;
  - one turn per message: the attachment pair within the join span in
    either order and at its boundary, the queued user record with no
    span joining the latest earlier enqueue of its text, each role's
    partner by enumeration of `QueueRole` against each channel, the
    text compared exact, never within one channel, every kept turn
    searched; the sort; the flags' cut;
  - each message counted once with the last record kept even when its
    output is the smaller; the records left out; the one-hour tier; the
    price by kind, its half-even rounding once over the sum, the rows
    priced; the cents.
- The wiring (`Console.*`) is outside the suite's reach: `test/Main.hs`
  imports no wiring module (`ModuleRulesTest` checks it, since the hlint
  fence admits any module named `Main`), so a line the wiring alone holds
  is a coverage gap no test closes. Four such lines feed the pr writes,
  each the wiring's call of a library function the suite does test: the
  terms the pre-checks scan with (`terms = scanTerms
  setting.here.profiles` in `Console.AgentSessionTools.Command.Pull`;
  `scanTerms` itself is tested in `ScanTest`); the write mode's choice
  of interpreter (`runPullWritesFor mode client` and `runRunWritesFor
  mode client` in `Console.AgentSessionTools.Stack`, a library function
  per write effect, each with a parity case); `pr open`'s base default
  (`baseRequired` in `Console.AgentSessionTools.Setup` calling
  `openBase`, whose three-row case is in `PullTest`); and the stops'
  printing (`orStops` in `Console.AgentSessionTools.Finish` calling
  `renderStops`). The receipt is the live run the close takes each time,
  one run per link: under a sandbox profile whose `[private] terms`
  holds a term, a body carrying it is refused; a `--dry-run` posts
  nothing; `pr open --dry-run --json` with no `--base` under a profile
  with `default-base` carries that base in the request's body, and with
  neither the usage error names `--base`; and a body refused on two
  pre-checks prints both stops, then one next line. Two more feed the
  transcript commands, the same way: the `[transcript]` table's
  requirement (`transcriptTableRequired` in
  `Console.AgentSessionTools.Setup`, `tableRequired` over
  `transcriptKeys`, the key list `ProfileTest` reads) in
  `Console.AgentSessionTools.Command.Transcript`'s `runUsage` and
  `runTurns`; and the transcript stops' printing (`transcriptStop`
  called with the profile's projects dir, through `orStop`, as the pr
  stops above). Their live runs at
  the close, as the test home's coverage-gap note lists them: under a
  profile with no `[transcript]` table, each command stops naming
  `projects-dir, prices`; an id no directory beneath the projects dir
  holds stops naming the dir searched; and a projects dir that is not
  there stops with exit 6. Four more feed `scan`, the same way, in
  `Console.AgentSessionTools.Command.Doctor`'s `runScan`: the base
  (`defaultBaseRef` over the `default-base` of the profile in use, the
  one `--profile` names, else the one whose `[repository] origin`
  matches the checkout's origin; `defaultBaseRef` is tested in
  `GitTest`); the terms (`scanTerms setting.profiles`; `scanTerms` is
  tested in `ScanTest`); the allow entries of the profile in use alone,
  though the terms are every profile's. There are none when no profile
  is in use, or when it has no `[private]` table (`allow = maybe []
  (.allow) $ (.profile.private) =<< profileInUse setting`, handed to
  `scan`; its allow cases are `ScanTest`'s). The fourth is the stops'
  printing (`orStops` calling `scanStops`, whose lines are
  `RenderTest`'s). Five runs by hand against real checkouts check them,
  as `ScanTest`'s coverage-gap note lists them. The first checks that
  the tree itself is clean; the second and third check the wiring's
  terms line and its allow line, since each needs the term found; the
  fourth checks the stops' printing; the fifth the wiring's base line:
  - `scan` over the tool's own tree with the profile in use: a verdict
    beginning `OK: no private term`, exit 0;
  - a scratch checkout under a profile whose `[[private.allow]]` entry (a
    `term` and its `paths`, as `profiles/example.toml` shows) allows a
    term at a path: one `allowed` line, and a verdict counting that hit
    as allowed (`OK: 1 private term hit, all allowed, in ...`);
  - the same checkout under a profile with no entry, while another
    profile on the machine allows that term at a path the checkout does
    not track: the term is a hit, exit 1, and no stop line prints. Had
    the scan used every profile's entries, the untracked path would stop
    it with exit 2;
  - a profile whose allow entries name two paths git does not track: two
    stop lines and exit 2;
  - a scratch checkout under a profile whose `default-base` names a
    branch other than origin's `HEAD`: the verdict's commit count is the
    commits since that branch.
- `ModuleRulesTest`: the module rules over the real tree, and over decoys
  that break each one (a Main too long or importing a command; a suite Main
  importing a wiring module; an Internal module with no fence; a module
  with no header haddock, or one opening on an empty line; a wiring module
  and a module past their limits; fan-in past its limit; a line past the
  length limit; command words and flags past their budgets). The limits are
  named constants, each with its reason and its source: the measure it was
  set from or kept at, or, for the line length, the writing law's maximum.
- `AgentSessionTools.ExitTest`: the seven exits through `exitCode`, by
  enumeration. Each command's exit list (`doctorExitHelp`, `scanExitHelp`,
  the six gate lists, `psExitHelp`, `threadsExitHelp`, the three checks
  lists, `watchExitHelp`, the four pr lists, `usageExitHelp` and
  `turnsExitHelp`, in the command's spec module) is tied by tests to the
  help it prints and to the exits the command's reports produce.
