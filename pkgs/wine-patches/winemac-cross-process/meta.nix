# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Let Steam and other Chromium/CEF apps show the output of their GPU process in their window (the dxmt patch's winemac part, without DXMT)";
  # DXMT's winemac patches (pkgs/wine-patches/dxmt), rebased onto Wine 11.23
  source = "https://github.com/3Shain/dxmt";
  # 11.19 to 11.22 get these changes from the dxmt patch; from 11.23 Wine builds
  # natively for ARM64, where the prebuilt DXMT can't load, so they come from here
  ranges = [
    {
      min = "11.23";
      max = "12.0";
    }
  ];
  default = true;
}
