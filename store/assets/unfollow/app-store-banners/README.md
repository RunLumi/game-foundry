# Unfollow: App Store banners

Made on 2026-12-31 under the workspace rule "App Store banners and screenshots must be superb". Store state is recorded in `store/release-status.csv` and the run log.

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-1920x1280.png` | Search results | 1920 x 1280 |

Header: one walker in a ring of light on a rainy market street while four glowing phones drift away. No temple or landmark, because DESIGN.md forbids sacred imagery. Search: people fan out from the ring, seen from above as in the game. No words, so both files work in every language.

Generated with the Codex `imagegen` skill (built-in mode) from the game's icon, a real screen and `DESIGN.md`. Promotional art, not screenshots. Two directions per banner were compared and the chosen one refined. `source-*.png` are the generated originals; rebuild with `python3 tools/brand/export_banners.py <this folder>`.

Checked: size, PNG without alpha, main object against Apple's safe area, look at 100% and at search-result size. Not checked: Preview in App Store Connect.

## Prompts

### Header

Concept:

> Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE image. Then copy the final PNG to <output file> and reply with only that path and its pixel size. Do not modify any other file. Attached for reference: image 1 is the game's icon, image 2 is a real screen of the game. Match their material world, not their layout.
> 
> Product: a calm walking game for adults: on a rainy-night Bangkok-inspired market street you walk, people put their phones away and walk with you, and then you let them go their own way. World: stylised low-poly 3D miniature street, dark wet asphalt (#16202B), striped market awnings and small trees, tiny simple rounded people, glowing phones as small rounded rectangles in coral (#FF527D) and cyan (#58D6E8), a warm paper-coloured ring of light (#F4E8D0) and quiet sage green (#B9D8AA). Style: premium stylised 3D diorama render with soft global illumination, wet reflections and gentle night haze. People have no detailed faces.
> Picture: High three-quarter view of the wet street: in the exact centre one small person walks inside a warm glowing paper-coloured ring of light with about a dozen people around; outside the ring glowing coral and cyan phones drift up and away like lanterns, leaving soft trails of light in the haze.
> Format: a very wide 21:9 landscape picture (the final crop is 3840x1646). Keep every important object inside the middle: 30% to 70% of the width and 32% to 68% of the height; let quiet background fill the rest.
> Quality: one clear idea, one focal point, the level of an Apple keynote hero or a luxury campaign; deep rich shadows with detail, elegant and quiet, never a generic stock template.
> Hard rules: no words, letters, numbers, logos, watermark, hands, phones frames or app interface around the picture. No transparency. Full bleed, no border. Highest resolution the tool offers.

Edit of the previous picture:

> Keep the rainy street, warm lamps, awnings and the person with the umbrella in the glowing ring in the centre. Remove the temple and every religious or landmark building; the background is only soft city haze. Make the forms simpler and more low-poly, like a miniature diorama. The four glowing phones (two coral, two cyan, plain rounded rectangles) drift upward just above and beside the ring, clearly larger, all between 30% and 70% of the width and below 28% from the top, each with a soft trail of light. Fewer umbrellas: only the person in the centre has one.

### Search

Concept:

> Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE image. Then copy the final PNG to <output file> and reply with only that path and its pixel size. Do not modify any other file. Attached for reference: image 1 is the game's icon, image 2 is a real screen of the game. Match their material world, not their layout.
> 
> Product: a calm walking game for adults: on a rainy-night Bangkok-inspired market street you walk, people put their phones away and walk with you, and then you let them go their own way. World: stylised low-poly 3D miniature street, dark wet asphalt (#16202B), striped market awnings and small trees, tiny simple rounded people, glowing phones as small rounded rectangles in coral (#FF527D) and cyan (#58D6E8), a warm paper-coloured ring of light (#F4E8D0) and quiet sage green (#B9D8AA). Style: premium stylised 3D diorama render with soft global illumination, wet reflections and gentle night haze. People have no detailed faces.
> Picture: From directly above: people fan outward in all directions from a warm paper-coloured ring of light in the centre of a dark wet street, each with a soft long shadow, a petal-like pattern; four glowing phones in coral and cyan lie forgotten at the corners, awnings along both sides.
> Format: a 3:2 landscape picture (the final crop is 1920x1280). Keep every important object inside 22% to 78% of the width and 30% to 70% of the height; the picture must be clear at 300 pixels wide.
> Quality: one clear idea, one focal point, the level of an Apple keynote hero or a luxury campaign; deep rich shadows with detail, elegant and quiet, never a generic stock template.
> Hard rules: no words, letters, numbers, logos, watermark, hands, phones frames or app interface around the picture. No transparency. Full bleed, no border. Highest resolution the tool offers.
