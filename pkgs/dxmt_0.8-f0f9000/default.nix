# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

# DXMT built from source at upstream commit f0f9000, following DXMT's own CI and nixpkgs'
# dxmt package (https://github.com/NixOS/nixpkgs/pull/519111). The package has every
# architecture, and dxmt.x86_64, dxmt.i386 and dxmt.arm64 have one each. They consist of:
#   Windows DLLs, such as d3d11.dll   compiled by llvm-mingw
#   winemetal.so, which calls Metal   compiled by llvm_15's clang, and includes LLVM 15
#   Metal shaders                     compiled by xcrun-metal, which needs sandbox = false
{
  lib,
  stdenvNoCC,
  callPackage,
  fetchFromGitHub,
  runCommand,
  symlinkJoin,
  meson,
  ninja,
  python3,
  tinyxxd,
  sqlite,
  darwin,
  # From this repo
  llvm-mingw,
  llvm_15-arm64,
  llvm_15-x86_64,
  wine_11_22,
  wine_11_23,
  xcrun-metal,
}:

let
  # DXMT's build runs `xcrun metal` to compile shaders
  xcrun = runCommand "xcrun" { } ''
    mkdir -p $out/bin
    ln -s ${lib.getExe xcrun-metal} $out/bin/xcrun
  '';

  arm64Wine = callPackage ./wine-sdk.nix {
    inherit llvm-mingw;
    wine = wine_11_23;
  };

  build =
    {
      crossFile,
      wine,
      llvm,
      mesonFlags ? [ ],
    }:
    stdenvNoCC.mkDerivation {
      pname = "dxmt_0.8-${lib.removeSuffix ".txt" crossFile}";
      version = "f0f9000";

      src = fetchFromGitHub {
        owner = "3Shain";
        repo = "dxmt";
        rev = "f0f9000034f5c67d20798784df0cf53d9db6976d";
        hash = "sha256-uPRQ3wVhX+J/QLEseCkIkCRr1YUDql1Yua6PfqjaEqA=";
        fetchSubmodules = true;
      };

      patches = [
        # Chromium/CEF's GPU process draws into a window of the browser process
        ./cross-process-swapchain.patch
        # Chromium's GPU process aborts on the driver version DXMT reports
        ./driver-version.patch
        ./shaders-from-source.patch
        ./nix-build.patch
      ];

      nativeBuildInputs = [
        xcrun
        meson
        ninja
        python3
        tinyxxd
        darwin.cctools
        darwin.sigtool
        llvm-mingw
      ];

      # The compiler for the macOS side; crossFile names the one for Windows
      env = {
        CC_FOR_BUILD = "${llvm.clang}/bin/clang";
        CXX_FOR_BUILD = "${llvm.clang}/bin/clang++";
      };

      mesonBuildType = "release";
      mesonFlags = [
        "--cross-file=${crossFile}"
        "-Dstrip=true"
        "-Dwine_install_path=${wine}"
        "-Dnative_llvm_path=${llvm}"
        # nixpkgs' SDK leaves out SQLite, which macOS has
        "-Dbuild.c_args=-I${lib.getDev sqlite}/include"
        "-Dbuild.cpp_link_args=-L${./sqlite}"
      ]
      ++ mesonFlags;

      # Stripping winemetal.so broke its signature
      postInstall = ''
        find $out -name '*.a' -delete
        find $out -name winemetal.so -exec codesign -f -s - {} \;
      '';

      # Already stripped, and for other systems than the one building
      dontFixup = true;

      meta = {
        description = "Metal-based Direct3D 10/11 translation layer for Wine, built from source";
        homepage = "https://github.com/3Shain/dxmt";
        license = lib.licenses.lgpl21Plus;
        sourceProvenance = [ lib.sourceTypes.fromSource ];
        platforms = [ "aarch64-darwin" ];
      };
    };

  nvidiaApis = [
    "-Denable_nvapi=true"
    "-Denable_nvngx=true"
  ];

  archs = {
    x86_64 = build {
      crossFile = "build-win64.txt";
      wine = wine_11_22;
      llvm = llvm_15-x86_64;
      mesonFlags = nvidiaApis;
    };
    # Only Windows DLLs, so it doesn't matter which Wine and LLVM these are
    i386 = build {
      crossFile = "build-win32.txt";
      wine = arm64Wine;
      llvm = llvm_15-arm64;
    };
    arm64 = build {
      crossFile = "build-arm64ec.txt";
      wine = arm64Wine;
      llvm = llvm_15-arm64;
      mesonFlags = nvidiaApis;
    };
  };
in
symlinkJoin {
  name = "dxmt_0.8-f0f9000";
  paths = lib.attrValues archs;
  passthru = archs;
  inherit (archs.arm64) meta;
}
