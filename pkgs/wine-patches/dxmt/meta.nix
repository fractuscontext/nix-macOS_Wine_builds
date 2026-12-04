# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

# A function, because it also installs DXMT: nix/wine.nix passes the one for this Wine
{ dxmt }:
{
  description = "DXMT in place of Wine's builtin d3d DLLs, and Wine's side of it, so that Steam and other Chromium/CEF apps draw on the GPU";
  source = "https://github.com/3Shain/dxmt";
  # The patch doesn't apply before 11.19
  ranges = [
    {
      min = "11.19";
      max = "12.0";
    }
  ];
  default = true;

  postInstall = ''
    for dir in ${dxmt}/*; do
      cp -f $dir/* $out/lib/wine/$(basename $dir)/
    done
  '';
}
