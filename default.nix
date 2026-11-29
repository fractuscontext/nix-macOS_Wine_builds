# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# NUR-style entry point: every package in pkgs/, called with one nixpkgs (the
# aarch64-darwin build host). wine-darwin also takes an x86_64-darwin package set
# for the Intel libraries and SDK. create-portable needs the nix-dylibbundler package,
# so it only appears when that is passed in (the flake does).
#
# Wine releases come from two places: the newest one is nvfetcher's wine-darwin pin
# (_sources/generated.nix), and every earlier one is an entry of
# pkgs/wine-darwin/releases.json. Each release is exported as wine_11_<minor>-darwin,
# plus wine_11_<minor>-darwin-dxmt when a DXMT patcher accepts it (see
# pkgs/wine-darwin-dxmt/default.nix); the newest is also plain wine-darwin.
{
  pkgs ? import <nixpkgs> { },
  # Required: nixpkgs dropped x86_64-darwin after 26.05 (pkgsx86_64Darwin is gone from
  # unstable), so pass a release that still has it, as the flake does with
  # `nixpkgs-26.05-darwin.legacyPackages.x86_64-darwin`
  pkgs-x86_64 ? throw "default.nix: pass pkgs-x86_64, an x86_64-darwin package set from nixpkgs 26.05 or earlier (e.g. nixpkgs-26.05-darwin)",
  nix-dylibbundler ? null,
  # The stdenv wine-darwin takes its compiler from; pass a ccacheStdenv to build it
  # (and every variant on top of it) through ccache
  stdenv ? pkgs.stdenv,
}:

let
  inherit (pkgs) lib;

  upstream = (pkgs.callPackage ./_sources/generated.nix { }).wine-darwin;

  releases =
    map (release: {
      inherit (release) version;
      src = pkgs.fetchurl { inherit (release) url hash; };
    }) (lib.importJSON ./pkgs/wine-darwin/releases.json)
    ++ [ { inherit (upstream) version src; } ];

  mkWine =
    release:
    pkgs.callPackage ./pkgs/wine-darwin {
      pkgs-aarch64 = pkgs;
      inherit pkgs-x86_64 stdenv;
      inherit (release) version src;
    };

  # null when no DXMT patcher accepts this Wine release (see pkgs/wine-darwin-dxmt)
  mkDxmt = wine-darwin: pkgs.callPackage ./pkgs/wine-darwin-dxmt { inherit wine-darwin; };

  # wine_11_22-darwin, wine_11_22-darwin-dxmt, ...
  versioned = lib.listToAttrs (
    lib.concatMap (
      release:
      let
        name = "wine_${lib.replaceStrings [ "." ] [ "_" ] release.version}-darwin";
        wine = mkWine release;
        dxmt = mkDxmt wine;
      in
      [ (lib.nameValuePair name wine) ]
      ++ lib.optional (dxmt != null) (lib.nameValuePair "${name}-dxmt" dxmt)
    ) releases
  );

  # The newest release always gets wine-darwin-dxmt; when no patcher accepts it yet,
  # using it fails with a message saying so
  wine-darwin = mkWine (lib.last releases);
  wine-darwin-dxmt =
    let
      dxmt = mkDxmt wine-darwin;
    in
    if dxmt != null then
      dxmt
    else
      throw "wine-darwin-dxmt: no DXMT patcher accepts Wine ${wine-darwin.version}; check the patches against it and widen a patcher's minWine/maxWine range (or add a patcher) in pkgs/wine-darwin-dxmt/default.nix";
in
versioned
// {
  inherit wine-darwin wine-darwin-dxmt;
  winetest-wrapper = pkgs.callPackage ./pkgs/winetest-wrapper { };
}
// lib.optionalAttrs (nix-dylibbundler != null) {
  # Every release links the same libraries, so one script serves them all
  create-portable = pkgs.callPackage ./pkgs/create-portable {
    inherit pkgs-x86_64 nix-dylibbundler;
    wineDeps = wine-darwin.targetDeps;
  };
}
