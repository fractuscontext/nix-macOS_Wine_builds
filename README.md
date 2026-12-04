<!--
SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>

SPDX-License-Identifier: MIT
-->

<!-- markdownlint-disable MD013 MD033 MD041 MD059 -->

# Wine binaries for macOS (with CEF patches & Nix)

[![Release build status](https://github.com/fractuscontext/wine-darwin-nix/actions/workflows/release-build.yml/badge.svg)](https://github.com/fractuscontext/wine-darwin-nix/actions/workflows/release-build.yml) [![Latest release](https://img.shields.io/github/v/release/fractuscontext/wine-darwin-nix?label=download)](https://github.com/fractuscontext/wine-darwin-nix/releases/latest)

Wine 11 builds for macOS, as vanilla Wine and as `-patched` builds with CEF patches (so Steam works) and [DXMT](https://github.com/3Shain/dxmt).

Everything in this repo is proudly built with [![Nix](https://img.shields.io/badge/Nix-5277C3?logo=nixos&logoColor=white)](https://nixos.org/) on GitHub Actions; so it's reproducible, skips Xcode entirely (unlike most builds), and you can build it yourself.

Most community builds are uploaded by hand, so nobody would notice if the uploader's machine was compromised. Here, you can check how every build is made.

This README has a few parts:

- [Download and run Wine](#getting-started-for-normal-users), if you just want to use Windows apps
- [Install Wine with Nix](#getting-started-for-nix-users), and pick your own patches
- [Build it yourself](#build-it-yourself-for-forks): [Wine](#build-wine), [portable Wine](#make-it-portable) that runs without Nix, [FEX](#build-fex), and [DXMT with LLVM](#build-dxmt-and-llvm)
- [Troubleshooting](#troubleshooting), if something doesn't work

## Getting Started (for normal users)

### 1. Choose & Download Your Build

| | Wine 11.23+ | Wine 11.0 - 11.22 |
| :--- | :--- | :--- |
| **Requirements** | macOS 27+ (Apple Silicon) | macOS 15 up to 27 |
| **Emulation** | Native ARM64 + [FEX-Emu](https://fex-emu.com/) *(no Rosetta)* | `darwin-x86_64` / Rosetta 2 |
| **DirectX 10 & 11** | Basic (OpenGL), or DXMT in `-patched` | Basic (OpenGL), or DXMT v0.80 in `-patched` (11.19+) |
| **Vulkan** | KosmicKrisp | MoltenVK |
| **Steam & CEF** | Works in `-patched` (Metal GPU) | Works in `-patched` (Metal GPU, 11.19+) |
| **Download Link** | [![Download latest](https://img.shields.io/github/v/release/fractuscontext/wine-darwin-nix?label=download&logo=github)](https://github.com/fractuscontext/wine-darwin-nix/releases/latest) | [![Download wine-11.22](https://img.shields.io/badge/download-wine--11.22-blue?logo=github)](https://github.com/fractuscontext/wine-darwin-nix/releases/tag/wine-11.22) |
| **What to download** | `-patched.zip`: DXMT 0.81-rc.0, CEF, CrossOver and [community patches](pkgs/wine-patches/) **(Recommended)** <br> <br> `.zip`: upstream Wine with FEX | `-patched.zip`: DXMT 0.80 (11.19+), CEF, CrossOver and [community patches](pkgs/wine-patches/) **(Recommended)** <br> <br> `.zip`: upstream Wine |

### 2. Setup

Unzip your download, then:

```bash
xattr -dr com.apple.quarantine wine-*/    # Unquarantine binary
./wine-*/bin/wine wineboot -u             # Update your prefix, if you've used another Wine build before
./wine-*/bin/wine clock                   # Run any program you like
```

> [!WARNING]
> Wine 11.23+ won't start until you turn off SIP and AMFI, because it needs an entitlement that only Apple can grant:
>
> ```bash
> csrutil disable                                    # in Recovery
> sudo nvram boot-args="amfi_get_out_of_my_way=1"    # then reboot
> ```
>
> If you'd rather keep AMFI on, [allow only Wine](docs/amfi-debugging.md#keeping-amfi-on-allowlist-the-loader-by-cdhash) instead.

## Getting Started (for Nix users)

Find out which specific Wine package you want:

```bash
nix eval --json github:fractuscontext/wine-darwin-nix#packages.aarch64-darwin --apply builtins.attrNames
```

- `wine-unstable`: latest vanilla Wine (native ARM64 with FEX, no patches)
- `wine-unstable-patched`: latest Wine with all applicable patches
- `wine_<major>_<minor>`: specific release, with DXMT where it applies (`11.19`–`11.22`, e.g. `wine_11_22`; append `-patched` to include all applicable patches)

You can try Wine before adding it into your enviroment. Since Wine is compiled on your Mac, so the first time takes a while:

```bash
nix run github:fractuscontext/wine-darwin-nix#wine_11_22-patched -- winecfg
```

- `wine_<major>_<minor>` is a specific release, and `wine-unstable` is the latest (11.23+ needs [SIP and AMFI off](#2-setup))
- Add `-patched` for DXMT (11.19+) and every patch that applies
- `nix flake show github:fractuscontext/wine-darwin-nix` lists everything

### Add to Your System

```nix
# flake.nix
inputs.wine-darwin-nix.url = "github:fractuscontext/wine-darwin-nix";

# nix-darwin (for Home Manager, use home.packages)
environment.systemPackages = [ inputs.wine-darwin-nix.packages.aarch64-darwin.wine_11_22-patched ];
```

### Patches

To pick [patches](pkgs/wine-patches/) yourself, use `withPatches` on a package without `-patched`:

```nix
wine_11_22.withPatches (ps: [ ps.dxmt ps.cw20760-rosetta2-thunks ]) # only these
wine_11_22.withPatches (ps: lib.remove ps.opengl-batch ps.all) # everything except one
```

`ps.all` is every patch that supports your Wine version, like `-patched`.

## Build it yourself (for forks)

You need an Apple Silicon Mac with Nix and Rosetta 2, but not Xcode. Run these commands in a clone of this repo.

### Build Wine

```bash
nix build .#wine_11_22-patched    # or any other package
./result/bin/wine clock
```

If you rebuild often, you can use `ccache`. Create its folder once, then add `ccache.` in front of the package:

```bash
sudo mkdir -m0770 -p /nix/var/cache/ccache && sudo chown root:nixbld /nix/var/cache/ccache
nix build .#ccache.wine_11_22-patched
```

### Make it portable

The build above only runs on Macs that have its libraries in `/nix/store`. To make a `.zip` that runs without Nix, like the downloads on GitHub:

```bash
nix run .#create-portable -- -i result -o /my/path/my-wine.zip
```

On the other Mac, follow [Setup](#2-setup).

### Build FEX

[FEX](https://fex-emu.com/) runs x86 programs on ARM64 Wine, and Wine 11.23+ here already includes it.

```bash
nix build .#fex_2611
```

You can also add it to another ARM64 Wine 11.23+, if that Wine was compiled with `arm64ec` in `--enable-archs`:

```bash
nix run .#create-portable-fex -- -o fex.zip && unzip fex.zip
cp fex-*/*.dll "$WINEPREFIX/drive_c/windows/system32/"
wine regedit fex-*/fex.reg
```

### Build DXMT and LLVM

```bash
nix build .#dxmt_0_81        # also builds LLVM 15 and the other compilers
nix build .#llvm_15-arm64    # only LLVM 15
```

DXMT's shaders need the GPU to compile, so keep `sandbox` off in `nix.conf`, which is the default on macOS.

## Troubleshooting

| Component | Troubleshooting & Verification |
| --- | --- |
| **FEX / Rosetta** | [Is x86 code translated by FEX or Rosetta 2?](docs/fex-verification.md) |
| **MoltenVK / KosmicKrisp / DXMT** | [Are the Vulkan and Direct3D 11 backends loaded?](docs/dxmt-verification.md) |
| **Steam / CEF** | [Why does out-of-process GPU rendering fail?](docs/steam-cef-debugging.md) |
| **AMFI & Wine 11.23+** | [Why is the ARM64 loader stopped with `Killed: 9`?](docs/amfi-debugging.md) |
| **Wine (winemac.drv)** | [How do we render at native Retina resolution?](docs/retina-debugging.md) |
| **Wine (GnuTLS)** | [Why do TLS connections fail?](docs/gnutls-debugging.md) |
| **Wine (GStreamer)** | [Why does prefix startup fail on `kernel32.dll` (`c0000135`)?](docs/gstreamer-debugging.md) |
| **Tests, in general** | TBD |

## Contributing

This repo is a downstream playground for upstream [Nixpkgs](https://github.com/NixOS/nixpkgs). All PRs are welcome!

For commit messages, basic [Conventional Commits](https://www.conventionalcommits.org/) or the [Nixpkgs style](https://github.com/NixOS/nixpkgs/blob/master/CONTRIBUTING.md#commit-conventions) is fine.

Package names follow the [Nixpkgs rules](https://github.com/NixOS/nixpkgs/blob/master/pkgs/README.md#package-naming). `pname` is the upstream name in lowercase, without the version, e.g. `wine`. If there are several versions, add it to the package name, e.g. `wine_11_22`.
