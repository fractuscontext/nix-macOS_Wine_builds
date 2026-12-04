# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

# MinGW-w64's headers and C runtime (ucrt) for i686, x86_64 and ARM64. The ARM64 libraries
# are ARM64X, which is aarch64 and ARM64EC in one, and need clang 23. nixpkgs' mingw_w64 has
# no ARM64EC platform yet; once it does, it can replace this package.
#
# Laid out as clang expects of a sysroot: $out/<triple>/{include,lib}
{
  lib,
  stdenv,
  fetchFromGitHub,
  llvmPackages_23,
}:

let
  inherit (llvmPackages_23) clang-unwrapped lld llvm;

  # Each architecture, with the configure flags of llvm-mingw's build-mingw-w64.sh
  archs = {
    i686 = "--enable-lib32 --disable-lib64";
    x86_64 = "--disable-lib32 --enable-lib64";
    aarch64 = "--disable-lib32 --disable-lib64 --enable-libarm64 --enable-arm64x";
  };
in
stdenv.mkDerivation {
  pname = "mingw-w64";
  version = "14.0.0-unstable-2026-09-07";

  src = fetchFromGitHub {
    owner = "mingw-w64";
    repo = "mingw-w64";
    # MINGW_W64_VERSION in llvm-mingw's build-mingw-w64.sh
    rev = "9f55f4a2d3b9783dab76d9808be3d6279b99ec2a";
    hash = "sha256-9MsWySSTOHWggmlZrVZuu2JWd3XFPVT6n30goOx7cUY=";
  };

  # clang runs llvm-objcopy to combine the two halves of an ARM64X object
  nativeBuildInputs = [
    lld
    llvm
  ];

  dontConfigure = true;
  enableParallelBuilding = true;

  buildPhase = ''
    runHook preBuild
    # stdenv's macOS tools, which configure would prefer to the Windows ones
    unset CC CXX LD AR AS NM RANLIB STRIP OBJCOPY OBJDUMP SIZE STRINGS

    mkdir build-headers
    (cd build-headers
      ../mingw-w64-headers/configure --prefix=$out/generic-w64-mingw32 --enable-idl \
        --with-default-win32-winnt=0x601 --with-default-msvcrt=ucrt
      make install)

    tools=$PWD/tools
    mkdir $tools
    export PATH=$tools:$PATH
  ''
  + lib.concatStrings (
    lib.mapAttrsToList (arch: flags: ''
      triple=${arch}-w64-mingw32
      mkdir -p $out/$triple
      ln -s ../generic-w64-mingw32/include $out/$triple/include
      # llvm-dlltool takes the architecture from the name it's called by
      for tool in ar dlltool nm ranlib strip; do ln -s ${llvm}/bin/llvm-$tool $tools/$triple-$tool; done

      mkdir build-${arch}
      (cd build-${arch}
        ../mingw-w64-crt/configure --host=$triple --prefix=$out/$triple ${flags} \
          --with-default-msvcrt=ucrt --enable-silent-rules --enable-cfguard \
          CC="${clang-unwrapped}/bin/clang --target=$triple --sysroot=$out -fuse-ld=lld"
        make -j$NIX_BUILD_CORES
        make install)

      # clang's driver adds these, but their functions are in the runtime
      llvm-ar rcs $out/$triple/lib/libssp.a
      llvm-ar rcs $out/$triple/lib/libssp_nonshared.a
    '') archs
  )
  + ''
    # clang looks for ARM64EC under its own name, and the ARM64X libraries serve both
    ln -s aarch64-w64-mingw32 $out/arm64ec-w64-mingw32
    runHook postBuild
  '';

  dontInstall = true;
  # Windows libraries, which the host's strip would damage
  dontStrip = true;

  meta = {
    description = "MinGW-w64 headers and C runtime, with ARM64X libraries";
    homepage = "https://www.mingw-w64.org/";
    license = lib.licenses.zpl21;
    platforms = [ "aarch64-darwin" ];
  };
}
