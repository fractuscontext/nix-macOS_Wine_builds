# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Make DXCore's IsPropertySupported report the adapter properties GetProperty supports, instead of always FALSE";
  source = "https://github.com/stardazed/wine-patches/blob/main/patches/11.19/0001-dxcore-Report-supported-properties-from-IsPropertySupported.patch";
  # Applies without fuzz to every Wine release from 11.0 to 11.23
  ranges = [
    {
      min = "11.0";
      max = "12.0";
    }
  ];
  default = false;
}
