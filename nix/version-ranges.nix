# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: MIT

# Which Wine releases a patch in pkgs/wine-patches supports, as its meta.nix says:
#   ranges   = [ { min = "11.0"; max = "12.0"; } ];  min inclusive, max exclusive,
#                                                     and max = null means no upper bound
#   versions = [ "12.0" ];                            single releases, checked one by one
{ lib }:

{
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
