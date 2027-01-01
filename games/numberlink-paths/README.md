# Numberlink Paths

Connect the dots as tram lines: join each number with its twin, no tracks cross, every square gets a track. Godot 4.7.2, offline, no ads, no account. Version 1.1.0: 660 boards in five open books, 371 boards for the days, hints with reasons, 75 languages (machine drafts except English).

Design and rules of play: [DESIGN.md](DESIGN.md). Evidence, pick and what is not verified: [review of 2027-01-01](../../docs/research/aso-daily/20270101b.md).

## Run and verify

```bash
GODOT=/path/to/Godot bash tools/run_game_tests.sh games/numberlink-paths
python3 games/numberlink-paths/tools/i18n_build.py --check
```

- `scripts/rules.gd` lines and strokes, `hints.gd` reasons, `boards.gd` all boards by number, `level_books.gd` the boards (made once, never again), `town.gd` drawing and finger, `main.gd` the page.
- Store art: `tools/render_art.gd` (a real board in 3D). Store pictures: `python3 tools/brand/store_shots.py numberlink-paths`.

The [web playtest workflow](../../.github/workflows/numberlink-paths-preview.yml) exports a WebGL ZIP for desk checks.
