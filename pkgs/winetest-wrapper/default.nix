# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# `winetest-wrapper -i WINE_PATH [-a 32|64] [-- WINETEST_ARGS...]`: runs today's
# WineTest against a Wine build (see winetest-wrapper.sh).
{
  writeShellApplication,
  coreutils,
  curl,
}:

writeShellApplication {
  name = "winetest-wrapper";

  runtimeInputs = [
    coreutils
    curl
  ];

  text = builtins.readFile ./winetest-wrapper.sh;

  meta = {
    description = "Run today's WineTest against a Wine build";
    homepage = "https://gitlab.winehq.org/wine/wine/-/wikis/Conformance-Tests";
    platforms = [ "aarch64-darwin" ];
  };
}
