# Codeword Press

Offline Godot 4.7.2 word game with two forms of one puzzle: **codewords** (64 grids) and **cryptograms** (100 original sayings). Every number stands for one letter. On the App Store and Google Play.

```bash
godot --headless --path games/codeword-press --import
tools/run_game_tests.sh games/codeword-press
python3 tools/words_proof.py        # from this folder: the vocabulary for the proofs
python3 tools/build_puzzles.py      # grids and sayings; do not rerun for released puzzles
python3 tools/i18n_build.py         # checks i18n/ui/*.json and builds strings.csv
```

`scripts/rules.gd` rules, `games.gd` the two lists, `board.gd` and `cell.gd` the puzzle, `keyboard.gd` the keys, `main.gd` flow and saving, `sheets.gd` help, menu, lists. Design: [DESIGN.md](DESIGN.md).

## Limits
One answer is proven inside `tools/words_proof.txt`, not in every English dictionary. Grids are at most 8x8. Interface translations are machine drafts. Not verified: phones, screen readers, players aged 40 and over.
