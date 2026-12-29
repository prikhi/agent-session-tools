# agent-session-tools

A coding agent working on a GitHub repository repeats the same few
procedures all day: wait for a build without blocking its session, read a
review thread to its last reply before answering it, find out why a check
is red, see what changed on a pull request since it last looked. Typed by
hand, each goes wrong in a known way: a wait that outlives the tool
timeout, a reply to a thread's root, a rerun of a failure that was the
change's own. This tool makes each one a command that enforces the rule
the hand-typed version kept breaking and prints a result the agent can
act on in one step: a typed report, one meaning per exit code, the token
never printed. It is generic over any GitHub repository: every project
fact it needs is profile data on the machine, never code. Its commands
answer questions about the repository (its pull requests, their threads
and their checks), about the checkout (a scan before a push, a detached
build, what runs there, a commit, whether a test can fail) and about the
session itself (what it cost, what its user asked, what sessions still
type by hand).

For a person running agents it is one install and one profile per
checkout; for the agent, one `--help` per command and one page per
workflow.

| command | the question it answers | read on |
| --- | --- | --- |
| `doctor` | can this machine run the tool in this checkout | `doctor --help` |
| `scan` | does the tree, or this branch's commits, hold a private term | [docs/use/scan.md](docs/use/scan.md) |
| `gate` | is the build or test I started done, and what did it print | [docs/use/gate-and-ps.md](docs/use/gate-and-ps.md) |
| `ps` | what runs under this checkout before I pause | [docs/use/gate-and-ps.md](docs/use/gate-and-ps.md) |
| `threads` | what is each review thread's last word on this pull request | [docs/use/threads-checks-and-watch.md](docs/use/threads-checks-and-watch.md) |
| `checks` | do the required checks pass, and why is this one red | [docs/use/threads-checks-and-watch.md](docs/use/threads-checks-and-watch.md) |
| `watch` | what changed on my pull requests since I last looked | [docs/use/threads-checks-and-watch.md](docs/use/threads-checks-and-watch.md) |
| `pr` | did my pull request write pass its pre-checks and land as planned | `pr --help` |
| `transcript` | what did this session cost, and what did its user ask | `transcript --help` |
| `census` | what do sessions still type by hand instead of running a command | `census --help` |
| `commit` | did exactly the paths I named get committed | `commit --help` |
| `mutate` | can each of my new tests fail | `mutate --help` |
| `page` | what is the workflow behind this command | `page --help` |

| you want to | read |
| --- | --- |
| use the tool in a checkout | the command's `--help`, then its page under `docs/use/` (`agent-session-tools page COMMAND` prints it) |
| change the tool | [AGENTS.md](AGENTS.md), then the `docs/agents/` file its table names |
| know why a rule is what it is | [docs/agents/decisions.md](docs/agents/decisions.md) |
| find a module | the first line of each module's header, the map in [docs/agents/architecture.md](docs/agents/architecture.md) |

## Install

With Nix (flakes enabled):

```sh
nix profile install github:prikhi/agent-session-tools
```

Then run `agent-session-tools doctor` in a checkout: it runs anywhere,
and inside a checkout it checks that checkout's profile. It names what
is missing. Every command but `doctor` and `page` runs inside a
checkout. Every command but `doctor`, `scan`, `ps`, `commit` and `page`
also needs a profile: the one whose origin matches the checkout's, or
the one `--profile NAME` names. `commit` needs no `origin` remote
either.

To work on it, clone `git@github.com:prikhi/agent-session-tools.git`, enter
`nix develop`, and run `nix flake check` for every check.

## License

GPL-3.0-or-later; see [LICENSE](LICENSE).
