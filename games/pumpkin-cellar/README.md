# Pumpkin Cellar

A box-pushing puzzle with a badger and pumpkins. Store name **Pumpkin Cellar: Push Puzzle**, `com.streamentry.pumpkincellar`. Idea IR-573. Design, rules and limits: [DESIGN.md](DESIGN.md).

1.0.0 (1). Engineering build. Store state: `publishing_status.json`. Age fit not validated; demand not validated.

## What it is
- Drag a pumpkin, or tap it and then a dot; the badger finds the way and pushes. It can never pull.
- 180 gardens in six parts of a farm, each solved by two separate programs. All are open from the start.
- A hint from any position: which pumpkin, where to, then the badger does it. It also knows when a garden is lost and goes back.
- Undo for whole trips, also after a restart. Every garden stays as it was left.
- No clock, no coins, no ads. Plays offline.
- Larger text, high contrast, reduce motion, daylight and lantern light, backup as text. 36 languages in the game; all but English are machine drafts, native review pending.

## Run and test
```bash
Godot --path games/pumpkin-cellar                     # Godot 4.7.2
tools/run_game_tests.sh games/pumpkin-cellar          # all tests, one after another, as in CI
games/pumpkin-cellar/tests/run_parallel.sh            # the same tests side by side
games/pumpkin-cellar/tools/gardens/make_gardens.sh    # makes other gardens (a minute, needs clang++)
python3 games/pumpkin-cellar/tools/gardens/check_gardens.py   # solves every garden a second time
python3 games/pumpkin-cellar/tools/i18n_build.py      # checks and builds the language table
python3 games/pumpkin-cellar/art/paint.py sprites     # paints the pictures (needs clang++ and Pillow)
```

## Making the content
Pictures: `art/paint.cpp` and `art/scenes.h`, no outside art. Chinese fonts: `tools/make_cjk_fonts.py` (SIL OFL, licences in `fonts/`). Sounds: CC0, `assets/sfx/CREDITS.txt`. Translators: [docs/TRANSLATING.md](docs/TRANSLATING.md).
