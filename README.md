# agent-session-tools

A Haskell command-line tool: one command for each question a coding agent
keeps asking about a GitHub repository, its git checkout or its own session.
Four commands exist today:

- `doctor`: can this machine run the tool here (a profile for the checkout,
  gh's login, the token, the state dir, git and gh). The files it names:
  [docs/use/gate-and-ps.md](docs/use/gate-and-ps.md#where-the-files-are).
- `scan`: the private-terms scan over the tracked files, the commit messages
  since the merge base with the default branch and the lines those commits
  added.
- `gate`: a build or test command started detached from the session and
  waited on by its log (`gate launch NAME -- CMD ARGS...`,
  `gate wait NAME [--bound SECS]`, `gate status`, `gate log NAME`,
  `gate forget NAME`). One session with real output:
  [docs/use/gate-and-ps.md](docs/use/gate-and-ps.md#one-session-start-to-end).
- `ps`: every process whose working directory is at or under the checkout
  root, with the TCP ports it listens on, so a session sees what runs under
  its checkout before it pauses; nothing is killed. When to run it:
  [docs/use/gate-and-ps.md](docs/use/gate-and-ps.md#the-three-rules-under-a-tool-timeout).

The commands to come will answer what is new on a pull request, which
required check is red and why, and what a session cost. Every command
prints a typed report, means one thing per exit code, and keeps the token
out of every output. Agents are the readers: the rules, the layout and the
checks are in [AGENTS.md](AGENTS.md); a module's header is its map entry;
see [docs/agents/architecture.md](docs/agents/architecture.md).

## Install

With Nix (flakes enabled):

```sh
nix profile install github:prikhi/agent-session-tools
```

To work on it, clone `git@github.com:prikhi/agent-session-tools.git`, enter
`nix develop`, and run `nix flake check` for every check.

## License

GPL-3.0-or-later; see [LICENSE](LICENSE).
