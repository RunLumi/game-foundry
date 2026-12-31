#!/usr/bin/env bash
# Makes data/rooms.json: builds make_rooms.cpp, makes the six parts side by side and joins them. The same rooms every time.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
clang++ -O2 -std=c++17 -Wall -o "$tmp/make" "$here/make_rooms.cpp"
pids=()
for part in 0 1 2 3 4 5; do "$tmp/make" "$part" >"$tmp/$part.json" & pids+=($!); done
for pid in "${pids[@]}"; do wait "$pid"; done
python3 - "$tmp" "$here/../../data/rooms.json" <<'PY'
import json, pathlib, sys
rooms = [r for part in range(6) for r in json.loads((pathlib.Path(sys.argv[1]) / f"{part}.json").read_text())]
pathlib.Path(sys.argv[2]).write_text("[\n" + ",\n".join(json.dumps(r, separators=(",", ":")) for r in rooms) + "\n]\n")
print(len(rooms), "rooms")
PY
