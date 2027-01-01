# Daily Fill-In

Fill-in puzzles with words or numbers: every word is given, find where it goes. Design: [DESIGN.md](DESIGN.md).

1.1.0 (10). Store state: `publishing_status.json`. Demand and age fit not validated.

## What it is
- 1,581 papers in books of 5×5, 7×7, 9×9 and 11×11, and one new paper a day, for numbers and for words in English, Spanish, French, German, Italian and Portuguese.
- One answer each, and never a guess. Hints say where and why, then which word.
- Undo back to the clean page, rubber, a filter for what fits, used words struck out.
- Light and dark page, Larger text, High contrast, Reduce motion, backup as text, 75 languages (all but English are machine drafts, native review pending).
- No clock, no ads. Plays offline. Saves of version 1.0 are taken over.

## Run and test
```bash
Godot --path games/daily-fill-in                         # Godot 4.7.2
tools/run_game_tests.sh games/daily-fill-in              # all tests, one after another, as in CI
games/daily-fill-in/tests/run_parallel.sh                # the same tests side by side
python3 tools/levelgen/fill_in_papers.py --verify        # every paper solved a second way
python3 games/daily-fill-in/tools/i18n_build.py          # check and build the language table
```

## Making the content
Papers: `tools/levelgen/fill_in_papers.py` (needs a C++ compiler) from `tools/levelgen/fill_in_words/`. **Do not rebuild papers that are in a store:** saves name them by set, size and number. Chinese fonts: `tools/make_cjk_fonts.py`. Store pictures and the Google Play header: `dev/store_pictures.py`. Single captures: `dev/shots.gd`. Translators: [docs/TRANSLATING.md](docs/TRANSLATING.md).
