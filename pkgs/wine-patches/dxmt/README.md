<!--
SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>

SPDX-License-Identifier: MIT
-->

<!-- markdownlint-disable MD013 -->
# dxmt

The `dxmt` patch puts [DXMT](https://github.com/3Shain/dxmt) in place of Wine's builtin d3d DLLs, and adds the patches that let Steam and other Chromium/CEF apps draw on the GPU. The Wine packages for 11.19 to 11.22, such as `wine_11_22`, already carry it.

## Why the patches are needed

Stock Wine on macOS can't host DXMT, because the Mac driver (`winemac.drv`) gives DXMT no way to present frames into a window. Chromium's multi-process GPU rendering fails as well, because Chromium draws from a separate GPU process into a window that belongs to the browser process, and neither stock Wine nor stock DXMT allows that. Steam's UI is built on Chromium (CEF), so without these patches it renders black, or only works with hardware acceleration turned off.

## What the patch does

It bridges the gap with two Wine patches, a binary patch, and a `postInstall` step that copies the prebuilt DXMT v0.80 DLLs into Wine:

| Patch | Role |
| --- | --- |
| [`0001-winemac-export-macdrv_functions-for-DXMT`](0001-winemac-export-macdrv_functions-for-DXMT.patch) | Exports the `macdrv_functions` table, so DXMT can present frames into macOS windows |
| [`0002-winemac-cross-process-child-window-metal`](0002-winemac-cross-process-child-window-metal.patch) | Lets a dedicated GPU process present into another process's child window, as Chromium/CEF requires ([DXMT #141](https://github.com/3Shain/dxmt/issues/141)) |
| [`dxmt-cross-process.py`](../../dxmt_0.8-589adb7/dxmt-cross-process.py) | NOPs the check in the prebuilt DXMT v0.80 `d3d11.dll` (64- and 32-bit) that still refuses cross-process swapchains |

Both Wine patches are rebased from [codeWonderland/neutron](https://github.com/codeWonderland/neutron) (MIT, AI-assisted per its author), and each patch's header has the details.

The binary patch checks each DLL's hash and the bytes around the branch before it changes anything, so a different DXMT release fails the build rather than producing a corrupted DLL. Moving to a newer DXMT therefore means redoing the offsets for that release.

## Which Wine releases it applies to

[`meta.nix`](meta.nix) says so, in the same format as every other patch (see [`nix/version-ranges.nix`](../../../nix/version-ranges.nix)): `ranges` lists version ranges, each running from `min` (inclusive) up to `max` (exclusive), and `versions` lists single releases. The range starts at 11.19, because the winemac patches fail to apply to 11.0 through 11.18, and it ends before 11.23, because from 11.23 Wine builds natively for ARM64 ([`pkgs/wine_11_23`](../../wine_11_23/default.nix)) and DXMT 0.80 only ships x86_64 builds. `withPatches` refuses `ps.dxmt` outside that range with a message naming both versions.

When a new Wine release still builds with the x86_64 recipe, check the patches against it with `nix build .#wine_11_<minor>-darwin.configure` after adding it to the range, because a patch that stops applying fails the build in its patch phase.

[`meta.nix`](meta.nix) is a function rather than a plain attribute set, because this patch needs more than a diff: it sets `patches` to the two Wine patches, and `postInstall` to the step that copies [`dxmt_0.8-589adb7`](../../dxmt_0.8-589adb7/default.nix)'s DLLs into the build. Moving to a newer DXMT means updating that package, the binary patch's offsets and the range here.
