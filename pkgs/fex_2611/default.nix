# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# FEX's x86 emulator DLLs for ARM64 Wine, installed to lib/wine/aarch64-windows next to
# Wine's own DLLs:
#   libarm64ecfex.dll  x86_64 programs (ARM64EC), in place of Windows' xtajit64.dll
#   libwow64fex.dll    32-bit x86 programs (WoW64), in place of Windows' xtajit.dll
# FEX is configured once per target with its own MinGW toolchain file, as its CI does
# with llvm-mingw. nixpkgs' cross-compilation setup has no ARM64EC platform, so the
# arm64ec-w64-mingw32-* and aarch64-w64-mingw32-* tools that file expects are small
# wrappers around nixpkgs' clang, lld and LLVM tools, and the runtimes the DLLs link
# statically are built in runtimes.nix. FEX's Unix side library is left out: it only
# wraps Linux prctl calls, and the DLLs work without it.
{
  lib,
  stdenvNoCC,
  callPackage,
  fetchFromGitHub,
  fetchpatch,
  writeShellScriptBin,
  symlinkJoin,
  cmake,
  ninja,
  python3,
  llvmPackages,
  pkgsCross,
}:

let
  mingw = pkgsCross.mingw-ucrt-aarch64.windows;
  mingwHeaders = mingw.mingw_w64_headers;
  runtimes = callPackage ./runtimes.nix {
    inherit llvmPackages mingwHeaders;
    mingwSrc = mingw.mingw_w64.src;
  };

  cc = llvmPackages.clang-unwrapped;
  tools = llvmPackages.bintools-unwrapped;

  # Each target, with the FEX CMake target that builds its DLL
  targets = {
    "aarch64-w64-mingw32" = "wow64fex";
    "arm64ec-w64-mingw32" = "arm64ecfex";
  };

  # The tool names FEX's Data/CMake/toolchain_mingw.cmake expects for MINGW_TRIPLE
  toolchain =
    triple:
    let
      rt = "${runtimes}/${triple}";
      cHeaders = "-isystem ${mingwHeaders}/include -isystem ${runtimes}/include";
      link = "-fuse-ld=lld --ld-path=${llvmPackages.lld}/bin/ld.lld -L${rt}/lib -rtlib=compiler-rt -unwindlib=libunwind";
    in
    symlinkJoin {
      name = "${triple}-toolchain";
      paths = [
        (writeShellScriptBin "${triple}-clang" ''
          exec ${cc}/bin/clang --target=${triple} ${cHeaders} ${link} "$@"
        '')
        (writeShellScriptBin "${triple}-clang++" ''
          exec ${cc}/bin/clang++ --target=${triple} -stdlib=libc++ -nostdinc++ \
            -isystem ${rt}/include/c++/v1 ${cHeaders} ${link} "$@"
        '')
        (writeShellScriptBin "${triple}-ar" ''exec ${tools}/bin/llvm-ar "$@"'')
        (writeShellScriptBin "${triple}-ranlib" ''exec ${tools}/bin/llvm-ranlib "$@"'')
        (writeShellScriptBin "${triple}-dlltool" ''
          exec ${tools}/bin/llvm-dlltool -m ${runtimes.targets.${triple}} "$@"
        '')
        (writeShellScriptBin "${triple}-windres" ''
          exec ${tools}/bin/llvm-windres --target=${triple} -I${mingwHeaders}/include "$@"
        '')
      ];
    };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "fex";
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

  # FEX links its DLLs with -nostdlib and its own CRT, which covers what llvm-mingw's
  # libc++ needs. This libc++ also imports these two from the ucrt (in its number
  # formatting), so add them to FEX's CRT; the "C" locale is the only one. FEX asks
  # the compiler where libgcc is (-print-libgcc-file-name), which for this clang would
  # point into its own resource directory; LIBGCC_FILE names the target's builtins
  postPatch = ''
    substituteInPlace Source/Windows/CMakeLists.txt --replace-fail \
      "\''${CMAKE_CXX_COMPILER} \''${CXX_FLAGS_LIST} -print-libgcc-file-name" \
      "echo \''${LIBGCC_FILE}"

    cat >> Source/Windows/Common/CRT/String.cpp <<'EOF'

    DLLEXPORT_FUNC(int, _isdigit_l, (int C, _locale_t)) {
      return C >= '0' && C <= '9';
    }

    DLLEXPORT_FUNC(int, _isxdigit_l, (int C, _locale_t)) {
      return (C >= '0' && C <= '9') || (C >= 'a' && C <= 'f') || (C >= 'A' && C <= 'F');
    }
    EOF
  '';

  dontUseCmakeConfigure = true;

  # Flags from FEX's .github/workflows/wine_build, shared by both targets
  cmakeFlags = [
    "-GNinja"
    (lib.cmakeFeature "CMAKE_BUILD_TYPE" "Release")
    "-DCMAKE_TOOLCHAIN_FILE=Data/CMake/toolchain_mingw.cmake"
    # There is no MinGW C runtime or import libraries to link test programs against,
    # so CMake's checks build static libraries; the DLLs link -nostdlib against FEX's
    # own CRT and the runtimes
    (lib.cmakeFeature "CMAKE_TRY_COMPILE_TARGET_TYPE" "STATIC_LIBRARY")
    # CMake's C++20 module scan runs clang-scan-deps without the wrapper's include
    # paths, and FEX uses no modules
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

  # Only the DLLs, which link FEXCore statically; the standalone libFEXCore.dll and
  # tools would need MinGW's C runtime and import libraries
  buildPhase = ''
    runHook preBuild
  ''
  + lib.concatStrings (
    lib.mapAttrsToList (triple: dll: ''
      PATH=${toolchain triple}/bin:$PATH cmake -S . -B build-${triple} $cmakeFlags \
        -DMINGW_TRIPLE=${triple} \
        -DCMAKE_AR=${tools}/bin/llvm-ar \
        -DCMAKE_RANLIB=${tools}/bin/llvm-ranlib \
        -DLIBGCC_FILE=$(echo ${runtimes}/${triple}/lib/libclang_rt.builtins-*.a)
      PATH=${toolchain triple}/bin:$PATH ninja -C build-${triple} ${dll}
    '') targets
  )
  + ''
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm644 -t $out/lib/wine/aarch64-windows \
      ${lib.concatMapStringsSep " " (dll: "build-*/Bin/lib${dll}.dll") (lib.attrValues targets)}
    runHook postInstall
  '';

  passthru = { inherit runtimes; };

  meta = {
    description = "FEX x86 emulator DLLs for ARM64 Wine (libarm64ecfex.dll and libwow64fex.dll)";
    homepage = "https://fex-emu.com/";
    changelog = "https://github.com/FEX-Emu/FEX/releases/tag/FEX-${finalAttrs.version}";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = lib.platforms.darwin;
  };
})
