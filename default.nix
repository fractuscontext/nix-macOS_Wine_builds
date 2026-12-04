# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

# NUR-style entry point: every package in pkgs/, called with one nixpkgs (the
# aarch64-darwin build host). The flake passes everything below; create-portable only
# appears when nix-dylibbundler is passed.
#
# Packages:
#   wine_<major>_<minor>          every Wine release, with DXMT where it applies
#   wine_<major>_<minor>-patched  the same plus every optional patch that applies
#   wine-unstable[-patched]       the newest release
#   fex_2611, create-portable-fex FEX, and a zip of it for ARM64 Wine outside Nix
#   llvm_15-x86_64, llvm_15-arm64 LLVM 15 static libraries, which DXMT links
#   mingw-w64, llvm-mingw         Windows C runtime and compiler, with ARM64EC support
#   xcrun-metal                   Metal shader compiler that doesn't need Xcode
#   wine-checks-wrapper, create-portable
#   amfi-allow                    run a restricted-entitlement binary with AMFI on (cdhash allowlist)
# These are what the release zips wine-<version>.zip and wine-<version>-patched.zip
# contain. Other optional patches (pkgs/wine-patches) are added with withPatches.
{
  pkgs ? import <nixpkgs> { },
  # Required by the x86_64 recipe: nixpkgs dropped x86_64-darwin after 26.05, so pass a
  # release that still has it, as the flake does with nixpkgs-26.05-darwin
  pkgs-x86_64 ? throw "default.nix: pass pkgs-x86_64, an x86_64-darwin package set from nixpkgs 26.05 or earlier (e.g. nixpkgs-26.05-darwin)",
  nix-dylibbundler ? null,
  # Metal shader compiler that doesn't need Xcode
  xcrun-metal ? throw "default.nix: pass xcrun-metal, the package of the flake in ./xcrun-metal",
  # The stdenv Wine takes its compiler from; pass a ccacheStdenv to build through ccache
  stdenv ? pkgs.stdenv,
}:

let
  inherit (pkgs) lib;
  inherit (import ./nix/version-ranges.nix { inherit lib; }) accepts range;

  # Releases, oldest first: every entry of pkgs/wine-releases.json, then the newest one
  # from nvfetcher's pin (_sources/generated.nix)
  upstream = (pkgs.callPackage ./_sources/generated.nix { }).wine;
  releases =
    map (r: {
      inherit (r) version;
      src = pkgs.fetchurl { inherit (r) url hash; };
    }) (lib.importJSON ./pkgs/wine-releases.json)
    ++ [ { inherit (upstream) version src; } ];

  # Recipes: one folder per change in how Wine is built, named after its first release
  recipes = [
    {
      # x86_64 under Rosetta
      package = ./pkgs/wine_11_0;
      ranges = [ (range "11.0" "11.23") ];
    }
    {
      # Native ARM64, which 11.23 added
      package = ./pkgs/wine_11_23;
      ranges = [ (range "11.23" null) ];
    }
  ];

  # FEX's x86 emulator DLLs for the ARM64 recipe: libarm64ecfex.dll (x86_64) and
  # libwow64fex.dll (32-bit x86)
  fex = pkgs.callPackage ./pkgs/fex_2611 { };

  # Windows toolchain that can build ARM64EC, which nixpkgs' own can't yet
  mingw-w64 = pkgs.callPackage ./pkgs/mingw-w64 { };
  llvm-mingw = pkgs.callPackage ./pkgs/llvm-mingw { inherit mingw-w64; };

  # LLVM 15 static libraries for a macOS architecture, whose package set has clang's runtime
  llvm_15 =
    arch: archPkgs:
    pkgs.callPackage ./pkgs/llvm_15 {
      inherit arch;
      inherit (archPkgs.llvmPackages) compiler-rt;
    };

  # Builds a release with the recipe that accepts it. Each recipe only gets the
  # arguments it asks for, so the ARM64 one never forces the x86_64-darwin package set
  mkWine =
    release:
    let
      recipe =
        (lib.findFirst (accepts release.version)
          (throw "default.nix: no recipe accepts Wine ${release.version}; widen a recipe's range or add a pkgs/wine_11_<minor> recipe")
          recipes
        ).package;
    in
    pkgs.callPackage recipe (
      lib.intersectAttrs (lib.functionArgs (import recipe)) {
        pkgs-aarch64 = pkgs;
        inherit pkgs-x86_64 stdenv fex;
        inherit (release) version src;
      }
    );

  wines = map mkWine releases;

  # wine_<major>_<minor> carries DXMT where it applies (11.19 to 11.22), and -patched
  # tries every optional patch in range, DXMT first as the patches were checked, and
  # skips the ones that don't apply (tryPatches), so a new release needs no range edits
  isDxmt = p: p.name == "dxmt";
  plain = w: (w.withPatches (ps: lib.filter isDxmt ps.all)).overrideAttrs { pname = "wine"; };
  patched =
    w:
    (w.tryPatches (ps: lib.filter isDxmt ps.all ++ lib.filter (p: !isDxmt p) ps.all)).overrideAttrs {
      pname = "wine-patched";
    };
  attrName = w: "wine_${lib.replaceStrings [ "." ] [ "_" ] w.version}";

  # create-portable bundles the libraries of each architecture: the newest x86_64
  # release (the last one DXMT accepts) and the newest release (ARM64)
  x86_64Wine =
    lib.findFirst (w: lib.elem "dxmt" w.availablePatches)
      (throw "default.nix: no Wine release accepts the dxmt patch; check pkgs/wine-patches/dxmt/meta.nix")
      (lib.reverseList wines);
  newest = lib.last wines;
in

lib.listToAttrs (
  lib.concatMap (w: [
    (lib.nameValuePair (attrName w) (plain w))
    (lib.nameValuePair "${attrName w}-patched" (patched w))
  ]) wines
)
// {
  wine-unstable = plain newest;
  wine-unstable-patched = patched newest;

  llvm_15-x86_64 = llvm_15 "x86_64" pkgs-x86_64;
  llvm_15-arm64 = llvm_15 "arm64" pkgs;

  inherit mingw-w64 llvm-mingw xcrun-metal;

  fex_2611 = fex;
  create-portable-fex = pkgs.callPackage ./pkgs/create-portable-fex { inherit fex; };
  wine-checks-wrapper = pkgs.callPackage ./pkgs/wine-checks-wrapper { };
  amfi-allow = pkgs.callPackage ./pkgs/amfi-allow { };
}
// lib.optionalAttrs (nix-dylibbundler != null) {
  # Every release of an architecture links the same libraries, so one script serves them all
  create-portable = pkgs.callPackage ./pkgs/create-portable {
    inherit pkgs-x86_64 nix-dylibbundler;
    pkgs-aarch64 = pkgs;
    x86_64WineDeps = x86_64Wine.targetDeps;
    aarch64WineDeps = newest.targetDeps;
    x86_64VulkanDriver = x86_64Wine.vulkanDriver;
    aarch64VulkanDriver = newest.vulkanDriver;
  };
}
