# Good Eye: App Store banners

Made on 2026-12-31 for version 1.1.0 under the workspace rule "App Store banners and screenshots must be superb".

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-3840x2560.png` | Search results | 3840 x 2560 |

Header: the moment after the cut, two cobalt pieces and the coral thread, with the other papers of the game at the corners. Search: the game's own idea at a glance, two pieces and the slice by which one is too large. There are no words, so both work in every language. Promotional art, not screenshots.

Generated with the Codex `imagegen` skill (built-in mode). Header: three directions, the third chosen and then made again from further away, so that the paper lies inside Apple's safe area. Search: two directions, the second chosen. Smaller copies of the others: `../concepts/banners/`. `source-*.png` are the chosen originals; rebuild with `python3 export.py .` (Pillow, NumPy). The Google Play header (`../v1/play-feature-1024x500.png`) is a closer crop of header C.

Checked: size, PNG without alpha, safe area of the header, look at small size. The search picture reaches above and below Apple's safe height; the seam and the slice stay inside it. Not checked: Preview in App Store Connect.

## Prompts

World, the same for all: "A calm visual puzzle for adults: cut one paper shape exactly in half by eye. Bold gouache-painted cut paper on a warm cream page (#FAF1E4). Real thick matte paper with visible dry brush strokes, crisp scissor-cut straight edges, soft low daylight from the upper left, true deep shadows. Macro still-life photograph of real paper, not a flat vector. No words, letters, numbers, logos, hands, phone frames or interface."

- Header A: an irregular cobalt paper cut along a slanted seam, a taut coral thread through the gap between two pins.
- Header B: the moment before the cut, thread across the whole paper, a green and a plum corner out of focus.
- Header C (chosen): one large convex cobalt paper with seven straight sides, just cut in two almost equal pieces, two fingers' width apart, thread between two navy pins with cream centres; green, plum and brick red papers cropped at the corners. Then: "Keep the scene. Pull the camera back so that the whole cobalt paper with both pins lies between 31% and 69% of the height and between 38% and 62% of the width. Add a yellow-ochre paper at the lower left corner."
- Search A: a cobalt paper with a narrow coral slice along the seam, seen from above.
- Search B (chosen): one convex paper with seven sides, cut in two; left piece pale blue (#8FA9FF), right piece cobalt (#0A33F0), wide gap with soft shadows; along the cut edge of the pale piece a clearly visible band of coral paper, about a tenth of the piece wide, bounded by one fine straight navy line.
