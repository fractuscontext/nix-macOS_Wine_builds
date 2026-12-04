# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

# nixpkgs' clang, for LLVM 15 and the programs that link it. `arch` is x86_64 or arm64:
# the SDK and its libc++ cover both, and only clang's runtime library is built for each.
{
  stdenv,
  writeShellScriptBin,
  symlinkJoin,
  apple-sdk_27,
  llvmPackages,
  compiler-rt,
  arch,
}:

let
  sdkRoot = "${apple-sdk_27}/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk";
  inherit (stdenv.cc) libcxx;
  # Upstream clang doesn't define TARGET_OS_BRIDGE, which SDK 27 tests
  flags = toString [
    "-target ${arch}-apple-macos14.0"
    "-isysroot ${sdkRoot}"
    "-DTARGET_OS_BRIDGE=0"
    "-Wno-unused-command-line-argument"
    "--ld-path=${llvmPackages.lld}/bin/ld64.lld"
    "-L${libcxx}/lib"
  ];
  runtime = "-Xlinker ${compiler-rt}/lib/darwin/libclang_rt.osx.a";
  clang = "${llvmPackages.clang-unwrapped}/bin";
in
symlinkJoin {
  name = "macos-clang-${arch}";
  paths = [
    (writeShellScriptBin "clang" ''
      exec ${clang}/clang ${flags} "$@" ${runtime}
    '')
    (writeShellScriptBin "clang++" ''
      exec ${clang}/clang++ ${flags} -nostdinc++ -isystem ${libcxx}/include/c++/v1 "$@" ${runtime}
    '')
  ];
}
