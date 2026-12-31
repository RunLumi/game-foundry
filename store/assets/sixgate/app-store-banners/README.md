# Sixgate: App Store banners

Made on 2026-12-31 under the rule "App Store banners and screenshots must be superb". **Not uploaded, not submitted**: the app has no App Store record yet.

| File | Placement | Size |
| --- | --- | --- |
| `header-3840x1646.png` | Product page header | 3840 x 1646 |
| `search-1920x1280.png` | Search results | 1920 x 1280 (Apple's smallest allowed size) |

One idea in both: the gate of a yard stands open, a blue pawn with its ring has just stepped onto the path, and the die beside it shows six. That is the game's signature moment (`games/sixgate/DESIGN.md`). The header sets the mood on a lawn in morning light; the search picture is closer, on the paved courtyard, with a second pawn on the path. No words, so both files work in every language.

The art was generated with the Codex `imagegen` skill (built-in mode, `codex exec -i <picture> -- "<prompt>"`), starting from flat layouts drawn by `games/sixgate/art/make_icon.gd` with the game's own painters. It is promotional art, not a screenshot. `source-*.png` are the generated originals (1914 x 822 and 1536 x 1024). `export.py` enlarges and sharpens them and adds fine grain; the header is first set at 90 % with mirrored edges so the whole group lies inside Apple's safe area. Rebuild with `python3 export.py` (needs Pillow and NumPy).

Directions compared: header A (daylight lawn) against header B (the same scene at dusk under a lantern). B was dark and empty at both ends and its group was small; A was chosen and reframed once (camera pulled back). Search: one direction, reframed once so that gate, pawns and die sit in the safe band. All five generated pictures, every prompt and the Codex logs are kept in `$STORE_OUT/sixgate/art/banners/` (`/Volumes/SSD/game-foundry-store/sixgate/art/banners/`).

Checked: size, RGB PNG without alpha, the group inside Apple's safe area (header 1646 x 661 at 1097, 493; search 1084 x 515 at 418, 382 at this size), a look at the safe-area crop at 100 % and at 960 and 300 pixels wide. Known flaws: the header is enlarged twice, so brush texture is soft at 100 %; its outer 5 % is a mirror of the picture and one flower head at the top left repeats. Not checked: Preview in App Store Connect (nothing to show until the images are uploaded and approved), dark mode, iPad crops.

The same run made the app icon: `store/assets/sixgate/concepts/icon-v1.png` (generated from `icon-guide.png`, the code-drawn layout), installed as `games/sixgate/icon.png`.

## Prompts
## Shared text
Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE image, then copy the final PNG to the path named at the end and reply with only that path and its pixel size. Do not modify any other file. The attached picture is a flat layout from the real game; match its objects and colours, not its flatness.

Product: a calm Ludo board game for adults. World: a small walled garden courtyard seen from straight above in warm late-morning sun. A terracotta-red (#B5462C) plastered garden wall with rounded corners encloses a clipped lawn (#A9C189) with round shrubs in its corners and round pale stone beds. In the wall is one small wooden garden gate, standing open. Outside the wall runs a path of square pale cream stone tiles (#F6EBD0) with sandy joints (#CDB98E). On the tile just outside the gate stands one turned wooden pawn seen from above, painted deep blue (#2A6F97) with a cream ring on its head. Beside the path lies one ivory die showing six.
Style: a hand-painted gouache illustration with visible brush texture and soft cast shadows, flat top-down view like a board game box lid, warm, quiet, elegant. Not a photo, not 3D plastic, not a cartoon, not neon.
Hard rules: no words, letters, numbers (the die shows pips only), logos, watermark, people, hands, phones or interface. No transparency. Full bleed, no border, no rounded corners.

## Header A (21:9)
Wide 21:9 picture. The gate, the blue pawn and the die sit in the middle third; the left and right thirds are quiet: wall, lawn and path running off, long morning shadows.

## Header B (21:9)
Wide 21:9 picture seen from straight above at dusk instead: deep violet-grey paving (#2A2431), the wall lit by one warm lantern (#F0B95C) hanging by the gate, the open gate and the blue pawn in the pool of lantern light in the middle third, the die at the edge of the light. Calm and dark at both ends.

## Search (3:2)
3:2 picture. Closer: the open gate, the blue pawn stepping onto its tile and the die fill the middle half, so the game reads at 300 pixels wide. A second pawn, ochre yellow (#D8A21F) with a dark dot on its head, waits two tiles along the path.

## Icon (1:1)
Square 1024x1024 app icon. Keep the layout of the attached picture: the corner of the red wall with the open gate above, the row of tiles, the blue pawn with the cream ring in the centre, the die showing six at the lower left. Generous margins so it reads at 60 px.

## Reframing (second step)

### Header
Change only the framing: same wide 21:9 picture with the camera pulled straight back, so that the whole group (walled yard, gate, blue pawn and die together) is smaller and sits in the exact middle: it spans only from 34% to 66% of the picture's width and from 32% to 66% of its height. The tile path still runs across the whole width, just under the group. More quiet lawn, leaf shadow and flowering shrubs fill the space left and right and above and below. Nothing important near the edges.

### Search
Change only the framing: same 3:2 picture with the camera pulled straight back, so that the open gate, the blue pawn, the yellow pawn and the die together sit in a band across the exact middle of the picture: they lie between 25% and 75% of the width and between 33% and 67% of the height. The walled yard may reach a little above that band. More paving, leaf shadow and flowering shrubs fill the rest. Nothing important near the edges. It must still read clearly at 300 pixels wide: keep the blue pawn and the die bold.
