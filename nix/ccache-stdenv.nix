# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

# The stdenv of the flake's ccache.* packages: nixpkgs' ccacheStdenv, configured as on
# https://wiki.nixos.org/wiki/CCache. The cache lives outside the store, so builds
# fail until it exists. Create it once with:
#   sudo mkdir -m0770 -p /nix/var/cache/ccache
#   sudo chown root:nixbld /nix/var/cache/ccache
# With the daemon's sandbox on, also add it to extra-sandbox-paths in nix.conf.
{ ccacheStdenv, stdenv }:

ccacheStdenv.override {
  inherit stdenv;
  extraConfig = import ./ccache-config.nix;
}
