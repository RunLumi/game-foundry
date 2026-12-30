# Mancala Shore: App Store banners

Made on 2026-12-31 under the workspace rule "App Store banners and screenshots must be superb". Store state is recorded in `store/release-status.csv` and the run log.

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-1920x1280.png` | Search results | 1920 x 1280 |

Header: a sea-glass stone drops into a pit of a driftwood board (two rows of six pits, two stores). Search: the whole board in shallow water with one stone above it. No words, so both files work in every language.

Generated with the Codex `imagegen` skill (built-in mode) from the game's icon, a real screen and `DESIGN.md`. Promotional art, not screenshots. Two directions per banner were compared and the chosen one refined. `source-*.png` are the generated originals; rebuild with `python3 tools/brand/export_banners.py <this folder>`.

Checked: size, PNG without alpha, main object against Apple's safe area, look at 100% and at search-result size. Not checked: Preview in App Store Connect.

## Prompts

### Header

Concept:

> Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE image. Then copy the final PNG to <output file> and reply with only that path and its pixel size. Do not modify any other file. Attached for reference: image 1 is the game's icon, image 2 is a real screen of the game. Match their material world, not their layout.
> 
> Product: a calm mancala game for adults by the sea. World: a hand-carved driftwood mancala board (#C9A77C, sandy wells #E7D3AE) with two rows of six round pits and one long store at each end, polished translucent sea-glass stones in aqua, pale green, lilac and honey, shallow clear tide water and wet sand in deep teal (#1D5C63, #14454B), low golden morning sun (#F2C66D) shining through the glass and throwing coloured caustics. Style: photographic luxury still life, macro lens, water droplets, real wood grain.
> Picture: Close along the curve of the board: a line of sea-glass stones drops one by one into neighbouring pits from left to right, the centre stone still in the air, glowing with sunlight, throwing an aqua caustic on the wood. Shallow sea water glitters softly behind.
> Format: a very wide 21:9 landscape picture (the final crop is 3840x1646). Keep every important object inside the middle: 30% to 70% of the width and 32% to 68% of the height; let quiet background fill the rest.
> Quality: one clear idea, one focal point, the level of an Apple keynote hero or a luxury campaign; deep rich shadows with detail, elegant and quiet, never a generic stock template.
> Hard rules: no words, letters, numbers, logos, watermark, hands, phones frames or app interface around the picture. No transparency. Full bleed, no border. Highest resolution the tool offers.

Edit of the previous picture:

> Keep the driftwood board, sea, morning light and the glowing aqua stone hanging above a pit with its caustic. Correct the board: exactly two rows of exactly six round pits, and one long store at each end. The hanging stone is in the exact centre of the picture and lies between 32% and 55% of the height, with its pit right below it. Pull the camera back a little so that both end stores are fully visible with calm water around. Remove the loose root shape at the lower left.

### Search

Concept:

> Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE image. Then copy the final PNG to <output file> and reply with only that path and its pixel size. Do not modify any other file. Attached for reference: image 1 is the game's icon, image 2 is a real screen of the game. Match their material world, not their layout.
> 
> Product: a calm mancala game for adults by the sea. World: a hand-carved driftwood mancala board (#C9A77C, sandy wells #E7D3AE) with two rows of six round pits and one long store at each end, polished translucent sea-glass stones in aqua, pale green, lilac and honey, shallow clear tide water and wet sand in deep teal (#1D5C63, #14454B), low golden morning sun (#F2C66D) shining through the glass and throwing coloured caustics. Style: photographic luxury still life, macro lens, water droplets, real wood grain.
> Picture: The whole mancala board from 45 degrees above, cropped a little by the frame, two clear rows of six pits filled with colourful sea-glass stones and a long store at each end; in the centre one stone hangs above a pit, glowing in the sun. Wet sand and shallow teal water around. It must read at once as mancala.
> Format: a 3:2 landscape picture (the final crop is 1920x1280). Keep every important object inside 22% to 78% of the width and 30% to 70% of the height; the picture must be clear at 300 pixels wide.
> Quality: one clear idea, one focal point, the level of an Apple keynote hero or a luxury campaign; deep rich shadows with detail, elegant and quiet, never a generic stock template.
> Hard rules: no words, letters, numbers, logos, watermark, hands, phones frames or app interface around the picture. No transparency. Full bleed, no border. Highest resolution the tool offers.

Edit of the previous picture:

> Keep the board, stones, sea and light. Exactly two rows of exactly six round pits and one store at each end. Pull the camera back so that the board lies between 17% and 83% of the width and the board and the hanging stone lie between 28% and 72% of the height. The hanging stone is a little larger and brighter, close above the centre of the board.
