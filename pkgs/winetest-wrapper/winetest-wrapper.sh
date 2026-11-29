# shellcheck shell=bash
# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

# Runs today's WineTest against a Wine build. WineHQ's daily WineTest artifacts expire
# within minutes of being superseded, so they can't be pinned; the current one is
# fetched on every run. Exits with WineTest's own status (non-zero when a test fails).

usage() {
  echo "Usage: winetest-wrapper -i WINE_PATH [-a 32|64] [-- WINETEST_ARGS...]"
  echo "  -i  a Wine build, e.g. \$(nix build --print-out-paths .#wine-darwin-dxmt)"
  echo "  -a  32 runs winetest.exe, 64 runs winetest64.exe (default 64)"
  echo "  WINETEST_ARGS go to WineTest, e.g. -- -c -t ci -o report.txt d3d11"
  echo "Uses a throwaway Wine prefix unless WINEPREFIX is set, with Wine Mono and"
  echo "Wine Gecko disabled (mscoree,mshtml=) so setting it up never waits for input."
}

input=""
arch=64
while getopts "i:a:h" opt; do
  case "$opt" in
    i) input=$OPTARG ;;
    a) arch=$OPTARG ;;
    h) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done
shift $((OPTIND - 1))
if [ -z "$input" ]; then
  usage >&2
  exit 2
fi
case "$arch" in
  32) exe=winetest.exe ;;
  64) exe=winetest64.exe ;;
  *) echo "winetest-wrapper: -a must be 32 or 64, not $arch" >&2; exit 2 ;;
esac

wine="$input/bin/wine"
wineserver="$input/bin/wineserver"
if [ ! -x "$wine" ]; then
  echo "winetest-wrapper: $input is not a Wine build (no bin/wine)" >&2
  exit 1
fi

work=$(mktemp -d)
export WINEPREFIX="${WINEPREFIX:-$work/prefix}"
# Setting up a new prefix otherwise opens the Wine Mono and Wine Gecko installer
# dialogs, which wait for a click that never comes on CI; .NET and HTML tests then
# fail instead of blocking. Overrides passed in by the caller still apply.
export WINEDLLOVERRIDES="mscoree,mshtml=${WINEDLLOVERRIDES:+;$WINEDLLOVERRIDES}"
trap '"$wineserver" -k 2>/dev/null || true; rm -rf "$work"' EXIT

curl -fsSL --retry 3 -o "$work/$exe" \
  "https://gitlab.winehq.org/wine/wine/-/jobs/artifacts/master/raw/$exe?job=build-daily-winetest"

status=0
"$wine" "$work/$exe" "$@" || status=$?
exit "$status"
