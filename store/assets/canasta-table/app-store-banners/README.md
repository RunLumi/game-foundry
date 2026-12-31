# Canasta Table: App Store banners

Made on 2026-12-31 for the live app (App Store ID 6846770148) under the workspace rule "App Store banners and screenshots must be superb". Uploaded and submitted to App Review on 2026-12-31 (submission `3bf1933c-13b8-41b8-8bcc-ea92f66e9222`, both images WAITING_FOR_REVIEW when checked). Not approved and not on the product page yet.

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-1920x1280.png` | Search results | 1920 x 1280 (Apple's smallest allowed size) |

Header: the brass crown settling on a finished canasta, the game's signature moment. Search: seven cards of one rank, which is a canasta, with the crown. There are no words, so both files work in every language.

The art was generated with the Codex `imagegen` skill (built-in mode) from the game's icon, a real screen and the palette in `games/canasta-table/DESIGN.md`. It is promotional art, not a screenshot. `source-header.png` and `source-search.png` are the chosen pictures. Rebuild from the repo root with `python3 tools/store_catalog/banner_export.py store/assets/canasta-table/app-store-banners`.

Checked: size, PNG without alpha, subject inside Apple's safe area, look at 100% and at small size, exactly seven aces, suits and letter colours (two decks, so a suit may repeat). Not checked: Preview in App Store Connect.

## Prompts

Two directions were made for each banner. The steps below lead to the chosen one; later steps edit an earlier picture. Where a step says the composition is "already placed", the earlier picture had been scaled to fit the safe area first.

### Shared text

> Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE image. Then copy the final PNG to the path named at the end and reply with only that path and its pixel size. Do not modify any other file. The attached images are the game's icon and real screens: match their colours and object design, not their layout, and never draw a phone or an interface.
> Style: photographic still life at the level of an Apple keynote hero or a luxury watch campaign. Real lens, real materials with fine texture, motivated light, deep shadows that keep detail, natural depth of field with the subject tack sharp. Elegant, calm, adult. Not fantasy, not neon, not a cartoon, not a plastic 3D render, not a stock photo.
> Hard rules: no words, logos, watermark, people, hands, phones, coins, chips or interface. No letters or numbers except the ones explicitly asked for on cards. No transparency. Full bleed, no border. Highest resolution the tool offers.
>
> Product: a calm Canasta card game for adults. World: a card room late in the evening, deep evergreen baize (#0F4630), a brass lamp, ivory cards (#F8F1DE) with softly rounded corners, oxblood card backs (#6B1D2A) with a thin inner frame and one small centre dot, brass accent (#CFA24A). Face-up cards are plain and modern: only a large serif letter A and a small suit in the upper left corner, plus one large suit symbol in the middle. Suits are red (#B3261E) or black.

### Header

Framing, every step: Ultra-wide panorama, 21:9 landscape. Every important object sits completely inside the middle 40 percent of the width AND the middle 38 percent of the height, so pull the camera back and leave generous room. The outer areas are only quiet atmosphere and table (they get cropped on small screens), dark or soft enough for white interface text at the lower left.

1. A squared, thick stack of ivory cards, seen from a low angle, with the ace of hearts face up on top, wearing a small finely made brass crown that is just settling onto it, a soft glint on its points. A loose spread of oxblood card backs lies out of focus behind it. Lamp light from the upper left.
2. The LAST attached image is the approved composition, already placed. Keep its subject at exactly the same size and position, same light, materials and camera; do NOT zoom in. Its blurry outer area is only a placeholder: replace it with a seamless, sharp, natural continuation of the same scene, with no visible seam or frame. Then raise the quality: The crown is finely made, real brass, with sharp points. The stack is made of thin real cards. Keep the oxblood backs softly out of focus.

### Search

Framing, every step: 3:2 landscape. It is seen as small as a matchbox in search results, so it needs one bold, instantly readable subject with strong contrast to the background. The subject sits completely inside the middle 54 percent of the width and the middle 40 to 50 percent of the height; the rest is calm background.

1. A hand-held-style fan of exactly seven ivory aces stands upright like a peacock's tail against deep evergreen darkness, suits alternating red and black, and a small brass crown sits in front at its base. Perfect symmetry.
2. The LAST attached image is the approved composition, already placed. Keep its subject at exactly the same size and position, same light, materials and camera; do NOT zoom in. Its blurry outer area is only a placeholder: replace it with a seamless, sharp, natural continuation of the same scene, with no visible seam or frame. Then raise the quality: Exactly seven aces. The letter A has the colour of its suit: red A on hearts and diamonds, black A on spades and clubs. A warm brass-lamp glow behind the fan lifts it from the dark green.
