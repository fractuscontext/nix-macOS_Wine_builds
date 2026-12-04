# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

# The parts of ARM64 Wine that DXMT links. Wine's winecrt0 library and llvm-mingw's C runtime
# both define the same ARM64EC helper, which the linker rejects, so Wine's copy is left out
# (it's in there twice, once for aarch64 and once for ARM64EC).
{
  runCommand,
  llvm-mingw,
  wine,
}:

runCommand "dxmt-wine-aarch64-sdk" { } ''
  mkdir -p $out/lib/wine/aarch64-windows
  ln -s ${wine}/bin $out/bin
  ln -s ${wine}/lib/wine/{aarch64-unix,i386-windows} $out/lib/wine/
  ln -s ${wine}/lib/wine/aarch64-windows/lib*.a $out/lib/wine/aarch64-windows/
  cd $out/lib/wine/aarch64-windows
  cp --remove-destination ${wine}/lib/wine/aarch64-windows/libwinecrt0.a .
  chmod u+w libwinecrt0.a
  ${llvm-mingw}/bin/llvm-ar d libwinecrt0.a arm64ec.o
  ${llvm-mingw}/bin/llvm-ar d libwinecrt0.a arm64ec.o
''
