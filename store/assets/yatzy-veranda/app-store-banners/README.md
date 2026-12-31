# Yatzy Veranda: App Store banners

Made on 2026-12-31 for the live app (App Store ID 6842456089) under the workspace rule "App Store banners and screenshots must be superb". Uploaded and submitted to App Review on 2026-12-31 (submission `0178abee-9347-4f64-b6f9-81da31f57714`, both images WAITING_FOR_REVIEW when checked). Not approved and not on the product page yet.

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-1920x1280.png` | Search results | 1920 x 1280 (Apple's smallest allowed size) |

Header: five alike in one straight line, the game's signature moment, on the veranda table in late sun. Search: five fives, laid out like the five on a die. There are no words, so both files work in every language.

The art was generated with the Codex `imagegen` skill (built-in mode) from the game's icon, a real screen and the palette in `games/yatzy-veranda/DESIGN.md`. It is promotional art, not a screenshot. `source-header.png` and `source-search.png` are the chosen pictures. Rebuild from the repo root with `python3 tools/store_catalog/banner_export.py store/assets/yatzy-veranda/app-store-banners`.

Checked: size, PNG without alpha, subject inside Apple's safe area, look at 100% and at small size, every die shows five on top and one, three or four on the front; never five or two, because opposite faces add up to seven. Not checked: Preview in App Store Connect.

## Prompts

Two directions were made for each banner. The steps below lead to the chosen one; later steps edit an earlier picture. Where a step says the composition is "already placed", the earlier picture had been scaled to fit the safe area first.

### Shared text

> Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE image. Then copy the final PNG to the path named at the end and reply with only that path and its pixel size. Do not modify any other file. The attached images are the game's icon and real screens: match their colours and object design, not their layout, and never draw a phone or an interface.
> Style: photographic still life at the level of an Apple keynote hero or a luxury watch campaign. Real lens, real materials with fine texture, motivated light, deep shadows that keep detail, natural depth of field with the subject tack sharp. Elegant, calm, adult. Not fantasy, not neon, not a cartoon, not a plastic 3D render, not a stock photo.
> Hard rules: no words, logos, watermark, people, hands, phones, coins, chips or interface. No letters or numbers except the ones explicitly asked for on cards. No transparency. Full bleed, no border. Highest resolution the tool offers.
>
> Product: a calm Yatzy dice game for adults. World: late afternoon on a veranda, linen cloth (#FAF4E8), terracotta tiles (#B4532A), sage leaves (#4E6B4A) and their soft shadows, a turned walnut dice cup, ivory dice with rounded corners and ink-dark round pips. Bright, warm, sunlit, not dark. Dice must be right: exactly the usual pip patterns, opposite faces add up to seven, so a die with five on top never shows five or two on a side.

### Header

Framing, every step: Ultra-wide panorama, 21:9 landscape. Every important object sits completely inside the middle 40 percent of the width AND the middle 38 percent of the height, so pull the camera back and leave generous room. The outer areas are only quiet atmosphere and table (they get cropped on small screens), dark or soft enough for white interface text at the lower left.

1. Five ivory dice stand in one perfectly straight, evenly spaced row on a sunlit linen cloth, each with FIVE pips on its top face. Low golden sun from the left gives them long soft shadows, crossed by the shadows of vine leaves. A blurred veranda with terracotta tiles and sage vines behind.
2. Improve the LAST attached image: same table, light, camera and veranda. The five dice in their straight, even row become about 35 percent larger and are the clear subject, exactly in the middle of the picture, clean ivory instead of yellow, each with FIVE pips on top and one, three, four or six on the front, never five or two. The walnut cup moves behind the row to the right, smaller and softly out of focus. Golden light grazes the dice; leaf shadows cross the linen.

### Search

Framing, every step: 3:2 landscape. It is seen as small as a matchbox in search results, so it needs one bold, instantly readable subject with strong contrast to the background. The subject sits completely inside the middle 54 percent of the width and the middle 40 to 50 percent of the height; the rest is calm background.

1. View from above at a slight angle: five ivory dice, every one showing FIVE pips on top, grouped like the five pattern of a die itself (four at the corners and one in the middle) on a warm terracotta tile, a single sage leaf beside them, crisp late sun and leaf shadows.
2. The LAST attached image is the approved composition, already placed. Keep its subject at exactly the same size and position, same light, materials and camera; do NOT zoom in. Its blurry outer area is only a placeholder: replace it with a seamless, sharp, natural continuation of the same scene, with no visible seam or frame. Then raise the quality: The five dice stay exactly this size and position, every top shows five pips. No white or overexposed corners: the terracotta tile continues to every edge with vine-leaf shadows. The walnut cup lies wholly behind the upper right dice, softly out of focus, not cut by the frame.
