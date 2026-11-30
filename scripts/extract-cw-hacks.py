#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Claire Tam <claire2026t@posteo.net>
#
# SPDX-License-Identifier: GPL-3.0-only

"""Extract CrossOver's CW HACKs from its Wine source into one patch per hack group.

CrossOver marks its hacks with comments such as /* CW HACK 24472 */ (also "CW Hack" and
"CW hack"). This script diffs CrossOver's Wine against the upstream release it is based on,
keeps only the changes that carry a marker, and writes them as patches against upstream:

1. Every diff hunk is split into change blocks (runs of consecutive -/+ lines).
2. A block whose lines carry a marker belongs to those hacks. An unmarked block at most
   --gap context lines from a marked block in the same hunk belongs to the same hacks,
   because CrossOver's added code is split wherever a blank line or brace matches upstream.
3. Hacks that share a block become one group (one patch), for example 24590 and 24557.
4. Each group's blocks are applied to the upstream files and re-diffed, so every patch has
   fresh context and none of CrossOver's unmarked changes.

Usage: scripts/extract-cw-hacks.py CROSSOVER_WINE UPSTREAM_WINE OUT_DIR [--gap N]
  CROSSOVER_WINE  the wine folder of a CrossOver source release
  UPSTREAM_WINE   the upstream Wine release it is based on (see its VERSION file)
  OUT_DIR         gets cw<hack>[-<hack>...].diff per group and summary.json

The output still needs review: a hack can depend on unmarked code elsewhere, and some
hacks are CrossOver infrastructure (D3DMetal, 32-bit bottles) or Rosetta workarounds.
Dry-run each patch against the Wine releases you build, and build the ones you keep.
"""

from __future__ import annotations

import argparse
import difflib
import json
import os
import re
import subprocess
import sys

MARK = re.compile(r"cw hack[ :#]*((?:\d+)(?:\s*(?:,|&|and)\s*\d+)*)", re.I)
HUNK = re.compile(r"^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@")


def hack_numbers(lines: list[str]) -> set[int]:
    return {int(n) for text in lines for m in MARK.findall(text) for n in re.findall(r"\d+", m)}


def full_diff(crossover: str, upstream: str) -> str:
    proc = subprocess.run(["diff", "-ruN", upstream, crossover], stdout=subprocess.PIPE, text=True, errors="surrogateescape")
    if proc.returncode not in (0, 1):
        sys.exit("extract-cw-hacks: diff failed")
    return proc.stdout


def blocks_of(diff: str, crossover: str, gap: int) -> list[tuple[str, dict]]:
    """Every change block of the diff, as (path relative to the tree, block)."""
    out: list[tuple[str, dict]] = []
    path = None
    hunk_blocks: list[dict] = []

    def flush() -> None:
        for b in hunk_blocks:
            b["hacks"] = hack_numbers(b["add"] + b["rem"])
        changed = True
        while changed:
            changed = False
            for i, b in enumerate(hunk_blocks):
                if b["hacks"]:
                    continue
                near = []
                if i > 0 and b["gap"] <= gap:
                    near.append(hunk_blocks[i - 1]["hacks"])
                if i + 1 < len(hunk_blocks) and hunk_blocks[i + 1]["gap"] <= gap:
                    near.append(hunk_blocks[i + 1]["hacks"])
                for hs in near:
                    if hs:
                        b["hacks"] = set(hs)
                        changed = True
                        break
        out.extend((path, b) for b in hunk_blocks)
        hunk_blocks.clear()

    cur = None
    old = gap_run = 0
    for line in diff.splitlines(keepends=True):
        if line.startswith("diff -ruN"):
            if cur is not None:
                hunk_blocks.append(cur)
                cur = None
            flush()
            path = None
        elif line.startswith("+++ ") and path is None:
            path = os.path.relpath(line[4:].split("\t")[0].strip(), crossover)
        elif line.startswith("--- ") and path is None:
            continue
        elif line.startswith("@@"):
            if cur is not None:
                hunk_blocks.append(cur)
                cur = None
            flush()
            m = HUNK.match(line)
            old = int(m[1]) - 1 + (1 if m[2] == "0" else 0)
            gap_run = 0
        elif line.startswith(("-", "+")):
            if cur is None:
                cur = {"start": old, "rem": [], "add": [], "gap": gap_run}
            (cur["rem"] if line[0] == "-" else cur["add"]).append(line[1:])
            if line[0] == "-":
                old += 1
        elif line.startswith((" ", "\n")):
            if cur is not None:
                hunk_blocks.append(cur)
                cur = None
                gap_run = 0
            old += 1
            gap_run += 1
    if cur is not None:
        hunk_blocks.append(cur)
    flush()
    return out


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("crossover")
    ap.add_argument("upstream")
    ap.add_argument("out")
    ap.add_argument("--gap", type=int, default=3, help="context lines an unmarked block may be from a marked one (default 3)")
    args = ap.parse_args()

    kept = [(p, b) for p, b in blocks_of(full_diff(args.crossover, args.upstream), args.crossover, args.gap) if b["hacks"]]

    parent: dict[int, int] = {}

    def find(x: int) -> int:
        parent.setdefault(x, x)
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x

    for _, b in kept:
        hs = sorted(b["hacks"])
        for n in hs:
            find(n)
        for n in hs[1:]:
            parent[find(n)] = find(hs[0])
    groups: dict[int, set[int]] = {}
    for n in list(parent):
        groups.setdefault(find(n), set()).add(n)

    os.makedirs(args.out, exist_ok=True)
    summary = []
    for members in sorted(groups.values(), key=min):
        mine = [(p, b) for p, b in kept if b["hacks"] & members]
        patch = []
        for path in sorted({p for p, _ in mine}):
            full = os.path.join(args.upstream, path)
            orig = open(full, errors="surrogateescape").read().splitlines(keepends=True) if os.path.exists(full) else []
            new = list(orig)
            for _, b in sorted((x for x in mine if x[0] == path), key=lambda x: -x[1]["start"]):
                if new[b["start"]:b["start"] + len(b["rem"])] != b["rem"]:
                    sys.exit(f"extract-cw-hacks: {path}:{b['start'] + 1} doesn't match upstream for hacks {sorted(members)}")
                new[b["start"]:b["start"] + len(b["rem"])] = b["add"]
            patch.append("".join(difflib.unified_diff(orig, new, f"a/{path}", f"b/{path}", n=3)))
        name = "cw" + "-".join(map(str, sorted(members)))
        with open(os.path.join(args.out, name + ".diff"), "w", errors="surrogateescape") as f:
            f.write("".join(patch))
        summary.append({
            "hacks": sorted(members),
            "patch": name + ".diff",
            "files": sorted({p for p, _ in mine}),
            "added": sum(len(b["add"]) for _, b in mine),
            "removed": sum(len(b["rem"]) for _, b in mine),
        })
    with open(os.path.join(args.out, "summary.json"), "w") as f:
        json.dump(summary, f, indent=1)
    for s in summary:
        print(f"{'+'.join(map(str, s['hacks'])):<36} +{s['added']:<4} -{s['removed']:<4} {', '.join(s['files'])}")


if __name__ == "__main__":
    main()
