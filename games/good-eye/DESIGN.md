# Good Eye: DESIGN.md (1.1.0)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Status: tests pass, not played by anyone in the audience. **Demand not validated. Age fit not validated.**

## 1. Promise
One question: how close to half can you cut this paper by eye? A quiet, exact moment: you draw a line, adjust it until it looks right, cut, and the paper itself shows how good your eye was. For adults 40+ (first band to test: 50 to 64, unverified). No brain training claim, no grade, no comparison with others.

**Adjectives:** bold, exact, unhurried. **Reference:** painted cut paper on a studio table; the game's own icon. **Unconventional choice:** the verdict is drawn, not told. After a cut the slice that was missing lies there in the colour of the thread, beside the true half.

## 2. Core loop
```
see the paper and its target ("Each piece: 46% to 54%")
  -> draw a line across it (any angle), slide it with a tap, turn it by a handle, step it with keys
  -> Cut: the pieces part, the numbers run from 50 to what they are
  -> inside the target: the missing slice appears, the next board opens
  -> outside: only the larger piece is named; "Try again" with the same paper
```
Nothing is cut by the drawing gesture itself: rivals that cut on the swipe are blamed for cuts "all over" (see `docs/improvements/ideas-20261231-0347.md`).

**The slice is kept back after a miss on a journey board**, because it would give the retry away. Daily five and Practice always show it.

## 3. Colour (`scripts/palette.gd`, checked in `tests/test_papers.gd`)
Page `#FAF1E4`, page shade `#F0E4D0`, ink `#17203A`, muted ink `#535A6E`, primary key cobalt `#0A33F0` with white text.

| Chapters | Paper | Thread | Second piece |
| --- | --- | --- | --- |
| 1, 6, 11, 16 | cobalt `#0A33F0` | coral `#FF806C` (slice `#FF5A44`) | `#8FA9FF` |
| 2, 7, 12, 17 | green `#0B6B50` | yellow `#FFC94A` | `#86CDB2` |
| 3, 8, 13, 18 | plum `#7A1F6B` | apricot `#FFB08A` | `#DDA0D2` |
| 4, 9, 14, 19 | brick `#A32A1C` | straw `#FFD98A` | `#F2A596` |
| 5, 10, 15, 20 | night `#1D2A55` | yellow `#FFC94A` | `#9DB0DC` |

Colour never carries a state alone: pieces carry their numbers, the half has a line, map marks differ in shape, the hint rings its keys and adds a pointer, switches move their knob.

## 4. Type
Bricolage Grotesque 800 (titles) with Commissioner 500 and 700 (everything else, figures of one width). Both SIL OFL, licences in `fonts/`. Commissioner covers Latin, Vietnamese, Greek and Cyrillic; Chinese has bundled Noto Sans subsets; other scripts use the device's fonts. A title is set in one typeface: Commissioner when Bricolage lacks a letter. Sizes: 28 title, 22 target and result, 17 text, 20 numbers on the pieces, nothing below 16.

## 5. The page
Top to bottom, all on one screen at 375x667: name with "?" and menu; board and chapter; the ten boards of the chapter as small papers (opens the map); the paper; target or result; one status line; a row of six drawn keys (undo, turn left, turn right, two move keys, hint); one big key. After a cut the row becomes "Same shape again" and the big key "Next" or "Try again".

The two move keys show and say the way they push the line at its present angle. There is no "side A" any more; pieces are upper, lower, left or right.

**Text budget** (`tests/test_text_budget.gd`): at most 20 words on board 1, 14 on later boards before a cut, 18 after one. Version 1.0.2 showed about 60.

**"?"**: three drawn steps, "Why?" for the last hint, every sign of the page. **Menu**: map, Daily five, Practice, Your eye, settings, language.

## 6. Touch (`scripts/shape_board.gd`, `tests/test_draw_cut.gd`)
A stroke lays the line through its first and present place. A tap keeps the angle. From a handle, sideways turns the line about the other handle, inwards starts a new stroke; a stroke that ends where it began changes nothing. A second finger does nothing; a touch the system takes away restores the line. The line's place is limited to 0.26 of the shape's unit from its centre, as in the level proofs, so a stroke at the very edge is pulled in.

Until the first touch on board 1 a dot draws an example stroke again and again (still picture with Reduce motion).

## 7. Motion and sound
| Event | Movement | Length |
| --- | --- | --- |
| Cut | pieces part to 7 px, numbers run from 50, slice fades in | 260 and 520 ms |
| Line set | paper gives a little | 180 ms |
| Board done for the first time, or within 1 point | paper scraps in the board's colours | up to 1100 ms |
| Miss of the paper | page shakes | 260 ms |
| Next | page slides | 280 ms |

Reduce motion shows every end state at once. Sounds: glass family (Kenney, CC0, `assets/sfx/sources.json`), Sound and Vibration switches in the menu.

## 8. Your eye (`scripts/eye_log.gd`, `scripts/eye_view.gd`)
The first cut of every shape counts, if no hint was used on it; retries never do. Flat and steep cuts are kept apart. From ten cuts of a kind the page says which piece comes out larger and by how much (average of the latest 20, nothing below half a point). Its own file `user://eye_log.json`, 200 cuts at most, never sent. The picture shows the latest cuts as strokes around the true half.

This is the reason to come back that belongs to the game: a slowly changing, true sentence about the player. It is not a score.

## Level plan

Source: `scripts/level_data.gd` (200 levels, generated by `tools/levelgen/good-eye.py --write`; the script without `--write` verifies the plan and prints the report). The ideas are read from each board's data by `scripts/level_plan.gd` (`ideas_in`), mirrored in the generator (`tags_of`), and checked by `tests/test_level_plan.gd`.

The game's rule does not change: cut the shape as near to half as you can. What a board adds is an **idea**, a feature the player has not met before.

**Ideas (18).** Board 1 uses the smallest set: a triangle at target 4.0.

| Idea tag | Plain description |
| --- | --- |
| `corners_3` … `corners_12` | Vertex count: a triangle, then four, five, … twelve corners (one idea per count) |
| `rect` | A rectangle: four right angles |
| `long` | A long, thin shape: widest over narrowest width at least 2.0 |
| `tol_3_5`, `tol_3_0`, `tol_2_5`, `tol_2_0`, `tol_1_75`, `tol_1_5` | Target at or below 3.5, 3.0, 2.5, 2.0, 1.75, 1.5 points. Each is one tighter step. A tighter board keeps the earlier tolerance ideas. |

Not used: holes (the game has no hole cut), concave notches (the outline is convex and the split assumes it), and board sizes (the game has one size).

**Idea schedule.** Each idea is first shown on its board, then used again on the next two boards, then mixed with earlier ideas. A board adds at most one idea. `tol_3_5` is the gentlest new idea (the same triangle, with a target of 3.5 instead of 4.0), so it arrives on board 2. The other ideas were re-timed to keep every gap at most 12 boards and to keep corner and rect ideas off the board before a breather (a breather is a triangle, so it cannot carry a corner idea into its reuse window).

| Board | New idea | Board | New idea |
| --- | --- | --- | --- |
| 1 | `corners_3` (triangle at 4.0) | 104 | `long` (104–106, eight corners) |
| 2 | `tol_3_5` (target 3.5) | 116 | `tol_2_0` (target 2.0) |
| 12 | `corners_4` (four corners) | 128 | `corners_9` |
| 24 | `corners_5` | 140 | `corners_10` |
| 35 | `tol_3_0` (target 3.0) | 152 | `tol_1_75` (target 1.75) |
| 47 | `corners_6` | 164 | `corners_11` |
| 59 | `rect` (59–61, four corners) | 176 | `corners_12` |
| 69 | `corners_7` | 188 | `tol_1_5` (target 1.5, the tightest) |
| 80 | `tol_2_5` (target 2.5) | | |
| 92 | `corners_8` | | |

The gap between new ideas is at most 12 boards (the largest gaps are 12 boards, and there are several). The last new idea falls at board 188, inside the last 12 boards. The ideas come about every 10 to 12 boards: 18 ideas over 200 boards.

**Breathers.** Twenty-two, at boards 9, 18, 27, …, 198 (every ninth board). Each breather is a **triangle at the current target**, so it uses only ideas already seen. Board 9 is the one exception: it is at target 4.0 (one step looser than boards 5–8, which are at 3.5 since `tol_3_5` arrives on board 2), so it scores below the mean of those four boards. `tests/test_breathers.gd` checks one breather in each window 8–10, 17–19, …, 197–199.

- **Difficulty score:** `corners + 2 × (4.0 − target)`, from `difficulty()` in `tools/levelgen/good-eye.py`. A proxy, not a measured difficulty; a breather is set one step looser than the boards around it, so its score is below their mean.
- **Breather rule:** a breather scores below the mean of the four boards before it and below the board after it. Checked for all 22.

| Breather | Target | Score | Mean of 4 before | Board after |
| --- | --- | --- | --- | --- |
| 9 | 4.0 | 3.00 | 4.00 | 4.00 |
| 18 | 3.5 | 4.00 | 5.00 | 5.00 |
| 27 | 3.5 | 4.00 | 5.75 | 6.00 |
| 36 | 3.0 | 5.00 | 6.25 | 7.00 |
| 45 | 3.0 | 5.00 | 7.00 | 7.00 |
| 54 | 3.0 | 5.00 | 8.00 | 8.00 |
| 63 | 3.0 | 5.00 | 6.50 | 8.00 |
| 72 | 3.0 | 5.00 | 8.75 | 9.00 |
| 81 | 2.5 | 6.00 | 9.25 | 10.00 |
| 90 | 2.5 | 6.00 | 10.00 | 10.00 |
| 99 | 2.5 | 6.00 | 11.00 | 11.00 |
| 108 | 2.5 | 6.00 | 11.00 | 11.00 |
| 117 | 2.0 | 7.00 | 11.25 | 12.00 |
| 126 | 2.0 | 7.00 | 12.00 | 12.00 |
| 135 | 2.0 | 7.00 | 13.00 | 13.00 |
| 144 | 2.0 | 7.00 | 14.00 | 14.00 |
| 153 | 1.75 | 7.50 | 14.12 | 14.50 |
| 162 | 1.75 | 7.50 | 14.50 | 14.50 |
| 171 | 1.75 | 7.50 | 15.50 | 15.50 |
| 180 | 1.75 | 7.50 | 16.50 | 16.50 |
| 189 | 1.5 | 8.00 | 16.62 | 17.00 |
| 198 | 1.5 | 8.00 | 17.00 | 17.00 |

Board 1 (score 3.00) ties with breather 9 (score 3.00) as the easiest boards, as `test_breathers.gd` requires (among the three easiest).

**Shape ramp (non-breather boards).** Corners and target rise together with the ideas:

| Boards | Corners | Target | Notes |
| --- | --- | --- | --- |
| 1–11 | 3 | 4.0 on board 1, 3.5 from board 2 | Triangles; `tol_3_5` on board 2; breather 9 at 4.0 |
| 12–23 | 4 | 3.5 | `corners_4` on board 12; breather 18 is a triangle at 3.5 |
| 24–34 | 5 | 3.5 | `corners_5` on board 24 |
| 35–46 | 5 | 3.0 | `tol_3_0` on board 35 |
| 47–58 | 6 | 3.0 | `corners_6` on board 47; rectangles at 59–61 (dip in corners, not a breather) |
| 59–68 | 4 or 6 | 3.0 | Rectangles 59–61 |
| 69–79 | 7 | 3.0 | `corners_7` on board 69 |
| 80–91 | 7 | 2.5 | `tol_2_5` on board 80 |
| 92–103 | 8 | 2.5 | `corners_8` on board 92; long, thin shapes at 104–106 |
| 116–127 | 8 | 2.0 | `tol_2_0` on board 116 |
| 128–139 | 9 | 2.0 | `corners_9` on board 128 |
| 140–151 | 10 | 2.0 | `corners_10` on board 140 |
| 152–175 | 10–11 | 1.75 | `tol_1_75` on board 152, `corners_11` on board 164 |
| 176–187 | 12 | 1.75 | `corners_12` on board 176 |
| 188–200 | 12 | 1.5 | `tol_1_5` on board 188 (tightest target) |

- **Ramp check:** no board scores more than max(1.25 × next, next + 1), where next is the hardest of the following five boards (0 spikes on the shipped plan).
- **Targets never loosen** outside breathers; `tests/test_levels.gd` checks it.
- **Names:** 200 level names, all distinct and at most 24 characters (`test_levels.gd`).
- **Duplicates:** none. Under the eight square symmetries (four quarter turns, each with or without a mirror), every outline gives its own key (`test_level_symmetry.gd`, 200 of 200 distinct).
- **Passability:** every board's best button-reachable cut is within its target by at least 0.05. The worst best-reachable error is 0.23 points; the tightest target is 1.5.
- **Gap to watch:** the difficulty score is a proxy. Real difficulty per board is unmeasured until players reach it.

## Content runway

- **Journey:** 200 boards. Estimate (unmeasured): about 2 minutes per board, including aim, cut and any retry. That is 200 × 2 = 400 minutes, about 6.7 hours.
- **Daily five:** five boards a day, drawn from the same seed rule every day. Not extra journey content.
- **Practice:** an endless seeded supply of new shapes. Practice adds unlimited play. Variety and quality are unmeasured.
- **Checklist target:** 10 hours at 15 minutes a day. The 200 journey boards reach about 6.7 hours at the estimate, which is about 3.3 hours short of the checklist target. Practice and Daily cover the rest; they are not yet verified as enjoyable for many days.

## Content pipeline (L8)

`tools/levelgen/good-eye.py --fresh SEED [--count N] [--out PATH]` makes N new outlines (default 20) from a seed other than the shipped one, using the same shape builder and the same checks as the shipped set: convex outline with the stated corner count, area in range, a reachable cut (the game's 18 angles by 53 offsets) that passes the target with margin, re-measured from that cut, and no outline equal to a shipped one under rotation, reflection and translation. It writes nothing under `games/`; `--out` is only written to a path given on the command line. Its final line is `FRESH good-eye seed=20261201 made=20 verified=20 shipped_duplicates=0 seconds=0.2`, and it exits 0 only when made = verified = N. Fresh outlines are not in the idea schedule and are not shipped without a separate review. Running the generator without `--fresh` writes the same file as before.

## Hints, daily five, badges
- **Hint:** the first press rings the two keys to use (turn or move); a second press on the same line makes one step. The hint aims at the closest cut the keys can reach from the present line (search over all reachable lines, `scripts/hints.gd`). "?" then says whether the angle or only the place has to change. Counted per shape, shown as "Solved with N hints", never punished.
- **Daily five:** five shapes per UTC day, the same for everyone; the first cut of each is final. An uncut line is kept across restarts. Missing a day costs no progress.
- **Badges:** at 10, 25, 50, 100, 150 and 200 boards, shown in the map.
- **Review request:** the shared gate (`scripts/foundry/review_gate.gd`), two quiet seconds after a finished cut with no sheet open. Every finished cut counts, whatever its result.

## Events
No game event is sent. The shared statistics count opens, sessions and active days only.

## Not doing
Timers, energy, coins, advertisements, purchases, grades, rankings, shapes with holes or notches (the outline proof assumes convex papers), cutting on the swipe itself. Return reminders are not built. The share key of 1.0.2 is gone: a phone had no way to open a shared number. A web page with `?seed=N` still opens that shape.

## Not verified
Real phones and tablets, VoiceOver and TalkBack, play by anyone aged 40+, native review of 74 languages.
