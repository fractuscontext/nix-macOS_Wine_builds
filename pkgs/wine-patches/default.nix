# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# Optional Wine patches, one folder each, with a meta.nix that says what the patch
# fixes, where it came from, which Wine releases it applies to (ranges and versions,
# see nix/version-ranges.nix) and whether it is on by default. Adding a patch means
# adding a folder; nothing here needs to change.
#
# A plain patch is a folder with patch.diff and a meta.nix holding an attribute set.
# A patch that needs more (DXMT, which also installs DLLs) makes meta.nix a function,
# called with callPackage, and sets `patches` and `postInstall` itself.
#
# Returns { <folder name> = { name; patches; postInstall; description; source; ranges;
# versions; default; }; }
{ lib, callPackage }:

let
  folders = lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./.);

  load =
    name:
    let
      file = ./${name}/meta.nix;
      meta =
        if lib.isFunction (import file) then
          removeAttrs (callPackage file { }) [
            "override"
            "overrideDerivation"
          ]
        else
          import file;
      diff = ./${name}/patch.diff;
    in
    {
      versions = [ ];
      default = false;
      patches = lib.optional (builtins.pathExists diff) diff;
      postInstall = "";
    }
    // meta
    // {
      inherit name;
    };
in
lib.mapAttrs (name: _: load name) folders
