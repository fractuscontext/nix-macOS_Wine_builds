# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# FEX's WoW64 DLL for ARM64 Wine, libwow64fex.dll, which runs 32-bit x86 programs in
# place of Windows' xtajit.dll. Installed to lib/wine/aarch64-windows, next to Wine's
# own DLLs.
#
# Call with pkgsCross.mingw-ucrt-aarch64 (default.nix does), nixpkgs' aarch64-w64-mingw32
# cross toolchain, in the same way the first Wine recipe used pkgsCross.mingwW64.
# nixpkgs has no arm64ec target, so libarm64ecfex.dll (x86_64 programs) isn't built
# yet. FEX's Unix side library is left out: it only wraps Linux prctl calls, and the
# DLL works without it.
{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchpatch,
  cmake,
  ninja,
  python3,
  windows,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "fex-wow64";
  version = "2611.1";

  src = fetchFromGitHub {
    owner = "FEX-Emu";
    repo = "FEX";
    tag = "FEX-${finalAttrs.version}";
    hash = "sha256-+0h3cpHgLhkOZpp1IYF5fNWfgIoZ4vKGzNmctXAfzAI=";

    # Only the submodules this build uses, as in nixpkgs' fex package; the test
    # binary repositories alone are hundreds of MB
    leaveDotGit = true;
    postFetch = ''
      cd $out
      git reset
      git submodule update --init --depth 1 \
        External/Vulkan-Headers \
        External/drm-headers \
        External/fmt \
        External/range-v3 \
        External/rpmalloc \
        External/unordered_dense \
        External/vixl \
        External/xxhash \
        Source/Common/cpp-optparse
      find . -name .git -print0 | xargs -0 rm -rf
      rm -r External/vixl/src/aarch32 External/vixl/test
    '';
  };

  # From FEX's main branch after 2611.1, until the next release has them
  patches = [
    # WOW64: Enable AVX support. 2611.1 still turns AVX off for 32-bit programs; this
    # passes the YMM registers through the XState area Wine 11.23 added
    (fetchpatch {
      url = "https://github.com/FEX-Emu/FEX/commit/5009290f7b3d9e4c806c4a264fc03479c0914d9d.patch";
      hash = "sha256-ln0/TihxA6zxomnI7njCKrYpyOmcGku0/Yug2sQomfQ=";
    })
    # WINE: Fixes race on TerminateProcess. Wine's SIGQUIT could kill threads while
    # they held FEX's locks
    (fetchpatch {
      url = "https://github.com/FEX-Emu/FEX/commit/71444c94bf15460350bd06a4654bd03a1007a0b0.patch";
      hash = "sha256-8XyS2ihO9awxMKC7fPNXxTdGfhu6fSucSSplhLlangw=";
    })
    # Wow64: Fixes incorrect zext on syscalls. Some syscalls, Unix calls in
    # particular, returned garbage in the upper bits (FEX issue #6145)
    (fetchpatch {
      url = "https://github.com/FEX-Emu/FEX/commit/07a51e7f6b28314647d9a58553d4ff073276960c.patch";
      hash = "sha256-VEfI4FXzZKRhZrwWKDgzKzdkFi664znGaLQ0o5q8HzQ=";
    })
    # Fixes allocator bug. Three files used the wrong fmt::format and so the wrong
    # allocator
    (fetchpatch {
      url = "https://github.com/FEX-Emu/FEX/commit/14a01eff70a98b16c1b36be316352ad3d3d99ceb.patch";
      hash = "sha256-v9kBCaLAHnnfw9xBIm+XAqNHhuQafVklmrHkoWgLT/E=";
    })
  ];

  nativeBuildInputs = [
    cmake
    ninja
    python3
  ];

  # winpthreads, for sched.h and pthread.h; llvm-mingw, which FEX's CI uses, ships it
  # by default. nixpkgs' build of it fails for aarch64 because llvm-windres doesn't
  # get the mingw-w64 include path for its version resource (winver.h)
  buildInputs = [
    (windows.pthreads.overrideAttrs {
      env.RCFLAGS = "-I${windows.mingw_w64_headers}/include";
    })
  ];

  # FEX links its DLL with -nostdlib and its own CRT, which covers what llvm-mingw's
  # libc++ needs. nixpkgs' libc++ also imports these two from the ucrt (in its
  # number formatting), so add them to FEX's CRT; the "C" locale is the only one
  postPatch = ''
    cat >> Source/Windows/Common/CRT/String.cpp <<'EOF'

    DLLEXPORT_FUNC(int, _isdigit_l, (int C, _locale_t)) {
      return C >= '0' && C <= '9';
    }

    DLLEXPORT_FUNC(int, _isxdigit_l, (int C, _locale_t)) {
      return (C >= '0' && C <= '9') || (C >= 'a' && C <= 'f') || (C >= 'A' && C <= 'F');
    }
    EOF
  '';

  # Flags from FEX's .github/workflows/wine_build
  cmakeFlags = [
    (lib.cmakeFeature "CMAKE_INSTALL_LIBDIR" "lib/wine/aarch64-windows")
    # CMake's C++20 module scan runs clang-scan-deps without the cross wrapper's
    # include paths, and FEX uses no modules
    (lib.cmakeBool "CMAKE_CXX_SCAN_FOR_MODULES" false)
    (lib.cmakeBool "FMT_MODULE" false)
    # The source has no .git to read these from
    (lib.cmakeFeature "OVERRIDE_VERSION" "FEX-${finalAttrs.version}")
    (lib.cmakeFeature "OVERRIDE_HASH" "4f9c1f1e36443d22d7655477e34f51b95b685bf1")
    (lib.cmakeBool "BUILD_TESTING" false)
    (lib.cmakeBool "ENABLE_LTO" false)
    (lib.cmakeBool "ENABLE_ASSERTIONS" false)
    (lib.cmakeBool "ENABLE_JEMALLOC_GLIBC_ALLOC" false)
    (lib.cmakeFeature "TUNE_ARCH" "generic")
    (lib.cmakeFeature "TUNE_CPU" "none")
    (lib.cmakeBool "RANGES_NATIVE" false)
  ];

  meta = {
    description = "FEX x86 emulator DLL for 32-bit programs on ARM64 Wine (libwow64fex.dll)";
    homepage = "https://fex-emu.com/";
    changelog = "https://github.com/FEX-Emu/FEX/releases/tag/FEX-${finalAttrs.version}";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
})
