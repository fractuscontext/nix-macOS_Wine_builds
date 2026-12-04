<!--
SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
SPDX-FileContributor: Claude (AI-generated)

SPDX-License-Identifier: CC0-1.0
-->

<!-- markdownlint-disable MD013 -->

# xcrun-metal

## Purpose

Apple's command-line shader compiler, `xcrun metal`, only comes with Xcode. `xcrun-metal` compiles Metal shaders to `.air` files without it, so that projects such as DXMT can be built on any Mac.

## How to use

With Nix:

```bash
nix run .#xcrun-metal -- -c shader.metal -o shader.air
```

Without Nix, using Apple's Command Line Tools (`xcode-select --install`):

```bash
clang -fobjc-arc -framework Foundation -framework Metal xcrun-metal.m -o xcrun-metal
./xcrun-metal -c shader.metal -o shader.air
```

Other arguments are ignored, so a build that calls `xcrun metal` can use it under the name `xcrun`.

## How it works

macOS has its own copy of the Metal compiler, because apps can compile shaders while they run. `xcrun-metal` asks that copy to compile the source, saves the result as a `.metallib`, and copies the `.air` data out of it.

## Limitations

- It always compiles as Metal 3.1, and ignores `-std=`.
- The output targets the macOS version that it runs on, and ignores `--target=`.
- Nix builds that use it need `sandbox = false`, because the compiler needs the GPU driver.
- It saves the result through a private Apple method, which a macOS update could break.

## Related projects

- [DXMT](https://github.com/3Shain/dxmt) runs Direct3D games on Metal, and is what `xcrun-metal` was written for.
- [MetalLibraryArchive](https://github.com/YuAo/MetalLibraryArchive) documents the `.metallib` format.
- [Alyssa Rosenzweig's blog](https://alyssarosenzweig.ca/blog/asahi-gpu-part-n.html) covers the open source GPU drivers for Apple Silicon.

## License

[CC0 1.0](LICENSES/CC0-1.0.txt). I provide no warranty for this script.
