# Box Forecast

Shut the Box with an exact forecast: the sky in the lid shows how many points will stay up, and every box ends with the answer to "was it you or the dice?". Design: [DESIGN.md](DESIGN.md).

1.0.0 (1). Engineering build. Store state: `publishing_status.json`. Age fit not validated; demand not validated.

## What it is
- Two dice, plates 1 to 9, 10 or 12. One die when 7 and all higher plates are down.
- The forecast after every roll, exact. The result split into dice and choices, with the roll that cost the most.
- The dice of a box are fixed before the first roll. The harbour master plays the same ones; so can you, again.
- Two people with one phone, five boxes each.
- 150 boxes with known rolls, each solved by two separate programs, with Undo.
- Hints: how many ways, then the best one and why.
- No clock, no coins, no ads. Plays offline. Every box stays as it was left.
- Larger text, high contrast, reduce motion, day and night, backup as text. 36 languages in the game; all but English are machine drafts, native review pending.

## Run and test
```bash
Godot --path games/box-forecast                       # Godot 4.7.2
tools/run_game_tests.sh games/box-forecast            # all tests, one after another, as in CI
games/box-forecast/tests/run_parallel.sh              # the same tests side by side
python3 games/box-forecast/tools/boards/check_boards.py   # solves every known box a second time
python3 games/box-forecast/tools/i18n_build.py        # checks and builds the language table
```

## Making the content
Boards: `tools/boards/make_boards.py`. Plates, dice, icon, banners: `dev/render_art.gd` (windowed, `--rendering-method forward_plus`), Google Play header: `dev/feature.py`. Chinese fonts: `tools/make_cjk_fonts.py` (SIL OFL, licences in `fonts/`). Sounds: CC0, `assets/sfx/CREDITS.txt`. Translators: [docs/TRANSLATING.md](docs/TRANSLATING.md).
