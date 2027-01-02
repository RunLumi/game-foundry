# Farkle Table: design

Store name **Farkle Table: Scorekeeper**; bundle and package `com.streamentry.farkletable`; version 1.1.0, build 10. **Demand, age fit and retention not validated.**

**Promise.** Farkle as your family plays it: on the phone, or with the real dice and the phone as the score sheet.

## Why this version
- **Player and job.** An adult of 40 or older who knows Farkle from a kitchen table. Two jobs: a game in between, and adding up when real dice are on the table.
- **Evidence, 2027-01-02** ([review](../../docs/research/aso-daily/20270102.md)). "farkle scorekeeper" is Apple's first suggestion for "farkle"; nine of its first ten US results have 300 ratings or fewer. Of 353 low reviews of 23 rivals, 73 name ads, 70 the dice or the odds, 57 crashes or lost games, 30 the rules.
- **Our answer.** House rules for everything; dice that can be checked; an account of luck and choices; a score sheet that does the sums.
- **Where we trail.** Ratings, years, play against people elsewhere, iPad layout, any player evidence. No rival was installed.
- **Stop.** See `docs/discovery.json`.

## The one unusual thing
**The score is kept on a paper pad, and the pad does both jobs.** In a match the computers write on it; with real dice you do. `scripts/paper.gd` draws it: one column each up to four players, one line each from five to eight; ink for points, a red dash for a farkle.

## Rules (`scripts/rules.gd`)
Ten settings: goal, opening score, last turn for the others, three ones, four to six alike (one more triple, twice as much, or flat 1,000/2,000/3,000), straight, three pairs, two triplets, four alike and a pair, three farkles in a row. "Table rules" are those of 1.0; "Bonus rules" are the other common set. The best way to count the chosen dice is always taken. A tie in the last turn goes to whoever reached the goal first. Rules apply to the next match; a match or pad in progress keeps its own.

## Dice (`scripts/dice.gd`)
Every die is a function of the match's seed (from the device's cryptographic source), the chair, the turn, the roll and its place. Nothing that happens in the match changes it. "Same match with the dice of …" exchanges two chairs and counts in no record. The fair-dice page counts every die and compares farkles with the exact chance of each roll.

## What a turn is worth (`scripts/odds.gd`)
Exact, by working back from large turns to small ones over all rolls and choices: 579.6 points under table rules, 542.1 under bonus rules. Near the goal points beyond it count for nothing; in the last turn only passing the leader counts, and the hint gives that chance. Three farkles in a row are left out of the sum, because that loss hangs on earlier turns.
- **Hint:** first press points and explains with the number that decides, second press takes those dice. It never rolls or banks.
- **Account:** points = average turns + what the dice brought − what the choices gave away. Exact, tested. The last turn for the others is not in it.

## Computers (`scripts/match.gd`)
Cora stops early (350), Sam takes some risk (550), Ben rolls on (800); Vera plays the exact odds. Nobody sees a die before it is rolled. Matches to 10,000, 60 each: Vera beat Cora 45, Sam 44, Ben 46; Sam beat Cora 36; Ben and Sam 30 to 30.

## Score sheet for real dice (`scripts/pad.gd`)
One to eight names. Tap the dice set aside in this roll, "Next roll", the next ones, then Bank or Farkle. Or type the points. 60 steps can be taken back, also after a restart. The finished sheet can be copied as text.

## Look
| Token | Hex | Use |
|---|---|---|
| `FELT`, `FELT_DEEP` | `#1F4A3A`, `#163829` | table; sheets and dark keys |
| `WALNUT` | `#5B3B26` | tray, frame of sheets |
| `PAPER`, `PAPER_INK`, `RED` | `#FBF3DC`, `#22302A`, `#A3261A` | score sheet; the one on a die |
| `BRASS` | `#D8B26A` | the key that goes on, a kept die, the active player |
| `HINT` | `#F2C14E` | the hint, always with a pointer |
| `IVORY` | `#FFF8EA` | text, second key |

Alegreya 700 (numbers, titles) and Figtree 500/650 (words), both SIL OFL. Alegreya also draws Greek and Cyrillic for Figtree; Chinese uses cut Noto Sans SC/TC; other scripts the device's fonts. The dice are our own 3D model (`tools/dice_model.gd`), rendered by `tools/render_art.gd` into one sheet of 18 pictures; the store art uses the same model.

**Play screen:** name, "?", Menu; Play / Score real dice; paper; tray with this turn; dice; one line of text; hint, Bank, Keep and roll. At most 30 words. Nothing is said by color alone: kept dice rise and get a ring, hinted ones a pointer, dice without a score go dark.

**Motion:** dice roll 0.6 s, scores run up 0.6 s, a computer's step 0.62 s ("Skip ahead" ends it). The state is right at once. Reduce motion: everything stands at once. Sounds: the kit's CC0 clips.

## Voice
A friendly person at the table. Plain numbers ("3 dice miss 28 times in 100"), no praise, no pressure, no gambling words.

## Not met
Return nudges. Native review of 74 languages. Physical devices, players.
