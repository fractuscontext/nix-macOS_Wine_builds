<!--
SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>

SPDX-License-Identifier: MIT
-->

<!-- markdownlint-disable MD013 MD033 MD041 MD059 -->

# Steam / CEF: Why does out-of-process GPU rendering fail?

Steam and other CEF apps can only draw on the GPU with DXMT, which is in the `-patched` builds from 11.19 on. With any other build, start them with these options, which draw on the CPU through SwiftShader:

```bash
"$WINE" /path/to/steam.exe --no-sandbox --in-process-gpu --use-angle=swiftshader
```

If it runs then it runs.

## Further debugging with `cefclient`

Extract the Windows 64-bit Sample Application (`cefclient`) from [CEF builds](https://cef-builds.spotifycdn.com/index.html) to `/tmp/cef`. It exercises Steam's out-of-process GPU pipeline without requiring a login:

```bash
WINEPREFIX=/tmp/cefprefix "$WINE" /tmp/cef/Release/cefclient.exe --url=chrome://gpu --enable-logging=stderr 2> /tmp/cef.log
```

A healthy build shows the page, reports hardware acceleration on `chrome://gpu`, and doesn't go black when you resize the window.

**If the window stays black**, open the log with `less /tmp/cef.log` and search for:

- `swapchain not supported`: DXMT's cross-process fix is missing
- `GPU process exited`: the GPU process keeps crashing

Then check that Wine has the `dxmt` patch. If it does, you'll find `remote swapchain` in here:

```bash
WINEDEBUG=+macdrv "$WINE" /tmp/cef/Release/cefclient.exe 2>&1 | less
```

**If text is missing**, check `/tmp/cef.log` for `cannot find the FreeType font library`. Without FreeType, Wine can list fonts but can't draw them. Pass `--disable-gpu` (`-cef-disable-gpu` for Steam) to test software rendering as a control.
