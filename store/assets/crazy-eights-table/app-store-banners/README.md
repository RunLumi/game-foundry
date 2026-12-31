# Crazy Eights Table: App Store banners

Made on 2026-12-31 for the live app (App Store ID 6846762259) under the workspace rule "App Store banners and screenshots must be superb". Uploaded and submitted to App Review on 2026-12-31 (submission `6876cfed-6a41-4ae7-8773-52f368fdf30e`, both images WAITING_FOR_REVIEW when checked). Not approved and not on the product page yet.

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-1920x1280.png` | Search results | 1920 x 1280 (Apple's smallest allowed size) |

Header: an 8 is wild, so its light falls on the table as all four suits. Search: the same idea with four carved suits around the 8. There are no words, so both files work in every language.

The art was generated with the Codex `imagegen` skill (built-in mode) from the game's icon, a real screen and the palette in `games/crazy-eights-table/DESIGN.md`. It is promotional art, not a screenshot. `source-header.png` and `source-search.png` are the chosen pictures. Rebuild from the repo root with `python3 tools/store_catalog/banner_export.py store/assets/crazy-eights-table/app-store-banners`.

Checked: size, PNG without alpha, subject inside Apple's safe area, look at 100% and at small size, the 8, its suit and all four suit shapes. Not checked: Preview in App Store Connect.

## Prompts

Two directions were made for each banner. The steps below lead to the chosen one; later steps edit an earlier picture. Where a step says the composition is "already placed", the earlier picture had been scaled to fit the safe area first.

### Shared text

> Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE image. Then copy the final PNG to the path named at the end and reply with only that path and its pixel size. Do not modify any other file. The attached images are the game's icon and real screens: match their colours and object design, not their layout, and never draw a phone or an interface.
> Style: photographic still life at the level of an Apple keynote hero or a luxury watch campaign. Real lens, real materials with fine texture, motivated light, deep shadows that keep detail, natural depth of field with the subject tack sharp. Elegant, calm, adult. Not fantasy, not neon, not a cartoon, not a plastic 3D render, not a stock photo.
> Hard rules: no words, logos, watermark, people, hands, phones, coins, chips or interface. No letters or numbers except the ones explicitly asked for on cards. No transparency. Full bleed, no border. Highest resolution the tool offers.
>
> Product: a calm Crazy Eights card game for adults. World: a card night under a lamp, plum-violet baize (#3A2A5C, #231838), ivory cards (#FBF6E9) with softly rounded corners, berry card backs (#7A2E5A), a bar of amber light (#F2B24A). Face-up cards are plain and modern: a bold serif rank with a small suit under it in the upper left corner and one large suit symbol in the lower right area, nothing else.

### Header

Framing, every step: Ultra-wide panorama, 21:9 landscape. Every important object sits completely inside the middle 40 percent of the width AND the middle 38 percent of the height, so pull the camera back and leave generous room. The outer areas are only quiet atmosphere and table (they get cropped on small screens), dark or soft enough for white interface text at the lower left.

1. One ivory card, the 8 of hearts, stands upright on the violet baize. Amber lamp light from behind it falls onto the table in four separate, crisp pools shaped like the four suits: heart, spade, diamond, club, spread in an even row in front of the card. One card, four possible suits.
2. The LAST attached image is the approved composition, already placed. Keep its subject at exactly the same size and position, same light, materials and camera; do NOT zoom in. Its blurry outer area is only a placeholder: replace it with a seamless, sharp, natural continuation of the same scene, with no visible seam or frame. Then raise the quality: Card and the four suit-shaped pools of light stay exactly this size and position. The light shapes are crisp and evenly spaced: heart, spade, diamond, club. A little more violet in the baize and the dark.
3. Improve the LAST attached image; keep the same composition, sizes and positions, do NOT zoom in. Remove the separate horizontal glowing smudge above the card: the only light is one soft amber glow directly behind the card, falling off smoothly into deep violet. Both hearts on the card are a clear warm red (#B3261E) and the rank 8 is dark ink. The four light shapes on the baize, heart, spade, diamond, club, are crisp, evenly spaced and centred below the card.

### Search

Framing, every step: 3:2 landscape. It is seen as small as a matchbox in search results, so it needs one bold, instantly readable subject with strong contrast to the background. The subject sits completely inside the middle 54 percent of the width and the middle 40 to 50 percent of the height; the rest is calm background.

1. A single large ivory 8 of hearts card stands tilted slightly, floating just above violet baize, edged with a thin line of amber light. Around it, in an even arc, four small carved solid suit objects: a red enamel heart, a black lacquer spade, a red enamel diamond, a black lacquer club. Deep violet darkness behind.
2. The LAST attached image is the approved composition, already placed. Keep its subject at exactly the same size and position, same light, materials and camera; do NOT zoom in. Its blurry outer area is only a placeholder: replace it with a seamless, sharp, natural continuation of the same scene, with no visible seam or frame. Then raise the quality: The four suit objects are finely carved satin enamel with thin brass edges, precious like chess pieces, not glossy plastic. A clear line of amber light edges the card. More violet light in the background so the card and dark suits stand out.
