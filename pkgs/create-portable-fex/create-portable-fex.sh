# shellcheck shell=bash
# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# Turns a FEX WoW64 build (pkgs/fex_2611) into a portable zip for ARM64 Wine 11.23+
# outside Nix. libwow64fex.dll imports only wow64.dll and ntdll.dll, so nothing needs
# bundling: the zip holds the DLL, a .reg file that points
# HKLM\Software\Microsoft\Wow64\x86 at it in place of xtajit.dll, FEX's licence and a
# short README. The zip is reproducible in the same way as create-portable's: fixed
# mtimes, sorted entries, and no uid/gid extra fields.
#
# defaultInput and license are set by the Nix wrapper (pkgs/create-portable-fex).

usage() {
  echo "Usage: create-portable-fex [-i STORE_PATH] -o FILE.zip"
  echo "  -i  a FEX WoW64 build (default: the fex_2611 this script was built with)"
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
dll="$input/lib/wine/aarch64-windows/libwow64fex.dll"
if [ ! -f "$dll" ]; then
  echo "create-portable-fex: $input is not a FEX WoW64 build (no lib/wine/aarch64-windows/libwow64fex.dll)" >&2
  exit 1
fi
mkdir -p "$(dirname "$output")"
output="$(realpath "$(dirname "$output")")/$(basename "$output")"

# /nix/store/<hash>-fex-wow64-aarch64-w64-mingw32-2611.1 -> fex-wow64-aarch64-w64-mingw32-2611.1
name=$(basename "$input")
name=${name#*-}

work=$(mktemp -d)
trap 'chmod -R u+w "$work" 2>/dev/null; rm -rf "$work"' EXIT
stage="$work/$name"
mkdir -p "$stage"

cp "$dll" "$stage/"
cp "$license" "$stage/LICENSE"
chmod -R u+w "$stage"

# regedit reads REGEDIT4 files as ANSI, so this stays plain ASCII with CRLF endings
printf '%s\r\n' \
  'REGEDIT4' \
  '' \
  '; Run 32-bit x86 programs with FEX instead of xtajit.dll' \
  '[HKEY_LOCAL_MACHINE\Software\Microsoft\Wow64\x86]' \
  '@="libwow64fex.dll"' \
  > "$stage/fex.reg"

cat > "$stage/README.txt" <<'README'
FEX for ARM64 Wine 11.23 or later on macOS

libwow64fex.dll is FEX's x86 emulator for WoW64, which lets a native ARM64 Wine
run 32-bit x86 programs. To use it in a Wine prefix:

  cp libwow64fex.dll "$WINEPREFIX/drive_c/windows/system32/"
  wine regedit fex.reg

To go back to Wine's own emulator, delete the DLL and set the default value of
HKEY_LOCAL_MACHINE\Software\Microsoft\Wow64\x86 back to "xtajit.dll".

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
