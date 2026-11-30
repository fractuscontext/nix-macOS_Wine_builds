# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# `create-portable-fex -o FILE.zip`: zips FEX's libwow64fex.dll with a .reg file that
# makes it a Wine prefix's 32-bit x86 emulator, so any ARM64 Wine 11.23+ can use it
# without Nix (see create-portable-fex.sh).
{
  lib,
  writeShellApplication,
  coreutils,
  findutils,
  zip,
  # The FEX build to zip when -i isn't given (default.nix passes fex_2611)
  fex,
}:

writeShellApplication {
  name = "create-portable-fex";

  runtimeInputs = [
    coreutils
    findutils
    zip
  ];

  text = ''
    defaultInput=${fex}
    license=${fex.src}/LICENSE
  ''
  + builtins.readFile ./create-portable-fex.sh;

  meta = {
    description = "Zip FEX's WoW64 DLL with a .reg file, so ARM64 Wine outside Nix can run 32-bit x86 programs";
    platforms = [ "aarch64-darwin" ];
  };
}
