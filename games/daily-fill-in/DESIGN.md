# Daily Fill-In: design

> **Telemetry:** configured store builds send minimal first-party usage statistics (app opens, sessions, active days). On by default, with a switch in the menu. Builds without configuration, Web exports and forks send nothing. See [the policy](../../docs/TELEMETRY.md).

> **Promise:** the quiet quarter of an hour with the puzzle page. A pen, a list of words, and the small *click* when the last one fits.

Version 1.1.0. Status of evidence: code, tests and captures. **Demand, age fit and fun are not validated.**

## The game
A **fill-in** (word fit, kriss kross, *mots casés*): every word is given, each goes into the grid once, crossing words share a letter. Numbers of 3 to 9 digits work the same way. One word is printed from the start, so that there is always a place to begin. No clues, no keyboard, no dragging.

**First 30 seconds.** Straight into a 5×5 paper with four words, the marker already on the first place. One line: "Tap a word below. It is written where the marker is." The guide has three lines and moves on with what the player does.

## Papers
| Book | Size | Words | English | Every other set |
|---|---|---|---|---|
| Pocket | 5×5 | 4–6 | 387 (363 from 1.0) | 24 |
| Small | 7×7 | 8–12 | 40 | 40 |
| Medium | 9×9 | 13–19 | 60 | 60 |
| Large | 11×11 | 20–30 | 50 | 50 |

Seven sets: numbers, English, Spanish, French, German, Italian, Portuguese. 1,581 papers in books, and 364 daily papers in each set: small on Monday and Tuesday, medium to Friday, large at the weekend; after a year they begin again. The new days begin on 28 December 2026. Every paper of 1.0 stays: its days before that as back issues, all others in the English Pocket book, because somebody may have finished them before updating.

- **Made by** `tools/levelgen/fill_in_papers.cpp`: a newspaper lattice (every second row and column), cut by black squares with half-turn symmetry; no scraps of two squares, at most a third of the words with three letters, every place crosses two others.
- **Never a guess.** A paper is kept only if three kinds of reasons finish it: *a place takes only one word*; *a word has only one place*; *every other word would leave a crossing place without a word*. One answer follows; a plain second solver confirms it (`fill_in_papers.py --verify`), and the game's own code finishes every paper again in `tests/test_papers*.gd`.
- **Order:** harder reasons cost more, and a step costs more when few steps are open. Books run evenly from the cheapest to the dearest paper. Not calibrated with players.
- **Words:** about 2,000 per language, written by a language model, then checked against the spell checkers of macOS (English: US and UK; Portuguese: Brazil and Portugal), then cut to everyday words in a second reading. Only words written without accents, so nothing is misspelled on the page. No native reader has seen them.
- **Repetition:** the generator uses the least used words first. Short words still come back: there are only 60 to 117 common ones of three letters.

## Hints
The lamp first circles a place in red pencil and says why ("only one word of the list still fits"); a second press names the word. It never writes. If a word stands in the wrong place, the lamp says so first. A paper solved with the lamp gets a check mark without a dot.

## Look
One idea: **print and pen.** What the newspaper printed is black Fraunces; what the player writes is blue ballpoint (Patrick Hand), each square with its own small tilt. The chosen place is one pull of a yellow marker. The hint is red pencil. A finished paper gets a round date stamp in the corner. The list is set like the list beside a printed puzzle: an index tab for each length, strokes under it for what is left, used words struck out.

| Token | Morning | Evening | Use |
|---|---|---|---|
| table / on_table | `#EDE6D6` / `#1C2628` | `#1B1A18` / `#F3EAD8` | newsprint and its text |
| square / line | `#FFFEFA` / `#1C2628` | `#37332B` / `#A79E8B` | open squares and their edges |
| letter | `#1D3A6B` | `#BFD6FF` | the pen |
| marker | `#F9DC7B` | `#F2CB5C` | chosen place, chosen tab; always with a dark or light frame |
| ring | `#B23F2B` | `#FF9A7D` | hint, clash, stamp, focus |

Contrast is a test (`test_looks.gd`, `test_contrast.gd`). **Type:** Fraunces (name, headings, print, words), Atkinson Hyperlegible (everything to read, all figures); Commissioner replaces Atkinson in languages it lacks letters for; Noto Sans SC/TC subsets for Chinese. All SIL OFL.

**Screen:** name and paper, three buttons; the page; one sentence between two arrows; tabs and words; undo, rubber, only-what-fits, lamp. Nothing scrolls but the list. Squares are at least 27 px on a 375 pt phone. That is under 44, so a tap takes the nearest open square, the arrows walk through all places, and the tabs choose by length: no step needs a precise finger.

## Motion and sound
Letters are written one after another (70 ms apart); a word that clashes shakes its place and rings the square; at the end a band of marker runs over the page and the stamp comes down. Under 1.2 s, never in the way of the next tap. Reduce motion shows every end state at once. Sounds: the studio set (CC0), each with a switch.

## Journey
Every paper is open. A red dot on the newspaper button means that today's paper waits. Finished, finished without a hint and begun are three different marks, not colors alone. After a daily paper comes today's, then the last one not finished; in a book the next one not finished, then the next size. No streaks, no timer, no levels to unlock.

## Voice
An editor who likes you: brief, warm, exact. No exclamation marks, no praise inflation, no claims about the brain.

## Saves
`user://daily_fill_in_v2.json`, written whole and atomically. It also keeps what undo takes back (400 steps for each paper), so undo works after a restart and even for a finished paper that was begun again. Version 1.0's file is read once and never changed. Backup and restore as readable text in the menu. An unreadable file is put aside before anything is written.

## Events (not sent)
Only the allowlisted coarse statistics are sent. Moments a later plan could use: paper opened, word placed, clash, rubbed out, hint level 1 and 2, paper finished.

## Store
Icon: unchanged from 1.0 (newsprint, marker, red check mark); it already showed this look. Banners: a plain of crossword squares at sunrise with the pen as a bridge (header), pen and marker from very near (search). Pictures: `dev/store_pictures.py`, from the real build.

## Not doing
Clues, timers, coins, lives, streaks, ads, letter-by-letter typing, accounts.

## Open
Return reminders (the kit cannot send them yet). Words in more languages. Players of 40 and older on real phones: is 11×11 comfortable, is the second tap on a square found?
