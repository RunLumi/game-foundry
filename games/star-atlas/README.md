# Star Atlas

The Queens puzzle (one-star Star Battle) on a star chart: one queen in every row, column and colored region, never touching. Godot 4.7.2, GDScript, offline. No ads, account or purchases; first-party usage statistics with a switch in the menu.

- **500 boards** in five books (Mixed, Easy, Medium, Hard, Expert; 5x5 to 9x9), all open, and **371 boards for the days**. Each has one solution and is solved by five named reasons; `tests/test_logic.gd` proves it for every board in the game's own code.
- **Hints** give the reason, then make the step.
- **75 languages**, machine drafts, native review pending.

Design and rules of play: [DESIGN.md](DESIGN.md). Strings: `i18n/ui/*.json`, built with `python3 tools/i18n_build.py`; after a change of Chinese text run `tools/make_cjk_fonts.py`. Boards: `python3 tools/levelgen/star_atlas_books.py --write` (about four minutes).

```bash
bash tools/run_game_tests.sh games/star-atlas
```

**Not verified:** demand, age fit, real phones, VoiceOver and TalkBack, native review of the translations.
