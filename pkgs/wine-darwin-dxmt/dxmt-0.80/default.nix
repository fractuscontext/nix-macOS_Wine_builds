# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# DXMT 0.80 patcher: puts prebuilt DXMT v0.80 in place of Wine's builtin d3d DLLs and
# applies the winemac patches that let Chromium/CEF's GPU process present into the
# browser's window. Keep this directory as it is once a newer patcher replaces it.
{
  lib,
  stdenvNoCC,
  fetchzip,
  python3,
  wine-darwin,
}:

let
  # DXMT refuses to create a swapchain for another process's window, which is
  # exactly what CEF's GPU process asks for; dxmt-cross-process.py NOPs that check
  # in the prebuilt d3d11.dll (it needs patches/0002 on the Wine side)
  dxmt = stdenvNoCC.mkDerivation (finalAttrs: {
    pname = "dxmt-cross-process";
    version = "0.80";

    src = fetchzip {
      url = "https://github.com/3Shain/dxmt/releases/download/v${finalAttrs.version}/dxmt-v${finalAttrs.version}-builtin.tar.gz";
      hash = "sha256-Ckrb/7B3+COEfu3iaqsXK1q0L9KbwIsUmEegSNbiznQ=";
    };

    nativeBuildInputs = [ python3 ];

    dontConfigure = true;

    buildPhase = ''
      runHook preBuild
      python3 ${./dxmt-cross-process.py} .
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      cp -R . $out
      runHook postInstall
    '';

    # Prebuilt PE DLLs and an x86_64 Mach-O, shipped as-is
    dontFixup = true;

    meta = {
      description = "Metal-based Direct3D 10/11 translation layer for Wine, prebuilt";
      homepage = "https://github.com/3Shain/dxmt";
      # v0.80's LICENSE is MIT; DXMT added an LGPL licence two days after the release
      license = lib.licenses.mit;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      platforms = lib.platforms.darwin;
    };
  });
in
wine-darwin.overrideAttrs (old: {
  pname = "wine-darwin-dxmt";

  patches = (old.patches or [ ]) ++ [
    ./patches/0001-winemac-export-macdrv_functions-for-DXMT.patch
    ./patches/0002-winemac-cross-process-child-window-metal.patch
  ];

  postInstall = (old.postInstall or "") + ''
    wineLib="$out/lib/wine"
    cp -f ${dxmt}/x86_64-unix/winemetal.so "$wineLib/x86_64-unix/"
    cp -f ${dxmt}/x86_64-windows/*.dll "$wineLib/x86_64-windows/"
    cp -f ${dxmt}/i386-windows/*.dll "$wineLib/i386-windows/"
  '';

  passthru = (old.passthru or { }) // {
    inherit dxmt;
  };

  meta = old.meta // {
    description = "Wine WoW64 for macOS with DXMT ${dxmt.version} and Chromium/CEF GPU compositing patches";
  };
})
