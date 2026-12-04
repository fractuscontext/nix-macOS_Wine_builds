# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

{
  description = "Draw at the Mac's native resolution by default (RetinaMode=Y, 192 DPI), instead of blurry scaled windows";
  source = "https://github.com/fractuscontext/wine-darwin-nix";
  ranges = [
    {
      min = "11.0";
      max = "12.0";
    }
  ];
}
