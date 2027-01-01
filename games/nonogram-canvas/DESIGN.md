# Nonogram Canvas: design

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Version 1.1.0 takes the name at its word: every board is **a canvas that becomes a painting**. One paints in a single coral color first; when the numbers are right, the real colors run in and the picture hangs in its frame.

## Promise

Something to look at for every puzzle. Adjectives: **warm, painterly, unhurried.** No claims about brain training or age.

**Audience:** adults 40+ who like picture logic and are tired of ads, lives and coins. Age fit is not validated.

**The unconventional choice:** the painted squares are not the picture. They are its underpainting. A square that stays empty while solving may still have a color at the end, so a 10x10 board can show an owl with yellow eyes, and a mural of 30x40 squares can be cut into twelve fair puzzles.

**What brings one back:** a mural that is two thirds done, and a wall with a new painted tile every day. Earlier days stay open; nothing is lost by staying away.

## Color

A painter's room in the evening: slate walls, one lit canvas. `scripts/palette.gd`; contrast is tested in `tests/test_colors.gd`.

| Token | Hex | Use |
|---|---|---|
| WALL / KEY | `#2C3843` / `#3E4D5A` | page, keys |
| CANVAS / RULE | `#FFF8E8` / `#857556` | the canvas and every fifth line |
| DAB | `#BF4230` | the underpainting, the coral of the icon |
| INK / TICKED | `#22303A` / `#75694F` | numbers, numbers that are done (also underlined) |
| POINT | `#1D5FAE` | everything a hint or a pointer says |
| LEAD | `#B93E2C` | the one filled key |

The pictures have 25 paints of their own (`tools/levelgen/nonogram_build.py`). No state is told by color alone: painted squares are dabs, notes are crosses, squares that explain themselves have a dot, wrong ones a ring. High contrast paints in ink.

## Type

**Bricolage Grotesque** for titles and, in its narrow cut, for the numbers around the canvas: a row such as 3 1 2 1 1 must stay short. **Commissioner** for everything else. Both SIL OFL, bundled. No text under 16 px.

## Page

One row: the name of the board (opens the pictures), "?" and menu. Then the canvas, one line of text, and one row of keys: brush, note, close-up, Undo, Start again, Hint; when solved, Next. In the corner between the numbers stands the whole picture, small.

## Hand

- A stroke paints a row or a column; the line of text counts the squares. Beginning on a painted square takes paint away. A stroke changes only squares like its first one, so it never runs over a note.
- One stroke is one Undo. Start again can be undone.
- **Close-up** shows squares of 42 points or more (44 on a phone 390 points wide). The small picture in the corner is the map: pull it to look elsewhere. A stroke that reaches the edge takes the window along. A canvas whose squares would be under 22 points opens close up.
- Notes are never needed. A line whose numbers are all painted shows by itself that the rest stays empty.

## Finish

The colors run from the last square outward (about a second), then the canvas grows into a wooden frame. Reduce motion: the picture is there at once. A panel leads to its mural, a tile to the wall.

## Hints

The first press frames a row or column, shows the squares and says why; the second makes the step. Reasons, simplest first: the numbers fit in only one way; a number covers these squares wherever it goes; no number reaches these squares; they are painted whichever way the numbers go. Wrong squares are ringed first. `tests/test_hints.gd` checks each sentence against all fillings of the line.

## Pictures

| Shelf | Boards | Size |
|---|---|---|
| Small | 130, those of version 1.0 | 5x5, 6x6 |
| Medium | 96 | 10x10 |
| Large | 60 | 15x15 |
| Murals | 6 of 30x40, twelve panels each: 72 | 10x10 |
| Tiles | 371, one a day for 53 weeks | 10x10, Saturday and Sunday 15x15 |

Drawn for this game in `tools/levelgen/nonogram_art/` and `nonogram_murals.py`; the tiles come from `nonogram_tiles.py`. Every board is finished by looking at one line at a time, which also proves that it has one answer. Where a drawing would need a guess, single squares change between painted and empty; the finished picture stays as drawn. Medium and Large are in order of effort: how often one has to go over the board.

## Sound

As before: a tick for each stroke, a chime when a line is right, a phrase for the finished picture. Sound and vibration have switches.

## Voice

Short and plain, one thing at a time: "Row 3: the numbers fit in only one way."
