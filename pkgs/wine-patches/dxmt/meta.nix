# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

# A function rather than a plain set, because DXMT is more than a source patch: the
# two winemac patches go into the build, and postInstall puts the prebuilt DXMT DLLs
# in place of Wine's builtin d3d ones. See README.md for what each part does.
{ callPackage }:

let
  dxmt = callPackage ../../dxmt_0.8-589adb7 { };
in
{
  description = "DXMT 0.80 in place of Wine's builtin d3d DLLs, plus the winemac patches that let Steam and other Chromium/CEF apps draw on the GPU";
  source = "https://github.com/3Shain/dxmt/releases/tag/v0.80";
  # Before 11.19 the winemac patches no longer apply (checked against 11.0 to 11.18).
  # From 11.23 Wine builds natively for ARM64 (pkgs/wine_11_23), and DXMT 0.80 only
  # ships x86_64 builds, so the range ends there
  ranges = [
    {
      min = "11.19";
      max = "11.23";
    }
  ];
  default = true;

  patches = [
    ./0001-winemac-export-macdrv_functions-for-DXMT.patch
    ./0002-winemac-cross-process-child-window-metal.patch
  ];

  postInstall = ''
    wineLib="$out/lib/wine"
    cp -f ${dxmt}/x86_64-unix/winemetal.so "$wineLib/x86_64-unix/"
    cp -f ${dxmt}/x86_64-windows/*.dll "$wineLib/x86_64-windows/"
    cp -f ${dxmt}/i386-windows/*.dll "$wineLib/i386-windows/"
  '';
}
