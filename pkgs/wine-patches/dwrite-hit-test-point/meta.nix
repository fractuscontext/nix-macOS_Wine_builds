# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Implement IDWriteTextLayout::HitTestPoint, which returned E_NOTIMPL before Wine 11.21";
  source = "https://github.com/stardazed/wine-patches/blob/main/patches/11.19/dwrite-0001-Implement-IDWriteTextLayout-HitTestPoint.patch";
  # Applies without fuzz from 11.2 to 11.20; 11.21 has upstream's own implementation (d84800d9)
  ranges = [
    {
      min = "11.2";
      max = "11.21";
    }
  ];
  default = false;
}
