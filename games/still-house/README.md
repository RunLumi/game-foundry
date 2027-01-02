# Still House

Heyawake on the floor plan of a draughty old house: stand screens until no wind runs through three rooms in a row. Store name **Still House: Heyawake Puzzle**, `com.streamentry.stillhouse`. Idea IR-106. Design, rules and limits: [DESIGN.md](DESIGN.md).

1.0.0 (1). Engineering build. Store state: `publishing_status.json`. Age fit not validated; demand not validated.

## What it is
- 180 boards in six sizes, 5×5 to 7×9. Tap a square to stand a screen; tap again to take it away.
- A room with a number holds exactly that many screens, two screens never stand side by side, the open floor stays in one piece, and no straight line of open floor passes through three rooms.
- Every line that still breaks the last rule is drawn as a streak of wind. Two screens side by side cannot be put down.
- Every board has exactly one answer. All boards are open from the start.
- A hint in three steps: where to look, the square and why, the screen. On the later boards of a size it sometimes can only show the square. Undo; every board stays as it was left.
- No clock, no coins, no ads.
- Larger text, high contrast, reduce motion, daylight and lamplight, backup as text. 36 languages in the game; all but English are machine drafts, native review pending.

## Run and test
```bash
Godot --path games/still-house                      # Godot 4.7.2
tools/run_game_tests.sh games/still-house           # all tests, one after another, as in CI
games/still-house/tests/run_parallel.sh             # the same tests side by side
python3 games/still-house/tools/boards/make_boards.py   # makes data/boards.json again, the same boards (about a minute)
python3 games/still-house/tools/i18n_build.py       # checks and builds the language table
```

## Making the content
Everything on the screen is drawn by code (`scripts/art.gd`); the icon by `art/pictures.gd`. Chinese fonts: `tools/make_cjk_fonts.py` (SIL OFL, licences in `fonts/`). Sounds: CC0, `assets/sfx/CREDITS.txt`.
