<!--
SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>

SPDX-License-Identifier: MIT
-->

<!-- markdownlint-disable MD013 MD033 MD041 MD059 -->

# Wine / MoltenVK, KosmicKrisp, DXMT: Are the Vulkan and Direct3D 11 backends loaded?

Set `WINE` to the Wine you want to test first. That's `result/bin/wine` after `nix build`, or `bin/wine` in a download:

```bash
export WINE=./wine-<version>/bin/wine
```

## MoltenVK (Wine 11.0 - 11.22)

```bash
MVK_CONFIG_LOG_LEVEL=3 "$WINE" dxdiag /t 'C:\dxdiag.txt' 2>&1 | less
```

Search for `MoltenVK version`. If it's there, MoltenVK is loaded.

## KosmicKrisp (Wine 11.23+)

```bash
VK_LOADER_DEBUG=driver WINEDEBUG=+vulkan "$WINE" dxdiag /t 'C:\dxdiag.txt' 2>&1 | less
```

Search for `kosmickrisp` and `Host physical device`. If both are there, KosmicKrisp is loaded and has found your GPU.

## DXMT (`-patched` builds, 11.19+)

Download the `.exe` of [DxCapsViewer](https://github.com/microsoft/DxCapsViewer/releases), then run:

```bash
WINEDLLOVERRIDES="dxgi,d3d11,d3d10core=b" WINEDEBUG=+loaddll MTL_HUD_ENABLED=1 \
  "$WINE" /path/to/dxcapsviewer.exe 2>&1 | less
```

Search for `winemetal`. If it works, it's there without any `not found` errors, and DxCapsViewer lists your GPU under **Direct3D 11**. DXMT only does Direct3D 10 and 11, so it's normal that Direct3D 9 uses `wined3d` and logs `wined3d_guess_card_vendor "Apple"`.

If it doesn't work:

- **You used the prefix with another Wine build before:** DXMT's `winemetal.dll` is missing from it. Run `"$WINE" wineboot -u` to add it.

- **You changed the DLL overrides in `winecfg`:** Don't set `dxgi`, `d3d11` or `d3d10core` to native, because DXMT is built in.

- **You built Wine yourself:** Check that its Mac driver has the `dxmt` patch. Search for `macdrv_functions`, which is there if it does:

  ```bash
  nm "$(dirname "$WINE")"/../lib/wine/*-unix/winemac.so | less
  ```
