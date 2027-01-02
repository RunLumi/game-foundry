# Erne Spotter

Learns crosswordese, the short words English crosswords reuse, by filling small crossing grids from clues. Store name **Crosswordese: Erne Spotter**, `com.streamentry.ernespotter`. Idea IR-273. Brief, rules and limits: [DESIGN.md](DESIGN.md).

- Godot 4.7.2, portrait, offline, free, no ads. Words and clues in English; menus in 36 languages.
- Content: `data/words.json` (378 words: word, habitat, tier, clue, note).
- Logic: `scripts/grid.gd` (crossing), `scripts/spotter.gd` (which words come back), `scripts/corner.gd` (filling and judging). All pure and tested.
- Fonts: Bitter and Source Sans 3 (SIL OFL, licences in `fonts/`).
- Tests: `bash tools/run_game_tests.sh games/erne-spotter` from the repo root.
- Strings: edit `i18n/ui/*.json`, then `python3 tools/i18n_build.py` from this folder.
- Icons: `python3 tools/make_icons.py` from this folder; the one-colour layer is `tools/store_catalog/mono_icons.py erne-spotter`.
- Captures: `tools/qa_shot.gd` with the modes in `scripts/qa_stage.gd`.
