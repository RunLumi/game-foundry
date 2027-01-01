# Kropki Pairs: design (1.1.0)

> **Telemetry:** store builds send minimal first-party usage statistics, on by default, with a switch in Settings; builds without configuration send nothing. See [the policy](../../docs/TELEMETRY.md).

## Promise and signature
Kropki that one plays with the hands: no keypad, no empty squares. **Signature: amber that clears.** Every row is a string of beads that already holds all its numbers, in the wrong order. A bead is cloudy while something around it is wrong. When all is right the light comes through, and one sees what the amber holds: a fern, a gnat, a feather.

**Why swapping.** Our Killer Sudoku Table has 9×9 "Dots" boards with a keypad and notes. This game must not be the same again, so it is a different activity: reorder, not fill in.

**Audience:** adults 40+ who like number puzzles. Age fit and demand are not validated.

## Rules
Boards from 4×4 to 7×7. Every row always holds 1 to n, each once. To reach: no number twice in a column, and every pair of neighbors true to its mark: **white pearl** one apart, **black pearl** one is double the other, **no pearl** neither. 1 beside 2 fits both pearls and shows one of them. Two beads of one row swap; beads with silver ends are right from the start and stay.

## Boards
| Book | Size | Boards | |
| --- | --- | --- | --- |
| Easy | 4×4 | 60 | 58 boards of 1.0 (every dot now shown) and 2 new ones |
| Medium | 5×5 | 140 | new |
| Hard | 6×6 | 150 | new |
| Expert | 7×7 | 100 | new |
| Days | 5×5, 6×6, 7×7 | 40 + 60 + 40 | Mon-Tue 5×5, Wed-Fri 6×6, Sat-Sun 7×7; no repeat within 20 weeks |

- `dev/make_boards.py` makes them and keeps only boards that its solver finishes by reasons; `logic.gd` is a second solver, `rules.gd` counts answers by plain search (`test_logic*.gd`). No two boards are the same under turning and mirroring.
- In each book of 5×5 and up the effort climbs evenly and every tenth board is the easiest of its ten. Early boards have more silver ends, from the middle of a book on only those a board needs, often none.
- At the start at most one loose bead of a row is already right.

## Reasons (`logic.gd`) and hints (`hints.gd`)
Only tied beads and silver ends count as known: what hangs loose proves nothing. Five kinds: one number left; one place left in a line; a mark rules numbers out; three places in a row must fit together; two or three places share as many numbers. A hint is a short line of thought to the next bead, one sentence for each press, places ringed; the press after the last thought puts the bead in its place and ties it. More than six thoughts are cut to the last five, and the hint says so. "?" keeps the words.

## Page
Header (name, ?, menu) · book and board · ten beads on a string for the ten boards around this one · board · two rows of text that never move the board · Undo, Knot, Hint. Nothing scrolls in normal text from 360×640 up; places and keys are at least 44. Base size 375×667, so 17 px is 17 pt on the smallest phone.

Tap a bead, tap another one of its row: they swap. Or pull a bead along its string. The row of the chosen bead lights up, because only there it can go. The text names what is wrong around the chosen bead, never what would be right. After a board it tells the swaps and the shortest way, without judging.

## Color (`palette.gd`, checked by `test_colours.gd`)
| Use | Hex |
| --- | --- |
| Page, keys: sea fog | `#DCE7E7`, `#F4F9F8` |
| Ink, quiet ink | `#0E242C`, `#3A5660` |
| Deep water: title, Next, switch on | `#0B5266` |
| Tray: wet slate; row of the chosen bead | `#17343E`, `#2A5360` |
| Gold: a right pearl | `#FFC44D` |
| Broken ring: a pearl would be needed | `#FF9C82` |
| Number on amber | `#2A1503`, at least 7:1 on every point of every bead's middle |

Nothing is said by color alone: cloudy beads are veined, clear ones have a window of light, an inclusion and a glow; white and black pearl differ in lightness and rim; a right pearl has a ring; a missing one is a broken ring; silver ends and knots have shapes.

## Type
Piazzolla (title, numbers on the beads) and Commissioner (everything else), both SIL OFL 1.1; no other game here has this pair. Chinese from Noto Sans SC/TC subsets.

## Motion
| What | How long | Reduce motion |
| --- | --- | --- |
| Two beads swap, one over, one under | 200 ms | at once |
| A bead clears | 450 ms | at once |
| Light runs over the finished board | 1100 ms | none |
| Next board slides in | 280 ms | none |

## Sound and voice
Wooden clips from Kenney (CC0): tap, place, chime for a bead that clears. No sound for mistakes: cloudy is the normal state. Copy: short, plain, a little dry. No praise for speed, no streak pressure.

## Art
Beads are drawn by `dev/make_beads.py` (numpy; nothing from outside). The live icon stays (owner's decision); it shows the 1.0 look. Proposal: `store/assets/kropki-pairs/concepts/icon-proposal.png`.

## Not doing
Timer, lives, coins, ads, purchases, accounts; a limit on swaps; notes; 9×9 (that is Killer Sudoku Table). Still missing: return nudges, backup and export of progress.
