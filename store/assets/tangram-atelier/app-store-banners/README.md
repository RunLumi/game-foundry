# Tangram Atelier: App Store banners

Made on 2026-12-31 under the workspace rule "App Store banners and screenshots must be superb". Store state is recorded in `store/release-status.csv` and the run log.

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-1920x1280.png` | Search results | 1920 x 1280 |

Header: seven paper pieces rise in an arc through the lamp light, the terracotta triangle in the centre. Search: the classic seven-piece square with one piece lifting out, as in the app icon. No words, so both files work in every language.

Generated with the Codex `imagegen` skill (built-in mode) from the game's icon, a real screen and `DESIGN.md`. Promotional art, not screenshots. Two directions per banner were compared and the chosen one refined. `source-*.png` are the generated originals; rebuild with `python3 tools/brand/export_banners.py <this folder>`.

Checked: size, PNG without alpha, main object against Apple's safe area, look at 100% and at search-result size. Not checked: Preview in App Store Connect.

## Prompts

### Header

Concept:

> Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE image. Then copy the final PNG to <output file> and reply with only that path and its pixel size. Do not modify any other file. Attached for reference: image 1 is the game's icon, image 2 is a real screen of the game. Match their material world, not their layout.
> 
> Product: a calm tangram puzzle for adults: seven classic flat pieces (two large triangles, one medium triangle, two small triangles, one square, one parallelogram) make a figure. World: a paper-cutting atelier at night, an indigo desk (#23264A) with fine paper fibre, a thick cream card (#F3EEE2), hand-cut thick washi-paper pieces in midnight ink (#11132B) and deep indigo (#3A3E6E), with exactly one piece in terracotta (#C5694B); small accents of warm gold lamp light (#E9B949). Crisp cut paper edges with visible thickness and soft layered shadows. Style: exquisite real papercraft photographed in a studio.
> Picture: Seven paper pieces glide in a gentle rising arc from lower left to upper right through dark indigo air above the desk, like birds taking off, each at a slightly different height, lit from the side; the terracotta piece leads in the exact centre and is the brightest.
> Format: a very wide 21:9 landscape picture (the final crop is 3840x1646). Keep every important object inside the middle: 30% to 70% of the width and 32% to 68% of the height; let quiet background fill the rest.
> Quality: one clear idea, one focal point, the level of an Apple keynote hero or a luxury campaign; deep rich shadows with detail, elegant and quiet, never a generic stock template.
> Hard rules: no words, letters, numbers, logos, watermark, hands, phones frames or app interface around the picture. No transparency. Full bleed, no border. Highest resolution the tool offers.

Edit of the previous picture:

> Keep the scene, light, paper texture and the exact same seven flat pieces (two large triangles, one medium terracotta triangle, two small triangles, one square, one parallelogram; no more, no fewer). Pull the camera back and tighten the arc so that all seven pieces lie between 29% and 71% of the width and between 31% and 69% of the height, still rising from lower left to upper right with the terracotta piece in the exact centre. Make every piece clearly lighter than the background at its edges so it reads at small size. Lamp and brush pot stay, softer, at the far left.

### Search

Concept:

> Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE image. Then copy the final PNG to <output file> and reply with only that path and its pixel size. Do not modify any other file. Attached for reference: image 1 is the game's icon, image 2 is a real screen of the game. Match their material world, not their layout.
> 
> Product: a calm tangram puzzle for adults: seven classic flat pieces (two large triangles, one medium triangle, two small triangles, one square, one parallelogram) make a figure. World: a paper-cutting atelier at night, an indigo desk (#23264A) with fine paper fibre, a thick cream card (#F3EEE2), hand-cut thick washi-paper pieces in midnight ink (#11132B) and deep indigo (#3A3E6E), with exactly one piece in terracotta (#C5694B); small accents of warm gold lamp light (#E9B949). Crisp cut paper edges with visible thickness and soft layered shadows. Style: exquisite real papercraft photographed in a studio.
> Picture: From above: the seven pieces form a perfect square in the centre of a cream card, slightly pulled apart so that every piece is clear: two large triangles, a medium triangle, two small triangles, a square, a parallelogram; the terracotta small triangle hovers at the upper right corner. Offcuts of paper at the dark edges.
> Format: a 3:2 landscape picture (the final crop is 1920x1280). Keep every important object inside 22% to 78% of the width and 30% to 70% of the height; the picture must be clear at 300 pixels wide.
> Quality: one clear idea, one focal point, the level of an Apple keynote hero or a luxury campaign; deep rich shadows with detail, elegant and quiet, never a generic stock template.
> Hard rules: no words, letters, numbers, logos, watermark, hands, phones frames or app interface around the picture. No transparency. Full bleed, no border. Highest resolution the tool offers.

Edit of the previous picture:

> Keep everything: the same cream card, the same seven pieces with exactly the same shapes and positions, the lamp, dishes and knife. Only pull the camera back a little so that the seven pieces fit between 28% and 72% of the height, centred, with more indigo desk around.
