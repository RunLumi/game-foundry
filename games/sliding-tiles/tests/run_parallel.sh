#!/usr/bin/env bash
# Runs every tests/test_*.gd at the same time, at most 8 at a time, each with its own HOME (so its own user://).
# A test passes only when it exits 0, prints its summary line ("checks=N failures=M") and logs no SCRIPT ERROR
# or Parse Error; exit code alone is not trusted.
# Usage: games/sliding-tiles/tests/run_parallel.sh   (set GODOT to override the binary)
set -u
GODOT="${GODOT:-/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot}"
game="$(cd "$(dirname "$0")/.." && pwd)"
logs="${SLIDING_TILES_LOGS:-$(mktemp -d "${TMPDIR:-/tmp}/sliding-tiles.XXXX")}"
export SLIDING_TILES_LOGS="$logs"
mkdir -p "$logs/home"
if [ "${1:-}" = "--one" ]; then
  name="$(basename "$2" .gd)"
  mkdir -p "$logs/$name"
  if HOME="$logs/$name" timeout 600 "$GODOT" --headless --path "$game" --script "res://tests/$name.gd" >"$logs/$name.log" 2>&1 \
     && ! grep -qE 'SCRIPT ERROR|Parse Error|Failed to load script' "$logs/$name.log" \
     && grep -qE 'checks=[0-9]+ failures=0' "$logs/$name.log"; then
    echo "PASS $name: $(grep -E 'checks=' "$logs/$name.log" | tail -1)"
  else
    echo "FAIL $name (log: $logs/$name.log): $(grep -E 'checks=' "$logs/$name.log" | tail -1)"
    grep -E 'FAIL|SCRIPT ERROR' -A1 "$logs/$name.log" | head -12
  fi
  exit 0
fi
HOME="$logs/home" "$GODOT" --headless --path "$game" --editor --import --quit >"$logs/import.log" 2>&1 || { echo "IMPORT FAILED"; tail -20 "$logs/import.log"; exit 2; }
if grep -qE 'SCRIPT ERROR|Parse Error|Failed to load script' "$logs/import.log"; then
  grep -E 'SCRIPT ERROR|Parse Error|Failed to load script' -A2 "$logs/import.log" | head -30
fi
ls "$game"/tests/test_*.gd | xargs -P 8 -n 1 "$0" --one >"$logs/results" 2>&1
sort "$logs/results" | tee "$logs/summary"
total=$(ls "$game"/tests/test_*.gd | wc -l | tr -d ' ')
passed=$(grep -c '^PASS' "$logs/results")
echo "SUMMARY: $passed/$total passed (logs: $logs)"
[ "$passed" = "$total" ]
