# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

# LLVM 15 as static libraries, which DXMT's shader compiler links into winemetal.so:
# the setup-llvm-darwin jobs of DXMT's CI. nixpkgs no longer has LLVM 15. `arch` is x86_64
# or arm64, and passthru.clang is the macOS compiler for it (macos-clang.nix).
{
  lib,
  stdenvNoCC,
  callPackage,
  fetchFromGitHub,
  cmake,
  ninja,
  python3,
  darwin,
  arch,
  # clang's runtime library, built for `arch`
  compiler-rt,
}:

let
  clang = callPackage ./macos-clang.nix { inherit arch compiler-rt; };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "llvm-${arch}";
  version = "15.0.7";

  src = fetchFromGitHub {
    owner = "llvm";
    repo = "llvm-project";
    tag = "llvmorg-${finalAttrs.version}";
    hash = "sha256-wjuZQyXQ/jsmvy6y1aksCcEDXGBjuhpgngF3XQJ/T4s=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    python3
    darwin.cctools
  ];

  dontUseCmakeConfigure = true;

  configurePhase = ''
    runHook preConfigure
    unset SDKROOT DEVELOPER_DIR
    cmake -S llvm -B build -G Ninja \
      -DCMAKE_INSTALL_PREFIX=$out \
      -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_C_COMPILER=${clang}/bin/clang \
      -DCMAKE_CXX_COMPILER=${clang}/bin/clang++ \
      -DCMAKE_OSX_ARCHITECTURES=${arch} \
      -DCMAKE_OSX_DEPLOYMENT_TARGET=14.0 \
      -DCMAKE_OSX_SYSROOT= \
      -DCMAKE_CXX_FLAGS=-D_LIBCPP_KEEP_TRANSITIVE_INCLUDES_LLVM23 \
      -DLLVM_HOST_TRIPLE=${arch}-apple-darwin \
      -DLLVM_ENABLE_ASSERTIONS=On \
      -DLLVM_ENABLE_ZLIB=Off \
      -DLLVM_ENABLE_ZSTD=Off \
      -DLLVM_ENABLE_TERMINFO=Off \
      -DLLVM_ENABLE_LIBXML2=Off \
      -DLLVM_TARGETS_TO_BUILD= \
      -DLLVM_BUILD_TOOLS=Off \
      -DLLVM_INCLUDE_BENCHMARKS=Off \
      -DLLVM_INCLUDE_TESTS=Off \
      -DLLVM_INCLUDE_EXAMPLES=Off \
      -DPACKAGE_VENDOR=DXMT \
      -DLLVM_VERSION_PRINTER_SHOW_HOST_TARGET_INFO=Off
    runHook postConfigure
  '';

  buildPhase = ''
    runHook preBuild
    cmake --build build -j $NIX_BUILD_CORES
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    cmake --install build
    runHook postInstall
  '';

  # Static libraries for two architectures, which the host tools needn't touch
  dontFixup = true;

  passthru = { inherit clang; };

  meta = {
    description = "LLVM 15 static libraries for macOS (${arch})";
    homepage = "https://llvm.org/";
    license = lib.licenses.ncsa;
    platforms = [ "aarch64-darwin" ];
  };
})
