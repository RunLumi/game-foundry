# Lemon Court

Tile rummy at a stone table under lemon trees, against a hen, a goat and a cat. Store name **Lemon Court: Rummy Tiles**, `com.streamentry.lemoncourt`. Idea IR-237. Design, rules and limits: [DESIGN.md](DESIGN.md).

1.0.0 (1). Engineering build. Store state: `publishing_status.json`. Age fit not validated; demand not validated.

## What it is
- Runs and sets of numbered tiles; rebuild the table until your hand is empty. One person, one to three computer players.
- An exact solver finds every play: it warns before a tile is taken although one could go, and gives hints.
- After a round the same bag can be played from the winner's seat.
- No clock; every step of a turn can be taken back; the round is saved after each step.
- Larger text, high contrast, reduce motion, day and evening, backup as text. 36 languages in the game; all but English are machine drafts, native review pending.

## Run and test
```bash
Godot --path games/lemon-court                   # Godot 4.7.2
tools/run_game_tests.sh games/lemon-court        # all tests, one after another, as in CI
games/lemon-court/tests/run_parallel.sh          # the same tests side by side
ROUNDS=40 Godot --headless --path games/lemon-court --script res://tests/test_round.gd   # how strong the three are
python3 games/lemon-court/tools/i18n_build.py    # checks and builds the language table
```

## Making the content
Paintings: [art/README.md](art/README.md). Chinese fonts: `tools/make_cjk_fonts.py` (SIL OFL, licences in `fonts/`). Everything else on the screen is drawn by code.
