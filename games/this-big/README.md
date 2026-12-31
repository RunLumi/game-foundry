# This Big

Liar's dice in a fishing hut, against Maud, Olaf and Rita. Store name **This Big: Liar's Dice**, `com.streamentry.thisbig`. Idea IR-203. Design, rules and limits: [DESIGN.md](DESIGN.md).

1.0.0 (1). Engineering build. Store state: `publishing_status.json`. Age fit not validated; demand not validated.

## What it is
- Claim, doubt or call it exactly; the claim is a fish on a ruler as long as all dice on the table. One person, one to three computer players.
- The others know their own dice and what was said, nothing else. All dice are rolled before anybody speaks.
- A hint gives the chance of a claim, from the player's dice and what was said. A log book counts whose claims were too big, and every die.
- No clock, no coins, no betting; the game is saved after everything that is said.
- Larger text, high contrast, reduce motion, day and night, backup as text. 36 languages in the game; all but English are machine drafts, native review pending.

## Run and test
```bash
Godot --path games/this-big                   # Godot 4.7.2
tools/run_game_tests.sh games/this-big        # all tests, one after another, as in CI
games/this-big/tests/run_parallel.sh          # the same tests side by side
GAMES=1200 Godot --headless --path games/this-big --script res://tests/test_round.gd   # how strong the three are
python3 games/this-big/tools/i18n_build.py    # checks and builds the language table
```

## Making the content
Pictures: [art/README.md](art/README.md). Chinese fonts: `tools/make_cjk_fonts.py` (SIL OFL, licences in `fonts/`). Dice, mugs, the fish and everything else on the screen are drawn by code (`scripts/art.gd`).
