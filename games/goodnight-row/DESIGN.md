# Goodnight Row — design brief

Store name **Goodnight Row: Lights Out**; bundle and package `com.streamentry.goodnightrow`; version 1.0.0, build 1. Idea IR-574 (Lights-Out grid toggle), rank 61 of the queue. **Demand not validated. Age fit not validated.**

Skills: none of the packaged game skills was loaded for this build; the repo's briefs and the shared gates were used.

## Brief
- **Player and job.** An adult of 40 or older who knew the handheld game with the lit buttons, wants a few minutes of it on a phone, and wants to know whether a board was done well, without an advertisement or a paywall after ten boards.
- **Search phrase.** "lights out puzzle" (US, en-US); second "lights out". Search volume: unknown.
- **Desk screen, Apple US, 2027-01-01** (Apple's search API and public review feed; nothing installed or played). For "lights out puzzle", eight of the first nine results are this game and none has more than two ratings. For "lights out", the first result has 38. So much is made for this phrase and little of it is found, which may also mean that few people look for it.

| Rival | Ratings, average | What its listing says |
|---|---|---|
| [Lights Off](https://apps.apple.com/us/app/id292025150) (2.1.3), the oldest | 38 at 4.5 | the 5 by 5 classic with drawn art; English only |
| [Lights Out - Game](https://apps.apple.com/us/app/id1538050760) (2.0.0) | 7 at 4.1 | 75 levels on 5 by 5, colour schemes, music, no ads |
| [Lights Out Puzzle - Lumio](https://apps.apple.com/us/app/id6782527330) (1.2.0) | 0 | "hundreds" of levels, 5 by 5 to 7 by 7, always solvable, a par to chase, neon themes, offline, 9 languages |
| [Cross Flip: Lights Out Puzzle](https://apps.apple.com/us/app/id6779049943) (1.0.9) | 0 | 4 by 4 to 7 by 7, hints, black and white |
| [Grid Nite: Lights Out Puzzle](https://apps.apple.com/us/app/id6749193485) (2.7) | 1 at 5 | 5 by 5, levels open one after another, a filled moon for the fewest moves |

All free. Grossing rank and downloads: unknown. Prices inside the apps: not checked.

- **What comes back in the low reviews.** Only Lights Off has public reviews (40 read, 2009 to 2023, 12 with one to three stars). They repeat: taps that land on the wrong button or are not taken (5, 2018 to 2019), ten levels and then a paid version (1, 2023), no hint (1), the levels run out (2). **The sample is one app and mostly old; no recurring complaint about today's rivals was observed.**
- **Four rivals the brief missed, found by the independent review after the game was built** (listings read 2027-01-01):

| Rival | Ratings | What its listing says |
|---|---|---|
| [Lights Out Infinity](https://apps.apple.com/us/app/id6760618232) (2.0.0) | 0 | a minimum proven by a solver on every level, a hint that "always lies on an optimal path", 300 levels (150 on hexagons), grids up to 10 by 10, a daily board, 7 languages |
| [Lights Out Arcade](https://apps.apple.com/us/app/id6757397199) (1.0.9) | 1 at 5 | 5 by 5, hints "powered by mathematical algorithms", a timer, 44 languages |
| [Dusk Grid](https://apps.apple.com/us/app/id6826827881) (1.0) | 0 | a twilight look, 90 levels, a par, undo and hints without limit |
| [Lumen](https://apps.apple.com/us/app/id6840055241) (1.0.1) | 0 | hundreds of levels, a minimum for every board, a daily puzzle |

- **Against the strongest rival.** Since 2027-01-02 one thing is plainly ours and can be seen in a listing: a second independent review read the nine US listings with their pictures and found none that shows progress as a scene, building-shaped boards or architecture (nearest: Lights Off's list with small pictures of its boards, Lights Out Infinity's hexagons). Whether players prefer it is not known. Three advantages written down before building are in a rival's listing already: the exact fewest presses (Lights Out Infinity, Lumen), a hint from a shortest way (Lights Out Infinity), and many languages (Lights Out Arcade lists 44; ours are 36 machine drafts). Lights Out Infinity is ahead on the number of boards, board sizes, hexagons, a daily board and an iPad layout.
- **What is left as our own, by the nine listings (hypothesis, untested).** (1) **The street** (added 2027-01-02, the answer to the review's main point): the list of boards is the street itself, thirty houses standing side by side with every window lit or dark as the player left it, so progress is a street going to sleep; and each of the six streets is built its own way. (1b) Houses instead of squares: 178 different fronts on 52 rooflines (163 when a mirrored front counts as the same); every rival shows a full grid or a hexagon grid. (2) A flower pot on every window that was pressed, so the player sees the one thing that matters in this puzzle: which windows are pressed. (3) The hint points at a press of the player's own when a shortest way takes it back, and pressing that window then takes the press and its count back. (4) All 180 houses open, no ads or purchases, Larger text, high contrast and reduced motion.
- **Where we trail or only draw level.** Everything in the paragraph above; Lumio has a par and "hundreds" of levels; Grid Nite already gives a moon for the fewest moves, which we did not know when we chose ours. 180 houses, the largest 6 by 7. No themes, no music, no daily board, phone layout only. No ratings, installs or player evidence of any kind.
- **Stop condition.** Fewer than 30 first downloads 30 days after going live on a store: do not expand it.
- **Standalone or suite.** No other game of ours switches neighbours. Akari Evening places lamps under number clues; Kuromasu Windows is about sight lines (closest in name, different in play). It shares the kits (display, feedback, telemetry, review, languages) with our other games. Its screens, pages, board and list of boards were written for it and are laid out differently from the three games before it (Wake the Cat, Half Turn, Still House): see Layout. **Measured again on 2027-01-02** by a second reviewer with another method (non-blank, non-comment script lines, kit and foundry code left out): 58 % identical to Half Turn, Still House and Wake the Cat, 63 % before the street was added; `facade.gd` 5 %, `house_thumb.gd` 11 %, `street_page.gd` 16 %, but `pages.gd`, `save.gd` and `main.gd` 58 to 74 %. The two methods cannot be compared. **Measured by the first review:** 44 % of this game's own script lines are identical to each of those three games (Still House against Half Turn: 67 %), most of it in the language, saving, pages and main files; the board, rules, list and words are 12 to 17 %. Its judgement: from the play screen, the list of houses and the icon it is probably not read as the same template, but the menu, the help page and the listing still show the shared plan. A 4.3(a) rejection remains possible.
- **Passed over in the queue on 2027-01-01** (entries up to rank 57: see the earlier games' briefs): 58 Bowling (how a throw feels cannot be judged without a phone), 59 Sokoban (built: Pumpkin Cellar), 60 French Tarot (needs 78 drawn cards, which this PC cannot make), 62 to 64 and 66 built or in review, 65 Truco (needs a Spanish deck).

## Design thesis
**A street at bedtime.** Every rival shows glowing tiles on black. This is a row of houses with somebody still up in each, and the player is the one who walks along and says goodnight.

**Signature moment:** the last shutter closes and the moon comes out over the roof.

**Unconventional choice:** the board is not a square. Where a wall, a door or the sky is, a press has fewer neighbours, and the same pattern of lights needs a different answer.

**Six ways of building** (`scripts/facade.gd`, colours in `scripts/palette.gd`): Cottage Lane thatch and timber; Mill Street brick and saw-tooth roofs; Chapel Row stone and steep gables; Market Street ochre plaster, mansards and a striped awning; Harbour Road painted boards, every house its own colour; Station Road brick with pale bands, battlements and a clock. The play screen and the street use the same painter. Walls stay dark enough for a lit window (3:1) in both looks. The rules never read any of this.

**Recognisable with name and colour hidden:** one house front with a roof and chimney filling the screen, windows with shutters or curtains, flower pots on some sills, an enamel street sign in the corner.

## Rules as built
- A press switches the window and the windows directly above, below, left and right of it, where there is one.
- The house is done when every window is dark.
- Pressing a window twice changes nothing and the order of presses never matters, so a state of play is the set of windows pressed an odd number of times. The pots show exactly that set.
- Presses are counted, every one. Undo takes a press and its count back. "Start again" puts the house back as it first stood and can itself be undone.
- Done three ways: in the fewest presses (a moon), with more presses, or with a window pressed by the hint.

## Houses
180, thirty in each of six streets: Cottage Lane (3 by 3), Mill Street (4 by 4), Chapel Row (4 by 5), Market Street (5 by 5), Harbour Road (5 by 6), Station Road (6 by 7). `tools/make_houses.py` draws an outline (flat, gable, a tower left or right, two towers, steps), perhaps a door in the bottom row and one or two bricked-up windows (a front comes back in a street only when new ones have run out: 28 in Cottage Lane, 30 in every other street), then presses a chosen number of windows of the dark house. The fewest presses are found exactly: one answer by elimination, then every other answer (they differ by the null space, at most 4,096 of them) is compared. A start is kept when its fewest presses equal the number wanted, which rises along each street (1 to 5 in the first, 6 to 16 in the last). The first house is one press in the middle.
`tests/test_lights.gd` finds the fewest presses of every house again with the game's own solver and, for the small ones, by trying every set of windows.

## The hint
Works out a shortest set of presses from the lights as they are now. If a window the player pressed is in it, that window is named first ("A shortest way from here takes this press back"); otherwise the first window of the set in reading order, with the number of presses still needed. While the hint points at a pressed window, pressing it takes that press and its count back, as Undo would, so following the advice never costs the moon. Asked again, the hint presses the window itself, and the house then counts as done with help unless that is undone. The review measured that after one needless press the hint points back at it in 92 % of cases; in the others a shortest way from there keeps the press. A player who lets the hint show every window and presses each one alone is counted as having done it alone: the moon says "in the fewest presses", not "without help". Free, no limit. The reason cannot be seen on the board, so the "?" page says what the hint does ("Why this window?") and the sentence claims only what is true: the window belongs to a shortest way.

## First 30 seconds
Straight into Cottage Lane 1: five windows lit in a cross. "Press a window. It switches, and so do the windows right next to it." A frame shows the middle window (only here, only before the first press, only for somebody who has not finished a house). One press, every shutter closes, the moon comes out. Three more houses of one press each, then two presses.

## Layout (320x568 to 430x932)
The whole screen is the street. Top: the street sign with street and number (it opens the row), "?" and the menu as a round sign. The house stands on the pavement and gets all the room that is left. On the pavement: one sentence (two lines reserved) and three drawn buttons in the middle: undo, hint (a lantern), start again (a bar and two arrowheads, so that it is not read as redo); when the house sleeps, start again and a wide "Next house". Nothing scrolls. Windows are 44 points or more on a phone 320 points wide.
Menu, help and the row are full pages with their name and a close cross at the top, not cards over the board. The row shows each street as terraces of five houses (six where there is room) on one pavement: every house with its own outline and colours, each window as it stands now, dark when asleep, a moon over the roof when done in the fewest presses, a double frame round the open one.

## Visual system
- **Early evening:** sky `#5C7DB8` to `#F6C9A0`, brick `#B4624A`, roof `#4A2C3A`, pavement `#F4E8D6`, ink `#1D2140`, main button `#1E2C66` with white.
- **Midnight:** sky `#090D28` to `#232A5C`, wall `#463D6E`, roof `#5B4F8A`, pavement `#161A35`, ink `#F6EEDC`, main button `#F2C24F` with `#1A1630`.
- Walls, roofs, trim and doors: one set per street and look (`DAY_STREETS`, `DUSK_STREETS`); the brick above is Mill Street's.
- Lit window `#FFD76A` with a cross bar, orange curtains and a glow; dark window with five slats. The two differ in shape, so the state is never colour alone.
- Type: Piazzolla 800 for names and headings, Manrope 500 and 750 for everything else (both SIL OFL). No other game of ours pairs these two.
- Words stand only on the pavement, the sign, buttons and pages, never on the sky.

## Motion and sound
A window changes in 0.16 s; the moon rises in 0.7 s; a page fades in 0.14 s. With Reduce motion everything changes at once. Sounds are the shared kit's six (CC0): tap, place, page, solve. No music.

## Copy voice
A night porter who has seen this street every night: short, dry, kind. "Goodnight. Nobody could do it in fewer presses."

## Nudges
Two kinds, each with 20 lines in that voice: a house left with its lights on ("Mill Street 7 still has a light on. Somebody is reading."), and the next house after one was done. What is unusual: the line is about the people in the house, never about the player. **Not shipped:** this build has no native bridge for local notifications, so nothing is asked and nothing is sent; the lines were written by the agent that built the game and no person has read them.

## Review request
After a house is done and the player taps "Next house", through the shared review gate (three completions on three days, once per version, 120 days apart).

## Screenshot story
1. A tall harbour house half asleep, pots on the sills. 2. Harbour Road, the whole street. 3. The moon over a sleeping house. 4. The hint's frame and its sentence. 5. A large house at midnight. 6. Market Street. 7. Larger text.

## Known limits
- Nobody has played it. How hard the later streets feel is not known; the fewest presses are only a guess at difficulty.
- The hint's reason cannot be checked by looking. It is stated, not shown.
- The moon stands over the right-hand edge of the house, above the roof; 22 points of sky are kept for it, and on the shortest screen with Larger text it is 16 points across.
- Undo goes back 300 steps and forgets them when the house or the app is left. A sleeping house cannot be undone, only started again.
- The "?" page says what the hint does; it gives no deduction a player could check, because this puzzle has none that is simple. The repo's rule asks for one.
- The menu, the help page and the order of the store text follow the same plan as our other games (settings, look, language, backup, links; steps, key, why). A reviewer who opens those pages in several of our games will see it.
- A moon for the fewest presses is not ours alone: Grid Nite gives one too.
- Station Road's thirty houses look much alike in the street on a phone.
- 14 houses of the 180 need two presses or fewer.
- In the street the windows of the largest houses are about 9 points wide: a picture of where things stand, not a board to play on.
- The kit's own sentences about sound and vibration speak of "mistakes and solved boards"; this game has neither word.
- The switch for anonymous usage statistics appears only in builds with the statistics configuration; it was not seen on this PC.
- The store pictures and the icon are drawn by the game's own code and are not yet at the owner's bar; both App Store banners are missing.
- iPhone and Android phone layout; on a tablet the house is only larger.
