# shellcheck shell=bash
# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# Turns a FEX build (pkgs/fex_2611) into a portable zip for ARM64 Wine 11.23+ outside
# Nix. FEX's DLLs import only Wine's own DLLs, so nothing needs bundling: the zip holds
# libarm64ecfex.dll (x86_64) and libwow64fex.dll (32-bit x86), a .reg file that points
# HKLM\Software\Microsoft\Wow64\amd64 and x86 at them in place of xtajit64.dll and
# xtajit.dll, FEX's licence and a short README. The zip is reproducible in the same way as create-portable's: fixed
# mtimes, sorted entries, and no uid/gid extra fields.
#
# defaultInput and license are set by the Nix wrapper (pkgs/create-portable-fex).

usage() {
  echo "Usage: create-portable-fex [-i STORE_PATH] -o FILE.zip"
  echo "  -i  a FEX build (default: the fex_2611 this script was built with)"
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
if [ -z "$output" ]; then
  usage >&2
  exit 2
fi

input=$(realpath "${input:-$defaultInput}")
dlls=("$input"/lib/wine/aarch64-windows/{libarm64ecfex,libwow64fex}.dll)
for dll in "${dlls[@]}"; do
  if [ ! -f "$dll" ]; then
    echo "create-portable-fex: $input is not a FEX build (no $dll)" >&2
    exit 1
  fi
done
mkdir -p "$(dirname "$output")"
output="$(realpath "$(dirname "$output")")/$(basename "$output")"

# /nix/store/<hash>-fex-wow64-aarch64-w64-mingw32-2611.1 -> fex-wow64-aarch64-w64-mingw32-2611.1
name=$(basename "$input")
name=${name#*-}

work=$(mktemp -d)
trap 'chmod -R u+w "$work" 2>/dev/null; rm -rf "$work"' EXIT
stage="$work/$name"
mkdir -p "$stage"

cp "${dlls[@]}" "$stage/"
cp "$license" "$stage/LICENSE"
chmod -R u+w "$stage"

# regedit reads REGEDIT4 files as ANSI, so this stays plain ASCII with CRLF endings
printf '%s\r\n' \
  'REGEDIT4' \
  '' \
  '; Run x86_64 and 32-bit x86 programs with FEX instead of xtajit64.dll and xtajit.dll' \
  '[HKEY_LOCAL_MACHINE\Software\Microsoft\Wow64\amd64]' \
  '@="libarm64ecfex.dll"' \
  '' \
  '[HKEY_LOCAL_MACHINE\Software\Microsoft\Wow64\x86]' \
  '@="libwow64fex.dll"' \
  > "$stage/fex.reg"

cat > "$stage/README.txt" <<'README'
FEX for ARM64 Wine 11.23 or later on macOS

FEX's x86 emulators for a native ARM64 Wine: libarm64ecfex.dll runs x86_64
programs (ARM64EC; Wine must be built with arm64ec in --enable-archs) and
libwow64fex.dll runs 32-bit x86 programs (WoW64). To use them in a Wine prefix:

  cp libarm64ecfex.dll libwow64fex.dll "$WINEPREFIX/drive_c/windows/system32/"
  wine regedit fex.reg

To go back, delete the DLLs and set the default values of
HKEY_LOCAL_MACHINE\Software\Microsoft\Wow64\amd64 and \x86 back to
"xtajit64.dll" and "xtajit.dll".

wine-darwin-nix's ARM64 builds already include FEX, so they don't need this zip.
FEX is MIT licensed (see LICENSE); https://fex-emu.com/
README

find "$stage" -exec touch -h -d "@${SOURCE_DATE_EPOCH:-315532800}" {} +
rm -f "$output"
(
  cd "$work"
  # zip stores times as local time, so pin the timezone or the same build zips
  # differently on a machine that isn't in UTC
  find "$name" | LC_ALL=C sort | TZ=UTC zip -qXy "$output" -@
)
echo "create-portable-fex: wrote $output"
