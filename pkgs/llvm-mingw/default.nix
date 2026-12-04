# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

# llvm-mingw, a Windows toolchain with ARM64X support, around nixpkgs' clang and the
# mingw-w64 package: its own scripts install the <triple>-gcc style commands and build
# compiler-rt's builtins, libunwind and libc++ from source.
{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  python3,
  llvmPackages_23,
  mingw-w64,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "llvm-mingw";
  version = "20260908";

  src = fetchFromGitHub {
    owner = "mstorsjo";
    repo = "llvm-mingw";
    tag = finalAttrs.version;
    hash = "sha256-WSlWgrpan+BD4nOjt2wr4nyer49NKxFj7t3wM3sqyr0=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    python3
  ];

  dontConfigure = true;

  env.TOOLCHAIN_ARCHS = "i686 x86_64 aarch64 arm64ec";

  # The scripts use the source folder they find here instead of cloning it
  postPatch = ''
    patchShebangs .
    cp -r ${llvmPackages_23.llvm.monorepoSrc} llvm-project
    chmod -R u+w llvm-project
  '';

  buildPhase = ''
    runHook preBuild
    export CORES=$NIX_BUILD_CORES
    # Only for the scripts to find: the host's own clang stays first on PATH
    export PATH=$PATH:${
      lib.makeBinPath [
        llvmPackages_23.lld
        llvmPackages_23.llvm
      ]
    }
    cp -r ${mingw-w64} $out
    chmod -R u+w $out
    CC=cc ./install-wrappers.sh $out --host-clang=${llvmPackages_23.clang-unwrapped}/bin/clang
    # stdenv's macOS tools, which configure would prefer to the Windows ones
    unset CC CXX LD AR AS NM RANLIB STRIP OBJCOPY OBJDUMP SIZE STRINGS
    ./build-compiler-rt.sh $out
    ./build-libcxx.sh $out --disable-shared
    # Find lld and llvm-objcopy next to this clang, rather than next to nixpkgs' or on PATH
    substituteInPlace $out/bin/clang --replace-fail ' --sysroot=' ' -B"$sr"/bin --sysroot='
    # nixpkgs' clang has no clang-scan-deps for these to run
    rm $out/bin/*-clang-scan-deps
    runHook postBuild
  '';

  dontInstall = true;
  # Windows libraries, which the host's strip would damage
  dontStrip = true;

  meta = {
    description = "LLVM-based MinGW-w64 toolchain with ARM64X support";
    homepage = "https://github.com/mstorsjo/llvm-mingw";
    license = lib.licenses.isc;
    platforms = [ "aarch64-darwin" ];
  };
})
