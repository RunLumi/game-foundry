# Sixgate: App Store banners and Google Play header

Second version, made on 2026-12-31 under the rule "App Store banners and screenshots must be superb".

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | App Store product page header | 3840 x 1646 |
| `search-3840x2560.png` | App Store search results | 3840 x 2560 |
| `play-header-1024x500.png` | Google Play feature graphic | 1024 x 500 |

**Header:** the game's signature moment at the height of the pawn. The gate stands open, the blue pawn has just stepped onto the path, the die beside it shows six; the other three wait at their own gates far down the wall. **Search results:** the four pawns with their marks (ring, bar, dot, diamond) walk out of the gate behind the die, so the kind of game is clear at 300 pixels. The App Store files have no words, so they work in every language. The Play header sets the name in the game's own fonts; no letter is drawn by the image model.

**Why the first version was replaced:** both pictures looked straight down on a small yard that read as a surprised face, and the header's outer edges were a visible mirror image. Those files are in the git history (commit 366761d07).

The art was generated with the Codex `imagegen` skill (built-in mode). It is promotional art, not a screenshot. Four new directions were compared: header C (eye level, chosen) and D (bird's view: busier, the pawn filled the frame), search C (the whole board as a garden: wrong number of squares, weak when small) and D (four pawns, chosen). The two chosen ones were painted again from further away, two versions each, so that the group lies in Apple's safe area. Header E1 and search E1 were taken; search E2 had a die showing five. All eight pictures, prompts and Codex logs: `$STORE_OUT/sixgate/art/banners-v2/`. `source-*.png` are the generated originals (1914 x 822 and 1536 x 1024). `export.py` enlarges them in two steps, sharpens and adds fine grain. Rebuild with `python3 export.py`.

Checked: size, RGB PNG without alpha, the group inside Apple's safe area (header 1646 x 661 at 1097, 493; search 2168 x 1030 at 836, 765), the die is possible (six on top, two and three at the sides). **Known flaw:** both are enlarged about twice, so brush strokes are a little soft at 100 %.

The app icon is unchanged: `../concepts/icon-v1.png`.

## Prompts

### shared
Style: a hand-painted gouache illustration with visible brush texture and soft cast shadows, warm late-morning sun from the upper left, quiet, elegant, rich in detail, the finish of a prize-winning picture book or board-game box lid. Not a photo, not glossy 3D plastic, not a cartoon, not neon.
World: a miniature Ludo courtyard in a garden. Terracotta-red (#B5462C) plastered garden walls with rounded tops, clipped sage lawn (#A9C189), round box shrubs, white hydrangeas, square pale cream stone tiles (#F6EBD0) with sandy joints (#CDB98E), small wooden garden gates. Pawns are turned, painted wooden game pieces, rounded like a chess pawn with a flat round head; the hero pawn is deep blue (#2A6F97) with ONE cream ring painted on its head. Other pawns: ochre yellow (#D8A21F) with one dark dot, terracotta red with one cream bar, plum (#6C3A78) with one cream diamond. The die is one ivory cube with rounded corners and dark round pips.
Hard rules: no words, letters, numbers, logos, watermark, people, faces, hands, animals, phones or interface. Nothing may resemble a face. The visible faces of the die must be possible on a real die (a six on top, with two and three or similar on the sides). No transparency. Full bleed, no border, no frame, no rounded corners.

### header-c
Very wide 21:9 cinematic picture. LOW camera, almost at the height of the pawn, looking along the garden wall. In the exact middle: a small wooden garden gate stands wide open in the terracotta wall, and the blue pawn has just stepped through it onto the first cream tile of a path; a long soft morning shadow falls from it to the right. The big ivory die lies close beside it on the tiles showing six on top. Gate, pawn and die together fill only the middle 40% of the width and the middle 40% of the height. To the left the sunlit wall with climbing white flowers runs softly out of focus; to the right the tiled path curves away between lawns toward three far-off small gates, with a yellow, a red and a plum pawn tiny in the distance. Deep sense of space, one clear focal point.

### header-d
Very wide 21:9 cinematic picture, seen from a high three-quarter angle like a bird over a miniature garden. In the exact middle stands the blue pawn on a cream stone tile, just outside an open wooden gate, with the ivory die (six on top) next to it, both crisp and largest in the picture and inside the middle 40% of the width and height. Around them the courtyard spreads out to both edges: the crossing tiled paths, lawns with round shrubs, low walls in terracotta, ochre yellow, plum and blue, each with a small gate, morning mist and long shadows softening toward the edges.

### search-c
3:2 picture. The WHOLE Ludo board as a miniature walled garden, seen from a high three-quarter angle, centred, filling the middle 60% of the width: a square courtyard with four square walled lawns in its four corners, one wall blue, one terracotta red, one ochre yellow, one plum, and between them a wide cross of cream stone tiles exactly three tiles wide with a small coloured square in the centre. Each yard has a little wooden gate and round shrubs. The blue yard is nearest to us; its gate is open and a large blue pawn with a cream ring stands on the path in front of it; a red, a yellow and a plum pawn stand on other tiles. A big ivory die showing six on top lies in front. Around the courtyard: quiet lawn and leaf shadow. It must be recognised as a Ludo board at 300 pixels wide.

### search-d
3:2 picture, close three-quarter view. Four large turned wooden pawns (blue in front, then red, yellow, plum) walk one behind the other along a curving path of cream stone tiles out of an open wooden garden gate in a terracotta wall; beside the blue pawn a big ivory die has just come to rest showing six on top. Bold simple shapes, strong shadows, the group fills the middle 55% of the width and the middle 45% of the height, quiet lawn, wall and leaf shadow around it. It must read clearly at 300 pixels wide.

### header-e
Repaint the attached picture with the same scene, light, colours, brushwork and wide 21:9 format. Change only this: the camera is pulled back, so that the open gate, the blue pawn and the ivory die together are smaller and sit in the exact centre: pawn and die stand between 40% and 62% of the width, the top of the pawn's head at 38% of the height and the foot of the pawn and the die at 66% of the height, with clearly more stone path and lawn below them. The blue pawn's round head shows ONE complete cream ring on its front, facing us, like a target ring, not a band around the head. The big blossoms at the left stay smaller and further toward the left edge. The three far gates with the small yellow, red and plum pawn stay visible along the wall at the right, ending before 88% of the width.

### search-e
Repaint the attached picture with the same scene, light, colours, brushwork and 3:2 format. Change only this: the camera is pulled back, so that the whole group of four pawns and the die is smaller and sits in the exact centre: everything from the plum pawn to the die lies between 23% and 77% of the width, and between 29% and 71% of the height. All four pawns stay tall, bold and clearly separate, each with its mark (blue: ring, red: bar, yellow: dot, plum: diamond). The open gate is behind the last pawn. More of the wall, lawn, hydrangeas and curving stone path fills the space around. It must still read clearly at 300 pixels wide.
