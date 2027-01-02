#!/bin/bash
# The four language tests at once, each with its own save folder. Usage: tests/run_locales.sh <folder for logs>
cd "$(dirname "$0")/.." || exit 2
G="${GODOT:-/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot}"
for p in a b c d; do (mkdir -p "$1/hl$p"; HOME="$1/hl$p" timeout 170 "$G" --headless --path . --script res://tests/test_locales_$p.gd > "$1/l$p.log" 2>&1; echo "$p rc=$? $(grep -a 'Slowstep languages' "$1/l$p.log")") & done; wait
grep -ahE 'FAIL|SCRIPT ERROR' "$1"/l?.log | sed 's/.*FAIL: //' | sort -u
