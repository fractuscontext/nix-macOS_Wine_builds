<!--
SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>

SPDX-License-Identifier: MIT
-->

<!-- markdownlint-disable MD013 MD033 MD041 MD059 -->

# Wine 11.23+ / AMFI: Why is the ARM64 loader stopped with `Killed: 9`?

Set `WINE` to the Wine you want to test first. That's `result/bin/wine` after `nix build`, or `bin/wine` in a download:

```bash
export WINE=./wine-<version>/bin/wine
```

A working 11.23+ ARM64 build ([`pkgs/wine_11_23`](../pkgs/wine_11_23/default.nix)) should print the Windows version:

```bash
"$WINE" cmd /c ver
# Microsoft Windows 10.0.19045
```

On stock macOS, every invocation dies immediately with `Killed: 9` (exit `137`). Per the [Wine 11.23 changelog](https://gitlab.winehq.org/wine/wine/-/releases/wine-11.23), the ARM64 loader (`lib/wine/aarch64-unix/wine.app/Contents/MacOS/wine`) switches to 4K pages and reserves the low 8GB via `PAGEZERO`, requiring the restricted `com.apple.developer.cross-architecture-support` entitlement. Ad-hoc Nix builds cannot include an Apple provisioning profile (supplying one requires `CODESIGN_IDENTITY` and `PROVISIONING_PROFILE` at configure time).

**Option A: Disable SIP & AMFI globally:**

1. In Recovery, run `csrutil disable` (set **Permissive Security** in Startup Security Utility if `nvram` ignores `boot-args`), then reboot.
2. Run `sudo nvram boot-args="amfi_get_out_of_my_way=1"` and reboot.

Revert afterwards with `sudo nvram -d boot-args` and `csrutil enable` in Recovery.

## Keeping AMFI on (allowlist the loader by cdhash)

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
