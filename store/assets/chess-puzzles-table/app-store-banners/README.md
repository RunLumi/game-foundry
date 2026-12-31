# Chess Puzzles Table: App Store banners

Made on 2026-12-31 for the live app (App Store ID 6846772157) under the workspace rule "App Store banners and screenshots must be superb". Uploaded and submitted to App Review on 2026-12-31 (submission `27769b40-397a-4310-af1b-2dc01078238e`, both images WAITING_FOR_REVIEW when checked). Not approved and not on the product page yet.

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-1920x1280.png` | Search results | 1920 x 1280 (Apple's smallest allowed size) |

Header: the moment of mate, which is the game's signature moment: the beaten king tips over while the queen stands. Search: a pawn whose shadow is a queen, the idea behind the king-and-pawn puzzles ("Bring the pawn home"). There are no words, so both files work in every language.

The art was generated with the Codex `imagegen` skill (built-in mode) from the game's icon, a real screen and the palette in `games/chess-puzzles-table/DESIGN.md`. It is promotional art, not a screenshot. `source-header.png` and `source-search.png` are the chosen pictures. Rebuild from the repo root with `python3 tools/store_catalog/banner_export.py store/assets/chess-puzzles-table/app-store-banners`.

The picture model could not count board rows: its boards had 7 or 9. `source-header-before-board-fix.png` is the generated picture with 9 rows. For `source-header.png` the front row was taken out in true perspective (the frame and table in front moved back and scaled to fit) and the picture was mirrored, so the board is 8 by 8 with a dark square at the near left corner.

Checked: size, PNG without alpha, subject inside Apple's safe area, look at 100% and at small size, the header board counted: 8 by 8, dark near left corner. Not checked: Preview in App Store Connect.

## Prompts

Two directions were made for each banner. The steps below lead to the chosen one; later steps edit an earlier picture. Where a step says the composition is "already placed", the earlier picture had been scaled to fit the safe area first.

### Shared text

> Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE image. Then copy the final PNG to the path named at the end and reply with only that path and its pixel size. Do not modify any other file. The attached images are the game's icon and real screens: match their colours and object design, not their layout, and never draw a phone or an interface.
> Style: photographic still life at the level of an Apple keynote hero or a luxury watch campaign. Real lens, real materials with fine texture, motivated light, deep shadows that keep detail, natural depth of field with the subject tack sharp. Elegant, calm, adult. Not fantasy, not neon, not a cartoon, not a plastic 3D render, not a stock photo.
> Hard rules: no words, logos, watermark, people, hands, phones, coins, chips or interface. No letters or numbers except the ones explicitly asked for on cards. No transparency. Full bleed, no border. Highest resolution the tool offers.
>
> Product: calm chess puzzles for adults. World: a slate-grey study at dusk (#27323D, #1A222B), a matte board of cream (#ECE4D2) and slate-blue (#758A9E) squares, turned wooden Staunton pieces in cream and near-black, one accent only: ember orange (#E8663C). Chess must be right: square flat grid, alternating colours, one piece per square, pieces centred, each king has a cross on top.

### Header

Framing, every step: Ultra-wide panorama, 21:9 landscape. Every important object sits completely inside the middle 40 percent of the width AND the middle 38 percent of the height, so pull the camera back and leave generous room. The outer areas are only quiet atmosphere and table (they get cropped on small screens), dark or soft enough for white interface text at the lower left.

1. The moment of mate. A near-black king is caught mid-fall, tilted about 45 degrees, tipping over on its square, while one cream queen stands upright two squares away. Low camera over the board, long dusk shadows, a thin ember-orange light rims the falling king and glows on its square. All other squares near them are empty.
2. Improve the LAST attached image and keep its idea, light, camera height and materials. The board must be a true chessboard: exactly EIGHT rows and EIGHT columns (the attached one wrongly has only seven rows), the square at the near left corner is slate-blue and the near right corner is cream. The near-black king is tipping over, tilted about 35 degrees, still touching its square with the rim of its base, rimmed by thin ember-orange light that also glows on its square. The cream queen stands three squares to its right. The pair is centred in the picture, exactly the size it has now. Everything else on the board is empty.

### Search

Framing, every step: 3:2 landscape. It is seen as small as a matchbox in search results, so it needs one bold, instantly readable subject with strong contrast to the background. The subject sits completely inside the middle 54 percent of the width and the middle 40 to 50 percent of the height; the rest is calm background.

1. A cream pawn stands on the board in front of a plain slate wall. Low ember-orange light throws its shadow onto the wall, large and crisp, and the shadow is clearly the silhouette of a crowned chess queen. Pawn and shadow together are the subject.
2. The LAST attached image is the approved composition, already placed. Keep its subject at exactly the same size and position, same light, materials and camera; do NOT zoom in. Its blurry outer area is only a placeholder: replace it with a seamless, sharp, natural continuation of the same scene, with no visible seam or frame. Then raise the quality: Pawn and queen shadow together stay exactly this size. The board runs level across the bottom. The shadow is crisp near its crown, soft at its foot, and the ember glow around it falls off smoothly into slate.
3. Same idea, light and materials as the LAST attached image, but composed wide and low. A cream pawn stands left of centre on the board; low ember-orange light from the left throws its shadow onto the slate wall to its right, crisp and only slightly taller than the pawn, and the shadow is clearly the silhouette of a crowned chess queen. Pawn and complete shadow side by side, together no higher than 42 percent of the picture and centred in it.
4. The LAST attached image is the approved composition, already placed. Keep its subject at exactly the same size and position, same light, materials and camera; do NOT zoom in. Its outer edges are only a placeholder: replace them with a seamless natural continuation. The queen shadow is crisp and dark, and the wall right around it glows in rich, bright ember orange, so that both read at matchbox size. The pawn is cream ivory, not orange.
