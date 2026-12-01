# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# amfi-allow (https://github.com/Lakr233/amfi-allow): lets an ad-hoc signed binary
# carry a restricted entitlement with AMFI left on, by allowlisting its cdhash in
# Apple's own code-requirements preference. The ARM64 Wine loader
# (wine.app/Contents/MacOS/wine) asks for com.apple.developer.cross-architecture-support,
# which normally needs a provisioning profile, so an ad-hoc build is killed at launch
# unless SIP and AMFI are off; allowlisting its cdhash lets AMFI stay on and SIP keep
# everything but debugging restrictions. See the README's "Keeping AMFI on" section.
#
# Built as upstream's Makefile does: arm64e, the macOS SDK, ad-hoc signed. The tool
# resolves every address and ivar offset from the live runtime, so the SDK version only
# provides headers.
{
  lib,
  stdenv,
  fetchFromGitHub,
  darwin,
  apple-sdk_15,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "amfi-allow";
  version = "0-unstable-2026-09-25";

  src = fetchFromGitHub {
    owner = "Lakr233";
    repo = "amfi-allow";
    rev = "aabe81d621f0824fd3247e13201a0700a9cffb8e";
    hash = "sha256-MaA48AtsALEpoQoYyW8NxCUolR9N0H+1292B0TmAb1s=";
  };

  # The SDK's headers and frameworks; the cc-wrapper sets -isysroot from it
  buildInputs = [ apple-sdk_15 ];

  # codesign, to ad-hoc sign the tool so the kernel asks amfid to validate it (which
  # starts amfid and makes it build the singleton this tool then edits)
  nativeBuildInputs = [ darwin.sigtool ];

  buildPhase = ''
    runHook preBuild
    "$CC" \
      -arch arm64e \
      -O2 -Wall -Wextra \
      -framework CoreFoundation -framework Security \
      -o amfi-allow amfi-allow.c
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 amfi-allow "$out/bin/amfi-allow"
    codesign -f -s - "$out/bin/amfi-allow"
    runHook postInstall
  '';

  # A signed arm64e Mach-O; the host strip would break the signature
  dontStrip = true;

  meta = {
    description = "Let an ad-hoc signed binary carry a restricted entitlement with AMFI on, by cdhash";
    homepage = "https://github.com/Lakr233/amfi-allow";
    license = lib.licenses.mit;
    mainProgram = "amfi-allow";
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = [ "aarch64-darwin" ];
  };
})
