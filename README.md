<!--
SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>

SPDX-License-Identifier: GPL-3.0-only
-->

<!-- markdownlint-disable MD013 MD033 MD041 MD059 -->

# Wine binaries for macOS (with CEF patches & Nix)

[![Release build status](https://github.com/fractuscontext/wine-darwin-nix/actions/workflows/release-build.yml/badge.svg)](https://github.com/fractuscontext/wine-darwin-nix/actions/workflows/release-build.yml) [![Latest release](https://img.shields.io/github/v/release/fractuscontext/wine-darwin-nix?label=download)](https://github.com/fractuscontext/wine-darwin-nix/releases/latest)

Wine 11 builds for macOS with CEF patches (so Steam works), [DXMT](https://github.com/3Shain/dxmt) v0.80, and MoltenVK.

Everything in this repo is proudly built with [![Nix](https://img.shields.io/badge/Nix-5277C3?logo=nixos&logoColor=white)](https://nixos.org/) on GitHub Actions; so it's reproducible, has zero hidden dependency, and skips Xcode entirely (unlike most builds), and you can build it yourself.

## Getting Started (for normal users)

### 1. Choose Your Build

| | Wine 11.23+ | Wine 11.0 - 11.22 |
| :--- | :--- | :--- |
| **Requirements** | macOS 27+ (Apple Silicon) | macOS 15 ↔ 27 (Apple Silicon) |
| **Emulation** | Native ARM64 + [FEX-Emu](https://fex-emu.com/) *(no Rosetta)* | `darwin-x86_64` via Rosetta 2 |
| **DirectX 10 & 11** | `wined3d` over KosmicKrisp (max `9_3`; DXMT is `x86_64`-only) | Works ([DXMT](https://github.com/3Shain/dxmt) v0.80 over Metal) |
| **Vulkan** | KosmicKrisp | MoltenVK |
| **Steam & CEF** | CPU only (SwiftShader) | Works (cross-process Metal GPU) |

> **Shared across both builds:** GnuTLS (HTTPS) & GStreamer are included; OpenGL 4.2+ is not supported (macOS caps at 4.1).

### 2. Download

Open the release page for your track and grab the `.zip` under **Assets**:

| Track | Release | Recommended | Fallback |
| :--- | :--- | :--- | :--- |
| **Wine 11.23+** | [![Download latest](https://img.shields.io/github/v/release/fractuscontext/wine-darwin-nix?label=download&logo=github)](https://github.com/fractuscontext/wine-darwin-nix/releases/latest) | `wine-<version>-patched.zip` *(+ CrossOver patches)* | `wine-<version>.zip` *(vanilla)* |
| **Wine 11.0 - 11.22** | [![Download wine-11.22](https://img.shields.io/badge/download-wine--11.22-blue?logo=github)](https://github.com/fractuscontext/wine-darwin-nix/releases/tag/wine-11.22) | `wine-11.22-patched.zip` *(+ [optional patches](#patches))* | `wine-11.22.zip` *(base + DXMT & Steam patches)* |

*If an app misbehaves, try the fallback `.zip` and mention which archive you used in bug reports.*

### 3. Setup

Unzip your download, strip the macOS quarantine attribute, and test with `clock` or the [Steam installer](https://store.steampowered.com/about):

```bash
xattr -dr com.apple.quarantine wine-*/
./wine-*/bin/wine clock
```

> [!WARNING]
> **Wine 11.23+ (macOS 27+):** Wine 11.23 dropped Rosetta 2 to support macOS beyond 27, so it requires disabling SIP and AMFI:
>
> ```bash
> csrutil disable                                              # in Recovery
> sudo nvram boot-args="amfi_get_out_of_my_way=1"              # then reboot
> ```
>
> To keep AMFI on and only turn off SIP's debugging restrictions, allowlist the loader's cdhash instead, see [Keeping AMFI on](#keeping-amfi-on-allowlist-the-loader-by-cdhash).

> [!NOTE]
> **Wine 11.0 - 11.22 (macOS 15 ↔ 27):** Install Rosetta 2:
>
> ```bash
> softwareupdate --install-rosetta
> ```

> [!TIP]
> **Running Steam or CEF apps on Wine 11.23+:** KosmicKrisp lacks geometry shaders and pipeline statistics queries (capping `wined3d` at feature level `9_3`), so GPU rendering is unavailable. Launch Steam/CEF apps with `--no-sandbox --in-process-gpu --use-angle=swiftshader` to render on the CPU (not needed on 11.0 – 11.22).

## Getting Started (for Nix users)

> [!NOTE]
> **First build only:** Create the `ccache` directory:
>
> ```bash
> sudo mkdir -m0770 -p /nix/var/cache/ccache && sudo chown root:nixbld /nix/var/cache/ccache
> ```

### Decide which package you need

List all available packages directly:

```bash
nix eval --json github:fractuscontext/wine-darwin-nix#packages.aarch64-darwin --apply builtins.attrNames
```

- `wine-unstable`: latest vanilla Wine (native ARM64 with FEX, no patches)
- `wine-unstable-patched`: latest Wine with all applicable patches
- `wine_<major>_<minor>`: specific release, with DXMT where it applies (`11.19`–`11.22`, e.g. `wine_11_22`; append `-patched` to include all applicable patches)

### Add to Your System

Try a package first without adding it to your flake:

```bash
nix run github:fractuscontext/wine-darwin-nix#wine_11_22 -- winecfg
nix run github:fractuscontext/wine-darwin-nix#wine-unstable -- cmd /c ver # ARM64
nix run github:fractuscontext/wine-darwin-nix#wine-unstable -- 'C:\windows\syswow64\cmd.exe' /c "echo %PROCESSOR_ARCHITECTURE%" # x86 via FEX
```

Add the flake input and install via **nix-darwin** or **Home Manager** (pass `inputs` via `specialArgs`):

```nix
# flake.nix
inputs.wine-darwin-nix.url = "github:fractuscontext/wine-darwin-nix";

# nix-darwin
environment.systemPackages = [ inputs.wine-darwin-nix.packages.aarch64-darwin.wine_11_22 ];

# Home Manager
home.packages = [ inputs.wine-darwin-nix.packages.aarch64-darwin.wine_11_22 ];
```

### Patches

Customize patches on any Wine package with `withPatches` using `ps.defaults`, `ps.all`, or specific patch names:

```nix
let
  wine-darwin = inputs.wine-darwin-nix.packages.aarch64-darwin;
in
[
  (wine-darwin.wine_11_22.withPatches (ps: ps.defaults)) # default patches
  (wine-darwin.wine_11_22.withPatches (ps: ps.all)) # all applicable patches (same as -patched)
  (wine-darwin.wine_11_22.withPatches (ps: [ ps.cw20760-rosetta2-thunks ])) # DXMT + named patches
  (wine-darwin.wine_11_22.withPatches (ps: lib.remove ps.opengl-batch ps.defaults)) # defaults minus one
]
```

See the full list of patches and supported Wine versions in [`pkgs/wine-patches/`](pkgs/wine-patches/).

## Handy Tools for DevOps / forks

This flake exposes helper apps for packaging standalone archives and running automated test suites.

### Portable Wine archives (`create-portable`)

Bundles any Wine package from this flake (`x86_64` or ARM64) into a standalone `.zip` that runs without Nix, using [nix-dylibbundler](./nix-dylibbundler/README.md):

```bash
nix run github:fractuscontext/wine-darwin-nix#create-portable -- \
  -i "$(nix build --print-out-paths github:fractuscontext/wine-darwin-nix#wine_11_22)" \
  -o my-wine.zip
```

The zip's top-level directory matches the Nix store path name without the hash.

### Portable FEX archives (`create-portable-fex`)

Packages the `fex_2611` build (`libarm64ecfex.dll`, `libwow64fex.dll`, `fex.reg`, license, and README) for external ARM64 Wine 11.23+ builds compiled with `arm64ec` in `--enable-archs`. Because FEX's DLLs only import Wine's own DLLs, no host dylibs are bundled.

```bash
# Build the zip (pass -i <store-path> to override the default fex_2611 build)
nix run github:fractuscontext/wine-darwin-nix#create-portable-fex -- -o fex.zip

# Install into a Wine prefix (remaps Wow64 amd64/x86 from xtajit to FEX)
cp fex-*/libarm64ecfex.dll fex-*/libwow64fex.dll "$WINEPREFIX/drive_c/windows/system32/"
wine regedit fex-*/fex.reg
```

### Automated tests (`wine-checks-wrapper`)

Runs [WineTest](https://gitlab.winehq.org/wine/wine/-/wikis/Conformance-Tests) conformance suites and x86-64 emulation benchmarks (Coreinfo, 7-Zip, y-cruncher) in throwaway prefixes:

```bash
# List available jobs
nix run github:fractuscontext/wine-darwin-nix#wine-checks-wrapper

# Run WineTest locally (always pass -o; test.winehq.org rejects patched builds)
nix run github:fractuscontext/wine-darwin-nix#wine-checks-wrapper -- \
  winetest result 64 -c -o "$PWD/out64.report" d3d11 dxgi
```

## Testing guide / debugging

Point `WINE` at the binary under test (`result/bin/wine` from `nix build`, or `./wine-<version>/bin/wine` from a release archive):

```bash
export WINE=./wine-<version>/bin/wine
```

### Prefix startup (GStreamer deadlock)

<details>
<summary>Verify prefix creation and isolate <code>kernel32.dll</code> / GStreamer deadlocks</summary>

Boot a clean prefix:

```bash
WINEPREFIX=/tmp/testprefix "$WINE" clock
```

If it fails with `wine: could not load kernel32.dll, status c0000135`, retry with `winegstreamer` disabled:

```bash
rm -rf /tmp/testprefix
WINEPREFIX=/tmp/testprefix WINEDLLOVERRIDES="winegstreamer=d" "$WINE" clock
```

If `clock` starts cleanly, GStreamer's dylibs are either missing from the bundle or deadlocking against host libraries ([WineHQ #51086](https://bugs.winehq.org/show_bug.cgi?id=51086)).

</details>

### Native ARM64 launch & `Killed: 9` (Wine 11.23+)

<details>
<summary>Verify ARM64 launch and configure SIP / AMFI or cdhash allowlisting</summary>

A working 11.23+ ARM64 build ([`pkgs/wine_11_23`](pkgs/wine_11_23/default.nix)) should print the Windows version:

```bash
"$WINE" cmd /c ver
# Microsoft Windows 10.0.19045
```

On stock macOS, every invocation dies immediately with `Killed: 9` (exit `137`). Per the [Wine 11.23 changelog](https://gitlab.winehq.org/wine/wine/-/releases/wine-11.23), the ARM64 loader (`lib/wine/aarch64-unix/wine.app/Contents/MacOS/wine`) switches to 4K pages and reserves the low 8GB via `PAGEZERO`, requiring the restricted `com.apple.developer.cross-architecture-support` entitlement. Ad-hoc Nix builds cannot include an Apple provisioning profile (supplying one requires `CODESIGN_IDENTITY` and `PROVISIONING_PROFILE` at configure time).

**Option A: Disable SIP & AMFI globally:**

1. In Recovery, run `csrutil disable` (set **Permissive Security** in Startup Security Utility if `nvram` ignores `boot-args`), then reboot.
2. Run `sudo nvram boot-args="amfi_get_out_of_my_way=1"` and reboot.

Revert afterwards with `sudo nvram -d boot-args` and `csrutil enable` in Recovery.

#### Keeping AMFI on (allowlist the loader by cdhash)

**Option B: Keep AMFI enforcing:** Use [`amfi-allow`](https://github.com/Lakr233/amfi-allow) to add only the Wine loader's cdhash to `com.apple.security.coderequirements.plist`, leaving AMFI enabled and disabling only SIP debugging restrictions:

1. In Recovery, run `csrutil enable --without debug`, then reboot (clear any prior AMFI boot-arg with `sudo nvram -d boot-args`).
2. Allowlist the loader:

   ```bash
   AMFI_ALLOW=$(nix build --no-link --print-out-paths .#amfi-allow)
   WINE=$(nix build --no-link --print-out-paths .#wine-unstable)
   sudo "$AMFI_ALLOW/bin/amfi-allow" allow \
     "$WINE/lib/wine/aarch64-unix/wine.app/Contents/MacOS/wine"
   ```

Use `amfi-allow status` to inspect and `sudo amfi-allow off` to clear.

- **Ephemeral:** The override lives in `amfid`'s heap and resets on reboot or `amfid` restart. Re-run `allow`, or pass `allow --hold 60 <loader>` while launching (admitted processes keep running).
- **Per-build:** Re-signing changes the cdhash, so re-run after rebuilding Wine. The portable zip's `wine.app` shares the Nix store build's cdhash.
- **No code patching:** Requires root + `task_for_pid` (`--without debug`) to flip a heap flag (`vm.cs_system_enforcement=1` stays intact). `amfid` checks with `kSecCSDoNotValidateResources`, so `_CodeSignature` resource-seal warnings from `codesign --verify` are harmless.

</details>

### FEX emulation (Wine 11.23+)

<details>
<summary>Verify ARM64 binary and FEX DLL loading for 32-bit and 64-bit x86 apps</summary>

1. Confirm Wine is native ARM64 (no Rosetta):

   ```bash
   file "$WINE"
   # Mach-O 64-bit executable arm64
   ```

2. Verify 32-bit x86 loads `libwow64fex.dll` and prints `x86`:

   ```bash
   WINEDEBUG=+loaddll "$WINE" 'C:\windows\syswow64\cmd.exe' /c 'echo %PROCESSOR_ARCHITECTURE%' 2>&1 | grep -e fex -e '^x86'
   ```

3. Verify 64-bit x86-64 loads `libarm64ecfex.dll` (`hh.exe` is ARM64EC and only confirms wiring; test a real x86-64 `.exe` to exercise translation):

   ```bash
   WINEDEBUG=+loaddll "$WINE" hh.exe 2>&1 | grep fex   # closes when you close the help window
   WINEDEBUG=+loaddll "$WINE" /path/to/program.exe 2>&1 | grep fex
   ```

If neither FEX DLL loads, see [Portable FEX archives](#portable-fex-archives-create-portable-fex).

</details>

### MoltenVK & DXMT (Direct3D 10/11)

<details>
<summary>Verify GPU detection and DXMT loading with DxCapsViewer</summary>

Grab the [DxCapsViewer](https://github.com/microsoft/DxCapsViewer) release `.exe`.

1. Check MoltenVK version and detected Apple GPU:

   ```bash
   MVK_CONFIG_LOG_LEVEL=3 "$WINE" /path/to/dxcapsviewer.exe
   ```

2. Check DXMT DLL loading and Metal Performance HUD:

   ```bash
   WINEDLLOVERRIDES="dxgi,d3d11,d3d10core=b" WINEDEBUG=+loaddll MTL_HUD_ENABLED=1 \
     "$WINE" /path/to/dxcapsviewer.exe 2>&1 | grep -iE "err:module|winemetal|d3d11|dxgi"
   ```

DXMT v0.80 covers D3D10/11 only; D3D9 falling back to `wined3d` (`wined3d_guess_card_vendor "Apple"`) is expected.

</details>

### CEF / Steam GPU rendering

<details>
<summary>Verify out-of-process GPU acceleration and debug black windows or missing fonts</summary>

Extract the Windows 64-bit Sample Application (`cefclient`) from [CEF builds](https://cef-builds.spotifycdn.com/index.html) to `/tmp/cef`. It exercises Steam's out-of-process GPU pipeline without requiring a login:

```bash
WINEPREFIX=/tmp/cefprefix "$WINE" /tmp/cef/Release/cefclient.exe --url=chrome://gpu --enable-logging=stderr 2> /tmp/cef.log
```

**Expected:** The page renders, `chrome://gpu` reports hardware acceleration, and resizing does not black out.

**Black window:**

```bash
grep -c 'cross-process swapchain not supported' /tmp/cef.log                               # DXMT swapchain rejected (dxmt-cross-process.py missing)
grep -ci 'gpu process.*exit\|crash' /tmp/cef.log                                           # GPU process crash-looping
WINEDEBUG=+macdrv "$WINE" /tmp/cef/Release/cefclient.exe 2>&1 | grep 'Cross-process child' # patch 0002 missing
```

**Missing text:** Check `/tmp/cef.log` for `cannot find the FreeType font library`. Pass `--disable-gpu` (`-cef-disable-gpu` for Steam) to test software rendering as a control.

</details>

### HTTPS / TLS (GnuTLS)

<details>
<summary>Verify <code>libgnutls</code> loading and portable dylib linkage</summary>

Trace `dlopen` for GnuTLS (a broken build logs `Failed to load libgnutls, secure connections will not be available`):

```bash
WINEDEBUG=+module "$WINE" iexplore.exe "[https://google.com](https://google.com)" 2>&1 | grep -E "(dlopen|gnutls)"
```

In a portable archive, confirm `libgnutls` is bundled and linked:

```bash
cd wine-*/lib/wine/x86_64-unix
ls -l | grep gnutls
otool -L bcrypt.so crypt32.so | grep gnutls
```

To test `dyld` loading outside Wine, use `x86_64` Python from `nixpkgs-26.05-darwin` (macOS's `arch -x86_64 python3` behaves differently):

```bash
nix shell --system x86_64-darwin nixpkgs/nixpkgs-26.05-darwin#python3
python3 -c "import ctypes; ctypes.cdll.LoadLibrary('./libgnutls.30.dylib')"
```

</details>
