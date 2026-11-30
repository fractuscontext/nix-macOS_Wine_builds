# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Draw geometry realizations on every Direct2D render target, not only on command lists, which leaves parts of Photoshop's UI unpainted";
  source = "https://github.com/stardazed/wine-patches/blob/main/patches/11.19/d2d1-0001-Draw-geometry-realizations-on-all-render-targets.patch";
  # Applies without fuzz to every Wine release from 11.0 to 11.23; upstream master still has the semi-stub
  ranges = [
    {
      min = "11.0";
      max = "12.0";
    }
  ];
  default = false;
}
