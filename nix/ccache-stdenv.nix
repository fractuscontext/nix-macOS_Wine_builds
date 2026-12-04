# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

# The stdenv every Wine compile goes through: nixpkgs' ccacheStdenv, configured as on
# https://wiki.nixos.org/wiki/CCache. The cache lives outside the store, so builds
# fail until it exists. Create it once with:
#   sudo mkdir -m0770 -p /nix/var/cache/ccache
#   sudo chown root:nixbld /nix/var/cache/ccache
# With the daemon's sandbox on, also add it to extra-sandbox-paths in nix.conf.
{ ccacheStdenv, stdenv }:

ccacheStdenv.override {
  inherit stdenv;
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
}
