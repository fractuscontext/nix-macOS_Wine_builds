# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

# Every Wine release, as two packages:
#   wine_<major>_<minor>          unpatched
#   wine_<major>_<minor>-patched  with DXMT and every patch in pkgs/wine-patches that applies
# wine-unstable and wine-unstable-patched are the newest release.
{
  pkgs,
  pkgs-x86_64,
  stdenv,
  stdenvArm64,
  fex,
  # DXMT for x86_64 Wine, and the one for ARM64 Wine
  dxmtPrebuilt,
  dxmtFromSource,
}:

let
  inherit (pkgs) lib;

  # 11.23 moved from x86_64 Wine under Rosetta to native ARM64 Wine
  isArm64 = version: lib.versionAtLeast version "11.23";

  # Oldest first: pkgs/wine-releases.json, then the newest one, which nvfetcher keeps up to date
  newestSource = (pkgs.callPackage ../_sources/generated.nix { }).wine;
  releases =
    map (r: {
      inherit (r) version;
      src = pkgs.fetchurl { inherit (r) url hash; };
    }) (lib.importJSON ../pkgs/wine-releases.json)
    ++ [ { inherit (newestSource) version src; } ];

  build =
    { version, src }:
    if isArm64 version then
      pkgs.callPackage ../pkgs/wine_11_23 {
        pkgs-aarch64 = pkgs;
        stdenv = stdenvArm64;
        dxmt = pkgs.symlinkJoin {
          name = "dxmt-arm64";
          paths = [
            dxmtFromSource.arm64
            dxmtFromSource.i386
          ];
        };
        inherit
          fex
          version
          src
          ;
      }
    else
      pkgs.callPackage ../pkgs/wine_11_0 {
        pkgs-aarch64 = pkgs;
        dxmt = dxmtPrebuilt;
        inherit
          pkgs-x86_64
          stdenv
          version
          src
          ;
      };
  wines = map build releases;

  # Patches that no longer apply to a new release are skipped
  patch = wine: (wine.tryPatches (ps: ps.all)).overrideAttrs { pname = "wine-patched"; };

  packagesFor = name: wine: {
    ${name} = wine;
    "${name}-patched" = patch wine;
  };
in
{
  packages =
    lib.mergeAttrsList (
      lib.zipListsWith (
        release: packagesFor "wine_${lib.replaceStrings [ "." ] [ "_" ] release.version}"
      ) releases wines
    )
    // packagesFor "wine-unstable" (lib.last wines);

  newestArm64 = lib.last wines;
  newestX86_64 = lib.last (lib.filter (w: !isArm64 w.version) wines);
}
