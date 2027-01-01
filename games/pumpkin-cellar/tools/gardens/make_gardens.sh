#!/usr/bin/env bash
# Makes data/gardens.json again (about a minute). The search runs against the clock, so a new run gives other gardens.
set -eu
cd "$(dirname "$0")"
out="$(mktemp -d "${TMPDIR:-/tmp}/gardens.XXXX")"
clang++ -O3 -std=c++17 -o "$out/make" make_gardens.cpp
mkdir -p ../../data
"$out/make" "${1:-50}" "${2:-6}" > "$out/gardens.json"
python3 check_gardens.py "$out/gardens.json"
cp "$out/gardens.json" ../../data/gardens.json
