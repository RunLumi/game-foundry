# Cage Hearth: Calcudoku

Calcudoku for one person, offline: 480 boards from 4×4 to 7×7 and one for every day. No board needs a guess, and hints say why. Godot 4.7.2.

- [Design](DESIGN.md) · [ideas of 1.1.0](docs/improvements/ideas-20270101-0449.md) · [discovery](docs/discovery.json) · [store text](docs/store/STORE.md)
- Run: open `project.godot` and press F5. Keys: arrows, 1 to 7, Backspace, N (notes), H (hint), Z (undo).

```bash
bash ../../tools/run_game_tests.sh games/cage-hearth
python3 dev/pick_boards.py --verify                       # one answer for every new board, by a second solver
python3 tools/i18n_build.py --check                       # 74 translations
```

After changing Chinese text run `tools/make_cjk_fonts.py`. New boards: `dev/make_boards.gd`, then `dev/pick_boards.py`. Store art: `dev/render_art.gd`, `dev/make_feature.py`.

Demand and age fit are not validated. The translations are machine drafts without native review.
