# Lemon Court: App Store banners

Made on 2027-01-01 under the workspace rule "App Store banners and screenshots must be superb".

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-3840x2560.png` | Search results | 3840 x 2560 |

Header: three glazed tiles, fish, lemon and sun, on the stone table in the courtyard. Search: the hen, the goat and the cat lean over the same three tiles. No words, so both files work in every language.

The art was generated with the Codex `imagegen` skill (built-in mode). It is promotional art, not a screenshot. Several header and three search directions were compared; the first ones showed tiles too small to read in a search result, or marks the game does not have. The faces in the game are cut from `../concepts/search-b.png`. Prompts: `../concepts/concepts.json`. `source-*.png` are the chosen originals. `export.py` crops, enlarges, sharpens and adds fine grain. Rebuild with `python3 export.py .` (needs Pillow and NumPy).
