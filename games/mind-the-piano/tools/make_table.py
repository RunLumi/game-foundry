#!/usr/bin/env python3
"""Writes data/rooms.bin, the hint table read by scripts/guide.gd, from data/rooms.json.

usage: make_table.py <compiled rooms.c>      (clang -O3 -o rooms tools/rooms.c)
"""
import json, pathlib, struct, subprocess, sys

DATA = pathlib.Path(__file__).resolve().parents[1] / "data"


def main():
    rooms = json.loads((DATA / "rooms.json").read_text())
    parts, index, at = [], b"", 8 + 8 * len(rooms)
    for i, r in enumerate(rooms):
        args = [r["w"], r["h"], r["pillars"], r["side"], r["goal"], len(r["pieces"])] + [v for p in r["pieces"] for v in p]
        out = subprocess.run([sys.argv[1], "table"] + [str(a) for a in args], check=True, capture_output=True).stdout
        n = struct.unpack("<I", out[:4])[0]
        if n != r["states"] or len(out) != 4 + 5 * n:
            raise SystemExit(f"room {i}: {n} positions, {r['states']} expected")
        index += struct.pack("<II", at, n)
        parts.append(out[4:])
        at += 5 * n
    (DATA / "rooms.bin").write_bytes(b"MTP1" + struct.pack("<I", len(rooms)) + index + b"".join(parts))
    print(f"{len(rooms)} rooms, {at // 1024} KB")


main()
