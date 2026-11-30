# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# Which Wine releases something supports, shared by the Wine recipes in default.nix and
# the patches in pkgs/wine-patches. Both describe their support the same way:
#   ranges   = [ { min = "11.0"; max = "12.0"; } ];  min inclusive, max exclusive,
#                                                     and max = null means no upper bound
#   versions = [ "12.0" ];                            single releases, checked one by one
{ lib }:

{
  # range "11.0" "12.0" -> { min = "11.0"; max = "12.0"; }, so a range fits on one line
  range = min: max: { inherit min max; };

  # accepts "11.23" { ranges = ...; versions = ...; } -> bool
  accepts =
    version:
    {
      ranges ? [ ],
      versions ? [ ],
      ...
    }:
    lib.any (
      range:
      lib.versionAtLeast version range.min
      && (range.max or null == null || lib.versionOlder version range.max)
    ) ranges
    || lib.elem version versions;
}
