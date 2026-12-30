# Reversi Table: App Store banners

Made on 2026-12-31 under the workspace rule "App Store banners and screenshots must be superb". Uploaded and submitted to App Review on 2026-12-31 (submission `2a88cac3-506e-4f65-92b7-e358380cf4ab`, both images WAITING_FOR_REVIEW when checked). Not approved and not on the product page yet.

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-1920x1280.png` | Search results | 1920 x 1280 (Apple's smallest allowed size) |

Header: five discs turn over one after another, which is the rule of the game and its signature moment. Search: a full board in mid-game with one disc turning, so the game is clear at a glance. There are no words, so both files work in every language.

The art was generated with the Codex `imagegen` skill (built-in mode) from the game's icon, a real screen and the palette in `games/reversi-table/DESIGN.md`. It is promotional art, not a screenshot. `source-*.png` are the generated originals (1913 x 822 and 1536 x 1024). `export.py` crops, enlarges, sharpens and adds fine grain; on the header it also lets the felt beyond an 8 by 8 board fall into shadow. Rebuild with `python3 export.py .` (needs Pillow and NumPy).

Checked: size, PNG without alpha, all five header discs inside Apple's safe area, look at 100% and at small sizes. Not checked: Preview in App Store Connect. It has nothing to show until the images are approved and chosen for a version.

## Prompts

Each banner took two or three steps: a first direction, then edits of that picture. Every step used the shared text; the edits named the previous picture as the approved concept.

### Shared text

> Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE image. Then copy the final PNG to the path named at the end and reply with only that path and its pixel size. Do not modify any other file. Attached for reference: image 1 is the game's icon, image 2 is a real screen of the game. Match their material world, not their layout.
> 
> Product: a calm Reversi board game for adults. World: a dark walnut table under one warm lamp in the evening, a celadon green felt board (#35695A) with thin darker green grid lines (#234A3F), thick two-faced discs: one face warm bone (#F3EEE2) with one faint engraved ring, the other face ink black (#16181D) with one fine bone ring near the rim. Every disc is a bone layer bonded to an ink layer, so its edge shows both colours. Accent light only: lamp gold (#F5D36B).
> Style: photographic still life at the level of an Apple keynote hero or a luxury watch campaign. Real lens, real materials, felt fibres, soft lamp falloff, deep rich shadows with detail, subtle dust in the light. Elegant and quiet, not fantasy, not neon, not a cartoon, not a plastic 3D render.
> Hard rules: no words, letters, numbers, logos, watermark, people, hands, phones or interface. No transparency. Square flat grid, straight and correct in perspective, discs centred in their squares, at most one disc per square. Full bleed, no border.
> Highest resolution the tool offers.

### Header

1. Close three-quarter crop of the middle of the board: one ink disc at the end of a diagonal of bone discs, and the bone discs between are turning over one by one to ink. Large bold discs, very clear black against white against green.
2. 21:9. Five discs in one straight row of neighbouring squares, turning over one after another like a slow wave: first flat, ink side up; second lifted about 25 degrees; third, in the exact centre, nearly on edge and brightest; fourth lifted the other way, bone side up; fifth flat, bone side up. Each has its own soft shadow. Camera about 25 degrees above the felt, 85 mm lens, row slightly diagonal.
3. Same picture with the camera pulled straight back: the row spans 30% to 70% of the width and 33% to 67% of the height. Row slightly less diagonal, lamp light warmer on the centre disc.

### Search

1. 3:2. The 8 by 8 board from about 45 degrees above, a mid-game position of about thirty discs, one disc in the centre lifted and turning over. Walnut table, a pool of warm lamp light on the centre.
2. Same position and materials with the camera closer, cropped slightly by the frame. One disc in the exact centre lifted well above the board, larger and brighter, showing its bone face and its ink layer. Board turned about 20 degrees. Must read clearly at 300 pixels wide.
