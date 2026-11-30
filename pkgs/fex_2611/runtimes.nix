# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# What FEX's Windows DLLs link statically, for aarch64-w64-mingw32 (libwow64fex.dll)
# and arm64ec-w64-mingw32 (libarm64ecfex.dll), each under $out/<triple>:
# compiler-rt's builtins, libunwind, libc++abi and libc++, built from LLVM's own
# source with nixpkgs' clang and the flags llvm-mingw uses, and the import libraries
# the DLLs link (ntdll, mincore, synchronization), generated from MinGW-w64's .def
# files as its CRT build does. nixpkgs' cross-compilation setup has no ARM64EC
# platform, so both targets are built here the same way. Static libraries only:
# nothing is linked, so no MinGW C runtime is needed, just MinGW-w64's headers.
{
  lib,
  stdenvNoCC,
  cmake,
  ninja,
  python3,
  llvmPackages,
  # MinGW-w64's headers (they serve every architecture), and its source for the .def
  # files of the import libraries
  mingwHeaders,
  mingwSrc,
}:

let
  cc = llvmPackages.clang-unwrapped;
  tools = llvmPackages.bintools-unwrapped;

  # Each target, with its machine name for llvm-dlltool
  targets = {
    "aarch64-w64-mingw32" = "arm64";
    "arm64ec-w64-mingw32" = "arm64ec";
  };

  # Settings every CMake run shares: cross-compile to Windows with the unwrapped clang,
  # and only build static libraries in configure checks, since nothing can be linked
  # without a C runtime
  cmakeFlags = triple: [
    "-GNinja"
    "-DCMAKE_BUILD_TYPE=Release"
    "-DCMAKE_SYSTEM_NAME=Windows"
    "-DCMAKE_C_COMPILER=${cc}/bin/clang"
    "-DCMAKE_CXX_COMPILER=${cc}/bin/clang++"
    "-DCMAKE_ASM_COMPILER=${cc}/bin/clang"
    "-DCMAKE_C_COMPILER_TARGET=${triple}"
    "-DCMAKE_CXX_COMPILER_TARGET=${triple}"
    "-DCMAKE_ASM_COMPILER_TARGET=${triple}"
    "-DCMAKE_C_FLAGS=-isystem ${mingwHeaders}/include"
    "-DCMAKE_CXX_FLAGS=-isystem ${mingwHeaders}/include"
    "-DCMAKE_AR=${tools}/bin/llvm-ar"
    "-DCMAKE_RANLIB=${tools}/bin/llvm-ranlib"
    "-DCMAKE_C_COMPILER_WORKS=TRUE"
    "-DCMAKE_CXX_COMPILER_WORKS=TRUE"
    "-DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY"
    "-DCMAKE_INSTALL_PREFIX=${placeholder "out"}/${triple}"
  ];

  build = triple: machine: ''
    cmake -S compiler-rt/lib/builtins -B build-builtins-${triple} ${lib.escapeShellArgs (cmakeFlags triple)} \
      -DCOMPILER_RT_DEFAULT_TARGET_ONLY=TRUE \
      -DCOMPILER_RT_USE_BUILTINS_LIBRARY=TRUE \
      -DCOMPILER_RT_BUILD_BUILTINS=TRUE \
      -DCOMPILER_RT_INSTALL_LIBRARY_DIR=$out/${triple}/lib
    ninja -C build-builtins-${triple}

    cmake -S runtimes -B build-runtimes-${triple} ${lib.escapeShellArgs (cmakeFlags triple)} \
      -DLLVM_ENABLE_RUNTIMES="libunwind;libcxxabi;libcxx" \
      -DLIBUNWIND_USE_COMPILER_RT=TRUE \
      -DLIBUNWIND_ENABLE_SHARED=FALSE \
      -DLIBCXXABI_USE_COMPILER_RT=TRUE \
      -DLIBCXXABI_USE_LLVM_UNWINDER=TRUE \
      -DLIBCXXABI_ENABLE_SHARED=FALSE \
      -DLIBCXX_USE_COMPILER_RT=TRUE \
      -DLIBCXX_ENABLE_SHARED=FALSE \
      -DLIBCXX_ENABLE_STATIC_ABI_LIBRARY=TRUE \
      -DLIBCXX_CXX_ABI=libcxxabi \
      -DLIBCXX_HAS_WIN32_THREAD_API=TRUE \
      -DLIBCXX_INCLUDE_TESTS=FALSE \
      -DLIBCXX_INCLUDE_BENCHMARKS=FALSE \
      -DLIBCXX_INSTALL_MODULES=FALSE \
      -DLIBCXX_ENABLE_ABI_LINKER_SCRIPT=FALSE
    ninja -C build-runtimes-${triple}

    # Import libraries, as mingw-w64-crt's Makefile builds them: each .def through
    # llvm-dlltool (.def.in first through the preprocessor), and the umbrella libraries
    # merged from the api-ms-win-* ones by their .mri scripts
    mkdir -p implibs-${triple}
    implib() {
      local def=$common/$1.def
      if [ -f $def.in ]; then
        ${cc}/bin/clang --target=${triple} -E -P -x c -Wp,-w -I mingw/mingw-w64-crt/def-include $def.in > implibs-${triple}/$1.def
        def=implibs-${triple}/$1.def
      fi
      ${tools}/bin/llvm-dlltool -m ${machine} -k -d $def -l implibs-${triple}/lib$1.a
    }
    implib ntdll
    for mri in mincore synchronization; do
      for lib in $(sed -n 's/^ADDLIB lib\(.*\)\.a$/\1/p' $common/$mri.mri); do implib $lib; done
      (cd implibs-${triple} && ${tools}/bin/llvm-ar -M < ../$common/$mri.mri)
    done
  '';

  install = triple: ''
    ninja -C build-builtins-${triple} install
    ninja -C build-runtimes-${triple} install
    install -Dm644 -t $out/${triple}/lib implibs-${triple}/lib{ntdll,mincore,synchronization}.a
  '';
in
stdenvNoCC.mkDerivation {
  pname = "fex-runtimes";
  inherit (cc) version;

  src = llvmPackages.llvm.monorepoSrc;

  nativeBuildInputs = [
    cmake
    ninja
    python3
  ];

  dontUseCmakeConfigure = true;

  buildPhase = ''
    runHook preBuild
    mkdir -p mingw
    tar -xf ${mingwSrc} -C mingw --strip-components=1
    common=mingw/mingw-w64-crt/lib-common
    ${lib.concatStrings (lib.mapAttrsToList build targets)}
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    ${lib.concatMapStrings install (lib.attrNames targets)}
    # winpthreads' headers, for FEX's sched.h and pthread.h (headers only)
    mkdir -p $out/include
    cp -r mingw/mingw-w64-libraries/winpthreads/include/. $out/include/
    runHook postInstall
  '';

  passthru = { inherit targets; };

  meta = {
    description = "compiler-rt builtins, libunwind, libc++abi, libc++ and import libraries for FEX's aarch64 and ARM64EC Windows DLLs";
    license = llvmPackages.libcxx.meta.license;
    platforms = lib.platforms.darwin;
  };
}
