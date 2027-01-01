# Star Atlas concept art: prompts (Codex built-in image generation, 2026-12-31)

Rules for all: no words, no letters, no numerals, no people, no hands, no logo, no border graphics, no phone, no watermark, no compass rose. Original composition.
World for all: an antique star chart made real and photographed. The chart is a board of thick handmade paper squares, each region of squares painted in one flat watercolor wash (coral, sun yellow, mint green, sky blue, lilac), regions separated by raised strips of dark navy. Small crowns of polished gold with three points and pearl tips stand upright on some squares, never two crowns side by side. Around it deep indigo night (#141C46) with fine gold stars joined by thin gold threads into constellations. Real materials, true soft shadows, rich deep colour, quiet, cinematic, premium.

## header-a
Extra-wide cinematic landscape, about 2.4 to 1, largest size available. EXACTLY IN THE CENTRE, about 36 percent as tall as the picture, one gold crown stands on a painted paper square. The painted board spreads out left of it in low warm light and dissolves towards the right into night: there the squares have turned dark navy with thin gold edges, and over them hang gold five-pointed stars joined by one thin gold thread that begins at the crown. Day on the left, night on the right, one continuous board seen from a low three-quarter angle. Nothing important near the edges.

## header-b
Extra-wide cinematic landscape, about 2.4 to 1, largest size available. A calm indigo night sky fills the picture. EXACTLY IN THE CENTRE, about 38 percent as tall as the picture, one large polished gold crown with three points and pearl tips floats like a constellation: a thin gold thread runs from it to gold five-pointed stars on both sides, in one wide gentle zigzag. Below, seen from a low angle, a strip of the painted board in coral, yellow, mint, sky blue and lilac lies like a landscape under the sky and catches the gold light. Nothing important near the edges.

## search-a
Landscape 3:2, largest size available. The attached picture is a layout reference: a real solved board of the game, 5 by 5. Build exactly this arrangement as the paper board: every region with the same shape and colour, every crown on the same square as in the reference, exactly five crowns, nothing added, nothing moved. Seen from straight above at a slight angle, the board centred and about 52 percent as wide as the picture, plain indigo with very few tiny gold stars around. Crowns large and bold, so that they read at thumbnail size.

## play-a
Wide landscape, 1536x1024. The attached picture is a layout reference: a real solved board of the game, 5 by 5. Build exactly this arrangement as the paper board: every region with the same shape and colour, every crown on the same square, exactly five crowns, nothing added, nothing moved. Steep three-quarter view, the whole board stands on the RIGHT half of the picture. The LEFT 45 percent is calm: only indigo night with a few small gold stars joined by one thin gold thread, nothing else, because a title will be set there.

# Second round

## header-c
Extra-wide cinematic landscape, about 2.4 to 1, largest size available. The attached picture is the reference: keep its style, light, materials, crown, painted board and starry indigo sky, but pull the camera back. The crown is now only 30 percent as tall as the picture, and its middle lies exactly in the middle of the picture, both ways: much calm sky above it, as much below it down to the board. The painted board is a lower strip, about 18 percent of the height. A thin gold thread runs from the crown through gold five-pointed stars on both sides, with a star at every bend. On the board only two small crowns, far apart, on squares of different colors. Nothing important near the edges.

header-c came late: its crown still reaches above the safe area and the board has lost its depth, so it is not used. The header is header-b with the crown made smaller and set in the middle by `../app-store-banners/make_header.py`.

# Android icon (Codex built-in image generation, 2027-01-02)

Used: **icon-c**. The full prompts ask for the world above, one crown, no words, full bleed, shapes that read at 48 pixels.

- **icon-a** (reference `../app-store-banners/source-search.png`): one yellow paper square in the centre with the crown on it, 46 percent as wide as the picture; coral, sky blue and lilac neighbours met by dark navy strips. Good, but gold on yellow is soft at 48 pixels.
- **icon-b** (same reference): day and night across a diagonal, two stars on a thread. Too much for a small icon, and the crown stands across borders, which the rules do not allow.
- **icon-c** (reference icon-a): the same picture with the centre square in sky blue and yellow at the upper left.

Export with `../v1/make_play_icon.py`. The iPhone icon (`../v1/icon-1024.png`) is not changed: the owner decides about live icons.
