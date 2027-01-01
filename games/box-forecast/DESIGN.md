# Box Forecast: design

Store name **Box Forecast: Shut the Box**; bundle and package `com.streamentry.boxforecast`; version 1.0.0, build 1. Idea IR-204, rank 5 of the queue. **Demand not validated. Age fit not validated.** The prototype of 2026-12-03 (24 forecasts, no dice) was never in a store; this version replaces it.

**Promise.** Three quiet minutes with two dice, and an honest answer at the end: was it you, or was it the dice?

## Why this game
- **Player and job.** An adult of 40 or older who knows Shut the Box from a pub, a holiday or a shelf, and wants a box in between, offline, without coins or advertisements.
- **Search phrase.** "shut the box" (US, en-US); second "shut the box offline". Search volume: unknown.
- **Desk screen, Apple US, 2027-01-01** (Apple's search API; nothing installed or played). First ten for "shut the box": [Close The Box](https://apps.apple.com/us/app/id493056500) 4,163 ratings at 4.73; [Shut the Box: Classic Dice](https://apps.apple.com/us/app/id6758047069) 2,240 at 4.83; [Dice Board Game](https://apps.apple.com/us/app/id1634392998) 141 at 4.02; [Shut the Fold](https://apps.apple.com/us/app/id6818948748) 16 at 4.81; [Cheaters Edition](https://apps.apple.com/us/app/id6751623684) 9 at 2.78; five more with 0 to 2. Seven of the ten were updated in December 2026: small names, but not a sleepy place.
- **Low reviews of rivals: not read.** Apple's public review feed returned no entries for six of them that day. No complaint is claimed.
- **Our intended advantage (hypothesis, untested).** (1) The exact forecast after every roll, shown as weather. (2) The split of every result into dice and choices, with the roll that cost the most. (3) Dice that are fixed beforehand and can be played again, also by the harbour master. (4) 150 boxes with known rolls, which are logic without chance.
- **Where we lag.** Ratings, installs, years; no online play, no tournaments, one look by day and one by night, no iPad build. First 30 seconds, notifications and feel against a rival: not compared, nothing was installed.
- **Standalone or suite.** Farkle Table and Yatzy Veranda fill score sheets with five or six dice; This Big is about bluffing. Nobody looking for Shut the Box finds it in them. Menu, languages, saving and statistics share code with our other games, so a 4.3(a) rejection is possible.
- **Stop.** Fewer than 50 first downloads 60 days after going live: do not expand it. A 4.3 or 4.2 rejection goes to the owner.

## Rules
- Plates 1 to 9 (or 10, or 12) stand. Two dice; put down standing plates with exactly that total.
- One die may be taken when every plate from 7 up is down.
- Nothing fits: the box is over and the numbers still standing are counted. Fewest is best, none is "shut".
- Choices can be changed until the next roll. A roll cannot be taken back. With known rolls there is Undo.
- Two people: five boxes each, in turn, fewest points win.

`scripts/rules.gd` holds the arithmetic, `box.gd` a box as a list of turns, `dice.gd` the dice: throw number i of a seed is always the same pair, whatever was put down.

**Forecast.** The expected points left when every choice from here on minimises it. Fresh box: 11.0 (1–9), 16.6 (1–10), 35.1 (1–12); it shuts 9.7, 5.3 and 0.5 times in 100. Checked against a second program written with lists instead of masks, and against 3,000 played boxes.

**You or the dice.** left = forecast at the start + dice + choices. A choice costs the difference between the best forecast at that moment and the one chosen (number of dice and plates); everything else is the dice. The sum is exact, and `tests/test_box.gd` checks it on 2,600 boxes.

**Harbour master.** Plays the same dice with the best way each time; he does not know what comes.

## Known rolls
150 boxes in five parts (Light Airs, Sea Breeze, Fresh Wind, Near Gale, Storm Force), all open. `tools/boards/make_boards.py` makes them, `check_boards.py` solves them again with another method. Order: the chance that random play shuts the box, from 75 % down to 0.02 %.

## Look
A vermilion box on a pale harbour morning; cream enamel plates with navy figures, like house numbers on a quay; brass hinges. **The one unusual thing is the lid:** its painted sky is the forecast. Clear at 0, clouds at a fresh box, rain and a tossed boat when it goes badly, flags when the box is shut. The same forecast stands on the dial as a number, and the needle has a scale that grows thicker, so no meaning hangs on colour.

| Token | Day | Night | Use |
| --- | --- | --- | --- |
| table | `#CDE5E0` | `#0F1C2E` | the page |
| ink | `#12283F` | `#FFF3DC` | words, numbers |
| ground, panel | `#FFF8E8`, `#FFFDF6` | `#1B2D45`, `#243A56` | sheets, buttons |
| main | `#14466B` | `#FFC33D` | the one button that goes on |
| box, well | `#CF3A24`, `#4B1610` | `#B5352A`, `#260A08` | the box |
| glow | `#FFC21F` | `#FFC33D` | chosen, hint |

Text is at least 4.5:1, numbers on plates too, also on plates that do not help now (`test_looks.gd`, `test_contrast.gd`).

**Type.** Bitter (850, titles and numbers) with Sofia Sans (500 and 750, words). Both SIL OFL. Greek titles use Sofia Sans, Chinese the cut Noto Sans SC/TC.

**Plates and dice** are modelled and rendered by `dev/render_art.gd` into two sheets (300 KB). The sky is `shaders/sky.gdshader`, painted live at two thirds of the screen's resolution, 20 times a second, and not behind a sheet. No outside art.

## Play screen
Name and what is played; all games, "?", Menu. The box: sky with dial, two rails of plates, the well. One sentence. Hint, (Undo with known rolls), (One die or Look back), the big button. At most 30 words in view (`test_help_sheet.gd`). Plates that can join the choice stay bright; a chosen plate is yellow, raised and ticked; a plate that does not help says so.

**Hint.** First how many ways there are, then the best one with its forecast and the next best, then it chooses; the player rolls. Free, never counted against a live box.

## Motion and sound
Plates fall in 0.24 s, dice tumble 0.62 s, the sky turns 1.1 s, flags 0.9 s. The state is right at once and pictures follow. Reduce motion: everything stands at once, the sea too. Sounds: the kit's six CC0 clips.

## Voice
A calm, dry harbour voice. "Nothing makes 7." "The box is shut. Not one plate is left." No praise, no pressure, no gambling words.

## Nudges
Written, **not shipped**: the build has no notification bridge, and no person has read the lines. Concept: the box is an unattended harbour, and small things happen there while you are away. An open box names how many plates stand.

## Icon and store pictures
Icon: the open box with 7, 8, 9 and two dice. Banners: one painting from storm to sun with the box on the pier. Pictures: lead (4 + 8 = 12), shut, storm, you or the dice, hint, known rolls, two people, night.

## Statistics
Only the factory kit's coarse events. Nothing about dice, choices or results.

## Not doing
Bets, coins, streaks, daily pressure, online play, dice that help a losing player.
