# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

# How everything that goes through ccache sets it up: shell code that runs before ccache
''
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
''
