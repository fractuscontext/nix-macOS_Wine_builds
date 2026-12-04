<!--
SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>

SPDX-License-Identifier: MIT
-->

<!-- markdownlint-disable MD013 -->
# dxmt

[DXMT](https://github.com/3Shain/dxmt) runs Direct3D 10 and 11 programs on Metal. This patch installs DXMT in place of Wine's own Direct3D DLLs, and changes Wine's Mac driver ([`patch.diff`](patch.diff)) so that:

- DXMT can draw in Wine's windows.
- A program can draw in a window that belongs to another process. Steam's interface is built on Chromium (CEF), which draws that way and stays black otherwise ([DXMT #141](https://github.com/3Shain/dxmt/issues/141)).

Which DXMT gets installed depends on the Wine release:

| Wine | DXMT |
| :--- | :--- |
| 11.19 - 11.22 (x86_64) | [`dxmt_0.8-589adb7`](../../dxmt_0.8-589adb7/default.nix), upstream's prebuilt v0.80 |
| 11.23+ (ARM64) | [`dxmt_0.8-f0f9000`](../../dxmt_0.8-f0f9000/default.nix), built from source |

The change to Wine comes from [codeWonderland/neutron](https://github.com/codeWonderland/neutron) (MIT, AI-assisted per its author).
