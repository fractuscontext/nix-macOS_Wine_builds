<!--
SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>

SPDX-License-Identifier: GPL-3.0-only
-->

<!-- markdownlint-disable MD013 MD033 MD041 MD059 -->

# Wine binaries for macOS (with CEF patches & Nix)

[![Release build status](https://github.com/fractuscontext/wine-darwin-nix/actions/workflows/release-build.yml/badge.svg)](https://github.com/fractuscontext/wine-darwin-nix/actions/workflows/release-build.yml)

Wine 11 builds for macOS with CEF patches (so Steam works), [DXMT](https://github.com/3Shain/dxmt) v0.80, and MoltenVK.

Everything in this repo is proudly built with [![Nix](https://img.shields.io/badge/Nix-5277C3?logo=nixos&logoColor=white)](https://nixos.org/) on GitHub Actions; so it's reproducible, has zero hidden dependency, and skips Xcode entirely (unlike most builds), and you can build it yourself.

Latest build: [![Latest release](https://img.shields.io/github/v/release/fractuscontext/wine-darwin-nix?label=download)](https://github.com/fractuscontext/wine-darwin-nix/releases/latest)

## What works

| Feature | Status | Under the hood |
| --- | --- | --- |
| **Steam & CEF launchers** | Works | Cross-process Metal patches for GPU-accelerated Chromium rendering |
| **DirectX 10 & 11** | Works | [DXMT](https://github.com/3Shain/dxmt) v0.80 (Metal backend) |
| **Vulkan** | Works | MoltenVK |
| **Networking & media** | Works | GnuTLS (HTTPS) and GStreamer (audio/video) |
| **OpenGL 4.2+** | No | macOS caps OpenGL support at 4.1 |

## Get Started (Github Releases)

Requirement: Apple Silicon + macOS 15 + Rosetta 2 (`softwareupdate --install-rosetta`).

Download `wine-<version>-patched.zip` from [![here](https://img.shields.io/badge/here-2ea44f)](https://github.com/fractuscontext/wine-darwin-nix/releases/latest), unzip it, clear the macOS quarantine flag if Gatekeeper blocks you:

```bash
xattr -dr com.apple.quarantine wine-darwin-dxmt-*/
```

Then run anything you need, like `clock` or [Steam Installer](https://store.steampowered.com/about):

```bash
./wine-darwin-dxmt-*/bin/wine clock
```

## Get Started (Nix flakes)

Add this repository to your flake's inputs:

```nix
inputs.wine-darwin-nix.url = "github:fractuscontext/wine-darwin-nix";
```

Then add a package wherever your configuration lists packages, for example in nix-darwin or Home Manager (with `inputs` passed to your modules, e.g. through `specialArgs`):

```nix
# nix-darwin
environment.systemPackages = [ inputs.wine-darwin-nix.packages.aarch64-darwin.wine-darwin-dxmt ];

# Home Manager
home.packages = [ inputs.wine-darwin-nix.packages.aarch64-darwin.wine-darwin-dxmt ];
```

Or run it straight from the command line:

```bash
nix run github:fractuscontext/wine-darwin-nix#wine-darwin-dxmt -- winecfg
```

Note: The packages build through ccache, so create its cache directory once before your first build:

```bash
sudo mkdir -m0770 -p /nix/var/cache/ccache
sudo chown root:nixbld /nix/var/cache/ccache
```

To use the latest Wine build, use `wine-darwin-dxmt`, which is the newest Wine 11 with DXMT and the Steam patches (the same build as the releases), or `wine-darwin` for the same Wine without them.

You can also pick a specific version, such as `wine_11_21-darwin-dxmt` or `wine_11_21-darwin`; see [`docs/versions.html`](docs/versions.html) for every version and which ones have the Steam patches, or list all packages with:

```bash
nix eval --json github:fractuscontext/wine-darwin-nix#packages.aarch64-darwin --apply builtins.attrNames
```

## Development with Nix

### Creating portable (non-Nix) Wine builds

This repo also provides `create-portable`, a script that bundles the deps of any of the flake's Wine packages above into a standalone zip that runs on any Mac without Nix via [nix-dylibbundler](./nix-dylibbundler/README.md)

```bash
nix run github:fractuscontext/wine-darwin-nix#create-portable -- \
  -i "$(nix build --print-out-paths github:fractuscontext/wine-darwin-nix#wine-darwin-dxmt)" -o my-wine.zip
```

```text
Usage: create-portable -i STORE_PATH -o FILE.zip
  -i  a wine-darwin build, e.g. $(nix build --print-out-paths .#wine-darwin-dxmt)
  -o  zip to write; its top directory is the store path's name without the hash
```

### Running WineTest / smoke testss

`winetest-wrapper` runs [WineTest](https://gitlab.winehq.org/wine/wine/-/wikis/Conformance-Tests) against a Wine build in a throwaway prefix:

```bash
nix run github:fractuscontext/wine-darwin-nix#winetest-wrapper -- -i result -a 64 -- -c -o out64.report d3d11 dxgi
```

```text
Usage: winetest-wrapper -i WINE_PATH [-a 32|64] [-- WINETEST_ARGS...]
  -i  a Wine build, e.g. $(nix build --print-out-paths .#wine-darwin-dxmt)
  -a  32 runs winetest.exe, 64 runs winetest64.exe (default 64)
  WINETEST_ARGS go to WineTest, e.g. -- -c -t ci -o report.txt d3d11
Uses a throwaway Wine prefix unless WINEPREFIX is set, with Wine Mono and
Wine Gecko disabled (mscoree,mshtml=) so setting it up never waits for input.
```

Keep the report local with `-o`, because test.winehq.org doesn't accept results from patched builds like `wine-darwin-dxmt`.

## Retina displays

Wine renders at the scaled resolution by default, which makes text and UI look blurry on a Retina display. To render at the panel's native resolution, turn on the Mac driver's Retina mode in your prefix and double the DPI from 96 to 192, so that windows keep their usual size:

```bash
wine reg add 'HKCU\Software\Wine\Mac Driver' /v RetinaMode /t REG_SZ /d Y /f
wine reg add 'HKCU\Control Panel\Desktop' /v LogPixels /t REG_DWORD /d 192 /f
wineserver -k
```

The settings apply from the next Wine start. You can also set the DPI in `winecfg` under **Graphics → Screen resolution**. Some games misbehave with Retina mode on, so if a game renders at the wrong size or misplaces its mouse input, set `RetinaMode` back to `N` for that prefix.

## Debugging Wine

In the commands below, set the `WINE` shell variable to the path of your `wine` executable; for example, `WINE=result/bin/wine` from a `nix build`, or `WINE=./wine-darwin-dxmt-<version>/bin/wine` from an extracted release archive.

### Debugging CEF rendering without Steam

<details>
<summary>Click to reveal: Running cefclient to isolate GPU and font issues</summary>

Download the Windows 64-bit Sample Application (`cefclient`) from [CEF builds](https://cef-builds.spotifycdn.com/index.html) and extract it to `/tmp/cef`. It exercises the exact out-of-process GPU pipeline Steam uses without requiring a login or launcher:

```bash
WINEPREFIX=/tmp/cefprefix "$WINE" /tmp/cef/Release/cefclient.exe --url=chrome://gpu --enable-logging=stderr 2> /tmp/cef.log
```

A healthy build renders the page, reports hardware acceleration on `chrome://gpu`, and resizes cleanly without blacking out. If the window stays black, pinpoint the layer that failed:

```bash
grep -c 'cross-process swapchain not supported' /tmp/cef.log   # DXMT rejected swapchain: dxmt-cross-process.py missing
grep -ci 'gpu process.*exit\|crash' /tmp/cef.log                # GPU process is crash-looping
WINEDEBUG=+macdrv "$WINE" /tmp/cef/Release/cefclient.exe 2>&1 | grep 'Cross-process child'  # patch 0002 missing
```

If pages render with missing text, check the log for `cannot find the FreeType font library` (without FreeType, Wine enumerates fonts but cannot rasterize them). Pass `--disable-gpu` (or `-cef-disable-gpu` for Steam) as a software-rendering control test.

</details>

### Verifying MoltenVK and DXMT

<details>
<summary>Click to reveal: Using DxCapsViewer to collect diagnostic data</summary>

Grab the [DxCapsViewer](https://github.com/microsoft/DxCapsViewer) release `.exe`. Inspect MoltenVK's version and detected Apple GPU:

```bash
MVK_CONFIG_LOG_LEVEL=3 "$WINE" /path/to/dxcapsviewer.exe
```

Verify DXMT DLL loading and toggle Apple's Metal Performance HUD:

```bash
WINEDLLOVERRIDES="dxgi,d3d11,d3d10core=b" WINEDEBUG=+loaddll MTL_HUD_ENABLED=1 \
  "$WINE" /path/to/dxcapsviewer.exe 2>&1 | grep -iE "err:module|winemetal|d3d11|dxgi"
```

DXMT v0.80 targets Direct3D 10 and 11 only—D3D9 falling back to `wined3d` (logging `wined3d_guess_card_vendor "Apple"`) is expected.

</details>

### Wine fails to load `kernel32.dll` (GStreamer deadlock)

<details>
<summary>Click to reveal: Disabling winegstreamer to isolate prefix startup deadlocks</summary>

```text
wine: could not load kernel32.dll, status c0000135
```

Test whether GStreamer is blocking prefix initialization by launching a fresh prefix with `winegstreamer` disabled:

```bash
rm -rf ~/.wine
WINEDLLOVERRIDES="winegstreamer=d" "$WINE" clock
```

If `clock` starts cleanly, GStreamer's dylibs are either missing from the portable bundle or deadlocking against host libraries (see [WineHQ #51086](https://bugs.winehq.org/show_bug.cgi?id=51086)).

</details>

### HTTPS / TLS connections fail (GnuTLS)

<details>
<summary>Click to reveal: Tracing libgnutls loading and verifying dylib linkage</summary>

Trace where `dlopen` fails:

```bash
WINEDEBUG=+module "$WINE" iexplore.exe "https://google.com" 2>&1 | grep -E "(dlopen|gnutls)"
```

Typical failure signature:

```text
0244:err:winediag:process_attach Failed to load libgnutls, secure connections will not be available.
```

In a portable archive, confirm `libgnutls` is present and linked from Wine's crypto modules:

```bash
cd wine-darwin-dxmt-*/lib/wine/x86_64-unix
ls -l | grep gnutls
otool -L bcrypt.so crypt32.so | grep gnutls
```

To verify `dyld` resolution outside Wine, load the dylib from `x86_64` Python via `nixpkgs-26.05-darwin` (macOS's `arch -x86_64 python3` does not behave identically):

```bash
nix shell --system x86_64-darwin nixpkgs/nixpkgs-26.05-darwin#python3
python3 -c "import ctypes; ctypes.cdll.LoadLibrary('./libgnutls.30.dylib')"
```

</details>

## License

[GPL-3.0-only](LICENSES/GPL-3.0-only.txt). Generated and configuration files are licensed under [CC0-1.0](LICENSES/CC0-1.0.txt) (see [`REUSE.toml`](REUSE.toml)).
