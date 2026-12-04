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

The `-patched` builds draw at full resolution in new prefixes, through the [`retina-mode`](../pkgs/wine-patches/retina-mode/) patch. To get it in a prefix that you made before, run `"$WINE" wineboot -u`.

Plain Wine draws at the scaled resolution, which looks blurry on a Retina display. To draw at full resolution, turn on Retina mode and double the DPI from 96 to 192, so that windows keep their usual size:

```bash
"$WINE" reg add 'HKCU\Software\Wine\Mac Driver' /v RetinaMode /t REG_SZ /d Y /f
"$WINE" reg add 'HKCU\Control Panel\Desktop' /v LogPixels /t REG_DWORD /d 192 /f
"$(dirname "$WINE")/wineserver" -k    # closes every Windows program that's open
```

This applies the next time you start Wine. If a game has the wrong size or the mouse is off, or everything looks twice as big on a monitor that isn't Retina, set `RetinaMode` back to `N` and `LogPixels` back to `96` the same way.
