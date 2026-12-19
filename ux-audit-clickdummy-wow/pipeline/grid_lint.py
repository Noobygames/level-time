#!/usr/bin/env python3
"""Findet SetPoint-Offsets außerhalb des 4-px-Rasters (> 2 px, nicht durch 4 teilbar) in Lua-Dateien.

  python grid_lint.py Datei.lua ...          # einzelne Dateien
  git diff --name-only main -- '*.lua' | python grid_lint.py -   # nur geänderte Dateien

Exit-Code 1 bei Treffern. Zeilen mit dem Kommentar "grid-ok" (Begründung dahinter) werden übersprungen.
"""
import re
import sys

OFFSETS = re.compile(r"SetPoint\([^)]*?,\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*\)")


def off_grid(value: float) -> bool:
    v = abs(value)
    return v > 2 and v % 4 != 0


def lint(path: str) -> list:
    hits = []
    with open(path, encoding="utf-8", errors="replace") as f:
        for no, line in enumerate(f, 1):
            if "grid-ok" in line:
                continue
            for m in OFFSETS.finditer(line):
                if any(off_grid(float(g)) for g in m.groups()):
                    hits.append(f"{path}:{no}: {line.strip()}")
    return hits


def main(args) -> int:
    files = [l.strip() for l in sys.stdin] if args == ["-"] else args
    hits = [h for f in files if f.endswith(".lua") for h in lint(f)]
    print("\n".join(hits) or "grid ok")
    return 1 if hits else 0


if __name__ == "__main__":
    assert off_grid(21) and off_grid(-6) and not off_grid(-8) and not off_grid(2) and not off_grid(0)
    sys.exit(main(sys.argv[1:]))
