<!--
SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>

SPDX-License-Identifier: GPL-3.0-only
-->

<!-- markdownlint-disable MD013 -->
# wine-darwin-dxmt

`wine-darwin` with [DXMT](https://github.com/3Shain/dxmt) in place of Wine's builtin d3d DLLs, plus the patches that let Steam and other Chromium/CEF apps draw on the GPU.

## Why the patches are needed

Stock Wine on macOS can't host DXMT, because the Mac driver (`winemac.drv`) gives DXMT no way to present frames into a window. Chromium's multi-process GPU rendering fails as well, because Chromium draws from a separate GPU process into a window that belongs to the browser process, and neither stock Wine nor stock DXMT allows that. Steam's UI is built on Chromium (CEF), so without these patches it renders black, or only works with hardware acceleration turned off.

## The DXMT 0.80 patcher

[`dxmt-0.80/`](dxmt-0.80/) bridges the gap with two Wine patches and one binary patch:

| Patch | Role |
| --- | --- |
| [`0001-winemac-export-macdrv_functions-for-DXMT`](dxmt-0.80/patches/0001-winemac-export-macdrv_functions-for-DXMT.patch) | Exports the `macdrv_functions` table, so DXMT can present frames into macOS windows |
| [`0002-winemac-cross-process-child-window-metal`](dxmt-0.80/patches/0002-winemac-cross-process-child-window-metal.patch) | Lets a dedicated GPU process present into another process's child window, as Chromium/CEF requires ([DXMT #141](https://github.com/3Shain/dxmt/issues/141)) |
| [`dxmt-cross-process.py`](dxmt-0.80/dxmt-cross-process.py) | NOPs the check in the prebuilt DXMT v0.80 `d3d11.dll` (64- and 32-bit) that still refuses cross-process swapchains |

Both Wine patches are rebased from [codeWonderland/neutron](https://github.com/codeWonderland/neutron) (MIT, AI-assisted per its author), and each patch's header has the details.

The binary patch checks each DLL's hash and the bytes around the branch before it changes anything, so a different DXMT release fails the build rather than producing a corrupted DLL. Moving to a newer DXMT therefore means redoing the offsets for that release, which belongs in a new patcher rather than in an edit to this one.

## How a patcher is chosen

[`default.nix`](default.nix) holds a table of patchers, newest first. Each entry accepts Wine releases in two ways: `ranges` lists version ranges, each running from `min` (inclusive) up to `max` (exclusive), with `max = null` for no upper bound, and `versions` lists single releases:

```nix
patchers = [
  {
    package = ./dxmt-0.80;
    ranges = [ { min = "11.19"; max = "12.0"; } ];
    versions = [ ];
  }
];
```

A Wine release gets the first patcher that accepts it through either list, and a release that no patcher accepts gets no `-dxmt` package. When Wine 12 comes out and the patches still apply, you can add `"12.0"` to `versions`, or add a range such as `{ min = "12.0"; max = "13.0"; }`, without changing any of the selection code. For the newest release, `wine-darwin-dxmt` fails with a message naming the version instead, which is the signal to check the patches against it.

The `dxmt-0.80` range starts at 11.19, because its winemac patches fail to apply to 11.0 through 11.18. The range stays open up to 12.0, so new 11.x releases get a `-dxmt` package without an edit here; if Wine changes `winemac.drv` enough that a patch stops applying, the build fails in its patch phase, and you can check this quickly with `nix build .#wine-darwin-dxmt.configure`. In that case, set the range's `max` to the first failing release and add a new patcher for the rebased patches.

To add a patcher (for example for a newer DXMT), create a directory such as `dxmt-0.81/` with its own package, patches and binary patch, and add its entry at the top of the table. Earlier patchers stay as they are, so older Wine releases keep building with the patches they were checked against.
