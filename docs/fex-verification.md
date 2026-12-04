<!--
SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>

SPDX-License-Identifier: MIT
-->

<!-- markdownlint-disable MD013 MD033 MD041 MD059 -->

# Wine / FEX: Is x86 code translated by FEX or Rosetta 2?

Set `WINE` to the Wine you want to test first. That's `result/bin/wine` after `nix build`, or `bin/wine` in a download:

```bash
export WINE=./wine-<version>/bin/wine
```

```bash
file -L "$WINE"
```

- `arm64` means that Wine runs natively, and x86 programs run under FEX.
- `x86_64` means that everything runs under Rosetta.

To see FEX load, start an x86 program and search for `fex`. The DLL is `libwow64fex.dll` for 32-bit programs and `libarm64ecfex.dll` for 64-bit ones:

```bash
WINEDEBUG=+loaddll "$WINE" /path/to/program.exe 2>&1 | less
```

If nothing shows up on `arm64` Wine, see [Build FEX](../README.md#build-fex).
