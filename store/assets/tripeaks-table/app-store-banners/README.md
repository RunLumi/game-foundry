# TriPeaks Table: App Store banners

Made on 2026-12-31 for the live app (App Store ID 6846724131) under the workspace rule "App Store banners and screenshots must be superb". Uploaded and submitted to App Review on 2026-12-31 (submission `287d0696-8892-4da9-8646-17fb19f29161`, both images WAITING_FOR_REVIEW when checked). Not approved and not on the product page yet.

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-1920x1280.png` | Search results | 1920 x 1280 (Apple's smallest allowed size) |

Header: the three peaks of the layout as a small mountain range in front of the lodge window at first light. Search: the same three peaks against a round amber sun. There are no words, so both files work in every language.

The art was generated with the Codex `imagegen` skill (built-in mode) from the game's icon, a real screen and the palette in `games/tripeaks-table/DESIGN.md`. It is promotional art, not a screenshot. `source-header.png` and `source-search.png` are the chosen pictures. Rebuild from the repo root with `python3 tools/store_catalog/banner_export.py store/assets/tripeaks-table/app-store-banners`.

Checked: size, PNG without alpha, subject inside Apple's safe area, look at 100% and at small size, three peaks of 3, 2 and 1 cards in both. Not checked: Preview in App Store Connect.

## Prompts

Two directions were made for each banner. The steps below lead to the chosen one; later steps edit an earlier picture. Where a step says the composition is "already placed", the earlier picture had been scaled to fit the safe area first.

### Shared text

> Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE image. Then copy the final PNG to the path named at the end and reply with only that path and its pixel size. Do not modify any other file. The attached images are the game's icon and real screens: match their colours and object design, not their layout, and never draw a phone or an interface.
> Style: photographic still life at the level of an Apple keynote hero or a luxury watch campaign. Real lens, real materials with fine texture, motivated light, deep shadows that keep detail, natural depth of field with the subject tack sharp. Elegant, calm, adult. Not fantasy, not neon, not a cartoon, not a plastic 3D render, not a stock photo.
> Hard rules: no words, logos, watermark, people, hands, phones, coins, chips or interface. No letters or numbers except the ones explicitly asked for on cards. No transparency. Full bleed, no border. Highest resolution the tool offers.
>
> Product: a calm TriPeaks solitaire for adults. World: a lodge table by a window at first light, forest green baize (#123B2B), pale mountain silhouettes, ivory cards (#FBF7EE), plum card backs (#5B2A3F) with a thin cream inner frame and one small centre dot, amber light (#F2B544).

### Header

Framing, every step: Ultra-wide panorama, 21:9 landscape. Every important object sits completely inside the middle 40 percent of the width AND the middle 38 percent of the height, so pull the camera back and leave generous room. The outer areas are only quiet atmosphere and table (they get cropped on small screens), dark or soft enough for white interface text at the lower left.

1. Three mountains built of playing cards: three equal pyramids of plum card backs standing side by side like a small range on the green baize, each with a single card at its peak. Behind them real layered mountain silhouettes in pale green mist and an amber sunrise exactly behind the middle peak, its light catching the card edges. The cards read as mountains first, as cards second.
2. The LAST attached image is the approved composition, already placed. Keep its subject at exactly the same size and position, same light, materials and camera; do NOT zoom in. Its blurry outer area is only a placeholder: replace it with a seamless, sharp, natural continuation of the same scene, with no visible seam or frame. Then raise the quality: Three separate pyramids of 3, 2 and 1 cards. Real paper cards with thin edges, tiny irregularities, warm light glowing on their rims.

### Search

Framing, every step: 3:2 landscape. It is seen as small as a matchbox in search results, so it needs one bold, instantly readable subject with strong contrast to the background. The subject sits completely inside the middle 54 percent of the width and the middle 40 to 50 percent of the height; the rest is calm background.

1. Three tall, simple peaks made of leaning plum playing cards (card houses), the middle one highest, against a large round amber sun low in a pale green misty sky with one layer of mountains. Snow-white ivory cards form the tips of the peaks. Iconic, poster-like, but photographed for real as a miniature set on green baize.
2. The LAST attached image is the approved composition, already placed. Keep its subject at exactly the same size and position, same light, materials and camera; do NOT zoom in. Its blurry outer area is only a placeholder: replace it with a seamless, sharp, natural continuation of the same scene, with no visible seam or frame. Then raise the quality: Keep the big round amber sun behind the middle peak and the layered pale green mountains. Rebuild the three peaks as clean, believable flat pyramids of overlapping cards standing upright: 3, 2 and 1 cards, with an ivory card at each tip; no odd leaning side panels. Middle peak a little bigger and closer.
