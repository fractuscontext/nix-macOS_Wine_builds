# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

# Every package in this repo. The flake calls this file and passes the arguments below.
{
  pkgs ? import <nixpkgs> { },
  # Packages for x86_64 macOS, which nixpkgs dropped after 26.05
  pkgs-x86_64 ? throw "default.nix: pass pkgs-x86_64, an x86_64-darwin package set from nixpkgs 26.05 or earlier (e.g. nixpkgs-26.05-darwin)",
  # The packages of the flakes in ./nix-dylibbundler and ./xcrun-metal
  nix-dylibbundler ? null,
  xcrun-metal ? throw "default.nix: pass xcrun-metal, the package of the flake in ./xcrun-metal",
  # The compiler Wine is built with; pass a ccacheStdenv to build through ccache
  stdenv ? pkgs.stdenv,
  # The compiler for ARM64 Wine, which needs clang 23 or later. Older versions pass the wrong
  # arguments when ARM64EC code calls a variadic function through x86_64 code. Wine's first RPC
  # call to its service manager does that, so 64-bit x86 programs crashed when they loaded
  # secur32.dll ("Secur32.dll" failed to initialize).
  # Fixed in https://github.com/llvm/llvm-project/pull/208453
  # Same error on Linux: https://github.com/FEX-Emu/FEX/discussions/6013
  stdenvArm64 ? pkgs.llvmPackages_23.stdenv,
  # Shell code that sets up ccache (nix/ccache-config.nix), to build DXMT through it too
  ccacheConfig ? null,
}:

let
  inherit (pkgs) lib;

  # Fills in each package's arguments by name, from nixpkgs and from the packages below
  callPackage = lib.callPackageWith (pkgs // packages);

  # See nix/wine.nix for the Wine packages
  wine = import ./nix/wine.nix {
    inherit
      pkgs
      pkgs-x86_64
      stdenv
      stdenvArm64
      ;
    fex = packages.fex_2611;
    dxmtPrebuilt = packages.dxmt_0_80;
    dxmtFromSource = packages.dxmt_0_81;
  };

  packages =
    wine.packages
    // {
      # DXMT runs Direct3D 10 and 11 on Metal: upstream's prebuilt release, and a newer
      # version built from source that also works on ARM64 Wine
      dxmt_0_80 = callPackage ./pkgs/dxmt_0_80 { };
      dxmt_0_81 = callPackage ./pkgs/dxmt_0_81 { inherit ccacheConfig; };

      # What DXMT is built with: a Metal shader compiler, a Windows compiler that supports
      # ARM64EC, and LLVM 15 for each kind of Mac
      inherit xcrun-metal;
      mingw-w64 = callPackage ./pkgs/mingw-w64 { };
      llvm-mingw = callPackage ./pkgs/llvm-mingw { };
      llvm_15-arm64 = callPackage ./pkgs/llvm_15 {
        arch = "arm64";
        inherit (pkgs.llvmPackages) compiler-rt;
      };
      llvm_15-x86_64 = callPackage ./pkgs/llvm_15 {
        arch = "x86_64";
        inherit (pkgs-x86_64.llvmPackages) compiler-rt;
      };

      # FEX runs x86 programs on ARM64 Wine
      fex_2611 = callPackage ./pkgs/fex_2611 { };
      create-portable-fex = callPackage ./pkgs/create-portable-fex { fex = packages.fex_2611; };

      # Tools
      wine-checks-wrapper = callPackage ./pkgs/wine-checks-wrapper { };
      amfi-allow = callPackage ./pkgs/amfi-allow { };
    }
    // lib.optionalAttrs (nix-dylibbundler != null) {
      create-portable = callPackage ./pkgs/create-portable {
        inherit pkgs-x86_64 nix-dylibbundler;
        pkgs-aarch64 = pkgs;
        x86_64WineDeps = wine.newestX86_64.targetDeps;
        aarch64WineDeps = wine.newestArm64.targetDeps;
        x86_64VulkanDriver = wine.newestX86_64.vulkanDriver;
        aarch64VulkanDriver = wine.newestArm64.vulkanDriver;
      };
    };
in
packages
