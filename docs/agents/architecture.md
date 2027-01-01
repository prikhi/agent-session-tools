# Architecture: the three layers, the module rules and the map (read AGENTS.md first)

## The three layers

The same three layers at every level (the program, a command, a module):

1. Wiring (`Console.*`, the library's wiring modules; `app/Main.hs` calls
   them): call the parser, load the profile and the token, wire the
   interpreters once, print, exit. No decisions.
2. Commands over effects (`AgentSessionTools.<Command>`: `Doctor` (which
   prints and probes the gate log dir `Gate`'s `logDirectory` builds),
   `Scan`, `Gate`, `Ps`, `Threads`, `Checks`, `Watch`, the `Pull` group
   (`Pull.Open`, `Pull.Ready`, `Pull.Body`, `Pull.Files`, `Pull.Update`,
   `Pull.Finish`; `Pull.Update` over the GitHub reads, `Git`, `GitPush`
   and `Files`, the one command that writes the remote through git: a
   fetch and a merge through `Git`, a push through `GitPush`, the push's
   posting effect; `Pull.Finish` (each pull request's local writes, with
   the read again just before them, in `Pull.Finish.LocalWrites`) over
   the GitHub reads, the issue write,
   `Git`, `GitWorktree` and `Files`, the one command that removes a
   worktree and a branch: a merged pull request's close-out (what `pr
   finish` does for it in this checkout), its pruning fetch, the
   worktree's removal, the main checkout's switch, the branch's deletion
   and the base's move through `GitWorktree`, its scratch files' copies
   and removals through `Files`, its ticks through `IssueWrites`, the
   issue write's posting effect),
   `Transcript`
   (its two commands, `usage` and `turns`, over `Files` alone), the
   `Census` group (`Census.Scripts`, `Census.Commands`, over `Files`
   alone, the second through `Transcript`'s `sessionCommands`),
   `Commit` (over `Git` and `Files` alone, the one command that commits
   chosen paths through `Git`), `Mutate` (over `Git`, `Process`,
   `Files` and `Clock`, calling the `ps` command's function for the
   processes under its worktree: the one command that runs the suite,
   in a detached worktree of the checkout under the state dir, never in
   the checkout, each mutant's run bounded by a limit, a mutant being
   one planned edit of one file), `Page` (over `Files` alone, the
   `docs/use/` page of a command read from the tool's data directory)
   and `Diagram` (`diagram render SRC [-o OUT]`, over `Files` and
   `Process`: a call whose image path, OUT, is `-` refused before any
   read, and one whose OUT resolves to the source's own path, SRC,
   refused after the tool reads SRC and the canonical paths of SRC and
   OUT, and before any write; the source is read; the two working files
   (the prepared source and the settings file, the profile's `[diagram]
   puppeteer` settings written as the JSON file the renderer reads
   through `-p`) are written under the state dir, each keyed by a digest
   of SRC's canonical path, the file name of that path before it where
   the name fits; the profile's renderer is run on them as an argv, and
   the image read back)
   today; the
   design's remaining groups when their tickets land): gather facts
   through the effects, decide with a pure function over the typed facts
   (a plan or a verdict), carry the plan out through effects, return a
   typed report. A command group's reads that its commands share, or that
   one command's module splits out by topic for its size, made through the
   effects and deciding nothing (`Gate.Internal.Read`,
   `Checks.Internal.Read` and `Pull.Internal.Read`, shared;
   `Pull.Internal.ReadGained`, `pr update`'s read of what the base
   gained, split out of `Pull.Update`), sit in this layer under the
   group's Internal tree, imported by the group's modules only.
   `Gate.Internal.Read` also holds, beside its reads, the pure functions
   that build the gate's paths: the paths are what its reads take, so the
   builders sit with the reads they serve, as the entry "`Gate`,
   `Gate.Types` and `Render` split by topic at the size limit" in
   `docs/agents/decisions.md` placed them. `Pull.Internal.Read` also
   holds, beside its reads, the one write two `pr` commands share, the
   body saved verbatim (`saveBody`, for `pr open` and `pr body`), and a
   pure function, the facts a write prints (`writtenPull`, for those two
   and `pr ready`). Both run after a write's read-back, which the
   module's own `readBackAgainst` makes, and neither decides anything,
   so they sit with the reads they follow.
3. Pure decisions, in modules named for what they decide. The layer's
   module trees (the public pure modules are named in the next list, each
   with why it is public):
   - `<Command>.Internal.*`, apart from the read modules layer 2 names:
     the command's own decisions, imported by the command's modules only;
   - the pure `GitHub.Internal.Http.*` submodules, `Paging`, `RateLimit`,
     `Retry`, `Spacing`, `Status`, `Transport` and `Types`, apart from
     `Http` and `Http.Request`, which run IO (the request core:
     `fetchWith`, `waitTurn`, `send`, `sendBare`);
   - `Git.Internal.Output`, `Git.Internal.Status` (the status rows and
     their letters), `Git.Internal.Diff` (a diff's hunks and their added
     lines), `Git.Internal.Answer` (what git answered a write, a push's
     `--porcelain` line among it) and `Git.Internal.Arguments` (the
     longer argument lists of the git interpreter's reads and writes, the
     fetch among the writes, and the close-out fetch's refspecs, each with
     its reason);
   - the wire decoders, `<Command>.Render` composed by `Render`, and
     `Exit`.

   What each decides, module by module where the module is named:
   - `GitHub.Checks`'s `bucketOf`, beside `Bucket`: which bucket (gh's
     word for a check's reading) a check falls in;
   - `Gate.Internal.Wait`: a gate's liveness (whether it is running,
     passed, failed or vanished) and the next step of its wait;
   - `Checks.Internal.Classify`: the class of a red job from its
     evidence;
   - `Checks.Internal.Rerun`: whether a rerun is allowed;
   - `Watch.Internal.News`: what counts as news on a watched pull request
     and the state a poll leaves;
   - `Watch.Internal.Wake`: whether an item ends a wait and the wait's
     next step;
   - `Watch.Internal.Window`: each pull request's window start, the start
     the verdict names and the start a poll leaves;
   - `Pull.Internal.Prechecks`: what a pull request write refuses before
     it posts and what it plans: the private terms, the body's size, the
     wrapped paragraphs (`Pull.Internal.Wrap`), the branch's standing,
     the open listing and the scratch files the branch adds folded into
     every refusal at once;
   - `Pull.Internal.ReadBack`: what a read-back compares;
   - `Pull.Internal.Update`: what `pr update` refuses before any write,
     the branches its one fetch names, the step each pull request takes
     after the fetch (no merge base, nothing, a merge and a push of what
     was shown, a show), whether a merge git declined was a conflict, the
     terms a commit's message holds, which commits a push would send hold
     a term, the merges and the push a dry run would make, and what the
     base gained (which merge states it acts on is `GitHub.Types`'
     `isActedOn`, beside the type);
   - `Pull.Internal.Shown`: what a show prints and how several shows are
     cut;
   - `Pull.Internal.FinishRefusals`: what `pr finish` refuses before any
     write, and the ticks a pull request's `Ticks:` lines make or refuse;
   - `Pull.Internal.Finish`: the merge proof, the branch proof, the base's
     move and the worktree that has the base checked out when it moves,
     which proof keeps a pull request's local state, each worktree's step,
     the scratch copies, the main checkout's switch, whether an issue is
     written and what its read-back holds, the local writes a pull
     request still calls for when its facts are read again just before
     them, the worktree's step and the head's tip to prove again that the
     run's own writes left, the `cd` line, and
     the issues named after `Part of` with no `Ticks:` line;
   - `Pull.Internal.Ticks`: a body's `Ticks:` items and its `Part of`
     issues, an issue's task-list boxes (by the code-fence rule, `Text`'s
     `fenceOf` and `closesFence`), a tick's match, the ticks two pull
     requests share and the ticked body (the ticked line is
     `Pull.Finish.Tick`'s `tickedLine`, beside `Tick`);
   - `Pull.Finish.Types`' `itemFate` and `verdictKindOf`, beside the
     outcome: what became of each local write and what a pull request
     counts as in the verdict;
   - `RulePaths`, public, since the profile parses it and `pr update`
     decides by it: which changed paths a rule-paths entry names and what
     a rule path is;
   - `Scan.Internal.Allow`: which private-term hits an allow entry of the
     profile in use allows, and which such entries name a path that is
     not a tracked file the scan reads;
   - `ScratchFiles`, public, since `scan`, `pr open` and `pr finish`
     decide by it: which of the files a branch adds, or of a worktree's
     untracked files, a scratch pattern names, by the file's own name, and
     what a scratch pattern is;
   - `GitNextCommand`, public, since `scan`'s report and `pr open`'s stop
     both print the fetch: the git next command run in the checkout root
     with its values quoted and the fetch of a base branch;
   - `Transcript.Internal.Turns`: which records are the user's turns and
     how the records of a queued message join into one turn (its enqueue
     and its delivery as an attachment within 2 s in either order, or as
     the next user turn, a user record whose `promptSource` is `queued`,
     however long after), their sort by time and the turns `--since` and
     `--last` keep;
   - `Transcript.Internal.Usage`: a file's tokens per model with each
     message counted once by its id (the last record's usage), the
     records left out and the part of the cache-write tokens at the
     one-hour tier summed, the sum of the session's files into one count
     per model and their price;
   - `Transcript.Internal.Wire`: the transcript's record decoders and a
     second decoder that reads a line's Bash commands;
   - `Census.Internal.Table`: the procedure table's generic rows, each
     with the tool command that covers it when one does, and the whole
     table with a profile's rows and its notes-root row, a profile row
     named like a generic row or `notes-root` refused;
   - `Census.Internal.Classify`: which rows match a text and a text's
     class (the first match wins, in the order `Project`,
     `GenericGitHub`, `GenericShell`, `OneOff`);
   - `Census.Internal.Scripts`: what a `DIR`'s kind read makes of the
     root, what counts as a script file, its hint, its run dir, which of
     a Markdown file's fenced blocks count (by the code-fence rule,
     `Text`'s `fenceOf` and `closesFence`, over the lines `Text`'s
     `textLines` answers: the one code-fence rule and the one line-end
     rule `Pull.Internal.Wrap` reads by too), which directories the walk
     passes over, by name or as a checkout, and the rows' counts per
     class and per run dir;
   - `Census.Internal.Commands`: which commands look like a credential,
     the matching of the kept commands to rows, the rows' ranking and
     which two samples each row shows;
   - `Commit.Internal.Plan`: what a commit of chosen paths refuses before
     any write and what it plans, where a named path sits under the
     checkout root, which paths stay staged after it and how a commit
     reads back otherwise than planned;
   - `Text`'s `decodeUtf8Text`, public, since `pr` and `commit` both read
     by it: the strict UTF-8 decode of a file whose text the tool checks;
   - `Mutate.Internal.File`: the mutants file's parse and its text;
   - `Mutate.Internal.Apply`: how many times a mutant's text occurs in
     its file and the one-occurrence replacement;
   - `Mutate.Internal.Plan`: whether a mutant's file is one the tool may
     mutate (a regular or executable file git tracks, or an untracked
     path in the status rows, `inTree`) and what its kind read on disk
     makes of it (read, refused as not a file the tool may mutate, or the
     run's failure), each mutant's pre-check verdict over its file as
     read joined with the read of the processes running under the
     worktree, what the overlay (the checkout's changed files copied into
     the worktree) does with one status row and with a path it would
     remove, and the read-back's difference from what a restore wrote;
   - `Mutate.Internal.Outcome`: what one suite run did under a mutant,
     the first of four alternatives that fits, in order: timed out,
     survived, caught, untested;
   - `Mutate.Internal.Limit`: a mutant's limit from the unmutated run's
     wall time (the run with no mutant applied) and that run's own limit;
   - `mutantVerdict` and `mutateVerdict`, beside their sums in
     `Mutate.Types`: a mutant's verdict from its runs and a report's
     verdict;
   - `Page.Internal.Table`: which `docs/use/` page a command's word
     names, and, for a word with none, whether it names a command or a
     group of the program's listing;
   - `Diagram.Internal.Prepare`: what a render refuses, an OUT of `-`
     before any read and an OUT resolved to SRC's own path after;
     whether the source carries its own style (its first non-blank
     line, a byte-order mark and its leading whitespace dropped,
     starting `%%{init:`, or opening front matter that holds a line
     starting `config:` at the block's top level) or takes the
     profile's `[diagram] init` line; the prepared source's bytes (the
     directive before the source, or after its front matter's closing
     line), the image's path and whether a refusal prints a next command
     (the call without `-o`, where SRC's default image path is not SRC
     itself), the working files' key and their paths under
     the state dir, the settings file's text, the renderer's argv, the
     image's read-back and the renderer's stderr's last lines;
   - `Profile.Pattern`, public, since the profile parses it and `checks`,
     `census`, `pr update` and `mutate` match by it: what a profile's
     pattern answers;
   - `Process.Identity`, public, since `ps`, the gate commands and
     `Process` itself read by them: a process's identity and the readers
     of its line of the process table;
   - the exit code and the rendering.

   No IO of its own; the properties and most unit tests live here.

Why these layers and not a flat script: a decision inside IO cannot be tested
without GitHub; the layers are what let the GitHub fake and the fixed clock
stand in for GitHub and time in every test.

## Module rules

The rules, each with what checks it:

- Dependency direction: `AgentSessionTools.*` never imports `Console.*`.
  `.hlint.yaml` fences `Console.**` to itself and the executable's `Main`;
  that fence admits any module named `Main`, so `ModuleRulesTest` checks on
  its own that the suite's `test/Main.hs` imports no `Console.*` module.
- The command line is the wiring's: `AgentSessionTools.Cli` and its tree
  (`Cli.Types`, the group spec modules, `Cli.Internal.*`) are imported by
  `Console.*`, by `AgentSessionTools.Render.Stop` for the usage stop and by
  each other, never by a command module; a command's option types live in the
  command's own types module, which `Cli.Types` imports (`ThreadSelection`
  in `Threads.Types`). `.hlint.yaml` fences `AgentSessionTools.Cli` and
  `AgentSessionTools.Cli.*` to those importers and to the suite's top-level
  test modules (`AgentSessionTools.*Test`, `AgentSessionTools.HelpText`),
  which tie a command's exit list and request count to its spec.
- An `X.Internal.*` module is imported only by `X`'s own modules, and by a
  test only when the test's module name sits under `X`
  (`AgentSessionTools.GitHub.Fake` may import
  `AgentSessionTools.GitHub.Internal.Wire.Activity`; `AgentSessionTools.Fake`
  may not); a pure decision called by its public parent lives under
  `X.Internal.*` (a shared module whose only consumer outside `X` is a
  test goes under `X.Internal.*`). The precedence: a helper over one type's constructors lives
  beside the type even when it decides (`selectThreads` beside
  `ThreadSelection` in `Threads.Types`, as `exitCode` beside `Exit`);
  `<Command>.Internal.*` holds the decisions that span types or need their
  own test module. `.hlint.yaml` fences each Internal tree, and
  `ModuleRulesTest` fails when an Internal module has no fence.
- `Main` is a dispatch table: `Console.AgentSessionTools.Main` parses the
  command line and hands each command to its command wiring module (the
  command wiring modules: every `Console.AgentSessionTools.Command.*`
  module, one per command group or lone command, `scan` sharing
  `doctor`'s), under the one catch of a signal stop (`Finish`'s `dyingBySignalStop`: a stop a
  bounded run caught ends the tool by its signal), nothing else.
  `ModuleRulesTest` fails when it passes the wiring limit or imports any of
  this package's modules but the command wiring modules,
  `Console.AgentSessionTools.Finish`, `AgentSessionTools.Exit`,
  `AgentSessionTools.Cli` and `AgentSessionTools.Cli.Types`.
- A command group or a lone command has one command wiring module
  (`scan` shares `doctor`'s), each under the same wiring limit as `Main`.
- Every `src` module opens with a header haddock whose first line is its
  map entry (The map, below); the header changes in the same commit as the
  module. `ModuleRulesTest` fails when a `src` module has no header haddock
  before its `module` line, or when the header's first line is empty.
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
  spec module, or, for a group, in its `Cli.Internal.*` counts module,
  which the spec module re-exports (`Cli.Internal.PullCounts`), tied to
  that function by tests (the help to the list, and the reports' exits
  to it).

## The map

A module's first haddock line is its map entry; the map is

```
grep -r -m1 -E '^(\{- \||-- \|)' src | sort
```

one line per module: its path, then the first line of its header (the
tree's headers are `{- |` blocks; a one-line `-- |` header lists the same
way). The grep lists the first haddock line of each file, which is the
header's first line as long as `ModuleRulesTest` passes: it checks that
every module under `src` has that line before its `module` line and that
it is not empty. That the line names the module's one topic is a rule for
the writer and the reader, not for a parser: it opens with the module's
subject (a command, as `@agent-session-tools gate@:`; a type, as
`The @gate@ types.`; a noun phrase, as `The profile:`; or, for an effect
or a decision, what it does or decides, as a gerund or a question word:
`Reading pull requests:`, `What @gate launch@ decides:`,
`Why a @gate@ command stops:`); the first line closes its subject phrase
(a colon or a period before the wrap), since the grep shows that line
alone; and the line says nothing of how the module is used.
