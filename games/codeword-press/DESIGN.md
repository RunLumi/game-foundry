# Codeword Press — design system

> **Emotional promise:** the cracking-the-code rush — one confident letter, and suddenly the whole grid starts speaking.

## Why this game exists
People who like codewords and cryptograms play apps that stop for an advertisement after each puzzle, or tiny newspaper grids. Our improvement: **no interruption at all, large squares and keys, everyday words only, and a lamp that shows where to look before it gives a letter**. Hypothesis only.

## Fantasy & context
After hours at a letterpress print shop: charcoal slate, cream paper slips, copper type. You decode tomorrow's page. Distinct from Daily Fill-In (daytime newsprint) by being a **dark, warm theme**. Sessions 3 to 8 minutes.

## Two games, one mechanic (1.1.0)
Every number stands for one letter, everywhere.
- **Codewords**, 64: sixteen 5x5 grids with a word list (1.0), then 24 grids of 7x7 and 24 of 8x8 without one.
- **Cryptograms**, 100 original sayings, words of at most eight letters, at most seven lines.

Each game keeps its place, letters and printed puzzles. Every puzzle is open from the start. **Saves name a puzzle by its place in the list: add new ones at the end, never reorder or rebuild the lists of a released version.**

**Proof.** `tools/build_puzzles.py` starts from the given letters and narrows the readings of every word in a wide vocabulary (`tools/words_proof.txt`, about 8,000 words) until one letter is left for each number. It never guesses, so a puzzle it accepts has one answer in that vocabulary and can be reasoned out. Given letters fall from six to three in each size of grid and from seven to three in the sayings.

## First 30 seconds
Opens on the first small grid; nothing is chosen. One status line, three steps, each answered by doing it: *Tap a numbered square.* → *Choose the letter for 7.* → *Same number, same letter, everywhere.*

## Core loop
Choose a number (tap a square, or type) → choose its letter → it lands on every square with that number → the next open square in reading order is chosen → words sweep copper when right → PRINTED.
- **Lamp:** first tap outlines the word that is closest to complete (or names a number whose letter is wrong); second tap writes the letter. "Why?" in the help sheet gives the reason. Free, unlimited, not counted.
- **Tick:** counts wrong letters without naming them. A full puzzle that is not right says so by itself.
- **Undo** goes back 200 steps and chooses the number it changed. **Clear** empties the chosen number.
- **Keyboard:** letters, Backspace, Ctrl or Cmd with Z; arrows and Tab when no button holds the focus.

## Retention (ethical)
Menu: today's puzzle (`games.gd daily()`, a step of seven, so none returns before every other has been the daily one), all puzzles with ticks. No timer, streak or reminder. The system's review request may appear in the pause after a printed puzzle, under the shared limits of `scripts/foundry/`.

## Visual system (dark theme by design)
| Token | Hex | Use | Contrast |
|---|---|---|---|
| `SLATE` | `#1E242B` | full-bleed background + `Look.grain(#FFF, .03)` | |
| `SLATE_RAISED` | `#2A323B` | panels, keyboard tray | |
| `SLIP` | `#F3EBDD` | grid cells (cream paper slips) | INK on SLIP 13:1 |
| `INK` | `#1E242B` | letters on cells | |
| `COPPER` | `#D08A4E` | selected code wash, primary key | INK on COPPER 6.4:1 |
| `COPPER_SOFT` | `#F0C9A2` | lamp outline, swept word, numbers on keys | |
| `CREAM_TEXT` | `#EDE4D3` | text on SLATE | 13.6:1 |
| `DIM_TEXT` | `#AEB6BF` | secondary text on SLATE | 7.6:1 |
| `GIVEN` | `#6B5B4A` | given letters (with "given" in name) | 5.6:1 on SLIP |

**Type:** Literata (`games/dust-and-gold/fonts/Literata-Variable.ttf`) 700 for cell letters and title; Atkinson Hyperlegible (`games/karma-ripples/fonts/`) for code numbers (bold, 16 px, top-left of cell — hyperlegible digits matter here) and all UI.

**Layout (360x592 design size, the smallest window; larger ones scale up and expand):** header with name, place, "?" and menu; the puzzle takes all room that is left; word list (small grids only); status line with tick and lamp; keys in four rows of seven, Undo and Clear at the end. **A key in use shows the number its letter stands on**: this replaced the table of 26 codes. Numbers never under 16 px. A square is at least 40 px on a 375x667 phone, 44 px on larger ones; saying squares are 44 px wide. In the smallest window (360x592) an 8x8 square is about 33 px: any square with the same number, and the keys, do the same job, and below 36 px a filled square shows its letter alone because its key carries the number. Windows as broad as a tablet use a roomier design size (440x700).

**Marks are shapes, not only colours:** chosen number = copper and a bar; given letter = brown letter in a frame; lamp = outline; key in use = number in its corner; printed = tick.

**Iconography:** numbered slip cells, copper type. App icon: three cream slips on slate reading "C O D" with tiny numbers, copper highlight on one.

## Motion language
| Event | Motion | Sound/haptic |
|---|---|---|
| Choose a number | its squares pulse | tap |
| Letter | pops across every square with the number (30 ms apart) | place |
| Word right | its squares sweep copper | chime |
| Given letter touched | squares shake, one line says why | error |
| Printed | grid sweep, stamp, copper and cream paper | solve |

Reduce motion switches all of it off.

## Audio
Soft piano set (generated).

## Accessibility
Squares: "Number 7, R, row 2, square 3, given, chosen". Keys: "R, on number 7". High contrast uses the light copper for the chosen square. Larger text enlarges menus, status and keys; letters in squares already use the room there is.

## Languages
76 for the interface (`i18n/ui/`, machine drafts, native review pending). Puzzles stay English and the store page says so. Atkinson Hyperlegible, then Literata (Latin, Greek, Cyrillic, Vietnamese), bundled Noto Sans SC/TC subsets for Chinese, device fonts for the rest.

## Key events (E2, definitions only; the game sends none of them)
First launch (`_load()` with an empty save), puzzle opened (`level()`), letter (`put()`), lamp (`hint()`), printed (`_finish()`), game changed (`change_game()`), daily opened (menu).

## Copy voice
Quiet craftsman. "R moved from 12 to 7." "Look at this word."

## QA modes
See `scripts/qa_hooks.gd`.

## Not doing
Timers, lives, ads, hint economy, 13x13 grids (squares too small on a phone), quotations by other people, return nudges (not built yet).

## Open validation
Dark theme preference among adults 40+ unknown — test against a light variant if players report glare/eye strain.
