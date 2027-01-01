# Kropki Pairs: Number Puzzle

Kropki for one person, offline, played by swapping amber beads instead of typing numbers: 450 boards from 4×4 to 7×7 and one for every day. No board needs a guess, and hints say why. Godot 4.7.2.

- [Design](DESIGN.md) · [ideas of 1.1.0](docs/improvements/ideas-20270101-0804.md) · [discovery](docs/discovery.json) · [store text](docs/store/STORE.md)
- Run: open `project.godot` and press F5. Keys: arrows, Enter (take up, swap), K (knot), H (hint), Z (undo).

```bash
bash ../../tools/run_game_tests.sh games/kropki-pairs
python3 dev/make_boards.py --verify                       # one answer for every board, by the other solver
python3 tools/i18n_build.py --check                       # 74 translations
```

After changing Chinese text run `tools/make_cjk_fonts.py`. Beads: `dev/make_beads.py`. Making the boards again needs `level_factory.gd` of version 1.0 (git history).

Demand and age fit are not validated. The translations are machine drafts without native review.
