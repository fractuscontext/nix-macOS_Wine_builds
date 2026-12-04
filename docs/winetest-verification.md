<!--
SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>

SPDX-License-Identifier: MIT
-->

<!-- markdownlint-disable MD013 MD033 MD041 MD059 -->

# Wine / WineTest: How do we run the conformance, Direct3D 11 and CEF tests?

Runs [WineTest](https://gitlab.winehq.org/wine/wine/-/wikis/Conformance-Tests) conformance suites, Direct3D 11 and CEF tests, and x86-64 emulation benchmarks (Coreinfo, 7-Zip, y-cruncher) in throwaway prefixes:

```bash
# List available jobs
nix run github:fractuscontext/wine-darwin-nix#wine-checks-wrapper

# Check Direct3D 11, and CEF (what Steam is built on); `result` is a Wine build from `nix build`
nix run github:fractuscontext/wine-darwin-nix#wine-checks-wrapper -- d3d11 result
nix run github:fractuscontext/wine-darwin-nix#wine-checks-wrapper -- cef result

# Run WineTest locally (always pass -o; test.winehq.org rejects patched builds)
nix run github:fractuscontext/wine-darwin-nix#wine-checks-wrapper -- \
  winetest result 64 -c -o "$PWD/out64.report" d3d11 dxgi
```
