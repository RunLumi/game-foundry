# One Path

A one line puzzle: light every tube of a neon sign in one go. Godot 4.7.2, GDScript, offline. No ads, account or purchases; first-party usage statistics with a switch in the menu.

- **630 boards** in six books, all open, and **371 boards for the days**, no two the same. 40 of them are pictures drawn for this game.
- **One-way and double lines** in a book of their own.
- **Hints** give the reason, then make the step; from a lost position they lead back.
- **75 languages**, machine drafts, native review pending.

Design and rules of play: [DESIGN.md](DESIGN.md). Strings: `i18n/ui/*.json`, built with `python3 tools/i18n_build.py`; after a change of Chinese text run `tools/make_cjk_fonts.py`. Boards: `tools/levelgen/one_path_books.py` (the shipped file is not to be written again).

```bash
bash tools/run_game_tests.sh games/one-path
```

**Not verified:** demand, age fit, real phones, VoiceOver and TalkBack, native review of the translations.
