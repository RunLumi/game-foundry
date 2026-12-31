# Yatzy Veranda

Live on the App Store (1.0.3); 1.1.0 is described here. Store states: `store/release-status.csv`. Age fit not validated.

Five dice, one score card, a calm veranda game for one person, two local players, or against Maren, a neighbour computer opponent. Roll up to three times a turn, keep what you want, then choose a box. Every box shows its points before you commit.

Rules: a disclosed house variant. Classic has 13 boxes (upper bonus 35 at 63; Yatzy 50; a joker extra-Yatzy bonus of 100 while the matching upper box is filled). Nordic has 15 boxes and an upper bonus of 50, with no extra-Yatzy bonus. Undo lasts until the next roll and ends with the last box. Saves live in `user://playtest_v1.json` (version 1), resume the current turn, and still read saves of 1.0.x. A damaged game is dropped without touching the records.

Maren plays fair: she uses the same dice and rules as the player, with no extra dice. Her hold choice comes from 80 seeded simulated completions per hold, and it is cached per card. Measured on the development machine, her decision time averaged about 24 ms and was at most about 43 ms cold; the 150 ms budget is checked in `tests/test_scene.gd`. Over 300 seeded simulated games she averaged 212.0 (Classic) and 202.6 (Nordic) points. These are engineering figures, not a difficulty claim.

Structure: `scripts/rules.gd` holds the pure rules; `scripts/fate.gd` makes the dice; `scripts/advisor.gd` is the hint; `scripts/daily.gd` picks the dice of the day; `scripts/maren_par.gd` plays Maren over your dice on a thread; `scripts/screen.gd` lays out and draws the play screen; `scripts/words.gd` builds its sentences; `scripts/vine.gd` and `scripts/tally_view.gd` draw the vine and the dice count; `scripts/i18n.gd` handles languages and fonts; `scripts/ai.gd` is Maren; `scripts/main.gd` owns state and game flow; `scripts/card.gd` draws the score card; `scripts/tray.gd` draws the dice tray; `scripts/sheets.gd` draws the menu, language list, dice count, zero question and result card; `scripts/save.gd` reads, validates and writes the save; `scripts/qa.gd` holds the QA hooks; `scripts/palette.gd` holds shared tokens and copy. The `scripts/kit/` files and the four generic gate tests are vendored and not edited here.

## Run
```bash
godot --headless --path games/yatzy-veranda --editor --import --quit
godot --headless --path games/yatzy-veranda --script res://tests/test_rules.gd
godot --headless --path games/yatzy-veranda --script res://tests/test_scene.gd
tools/run_game_tests.sh games/yatzy-veranda
godot --path games/yatzy-veranda
```

Launcher art: `python3 games/yatzy-veranda/art/make_icon.py` (Pillow) writes `icon.png`, `icon_fg.png` and `icon_bg.png`.

Languages: edit `i18n/ui/<locale>.json`, then `python3 tools/i18n_build.py` (add `--check` to validate only) and, after Chinese changes, `tools/make_cjk_fonts.py`.

Not done: real-device testing, feedback from adults 40+, native review of 74 languages.
