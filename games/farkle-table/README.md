# Farkle Table

Farkle for one to four players on a phone, and a score sheet for one to eight people with real dice. Offline, no ads. Design and reasons: [DESIGN.md](DESIGN.md).

| File in `scripts/` | What it holds |
| --- | --- |
| `rules.gd`, `dice.gd`, `odds.gd` | scoring under house rules, the dice stream, the exact value of a turn |
| `race.gd`, `match.gd`, `pad.gd` | turns and winner; a match with computers and the account; the score sheet with undo |
| `records.gd` | records, save file with a second copy, saves of 1.0, backup text |
| `main.gd`, `screen.gd`, `sheets.gd`, `paper.gd`, `bone.gd`, `signs.gd` | flow, screen, sheets, drawn paper, dice, signs |
| `words.gd`, `i18n.gd`, `palette.gd`, `qa.gd` | sentences, languages, colors, states for pictures and tests |

```bash
tools/run_game_tests.sh games/farkle-table
python3 games/farkle-table/tools/i18n_build.py --check
```

Saves of 1.0.1 and 1.0.2 open: scores, the dice on the table, records, settings. The save file keeps its old name.
