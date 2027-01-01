# Half Turn

Galaxies (Tentai Show) on a pin board: every pin holds one paper, and every paper looks the same after half a turn. Store name **Half Turn: Galaxies Puzzle**, `com.streamentry.halfturn`. Idea IR-114. Design, rules and limits: [DESIGN.md](DESIGN.md).

1.0.0 (1). Engineering build. Store state: `publishing_status.json`. Age fit not validated; demand not validated.

## What it is
- 180 boards in six sizes, 5×5 to 7×9. Tap a pin, tap a square: the square and its twin on the other side of the pin become that pin's paper.
- Every board has exactly one answer. All boards are open from the start.
- A hint in three steps: a square, its pin and why, the paper. Undo; every board stays as it was left.
- No clock, no coins, no ads.
- Larger text, high contrast, reduce motion, daylight and lamplight, backup as text. 36 languages in the game; all but English are machine drafts, native review pending.

## Run and test
```bash
Godot --path games/half-turn                      # Godot 4.7.2
tools/run_game_tests.sh games/half-turn           # all tests, one after another, as in CI
games/half-turn/tests/run_parallel.sh             # the same tests side by side
python3 games/half-turn/tools/boards/make_boards.py          # makes data/boards.json again, the same boards (about a minute)
python3 games/half-turn/tools/boards/make_boards.py --check  # checks the file that is there
python3 games/half-turn/tools/i18n_build.py       # checks and builds the language table
```

## Making the content
Everything on the screen is drawn by code (`scripts/art.gd`). Chinese fonts: `tools/make_cjk_fonts.py` (SIL OFL, licences in `fonts/`). Sounds: CC0, `assets/sfx/CREDITS.txt`.
