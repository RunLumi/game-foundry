# Half Turn — design brief

Store name **Half Turn: Galaxies Puzzle**; bundle and package `com.streamentry.halfturn`; version 1.0.0, build 1. Idea IR-114 (Tentai Show / Galaxies), rank 64 of the queue. **Demand not validated. Age fit not validated.**

Skills: none of the packaged game skills was loaded for this build; the repo's briefs and the shared gates were used.

## Brief
- **Player and job.** An adult of 40 or older who likes one quiet logic puzzle at a time and knows Galaxies from a puzzle magazine or from a collection, but finds drawing thin walls between small squares with a finger tiresome.
- **Search phrase.** "galaxies puzzle" (US, en-US); second "spiral galaxies puzzle". Search volume: unknown.
- **Desk screen, Apple US, 2027-01-01** (Apple's search API; nothing installed or played). Every direct rival for both phrases is tiny: few people have rated any of them. That may mean few look for the puzzle by this name.

| Rival | Ratings, average | Last update |
|---|---|---|
| [Spiral Galaxies Puzzle](https://apps.apple.com/us/app/spiral-galaxies-puzzle/id1519403356) | 12 at 4.8 | 2022-04-13 |
| [Galaxies: Spiral Puzzle](https://apps.apple.com/us/app/galaxies-spiral-puzzle/id6844882891) | none | 2026-12-27 |
| [Galaxies – Spiral Symmetry](https://apps.apple.com/us/app/galaxies-spiral-symmetry/id6791076838) | none | 2026-11-29 |
| [Daily Galaxies: Logic Puzzle](https://apps.apple.com/us/app/daily-galaxies-logic-puzzle/id6777928966) | none | 2026-09-23 |
| [Simon Tatham's Puzzles](https://apps.apple.com/us/app/id622220631), free collection with Galaxies in it, the strongest free alternative | 252 at 4.79 | 2020-09-21 |

Grossing rank and downloads: unknown. Prices and in-app purchases of the rivals: not read.

- **What comes back in the low reviews: unknown.** Apple's public review feed returned no reviews for the two rivals that have ratings (US and GB, 2027-01-01). So there is no observed complaint, only our own reading of how the puzzle is usually played on a phone: walls are drawn on the thin lines between squares, and a region is only right when the player has kept it symmetric by hand.
- **Our intended advantage (hypothesis, untested).** (1) No lines to draw: tap a pin, tap a square, and the twin square fills in by itself; measured in code, a paper of n squares outside the pin takes n/2 taps and can never be lopsided. (2) Squares, not edges, are the targets: 44 points or more on a phone 375 points wide. (3) Exactly one answer for every board, checked by two separate searches. (4) A hint in three steps that gives a reason where there is a simple one. (5) All 180 boards are open; no ads.
- **Where we trail:** 180 boards against generators that never run out (Simon Tatham's collection makes any size on demand); 7 by 9 is our largest board; iPhone only; no ratings, installs or player evidence.
- **Stop condition.** Fewer than 50 first downloads 60 days after going live: do not expand.
- **Standalone or suite.** Shikaku Garden is the closest sibling: it also cuts a grid into regions, but into rectangles by their area numbers. Nothing of ours is about symmetry or has squares that arrive in pairs. Settings, saving, languages and sheets share code with our other games (this one was started from Wake the Cat's shell), so a 4.3(a) rejection is possible.
- **Passed over in the queue on 2027-01-01:** rank 63, Carrom: Carrom Pool has 63,000 US ratings, and how a flick feels cannot be judged without a phone (as for 48, 53 and 58 before). Earlier ranks: see `games/rooftop-two/DESIGN.md`.

## Design thesis
**A rule you can pin to a wall.** "Symmetric under a rotation of 180 degrees" is a sentence; a piece of paper held by one pin, which you could spin half round without anybody noticing, is a thing. Every rival draws dots and lines in space; this is cork, paper and drawing pins.

**Signature interaction:** the twin. Every square you lay brings the square on the other side of the pin, with a short white line between the two.

**Signature moment:** when the cork is covered, every paper makes its half turn and lands exactly as it was.

**Unconventional choice:** the player cannot make an asymmetric region at all. The rule that is hardest to keep by hand is kept by the game, so what is left is the actual puzzle: which pin gets which square.

**Recognisable with name and color hidden:** a framed cork board, rectangles and S-shapes of paper with dark edges, a round pin with a highlight in each.

## Rules as built
- A board of squares and some pins. A pin sits in a square, on the line between two, or on the corner of four; those squares are its paper from the start and stay.
- Every square must end up on exactly one paper. Every paper has exactly one pin, is in one piece, and looks the same after half a turn round its pin.
- Tap paper: its pin is chosen. Tap bare cork: the chosen pin gets that square and its twin. Tap a square of the chosen paper: it and its twin go back to cork. Pull a finger from a paper across squares: they are laid as it goes.
- A square cannot be laid when its twin would be off the board or when it or its twin lies under another pin; the game says which.
- Laying a square that another paper has takes it, and takes its twin out of that other paper.
- A piece of paper that does not hang together with its pin is hatched, and the sentence says so. It is allowed while working.
- Done when the cork is covered and no piece is loose.

## Boards
180, thirty of each size: Tickets 5×5, Postcards 6×6, Letters 6×7, Posters 7×7, Maps 7×8, Plans 7×9.
`tools/boards/make_boards.py` (Python, fixed seed, about two minutes) grows random symmetric papers and keeps a board only when an exhaustive search finds exactly one answer, at least half of the squares are bare cork at the start (median 61 to 65 % by size), at most a third of the papers are only the squares under their pin, and there is enough to lay: at least 7 pairs on the smallest boards and 17 on the largest. A first version with more pins left most of each board covered before the first tap; the reviewer caught it. Inside a size the order is: squares still open after the simple rule "only one pin has room" has been applied as often as it helps, then the size of the search. The first ten of each size fall to that rule alone, as the game applies it (no reasoning about pieces hanging together). That is a guess at how hard a board feels; nobody has played them.
`tests/test_board.gd` solves every board again with the game's own search (`scripts/board.gd`, written apart from the tool) and checks that no board comes twice, also not turned or mirrored.

## The hint
Compares with the only answer. A square on the wrong paper is named first; asked again, it is taken away. Otherwise: first a square ("Which pin can reach this square and its twin?"), then its pin, then the paper is laid (Undo takes it back). When every other pin is ruled out by what lies on the board, the second step says so, and "?" shows the reason under "Why?". A board on which the hint laid or took a square gets a check mark instead of a pin. Free, no limit.

## First 30 seconds
Straight onto the first board: four pins, and all of the paper follows from "only one pin has room". "Tap a pin, then an empty square beside it. Watch its twin." One pin and one square that go together are ringed until something is laid. The second and third boards say the other two halves of the rule and are ringed the same way.

## Layout (320x568 to 430x932)
Title and board name; all boards, "?" and Menu. Under them one sentence, two lines reserved: what the board wants is said above it. The board fills what is left. Below it hint, undo, bare board; beside them the chosen paper, or Next board. Nothing scrolls. Squares are 44 points or more on a phone 375 points wide (7 across: 50).

## Visual system
- **Pin board:** cork with grain, a wooden frame, flat paper with a dark edge and a small shadow, round pins; all drawn by code (`scripts/art.gd`), no picture files. Buttons are labels: nearly square corners, a shadow edge below.
- **Type.** Vollkorn 800 for titles, Sofia Sans for everything else. SIL OFL. The pairing is Wake the Cat's; the palette is not. 16 px floor, 18 px running text.
- **Palette.** Daylight: wall #F1E9DA, ground #FBF6EC, ink #1F2A33, teal #0E6464 for the main button, cork #C9975E in a frame #6E4A2B, pin #D8362A; papers #FFF1A6, #FFC6BE, #BCE1F5, #CBEABD, #E2CFF5, #FFD7A3. Lamplight: wall #1A2129, ink #F7F0E3, amber #F2B84B, cork #7C5C3B.
- **Tokens:** `scripts/palette.gd`; `tests/test_looks.gd` holds the limits in both looks. Six papers; two that touch in the answer never share one (`tests/test_board.gd`).
- Daylight and Lamplight: the same board on a pale wall or a dark one.
- Nothing by color alone: papers are separated by dark edges, the chosen pin has a ring and its paper a heavier edge, a loose piece is hatched.

## Motion and sound
New paper grows in within a sixth of a second; a white line joins a square and its twin and fades; at the end every paper turns half round in 0.9 s. Short sounds and pulses of the shared kit. Reduce motion: everything is simply there. State never waits for animation.

## Copy voice
Somebody tidying a notice board who says what they see. Never "wrong", never "hurry".

## Text on the play screen
One sentence of at most 14 words. Counted by `tests/test_help_sheet.gd`.

## Help sheet
Four drawn steps, a key of every mark and button, "Why?" for the last hint, three notes.

## Nudges
Rules and 40 lines in `scripts/nudges.gd`; no native bridge, so nothing is asked or sent and the switch stays hidden. What is unusual: they speak for the board that was left, as if the pins had opinions. The lines have not been read by a person.

## Icon direction
One S-shaped paper on cork with its pin, caught a little way into its half turn. Drawn first by the game's own code (`art/`, `store/assets/half-turn/concepts/icon-a.png`), then painted over as real card and cork by Codex (`icon-d.png`, the icon in use).

## Screenshot story
1 a board half covered, with an S-shaped paper in the middle 2 the twin 3 the hint with its reason 4 a finished board 5 180 boards 6 a board of the largest size by lamplight 7 help 8 larger text. Pictures 1, 4, 6 and 8 show boards with papers that are not rectangles, because those show what the puzzle is.

## Data
No account, ads or purchases. Paper, finished boards and settings stay on the device; copy and restore as text. Builds with configuration send the shared anonymous usage statistics (switch in the Menu).

## Not doing
Coins, lives, stars to unlock, streaks, a clock, a daily that can be missed, drawing walls by hand.

## Known limits
Laying a square whose twin lies on another paper takes that square and its partner from the other paper without a word (Undo brings them back). A tap on the chosen paper removes a pair, also when the player only wanted to look. "Take all paper down" on a finished board cannot be undone. The sentence "You never have to guess" means that one answer follows from the pins; the later twenty boards of each size need looking ahead. iPhone only on Apple; on tablets the page is a phone page. Undo starts empty after a restart. No generator in the app: 180 boards and no more. On a phone 320 points wide squares of the 7-wide boards are 42 points, 40 with Larger text. VoiceOver and TalkBack: not tried; every square is a button with a name.

## Events for a later measurement
Only the shared kit's allowlisted events are sent (app opens, sessions, active days). Useful later, not built: board finished, hint level used, size opened.
