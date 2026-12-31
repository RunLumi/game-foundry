# Killer Sudoku Table: design system

Skills loaded for this build: `gamedev:puzzle`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:procedural-gen`, `gamedev:godot-gdscript-headless-testing`.

## Why this game exists
A calm, offline, ad-free, untimed Killer Sudoku for adults 40+ who know Sudoku and want the real thing: boards with no number given, where the rule of 45 is needed, tools for the reasoning, and hints that say why. This is a hypothesis to test with players, not proven demand.

1.2.0 answers Apple's 4.3(a) rejection of 1.1.0 (2026-12-31: similar to other developers' apps, with only minor differences). The criticism was fair in two measurable ways. The Hard boards gave away 5.7 numbers on average as single-square cages and never needed the rule of 45; and the page was a white grid with dashed lines like every other Killer Sudoku.

## Fantasy & context
**A table of inlaid wood.** Every cage is one piece of veneer (maple, ash, cherry, pear, walnut), cut to its outline, its grain running its own way. Brass strips part the nine boxes. The table stands on a dusty blue workshop bench. You solve in petrol ink; a finished cage is polished and gets a brass edge; a finished table catches the light. **The unconventional choice:** the cage outline, the hardest thing to read in every Killer Sudoku, is gone. The material says where a cage ends.

## First 30 seconds
The app opens straight into Board 1 (Easy). A lone-number square is lit and the coach line teaches by doing:
1. "Tap a lit square to begin." (advances when you select a square)
2. "Pick its number below." (advances when you place a number)
3. "Groups add up to their corner number." (clears after your next number)

The Expert book opens with one line: "No numbers given. Every row adds up to 45." Then: "Draw along a row to add up its cages."

First real move: two taps (lit square, then the number equal to its corner total). Board 1 has a dozen single-square groups, so the first fill is fast; the first board finishes in a minute or two. Signature moment: light runs over the finished table (1.1 s), then the solved sheet with "Next board". No splash, streaks, timers, currency or ads.

## Core loop & pacing
Tap a square, tap a number (the same number again clears it). Notes turns the pad into pencil marks. Undo and Redo are unlimited and saved with the board. Hint lights the next deduction (target square with a double frame, the squares involved in yellow); tapping Hint again fills it. **The set tray** (setting "Cage sums", on by default) lays out every number set that fits the selected square's cage. Tap a set to cross it out: the marks are the player's own, never judged, saved and undone like any move. A short stroke on a number key says that the number is in no set still open; the key keeps working. Nothing is timed.

Rules as built (standard Killer Sudoku): each row, column and 3x3 box holds 1 to 9 once; each cage holds different digits that add up to its corner total. Single-square cages are allowed (the total is the number). Placing a number clears that digit from the notes of its row, column, box and cage; Undo brings them back. Check as I go (a setting, off by default) slashes a wrong number immediately; with it off, a full board that is not right slashes the wrong numbers once.

### Today's board
One shared Medium board per local date, from the same generator and seed rule everywhere (a hash of the date text), so everyone on a day gets the same puzzle. It opens from the first button on the Boards sheet and has its own undo, redo, notes and progress. Playing it never changes the journey's board number, solved boards or progress. Solving it records the day for a calm streak that forgives one missed day; the solved sheet then offers "Back to the journey". The Boards sheet shows one calm status line near the button and no countdown, reminder or guilt message.

### Expert
300 boards without a single given number (`data/expert.json`), after which the book starts again with each board turned, mirrored or counted down (every d becomes 10 - d).
- **Dealt by** `dev/expert_gen.c`: random cages of 2 to 5 squares, re-dealt around open squares until the reasons below finish the board; a second, plain search proves the one answer; boards that can do without the rule of 45 are dropped. `dev/pick_expert.py` takes 300 of 1,580 by effort (71 to 356, climbing) and `--verify` checks them without the game's code. **Never re-deal after release:** saves belong to these boards.
- **The 45 ruler** (`scripts/ruler.gd`): draw a finger along a row, a column or a box. The rest of the table dims, the squares the sum is for get a double frame, and the status line shows the arithmetic in figures: "45 − 31 − 6 = 8". It picks the side with fewer open squares (inside, or sticking out) and never looks at the solution. Works in Cages too.
- **Hints** (`scripts/expert.gd`): a number, or numbers to cross out in red. Reasons for a number: last square of a cage, last number for a square, last place in a row/column/box, the rule of 45. Reasons to cross out: no set fits, the squares left by the rule of 45, a cage that must hold a number, a number tied to a few squares, two or three squares that share their numbers. `plan()` widens round by round to the nearest number and drops every step it does not need. The second tap crosses the numbers out and pencils in what is left; one undo takes both back.
- **Labels:** Easy, Medium and Hard are a hundred boards each, relative to this book.

### Dots and Operators
Two more ways to play on the same sheet, for the same player: someone who likes a 9x9 grid, pencil notes and a reason for every number. They replace two rejected small games (Kropki Pairs and Cage Hearth) with full-size boards; see `docs/decisions/2026-12-23-merge-spam-rejected-games.md`. The rules came over, the boards did not.
- **One table, three sheets.** Same pad, notes, hints, undo and badges. Only the clue printed on the paper changes: a cage, a dot, or a cage with a sign.
- **Marks without colour.** White dots are open circles, black dots are filled. Starting numbers have a folded corner and sit on a shaded square.
- **First seconds.** One tap on a tab opens a board. One line gives the rule until the first number goes in: "White: one apart. Black: one is double." / "Each group makes its corner number with its sign."
- **Hints** look at a square in three steps a person can follow: its row, column and box; the numbers beside it or in its cage; what the empty squares there can still hold. Boards never need more than that.
- **Difficulty** is measured by the reasoning steps a board needs. Dots boards start with 18 to 26 numbers when Easy and with 1 to 3 when Hard.
- Today's board stays a Cages board. Leaving it returns to the mode the player came from.

### Milestones
Badges for boards solved on this device, in any mode, at 10, 25, 50, 100, 150 and 200, and for all 480 boards. A player who earned Every Board when the game had 60 or 180 boards keeps it. A new badge adds one line to the solved sheet with a small drawn seal; the Boards sheet shows the badges earned and the next goal. Badges are never lost. Boards solved before milestones existed are credited without a popup.

## The puzzles
- `scripts/generator.gd`: seeded (same seed, difficulty and ramp give the same board). Deals a random grid, deals cages from a size mix per difficulty, then runs a local search that re-deals the cages around open cells until the solver's own propagation (cage sums, singles) fills the whole board. That proves one solution, and also that logic alone finishes it, so a hint always exists. Cost charges extra for given (single-square) cages.
- `scripts/solver.gd`: exhaustive backtracking with candidate masks, cage-feasibility memo and hidden/naked singles; `tests/test_rules.gd` re-proves every baked board unique with it and checks 90 generated boards (30 per difficulty).
- `scripts/logic.gd`: the human-style solver behind hints and grading, never guessing: cage sum, naked singles with cage combinations, hidden singles, cage combinations (a digit the cage must hold), the 45 rule and locked cages.
- Journey: 60 baked boards in `data/journey.json`. Boards 1-36 are three tiers of 12 (Easy, Medium, Hard), each ordered by a hardness score (fewer and larger cages, fewer given squares, more hidden-single and cage-combination steps), made by `dev/bake.gd`. Boards 37-60 alternate Medium and Hard, made by `dev/bake_extra.gd`. Boards 61 and up are dealt on demand from the generator (about 0.1 to 1 s).

| Difficulty | Cages (avg size) | Given squares | Largest cage |
| --- | --- | --- | --- |
| Easy | 37 to 42 (about 2.1) | up to 14 | 3 |
| Medium | 33 to 36 (about 2.4) | up to 8 | 4 |
| Hard | 30 to 33 (about 2.6) | up to 6 | 5 |

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| PAPER / PAPER_DEEP | #D3E0E4 / #BCCED5 | the bench: page, sheets, tool keys |
| CELL | #FCF8EE | number keys, set chips |
| INK / INK_SOFT | #17120E / #33444D | totals, text |
| PEN / PEN_DEEP | #0F3D5C / #082638 | your numbers, primary keys, frames |
| HILITE / HILITE_SOFT | #FFE57A / #FFF3C4 | selected square, squares a hint is about |
| RED / RED_TINT | #A01912 / #FBE3DD | a wrong number, a number to cross out |
| SEAM / BRASS / FRAME | #2E1B10 / #D8AE4E / #4A2E1D | cuts, strips, the table's edge |

Veneers: `dev/make_veneers.py` draws them (no photographs); the darkest pixel keeps a luminance of 0.40, so ink and pen stay above 4.5:1 on every wood (`tests/test_expert_play.gd`). `scripts/wood.gd` gives touching cages different woods; High contrast replaces wood by white and greys with black cuts.

Contrast is checked live by `tests/test_contrast.gd`, also with High contrast on (the board switches to pure black ink and outlines). Type: **Literata Bold** (title, numbers, number keys) + **Manrope** 500/800 (sums, labels, buttons), both OFL variable fonts in `fonts/`, pinned to a fixed weight by `Look.font`. Pairing not used by another catalog title.

Marks, never color alone: a cage is one piece of wood inside a dark cut, its total in the top-left corner (16 px, 18 px with Larger text); a finished cage has a brass edge and a band of light; the selected square is a heavy frame as well as yellow; a hint target has a double frame; another square holding the same number gets a ring; a wrong number is slashed as well as red; a number-pad key shows a ring (the square holds it), a dot (it is a pencil note there) or a tick (all nine placed); Notes shows a dot when on. Every control carries an accessibility name; the board describes the selected square ("Row 4, column 4. Empty. Cage total 17.").

## Layout
Header (book, board label, three round keys: books, "?", Menu), the table (as wide as the screen), one strip shared by the status line and the set tray, Undo / Redo / Notes / Hint, the number pad in two rows. The tray and a long status line are never needed together, so the board never moves. The page is laid out for 414 x 736 and grows; at 375x667 everything is drawn at 91 % (74 % before 1.2.0). The books moved from tabs on the page into the books sheet.

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Place a number | digit pops in 0.18 s | none |
| Key / tool press | short press squash | none |
| Sheet opens | 0.18 s fade | none |
| Cage finished | light runs over the piece, 0.6 s | none |
| Solved | light runs over the table, 1.1 s, then the sheet and confetti | none, sheet at once |

## Audio direction
Kit sounds: soft tap, a place sound, a low error tone, a flourish for a solved board. Sound and Vibration switches are in the menu.

## Copy voice
Short, plain, adult. The status line holds at most 10 words ("34 of 81 filled.", "Lit square is next. Hint again fills it.", "17 = 8+9", "15 = 1+5+9, 1+6+8, 2+4+9 +5 more" (the cage line uses no words, so it reads the same in every language)). No exclamation marks, no praise for routine moves, no brain or health claims. Hint sentences name the rule they use: "This cage totals 7 and the other cells add to 4, so this cell is 3." / "In this row, 5 has no other place to go." / "The cage total 9, with its row, column and box, leaves only 4 here."

## Accessibility
16 px text floor (board totals included), Larger text, High contrast, Reduce motion, 44 pt or larger buttons (the number pad and tools are 52 to 60 px), safe-area insets, undo and redo, keyboard play (arrows, Tab, Enter), a Cage sums switch in the menu, and a "?" sheet with the rules in three drawn steps, a key to every mark and tool, and "Why?" for the last hint.

## Languages
Menus, rules, help, hints, coach lines and accessibility names come from `i18n/ui/<locale>.json` (75 locales, 172 strings), built into `i18n/strings.csv` by `tools/i18n_build.py`. The menu has a Language row ("Device language" first, then native names); the choice is saved with the game. Non-Latin scripts use device fonts with explicit fallbacks; Chinese uses bundled Noto Sans SC/TC subsets made by `tools/make_cjk_fonts.py` (OFL). Every translation is a machine draft, native review pending. Known gap: row/column/box names drop into hint sentences without grammatical case, which reads awkwardly in languages with noun cases or gender (for example bg, cs, et, fi, it, lt, ru, sv). `tests/test_locales.gd` checks every locale for missing keys, English leakage, overflow at 375x667 and 414x896 (Larger text on and off) and glyph coverage.

## Events
| Event | Trigger | Feedback |
| --- | --- | --- |
| Select square | tap or arrow keys | highlighter, row/column/box tint, cage sums line |
| Place number | number key | digit pop, place sound, light haptic |
| Note toggled | number key with Notes on | pencil mark, pad dot |
| Refused move | number with no square selected, a note on a filled square, erase on an empty one | low tone, one status line |
| Wrong number | Check as I go, or a full wrong board | slash and red |
| Hint (1st tap) | Hint | double frame and lit squares, "Why?" in the help sheet |
| Hint (2nd tap) | Hint again | fills the number |
| Set crossed out | tap on a set | red stroke, pad marks change |
| Ruler | finger along a row, column or box | rest dims, squares framed, sum in figures |
| Undo / Redo | tool keys | previous or next state, notes included |
| Board solved | last correct number | seal, solve sound, solved sheet; milestone line at 10/25/50 and all 60 |
| Today's board solved | last correct number | solved sheet with "Back to the journey" |
| Language changed | Menu > Language | screen rebuilt in the new language |

## Known limits
- 1.2.0 has not run on any phone. No player has seen it. No rival was played side by side.
- Return nudges and a backup or export of progress are still missing (`AGENTS.md` asks for both).
- Dots and Operators have not been played by anyone outside the build: no device run, no players, no native review of their text. Demand is not validated.
- The review request is wired on the game's side, but the native iOS and Android plugins are not built, so it never appears yet.
- Boards after number 60 are dealt when opened: up to about 1 s on an M4 Mac, longer on an old phone (not measured).
- Every Easy Dots board uses the simplest reasoning step only; they differ by how many numbers they start with.
- Pencil notes are 12 to 13 px (10 to 11 before 1.2.0), below the 16 px floor every other text meets.
- On the smallest phones a square is about 37 pt. In Burmese with Larger text it is about 32 pt there.
- The ruler needs a finger or a mouse: it cannot be used with the keyboard or a screen reader. Hints name the same sums in words.
- The first number of a few Expert boards needs a line of thought of up to 29 steps.
- The 81 squares are one drawn control, not 81 buttons: squares are 40 pt wide at 375, under the 44 pt button floor, and a screen reader hears the selected square's description but cannot step square by square.
- Difficulty is a hardness score (cage sizes, given squares, hidden-single and combination steps) tuned on generated boards; Hard is harder than Easy on average but all boards fall to the same logic, none needs the 45 rule or a guess.
- Not benchmarked against a competitor, not tested on a real device or with players. Age fit is not validated.
