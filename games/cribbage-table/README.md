# Cribbage Table

Independent offline Godot 4.7.2 / GDScript engineering playtest. Original UI, no account, ads, payments, gambling, publishing or production approval.

## Play
Two-player six-card cribbage against a local computer. Race to 121. Choose two cards for the crib, then reveal the starter. Peg by playing cards without exceeding 31; scores include fifteens, 31, pairs, triples, quads, runs, Go/last card. The non-dealer leads. When pegging ends, count non-dealer hand, dealer hand, then crib. Show scoring includes fifteens, runs, pairs, flush and nobs; a jack starter gives dealer two. The dealer alternates. Points and explanations are visible, no timer.

## Code
- `scripts/main.gd` state and flow · `rules.gd` pegging and counting · `thinking.gd` how the computer throws and plays, also the hint · `count_lines.gd` a hand's points as lines · `last_hand.gd` and `last_hand_sheet.gd` your throw among the 15 possible ones · `saves.gd` the save file and its checks · `talk.gd` the status line and the reasons.
- `table.gd` places of the cards · `board.gd` the peg board · `hud.gd` everything around them · `sheets.gd` "?", menu, languages, end of a match · `marks.gd` icons drawn as shapes.
- `i18n.gd`, `language.gd`, `i18n/ui/*.json`: 75 languages. After a text change: `python3 tools/i18n_build.py`, then `tools/make_cjk_fonts.py`.
- `tools/crib_table.py` works out what two cards are worth in the crib. `tools/make_header.py` makes the store header.
- `scripts/kit/`, `scripts/foundry/`, `scripts/telemetry/`, `addons/`: vendored; edit in `shared/`.
- QA states: see `scripts/qa_hooks.gd`.

## Run
```bash
godot --headless --path games/cribbage-table --editor --import --quit
GODOT=godot bash tools/run_game_tests.sh games/cribbage-table
godot --path games/cribbage-table
```

## Variant and validation limits
The computer knows only its own cards, the starter and what has been played. A match that reaches 121 during the count ends there. The save holds scores, pegs, dealer, the table record, the hand in progress, the last hand and the language; a damaged hand is refused and a fresh one dealt. No multiplayer, muggins, counting by the player or tournament claims.

See [10K MAU research](../../docs/research/ten-niche-games-10k-mau-2026-12-01.md). Real-device QA, accessibility, age-40+ preference, distribution, retention and economics remain unverified.
