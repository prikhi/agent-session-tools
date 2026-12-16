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
   (`<Command>.Internal.*`, `GitHub.Internal.Http.*`, the wire decoders,
   `<Command>.Render`, `Exit`): what counts as news, which bucket a check
   falls in, whether a rerun is allowed, the next state of a watch, the exit
   code, the rendering. No IO; the properties and most unit tests live here.

Why these layers and not a flat script: a decision inside IO cannot be tested
without GitHub; the layers are what let the GitHub fake and the fixed clock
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
AgentSessionTools.Private                 -- the private terms of every profile on the machine plus the one term held in code (the attribution trailer); the pure scan: the first hit in a text & every hit in a text
AgentSessionTools.Token                   -- the token from `gh auth token` run as an argv; a type w/ no Show, Eq or JSON instance; its one use is the Authorization header; imitated from gh's own token handling, which its test file names
AgentSessionTools.GitHub.Types            -- the document's Shared types block, as written: the values, the vendor enums, the check types, the repository & the path a request names; its failures & its pull-request records are the two modules beside it
AgentSessionTools.GitHub.Failure          -- the document's Shared types block, its failures: why a request to GitHub failed (ApiFailure, TransportProblem, PagingProblem) & one line for each
AgentSessionTools.GitHub.Pull             -- the pull request as GitHub shows it, the summary a search lists, the files it changes & the pull request the tool opens
AgentSessionTools.GitHub.Client           -- the client every GitHub effect's interpreter shares, built once by the wiring from the API root, the User-Agent & the token; the public door to the request path
AgentSessionTools.GitHub.Internal.Http    -- one request path for REST & GraphQL: User-Agent, spacing (300 ms; a second before a write), retry on reads only (gateway errors & broken connections, twice), rate-limit reading, status classified before decoding, paging (Link for REST, cursors for GraphQL) w/ the count checked against the stated total
AgentSessionTools.GitHub.Internal.Http.Types      -- the request-layer values the request path takes: the API root, the User-Agent the tool sends & the methods it sends, each w/ its parser
AgentSessionTools.GitHub.Internal.Http.Transport  -- the HTTP library's exception read into TransportProblem; nothing else sees library text
AgentSessionTools.GitHub.Internal.Http.Retry      -- pure: which failures a read retries & how long it waits
AgentSessionTools.GitHub.Internal.Http.Status     -- pure: a reply sorted into ok, not found, rate limited, challenged, server error
AgentSessionTools.GitHub.Internal.Http.Paging     -- pure: the next page from a Link header or a GraphQL pageInfo, & the count check
AgentSessionTools.GitHub.Internal.Http.RateLimit  -- pure: the wait a rate-limit reply asks for & whether a read may wait it out
AgentSessionTools.GitHub.Internal.Wire    -- decoders from GitHub's JSON into GitHub.Types & GitHub.Pull; one fixture per decoder
AgentSessionTools.GitHub.Effect.Pulls     -- read effect: one pull request, the signed-in user's open ones, the files (paginated)
AgentSessionTools.Files                   -- effect: read whole, write whole, exists, list, read a symlink, remove; the real interpreter & a fake
AgentSessionTools.Log                     -- effect: one stderr line per event, never a token
AgentSessionTools.Clock                   -- effect: now & a wait; injected, so tests never sleep
AgentSessionTools.State                   -- $XDG_STATE_HOME/agent-session-tools/<profile>/<checkout-key>/ (fallback ~/.local/state): versioned JSON files read & written whole; a file that does not decode stops the command by name
AgentSessionTools.Exit                    -- the closed exit-code type, one meaning each; each report, refusal & error type carries its own toExit beside it
-- Wiring (Console.AgentSessionTools.*, the executable's modules)
Console.AgentSessionTools.Main            -- call the parser & dispatch to the wiring module, nothing else (at most 150 lines); a placeholder until the command line exists
```
