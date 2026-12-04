<!--
SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>

SPDX-License-Identifier: MIT
-->

<!-- markdownlint-disable MD013 MD033 MD041 MD059 -->

# Wine / GStreamer: Why does prefix startup fail on `kernel32.dll` (`c0000135`)?

This only happens in your own builds, when a build dependency is missing or broken.

```text
wine: could not load kernel32.dll, status c0000135
```

`winegstreamer` can block prefix initialisation, so disable it in a clean prefix:

```bash
WINEPREFIX=/tmp/testprefix WINEDLLOVERRIDES="winegstreamer=d" ./result/bin/wine clock
```

If `clock` opens, GStreamer's dylibs are either missing from the bundle or deadlocking against host libraries ([WineHQ #51086](https://bugs.winehq.org/show_bug.cgi?id=51086)).
