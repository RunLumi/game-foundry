# Puffin Pier: App Store banners

Made on 2026-12-31 under the workspace rule "App Store banners and screenshots must be superb".

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-3840x2560.png` | Search results | 3840 x 2560 |

Header: the pier at night from above, two puffins at the table, a crowd in hats, and the dashed line of a shot off the rail, which is what the game draws after a goal. Search: the table alone, large and clear. There are no words, so both files work in every language.

The art was generated with the Codex `imagegen` skill (built-in mode). It is promotional art, not a screenshot. Two directions each were compared, and the chosen ones were made again from further away so that the table lies inside Apple's safe area. Prompts of every step: `../concepts/PROMPTS.md`. `source-*.png` are the chosen originals. `export.py` crops, enlarges, sharpens and adds fine grain. Rebuild with `python3 export.py .` (needs Pillow and NumPy).

Checked: size, PNG without alpha, the table inside the safe area of both. Not uploaded: there is no App Store record yet.
