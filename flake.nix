# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  inputs = {
    nixpkgs.url = "git+https://github.com/NixOS/nixpkgs?shallow=1&ref=nixos-unstable";
    nixpkgs-darwin.url = "git+https://github.com/NixOS/nixpkgs?shallow=1&ref=nixpkgs-26.05-darwin";

    mac-bundler = {
      url = "path:./nix-dylibbundler";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      nixpkgs-darwin,
      mac-bundler,
      git-hooks,
      self,
    }:
    let
      # Linux systems are here so GitHub's ubuntu-latest runners can evaluate the
      # flake and run nvfetcher in the daily update workflow.
      # Builds run on aarch64-darwin and target x86_64-darwin (targetPkgs),
      # so x86_64-darwin is deliberately not a host system here.
      systems = [
        "aarch64-darwin"
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      # Expose the hooks as flake checks so `nix flake check` works naturally
      checks = forAllSystems (
        system:
        let
          buildPkgs = import nixpkgs { inherit system; };
        in
        {
          pre-commit-check = git-hooks.lib.${system}.run {
            src = ./.;
            hooks = {
              nixfmt.enable = true;

              actionlint.enable = true;

              rumdl = {
                enable = true;
                name = "Markdown Lint Check (rumdl)";
                entry = "${buildPkgs.rumdl}/bin/rumdl check";
                types = [ "markdown" ];
                pass_filenames = false;
              };

              reuse = {
                enable = true;
                name = "SPDX License Check";
                entry = "${buildPkgs.reuse}/bin/reuse lint";
                pass_filenames = false;
              };
            };
          };
        }
      );

      # Wine builds only on aarch64-darwin; the other systems exist for the dev shell
      packages = forAllSystems (
        system:
        nixpkgs.lib.optionalAttrs (system == "aarch64-darwin") (
          let
            pkgs-aarch64 = nixpkgs.legacyPackages.${system};
            nur = import ./default.nix {
              pkgs = pkgs-aarch64;
              pkgs-x86_64 = nixpkgs-darwin.legacyPackages.x86_64-darwin;
              nix-dylibbundler = mac-bundler.packages.${system}.default;
              stdenv = ccacheStdenv;
            };

            # Every Wine compile goes through ccache: nixpkgs' ccacheStdenv, configured as
            # on https://wiki.nixos.org/wiki/CCache. The cache lives outside the store, so
            # builds fail until it exists. Create it once with:
            #   sudo mkdir -m0770 -p /nix/var/cache/ccache
            #   sudo chown root:nixbld /nix/var/cache/ccache
            # With the daemon's sandbox on, also add it to extra-sandbox-paths in nix.conf.
            ccacheStdenv = pkgs-aarch64.ccacheStdenv.override {
              extraConfig = ''
                export CCACHE_COMPRESS=1
                export CCACHE_SLOPPINESS=random_seed
                export CCACHE_DIR="/nix/var/cache/ccache"
                export CCACHE_UMASK=007
                # Each build runs in a fresh /nix/var/nix/builds/nix-* dir, so hash paths
                # relative to it; otherwise nearly every compile misses
                export CCACHE_BASEDIR="$NIX_BUILD_TOP"
                export CCACHE_NOHASHDIR=1
                if [ ! -d "$CCACHE_DIR" ]; then
                  echo "====="
                  echo "Directory '$CCACHE_DIR' does not exist"
                  echo "Please create it with:"
                  echo "  sudo mkdir -m0770 -p '$CCACHE_DIR'"
                  echo "  sudo chown root:nixbld '$CCACHE_DIR'"
                  echo "====="
                  exit 1
                fi
                if [ ! -w "$CCACHE_DIR" ]; then
                  echo "====="
                  echo "Directory '$CCACHE_DIR' is not accessible for user $(whoami)"
                  echo "Please verify its access permissions"
                  echo "====="
                  exit 1
                fi
              '';
            };
          in
          nur
        )
      );

      devShells = forAllSystems (
        system:
        let
          buildPkgs = import nixpkgs { inherit system; };
        in
        {
          default = buildPkgs.mkShell {
            name = "wow64-dev-env";

            packages = with buildPkgs; [
              bashInteractive
              nvfetcher
              git
              python3
            ];

            shellHook = ''
              ${self.checks.${system}.pre-commit-check.shellHook}
            '';
          };
        }
      );
    };
}
