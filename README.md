# agent-session-tools

One command per question a coding agent keeps asking of a GitHub repository,
its git checkout and its own session: what is new on a pull request, which
required check is red and why, whether a gate it launched is still running,
what a session cost. Every command prints a typed report, means one thing per
exit code, and keeps the token out of every output. Agents are the readers:
the rules they follow, the module map and the checks are in
[AGENTS.md](AGENTS.md).

## Install

With Nix (flakes enabled):

```sh
nix profile install github:prikhi/agent-session-tools
```

To work on it, clone `git@github.com:prikhi/agent-session-tools.git`, enter
`nix develop`, and run `nix flake check` for every check.

## License

GPL-3.0-or-later; see [LICENSE](LICENSE).
