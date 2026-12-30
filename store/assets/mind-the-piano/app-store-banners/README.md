# Mind the Piano: App Store banners

Made on 2026-12-31 under the workspace rule "App Store banners and screenshots must be superb".

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-3840x2560.png` | Search results | 3840 x 2560 |

Header: the grand piano rolls away from the furniture it was stuck behind, and five brass lines run on from its keys like a stave: the game's signature moment, clear a room and it plays. Search: the room as a puzzle seen from above, so the game is clear at a glance. There are no words, so both files work in every language.

The art was generated with the Codex `imagegen` skill (built-in mode). It is promotional art, not a screenshot. Four directions were compared, the chosen header was refined twice and then made again from further away, so that the piano lies inside Apple's safe area. Prompts of every step: `../concepts/PROMPTS.md`. `source-*.png` are the chosen originals (1942 x 809 and 1536 x 1024). `export.py` crops, enlarges, sharpens and adds fine grain; the search picture is set a little smaller on its own wall colour. Rebuild with `python3 export.py .` (needs Pillow and NumPy).

Checked: size, PNG without alpha, the piano inside the safe area of both, look at 100% and at small sizes. Also looked at in Apple's Preview: search page and product page on iPhone, product page on iPad (light). Sent to review with version 1.0.0 on 2026-12-31 (submission `3d5625a1-73c0-4ab5-af11-03ea4e6cc40c`), not approved yet.
