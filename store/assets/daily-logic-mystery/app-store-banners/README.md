# Daily Logic Mystery: App Store banners

Made on 2026-12-31 under the workspace rule "App Store banners and screenshots must be superb". Store state is recorded in `store/release-status.csv` and the run log.

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-1920x1280.png` | Search results | 1920 x 1280 |

Header: a red pencil finishes a cross in a small logic grid beside the violet tick. Search: a brass magnifier over the violet tick. No words, so both files work in every language.

Generated with the Codex `imagegen` skill (built-in mode) from the game's icon, a real screen and `DESIGN.md`. Promotional art, not screenshots. Two directions per banner were compared and the chosen one refined. `source-*.png` are the generated originals; rebuild with `python3 tools/brand/export_banners.py <this folder>`.

Checked: size, PNG without alpha, main object against Apple's safe area, look at 100% and at search-result size. Not checked: Preview in App Store Connect.

## Prompts

### Header

Concept:

> Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE image. Then copy the final PNG to <output file> and reply with only that path and its pixel size. Do not modify any other file. Attached for reference: image 1 is the game's icon, image 2 is a real screen of the game. Match their material world, not their layout.
> 
> Product: a gentle logic-grid detective puzzle for adults: cosy mysteries, no crime or violence. World: a dark walnut-violet desk at night (#2A2633), a manila case folder (#E6CF9F), a thick cream page (#FBF6EC) with an empty hand-ruled ink grid (#22263A), red pencil crosses (#A3352B) and one violet pencil tick (#4B3A6B), a wooden red pencil, warm desk-lamp light, a porcelain cup of tea. Style: photographic still life, rich paper texture, graphite and wax pencil texture.
> Picture: The tip of a red wooden pencil finishes the last cross in a small three-by-three ink grid on a cream page, the violet tick glowing in the lamp light in the exact centre; the manila folder edge and deep violet shadow fall away on both sides, curls of steam from a tea cup out of focus.
> Format: a very wide 21:9 landscape picture (the final crop is 3840x1646). Keep every important object inside the middle: 30% to 70% of the width and 32% to 68% of the height; let quiet background fill the rest.
> Quality: one clear idea, one focal point, the level of an Apple keynote hero or a luxury campaign; deep rich shadows with detail, elegant and quiet, never a generic stock template.
> Hard rules: no words, letters, numbers, logos, watermark, hands, phones frames or app interface around the picture. No transparency. Full bleed, no border. Highest resolution the tool offers.

Edit of the previous picture:

> Keep the scene, light, folder, cup, lamp and pencil. Pull the camera back so that the whole three-by-three grid and the pencil tip lie between 31% and 69% of the height and the violet tick is in the exact centre of the picture. The grid has exactly three rows and three columns with straight, clean ink lines, one violet tick in the middle square and three red crosses as now.

### Search

Concept:

> Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE image. Then copy the final PNG to <output file> and reply with only that path and its pixel size. Do not modify any other file. Attached for reference: image 1 is the game's icon, image 2 is a real screen of the game. Match their material world, not their layout.
> 
> Product: a gentle logic-grid detective puzzle for adults: cosy mysteries, no crime or violence. World: a dark walnut-violet desk at night (#2A2633), a manila case folder (#E6CF9F), a thick cream page (#FBF6EC) with an empty hand-ruled ink grid (#22263A), red pencil crosses (#A3352B) and one violet pencil tick (#4B3A6B), a wooden red pencil, warm desk-lamp light, a porcelain cup of tea. Style: photographic still life, rich paper texture, graphite and wax pencil texture.
> Picture: Close three-quarter view: a magnifying glass in brass rests on a hand-ruled ink grid and enlarges the one violet tick in the centre among red crosses, warm lamp light through the lens, manila folder beneath, dark walnut desk around.
> Format: a 3:2 landscape picture (the final crop is 1920x1280). Keep every important object inside 22% to 78% of the width and 30% to 70% of the height; the picture must be clear at 300 pixels wide.
> Quality: one clear idea, one focal point, the level of an Apple keynote hero or a luxury campaign; deep rich shadows with detail, elegant and quiet, never a generic stock template.
> Hard rules: no words, letters, numbers, logos, watermark, hands, phones frames or app interface around the picture. No transparency. Full bleed, no border. Highest resolution the tool offers.
