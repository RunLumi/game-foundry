# Numberlink Paths: design

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Version 1.1.0 turns a painting exercise (choose a pen, tap every square) into what players call "connect the dots": a finger drawn from number to number. It also gets a world in which the rule explains itself: **a small town whose tram lines you lay.**

## Promise

Every street gets a tram, and no two tracks cross. Adjectives: **sunny, orderly, unhurried.** No claims about brain training or age.

**Audience:** adults 40+ who like this puzzle and are tired of an ad after every board. Age fit is not validated.

**The unconventional choice:** the payoff is not a flash but traffic. A joined line sends its tram along; a finished town runs all of them. "Fill every square", the half of the rule that other games have to explain, is simply that no street may be left without a track.

## Color

A bright morning: pale stone, paper, strong line colors. `scripts/palette.gd`; contrast is tested in `tests/test_colors.gd`.

| Token | Hex | Use |
|---|---|---|
| PAGE / CARD | `#F5EEDF` / `#FFFCF5` | page, keys |
| STREET / SEAM | `#E3D9C3` / `#CFC3A8` | squares and the seams between them |
| TEXT / MUTED | `#1D2F38` / `#4C5B63` | over 7:1 / over 4.5:1 on the page |
| LEAD | `#1E5F68` | the one filled key, what is chosen |
| LINES | teal, orange, violet, olive, raspberry, blue, brown, slate, purple, red | one for each line; a white number has 4.5:1 on all, each has 3:1 on the street |

No state is told by color alone: every stop has its number; joined lines have a tick; a square that will not do has a cross; empty squares get a frame when the page points at them. High contrast turns streets white and repeats the number along each track.

## Type

**Jost** 600 for titles and line numbers, plain as the plates on a tram. **Commissioner** for everything else. Both SIL OFL, bundled. No text under 16 px.

## Page

One row: the name of the board (opens the books), "?" and menu. Then the town, one plate for each line with the number of squares covered, one line of text of at most two rows, and the keys: Undo, Start again, Hint; when solved, Next. There is no separate title row: on a 375x667 phone its height makes the squares of an 8x10 board 43 points instead of 38.

## Hand

- A finger from a stop lays a track, with a tram at its head. Sliding back shortens it. Every square on the way counts, also under a quick finger; a corner that is cut goes round by the free square.
- **Both ends.** A line may grow from both stops and is one when they meet.
- **Mistakes mend.** Drawing over another track cuts it, both ends stay. While the same finger slides back, the track is whole again. One stroke is one Undo.
- Tapping works too: choose a stop, then tap a square in a straight line.

## Motion, sound

| Moment | What happens |
|---|---|
| a square is laid | a soft tick, 14 ms |
| a line is joined | its tram runs once along it, a chime |
| the town is done | all trams run there and back (3.6 s), then everything rests |
| Reduce motion | no tram moves by itself |

## Hints

The first press rings a square, says why, and crosses out the ways that will not do; the second draws on for as long as there is a single way. Reasons, simplest first: only one way on; another way leaves a square empty for good; another way shuts a line in; another way gets stuck a few squares later (only squares with a single way are followed, at most twelve). A wrong track is led back to where it left the one solution.

`tests/test_hints.gd` replays the sentences against the board, and a full search confirms crossed squares on small boards. About half of the boards of 1.0 have a second answer, because lines may now run beside themselves; there a track is called wrong only when a full search finds no way to finish. On those boards the reasons sometimes run out; then the hint shows the next square without a reason.

## Boards

| Book | Boards | Squares | Squares that need a look ahead, on average |
|---|---|---|---|
| Easy | 100 | 5x5 to 6x7 | 0 |
| Medium | 150 | 6x7 to 7x8 | 2.4 |
| Hard | 150 | 7x8 to 8x8 | 10.2 |
| Expert | 150 | 8x8 to 8x10 | 11.2, of them 2.5 far ahead |
| First lines | 110 | 4x4 to 7x7 | the boards of 1.0, unchanged, so saves stay right |
| Days | 371 | Easy on Monday and Tuesday, Medium, Hard, Expert on Sunday | as the books |

This measures which reasons are needed, not how long a person takes. `tools/levelgen/numberlink_books.cpp` makes random covers, keeps those the reasons finish alone, and counts solutions with a second method that shares no code; `numberlink_books.py` takes the most winding ones. No board is another one turned or mirrored (`tests/test_boards.gd`, all 1,031).

**Do not make `level_books.gd` again:** saves name boards by number.

## Voice

Short, exact, friendly: "line", "track", "stop", "square". No praise, no streak pressure.

## Not met

Return nudges; backup and export of progress; Undo after a restart of the app; native review of 74 languages; player, device and screen-reader tests.
