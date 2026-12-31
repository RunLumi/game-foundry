# Cage Hearth: design (1.1.0)

> **Telemetry:** store builds send minimal first-party usage statistics, on by default, with a switch in Settings; builds without configuration send nothing. See [the policy](../../docs/TELEMETRY.md).

## Promise and signature
Calcudoku that never needs a guess, on the tiles of an old stove. **Signature: clay to glaze.** A cage is a slab of dry clay in dark grout. When its numbers make its clue it is fired: it glows, then stands there glazed with a relief of its own. A finished board is a tiled wall.

**Audience:** adults 40+ who like number puzzles. Age fit and demand are not validated.

## Rules
Boards from 4×4 to 7×7. Each row and column holds 1 to n once. Each cage (1 to 4 squares) makes its clue: + sum, × product, − difference and ÷ quotient (two squares only), or the number itself (one square). Numbers may repeat inside a cage, not in a row or column. No × clue above 420 in the new books.

## Boards
| Book | Size | Boards | Source |
| --- | --- | --- | --- |
| Easy | 4×4 | 130 | the boards of 1.0 in their old order (`level_factory.gd`) |
| Medium | 5×5 | 100 | `level_books.gd` |
| Hard | 6×6 | 150 | `level_books.gd` |
| Expert | 7×7 | 100 | `level_books.gd` |
| Days | 5×5, 6×6, 7×7 | 40 + 60 + 40 | Mon-Tue 5×5, Wed-Fri 6×6, Sat-Sun 7×7; no repeat within 20 weeks |

- Made by `dev/make_boards.gd` (only boards that `logic.gd` finishes), chosen by `dev/pick_boards.py`: even spread of the score, every tenth board the easiest of its ten. Two plain searches, one in Python and one in `rules.gd`, confirm one answer each.
- Boards 56, 112, 119 and 126 of the first book could only be finished by trying. One square of each became a cage of its own; the answers did not change.
- The plan of the first book (ideas, breathers, symmetry) is still checked by `test_level_plan.gd`, `test_breathers.gd`, `test_level_symmetry.gd`.

## Reasons (`logic.gd`) and hints (`hints.gd`)
Six kinds: a cage of one square; one number left for a square; one place left in a line; the clue rules numbers out; a cage needs a number in one line; two or three squares share as many numbers. A hint is the shortest line of thought to the next number, one sentence for each press, the squares ringed; the press after the last thought fills in the number. "?" keeps the whole line. `test_thoughts.gd` replays the thoughts with nothing but what was said before.

## Page
Header (name, ?, menu) · book and board · ten tiles for the ten boards around this one · board · two rows of text that never move the board · numbers 1 to n · Undo, Notes, Erase, Hint. Nothing scrolls in normal text from 360×640 up. Squares and keys are at least 44. Base size 375×667, so 17 px is 17 pt on the smallest phone.

The rows of text show, in this order: the hint, what is wrong, the first lesson (board 1 only), the number sets of the chosen cage (can be switched off).

## Color (`palette.gd`, checked by `test_colours.gd`)
| Use | Hex |
| --- | --- |
| Page, keys | `#F1E6D6`, `#FCF6EB` |
| Ink, quiet ink | `#2A1813` (at least 7:1 on every ground), `#66473B` (at least 4.5:1 on clay and page) |
| Ember: title, switch on, Next | `#9E3517` |
| Clay | `#E3CDB4`, `#DDC5AA` |
| Grout | `#3A231B` |
| Glazes | celadon `#9CCBA9`, honey `#F0B95A`, sky `#93C4DB`, rose `#EE9F88`, cream `#F6E3A6`, lilac `#C9B3DE` |
| Wrong | `#A5160F` |

Nothing is said by color alone: each glaze has its own relief (leaves, sun, waves, rosette, lozenge, star), a wrong number has a line and a cross, a begun board is half filled. Cages side by side never share a glaze.

## Type
Vollkorn (title) and Sofia Sans (everything else), both SIL OFL 1.1; no other game here has this pair. Chinese from Noto Sans SC/TC subsets.

## Motion
| What | How long | Reduce motion |
| --- | --- | --- |
| A cage is fired: clay, glow, glaze | 550 ms | glazed at once |
| Light runs over the finished board | 1100 ms | none |
| Next board slides in | 280 ms | none |

## Sound and voice
Wooden clips from Kenney (CC0): tap, place, chime for a fired cage, soft low tone for a fault. Copy: short, plain, a little dry. No praise for speed, no streak pressure.

## Icon
The live icon stays (owner's decision). A proposal that shows the new tiles: `store/assets/cage-hearth/concepts/icon-proposal.png`.

## Not doing
Timer, lives, coins, ads, purchases, accounts; the brand name of this puzzle type; boards that need trial and error. Still missing: return nudges, backup and export of progress.
