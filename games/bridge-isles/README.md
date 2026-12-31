# Bridge Isles

Hashi (Hashiwokakero, Bridges) on a sea seen from above: every island gets its number of bridges, at most two for a pair, none across another, and all islands end up joined. Godot 4.7.2, GDScript, offline. No ads, account or purchases; first-party usage statistics with a switch in the menu.

- **580 boards** in five books (Small, Easy, Medium, Hard, Expert; 5x5 to 9x11), all open, and **371 boards for the days**. Each has one solution and is solved by five named reasons; `tests/test_logic.gd` proves it for every board in the game's own code.
- **Hints** give the reason, then make the step.
- **75 languages**, machine drafts, native review pending.

Design and rules of play: [DESIGN.md](DESIGN.md). Strings: `i18n/ui/*.json`, built with `python3 tools/i18n_build.py`; after a change of Chinese text run `tools/make_cjk_fonts.py`. Boards: `python3 tools/levelgen/bridge_isles_books.py` (about a minute; `--check` only checks).

```bash
bash tools/run_game_tests.sh games/bridge-isles
```

**Not verified:** demand, age fit, real phones, VoiceOver and TalkBack, native review of the translations.
