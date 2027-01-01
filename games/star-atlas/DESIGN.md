# Star Atlas: design (1.1.0)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Promise

The Queens puzzle on a hand-colored star chart, for adults who like one honest logic puzzle at a time: one queen in every row, column and color, never touching, and never a guess. For adults 40+ (band to test first: 50 to 64, unverified). No timer, no lives, no claims about memory or health.

**Three words:** painted, exact, nocturnal. **Signature moment:** the last queen is placed and night falls: the colors go dark, the borders turn gold, every crown becomes a star, and a line joins them into a constellation. The solved board is the picture on the iPhone icon. Android, where the game was never live before 1.1.0, shows a queen on one painted square (`store/assets/star-atlas/v1/make_play_icon.py`).

**The unusual choice:** the reward is not a prize on top of the board, it is the board itself, seen at night. The row above the board does the same for ten boards: each is a star of a constellation that joins up as boards are done.

## 2. Colors

Tokens in `scripts/palette.gd`, checked in `tests/test_colours.gd`.

| Token | Hex | Use |
| --- | --- | --- |
| `PAGE`, `PAGE_ALT` | `#141C46`, `#26336E` | night page, keys |
| `WASHES` | nine, `#F39A86` to `#F4F4F0` | one for each region; ink on every one is 7:1 or better |
| `INK` | `#10163A` | borders, crosses, outlines of crowns |
| `GOLD`, `CROWN` | `#F5D27A`, `#FFC93F` | board edge, stars, main key; crowns |
| `NIGHT` | `#1C2A5C` | squares of a solved board |
| `CREAM`, `MUTED` | `#FFF6E0`, `#BFC8EA` | text on night |
| `WARN_DEEP` | `#B3122F` | the jagged line between clashing queens |

**Never color alone:** regions have thick dark borders. `scripts/tints.gd` gives each board the washes whose neighbors differ most, measured in Oklab for normal sight and for deuteranopia (nearest neighbors on all 871 boards: 0.059). High contrast engraves a different pattern into each wash. Clashing queens are joined by a jagged line and one sentence. A screen reader calls colors by letters in reading order.

## 3. Type

Playfair Display (titles) with Commissioner (everything else), both SIL OFL. No other game of ours uses this pair. Smallest text 17 px. Chinese comes from cut Noto Sans SC and TC; other scripts from the device.

## 4. The page

One screen from 375x667: name, "?" and menu; "Hard · Board 58"; the row of ten stars; the board; "Queens: 4 of 8"; one line that speaks only when there is something to say; undo, start again, hint. After a solve the hint key gives way to **Next**.

- The board takes the height first. Squares are 44 pt or more up to 8x8 and 39 pt on 9x9 on the narrowest phone (41 on a 390 pt phone). That is under our 44 pt rule for keys: nine squares do not fit otherwise. A wrong tap costs nothing, and only Expert, Sunday's board and no other use 9x9.
- The line under the board never takes more than two rows, so the board never moves. In some languages a long hint shows its first sentence; "?" has the whole reason (`tests/test_long_lines.gd`).
- Sheets (menu, books, a book, languages, "?") come up from below, close with one tap, Escape or Back, and return the focus. Right-to-left languages mirror the page, not the board.

## 5. Playing

A tap goes round: cross, queen, empty. A finger drawn across squares crosses them out; begun on a cross it wipes crosses; queens stay. The board refuses nothing: what breaks a rule is shown and said. Undo takes back every change, a whole stroke and "start again" included, also after a look at another board (until the app is closed). A finished board changes by Undo and "start again" only.

**Cross out for me** (off at first): small crosses show every square a queen rules out. They are drawn, not written, so they vanish with the queen.

**Board 1 teaches while the hands play:** a ring rests on one square ("Tap a square."); the first cross says what it is; each of the next queens brings one rule.

**Hints** (`scripts/logic.gd`, `scripts/hints.gd`): the first press lights the rows, columns or colors the reason is about, rings the squares and gives the reason; the second makes the step. A wrong queen or cross is named first. Five reasons, easiest first:

| Reason | Example |
| --- | --- |
| single | This row has only one square left for its queen. |
| inside | This color only has room in this row. The rest of the row is out. |
| cut | A queen here would leave this column without a square. |
| pair | Two colors fill these two rows. The rest of these rows is out. |
| triple | the same with three |

**Books:** five of 100 boards, all open. Easy needs at most "inside", Medium "cut", Hard "pair", Expert "pair" or "triple" at least twice. Mixed holds the hundred boards of 1.0, from 5x5 to 8x8.

**Today's board** (`scripts/boards.gd`, `day_index`): 371 boards of their own, so none is met in a book: easy on Monday and Tuesday, medium, hard, expert on Sunday; one comes back after 53 weeks. The streak forgives one missed day.

**Review request:** after a solved, saved board, two quiet seconds, no sheet open; limits in `scripts/foundry/review_gate.gd`.

## 6. Motion

| What | Time | Reduce motion |
| --- | --- | --- |
| crown or cross grows, slightly past its size, and rests | 200 ms | at once |
| pointer of board 1 breathes | slow, until the first queen | still ring |
| night falls, crowns become stars | 700 ms | at once |
| the line runs from star to star | 90 ms each | at once |
| board slides in from the side | 280 ms | none |

Nothing flashes. The game never waits for an animation.

## Sound and haptics

- **Voice:** glass family, CC0 clips from Kenney's sound library (kenney.nl), filtered and levelled by `tools/store_catalog/sfx.py`; exact clips in `assets/sfx/sources.json`. Mid-range only, soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.

| Event | Sound | Vibration |
|---|---|---|
| tap, cross, a square of a stroke | light glass tick | 8 ms, light |
| queen | small glass ting | 14 ms |
| a queen that clashes | soft low cue, never a buzzer | two 22 ms pulses |
| solved | confirmation with a glass shimmer | three pulses, the last strongest |
| next / previous board | quiet sweep | none |

- **Control:** separate **Sound** and **Vibration** switches in the menu, saved on the device. Both default on. The game is fully playable muted.

## Core loop

read the colors → rule squares out until a queen has one place left → tap → the board answers → night → Next, another book, or today's board.

## Level plan

One hundred authored boards, read from `scripts/level_factory.gd` (round N = 100, see `tools/levelgen/star-atlas.py`). The only rules are one star per row, column and region, and no touching, and they never change. Each board has exactly one solution (checked by `tests/test_levels.gd`).

| Boards | Size | Smallest region (cells) | Largest region (cells) | What is new |
| --- | --- | --- | --- | --- |
| 1–18 | 5×5 | 2 | 9 | Board 1 is the bare board (no idea beyond its size). Two originals (North Lights, Driftwood) sit in this band. |
| 19–50 | 6×6 | 2 | 11 | 6×6 first appears at board 19. |
| 51–80 | 7×7 | 3 | 19 | 7×7 first appears at board 51; no 2-square regions from here. |
| 81–100 | 8×8 | 3 | 25 | 8×8 first appears at board 81 (the largest board). A 9×9 board is not used: 9 cells a side in the 378 pt board width gives cells of at most 42 pt even with no gaps, below the 44 pt touch target. |

**Ideas.** An idea is a board size or a shape a region has. `ideas_in()` in `scripts/level_plan.gd` reads each board's ideas from its data alone (the generator's `ideas()` mirrors it). `IDEA_NAMES` gives the plain description of each tag.

| Board | Idea arrives | Plain description |
| --- | --- | --- |
| 1 | size5 | the 5×5 board, the core rule alone |
| 2 | tiny | a region of two squares |
| 10 | edge | a region lying only along the outer border |
| 19 | size6 | the 6×6 board |
| 29 | bar | a straight region of three or more squares in one row or column |
| 40 | l_shape | an L-shaped region of three squares |
| 51 | size7 | the 7×7 board |
| 60 | inland | a region that does not touch the border |
| 70 | large | a region of at least twice the board's side in squares |
| 81 | size8 | the 8×8 board |
| 90 | t_shape | a T-shaped region of four squares |

- **Rules checked by `tests/test_level_plan.gd`:** board 1 has the fewest ideas; each board adds at most one idea not seen before; the gap between arrivals is at most 12 (largest gap here: 11, boards 29 to 40, 40 to 51, 70 to 81); the last arrival (board 90) is at or after board 88; every idea has a name. The test also checks that the two boards after each arrival use that idea again.
- **Introduce → test → combine:** each idea arrives on an easy board of its band, the next two boards use it again (test), and from board 10 on, 85 boards combine two or more of the non-size ideas.
- **Unused idea:** `block` (a 2×2 region) is named in `IDEA_NAMES` but not in the plan, so no board uses it.
- **Difficulty score:** the number of search nodes a row-by-row solver visits over the whole board (each legal star placement tried, one star per row, column and region, no touching; no early stop). It is a pure function of the board. `tools/levelgen/star-atlas.py` `difficulty()` and `tests/test_breathers.gd` compute the same count. It is measured solver effort, not a played-time measure.
- **Floor:** board 1 is the bare 5×5 board with score 23. Generated boards score at least 23, so board 1 is among the three easiest. The originals (scores 26 and 34) are the only exceptions and are not below 23.
- **Breathers:** boards 9, 18, 27, 36, 45, 54, 63, 72, 81, 90 and 99. Each scores below the mean of the four boards before it and below the board after it. Scores at the breathers: 9 = 23 (before-mean 30.5, after 34), 18 = 23 (34.8, 40), 27 = 37 (58.2, 67), 36 = 36 (82.2, 91), 45 = 35 (108.0, 121), 54 = 63 (114.5, 181), 63 = 64 (223.2, 271), 72 = 24 (352.2, 404), 81 = 91 (520.2, 300), 90 = 57 (626.2, 876), 99 = 76 (1522.5, 2297). `tests/test_breathers.gd` checks board 1 is among the 3 easiest and a breather exists in each window 8–10, 17–19, …, 98–100 (eleven windows).
- **Schedule and order:** `schedule()` in the generator places boards 1 to 100 in one pass: at arrival boards it chooses from boards that add exactly the planned idea, at other boards it uses only ideas already seen, breathers take the easiest eligible board of their band, and the rest follow a difficulty ramp within their band. `verify()` asserts the plan, the breathers and the uniqueness rules, so `--write` fails if any rule breaks.
- **Reorder note:** this changed which board sits at each number, and board 1 is no longer North Lights. Saved progress and badges keyed by board number now point at different boards for anyone who played an earlier build.
- **Names:** 100 names for the 98 generated boards, plus North Lights and Driftwood. All distinct (checked by `verify()` and `tests/test_levels.gd`), 8 to 13 characters, drawn from sky, water and weather words.

The ten boards 16, 36, 46, 50, 53, 69, 88, 91, 94 and 95 were replaced in 1.1.0: they could not be finished without a guess. The new ones keep the size, the plan above and nearly the same search effort (`tools/levelgen/star_atlas_books.py`). Boards 101 to 500 and the boards of the days come from the same tool.
