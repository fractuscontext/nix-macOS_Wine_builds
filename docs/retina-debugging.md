<!--
SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>

SPDX-License-Identifier: MIT
-->

<!-- markdownlint-disable MD013 MD033 MD041 MD059 -->

# Wine / winemac.drv: How do we render at native Retina resolution?

Set `WINE` to the Wine you want to test first. That's `result/bin/wine` after `nix build`, or `bin/wine` in a download:

```bash
export WINE=./wine-<version>/bin/wine
```

Wine draws at the scaled resolution by default, which looks blurry on a Retina display. To draw at the full resolution, turn on Retina mode and double the DPI from 96 to 192, so that windows keep their usual size:

```bash
"$WINE" reg add 'HKCU\Software\Wine\Mac Driver' /v RetinaMode /t REG_SZ /d Y /f
"$WINE" reg add 'HKCU\Control Panel\Desktop' /v LogPixels /t REG_DWORD /d 192 /f
"$(dirname "$WINE")/wineserver" -k    # closes every Windows program that's open
```

This applies the next time you start Wine. If a game has the wrong size or the mouse is off, set `RetinaMode` back to `N`.
