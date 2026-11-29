#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

"""Write an HTML page listing every Wine version this flake provides.

Each row is one Wine release, with its plain and DXMT packages (the DXMT one only
where a patcher accepts that release), a `nix build` line for each, and links to
WineHQ's release notes. Everything comes from one `nix eval` of the flake, so the
page always matches the packages.

Usage: docs/generate-versions.py [-o FILE] [--flake REF]
  -o       file to write (default: print to stdout), e.g. docs/versions.html
  --flake  flake to read (default: the current directory, ".")
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from html import escape

SYSTEM = "aarch64-darwin"

# Reads only metadata, so nothing is built
APPLY = """ps: builtins.mapAttrs (name: p: {
  pname = p.pname or p.name;
  version = p.version or "";
  description = p.meta.description or "";
  changelog = p.meta.changelog or "";
}) ps"""

VERSIONED = re.compile(r"^wine_(\d+)_(\d+)-darwin(-dxmt)?$")


def packages(flake: str) -> dict[str, dict[str, str]]:
    out = subprocess.run(
        ["nix", "eval", "--json", f"{flake}#packages.{SYSTEM}", "--apply", APPLY],
        check=True,
        stdout=subprocess.PIPE,
        text=True,
    ).stdout
    return json.loads(out)


def releases(pkgs: dict[str, dict[str, str]]) -> list[dict[str, str | None]]:
    """One entry per Wine release, newest first."""
    rows: dict[tuple[int, int], dict[str, str | None]] = {}
    for name, meta in pkgs.items():
        match = VERSIONED.match(name)
        if not match:
            continue
        key = (int(match[1]), int(match[2]))
        row = rows.setdefault(key, {"version": meta["version"], "plain": None, "dxmt": None, "changelog": None})
        if match[3]:
            row["dxmt"] = name
        else:
            row["plain"] = name
            row["changelog"] = meta["changelog"] or None
    return [rows[key] for key in sorted(rows, reverse=True)]


def build_cell(name: str | None, flake: str) -> str:
    if name is None:
        return '<td class="none">not provided</td>'
    return f"<td><code>{escape(name)}</code><br><code class=\"cmd\">nix build {escape(flake)}#{escape(name)}</code></td>"


def render(pkgs: dict[str, dict[str, str]], flake: str) -> str:
    rows = releases(pkgs)
    newest = pkgs.get("wine-darwin", {}).get("version", "")
    body = []
    for row in rows:
        version = escape(row["version"] or "")
        tags = ' <span class="tag">newest</span>' if row["version"] == newest else ""
        notes = f'<a href="{escape(row["changelog"])}">release notes</a>' if row["changelog"] else ""
        body.append(
            f"<tr><th scope=\"row\">{version}{tags}</th>"
            f"{build_cell(row['plain'], flake)}{build_cell(row['dxmt'], flake)}<td>{notes}</td></tr>"
        )

    tools = "".join(
        f"<li><code>{escape(name)}</code>: {escape(pkgs[name]['description'])}</li>"
        for name in ("create-portable", "winetest-wrapper")
        if name in pkgs
    )

    return f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Wine versions</title>
<style>
  :root {{ color-scheme: light dark; --line: #8884; --muted: #888; }}
  body {{ font: 15px/1.5 -apple-system, BlinkMacSystemFont, "Helvetica Neue", sans-serif; max-width: 64rem; margin: 2rem auto; padding: 0 1rem; }}
  table {{ border-collapse: collapse; width: 100%; }}
  th, td {{ text-align: left; vertical-align: top; padding: .5rem .75rem; border-bottom: 1px solid var(--line); }}
  thead th {{ font-weight: 600; }}
  code {{ font: 13px ui-monospace, SFMono-Regular, Menlo, monospace; }}
  .cmd {{ color: var(--muted); }}
  .none {{ color: var(--muted); }}
  .tag {{ font-size: 12px; font-weight: 600; padding: 0 .4rem; border: 1px solid currentColor; border-radius: 1rem; }}
  .wrap {{ overflow-x: auto; }}
</style>
</head>
<body>
<h1>Wine versions</h1>
<p>Every Wine release this flake provides. The DXMT package (with the Steam/CEF patches) exists only for releases a DXMT patcher has been checked against. <code>wine-darwin</code> and <code>wine-darwin-dxmt</code> always build the newest release.</p>
<div class="wrap">
<table>
<thead><tr><th scope="col">Wine</th><th scope="col">Plain Wine</th><th scope="col">With DXMT and Steam patches</th><th scope="col"></th></tr></thead>
<tbody>
{chr(10).join(body)}
</tbody>
</table>
</div>
<h2>Tools</h2>
<ul>{tools}</ul>
</body>
</html>
"""


def main() -> None:
    parser = argparse.ArgumentParser(description="Write an HTML page listing every Wine version this flake provides.")
    parser.add_argument("-o", dest="output", help="file to write (default: stdout)")
    parser.add_argument("--flake", default=".", help='flake to read (default: ".")')
    args = parser.parse_args()

    page = render(packages(args.flake), args.flake)
    if args.output:
        with open(args.output, "w") as fh:
            fh.write(page)
        print(f"generate-versions: wrote {args.output}", file=sys.stderr)
    else:
        sys.stdout.write(page)


if __name__ == "__main__":
    main()
