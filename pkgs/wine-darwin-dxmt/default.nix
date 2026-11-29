# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# wine-darwin with DXMT in place of Wine's builtin d3d DLLs. Each patcher directory
# pairs one DXMT release with the Wine patches it needs (dxmt-0.80 adds Chromium/CEF
# GPU compositing) and stays as it is once a newer one replaces it. The table below
# says which Wine releases each patcher accepts; for a release that none accepts this
# returns null, so callers can leave the package out.
{
  lib,
  callPackage,
  wine-darwin,
}:

let
  # Newest patcher first: a release gets the first patcher that accepts it. A patcher
  # accepts a release that falls in one of its `ranges` or is listed in `versions`:
  #   ranges   = [ { min = "11.19"; max = "12.0"; } ];  min inclusive, max exclusive,
  #                                                      and max = null means no upper bound
  #   versions = [ "12.0" ];                             single releases, checked one by one
  # Supporting a new release therefore only means editing these lists. A patch that
  # stops applying to an accepted release fails that release's build in its patch phase.
  patchers = [
    {
      package = ./dxmt-0.80;
      # Before 11.19 the winemac patches no longer apply (checked against 11.0 to 11.18)
      ranges = [
        {
          min = "11.19";
          max = "12.0";
        }
      ];
      versions = [ ];
    }
  ];

  inherit (wine-darwin) version;

  inRange =
    range:
    lib.versionAtLeast version range.min
    && (range.max or null == null || lib.versionOlder version range.max);

  accepts =
    patcher: lib.any inRange (patcher.ranges or [ ]) || lib.elem version (patcher.versions or [ ]);

  patcher = lib.findFirst accepts null patchers;
in
if patcher == null then null else callPackage patcher.package { inherit wine-darwin; }
