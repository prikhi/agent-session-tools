# Writing: haddocks, names, control flow and prose (read AGENTS.md first)

The laws of `AGENTS.md` on what is written, each with the check that
enforces it and, where one helps, an accepted and a rejected example.
Each section's law group, as `AGENTS.md` holds it: exports, haddocks,
control flow and line length from Bindings and docs, with the header
rule from Modules; names from Bindings and docs, with ordinary words
and the collision check from Conduct; prose from Conduct (plain
words), Output (nothing internal), Process (the one-home rule),
Bindings and docs (no date on a law page), Checks
(`markdownlint-cli2`) and the rule under Read first (a doc changing
with its code). Prose is a comment or a doc, and, for the rules the
Prose list names as binding them, a pull request body or a decisions
entry. A pull request body's shape is the process page's
(`docs/agents/process.md`, The pull request body). An example block
marked "in the tree" is quoted from it, named by its file and
declaration; the other blocks are written for this file; a fragment
quoted inside a sentence (a name, a one-line haddock, a one-line
declaration) carries no mark, and it changes with the code it quotes,
as the Prose list says.

## Exports, imports and order

- Every module has an explicit export list, and explicit or qualified
  imports. Checked by `-Wmissing-export-lists`, an error in the flake build.
- Every export is documented. Checked by the haddock coverage check: a
  module under 100% fails the flake build with its coverage line.
- A module is read from the top: a header of a few lines saying what the
  module holds (its first line is the module's map entry;
  `docs/agents/architecture.md`, The map), the entry point, then what it
  uses, helpers last.
- A helper that knows a type's constructors lives in the type's module,
  beside the type (`exitCode` beside `Exit`).

## Haddocks

- Every declaration has a `-- |` haddock before it.
- Every constructor has a `-- |` haddock before it; every field has a
  `-- ^` haddock after it. This is the pinned fourmolu's form (fourmolu
  0.19.0.1, the version the flake's nixpkgs pin gives; `fourmolu --version`
  in the dev shell): it rewrites a `-- ^` after a constructor into a `-- |`
  before it, so the other form never survives `nix fmt`. Checked by fourmolu
  and by the haddock coverage check.
- A one-field newtype carries the type's haddock alone, its constructor and
  field on the type's line (`newtype PullNumber = PullNumber {unPullNumber
  :: Int}`); the type's haddock says what the field holds.
- One clause per sentence. Two clauses may be joined by a colon or a
  semicolon when the second explains or follows from the first. That
  joined form is this project's voice; this file's own examples use it.
  It counts as two sentences, one per clause: the rule holds on each side
  of the mark.
- A read's haddock says what it answers, as a noun phrase (`getPull`: "One
  pull request by number."); a write's says what it does, with a verb
  (`writeState`: "Write the state whole, and log it.").
- Intrinsic facts: what the value is, or what a caller observes; not how it
  is used elsewhere. One sentence naming a specific consumer may stay when
  that consumer is the reason the value exists and the sentence cannot
  drift.
- Nothing git already records: no history, no ticket id, no date, no
  author, no "until X" note. History and a date belong to the commit
  message, or to `docs/agents/decisions.md`; a ticket id or a person goes
  in neither (the Output law of `AGENTS.md`). A decisions entry's shape
  is the existing entries': a dated heading, newest last, as the log's
  header says; then its Reason, its Refused and its Doubts, the last two
  under the labels the law pass cell of `docs/agents/process.md`
  extracts (a new entry writes `Refused:` and `Doubts:`; the cell's
  other spellings are the older entries').
- A refusal sum's haddock opens with "Why": each constructor says why the
  operation refused.
- Say "constructor", never "arm".
- A function that transforms a shape (a decoder, a renderer, a state
  transition, a page step) carries a worked example: an input and its
  output.

Accepted, in the tree (`src/AgentSessionTools/Exit.hs`, `Exit`'s haddock
and its first two constructors):

```haskell
-- | How a run ended.
data Exit
    = -- | Done: the report printed, the gate passed, or the write landed as
      -- planned.
      Done
    | -- | The subject failed: a red required check, a gate that exited nonzero
      -- or vanished, a broken doctor line, a private term that no allow
      -- entry (a profile's [[private.allow]] table) allows, a file the
      -- branch adds whose name a scratch pattern of the profile in use
      -- matches, a write git declined (@commit@'s stage or commit: a
      -- hook failed, or git refused; @pr update@'s merge, on a conflict or
      -- otherwise, or its push), a commit to push holding a term, or no
      -- merge base here (@pr update@); a close-out whose failed proof
      -- kept its worktree and branch, a base that could not move, a head
      -- something other than the run moved, or a removal, a switch,
      -- a deletion or a fast-forward git declined (@pr finish@). For
      -- @mutate@: a mutant
      -- that survived, was flaky or was untested, or an unmutated run
      -- that failed. For @diagram render@: the renderer exited nonzero.
      SubjectFailed
```

Accepted, in the tree (`test/ModuleRulesTest.hs`, `Module`'s fields), each
with its `-- ^` haddock after it:

```haskell
-- | A source module.
data Module = Module
    { name :: Text
    -- ^ The dotted module name, from the path under the source root.
    , text :: Text
    -- ^ The file's content.
    }
```

Rejected, the same `Exit` written wrong:

```haskell
data Exit
    = Done -- ^ success; this arm was added for the gate ticket, see history
    | SubjectFailed -- ^ failure
```

The haddock sits after the constructor (the formatter moves it), it says
"arm", it names a ticket and history (git records those), the type has no
haddock, and "success" restates the name instead of saying what a caller
observes.

Accepted, a refusal sum:

```haskell
-- | Why publishing a release refused before any write.
data ReleaseRefusal
    = -- | The title spans more than one line.
      TitleNotOneLine
    | -- | A private term is in the title or the body; the term found.
      PrivateTermInText Text
```

Accepted, a worked example on a function that transforms a shape:

```haskell
-- | The next page from a Link header, or Nothing on the last page. From
-- @<https://example.com/pulls?page=3>; rel="next"@ the next page is 3.
nextPage :: Text -> Maybe Int
```

## Names

- A new name is spelled out: `repository`, not `repo`; `request`, not
  `req`. The short names allowed are the list under Short names in
  `AGENTS.md`, kept there alone.
- Ordinary words: a name says what the thing is, with no metaphor.
- A name is checked for collisions (in the tree and in the libraries the
  module imports) before it is offered.
- The reader test: when a reviewer asks "what is X?", X is renamed. Checked
  by review.

Accepted: `checkoutKey`, `mergeBase`, `headSha`. Rejected: `ckKey`, `mb`,
`hs`.

## Control flow and classification

- Control flow never spells prose: a decision is a closed sum, and one
  renderer at the boundary turns it into text. The exit code is `Exit`;
  `exitCode` is the one place it becomes a number, and each stop line (the
  stderr line of a refusal or an error) is rendered once from the typed
  value, by `renderStop`.
- A classification over several conditions is written as ordered
  alternatives: one clause per condition, tried in order, the first match
  winning. Never nested `if`s, and never guards that repeat each other's
  negations.

Accepted:

```haskell
-- | A reply sorted by its status and its retry-after header, in order: the
-- first clause that fits wins.
sortReply :: Int -> Maybe Int -> Sorted
sortReply 404 _ = NotFound
sortReply 403 (Just wait) = RateLimited wait
sortReply 403 Nothing = Challenged
sortReply status _
    | status >= 500 = ServerError status
    | otherwise = Ok
```

Rejected:

```haskell
sortReply status retryAfter =
    if status == 404
        then NotFound
        else
            if status == 403
                then maybe Challenged RateLimited retryAfter
                else if status >= 500 then ServerError status else Ok
```

## Line length

- 80 columns ideal, 100 considered, 120 forced, for code. fourmolu's
  `column-limit` is 120 (`fourmolu.yaml`); it does not wrap a string
  literal, so a long literal is split by hand, and `ModuleRulesTest` fails
  a line past 120. A test file whose long literals are not yet split is
  named in that test's `knownLongLines` list, which passes the file while
  it still breaks the limit and fails it once it is clean, so the entry
  comes off with the fix; the `src` tree is clean.
- Doc prose has no column rule, and nothing checks one
  (`markdownlint-cli2` runs with no line-length rule, the Prose list
  below). A command written to be pasted as it stands (the awk line of
  the law pass cell of `docs/agents/process.md`) is kept on one line,
  whatever its length, since a wrapped copy pasted as wrapped runs
  wrong; a code span inside a sentence wraps with the sentence.

## Prose

- Plain words: ordinary words, one clause per sentence, no coined noun
  without its teaching in the same sentence (in a doc, a term of the
  Words list of `AGENTS.md` is taught there). This list binds a doc or a
  comment; of it, plain words and nothing internal bind a pull request
  body and a decisions entry too, and a bullet whose rule reaches them
  further says so (the tables bullet). A commit message's rules are the
  durable-homes item of the Words list of `AGENTS.md`, whose own list
  names the nothing-internal bullet of the Output law.
- Tables for facts that enumerate; lists for parallel items; prose to
  introduce or to argue (an entry's Reason, a body's first section: this
  bullet binds a decisions entry and a pull request body too). An
  enumeration the pages write out lives where the one-home law line of
  the Process group of `AGENTS.md` says (its scope and its two
  exceptions are the line's); a pointer names the home by its page and
  its heading, row or table name; the rule binds an enumeration whether
  written as a table or as a list.
- `.markdownlint.jsonc` is tuned for readers of the raw text: one heading
  style, `-` bullets, blank lines around headings, lists and code, no line
  length limit. Checked by `markdownlint-cli2`, in `nix flake check`.
- `AGENTS.md` and the topic files of `docs/agents/` other than
  `decisions.md` carry no date: when a thing happened or was decided
  belongs in a decisions entry, since a dated law page is a second record
  of what the entry already dates, and it goes stale where the entry does
  not; a date inside an example value (the timestamp `transcript turns`
  prints, quoted in `docs/agents/cli.md`) is an example, not a record.
- A block quoted from the tree, in any doc, is marked as a quote ("in the
  tree", named by its file and declaration, as this page's accepted
  examples of `Exit`'s haddock and `Module`'s fields are) and changes in
  the same commit as the declaration it quotes: the rule under the
  heading "Read first, by kind of change" of
  `AGENTS.md`, "A doc changes in the same commit as the code it
  describes". A fragment quoted inside a sentence (a name, a one-line
  haddock, a one-line declaration) carries no mark, and the same rule
  binds it: it changes in the same commit as the name, the haddock or the
  declaration it quotes.
- Nothing internal in a doc or an example: neutral values stand in,
  `example-org/example-repo`, `example-bot[bot]`, `example.com`. A value
  the repository already makes public is not internal, and a `docs/use/`
  page's quoted output may carry such values, as the line "Nothing
  internal in the tree" under Output in `AGENTS.md` says. Its reach beyond a doc is the
  plain-words bullet's above; a pull request body has its own check
  besides, the pull-request pre-checks, which refuse a body holding a
  private term (the Writes section of `docs/agents/cli.md`).
