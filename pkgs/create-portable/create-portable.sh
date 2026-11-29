# shellcheck shell=bash
# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# Turns a wine-darwin store path into a portable zip: the runtime only (no headers,
# import libs or build tools), with every external dylib bundled next to Wine's Unix
# libraries so it runs outside Nix. The zip is reproducible: fixed mtimes, sorted
# entries, and no uid/gid extra fields.
#
# bundlerPkgs and installNameTool are set by the Nix wrapper (pkgs/create-portable).

usage() {
  echo "Usage: create-portable -i STORE_PATH -o FILE.zip"
  echo "  -i  a wine-darwin build, e.g. \$(nix build --print-out-paths .#wine-darwin-dxmt)"
  echo "  -o  zip to write; its top directory is the store path's name without the hash"
}

input=""
output=""
while getopts "i:o:h" opt; do
  case "$opt" in
    i) input=$OPTARG ;;
    o) output=$OPTARG ;;
    h) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done
if [ -z "$input" ] || [ -z "$output" ]; then
  usage >&2
  exit 2
fi

input=$(realpath "$input")
if [ ! -d "$input/lib/wine/x86_64-unix" ]; then
  echo "create-portable: $input is not a Wine build (no lib/wine/x86_64-unix)" >&2
  exit 1
fi
mkdir -p "$(dirname "$output")"
output="$(realpath "$(dirname "$output")")/$(basename "$output")"

# /nix/store/<hash>-wine-darwin-dxmt-11.22 -> wine-darwin-dxmt-11.22
name=$(basename "$input")
name=${name#*-}

work=$(mktemp -d)
trap 'chmod -R u+w "$work" 2>/dev/null; rm -rf "$work"' EXIT
stage="$work/$name"

cp -R "$input" "$stage"
chmod -R u+w "$stage"

# Runtime only, as `make install-lib` would give
rm -rf "$stage/include"
for tool in function_grep.pl widl winebuild winecpp winedump wineg++ winegcc winemaker wmc wrc; do
  rm -f "$stage/bin/$tool"
done
find "$stage/lib/wine" -name '*.a' -delete

unixLib="$stage/lib/wine/x86_64-unix"
# wine-darwin links the libraries Wine dlopens by name into x86_64-unix, pointing
# into the store; drop those links so the bundler puts real copies in their place
find "$unixLib" -maxdepth 1 -type l -lname '/nix/store/*' -delete
pkgArgs=()
for pkg in "${bundlerPkgs[@]}"; do
  pkgArgs+=(--pkgs "$pkg")
done
nix-dylibbundler --outpath "$unixLib" --install-name-tool "$installNameTool" "${pkgArgs[@]}"

# wine-darwin's libvulkan.1.dylib points at MoltenVK in the store; repoint it at the bundled copy
ln -sfn libMoltenVK.dylib "$unixLib/libvulkan.1.dylib"

find "$stage" -exec touch -h -d "@${SOURCE_DATE_EPOCH:-315532800}" {} +
rm -f "$output"
(
  cd "$work"
  # zip stores times as local time, so pin the timezone or the same build zips
  # differently on a machine that isn't in UTC
  find "$name" | LC_ALL=C sort | TZ=UTC zip -qXy "$output" -@
)
echo "create-portable: wrote $output"
