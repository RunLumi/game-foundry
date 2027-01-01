# Sliding Tiles

The 15 puzzle and its family as a piece of fine woodwork. Godot 4.7.2, portrait, offline. Store name: **Sliding Tiles: 15 Puzzle**. Queue entries: none of its own (rank 154, Unblock, names it only for comparison).

**Demand not validated. Age fit not validated. No players have been watched.**

## The game
Slide the tiles of a walnut tray until they are in order, with the gap at the bottom right. Tap a tile, or pull it: every tile between it and the gap moves too. All tiles are cut from one plank or one marquetry picture, so the grain joins up when neighbors are home.

- 540 boards in five books, all open: 180 of 3×3 (the boards of 1.0, with known shortest ways), 160 of 4×4, 80 of 4×4 with other final orders (columns, backwards, snake, snail), 80 of 5×5, 40 of 6×6. A board for every day.
- Tiles show numbers, a picture, or both. 24 pictures, 4 planks.
- Hints follow a person's method and can finish every board.
- Each board keeps its tiles and its steps back. Fewest slides are remembered when no hint was used. Backup as text.
- 75 languages (machine drafts, native review pending). Larger text, High contrast, Reduce motion, sound and vibration switches.
- No timer, adverts, purchases or accounts. Anonymous usage statistics can be switched off.

## Where things are
| File | Work |
| --- | --- |
| `scripts/rules.gd` | pushes, home, parity |
| `scripts/trays.gd`, `classics.gd` | books, final orders, scrambles, today's board |
| `scripts/guide.gd` | the way of the hints |
| `scripts/save.gd` | one save file, taking over 1.0, backup |
| `scripts/board_view.gd` | drawing, touch and motion of the tray |
| `scripts/main.gd`, `words.gd`, `sheets.gd`, `help_sheet.gd` | the page and its sheets |
| `dev/make_pictures.py` | paintings into game files, with a check that no two pieces look alike |
| `tools/i18n_build.py`, `tools/make_cjk_fonts.py` | language tables and the small Chinese fonts |

## Test
```bash
games/sliding-tiles/tests/run_parallel.sh
```
One file: `godot --headless --path games/sliding-tiles --script res://tests/test_flow.gd`

Art, fonts and sounds: `store/assets/sliding-tiles/` (prompts), `fonts/OFL-*.txt`, `assets/sfx/CREDITS.txt`. Design: [DESIGN.md](DESIGN.md).
