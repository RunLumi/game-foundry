# Wake the Cat: App Store banners

Made on 2027-01-01 under the workspace rule "App Store banners and screenshots must be superb".

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-3840x2560.png` | Search results | 3840 x 2560 |

Header: the cat of the icon has just woken, with the edge of the light running across its face; the mirror lies beside it. Search: the puzzle at a glance, one beam, two mirrors, a flower and the cat. No words, so both files work in every language. Promotional art, not screenshots.

Generated with the Codex `imagegen` skill (built-in mode). Three header and three search directions were compared (`../concepts/`, briefs in `../concepts/concepts.json`). Header B was refined once (`header-d`): its hand mirror is not in the game and became the game's own bar mirror. Search A was refined once (`search-d`), closer and with the beam through the flower; `search-e`, a refinement of search B, says less about the puzzle. `source-*.png` are the chosen originals. Rebuild with `python3 export.py .` (needs Pillow and NumPy).

Checked: size, PNG without alpha, details at 100 %, size of a search result, safe areas. The tip of the tail in the header reaches a little above the safe area; everything else important lies inside.
