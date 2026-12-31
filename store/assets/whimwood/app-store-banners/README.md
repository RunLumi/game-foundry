# Whimwood: App Store banners

Made on 2026-12-31 under the workspace rule "App Store banners and screenshots must be superb".

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-3840x2560.png` | Search results | 3840 x 2560 |

Header: a whole countryside as one jigsaw, from a canal to a beach, with a bird-shaped gap and its piece in the middle. Search: a cat-shaped hole and the cat that fits it. No words, so both files work in every language.

The art was generated with the Codex `imagegen` skill (built-in mode). It is promotional art, not a screenshot. Two header and three search directions were compared; the last search picture was made again from further away so that both cats lie inside Apple's safe area. Prompts: `../concepts/concepts.json`. `source-*.png` are the chosen originals. `export.py` crops, enlarges, sharpens and adds fine grain. Rebuild with `python3 export.py .` (needs Pillow and NumPy).
