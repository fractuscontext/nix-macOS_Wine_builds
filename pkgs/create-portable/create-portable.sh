# shellcheck shell=bash
# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# Turns a Wine store path, x86_64 or ARM64, into a portable zip: the runtime
# only (no headers, import libs or build tools), with every external dylib bundled next
# to Wine's Unix libraries so it runs outside Nix. ARM64 code must carry a valid
# signature, so the libraries the bundler relinks are re-signed ad-hoc. The zip is reproducible: fixed mtimes, sorted
# entries, and no uid/gid extra fields.
#
# x86_64Pkgs, aarch64Pkgs, x86_64VulkanDriver, aarch64VulkanDriver and installNameTool
# are set by the Nix wrapper (pkgs/create-portable).

usage() {
  echo "Usage: create-portable -i STORE_PATH -o FILE.zip"
  echo "  -i  a Wine build, e.g. \$(nix build --print-out-paths .#wine_11_22)"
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
# Each line of Wine bundles the libraries of its own architecture
if [ -d "$input/lib/wine/x86_64-unix" ]; then
  arch=x86_64
  bundlerPkgs=("${x86_64Pkgs[@]}")
  vulkanDriver=$x86_64VulkanDriver
elif [ -d "$input/lib/wine/aarch64-unix" ]; then
  arch=aarch64
  bundlerPkgs=("${aarch64Pkgs[@]}")
  vulkanDriver=$aarch64VulkanDriver
else
  echo "create-portable: $input is not a Wine build (no lib/wine/x86_64-unix or aarch64-unix)" >&2
  exit 1
fi
mkdir -p "$(dirname "$output")"
output="$(realpath "$(dirname "$output")")/$(basename "$output")"

# /nix/store/<hash>-wine-11.22 -> wine-11.22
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

unixLib="$stage/lib/wine/$arch-unix"
# The Wine recipes link the libraries Wine dlopens by name into <arch>-unix, pointing
# into the store; drop those links so the bundler puts real copies in their place
find "$unixLib" -maxdepth 1 -type l -lname '/nix/store/*' -delete

# Wine dlopens libvulkan.1.dylib, and how that reaches the GPU depends on the driver
vulkanDriverName=$(basename "$vulkanDriver")
case "$vulkanDriverName" in
  libMoltenVK.dylib | libvulkan_kosmickrisp.dylib) ;;
  *)
    echo "create-portable: unknown Vulkan driver $vulkanDriver" >&2
    exit 1
    ;;
esac

if [ "$vulkanDriverName" = libvulkan_kosmickrisp.dylib ]; then
  # KosmicKrisp only exports the driver interface, so the bundled loader
  # (libvulkan.1.dylib) has to find it. The loader's built-in search path is Mesa in
  # the store, but it also searches the main app bundle's Contents/Resources, and
  # wine.app is that bundle, so its ICD file goes there, naming the driver relative
  # to itself. The driver goes into the outpath before bundling, so the bundler
  # relinks it and copies its dependencies (libxcb and friends) along with Wine's
  install -m755 "$vulkanDriver" "$unixLib/"
  "$installNameTool" -id @loader_path/libvulkan_kosmickrisp.dylib "$unixLib/libvulkan_kosmickrisp.dylib"
  icdDir="$unixLib/wine.app/Contents/Resources/vulkan/icd.d"
  mkdir -p "$icdDir"
  cat > "$icdDir/kosmickrisp_icd.json" <<'EOF'
{
    "file_format_version": "1.0.1",
    "ICD": {
        "library_path": "../../../../../libvulkan_kosmickrisp.dylib",
        "api_version": "1.4.0"
    }
}
EOF
fi

pkgArgs=()
for pkg in "${bundlerPkgs[@]}"; do
  pkgArgs+=(--pkgs "$pkg")
done
nix-dylibbundler --outpath "$unixLib" --install-name-tool "$installNameTool" "${pkgArgs[@]}"

if [ "$vulkanDriverName" = libMoltenVK.dylib ]; then
  # MoltenVK serves as libvulkan.1.dylib itself, with no loader in between. The
  # bundler links that name to the bundled loader, so repoint it at MoltenVK
  ln -sfn libMoltenVK.dylib "$unixLib/libvulkan.1.dylib"
fi

# install_name_tool leaves ARM64 code with a broken signature, which macOS refuses to
# load. wine.app links only libSystem, so the bundler never touches it and it keeps the
# signature (and entitlement) Wine's build gave it
if [ "$arch" = aarch64 ]; then
  find "$unixLib" -maxdepth 1 -type f \( -name '*.so' -o -name '*.dylib' \) \
    -exec codesign -f -s - {} + >/dev/null
fi

find "$stage" -exec touch -h -d "@${SOURCE_DATE_EPOCH:-315532800}" {} +
rm -f "$output"
(
  cd "$work"
  # zip stores times as local time, so pin the timezone or the same build zips
  # differently on a machine that isn't in UTC
  find "$name" | LC_ALL=C sort | TZ=UTC zip -qXy "$output" -@
)
echo "create-portable: wrote $output"
