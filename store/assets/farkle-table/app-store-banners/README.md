# Farkle Table: App Store banners

Made on 2026-12-31 under the workspace rule "App Store banners and screenshots must be superb". Store state is recorded in `store/release-status.csv` and the run log.

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-1920x1280.png` | Search results | 1920 x 1280 |

Header: one ivory die spins on its corner in front of five settled dice. Search: a scoring roll: three fours, two ones and one die still in the air. Dice faces were checked: no opposite numbers visible together. No words, so both files work in every language.

Generated with the Codex `imagegen` skill (built-in mode) from the game's icon, a real screen and `DESIGN.md`. Promotional art, not screenshots. Two directions per banner were compared and the chosen one refined. `source-*.png` are the generated originals; rebuild with `python3 tools/brand/export_banners.py <this folder>`.

Checked: size, PNG without alpha, main object against Apple's safe area, look at 100% and at search-result size. Not checked: Preview in App Store Connect.

## Prompts

### Header

Concept:

> Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE image. Then copy the final PNG to <output file> and reply with only that path and its pixel size. Do not modify any other file. Attached for reference: image 1 is the game's icon, image 2 is a real screen of the game. Match their material world, not their layout.
> 
> Product: a calm Farkle dice game for adults at a family kitchen table, honest dice and no casino. World: deep green felt (#1F4A3A), a walnut tray rim (#5B3B26), thick warm ivory dice (#FFF8EA) with rounded corners and dark drilled pips (#1E2B26), brass lamp light (#D8B26A). Correct western dice: pips only, one to six, opposite faces add to seven, never the same number on two visible faces of one die. Style: photographic still life with real lens, felt fibres, tiny scratches in the ivory. No poker chips, cards, money or casino elements.
> Picture: Low close camera across the felt: one large ivory die in the exact centre spins on its corner in a shaft of brass light; behind it five settled dice stand out of focus against the curved walnut rim.
> Format: a very wide 21:9 landscape picture (the final crop is 3840x1646). Keep every important object inside the middle: 30% to 70% of the width and 32% to 68% of the height; let quiet background fill the rest.
> Quality: one clear idea, one focal point, the level of an Apple keynote hero or a luxury campaign; deep rich shadows with detail, elegant and quiet, never a generic stock template.
> Hard rules: no words, letters, numbers, logos, watermark, hands, phones frames or app interface around the picture. No transparency. Full bleed, no border. Highest resolution the tool offers.

Edit of the previous picture:

> Keep the scene, light and the spinning centre die with three pips on one face and five on the other. Pull the camera back so that this die lies between 31% and 69% of the height, exactly centred. Correct all five background dice: every visible face of each die must have pips (one to six, never a blank face), no two visible faces of a die show the same number, and no opposite pair is visible together. Background dice stay softly out of focus.

### Search

Concept:

> Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE image. Then copy the final PNG to <output file> and reply with only that path and its pixel size. Do not modify any other file. Attached for reference: image 1 is the game's icon, image 2 is a real screen of the game. Match their material world, not their layout.
> 
> Product: a calm Farkle dice game for adults at a family kitchen table, honest dice and no casino. World: deep green felt (#1F4A3A), a walnut tray rim (#5B3B26), thick warm ivory dice (#FFF8EA) with rounded corners and dark drilled pips (#1E2B26), brass lamp light (#D8B26A). Correct western dice: pips only, one to six, opposite faces add to seven, never the same number on two visible faces of one die. Style: photographic still life with real lens, felt fibres, tiny scratches in the ivory. No poker chips, cards, money or casino elements.
> Picture: Six large ivory dice on green felt seen from 45 degrees above, filling the centre: three fours pushed together at the left, two ones at the right with a thin brass ring of light around them, and one die still tumbling above them. Walnut tray rim cropped by the frame.
> Format: a 3:2 landscape picture (the final crop is 1920x1280). Keep every important object inside 22% to 78% of the width and 30% to 70% of the height; the picture must be clear at 300 pixels wide.
> Quality: one clear idea, one focal point, the level of an Apple keynote hero or a luxury campaign; deep rich shadows with detail, elegant and quiet, never a generic stock template.
> Hard rules: no words, letters, numbers, logos, watermark, hands, phones frames or app interface around the picture. No transparency. Full bleed, no border. Highest resolution the tool offers.

Edit of the previous picture:

> Keep the scene, light and arrangement: three dice showing four on top pushed together at the left, two dice showing one on top at the right, and one die tumbling above. Exactly six dice. Pull the camera back so that all six dice lie between 22% and 78% of the width and 29% and 71% of the height. Correct the side faces: every visible face has pips, and on a die with four on top the two visible sides show two different numbers from 1, 2, 5, 6; on a die with one on top the two visible sides show two different numbers from 2, 3, 4, 5. The tumbling die is sharper, with only slight blur.

Edit of the previous picture:

> Keep the picture exactly as it is: same dice positions, sizes, light, felt and walnut rim. Change only pips on side faces. The front-left die (four on top, nearest the viewer in the left group): its right side face shows five pips instead of six; its left side face keeps one pip. The nearer die with one on top (front right): its left side face keeps two pips; its right side face shows three pips in a diagonal instead of five. The farther die with one on top: its left side face keeps four pips; its right side face shows two pips instead of three. The tumbling die: five pips on top, one pip on its left face, three pips on its right face. All other faces stay the same.

Edit of the previous picture:

> Keep the picture exactly as it is. Change only one face: on the middle die of the left group (the one touching the other two dice, four pips on top), the right side face now has a wrong scattered group of pips. Repaint that face with exactly five evenly spaced pips in the standard pattern of a die: one in each corner and one in the centre, following the perspective of the face, like the nearest die's right face. Nothing else changes.
