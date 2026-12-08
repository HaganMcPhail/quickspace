#!/usr/bin/env python3
"""Convert Unicode's emoji-test.txt to the bundled glyph/name lookup table."""

import argparse
import re
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    rows = {}
    for line in args.source.read_text(encoding="utf-8").splitlines():
        match = re.fullmatch(r"([0-9A-F ]+);\s*fully-qualified\s*# \S+ E[\d.]+ (.+)", line)
        if match:
            codepoints, name = match.groups()
            glyph = "".join(chr(int(code, 16)) for code in codepoints.split())
            rows[glyph] = name
    if not rows:
        parser.error("no fully qualified emoji found")
    args.destination.write_text(
        "".join(f"{glyph}\t{name}\n" for glyph, name in rows.items()), encoding="utf-8"
    )


if __name__ == "__main__":
    main()
