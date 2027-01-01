# Tests: the rules and the suite (read AGENTS.md first)

## Rules

- A bug fix ships its regression test, seen red on the pre-fix code; the
  pull request shows the red run, never only the green after.
- A test double is an interpreter installed at setup: a fake interpreter of
  an effect, wired by the test; never a branch in production code that asks
  whether it is under test.
- Code under test never reads the clock: time comes through the `Clock`
  effect, a test installs a fixed clock, and no test of a command waits
  (`.hlint.yaml` lets only `AgentSessionTools.Clock` call `threadDelay`);
  a bound a real interpreter puts on a child's wait is no timed wait of
  the tool's: it is that operation's own, outside `Clock`
  (`.hlint.yaml` lets only `AgentSessionTools.Process` call `timeout`),
  and its fake scripts the outcome, so no test of a command waits on
  it; only the real interpreter's own cases wait a limit of their own
  (the Output law of `AGENTS.md`, its timed-wait line).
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
  `GitHub.WireTest`, the REST troubleshooting page's 422). Or, where no page
  documents the record shapes and a capture would hold private text (the
  harness's transcripts under `test/fixtures/transcript/`: the harness's
  hooks page, https://code.claude.com/docs/en/hooks, "Common input
  fields", names `transcript_path` as a jsonl under the projects dir,
  "written asynchronously and may lag the in-memory conversation", and
  lists no record key), it is written from real files read whole, the
  record kinds, their keys and shapes kept and every value neutral, the
  derivation named in the test home that reads it (the header of
  `AgentSessionTools.TranscriptTest` for the example session, the header
  of `AgentSessionTools.CensusTest` for the census session; the entry "A
  fixture is written from real files where no page documents the shapes
  and a capture would hold private text" in `docs/agents/decisions.md`).
  A key a capture holds that the tree does not read yet stays in the
  fixture; once a decoder reads it, the note on the fixture in its test
  home (the haddock of the group that reads it) names that decoder: the
  thread nodes of the conversation captures carry `resolvedBy`, and the conversation group's haddock in
  `GitHub.WireTest` names its reader, the thread decoder
  (`decodeReviewThread`), which reads it into the thread's resolution.
  No fixture of any kind holds an actual login, title, body, host or
  repository name, because the tree is public.
- A GitHub effect's fake and its real interpreter agree: a parity test runs
  the same program through both, the real one against a local fixture
  server, and demands the same result from each.

## The suite, as it is

- One tasty suite, `agent-session-tools-test` (`package.yaml`), with
  tasty-hunit and tasty-hedgehog, built `-threaded` because the fixture
  server answers from its own threads and the bounded run's limit fires
  only under the threaded runtime. `test/Main.hs` lists the groups; a
  new test module adds its group there.
- The suite runs on one tasty thread (`NumThreads 1` in `test/Main.hs`, the
  reason in its header): on the default thread count the detached-child
  cases of the Process tests race the child's exit against the read of its
  process-table line (6 of 10 runs red), and a test of a real OS child has
  no clock to fake. The fake-gh scripts the token tests run are written and
  closed by `TokenTest.setup`, each in a directory of its own, before any
  test starts, so the race that first forced one thread is gone; the Process
  race keeps the option, and so does `GitTest`'s close-out case that
  changes the process's working directory (`withCurrentDirectory`), a
  change every thread of the process would see.
- `nix flake check` runs the suite inside the package build, under
  `-Werror`, with git added to the build (the sandbox has none); in the dev
  shell, `cabal test`.
- The suite reads `.hlint.yaml`, `profiles/example.toml`,
  `agent-session-tools.cabal` (`MutateTest`'s `-threaded` case, the
  mutate group below), `README.md` (`CliTest`'s README case),
  `docs/use/` (`PageTest`'s real read of one page, and
  `Page.DecisionsTest`'s table and page-line cases),
  `test/fixtures/github/`, `test/fixtures/transcript/` and `test/golden/`
  from the working directory;
  the flake's file set carries them, so the check sees the same files as
  the dev shell. `PageTest` also reads one page through cabal's data
  directory (`Paths_agent_session_tools.getDataDir`), which a test run
  points at the package's own directory, so the read is the same file:
  observed by that case passing in the dev shell and in the flake's check
  phase, and not checked against Cabal's documentation.
- The fake World (`test/AgentSessionTools/Fake.hs`): in-memory interpreters
  of the local effects (`Files`, `Process`, `Git`, the git effects beside
  it, `GitPush` and `GitWorktree`, `Clock`, `Log`) over one
  `World` record: a disk, the programs the fake machine has with their
  scripted replies, one checkout, what the fake GitHub holds, the files
  carrying the execute bit (`executables`, which a copy carries to its
  target and a write keeps), the paths of the other kinds
  (`otherPaths`: a socket, a named pipe; a read of one fails, a stand-in
  for the real disk, where a named pipe's read blocks), the paths whose
  kind read is refused (`kindRefused`, apart from `readRefused`), the
  bytes the successive reads of a path answer before the disk does
  (`readOnce`, each read consuming one: a restore that reads back
  otherwise than it was written), the paths a write of the `Files`
  effect touched, newest first (`writes`, so a case asserts where
  nothing was written through `Files`; the fake git's clean and a run's
  appends and leavings change the disk unlogged, read from its end
  state), the
  bounded runs scripted per argv
  (`boundedRuns`: each run consuming the next reply, the last repeating;
  a reply's output appended to its log, its outcome exited or killed,
  and what a child left when it ends: files and links on the fake disk,
  and, apart, a grandchild's entries added to the fake process table),
  and a clock that never waits (`runClockFake`; `runClockFakeStepping`
  is the same clock moved on by a step at every read of the time, so the
  cost of every line doctor times is the step: `DoctorTest`'s cost case,
  and every bounded run `MutateTest` times). The fake git's three
  worktree writes are logged (`AddedWorktree`, `ResetWorktree`,
  `CleanedWorktree`) and move what the reads answer: the add, always
  the forced add as the tool's is, joins a linked worktree at the path,
  whose own root read then answers that path, as git's `--show-toplevel`
  does in a linked worktree; it adds a registered path again when
  nothing is on the fake disk under it, as git's forced add does, and
  refuses a non-empty path, as git does; a reset moves the head of the
  worktree the path is in (a linked one, else the main checkout, as
  git's reset acts on the repository holding the path) and drops its
  tracked rows; a clean drops its untracked rows and removes their files
  from the fake disk. A path resolves to its canonical form through the
  fake's links (`canonicalPath`): a relative path is read from the
  fake's working directory, `/w`; each `..` is folded with the name
  before it and a link at the path's last name followed, a relative
  target read from the link's own directory; a path the world's
  `canonicalRefused` field names is refused with its problem. The
  world lives in a state effect, so what a program writes it reads back;
  every GitHub call and every program run is logged as a typed
  `FakeCall`, which the request-count tests read, and so are the fake
  git's two writes of a commit (the stage and the commit), which answer
  as the checkout scripts them (`stageAnswer`, `commitAnswer`: git that
  could not run, or its answer; a write asked for at a root other than
  the scripted checkout's root answers as git's own decline, exit 128)
  and change nothing the reads answer. The writes of `pr update` (the
  fetch, a merge, and the push, which `runGitPushFake` answers for the
  push's own effect) are logged too (`FetchedBranches`, `MergedRemote`,
  `PushedBranch`; the fetch and the push count as calls to GitHub toward
  the request count alone, and take none of the three failure fields
  below) and move what the reads after them answer: a fetch sets each
  named branch's remote-tracking ref to the remote's tip
  (`fetchRefused` refuses it), a merge moves the worktree's head or
  leaves it in conflict, a push taken moves the remote's branch. The
  fields those reads and writes answer from: the checkout holds linked
  worktrees (`worktrees`, each with its head, its rows and its operation
  in progress, which the reads of `HEAD`, the status and the operation
  in progress answer from for a directory in one), a commit graph
  (`graph`, over which the ancestry, the merge bases and a range's first
  parents are computed), the remote's own branches (`upstream`), the
  diffs' names and hunks and the texts at a commit (`namesBetween`,
  `hunksBetween`, `blobs`, keyed by the pair of commits, a `CommitPair`,
  or by a commit and a path; a read over a pair of commits with no
  scripted answer fails), each commit's message (`messagesByCommit`:
  the update reads the message of every commit a push would send, the
  commits the head reaches over the graph that no remote-tracking ref
  reaches, and it reads a commit with no scripted message as its
  subject), and the answers
  of a merge that is no fast-forward (`mergeReplies`: a merge commit, a
  conflict on paths, a decline) and of a push (`pushAnswers`). The
  checkout scripts the answers of the status read that lists each
  untracked file (`statusReads`, one consumed per read, the last
  repeating: the rows before a commit, then after it; the rows the last
  such read answered are kept in `statusAnswered`), the operation in
  progress, the named paths that have a status row but whose file on
  disk is the same as in `HEAD` (a change put back, a submodule dirty
  inside alone: `workTreeAsHead`), and each commit's paths and message
  (`pathsByCommit`, `messagesByCommit`), `commit`'s read-back of a
  commit the checkout does not hold failing. The read of the paths that
  differ from `HEAD` answers as git's does. It lists each named path
  whose row in the last status read is not untracked, and leaves out the paths in
  `workTreeAsHead`, so an untracked, an ignored or an unchanged path is
  never listed.
  The checkout's added files (`addedFiles`) are held per base asked
  about, and a base the map lacks fails the read, with a line naming
  that base, so a case sees both the base the read asked about and
  whether it was made (`ScanTest`, `PullTest`); the read with no base
  (the map's `Nothing` key) fails the same way when the map lacks it,
  where real git with no base lists every file of `HEAD` and never fails
  for want of a base. The merge bases (`bases`) are
  held per base ref, and a ref the map lacks answers no merge base, as
  a ref never fetched does: `ScanTest`'s no-merge-base cases ask with
  `origin/HEAD` and with `origin/develop`, which the fake checkout
  lacks, for the verdict's clause under OK and FAIL, with scratch
  patterns and without, and the fetch line last only when the base is
  a branch.
  The kind read (`PathKind`) answers from the links, the disk, the
  execute-bit and other-kind fields and the directories the disk holds
  or that a held file's path implies, answers the `WrongKind` failure
  for a path with a file or a path of another kind where one of its
  directories should be (as the real stat's not-a-directory does), and refuses
  otherwise only where `kindRefused` names the path (the real stat is
  refused under a directory the account may not search, while a file
  the account may not read still answers its kind, so the field stands
  apart from `readRefused`), so the kind-read refusal paths and the
  reads' own are each reached; `AgentSessionTools.FilesTest`'s parity
  case runs it through the real interpreter and the fake over a
  temporary directory holding a plain file, an executable, a directory,
  a link (and the same link named with a trailing slash or a trailing
  `/.`, which the stat follows), a named pipe, a socket, a missing path,
  a path under the file, the file with a trailing slash and a path under
  the pipe, and demands the
  same answer from each, a second parity case reads a file and its
  kind through a linked directory, as the fake's reads and listings
  follow a link among a path's directories, and a third lists a tree
  with a link to a directory and a link to a file inside the listed
  directory, each one entry and the directory link not walked. The
  GitHub fakes are `test/AgentSessionTools/GitHub/Fake.hs`, inside the
  GitHub fence, so the window cut and the conversation's sort are
  reached as the real interpreter reaches them. The fakes, one per
  effect:

  - `Pulls`, its close-out read answering from the world's `closeOuts`;
  - `Issues`, answering from the world's scripted `issueReads`, else
    its held `issues`, a read consuming one only when it answers, so a
    scripted read answers a read-back otherwise than the write left it;
    and `IssueWrites`, recording each post and putting the new body on
    the held issue;
  - `Activity`, whose activity, conversation and checks reads all
    answer from the next of a pull request's scripted activities (the
    world's `activityReads`, through the fake's `activityFor`), the
    activity read alone consuming it, and only when it answers, and
    cutting the held comments at the window, and whose branches read
    (`getBranches` of `GitHub.Effect.Activity`) answers the world's
    `pullBranches`;
  - `Runs`, answering jobs, logs, runs and listings from the world's
    maps, a job held with no log answering nothing as the storage's 404
    does (the entry "A job's log is a redirect to GitHub's storage,
    fetched without the token" in `docs/agents/decisions.md`);
  - `RunWrites`, recording the post and doing to the held run what the
    world's `RerunReply` says: raising its attempt, holding it still, or
    losing the run so the poll's read fails;
  - `PullWrites`, recording each post and doing to the held pull
    requests what GitHub would: an opened one joins the held ones
    numbered after them, its head's commit the fake checkout's pushed
    branch's, its author the world's `viewer`, and a head the fake
    checkout's remote lacks is refused as GitHub's 422 would
    (`Rejected`); a draft readied by node id is found among the search's
    summaries, the mutation answering the world's `readyAnswer` (`Ready`,
    as GitHub's payload does; `Draft` for a payload that still shows a
    draft); a replaced body replaces the held one; a pull request read
    after a write answers from the world's `pullReads` when scripted, so
    a read-back can differ, a read consuming one only when it answers.

  A scripted list (`activityReads`,
  `pullReads`) repeats its last entry, and a pull request with no list,
  or an empty one, answers from the held record (`activity`, `pulls`). A
  call these fakes answer may fail before it answers, by three fields of
  the world, the first that fails it winning: `blockedBy` fails every
  call; `callFailures` fails a call by the call's entry; and `failOn`
  fails every call it matches, by the call and its arguments, each time.
  `callFailures` gives the successive calls their entries in order, one
  entry each, which the call takes whether it fails or not; that is how
  a test makes one read fail and the next answer. An entry `Nothing`
  leaves the call to `failOn` and the world. An entry holding a failure
  fails the call. Once the list is spent, it fails no call. A
  failed call is still logged and changes nothing else the world holds; a
  record the world does not hold answers `NotFound`, and a listing that
  holds none answers empty. The fake git's fetch and push answer from
  the fake checkout's own fields (`fetchRefused`, `pushAnswers`), fixed
  for the run; that they take none of the three is the fake's writes
  paragraph's, above.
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
  `GitHub.Effect.Pulls`. `pull-branches.json` is the checks reply's
  facts, every connection left out as the branches read (`getBranches`)
  leaves them, with `mergeable` and `mergeStateStatus` set to a behind
  branch's, its derivation the branches group's haddock in
  `GitHub.WireTest`.
  `pull-merged.json` is derived from `pull.json`, the capture of a merged
  pull request, its head's repository, user and label changed to the
  base's own; `issue.json` is derived from a live "Get an issue" reply,
  its keys and shape whole (35 top-level keys) and every value neutral,
  its body's CRLF line ends written in, since no live body of this
  repository holds one; each derivation is named in the parity case that
  reads it (`GitHub.EffectsTest`).
  The fifteen synthetic and derived fixtures:
  - `rejected-write.json`
  - `pull-listed.json`
  - `checks-reply.json`
  - `pull-branches.json`
  - `job-failed.json`
  - `job-skipped.json`
  - `run.json`
  - `run-attempt-2.json`
  - `run-jobs.json`
  - `workflow-runs.json`
  - `job-log-failed.txt`
  - `job-log-cancelled.txt`
  - `blob-not-found.xml`
  - `pull-merged.json`
  - `issue.json`
- Scratch repositories (`test/AgentSessionTools/Scratch.hs`): a real git
  checkout under a temporary directory with a bare `origin` beside it and one
  commit pushed, made through the tool's own `Process` effect; every git call
  the helpers make carries a fixed identity, no signing, a `core.hooksPath`
  pointing at an empty directory made for the call and a `core.excludesFile`
  pointing at an empty file in it (one list, `isolationSettings`), so the
  machine's git config, hooks and ignore
  file never reach the helpers' own calls (a machine whose own ignore file
  names `*.patch` cannot keep such a file out of a scratch commit). The
  tool's own reads under test (`runGitProcess`) take no such settings, so
  they still read the machine's git config and ignore file. Its writes
  (the stage, the commit, the fetch, the merge and the push, the
  worktree's add, reset and clean, and the close-out's fetch, removal,
  switches, deletion, fast-forward and ref move) read them too, so each of
  `GitTest`'s commit, update, worktree and close-out cases, and its case over
  every `GitRead` constructor, first writes the
  same values into the repository's own
  config (`readyForTheTool`: the identity, no signing, an empty hooks dir
  beside the checkout, an empty excludes file), which wins over the
  machine's global and system config, one case reading each back with
  `git config --local` as the receipt; the unborn-branch case (git's
  real read of the paths that differ from an unborn `HEAD`) alone
  runs in a repository of its own with none, since it makes no write and
  reads no ignore file. A case that
  needs a clone with no merge base makes one beside the checkout with
  the same helpers (`ScanTest`: `git clone --origin origin --depth 1
  --branch feature` over `file://` from the bare `origin`, into a
  directory whose name holds a space and a single quote, which fetches
  that branch alone, so `origin/main` is never fetched; the remote named
  on the clone, whatever the machine's `clone.defaultRemoteName` says).
  The printed fetch is run as printed, through `sh -c`, with the
  `isolationSettings` list in the environment as git's command-line
  configuration (`GIT_CONFIG_COUNT`, `git-config(1)`), so the case
  passes only when the root is quoted and its quote escaped, and the
  fetch gives the clone its merge base. `GitTest`'s update cases make
  what an update reads and writes the same way: a linked and a detached
  worktree; a clone with
  `--single-branch --branch feature`, which has no `origin/main` until
  the update's fetch, whose explicit refspec makes it and moves it; a
  side branch merged with a merge commit, for a range's first parents; a
  fast-forward, a merge commit and a conflict; a push taken and one
  refused as no fast-forward, its `--porcelain` line read; a push under
  `push.followTags` with an annotated tag, which sends none; and the
  commits a push would send, with messages and with subjects: the local
  commit, the merge commits and an unpushed side branch's commit, never
  a commit an `origin/*` branch holds (the base's or another pushed
  branch's). The push's answer from git's exit and its `--porcelain`
  line, and the mode's pick of the push interpreter (`runGitPushFor`:
  under `DryRun` no program runs), run over a recording process
  interpreter, with no repository.
- Builders and assertions: `test/AgentSessionTools/Build.hs` makes the
  values tests put in worlds (a repository, a login, a pull request) from
  what the test varies; `test/AgentSessionTools/Assert.hs` holds the
  assertions that name what they expected (`assertRight`, `assertContains`,
  `assertPlainAscii` over a text the tool wrote whole, `assertVerdictAscii`
  over the first line alone where a line after it, an echoed line or a next
  command, holds a character outside printable ASCII (the stop-line bullet
  of `docs/agents/cli.md`));
  `test/AgentSessionTools/HelpText.hs` reads the command words and the flags
  from the program's own `--help`, and a help's parts as rendered: its
  description paragraph, its flag entries and a listing's lines (the
  `Commands:` block of the program's help or of a group's help).
- The help tests beside the laws' cases in `CliTest`: the help budget
  holds each command's description paragraph and each flag entry within
  two named constants, `descriptionLineBudget` and
  `flagEntryLineBudget`, each with its reason and the measure it was set
  from (the help is read whole on every call, so its length is a cost
  paid per call), the helps over either listed in `knownLongHelps`,
  which fails an entry once its help is within both (the form of
  `knownLongLines` in `ModuleRulesTest`); every listing shows one line
  per command; and the README's command table has one row per top-level
  command of the program's help (`programCommands`), in its order, no
  cell past `readmeCellLength`: the case reads each row's first cell for
  its command's word, the rows' order and each cell's length, and leaves
  the cells' words alone.
- Hedgehog properties, beside the unit cases: an invocation rendered as
  arguments parses back to itself (`CliTest`); a success is no failure, and a
  rate-limited reply is rate limited for the stated time (`StatusTest`); any
  number of entries comes back whole and in order through the paging
  (`HttpTest`); a launch record encoded and decoded through its codec is
  itself (`GateTest`); a log's header line rendered and parsed is itself
  (`Gate.DecisionsTest`); normalizing a body twice changes nothing, and
  paragraphs of one line each pass the wrap rule while joining two lines
  of one flags exactly that line (`Pull.DecisionsTest`); a text with one
  occurrence of a mutant's text to replace gets the replacement there
  and nothing else changed, and n such texts between non-empty
  separators count n (`Mutate.DecisionsTest`).
- The mutate group: `AgentSessionTools.MutateTest` runs the command on
  the fakes through its public surface over one checkout (in its status
  rows: a modified, an untracked and a deleted path, a modified link and
  a modified submodule's path, a modified file no mutant targets, a
  modified executable, a rename, a staged deletion, a staged submodule
  removal with a directory still at its path in the worktree, and an
  untracked path gone from the disk since the status read), a linked
  worktree holding `HEAD`'s files, a process table with the running
  tool's own line, and a mutants file of four mutants whose bounded runs
  are scripted in run order (caught by two tests, survived under a test
  filter, untested, timed out leaving a process): the run whole (the
  golden `mutate.json`, every bounded run with its directory and limit
  in order, every file, bit and link under the checkout root as it was
  and no write under the checkout root at any time (read from the fake
  disk's write log), the overlay (the checkout's changed files copied
  into the worktree) with each row's copy and its bit, the deleted,
  staged-deleted and
  renamed-away paths removed, the link and the submodule skipped as
  another kind, the gone path as gone since the status read and the
  submodule removal's directory as a directory at a removed path, each
  listed with its reason, the restore read back, the previous run's
  logs removed, the survivors file written and rerun through the command
  with its one mutant parsed back from it), a rerun from the survivors
  file that stops before its end, the file kept, a mutants file under
  the logs dir under another name spared by the logs' emptying, a stale
  survivors file removed when no mutant survived or was flaky, two cases
  of the
  worktree's making, each with its order (with no worktree: the add
  under `--force`, then the root read, which the fake's add always
  answers with the path, so this case cannot reach the isolation
  failure; with a worktree: the root read first, before any reset,
  where the failure is reached), a worktree directory gone from the
  disk while git still lists it: the run adds it again under `--force`,
  with no prune, then runs, a state dir reached through a link
  resolving to the worktree git names, the isolation receipt both ways
  (the worktree's own root read naming it; a state dir under the
  checkout, whose read names the checkout's root, with nothing reset,
  cleaned or run), the in-use refusal (a process running in the
  worktree, and the same through a link to the state dir, the read of
  the processes running under the worktree being canonical), every
  refusal reason at once in the file's order, a mutant's refusal and
  the in-use refusal together, the overlapping text, the mutants file
  not there (2), unreadable (6), malformed or not UTF-8 (2), one that is
  not TOML (2, its stop naming the path as the site), the unmutated run
  exiting nonzero and ending at its own limit (1), the restore read
  back in other bytes, in another kind and not at all (5), a removal
  that did not take (5, the `rm -f` next line), the suite that cannot
  start (6, its program the site and the why saying what of it failed;
  a log the tool could not open for the suite, the log the site; a stop
  after a mutant's write, with nothing written under the checkout
  root), git failing in the checkout (6, doctor next) and in the
  worktree (6), the verdicts by enumeration through each consumer, one
  item each: `mutateExit` (a WARN report exiting 0 both when a leftover
  and when a skipped path makes it WARN); `mutateVerdict` (FAIL for
  survived, flaky and untested, WARN with a leftover or a skipped path,
  OK whatever `ps` could not read); the line's marker and word; the
  verdict line's counts; the survivors file (survived and flaky carried,
  the other three not); and, the last consumer, the several-runs line
  (its count of runs that caught, a process two runs left listed once,
  the last run's unreadable count, not the largest of the runs' counts
  nor their sum); then the repeats (caught-survived-caught as flaky,
  all caught, all
  survived), the leftovers and the count of the machine's processes
  `ps` could not read on the run's line, the request count at 0, the
  exit list tied both ways, `CliTest`'s tie of the help's worktree and
  logs paths to `worktreePath` and `logsDirectory`, the example
  profile's `failed-test` value against a neutralised real failed leaf
  line (the leaf's name is the group's value), cabal's summary line, a
  passing line and a passing line whose name holds `: FAIL`, the
  executable's `-threaded` read from the `.cabal` file's executable
  stanza (the flake's file set carries the `.cabal` file and leaves
  `package.yaml` out, and the flake's hpack check keeps the `.cabal`
  file fresh against it), the text form (WARN on a skipped path or a
  leftover, OK whatever the count of processes `ps` could not read,
  the SKIP lines in aligned columns, the fold of a control, a
  half-second clock step rounded up to 1 s) and every stop line.
  `AgentSessionTools.Mutate.DecisionsTest`, named under the tree for
  the fence, covers the pure decisions: the two properties above and
  the overlapping count, the mutants file's parse (the worked example,
  each key missing, a literal multi-line string, the optional keys, a
  bad name, a name too long, a zero count, an unknown key, no table, a
  file that is not TOML) and its text parsed back with a quote, a
  backslash, a newline, a tab and a control among the texts, the
  limit's multiple and floor and the unmutated run's own limit, the
  verdict by enumeration and clause order with the three helpers over
  the outcome and verdict sums (`outcomeCaught`, `verdictFails`,
  `verdictReruns`), the outcome by one case per adjacent clause pair,
  whether a mutant's file is one the tool may mutate (a regular or
  executable file git tracks, or an untracked path in the status rows,
  `inTree`) and the pre-checks' step from its kind read on disk by
  enumeration (`sourceStep`), the pre-checks' verdict clause by clause
  and in order and its join with the read of the processes running
  under the worktree, the overlay's step by enumeration of the path's
  kind against each row and of the status letters in either column (the
  unmerged pairs git-status(1) prints with a `D`: `DU` and `UD`, which
  leave a version in the tree, judged by the disk, the file there
  copied and nothing there removed; `DD` removed), its removal step by
  enumeration of the kind at the worktree's path,
  and the restore's read-back by enumeration. The real-interpreter
  cases are `FilesTest`'s (a copy keeps the bytes and the bit and
  writes a fresh modification time, a write over an executable keeps
  the bit, a path through a linked directory resolves to its canonical
  form, the fake agreeing), `ProcessTest`'s (a bounded run of a short
  program with its exit and output, one past its limit killed with the
  grandchild it started, neither left, each wait read for its exit, a
  leader that ends on TERM while a member ignores it, KILL reaching the
  member as soon as the leader has ended, a leader that ignores TERM
  killed at the grace's end, within one bound, the limit, the grace and
  a margin summed, a wait interrupted by any exception ending the child
  and its grandchild before it reaches the caller, a stop by TERM, INT
  or HUP raised in the test suite's own process while a bounded run
  waits, caught as `SignalStop` with the group gone and the old handler
  back, a stop by TERM raised in the test suite's own process during
  the limit's grace, which sends KILL to the group, a member running in
  the grace among it, before the stop reaches the caller, the outcome
  still the stop, at once, near the limit and under the grace's end, a
  missing program) and `GitTest`'s (a worktree added detached whose own
  root read is its path, a tracked file reset, an untracked file
  cleaned, an ignored file kept, a second add at a path still there
  refused with git's `fatal:` line naming the path, its directory
  removed by hand still in
  git's porcelain list as prunable, after which the add under `--force`
  succeeds and git lists the path once, under the repository's own
  config as the commit cases run; and the three writes that answer as
  reads in the `GitRead` enumeration: `GitRead` names the worktree's
  add, reset and clean beside the reads, since a write that answers
  nothing or git's line fails as a read does, so one sum names every
  git call that fails as a read does (the stage, the commit, the merge
  and the push answer in their own sums); the case runs every
  constructor once beside
  files named `HEAD`, `MERGE_HEAD`, `CHERRY_PICK_HEAD`, `origin/main`
  and the base's sha and asserts that each answers without a failure,
  since a missing `--` makes git read a file named like a revision as
  one and fail; the case runs under `readyForTheTool`, so the machine's
  hooks reach no write). `ProfileTest`
  ties `mutateKeys` and `gateKeys` to the tables' keys and refuses a
  `failed-test` with no group (a `GroupedPattern`, whose parser refuses
  it). The wiring lines that feed `mutate` are in the wiring bullet
  below.
- The gate and ps groups: `AgentSessionTools.GateTest` and
  `AgentSessionTools.PsTest` run each command on the fakes through its
  public surface (one case per liveness, refusal and error constructor;
  the goldens of every report and of the launch record; for the gate
  commands, the help's state file tied to the function that builds its
  path, `ps` keeping none; the exits tied to each command's help list),
  plus one real run each on the suite's one thread (a supervised command
  killed by a signal; a child listed from the real `/proc`).
  `AgentSessionTools.Gate.DecisionsTest` and
  `AgentSessionTools.Ps.DecisionsTest`, named under the trees they test so
  the fences admit them, cover the pure decisions.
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
  request counts, the exit lists tied both ways, the help's state file
  tied to the function that builds its path, and the text forms.
  `AgentSessionTools.Checks.DecisionsTest`, named
  under the tree for the fence, covers the pure decisions: the class by
  enumeration of `RedClass`, the rerun decision by enumeration of
  `RerunRefusal`, the siblings, the log's tail and the poll's step.
- The watch group: `AgentSessionTools.WatchTest` runs the command on the
  fakes through its public surface over two pull requests whose state
  files from an earlier poll lie on the fake disk (so the first poll shows
  edits and head moves) and one never polled: the report and its two
  goldens (`watch.json` on the first poll, eight kinds;
  `watch-later-poll.json` on a later poll, the thread change, the close,
  the merge and the reopening: the twelve kinds across the two), the
  state file's (`watch-state.json`), the second poll reporting nothing,
  the behind item through a push and again and from a version-1 state
  file lacking its mark,
  the wait on the fake clock (woken by an approval; the bound with the
  held items, exit 4, the waits' sum; a set with nothing open ending
  after its one poll; a mixed set waiting on; a standing red not waking,
  a second red and a head move waking; a read failing for a reason that
  may pass, which is read again at the next poll, logged, its held items kept,
  never taken for a close, and ending the wait at the bound, the first of
  two failing reads in number order; a wake beside a failed read; a later
  lasting failure, the step timed from the end of the reads, the search
  read again), `--since`, the saved start the whole second before the
  start of the last poll that read the pull request, the request counts,
  the failures that end a run writing no file, the exit list tied both
  ways, the help's state file tied to the function that builds its path,
  and the text form; the
  whole group runs under the tasty timeout `groupTimeout` (the test
  `Fake`'s, shared with the checks' rerun group), since its cases may
  loop on the fake clock, which never sleeps, and a loop that never
  ended would hang the suite. The world's `activityReads` scripts what
  each successive activity read of a pull request that answers gives, the
  last repeating, so an activity can change between two polls of one run;
  the world's `callFailures` makes a read fail once. `AgentSessionTools.Watch.DecisionsTest`
  covers every clause of the news functions, one case per clause and per
  clause order, the wake rule by enumeration of `NewsEvent` under both
  rules, and the wait's step.
- The pr group: `AgentSessionTools.PullTest` runs `open`, `ready`, `body` and `files` on the
  fakes through their public surface over one checkout on a pushed branch,
  a body file on the fake disk and the held pull requests: `open` opened
  and read back (the goldens `pr-open.json`, `pr-open-dry-run.json`; the
  state file holding the read-back's body), as a draft and as a dry run,
  each refusal beside the case that passes and several at once, the
  scratch cases (a scratch file the branch adds against the merge base
  of `origin/<base>`, refused with nothing posted; with no scratch
  pattern, no added-files read; with scratch patterns and no merge base
  there, the one `NoMergeBase` refusal, with no file listed and nothing
  posted; with no merge base and no pattern, the open going ahead), GitHub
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
  the request counts, the exit lists tied both ways, the helps' state
  files tied to the functions that build their paths, the text forms. The
  write's failure classes by enumeration and the rejection codes' round
  trip through the page's spelling are
  `AgentSessionTools.GitHub.FailureTest`'s; `renderStops` over three
  stops, each stop's line in order and the next line last and once, is
  `AgentSessionTools.RenderTest`'s, as is the fetch line `pr open` and
  `scan` print alike (`fetchBaseNext`, a quote in the root and in the
  base kept whole in both). `AgentSessionTools.Pull.DecisionsTest`,
  named under the tree for the fence, covers the pure decisions: the
  normalization (with its idempotence property; the body's UTF-8 decode,
  `Text`'s `decodeUtf8Text`, is `AgentSessionTools.TextTest`'s),
  every clause of the text checks, the wrap rule's thirteen cases, the
  read-back comparison by enumeration of `ReadBackField`, and the open,
  ready and body plans clause by clause and in order (the open plan's
  scratch-file or no-merge-base refusals last, the latter naming the open's
  base, and neither with no scratch pattern).
  `AgentSessionTools.Pull.UpdateTest`, named under `Pull.` for the
  fence, runs `pr update` on the fakes through its public surface over
  one checkout whose pull request 7 has its branch in a linked worktree
  and whose remote's base moved past the merge base: the show and its
  state file (the goldens `pr-update-shown.json`, `updates-state.json`),
  the merge and the push on the next call (`pr-update.json`), the dry
  run (`pr-update-dry-run.json`: no merge, no push, no state file), an
  up-to-date branch, a dirty worktree refused, a conflict, a base or a
  `HEAD` that moved since the show shown again, the remote branch merged
  first and its files counted on both sides, a base file GitHub's update
  merge brought in never counted as changed on both sides, a remote
  head with no merge base with the base's tip, its files read from
  `HEAD`'s merge base, a side branch merged into `HEAD` listed among the
  local commits, a fast-forward to the remote branch alone up to date
  with no push, and its dry run, a dry run with the remote branch moved,
  a dry run of a diverged branch (one merge and a push), a merge
  declined with and without a merge left, a conflict after the remote
  branch's merge, a commit to push holding a term (the run's merge
  commit, the remote branch's merge commit, a local commit, two at once,
  and under `--dry-run`), the call after a hold that merged showing
  again and the call after it holding again, and a commit holding a
  term that an `origin/*` branch holds (the base's, `origin/<head>`'s,
  another branch's), which holds no push, a push refused, a resolved
  conflict shown and then pushed, no merge base, the refusals at once,
  the not-open one before the skip and the rest after it, a worktree
  whose directory is gone, every skipped state with no fetch, `pr
  update` with no `N` (the search of your open pull requests), every
  save after every pull request's step, a lone show saved and merged on
  the next call though its head part passes the text's 20,000-character
  cut (the head part and the cut: the `updates/<pr>.json` item of the
  State list in `docs/agents/cli.md`), no state file
  for a later show whose head part did not print, a failed save
  answering with the report, its verdict `FAIL` naming the save (the
  golden `pr-update-unsaved.json`), the failures before and after a
  write (a failure after the fetch alone exiting by its failure, a
  declined merge counted as no write), the request count on the fakes,
  every outcome's and error's exit by enumeration (the ties to the help,
  its exit list, its count and its state file, are `PullTest`'s, a
  top-level test module, which the `AgentSessionTools.Cli` fence of
  `.hlint.yaml` admits); the pure decisions clause by clause (the
  refusals' order, the merge states by enumeration, the fetch's
  branches, the step each pull request takes after the fetch
  (`updateStep`) and its clauses' order, a declined merge and the merges
  before it, the commits holding a term, the dry run's plan, what the
  base gained, the definitions found, a path git
  prints quoted passed over by the definitions, a rule path's two kinds,
  a directory and an exact path, the cut over several shows, the first
  head part placed whatever its size); the text forms (the order within
  a shown block, the cut of several shows, each outcome's line, the cut
  line under `--dry-run` and after a failed save, the next lines with
  `--profile`); and its stop
  lines, every refusal by enumeration.
  `AgentSessionTools.Pull.FinishTest`, named under `Pull.` beside
  `Pull.UpdateTest`, runs `pr finish` (the close-out of a merged pull
  request in this checkout) on the fakes through its public surface
  over one checkout at `/w` whose pull request 7 is merged and its
  branch in a linked worktree with a scratch file and an ignored dir:
  the whole run (the golden `pr-finish.json`: the tick first, the copy,
  the removal, the deletion, the fast-forward, the `cd` line) and its
  request count against the effects' constants, the dry run
  (`pr-finish-dry-run.json`: the tick's request, no local write but the
  fetch's refs and `FETCH_HEAD`), a tick present unchanged, a `Part of` issue with no tick line a
  `WARN`, two pull requests ticking one issue and one ticking two (the
  call log pinned); the linked worktree's four refusals at once, the main
  checkout's two at once, the other refusals one at a time with their
  next lines checked for the open one, the closed one and the Ticks ones,
  a box two pull requests
  share, an issue GitHub lacks, a head in a fork and one whose
  repository is gone, a dry run refusing alike; each proof failing or
  unreadable, the base held, diverged, at its tip whatever its worktree
  holds, held by no worktree and moved by its ref, not on the remote;
  the main checkout switched (to the base there, and to one made at
  `origin/<base>`), or, its head kept by the branch proof, its base
  moved by its ref; git declining a deletion; GitHub keeping the head
  branch; two pull requests of one run read again before the second's
  writes (a stacked one whose base the first deleted, a base the first
  checked out, one head made already by the first, one head into two
  bases read in no worktree, an integration branch whose tip the first's
  base move set, proved again, carried or kept, and the main checkout the
  first switched onto a later one's head); the failures before and after a write, a refused fetch and a
  second pull request's failure after the first's removal among them; the
  text, each outcome, and each item's fate, by enumeration over built
  reports, and every refusal's and every failure's stop line. The
  close-out's git fake (`runGitWorktreeFake` in
  `test/AgentSessionTools/Fake.hs`) logs each write (`FetchedPullRefs`,
  `RemovedWorktree`, `SwitchedBranch`, `SwitchedNewBranch`,
  `DeletedBranch`, `FastForwarded`, `MovedBranchRef`) and moves what its
  reads answer after it, from the checkout's `localBranches`,
  `lockedWorktrees`, `gitlinksIn` and `remoteObjects`, declining each
  write as git does. `AgentSessionTools.Pull.Finish.DecisionsTest`
  covers the pure decisions, one case per function, its rows in the
  order the function tries its alternatives: the `Ticks:` items, the
  `Part of` issues, the boxes, a tick's match, the ticks two pull
  requests share, the ticked line and body, the two proofs, the base's
  move and where its holder is found, `keptBy` by enumeration, each
  worktree's step, the scratch copies, the switch, the issue's write and
  its read-back, whether the base's move is due, `cdAfter`, each item's
  fate and the report's exit by enumeration. `GitTest`'s close-out cases
  run the effect's real interpreter on scratch repositories: the removal
  declined by an untracked file and taking an ignored entry, the pruning
  fetch in a single-branch clone, a base the remote deleted, the ref
  move and the fast-forward declined, a fast-forward merging into the
  branch checked out, a gitlink with no `.gitmodules` entry, every
  commit a branch is ahead by, the removal and the deletion from inside
  the removed worktree, and every operation once.
  `AgentSessionTools.ScratchFilesTest` covers the
  scratch patterns' match: a file's own name at any depth and never a
  directory's, a leading dot taken by `*` and `?`, case, the first
  pattern in order, a bracket class and a literal star, the JSON form;
  the patterns' parse rules are `ProfileTest`'s.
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
  attachment may be written and still join into one turn; not the window
  of the Words list of `AGENTS.md` (the span a read covers)), where its
  attachment pair lies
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
  - the Bash-command decoder, a line's Bash commands
    (`decodeLineCommands`, `decodeCommands` over a file): the census
    fixture's files whole (the main file's five commands in file order,
    the credential-looking one among them; the subagent file's two), the
    example fixture through it, a Bash block with a description and a
    timeout beside it, two Bash blocks of one record in order, a block
    of another name, a `Write` block holding a command, a text block, a
    user record, an assistant record without content and one whose
    content is a string, each yielding none, and the refusals that fail
    the line (a content that is neither absent, a string nor an array;
    a block that is not an object or has no `type`; a Bash block whose
    `command` is not a string);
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
- The census group: `AgentSessionTools.CensusTest` runs the two
  commands on the fakes through their public surface over two worlds.
  The notes world is a fake disk under the Build module's `notesRoot`:
  `top.sh` directly under the root; `run-a/` with a detached-launch
  script that also runs the profile's `make check`, a poll script, a
  Markdown file whose blocks are tagged `sh`, `haskell`, none, `bash`
  and `console` with one left open, a script named like the profile's
  `skip-dirs` pattern (a file is never skipped by name), a checkout
  (`repo/.git`), a snapshot directory the profile's `skip-dirs` passes
  over, a link to `run-b` and a link named like a Markdown file;
  `run-b/` with an executable `check` with no extension, a plain
  `.py`, an executable `.json`, an executable binary, a named pipe
  called `notes.sh` and a named pipe called `pipe.md`; and a `.git`
  directly under the root. The sessions world is the transcript
  fixtures laid
  out as the harness lays them out: the census session's jsonl
  (`census-session.jsonl`, written from real files as the example
  session was, the derivation in `CensusTest`'s header: a typed turn, a
  `git status`, a multi-line Bash command past 400 characters whose
  `setsid nohup` line comes last, a command carrying a token variable
  with a neutral value, a `Read` and a `Write` tool use, a `for` loop
  and an `ls` under the notes root) and its one subagent jsonl (a `git
  status` and a `make check`) beside the example session's, another
  session under a directory sorted before theirs, a non-jsonl under a
  project dir, a directory named like a jsonl under a project dir, a
  stray file directly under the projects dir, a link to a project dir
  beside it, and the entries that take `PathKind` through
  `everySessionFile` at both levels: an executable jsonl under a
  project dir (read), a link named like a jsonl and a named pipe under
  a project dir, and an executable file and a named pipe directly under
  the projects dir (each passed over). Its cases:
  - `scripts` over the notes world by hand (the rows in walk order, the
    counts per class and per run dir, the golden `census-scripts.json`);
    under a named `DIR`, with and without a trailing slash; without a
    `[census]` table (the generic rows alone, no `Project` row, the
    snapshot walked, the verdict opening `WARN`); `DirNotFound` for
    nothing, a file, a link, a link with a trailing slash and a link
    with a trailing `/.` (exit 2); a profile row named like a generic
    row or `notes-root` (`ProcedureNamesTaken`, exit 2, every taken
    name named, one stop line each); `RootUnreadable` for the profile's
    root, a `DIR` whose kind read is refused, an entry under the root
    whose kind read is refused and a file under the root that cannot be
    read (exit 6); what the walk never lists (`.git`, a checkout, a
    link, a link named like a Markdown file, a skipped name, a binary, a
    never-script name, a named pipe, a named pipe named like a Markdown
    file); a script gone between the listing and its read, left out; a
    script with CRLF line ends classed as its LF twin is;
  - `commands` by id (the rows by hand, the golden
    `census-commands.json`), a detached launch past the 400th character
    of a multi-line command counted, by path, the commands' sources in
    order (the session jsonl's, then the subagents'), with no `SESSION`
    (every session beneath the projects dir; a stray file, a non-jsonl,
    a linked project dir, a directory named like a jsonl and the
    other-kind entries passed over; an empty jsonl passed over and
    counted in `emptyFiles`, at one and at two such files; a row three
    sessions typed counted once per session, by its own id), the same
    session named twice read once, two files of one id named by id and
    by path read as two sessions (the dedupe keys on the file), the
    credential drop, without a `[census]` table (no `Project` row,
    `WARN`), a profile row named like a generic row (2), a session not
    found (2), a `SESSION` named that is empty (`NoRecord`, 6), an empty
    subagent jsonl stopping the bare run (6), a projects dir not there
    (6), a directory beneath it that cannot be listed or an entry at
    either level whose kind cannot be read (6, that path named), a line
    that does not decode (6, the line named), the errors' exits by
    enumeration, `TableProblem`'s among them;
  - the exit lists tied both ways, the request counts pinned at 0, the
    text forms with and without the profile's table (an empty hint's
    `(none)`; the commands verdict's empty-file clause at one and at two
    files), and the stop lines.

  `AgentSessionTools.Census.DecisionsTest`, named under `Census.` so the
  Internal-module fence admits its imports, covers the pure decisions:
  the generic rows (the 40 pinned verbatim: name, class, covering
  command and pattern source, 9 GitHub then 31 shell; reading each
  source compiles it; that none names a private thing is `scan`'s check
  at the push, never a word list in the tree), the table with and
  without a profile and a profile row named as a generic row or
  `notes-root` refused, the notes-root row matching its path literally,
  the rows' class and cover by enumeration of `GenericClass` and the
  profile's source, every class through `classOf` by enumeration and
  the clauses' order, the multi-label match, the rewritten newline
  alternative (`\n *` as `^ *`, since regex-tdfa reads a written `\n`
  as `n`) and a negated class stopping at a newline, the credential
  filter over its seven words in any case and over the command's text
  alone, the ranking with its tie-break and the zero rows, the samples'
  rule, a script by name and kind by enumeration of `PathKind`, a
  `DIR`'s root through `dirRoot` by enumeration of `PathKind`, the two
  hint rules (a carriage return ending the line dropped, trailing
  blanks kept), the fenced blocks under the code-fence rule (a tilde
  code fence, a longer closing code fence, an indent, a tab in the
  indent, a tab ending the tag, an open block dropped, CRLF and CR-only
  line ends, the info string trimmed and each mark opening a fence),
  the one line-end splitter over its three endings, which blocks
  count, the run dir, the counts per class and per run dir with a tie,
  the walk's name rules and the checkout rule with the root's
  exemption.
- The commit group: `AgentSessionTools.CommitTest` runs the command on
  the fakes through its public surface over one checkout (a path
  modified in the work tree, one staged that the run does not name, one
  untracked, one tracked with no change, a message file at the root, and
  the commit it reads back): committed (the golden `commit.json`, the
  stage and the commit asked for with the message file's absolute path
  and the paths from the root), a tracked path alone with no stage, from
  a subdirectory (`./` and `../` among the paths), nothing to commit
  (`commit-nothing.json`), an unchanged path beside a changed one, a
  path with a status row whose file on disk is the same as in `HEAD`
  (`MM`, `AD`), listed still staged, both halves of a staged rename in
  one call, a submodule committed though it is a directory, a tracked
  directory replaced by a file (the file and the removed file named, and
  the file alone, the removal read back as planned), a tracked file
  replaced by a directory (the new file alone, the old file's removal
  read back as planned), a file moved into a directory at its old path
  (`R  f -> f/y`, the new path alone), a directory's one file moved to
  the directory's name (`R  d/x -> d`, the new path alone), a rename
  beside a new file named under its old path (`R  a -> b`, `?? a/y`),
  and a rename's new path and an intent-to-add path under a removed
  file's path (`R  a -> f/y` and ` A f/y`, each beside `D  f`), each
  read back as planned;
  the fake's read of the paths that differ from `HEAD` listing no
  untracked and no unchanged path; each refusal beside the case that
  passes and several at once, with no write made (an ignored file after
  `git rm --cached`, a nested repository named with its slash, a tracked
  directory, a named tracked file that is now a directory, a path under
  a file, a rename in the work-tree column, the rename stop's other
  half from a subdirectory, and half a rename named by its old path or
  beside a removal or an unchanged path, each exiting 3, among them);
  the read-back differing (`commit-differs.json`), a committed path
  staged again and a path a hook staged into the commit among it; git
  declining the commit (`commit-not-committed.json`), and git declining
  the stage (`commit-stage-declined.json`); the errors (git that could
  not run at either write, a named path's kind unread and
  `CommitUnreadBack` among them) by enumeration through
  `commitErrorExit`; the request count at 0; the exit list tied both
  ways; the text forms, the nothing-to-commit `WARN` line among them.
  `AgentSessionTools.Commit.DecisionsTest`, named under `Commit.` for
  the fence, covers the plan clause by clause and in order (the
  displacement by every changed path on disk whatever its row, a
  submodule's among them, a removal displacing nothing; the plan's
  unborn-`HEAD` clause too, which `CommitTest` cannot reach, its fake's
  `HEAD` never being unborn, so this test alone covers the plan's
  clause, where `GitTest`'s unborn-branch case covers git's real read),
  a path placed under the root and typed from the working
  directory, the message file's path, the paths still staged and those
  left out of the commit, the read-back's differences by enumeration of
  `CommitDifference`, and the subject; the still-staged rule by
  enumeration of `StatusLetter` is `AgentSessionTools.GitTest`'s, beside
  the status rows' parse. The reads and writes against real git are
  `AgentSessionTools.GitTest`'s commit cases (the scratch repositories
  paragraph above; among them the rows and commits of a file moved into
  a directory at its old path and of an intent-to-add path under a
  removed file's path), the stop lines `AgentSessionTools.RenderTest`'s.
- The scan group: `AgentSessionTools.ScanTest` runs the command on the
  fakes through its public surface and on scratch repositories (the
  Scratch repositories paragraph above: the `--depth 1` clone with no
  merge base): the hits in files, in commit messages and in the lines
  commits added, the two terms built into the tool, the union of every
  profile's terms, the scan with no merge base, the allow entries, the
  scratch files the branch adds, the request count pinned at 0, the exit
  list tied both ways, the kinds skipped and counted (a binary file, a
  symbolic link, a submodule), the exit-6 error for a directory that is
  no checkout, and the goldens (`scan.json`, `scan-allowed.json`,
  `scan-no-merge-base.json` and `scan-no-merge-base-head.json`). Beside
  `ScanTest`, `AgentSessionTools.RenderTest` (the scan report's lines
  and the fetch line), `AgentSessionTools.GitTest` (`defaultBaseRef`),
  `AgentSessionTools.ProfileTest` (the allow entries' and the scratch
  patterns' parse) and `AgentSessionTools.PrivateTest` (the two terms,
  each against an independent spelling) cover scan's parts; the six
  wiring lines that feed `scan`, and the seven runs by hand that check
  them, are in the wiring bullet below.
- The page group: `AgentSessionTools.PageTest` runs `page` on the fakes
  over a fake disk holding a short page under a data directory: the
  report and its golden (`page.json`), the text form equal to the file's
  text, the three refusals (exit 3: a command with no page, its stop
  line naming the commands with one and the command's own help next; a
  group with no page, its stop line saying the group's help lists its
  commands, each with its own help, that help next; a word that is no
  top-level command, a leaf's word among them, with the program's help
  next), every reason through its stop line by enumeration, every
  refusal's next command parsed as a command line of the program, the
  program's listing (`programListing`) tied to the one its help shows, a
  page missing from the data directory
  (exit 6, its path the stop line's site), the request count at 0 and
  the exit list tied both ways; and one real read, the shipped page
  through cabal's data directory and the real `Files` interpreter.
  `AgentSessionTools.Page.DecisionsTest`, named under `Page.` for the
  fence, covers the table (`Page.Internal.Table`): every word of
  `pageTable` to its page through `page`, `pageFor` clause by clause
  and in order, the table against the tree (every page it names is a
  file under `docs/use/`, a page on `pagesNotYetLanded` passing while
  missing and failing once it lands; every file there a command's page;
  every `UsePage` in the table; every word of it a top-level command),
  every section a help names (in its page line or in a flag entry) a
  `## ` heading of the page its page line names, and that page the one
  `pageTable` gives the line's word; and every help whose command has a
  page naming it, but those on `pagelessHelps` and a help that opens
  `Internal:` (`gate run`), each with its positive control. The wiring lines that feed `page` are in the wiring bullet
  below.
- The diagram group: `AgentSessionTools.DiagramTest` runs `diagram
  render` on the fakes through its public surface over a fake disk
  holding a source and, where a case needs it, the image the renderer
  "wrote" (the fake's program run writes no file, so a case puts the
  image's bytes on the fake disk before the run, and the absent and the
  empty cases do not), the renderer's argv scripted in the world's
  `programs`: the render with the profile's init line prepended (the
  report and its golden, `diagram-render.json`; the prepared source's
  and the settings file's bytes read from the fake disk; the one program
  run with its argv, read from the fake's call log; the default image
  path; the text form), a source whose first non-blank line is an init
  line (nothing prepended), a front matter holding `title:` alone (the
  profile's line after its closing line) and one holding `config:`
  (nothing added), two sources of one file name in two directories and
  two whose paths differ only by `-` against `/` (working files of their
  own), a source whose file name passes the bound (the file name kept
  before the digest while the longest working file's name with the
  `.new` suffix is within the file system's 255 bytes: 203 bytes of file
  name, the `Diagram.DecisionsTest` list below; past it, keyed by the
  digest alone, every name within the limit) and a source reached
  through a link (its working files keyed by its canonical path), `-o
  OUT` (the image written and read back there), then an OUT that is
  SRC's own path, an absolute OUT naming a relative SRC's file, an OUT
  spelled with `..`, an OUT that is a symbolic link to SRC, an OUT of
  `-` and a source whose name ends in `.png`, with no `-o`, its default
  OUT being its own path, each refused before any write (3), the
  refusal's stop line and its next line (the call without `-o`, with
  `--profile NAME` under a profile the call named, none for the `.png`
  source), the renderer exiting nonzero with a 25-line stderr (the
  golden `diagram-render-failed.json`, the 20-line tail, exit 1, the
  WARN line right after the FAIL verdict, the text form's fold of an
  escape in a tail line), the image absent and empty (5, the stop
  naming the two working files' paths), the source not there (2) and
  unreadable (6), a canonical path the disk will not read, SRC's and
  OUT's (6, through the world's `canonicalRefused`), the renderer not
  found and not started (6, the stop's what, its site the renderer's
  program, its why), a working file's write refused (6, through the
  world's `writeRefused`), every error's exit, every outcome's exit,
  and, by enumeration through the text form, each `InitLine`
  constructor: only `FromProfile` adds the WARN line, on a render and on
  a renderer's failure; the request count at 0 (no GitHub call in the
  fake's log), the exit list tied both ways and every error's and every
  refusal's stop line. `AgentSessionTools.Diagram.DecisionsTest`, named
  under `Diagram.` for the fence, covers `Diagram.Internal.Prepare`:
  where the init line comes from, clause by clause (a leading empty line
  skipped, a leading line of blanks skipped, the line's leading blanks
  dropped, the prefix, a CRLF line end, only the first non-blank line
  read, a line starting `%%{ init:` with a space, a source with no
  non-blank line, an empty source, a byte that is not UTF-8), front
  matter (a block holding `config:` at column zero, with blanks around
  its fence lines; a `title:` alone, an indented `config:` and one
  nested under another key, a block with no closing line, a
  `configuration:` key, a `config:` line past the block and four
  dashes, each no style) and a byte-order mark, the prepared bytes (a
  byte-order mark dropped under the profile's line before the source;
  the directive after a front matter's closing line: a title alone,
  blank lines first, CRLF, a closing line with no line end, a byte-order
  mark kept, a byte that is not UTF-8; and before a block with no
  closing line), the refusals (an OUT of `-` before any read; an OUT
  whose canonical path is SRC's, in any spelling, after), the image's
  path (an extension replaced, one added) and whether a refusal has a
  next command, the call without `-o` (`defaultOutputRerun`), the
  working files' key (the digest `printf %s /w/docs/flow.mmd | md5sum`
  prints, two sources of one name in two directories apart, two paths
  differing only by `-` against `/` apart, the file name kept up to 203
  bytes, 255 less `-`, the 32-character digest, `.puppeteer.json` and
  `.new`, and dropped past it, counted in bytes) and their paths (the prepared source
  ending `.mmd`), the settings file's text (the golden
  `diagram-puppeteer.json`: the file puppeteer reads is a wire shape),
  the renderer's argv, the read-back at zero bytes and above, and the
  stderr's tail (over 20 lines, exactly 20, fewer, an empty stderr, the
  three line ends). `ProfileTest` ties `diagramKeys` to the table's keys,
  pins the optional renderer's default, `defaultRenderer`, `mmdc` with
  no argument, and refuses an `init` that is no init directive;
  `CliTest` ties the render help's scratch dir to `scratchDirectory`,
  the group help's working files to `preparedSourcePath` and
  `settingsFilePath`, and the helps' renderer word to `defaultRenderer`;
  `Census.DecisionsTest` pins the row `mermaid-render` with its cover,
  `diagram render`; `TextTest` holds `lastLines`, which the gate's log
  tail, `checks classify`'s log tail and the renderer's stderr tail
  share. The wiring lines that feed `diagram render` are in the wiring
  bullet below.
- The doctor group: `AgentSessionTools.DoctorTest` runs the command on
  the fakes through its public surface: every check's three outcomes in
  the checks' order, the one request counted against the fake's program
  runs, the token read through the fake gh, the exits the reports produce
  tied to the one exit list, the goldens (`doctor.json`,
  `doctor-gate-refused.json` and `doctor-no-gate-table.json`), the
  enumerations (every check, `[minBound .. maxBound]`, as the report's
  lines; every file problem through each dir line's next command), the
  timing helper on the fake clock, and the cost of every line doctor
  times on a clock that steps; the two wiring lines that feed `doctor`,
  and their live run, are in the wiring bullet below.
- The wiring (`Console.*`) is outside the suite's reach: `test/Main.hs`
  imports no wiring module (`ModuleRulesTest` checks it, since the hlint
  fence admits any module named `Main`), so a line the wiring alone holds
  is a coverage gap no test closes. Six such lines feed the pr commands
  that post through GitHub's API,
  each the wiring's call of a function the suite tests unless it says
  otherwise: the terms the pre-checks scan with (`terms = scanTerms
  setting.profiles` in `located` in `Console.AgentSessionTools.Setup`,
  carried by `Located`; `scanTerms` itself is tested in `ScanTest`);
  the scratch patterns `pr open` checks the branch's added files
  against, the profile in use's alone (`scratch = scratchPatterns
  entry` in `located`, carried by `Located`; `scratchPatterns` is
  itself wiring, with no test, its receipt the live run below, while
  the check over a ready list of patterns is `PullTest`'s and
  `Pull.DecisionsTest`'s); the checkout root handed to the open's stop
  builder for its next lines (`setting.here.root` in
  `Console.AgentSessionTools.Command.Pull`; `RenderTest` passes its
  own root); the write mode's choice
  of interpreter (`runPullWritesFor mode client` and `runRunWritesFor
  mode client` in `Console.AgentSessionTools.Stack`, a library function
  per write effect of these commands, each with a parity case); `pr open`'s base default
  (`baseRequired` in `Console.AgentSessionTools.Setup` calling
  `openBase`, whose three-row case is in `PullTest`); and the stops'
  printing (`orStops` in `Console.AgentSessionTools.Finish` calling
  `renderStops`). The receipt is the live run the close takes each time,
  one run per link: under a sandbox profile whose `[private] terms`
  holds a term, a body carrying it is refused; a `--dry-run` posts
  nothing; `pr open --dry-run --json` with no `--base` under a profile
  with `default-base` carries that base in the request's body, and with
  neither the usage error names `--base`; a body refused on two
  pre-checks prints both stops, then one next line; and `pr open
  --dry-run` from a branch adding a file the profile in use's
  `[scratch]` table names stops with the scratch-file line and the `git -C
  ... rm --cached` next line, while a pattern only another profile
  lists stops nothing; and the same refusing dry run started from a
  subdirectory of the checkout prints a next line whose `-C` names the
  checkout root, not the subdirectory. Four more feed `pr update`: the
  profile in use's `[repository] rule-paths` and `definitions`, every
  profile's terms and the checkout root handed to the command
  (`updateInput` in `Console.AgentSessionTools.PullInput`); the mode
  handed to `runGitHubFor` in `Console.AgentSessionTools.Stack`, which
  installs `runGitPushFor`'s interpreter (that function itself is
  `GitTest`'s case); `--profile` handed to the renderer and the stops;
  and the stops' printing (`orStop` with `pullUpdateStop`, `orStops`
  with `pullUpdateRefusalStops`, a failed save's report printed before
  them by `reportOfError`). Their live
  runs at the close, as `Pull.UpdateTest`'s coverage-gap note lists
  them: `pr update N` under a profile with the two keys, on a pull
  request behind its base, prints a show naming the profile's rule files
  and definitions, and without them it says neither check ran; `pr update
  N --dry-run` after a show reports the merge and the push and leaves the
  remote branch where it was; a run refused on two pre-checks prints two
  stop lines; and a show under `--profile P` names `--profile P` in its
  next line. Six more feed `pr finish`, the same way: the in-use
  profile's scratch patterns, the working directory (`directory = cwd`
  in `located`, carried by `Located`) and the profile's state root as
  read (`stateRoot` in `located`), handed in `finishInput` in
  `Console.AgentSessionTools.PullInput`, which `Pull.FinishTest` passes
  itself; `--profile` handed to the stops; the stops' printing (`orStop`
  with `pullFinishStop`, `orStops` with `pullFinishRefusalStops`); and
  the mode handed to `runGitHubFor` in `Console.AgentSessionTools.Stack`,
  which installs the issue write's interpreter (`runIssueWritesFor`) and
  decides whether the local writes run. Their live runs at the close,
  with the built binary on a scratch repository, as `Pull.FinishTest`'s
  coverage-gap note lists them: an untracked file only another profile's
  patterns name refusing; the `cd` line printed when the tool runs
  inside the worktree it removes; a finish from inside the worktree with
  a scratch file putting its copy under the main checkout's
  `finished/<pr>/`; a refusal under `--profile P` whose next line names
  it; two refusals printing two stop lines; a `--dry-run` writing nothing
  local; and a merged pull request finished by the built binary, its
  branch proof read from the pull ref. Two more feed the
  transcript commands, the same way: the `[transcript]` table's
  requirement (`transcriptTableRequired` in
  `Console.AgentSessionTools.Setup`, `tableRequired` over
  `transcriptKeys`) in
  `Console.AgentSessionTools.Command.Transcript`'s `runUsage` and
  `runTurns`; and the transcript stops' printing (`transcriptStop`
  called with the profile's projects dir, through `orStop`, as the pr
  stops above). Their live runs at
  the close, as the test home's coverage-gap note lists them: under a
  profile with no `[transcript]` table, each command stops naming
  `projects-dir, prices`; an id no directory beneath the projects dir
  holds stops naming the dir searched; and a projects dir that is not
  there stops with exit 6. Six more feed `scan`, the same way, in
  `Console.AgentSessionTools.Command.Doctor`'s `runScan`:
  - the checkout root: `root = checkout.root`, which the fetch next
    line's `-C` names; `ScanTest` passes its own root;
  - the base: the `default-base` of the profile in use (the one
    `--profile` names, else the one whose `[repository] origin`
    matches the checkout's origin), handed to `scan`, which builds the
    ref with `defaultBaseRef` (tested in `GitTest`) and, with no merge
    base, the fetch from the branch (`ScanTest`);
  - the terms: `scanTerms setting.profiles`; `scanTerms` is tested in
    `ScanTest`;
  - the allow entries of the profile in use alone, though the terms are
    every profile's: `allow = maybe [] (.allow) $ (.profile.private)
    =<< profileInUse setting`, handed to `scan`; there are none when no
    profile is in use, or when it has no `[private]` table; its allow
    cases are `ScanTest`'s;
  - the scratch patterns of the profile in use alone: `scratch = maybe
    [] scratchPatterns $ profileInUse setting`; none when no profile is
    in use or it has no `[scratch]` table; `scratchPatterns` is itself
    wiring, and the scan's cases over a ready list of patterns are
    `ScanTest`'s;
  - the stops' printing: `orStops` calling `scanStops`, whose lines are
    `RenderTest`'s.

  Seven runs by hand against real checkouts check them, as `ScanTest`'s
  coverage-gap note lists them. The first checks that the tree itself
  is clean; the second and third check the terms and the allow entries,
  since each needs the term found; the fourth checks the stops'
  printing; the fifth checks the base; the sixth checks the scratch
  patterns' line; the seventh checks the root:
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
    commits since that branch;
  - a scratch checkout whose branch adds `msg2.txt`: under a profile in
    use whose `[scratch]` table names `msg*.txt` the scan fails with
    one `scratch` line, and it passes when only another profile on the
    machine names the pattern;
  - from a subdirectory of a clone with no merge base, under a profile
    with a `default-base`: the next line's `-C` names the checkout root,
    not the subdirectory.

  Four more feed the census commands, the same way, in
  `Console.AgentSessionTools.Command.Census`: the `[census]` table's
  requirement when `scripts` names no `DIR` (`censusTableRequired` in
  `Console.AgentSessionTools.Setup`, `tableRequired` over `censusKeys`)
  in `runScripts`; the `[transcript]` table's requirement
  (`transcriptTableRequired`) in `runCommands`; the `[census]` table
  handed to both commands (`census = here.entry.profile.census`), which
  decides whether the profile's rows join the walk under a named `DIR`
  and join the commands' table; and the stops' printing (`scriptsStops`
  and `commandsStops`, handed the profile's file by `profileFile`,
  through `orStops`). Their live runs at the close, as `CensusTest`'s
  coverage-gap note lists them: under a profile with no `[census]`
  table, `census scripts` with no `DIR` stops naming `notes-root,
  procedures, skip-dirs`, and `census scripts DIR` runs with no
  `Project` row; under a profile with a `[census]` row, `census scripts
  DIR` shows `Project` rows; under a profile with no `[transcript]`
  table, `census commands` stops naming `projects-dir, prices`; under a
  profile whose `[census.procedures]` holds a row named `git-push`, each
  command stops with one line naming `<profiles dir>/<profile>.toml` as
  the file to edit.

  Two more feed `doctor`, the same way, in
  `Console.AgentSessionTools.Command.Doctor`'s `runDoctor`: the state dir
  from the profile's name and the checkout root (`stateDir <- liftIO $
  stateDirectory entry.name checkout.root`; `stateDirectory` is tested in
  `StateTest`), and the checkout root handed in `ProfileFound` (`root =
  checkout.root`), from which `doctor` resolves the gate log dir
  (`logDirectory` is tested in `GateTest`, the resolution in
  `DoctorTest`). A wiring that handed the working directory instead would
  pass the suite; a doctor run from a subdirectory `sub` of the checkout
  would then print `<checkout-key>-sub` where `gate launch` writes under
  `<checkout-key>`. Their live run, made by hand at the close of the
  change that added them, as `DoctorTest`'s coverage-gap note lists it:
  from a subdirectory of a checkout, doctor's `state dir writable` note
  is the dir that holds the `gates/` dir where `gate launch` keeps its
  record, and its `gate log dir writable` note is the
  dir of the log path `gate launch` prints.

  Four more feed `commit`, the same way, in
  `Console.AgentSessionTools.Command.Commit`'s `runCommit`: the terms,
  every profile's (`terms = scanTerms profiles`; `scanTerms` is tested
  in `ScanTest`); the checkout root and the working directory handed in
  `CommitInput` (`root`, from `checkoutRoot` alone with no origin read,
  and `directory = cwd`), which `CommitTest` passes itself; the run with
  no profile in use (`everyProfile` in `Console.AgentSessionTools.Setup`,
  every profile read and none required, while a `--profile NAME` naming
  no profile file stops the run, exit 2); and the stops' printing
  (`orStop` and `orStops` calling `commitStop` and `commitRefusalStops`,
  whose lines are `RenderTest`'s). Their live runs at the close, as
  `CommitTest`'s coverage-gap note lists them: a message holding a term
  of a profile not in use refused; a path named from a subdirectory
  committed under its path from the root; a run in a checkout no profile
  names, and in one with no `origin` remote, committing; `commit
  --profile nope ...` stopping with `no profile named nope`, exit 2; two
  refusals printing two stop lines.

  Five more feed `mutate`, the same way, in
  `Console.AgentSessionTools.Command.Mutate`'s `runMutate` and around
  it: the `[mutate]` and `[gate]` tables' requirement (`tableRequired`
  over `mutateKeys` and `gateKeys`, the key lists `ProfileTest` reads);
  the gate log dir (`logDirectory`, tested in `GateTest`) and the state
  dir handed in `MutateInput`, which `MutateTest` passes itself; the
  checkout root (`here.root` from `located`); the stops' printing
  (`orStop` and `orStops` with `mutateStop` and `mutateRefusalStops`,
  whose lines are `MutateTest`'s); and the catch of a signal stop around
  the dispatch (`dyingBySignalStop` in `Console.AgentSessionTools.Finish`,
  with `dieBySignal`: the default disposition restored, the signal
  raised to the tool's own process, and a bug trap after the raise),
  which no case reaches, since the raise ends the process that makes
  it; its receipt is the built binary's signal run below. Their live
  runs at the close, as `MutateTest`'s coverage-gap note lists them: a
  profile without `[mutate]` stopping with the table and its keys; a
  run from a subdirectory of the checkout; a run of this repository's
  own suite under one mutant, whose unmutated time the close records;
  and two runs this repository's test suite cannot make, through the
  built binary: a mutant whose suite outlives its limit and ignores
  TERM (a leader of `trap '' TERM; sleep 40` under a limit of 3 s),
  ended by KILL at the grace's end under the threaded runtime, timed
  out near 8 s (`MutateTest`'s `-threaded` case, the mutate group
  above, reads the option, not the runtime's behaviour),
  and a stop of the tool by a signal while a mutant's suite runs, the
  group ended and the tool dead by the signal, the shell showing 128
  plus the signal (the receipt of the catch and the dying).

  Three more feed `page`, the same way, in
  `Console.AgentSessionTools.Command.Page`'s `runPage`: the data
  directory (`getDataDir`, which an installed binary resolves to its
  install's data directory; a test run's: the suite paragraph above); the
  program's listing (`programListing`, which `PageTest` passes itself);
  and the stops' printing (`orStop`
  with `pageStop` and `pageRefusalStop`, whose lines are `PageTest`'s).
  Their live runs at the close, as `PageTest`'s coverage-gap note lists
  them: `nix build`, then `result/bin/agent-session-tools page watch`
  printing the page, and `page nope` stopping with `agent-session-tools
  --help` next.

  Three more feed `diagram render`, the same way, in
  `Console.AgentSessionTools.Command.Diagram`'s `runRender`: the
  `[diagram]` table's requirement (`diagramTableRequired` in
  `Console.AgentSessionTools.Setup`, `tableRequired` over
  `diagramKeys`); the state dir handed in `RenderInput` (`here.stateDir`
  from `located`), which `DiagramTest` passes itself; and the stops'
  printing (`orStop` with `diagramStop`, handed the renderer's program
  from the profile's `[diagram]` table and the scratch dir that
  `scratchDirectory` builds from that state dir, and `orStop` with
  `diagramRefusalStop`, handed the profile the call named, whose lines
  are `DiagramTest`'s). Their live runs at the close, as
  `DiagramTest`'s coverage-gap note lists them, each with what it shows
  and where it is recorded (the close comment's time table, and the
  entry's doubts where a run settles one): under a profile with no
  `[diagram]` table the stop names `renderer, init, puppeteer`, every
  key of the table, the optional `renderer` among them, since
  `tableRequired` lists what the table holds (the group's help says
  which is optional); a render of a two-node graph through the
  profile's renderer writes OUT and prints its size, which shows
  whether the renderer's browser starts under the settings file's
  `headless` value (`new` in the example profile): the render's `OK` or
  `FAIL`; a source with a syntax error exits 1 with the tail; a
  Markdown file, which shows how the renderer reads Markdown text as one
  definition: `FAIL` with the tail, no image; a source whose front
  matter holds `title:` alone, which shows the directive after its
  front matter rendering: `OK` and the image; a refusal under
  `--profile NAME` (an OUT of `-`), whose next line carries `--profile
  NAME`; and a render under a profile whose renderer names a program not
  installed, whose stop names that program as its site.
- `ModuleRulesTest`: the module rules over the real tree, and over decoys
  that break each one (a Main too long or importing a command; a suite Main
  importing a wiring module; an Internal module with no fence; a module
  with no header haddock, or one opening on an empty line; a command
  wiring module (the command wiring modules: every
  `Console.AgentSessionTools.Command.*` module, one per command group or
  lone command) and a module past their
  limits; fan-in past its limit; a line past the
  length limit; command words and flags past their budgets). The limits are
  named constants, each with its reason and its source: the measure it was
  set from or kept at, or, for the line length, the writing law's maximum.
- `AgentSessionTools.ExitTest`: the seven exits through `exitCode`, by
  enumeration. Each command's exit list (`doctorExitHelp`, `scanExitHelp`,
  the six gate lists, `psExitHelp`, `threadsExitHelp`, the three checks
  lists, `watchExitHelp`, the six pr lists, `usageExitHelp`,
  `turnsExitHelp`, `scriptsExitHelp`, `commandsExitHelp`,
  `commitExitHelp`, `mutateExitHelp`, `pageExitHelp` and
  `renderExitHelp`, in the
  command's spec module, or in its group's counts module, which the spec
  module re-exports: the pr lists in `Cli.Internal.PullCounts`) is tied
  by tests to the help it prints and to
  the exits the command's reports produce.
