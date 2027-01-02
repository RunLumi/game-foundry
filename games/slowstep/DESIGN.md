# Slowstep design (1.1.0)

**In one sentence:** you walk slowly, or tap slowly, and every step uncovers a part of an ink painting. For adults aged 40+ who like a quiet, finite thing to do. Age fit and demand are not validated. No health, stress or wellbeing claims.

**Promise:** a beat, a picture, a seal. Nothing to win and nothing to lose.

## The walk
- A walk has 20, 40 or 80 steps, one picture and one of four routes across the sheet (`scripts/route.gd`). Both follow from the walk number; 24 walks in a row show 24 pictures.
- **Clear:** the step falls inside the band of the pace and close to the last interval. **Pale:** later than that. **Blot:** sooner than that.

| Pace | Clear between | May differ from the last step by |
| --- | --- | --- |
| Everyday | 0.4 and 1.3 s | 0.25 s |
| Slow (default) | 1.2 and 2.5 s | 0.4 s |
| Very slow | 1.2 and 3.6 s | 0.4 s |

- **One slip, one mark:** after a pale step or a blot the beat starts again (rule set 2). Walks of 1.0 keep rule set 1 and replay to the same steps.
- **The circle** round the button closes at the first clear moment and turns pale after the last one. It is drawn from `Rules.window`, the same numbers that judge the step.
- A call, another app or an opened page pauses the walk. Step back lifts the last step off. After the last step the button rests for 1.6 s, so that a foot still in the beat does not start the next walk.
- A prompt ("Notice something blue.") after every five clear steps, for six seconds.

Loop: wait for the circle → step → ink, note → next step → seal → Gallery → next walk.

## Look
- **Reference:** East Asian ink painting on handmade paper lying on a lichen-green table. One accent colour in each painting; vermilion belongs to the seal alone.
- **Unusual choice:** the reward is not added at the end, it is uncovered by keeping the beat, and mistakes stay visible as ink.
- **Paintings:** 24, made with Codex's image generation for this game (`store/assets/slowstep/concepts/PROMPTS.md`), toned to one paper colour (`dev/make_art.py`). `shaders/ink.gdshader` draws clear, pale and run ink from the same picture.
- **Type:** Zen Antique for titles, names and the seal; Figtree for everything else. Fira Sans, Noto Sans SC/TC and device fonts cover other scripts. All bundled fonts SIL OFL.

| Token | Hex | On | Contrast |
| --- | --- | --- | --- |
| Table | `#DFE3C8` | | |
| Sheet | `#F1ECDB` | | |
| Ink | `#22262A` | table | over 11:1 |
| Ink, second lines | `#4A5147` | table | over 6:1 |
| Cream on the Step button | `#F6F3E4` | `#3D5232` | over 7:1 |
| Seal number | `#F1ECDB` | `#A8321F` | over 5:1 |

`tests/test_contrast.gd` holds the limits (4.5:1, and 7:1 with High contrast).

## Motion and sound
| Event | Motion | Reduce motion | Sound | Vibration |
| --- | --- | --- | --- | --- |
| Clear step | ink spreads from the foot, 0.9 s | at once | next note of the tune | light |
| Pale step | same, pale | at once | the note an octave lower, soft | very light |
| Blot | same, with a drop | at once | wet thud | short |
| Last step | the seal settles from 1.35 to 1.0 in 0.3 s | at once | low bell | longer |
| Circle | closes round the button | shown only closed or not | | |

The tune has five notes to the octave and belongs to the picture (`scripts/sound.gd`). Sounds: own work, `dev/make_sounds.py`.

## Page
Title, four signs (step back, Gallery, help, menu), sheet, one line, Step button, and below it either three lengths or one status line. Step never moves during a walk. Landscape puts the sheet on the left. No rules on the page: they are behind "?", with the same signs and marks drawn. At most 12 words on the page while playing, buttons aside.

**Voice:** short, dry, kind. Says what happened to the ink, never what the player did wrong.

## Saving
`user://slowstep_save.json`, version 2 as before; 1.1.0 added `found`, `rules` in each walk and new settings. The last 60 walks are kept as event logs and painted again when shown. Pictures found stay found. Backup by copy and paste (`SLOWSTEP1:`).

## Return
24 pictures, no streak, no reminder (the kit cannot send any yet). The store's review sheet may appear after three finished walks on three days, three seconds after a seal.

## Events
Only the anonymous usage statistics of the kit: app opens, sessions, active days. Nothing about walks.

## Not doing
Step counters and sensors, maps, scores, ranking, daily duties, advice about health.
