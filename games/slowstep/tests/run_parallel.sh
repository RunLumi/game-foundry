#!/bin/bash
# All tests, six at a time, each with an empty save folder. Usage: tests/run_parallel.sh <folder for logs>
cd "$(dirname "$0")/.." || exit 2
export G="${GODOT:-/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot}" OUT="$1"; mkdir -p "$OUT"
one() { n=$(basename "$1" .gd); rm -rf "$OUT/home-$n"; mkdir -p "$OUT/home-$n"
  HOME="$OUT/home-$n" timeout 170 "$G" --headless --path . --script "res://tests/$n.gd" > "$OUT/$n.log" 2>&1; rc=$?
  bad=$(grep -acE 'SCRIPT ERROR|Parse Error|FAIL:' "$OUT/$n.log"); echo "$n rc=$rc bad=$bad $(grep -aE 'checks|failures =' "$OUT/$n.log" | tail -1)"; }
export -f one; ls tests/test_*.gd | xargs -P 6 -I{} bash -c 'one {}'
