# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

{
  description = "Answer DXCore's IsDetachable adapter property with FALSE, which Adobe's LibXPUInfo asks for";
  source = "https://github.com/stardazed/wine-patches/blob/main/patches/11.19/0002-dxcore-Add-IsDetachable-property-semi-stub.patch";
  # Applies without fuzz from 11.14, where DXCore gained the code it extends, to 11.23
  ranges = [
    {
      min = "11.14";
      max = "12.0";
    }
  ];
  default = false;
}
