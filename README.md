# agent-session-tools

A coding agent working on a GitHub repository repeats the same few
procedures all day: wait for a build without blocking its session, read a
review thread to its last reply before answering it, find out why a check
is red, see what changed on a pull request since it last looked. Typed by
hand, each goes wrong in a known way: a wait that outlives the agent's
tool-call timeout, a reply to a thread's root, a rerun of a failure that
was the change's own, a look by hand that misses a change or reads one
twice. This tool makes each one a command that enforces the rule the
hand-typed version kept breaking and prints a result the agent can act
on in one step: a report as text, or as JSON under `--json`, one meaning
per exit code, the GitHub token never printed. It is generic over any
GitHub repository: every project fact it needs is in a profile on the
machine, never in code (a profile: a TOML file under
`$XDG_CONFIG_HOME/agent-session-tools/profiles/` holding one
repository's facts, picked by the checkout's origin). Its commands answer questions about the repository (its
pull requests, their threads and their checks), about the checkout (a
scan before a push, a detached build, what runs there, a commit, whether
a test can fail), about the session itself (what it cost, what its user
asked) and, through `census`, about every session's transcripts (what
sessions still type by hand).

For a person running agents it is one install and one profile per
repository, which every command but five needs (Install, below, names them); for the agent, one `--help` per
command and one page per workflow, where the command has one.

| command | the question it answers | read on |
| --- | --- | --- |
| `doctor` | can this machine run the tool in this checkout | `doctor --help` |
| `scan` | does this branch's tree or commits hold a term a profile lists as private | [docs/use/scan.md](docs/use/scan.md) |
| `gate` | start my build or test detached: is it done, and what did it print | [docs/use/gate-and-ps.md](docs/use/gate-and-ps.md) |
| `ps` | what runs under this checkout when I pause the session or resume it | [docs/use/gate-and-ps.md](docs/use/gate-and-ps.md) |
| `threads` | what is each review thread's last word on this pull request | [docs/use/threads-checks-and-watch.md](docs/use/threads-checks-and-watch.md) |
| `checks` | do the required checks pass, why is this one red, and may it be rerun | [docs/use/threads-checks-and-watch.md](docs/use/threads-checks-and-watch.md) |
| `watch` | what changed on my pull requests since I last looked | [docs/use/threads-checks-and-watch.md](docs/use/threads-checks-and-watch.md) |
| `pr` | can I open, rewrite, update or close out my pull request; what files has it | `pr --help` |
| `transcript` | what did this session cost, and what did its user ask | `transcript --help` |
| `census` | what do sessions still type by hand instead of running a command | `census --help` |
| `commit` | commit only the paths I named: does the commit read back as just those | `commit --help` |
| `mutate` | can each of my new tests fail | `mutate --help` |
| `page` | what is the workflow behind this command, where it has a page | `page --help` |
| `diagram` | render this Mermaid source with the profile's init line: did the image land | `diagram --help` |

| you want to | read |
| --- | --- |
| use the tool in a checkout | the command's `--help`, then its page under `docs/use/` where the table above names one (`agent-session-tools page COMMAND` prints it) |
| change the tool | [AGENTS.md](AGENTS.md), then the `docs/agents/` file its table names |
| know why a rule is what it is | [docs/agents/decisions.md](docs/agents/decisions.md) |
| find a module | the map in [docs/agents/architecture.md](docs/agents/architecture.md): each module header's first line |

## Install

With Nix (flakes enabled):

```sh
nix profile install github:prikhi/agent-session-tools
```

Then run `agent-session-tools doctor` in a checkout. `doctor` and `page`
run anywhere and every other command inside a checkout; inside one,
`doctor` checks that checkout's profile and names what is missing. Every
command but `doctor`, `scan`, `ps`, `commit` and `page` also needs a
profile, picked as above or named by `--profile NAME`. `commit` needs no
`origin` remote either.

To work on it, clone `git@github.com:prikhi/agent-session-tools.git`, enter
`nix develop`, and run `nix flake check` for every check.

## License

GPL-3.0-or-later; see [LICENSE](LICENSE).
