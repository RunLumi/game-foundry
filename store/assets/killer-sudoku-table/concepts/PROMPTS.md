# Killer Sudoku Table 1.2.0 concept art: prompts (Codex built-in image generation, 2027-01-01)

Rules for all: no words, no letters, no numerals, no faces, no hands, no logo, no phone, no watermark. Original composition.
World for all: marquetry, the craft of inlaid wood. A square tabletop made of pieces of real veneer in honey maple, golden ash, rosy cherry, amber pear and light walnut. The pieces are L, T, S and bar shapes made of small squares, cut so exactly that only a hair-thin dark seam shows, each with its grain running a different way. Thin brass strips are inlaid between groups of pieces. The bench around it is painted a soft dusty blue. Warm raking window light, fine satin varnish, photographed like an object in a design museum.

## veneers-a
Square texture sheet, exactly five equal vertical bands side by side, each filling the full height, no gap, no border, no shadow, seen perfectly flat from above in even light. Band 1 pale honey maple, band 2 golden ash, band 3 rosy cherry, band 4 amber pear, band 5 light walnut. In every band the wood grain runs straight up and down, fine and quiet, no knots, no cracks, light enough that dark text on it stays easy to read.

## icon-v2
Square app icon, full bleed, no rounded corners. Seen from straight above, very close: a marquetry panel of only five large pieces. Four pieces of warm light veneer (maple, cherry, pear, walnut), each an L or bar shape with its own grain direction, meet round ONE square tile of deep petrol-blue enamel with a polished brass rim, placed in the centre and about 42 percent of the width. The blue tile is completely plain and empty. Thin bright brass strips between the pieces. Bold, simple, readable at 60 pixels.

## header-a
Extra-wide cinematic landscape, about 2.4 to 1, largest size available. A low, close view across the marquetry tabletop in raking morning light: EXACTLY IN THE CENTRE, about 36 percent as tall as the picture, one last L-shaped piece of rosy cherry wood stands tilted, half lowered into its empty place, throwing a soft shadow; brass strips catch the light. The inlaid pattern runs to both sides and falls softly out of focus; behind it a dusty blue workshop wall. Nothing important near the edges.

## search-a
Landscape 3:2, largest size available. From straight above, the whole square tabletop lies in the centre and fills about 60 percent of the picture's height: a grid of nine by nine small squares grouped into about twenty-eight inlaid veneer pieces of two to five squares, two brass strips across and two down divide it into nine equal large squares, a slim dark walnut frame round it. Seven of the pieces are polished and glow a deeper gold. Around it the plain dusty blue bench with three loose veneer pieces and a few curled shavings near the table. Bold shapes that read at thumbnail size.

# What came of it
Codex refused all four on 2027-01-01 ("Your workspace is out of credits"). Nothing here comes from an image model. All pictures are rendered in Godot from a real board of the game (Expert 41) and the game's own veneers: `games/killer-sudoku-table/dev/render_art.gd`.
- `icon-v2.png` (icon), `play.png` (Google Play header, words set by `../v1/make_feature.py`), `../app-store-banners/source-header.png`, `source-search.png`.
- Three rounds: colors too orange, then maple too bright and brass too pale, then the "17" moved clear of the icon's rounded corner.
