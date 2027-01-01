# Nonogram Canvas

Picture cross (nonogram) whose boards become paintings. Godot 4.7.2, GDScript, offline. 358 pictures on four shelves and a tile for every day. See [DESIGN.md](DESIGN.md).

- Rules in `scripts/rules.gd`, hints with reasons in `scripts/hints.gd`, the canvas in `scripts/easel.gd`, sheets in `scripts/sheets.gd`.
- Pictures: `python3 tools/levelgen/nonogram_build.py` writes `scripts/picture_books.gd` from the drawings in `tools/levelgen/nonogram_art/`. `--sheet out.png medium` or `--wall out.png` shows them.
- Languages: `i18n/ui/*.json`, built with `python3 games/nonogram-canvas/tools/i18n_build.py`; Chinese fonts with `tools/make_cjk_fonts.py`. 75 languages, machine drafts, native review pending.
- Store art: `tools/render_art.gd` renders the murals in 3D.

```bash
bash tools/run_game_tests.sh games/nonogram-canvas
```

The shelf Small is version 1.0: 130 boards, 60 at 5x5 (10 lines of numbers, boards 1 to 60) and 70 at 6x6 (12 lines, boards 61 to 130). Saves of version 1.0 keep everything. Demand, age fit and retention are not validated.
