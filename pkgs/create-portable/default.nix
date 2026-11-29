# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# `create-portable -i STORE_PATH -o FILE.zip`: zips a wine-darwin build with its
# dylibs bundled, so it runs outside Nix (see create-portable.sh).
{
  lib,
  writeShellApplication,
  coreutils,
  findutils,
  zip,
  darwin,
  pkgs-x86_64,
  nix-dylibbundler,
  # The x86_64 libraries Wine links against (wine-darwin's passthru.targetDeps)
  wineDeps,
}:

let
  # Loaded at runtime by GStreamer and GnuTLS rather than linked by Wine
  pluginDeps = with pkgs-x86_64; [
    gst_all_1.gst-plugins-good
    gst_all_1.gst-plugins-bad
    gst_all_1.gst-plugins-ugly
    gst_all_1.gst-libav
    gmp
    p11-kit
    bzip2
    libidn2
    libtasn1
  ];
in
writeShellApplication {
  name = "create-portable";

  runtimeInputs = [
    coreutils
    findutils
    zip
    nix-dylibbundler
  ];

  # Bundler and install_name_tool run natively; only the bundled libs are x86_64
  text = ''
    bundlerPkgs=(${lib.escapeShellArgs (map lib.getLib (wineDeps ++ pluginDeps))})
    installNameTool=${darwin.cctools}/bin/install_name_tool
  ''
  + builtins.readFile ./create-portable.sh;

  meta = {
    description = "Zip a wine-darwin build with its dylibs bundled, so it runs outside Nix";
    platforms = [ "aarch64-darwin" ];
  };
}
