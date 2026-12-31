# One Path: design

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Version 1.1.0 turns the graph puzzle of 1.0 into what players call a one line puzzle, and gives it a world in which the rule explains itself: **a neon sign is one glass tube, bent through every line of the picture.**

## Promise

Draw the sign in one go, and it comes on. Adjectives: **glowing, quiet, exact.** No claims about brain training or age.

**Audience:** adults 40+ who like short puzzles and are tired of an ad after every level. Age fit is not validated.

**The unconventional choice:** the board is an object, not a diagram. Dark glass shows what is left, light shows what is done, and a finished sign lights the bricks around it. Nobody has to be told what "every line once" means.

## Color

The teal and gold of the icon, at night. `scripts/palette.gd`; contrast is tested in `tests/test_colors.gd`.

| Token | Hex | Use |
|---|---|---|
| PAGE / PAGE_ALT | `#0C2226` / `#1A3D44` | page, keys |
| WALL / JOINT | `#0F282D` / `#1B3A41` | bricks |
| CREAM / MUTED | `#FFF6E3` / `#B9D2D3` | text (over 7:1 / over 4.5:1 on the page) |
| GLASS / SHINE | `#527078` / `#8CAAB0` | a tube still dark |
| LIGHTS | gold, coral, mint, rose, sky, lilac | the light of a sign, in turn |

No state is told by color alone: lit tubes are brighter, thicker and have a white core; dots still to be met have a hole; you are at a ring, the start keeps a square frame; one-way lines carry three arrow heads; double lines are two tubes; lines that have to wait carry a cross; done boards a tick. High contrast draws dark tubes as thin white lines.

## Type

**Comfortaa** Bold for titles: round strokes of one width, like bent tube. **Manrope** for everything else. Both SIL OFL, bundled. No text under 16 px.

## Page

Title, "?" and menu; the book and board; ten bulbs on a cable for the ten boards around this one (opens the books); the wall; how many lines are lit; one line of text, never more than two rows, so the wall never moves; one row of keys (Undo, Start again, Hint; when solved, Next).

## Hand

- A finger draws along the tubes; the light reaches to the finger. A dot catches the finger within 30 points, under half the way to the next dot, and only when the finger follows the tube that leads there, because tubes may run close by other dots.
- Sliding back along the last line puts it out. Tapping dot after dot does the same as drawing. A tap that cannot be is named in one sentence with a small shake; while drawing it is passed over in silence.
- Undo, also for Start again and for a hint that led back. After a restart of the app Undo shortens the path.

## Motion, sound

| Moment | What happens |
|---|---|
| a line is lit | light fills the tube in 0.12 s, a small glass ting, 14 ms |
| the sign is done | light runs once along the whole path (1.3 s) while sign and bricks grow bright (0.9 s); the brightness only rises, nothing flickers |
| Reduce motion | every change is there at once |

## Hints

The first press rings the next dot and says why; the second makes the step. The reasons: where one can start (odd and even dots), only one line left, every line works, or lines that have to wait, crossed out, because taking one cuts off the rest. When the sign can no longer be finished, the hint rings the last dot from which it could be, and the second press goes back there. "Tell me when I must go back" (off by default) says so at once.

`Rules.can_finish` is exact without trying paths out (joined, at most two odd dots, lines in and out balanced by turning free lines); `tests/test_rules.gd` compares it with a full search and checks every sentence against the board it is said about.

## Boards

| Book | Boards | What | Blind walks that finish |
|---|---|---|---|
| Signs | 40 | pictures drawn by hand for this game (`tools/levelgen/one_path_signs.py`) | 62% |
| Easy | 100 | 8 to 15 lines | 45 to 85% |
| Medium | 100 | 13 to 22 lines | 25 to 42% |
| Hard | 100 | 18 to 32 lines | up to 22% |
| One way | 100 | one-way and double lines | 0.4 to 20% |
| First trails | 190 | the boards of 1.0, unchanged, so saves stay right | not measured |
| Days | 371 | Easy Monday and Tuesday, Medium, One way, Hard on Sunday | as the books |

"Blind walks" take any free line, from a start that works, 400 times. It measures how often luck is enough, not how long a person needs.

`tests/test_boards.gd` checks all 1,001: each can be done; no two are the same figure, also turned or mirrored, and whatever their arrows; dots are at least 43 points apart on the narrowest phone; in the new boards no line crosses another without a dot. Boards of 1.0 may cross.

**Do not write `level_books.gd` again:** saves name boards by number, and the generator draws others each time.

## Voice

Short, exact, friendly. "Lit" and "dark", "line" and "dot", nothing else. No praise, no streak pressure.

## Not met

Return nudges; backup and export of progress; native review of 74 languages; player, device and screen-reader tests.
