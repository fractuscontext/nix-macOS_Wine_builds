# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Report a process's real memory use instead of Rosetta's huge address space, so games stop lowering their textures";
  source = "https://github.com/BCD1210/soju/blob/main/patches/engine/0002-commit-charge-footprint.patch";
  # Checked with a dry run against every Wine release from 11.0 to 11.23. Only the
  # x86_64 builds run under Rosetta; from 11.23 Wine builds natively for ARM64
  # (pkgs/wine_11_23), where this patch has nothing to fix
  ranges = [
    {
      min = "11.0";
      max = "11.23";
    }
  ];
  default = true;
}
