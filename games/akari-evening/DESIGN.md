# Akari Evening: design (1.1.0)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Promise

A quiet evening walk for adults who like one honest logic puzzle at a time: hang lamps until the whole lane is lit. For adults 40+ (band to test first: 50 to 64, unverified). No timer, no pressure, no claims about memory or health.

**Three words:** lamplit, unhurried, exact. **Signature moment:** a lamp is hung and its light runs out along the lane, square by square, until houses stop it; when a house has all its lamps, its window lights up.

**The unusual choice:** nothing on the board is an abstract cell. Walls are houses, clues are written on them, and "this clue is done" is a lit window. The street above the board is the chapter: ten houses, one for each board.

## 2. Colours

The world of the icon: indigo night, cobalt squares, amber light, a gold lamp. Tokens in `scripts/palette.gd`, checked in `tests/test_colours.gd`.

| Token | Hex | Use |
| --- | --- | --- |
| page / square | five pairs in `HOURS`, first `#160C38` / `#24379C` | night page and dark squares; each chapter of ten boards has its own hour |
| `LIT_NEAR` to `LIT_FAR` | `#E9A23B` to `#A8702C` | lit squares, paler close to the lamp |
| `LAMP`, `FLAME` | `#FFD24A`, `#FFF4C9` | lantern, main key, chosen things |
| `LAMP_SQUARE` | `#4A2A14` | the lamp's own square stays dark so that the globe stands out |
| `HOUSE`, `EDGE` | `#080516`, `#6F63B8` | houses and quiet outlines |
| `WINDOW` | `#FFE08A` | the lit window behind a number |
| `CREAM`, `MUTED`, `INK` | `#FFF3D6`, `#C3BAE6`, `#1A1030` | text on night, second text, text on light |
| `WARN`, `WARN_DEEP` | `#FF9C8A`, `#7A1226` | a house with too many lamps, the jagged line |

**Never colour alone:** lit and dark squares differ strongly in brightness; a finished house has a round window behind its number; too many lamps turn the whole house red with a red roof line; clashing lamps are joined by a jagged line; the hint is a double ring. High contrast draws a cream edge round every square.

## 3. Type

Yeseva One (titles, SIL OFL) with Commissioner (everything else, SIL OFL, figures of one width). No other game of ours uses this pair. Smallest text 17 px. Chinese comes from cut Noto Sans SC and TC; other scripts from the device. Languages whose letters Yeseva One lacks set the title in Commissioner.

## 4. The page

Top to bottom, on one screen from 375x667: name, "?" and menu; "Board 61 · Reading Light"; the street; the board; "Dark squares: 8"; one line that speaks only when there is something to say; undo, start again, hint. After a solve the hint key gives way to **Next**.

- The board takes the height first (squares 44 to 96 pt). What is left on tall phones becomes sky above the street, with a moon that crosses it from board 1 to board 150.
- Sheets (menu, map, languages, "?") come up from below, close with one tap, Escape or Back, and return the focus.
- Right-to-left languages mirror the page and the sheets, not the board, the street or the keys.
- Tablets and landscape: a column of at most 620 pt.

## 5. Playing

A tap goes round: lamp, cross (your note), empty. The board refuses nothing; a rule that is broken is shown and said in one line. Undo takes back every change, including "start again". An unfinished board keeps its lamps when you open another one (`Progress`, `kept`).

**Board 1 teaches while the hands play:** a ring rests on one square ("Tap a dark square to hang a lamp."), the first lamp brings "Its light runs until a house stops it.", the second the meaning of a number, the third the whole rule.

**Hints** (`scripts/logic.gd`, `scripts/hints.gd`): the first press rings the place and gives the reason, the second makes the step. A wrong lamp or cross is named first. Reasons, easiest first: a house needs every side it has left; only one square can still light a dark one; a lamp here would leave a house short; a lamp here would leave a square dark for good; suppose a lamp stood here. "?" repeats the reason. Hints are free and counted only in the solve line.

**Today's board** (`scripts/daily.gd`): the same board for everyone on a date, in a state of its own; it never moves the journey. The streak forgives one missed day. **Badges** at 10, 25, 50, 100 and 150 boards.

**Review request:** after a solved, saved board, two quiet seconds, no sheet open; limits in `scripts/foundry/review_gate.gd`.

## 6. Motion

| What | Time | Reduce motion |
| --- | --- | --- |
| light reaches the next square | 45 ms a square, each fades in over 160 ms | at once |
| lantern grows, slightly past its size, and rests | 220 ms | at once |
| pointer of board 1 breathes | slow, until the first lamp | still ring |
| board slides in from the side | 280 ms | none |
| finished lane: all windows on, a few amber paper pieces | up to 1.1 s | windows only |

Nothing flashes. The game never waits for an animation.

## Sound and haptics

- **Voice:** glass family, CC0 clips from Kenney's sound library (kenney.nl), filtered and levelled by `tools/store_catalog/sfx.py`; exact clips in `assets/sfx/sources.json`. Mid-range only (high-pass 150 Hz, low-pass 6 kHz), soft attack, quiet peaks; the solve is the loudest moment, the tap the quietest.
- **Events** (`main.gd` `_sound_of`, and `scripts/motion.gd` for the solve and the change of board; they play with Reduce motion too):

| Event | Sound | Vibration |
|---|---|---|
| tap | light glass tick | 8 ms, light |
| place | small glass ting | 14 ms |
| a rule is broken | soft low cue, never a buzzer | two 22 ms pulses |
| a house gets its last lamp | glass ting | two short pulses |
| solved | confirmation with a glass shimmer | three pulses, the last strongest |
| next / previous level | quiet sweep | none |

- **Control:** separate **Sound** and **Vibration** switches sit in the menu and are saved on the device (`user://feedback.json`). Both default on. The game is fully playable muted; on iOS the ring/silent switch is respected.

## Core loop

read the lane → decide where a lamp must hang or cannot → tap → the light answers → every square lit and every house content → Next, the map, or today's board.

## Level plan

One hundred and fifty authored boards: 1 to 100 in `scripts/level_factory.gd`, 101 to 150 in `scripts/level_late.gd` (`tools/levelgen/akari_late.py --write`, deterministic). The first hundred come from `tools/levelgen/akari-evening.py --write`. Never edit boards by hand. Each board has exactly one solution, proven by the exhaustive solver in `scripts/rules.gd` (`count_solutions`) and checked in `tests/`. The rules never change: lamps light their row and column until a wall, no two lamps may see each other, and each numbered wall counts its lamps among its open sides.

**Sizes (size bands):** 4×4 for boards 1–18, 5×5 for 19–40, 6×6 for 41–84, 7×7 for 85–150. The size starts are fixed by the breather rule below.

**Ideas (one at a time, L5):** `scripts/level_plan.gd` (`LevelPlan.ideas_in`) computes each board's ideas from the board data: its size, its numbered walls and its reference lamps. Board 1 has none (4×4, clues 1 and 2 only). Every later board adds at most one idea not seen before. Each new idea is used again on the next two boards, then mixed with earlier ideas.

| Board | New idea | What it is | Used again on |
| ---: | --- | --- | --- |
| 2 | corner | a numbered wall in a corner square | 3, 4 |
| 10 | zero | a numbered wall with 0 (no lamp may touch it) | 11, 12 |
| 19 | big5 | the first 5×5 board | 20, 21 |
| 25 | touch | two numbered walls side by side | 26, 27 |
| 31 | three | a numbered wall with 3 lamps around it | 32, 33 |
| 37 | isolated | an open square boxed in by walls or the edge; its lamp is forced | 38, 39 |
| 41 | big6 | the first 6×6 board | 42, 43 |
| 47 | four | a numbered wall with 4 lamps around it | 48, 49 |
| 53 | corridor | a full row or column with no walls | 54, 55 |
| 59 | crowded | ten or more numbered walls | 60, 61 |
| 65 | many | eight or more lamps in the solution | 66, 67 |
| 77 | centre | a numbered wall in the middle 2×2 of a 6×6 or 7×7 board | 78, 79 |
| 85 | big7 | the first 7×7 board | 86, 87 |
| 97 | very_crowded | sixteen or more numbered walls | 98, 99 |
| 102 | blank | a house without a number: any number of lamps may stand beside it | 103, 104 |
| 114 | blank_four | four or more houses without a number | 115, 116 |
| 126 | blank_most | more houses without a number than with one | 127, 128 |
| 138 | blank_five | at most five numbers on the board | 139, 140 |

- **Gaps:** 8, 9, 6, 6, 6, 4, 6, 6, 6, 6, 12, 8, 12, 5, 12, 12, 12. No gap is above 12.
- **Not an idea:** a border wall, since on a 4×4 board every non-corner wall is on the border, and making it an idea would leave the first boards with no legal layout.
- **Supply:** the 4×4 band is small. The sampler finds 2 distinct tag-free boards, 12 with corners only, and about 65 with corners and zeros (counted up to the 8 symmetries). That is why the first idea arrives at board 2 and the second at board 10.
- **Breathers (QA checklist L6):** every ninth board, 9 to 144.
  - Difficulty score (`LevelPlan`, `tests/test_breathers.gd`): open squares + lamps + 2 per idea. Lower is easier. Board 1 scores 16, among the three easiest.
  - A breather scores below the mean of the four boards before it in the same size band, and below the board after it. Breathers and idea-introducing boards take the lowest-scoring candidate of their pool, while the other boards take the highest, so the easy boards form troughs.
  - Scores: 9 (17), 18 (18), 27 (29), 36 (28), 45 (42), 54 (45), 63 (42), 72 (43), 81 (43), 90 (60), 99 (52).
  - The score counts the data; it is not a playtested difficulty. In the 4×4 band it separates boards little (16 to 19), so the breathers at 9 and 18 are the weakest.
- **Without guessing:** `tests/test_logic.gd` solves all 150 boards with the reasons of the hints. The hardest one (suppose a lamp stood here) is needed on some of boards 1 to 100 and on none after.
- **No duplicate boards (L3):** `tests/test_level_symmetry.gd` finds no pair equal under the 8 rotations and reflections, with the wall numbers compared as they are. All 150 keys are distinct.

## Content runway

Estimates only; nobody has been timed. At 3, 5, 8 and 10 minutes for the four sizes, boards 1 to 100 give about 676 minutes and boards 101 to 150 about 500 more: roughly 19 hours, or 78 days at a quarter of an hour a day. New boards: `python3 tools/levelgen/akari-evening.py --fresh SEED --out PATH`, or another range in `akari_late.py`.

## Events

The game sends no gameplay events. The shared first-party statistics count app opens, sessions and active days. Checklist E2, where each event happens in code: first launch `main.gd` `_ready()`; level start `_load_board()`; level solve `_record_solve()`; level quit `open_board()`; hint `_hint()`; daily play `open_daily()`.

## Not in the game

Timer, score, coins, purchases, advertisements, accounts. Return reminders and a backup of the progress are not built, although AGENTS.md asks for both.
