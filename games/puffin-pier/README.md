# Puffin Pier

Air hockey on a wooden pier. The mallets are puffins seen from above. For one player against five birds on thirty tables, or for two people on one phone. Store name **Puffin Pier: Air Hockey**, `com.streamentry.puffinpier`. Idea IR-032. Design, rules and measurements: [DESIGN.md](DESIGN.md).

1.0.0 (1). Engineering build. Store state: `publishing_status.json`. Age fit not validated; demand not validated.

## What it is
- Put a finger on the table and your puffin follows it. Lift it and everything waits, in the middle of a rally if need be; an unfinished game is there after a restart.
- Every goal leaves a chalk line; Replay shows the last seconds slowly.
- Three puck speeds, games to 3, 5 or 7 goals, a helping hand for either side.
- Larger text, high contrast, reduce motion, day and dusk, backup as text. 36 languages in the game; all but English are machine drafts, native review pending.

## Rules in short
Knock the puck into the far goal and guard your own. The side that conceded gets the puck. Nobody leaves their own half. First to the chosen number of goals wins.

## Run and test
```bash
Godot --path games/puffin-pier                   # Godot 4.7.2
tools/run_game_tests.sh games/puffin-pier        # all tests, one after another, as in CI
games/puffin-pier/tests/run_parallel.sh          # the same tests side by side
Godot --headless --path games/puffin-pier --script res://tools/measure.gd -- 0 29 10   # how hard is each table
python3 games/puffin-pier/tools/i18n_build.py    # checks and builds the language table
```

## Making the content
Sounds: `tools/make_sounds.py`. Fonts: `tools/make_fonts.py`, `tools/make_cjk_fonts.py` (all SIL OFL, licences in `fonts/`). Birds, table and pier are drawn by code; icon and headers: [art/README.md](art/README.md).
