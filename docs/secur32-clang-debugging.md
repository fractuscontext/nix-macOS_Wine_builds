<!--
SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>

SPDX-License-Identifier: MIT
-->

<!-- markdownlint-disable MD013 MD033 MD041 MD059 -->

# Secur32 / Clang: Why does `Secur32.dll` fail to initialize in x86_64 programs?

On ARM64 Wine (11.23+), x86_64 programs running under FEX stop while loading `secur32.dll` with `"Secur32.dll" failed to initialize`. Anything that touches TLS or authentication hits it, so CEF apps and Steam fail early. The same error shows up on Linux in [FEX-Emu/FEX#6013](https://github.com/FEX-Emu/FEX/discussions/6013).

The bug is in Clang older than 23 rather than in Wine or FEX. When ARM64EC code calls a variadic function through x86_64 code, Clang emits an exit thunk (`$iexit_thunk$cdecl$i8$varargs`) that doesn't copy the vararg payload in `x4`/`x5`, so the callee reads garbage. Wine's first RPC call to its service manager goes through that path, because sechost delay-loads rpcrt4 and calls `NdrClientCall2`, which is variadic. secur32 depends on sechost, so its initialization fails.

## Reproducing the bug

Clang 23 has been the default since [bf42fec](https://github.com/fractuscontext/wine-darwin-nix/commit/bf42fece3dc48774227da8592994093682ff49b8), so build Wine from the commit before it to get an affected build:

```bash
nix build github:fractuscontext/wine-darwin-nix/a8eef331baedfa626d288fd9ae50785f2ad75e74#wine_11_23
```

Then run the 64-bit WineTest for secur32 through [`wine-checks-wrapper`](../pkgs/wine-checks-wrapper/justfile), which uses a throwaway prefix:

```bash
nix run .#wine-checks-wrapper -- winetest "$(readlink result)" 64 -c -o "$PWD/secur32.report" secur32
```

The same failure shows up with `cefclient` from [Steam / CEF](steam-cef-debugging.md), even with the SwiftShader options, because the browser process exits before it opens a window:

```bash
"$WINE" /tmp/cef/Release/cefclient.exe --no-sandbox --in-process-gpu --use-angle=swiftshader 2>&1 | less
```

An affected build prints this line in both cases, while a fixed build passes the tests and opens the window:

```text
err:module:loader_init "Secur32.dll" failed to initialize, aborting
```

## Fix

I found this at [FEX-Emu/FEX#6013](https://github.com/FEX-Emu/FEX/discussions/6013#discussioncomment-18859656).

Fixed in [llvm/llvm-project#208453](https://github.com/llvm/llvm-project/pull/208453). [`default.nix`](../default.nix) builds ARM64 Wine with `stdenvArm64 ? pkgs.llvmPackages_23.stdenv` for this reason. If you override `stdenvArm64`, keep it on Clang 23 or later.
