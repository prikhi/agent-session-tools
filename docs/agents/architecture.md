# Architecture: the three layers, the module rules and the module map (read AGENTS.md first)

## The three layers

The same three layers at every level:

1. Wiring (`Console.*`): call the parser, load the profile and the token,
   wire the interpreters once, print, exit. No decisions.
2. Commands over effects (`AgentSessionTools.<Command>`,
   `AgentSessionTools.Pull.*`, `AgentSessionTools.Census.*`): gather facts
   through the effects, decide with a pure function over the typed facts (a
   plan or a verdict), carry the plan out through effects, return a typed
   report.
3. Pure decisions, in modules named for what they decide
   (`<Command>.Internal.*`, `Forge.Internal.Http.*`, the wire decoders,
   `<Command>.Render`, `Exit`): what counts as news, which bucket a check
   falls in, whether a rerun is allowed, the next state of a watch, the exit
   code, the rendering. No IO; the properties and most unit tests live here.

Why these layers and not a flat script: a decision inside IO cannot be tested
without the forge; the layers are what let the fake forge and the fixed clock
stand in for GitHub and time in every test.

## Module rules

The rules the map below rides on, each with what checks it:

- Dependency direction: `AgentSessionTools.*` never imports `Console.*`.
  `.hlint.yaml` fences `Console.**` to itself and the executable's `Main`.
- An `X.Internal.*` module is imported only by `X`'s own modules and their
  tests; a pure decision called by its public parent lives under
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
- Size and fan-in: a module over the size limit fails until split by topic; a
  module imported by more modules outside its own tree (the module and its
  submodules) than the fan-in limit is printed for review, not failed. The
  limits and their reasons are in `ModuleRulesTest`; a number is a signal for
  a reader, never a target.
- Explicit export and import lists; every export documented (the haddock
  coverage check); a value with rules gets a type with its parser beside it; a
  closed set is a type, never a string.

## Module map

One line per module: the module name, two spaces, `--`, the comment.
`ModuleRulesTest` reads the block below (the lines between its fences).

```
-- Commands and pure decisions (the library, AgentSessionTools.*)
AgentSessionTools.Exit                    -- the closed exit-code type, one meaning each; each report, refusal & error type carries its own toExit beside it
-- Wiring (Console.AgentSessionTools.*, the executable's modules)
Console.AgentSessionTools.Main            -- call the parser & dispatch to the wiring module, nothing else (at most 150 lines); a placeholder until the command line exists
```
