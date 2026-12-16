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
  is replaced by a neutral one: no actual login, title, body, host or
  repository name, because the tree is public.
- A GitHub effect's fake and its real interpreter agree: a parity test runs
  the same program through both, the real one against a local fixture
  server, and demands the same result from each.

## The suite, as it is

- One tasty suite, `agent-session-tools-test` (`package.yaml`), with
  tasty-hunit. `test/Main.hs` lists the groups; a new test module adds its
  group there.
- `nix flake check` runs the suite inside the package build, under
  `-Werror`; in the dev shell, `cabal test`.
- The suite reads `docs/agents/architecture.md` and `.hlint.yaml` from the
  working directory; the flake's file set carries them, so the check sees
  the same files as the dev shell.
- `ModuleRulesTest`: the module rules over the real tree, and over decoys
  that break each one (a Main too long or importing a command; an Internal
  module with no fence; an unmapped module and a stale map line; a wiring
  module and a module past their limits; fan-in past its limit). The limits
  are named constants with their reasons.
- `AgentSessionTools.ExitTest`: the seven exits through `exitCode`, by
  enumeration.
- Test machinery added later (a GitHub fake, a fixture server, a fixture
  folder, a parity harness) is described here in the commit that adds it.
