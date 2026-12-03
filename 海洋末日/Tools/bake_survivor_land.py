"""Bake a one-degree survivor land mask from NOAA ETOPO1 ERDDAP CSV."""
import csv
from collections import defaultdict
from math import cos, radians
from pathlib import Path
import sys


def main():
    with Path(sys.argv[1]).open(encoding="utf-8", newline="") as source:
        reader = csv.reader(source)
        next(reader)
        next(reader)
        grid = [(int(float(lat)), int(float(lon)), int(height)) for lat, lon, height in reader]
    weighted = defaultdict(float)
    for lat, _, height in grid:
        weighted[height] += max(0, cos(radians(lat)))
    target = sum(weighted.values()) * 0.03
    land = 0
    cutoff = 0
    for cutoff in sorted(weighted, reverse=True):
        land += weighted[cutoff]
        if land >= target:
            break
    rows = defaultdict(list)
    for lat, lon, height in grid:
        if height >= cutoff and lat not in (-90, 90):
            rows[lat].append(lon)
    spans = []
    for lat, cells in sorted(rows.items()):
        begin = end = cells[0]
        for lon in cells[1:]:
            if lon > end + 1:
                spans.append((lat, begin, end))
                begin = lon
            end = lon
        spans.append((lat, begin, end))
    print("Threshold {} m, {:.2%} land, {} spans".format(cutoff, land / sum(weighted.values()), len(spans)))
    lines = ["extends RefCounted", "", "# NOAA ETOPO1, sampled at one degree.", "const SPANS := ["]
    for offset in range(0, len(spans), 5):
        lines.append("\t" + ", ".join("Vector3i({}, {}, {})".format(*span) for span in spans[offset:offset + 5]) + ",")
    lines.extend(["]", ""])
    Path(sys.argv[2]).write_text("\n".join(lines), encoding="utf-8")


if __name__ == "__main__":
    main()

