{
  description = "agent-session-tools: one command per question a coding agent keeps asking of a repository, its checkout and its session";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      inherit (pkgs) lib;

      # The Haskell package, from the committed .cabal (package.yaml is left out
      # of the source so cabal2nix cannot regenerate it; checks.hpack keeps the
      # two in step). -Werror only here, so warnings never block editing.
      haskellPackages = pkgs.haskellPackages;
      haskellSource = lib.fileset.toSource {
        root = ./.;
        fileset = lib.fileset.unions [
          ./agent-session-tools.cabal
          ./LICENSE
          ./AGENTS.md
          # The package's extra-doc-files (package.yaml lists docs/agents/*.md).
          ./docs/agents
          # The package's data-files (package.yaml lists docs/use/*.md): the
          # pages the page command prints, which PageTest reads.
          ./docs/use
          # CliTest's README case reads the command table.
          ./README.md
          # ModuleRulesTest reads the fences.
          ./.hlint.yaml
          ./profiles
          ./app
          ./src
          ./test
        ];
      };
      agent-session-tools =
        lib.pipe (haskellPackages.callCabal2nix "agent-session-tools" haskellSource { })
          [
            (pkgs.haskell.lib.compose.appendConfigureFlag "--ghc-option=-Werror")
            # The suite's git tests run the real git on scratch repositories.
            (pkgs.haskell.lib.compose.addTestToolDepends [ pkgs.git ])
            withHaddockCoverage
          ];
      # Haddock coverage at 100% over the library, in the package's own haddock
      # phase, so one build serves the suite, -Werror and the coverage: the
      # phase's output is kept, and a module under 100% fails the build with
      # its coverage line. No coverage line at all fails too, so a change in
      # haddock's output cannot pass the check by silence.
      withHaddockCoverage =
        drv:
        drv.overrideAttrs (old: {
          haddockPhase = ''
            set -o pipefail
            haddockAsBuilt() {
              ${old.haddockPhase}
            }
            haddockAsBuilt 2>&1 | tee haddock.log
            coverage=$(grep -E '^ *[0-9]+% \(' haddock.log || true)
            if [ -z "$coverage" ]; then
              echo "haddock printed no coverage line; the coverage check cannot run"
              exit 1
            fi
            if echo "$coverage" | grep -v '^ *100%'; then
              echo "haddock coverage under 100% in the modules above: document every export"
              exit 1
            fi
          '';
        });
      haskellDirs = "app src test";
      # A check that runs a command in a copy of the repository's tracked files.
      repositoryCheck =
        name: inputs: command:
        pkgs.runCommand name { nativeBuildInputs = inputs; } ''
          cp -r ${self} src && chmod -R u+w src && cd src
          ${command}
          touch $out
        '';
    in
    {
      packages.${system} = {
        default = agent-session-tools;
        inherit agent-session-tools;
      };

      checks.${system} = {
        # The test suite, -Werror and the haddock coverage run in the package's
        # build.
        inherit (self.packages.${system}) agent-session-tools;
        hlint = repositoryCheck "hlint" [ haskellPackages.hlint ] "hlint ${haskellDirs}";
        fourmolu = repositoryCheck "fourmolu" [
          haskellPackages.fourmolu
        ] "fourmolu --mode check ${haskellDirs}";
        hpack = repositoryCheck "hpack" [ haskellPackages.hpack pkgs.diffutils ] ''
          cp agent-session-tools.cabal committed.cabal
          hpack --force >/dev/null
          diff -u committed.cabal agent-session-tools.cabal \
            || { echo "agent-session-tools.cabal is stale: run hpack"; exit 1; }
        '';
        nixfmt = repositoryCheck "nixfmt" [ pkgs.nixfmt ] "nixfmt --check flake.nix";
        markdownlint = repositoryCheck "markdownlint" [ pkgs.markdownlint-cli2 ] "markdownlint-cli2";
      };

      # `nix fmt`: Haskell and Nix, in place.
      formatter.${system} = pkgs.writeShellApplication {
        name = "agent-session-tools-fmt";
        runtimeInputs = [
          haskellPackages.fourmolu
          pkgs.nixfmt
          pkgs.git
        ];
        text = ''
          cd "$(git rev-parse --show-toplevel)"
          fourmolu --mode inplace ${haskellDirs}
          nixfmt flake.nix
        '';
      };

      devShells.${system}.default = haskellPackages.shellFor {
        packages = _: [ agent-session-tools ];
        withHoogle = false;
        nativeBuildInputs = [
          haskellPackages.cabal-install
          haskellPackages.haskell-language-server
          haskellPackages.hlint
          haskellPackages.fourmolu
          haskellPackages.hpack
          pkgs.nixfmt
          pkgs.markdownlint-cli2
          pkgs.git
        ];
        # The pre-push hook (.githooks/pre-push) runs scan before every push;
        # the shell points git at it on entry, inside this checkout only: the
        # toplevel must hold the hook and the tool's own .cabal file, and the
        # value is written only when it differs. Entered from another
        # checkout, the shell touches nothing there.
        shellHook = ''
          # The pre-push hook takes its cabal path only under this marker: any
          # nix shell sets IN_NIX_SHELL, another project's included.
          export AGENT_SESSION_TOOLS_DEV_SHELL=1
          if toplevel=$(git rev-parse --show-toplevel 2>/dev/null) \
            && [ -f "$toplevel/.githooks/pre-push" ] \
            && [ -f "$toplevel/agent-session-tools.cabal" ] \
            && [ "$(git config --get core.hooksPath)" != ".githooks" ]; then
            git config core.hooksPath .githooks
          fi
        '';
      };
    };
}
