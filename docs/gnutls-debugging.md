<!--
SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>

SPDX-License-Identifier: MIT
-->

<!-- markdownlint-disable MD013 MD033 MD041 MD059 -->

# Wine / GnuTLS: Why do TLS connections fail?

Set `WINE` to the Wine you want to test first. That's `result/bin/wine` after `nix build`, or `bin/wine` in a download:

```bash
export WINE=./wine-<version>/bin/wine
```

Trace where `dlopen` loads GnuTLS:

```bash
WINEDEBUG=+module "$WINE" iexplore.exe https://google.com 2>&1 | less
```

Search for `gnutls`. If it doesn't load, you'll find this error:

```text
0244:err:winediag:process_attach Failed to load libgnutls, secure connections will not be available.
```

In a portable archive, check that `libgnutls` is in the folder, and that both libraries link to it:

```bash
cd wine-*/lib/wine/*-unix
ls
otool -L bcrypt.so crypt32.so
```

To find out which library is missing, load GnuTLS without Wine. For Wine 11.0 - 11.22, use `x86_64` Python from `nixpkgs-26.05-darwin` (macOS's `arch -x86_64 python3` behaves differently):

```bash
nix shell --system x86_64-darwin nixpkgs/nixpkgs-26.05-darwin#python3
python3 -c "import ctypes; ctypes.cdll.LoadLibrary('./libgnutls.30.dylib')"
```

If it prints nothing, GnuTLS loaded correctly. An `OSError` names the library that's missing or linked incorrectly.
