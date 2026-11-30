# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# The passthru every Wine recipe in pkgs/wine_11_* shares, so a new recipe gets
# withPatches and .configure without copying them:
#   passthru = { ... } // import ../../nix/wine-passthru.nix {
#     inherit lib finalAttrs;
#     inherit (pkgs-aarch64) callPackage;
#   };
# callPackage builds what a patch needs besides its diff (DXMT's prebuilt DLLs).
{
  lib,
  finalAttrs,
  callPackage,
}:

let
  inherit (import ./version-ranges.nix { inherit lib; }) accepts;

  # The optional patches in pkgs/wine-patches, by folder name
  optionalPatches = import ../pkgs/wine-patches { inherit lib callPackage; };
in
{
  # Names of the optional patches this build carries (see withPatches)
  extraPatches = [ ];

  # Names of the optional patches that apply to this Wine release, for
  # docs/generate-versions.py (the package page)
  availablePatches = lib.attrNames (
    lib.filterAttrs (_: p: accepts finalAttrs.version p) optionalPatches
  );

  # What every optional patch says about itself in its meta.nix, for the same page
  patchInfo = lib.mapAttrs (_: p: {
    inherit (p)
      description
      source
      ranges
      versions
      default
      ;
  }) optionalPatches;

  # The same build with some of the optional patches in pkgs/wine-patches added:
  #   wine_11_22.withPatches (ps: [ ps.cw20760-rosetta2-thunks ])
  #   wine_11_22.withPatches (ps: ps.defaults)
  #   wine_11_22.withPatches (ps: lib.remove ps.opengl-batch ps.defaults)
  #   wine_11_22.withPatches (ps: ps.all)
  # ps holds every patch by folder name, plus `defaults`, the patches whose meta.nix
  # says default = true and that apply to this Wine release, and `all`, every patch
  # that applies to this Wine release. Picking a patch that
  # doesn't apply to this release fails with a message naming both. Each patch adds
  # its `patches` to the build and its `postInstall` after the recipe's own. Built
  # from finalPackage, so calling withPatches on a patched build adds to it.
  withPatches =
    select:
    let
      all = lib.filter (accepts finalAttrs.version) (lib.attrValues optionalPatches);
      ps = optionalPatches // {
        inherit all;
        defaults = lib.filter (p: p.default) all;
      };
      # Patches the build already carries (DXMT in wine_11_22) are skipped
      chosen = lib.filter (p: !lib.elem p.name finalAttrs.passthru.extraPatches) (
        map (
          p:
          if accepts finalAttrs.version p then
            p
          else
            throw "withPatches: patch ${p.name} doesn't apply to Wine ${finalAttrs.version}; widen its ranges in pkgs/wine-patches/${p.name}/meta.nix once it does"
        ) (select ps)
      );
    in
    if chosen == [ ] then
      finalAttrs.finalPackage
    else
      finalAttrs.finalPackage.overrideAttrs (old: {
        pname = "${old.pname}-patched";
        patches = (old.patches or [ ]) ++ lib.concatMap (p: p.patches) chosen;
        postInstall = (old.postInstall or "") + lib.concatMapStrings (p: p.postInstall) chosen;
        passthru = old.passthru // {
          extraPatches = old.passthru.extraPatches ++ map (p: p.name) chosen;
        };
      });

  # Like withPatches, but each chosen patch is tried in postPatch and skipped when it
  # doesn't apply to this release, so a new Wine release still builds when upstream
  # changed the code under a patch. wine_<major>_<minor>-patched uses it with ps.all.
  # A skipped patch's postInstall doesn't run, and the build log says what was skipped.
  tryPatches =
    select:
    let
      all = lib.filter (accepts finalAttrs.version) (lib.attrValues optionalPatches);
      ps = optionalPatches // {
        inherit all;
        defaults = lib.filter (p: p.default) all;
      };
      chosen = lib.filter (
        p: accepts finalAttrs.version p && !lib.elem p.name finalAttrs.passthru.extraPatches
      ) (select ps);
      applied = "$NIX_BUILD_TOP/applied-patches";
    in
    finalAttrs.finalPackage.overrideAttrs (old: {
      pname = "${old.pname}-patched";
      postPatch = ''
        touch ${applied}
        # tryPatch NAME FILE...: apply every file, or none of them
        tryPatch() {
          local name=$1 f done=()
          shift
          for f in "$@"; do
            if patch -p1 --dry-run -s < "$f" > /dev/null 2>&1; then
              patch -p1 -s --no-backup-if-mismatch < "$f"
              done+=("$f")
            else
              for ((i = ''${#done[@]} - 1; i >= 0; i--)); do patch -p1 -R -s --no-backup-if-mismatch < "''${done[i]}"; done
              echo "tryPatches: skipping $name, which doesn't apply to Wine ${finalAttrs.version}"
              return 0
            fi
          done
          echo "tryPatches: applied $name"
          echo "$name" >> ${applied}
        }
      ''
      + lib.concatMapStrings (
        p: "tryPatch ${p.name} ${lib.concatMapStringsSep " " (f: "${f}") p.patches}
"
      ) chosen
      + (old.postPatch or "");
      postInstall =
        (old.postInstall or "")
        + lib.concatMapStrings (
          p:
          lib.optionalString (p.postInstall != "") ''
            if grep -qx ${p.name} ${applied}; then
            ${p.postInstall}
            fi
          ''
        ) chosen;
      passthru = old.passthru // {
        extraPatches = old.passthru.extraPatches ++ map (p: p.name) chosen;
      };
    });

  # The same build stopped after ./configure (patches applied), keeping config.log:
  # a quick check that the toolchain and dependencies still fit. Built from
  # finalPackage, so a variant's .configure includes that variant's changes.
  configure = finalAttrs.finalPackage.overrideAttrs (old: {
    pname = "${old.pname}-configure";
    dontBuild = true;
    dontInstall = true;
    dontFixup = true;
    postConfigure = ''
      mkdir -p $out
      cp config.log $out/
    '';
  });
}
