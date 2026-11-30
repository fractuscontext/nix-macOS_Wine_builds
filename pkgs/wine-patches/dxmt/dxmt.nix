# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# Prebuilt DXMT v0.80, with the check that refuses cross-process swapchains NOPed out:
# CEF's GPU process asks for exactly that, so dxmt-cross-process.py patches it in the
# prebuilt d3d11.dll (it needs 0002-winemac-cross-process-child-window-metal on the
# Wine side). meta.nix copies the result into Wine.
{
  lib,
  stdenvNoCC,
  fetchzip,
  python3,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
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
})
