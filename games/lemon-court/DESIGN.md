# Lemon Court — design brief

Store name **Lemon Court: Rummy Tiles**; bundle and package `com.streamentry.lemoncourt`; version 1.0.0, build 1. Idea IR-237 (tile rummy, offline), rank 32 of the queue. **Demand not validated. Age fit not validated.**

Skills: none of the packaged game skills was loaded for this build; the repo's presentation and new-title briefs and the shared gates were used.

## Brief
- **Player and job.** An adult of 40 or older who knows tile rummy from the kitchen table and wants a round alone, offline, without a clock, coins or advertisements.
- **Search phrase.** "rummy tiles" (US, en-US); second "tile rummy offline". Search volume: unknown.
- **Desk screen, Apple US, 2027-01-01** (Apple's search API and public review feed; nothing installed or played). For "rummy tiles", eight of the first ten results have under 1,000 ratings. For "tile rummy offline" most of the first ten are card games.

| Rival | Ratings, average | Read |
|---|---|---|
| [Rummikub](https://apps.apple.com/us/app/id1015322991), the leader | 14,410 at 4.35 | 600 reviews, 348 with 1 to 3 stars |
| [Rummy Club!](https://apps.apple.com/us/app/id1369221126) | 2,126 at 4.84 | 88 and 30 |
| [Rummy World](https://apps.apple.com/us/app/id1149825692) | 591 at 4.24 | 228 and 136 |
| [Rummy Offline](https://apps.apple.com/us/app/id1108011339) | 65 at 2.18 | 84 and 74 |
| [Pup Rummy](https://apps.apple.com/us/app/id641451252) | 103 at 4.47 | 128 and 37 |

Reviews from the US, GB, CA and AU feeds, up to three pages each. Versions seen: 4.14.18, 1.96.0, 5.49, 2.2.7, 2.5.3. Grossing rank and downloads: unknown.

- **What comes back in the low reviews** (read, not counted by a tool): the game freezes in the middle of a round (Rummy Offline above all); advertisements between or during rounds and coins that run out; "rigged", 20 or 30 tiles taken without a play; a clock that ends the turn and wipes legal moves; tiles that will not stay where they are put.
- **Our intended advantage (hypothesis, untested).** (1) The game knows every play there is, exactly, and says so before a tile is taken, so "I can never play" gets an answer in the moment. (2) A finished bag can be played again from the winner's seat, so "they get the better tiles" can be tried out. (3) No clock, and every step can be taken back. (4) Four marks beside four colors. (5) No ads, coins or purchases.
- **Where we trail:** no play against people, online or on one phone; no iPad layout; ratings, installs, any player evidence. The leader owns the name people know.
- **Stop condition.** Fewer than 50 first downloads 60 days after going live: do not expand.
- **Standalone or suite.** Gin Rummy Table is a card game of drawing and discarding for two; the play here is rearranging a shared table, which no other game of ours has. Settings, saving, languages and sheets share code with our other games, so a 4.3(a) rejection is possible.
- **Passed over in the queue on 2027-01-01:** 11 and 14 (overlap, see the run log of Whimwood), 12, 13, 16 and 20 (modes or suite entries), 17 Rubber Bridge (its own first question is a test with experienced players before a partner is built), 18 Anagram Wheel (overlaps Vowel Garden and Word Square Studio; dictionary rights open), 23 Memory Match (no advantage we could measure; leader has 10,720 ratings), 24 Suguru (Ripple Rooms has nearly the same grid and rule), 28 Color by Number (art for hundreds of pictures), 29 Cryptic Crossword Coach (English only, needs a setter), 31 Fillomino (another number grid; Apple rejected Kropki Pairs, Cage Hearth and Killer Sudoku Table 1.1.0).

## Design thesis
A stone table under lemon trees in the late morning, and glazed tiles that click. **The tile is the whole design:** cream glaze, a heavy lower edge, a big number and a painted mark. The joker is a lemon.

**Unconventional choice:** the game tells you when you are about to miss a play. Others hide it.

**Recognisable with name and color hidden:** fish, sun, leaf and star under the numbers, a lemon for the joker, three painted ceramic animals for the others.

## Rules as built
- 106 tiles: 1 to 13 in four colors, twice, and two lemons. 14 each. Two to four at the table.
- Groups: three or four of one number in different colors; three or more in a row in one color, 1 only low. A lemon stands for any missing tile and shows which one.
- The first play must add up to 30 from the hand alone, and leaves the groups of the others as they are. The menu can switch this off from the next round. A lemon counts as the tile it stands for.
- After that the whole table may be rebuilt, as long as every group is whole at Done, at least one tile comes from the hand and no tile of the table goes back into the hand. A lemon on the table may be moved like any tile. (Some house rules ask that a freed joker be used at once; here everything on the table must be used anyway.)
- No play: take one tile. When the bag is empty: pass. When everybody has passed in a row, the lowest hand wins; equal hands share.
- Points: the others lose what they still hold (lemon 30, other tiles their number), the winner gets it.
- The bag is mixed once, before the first turn. The first round of a new player is always the same bag (three 12s in the hand), so that everybody can begin at once; the store text does not say that it is a chance bag.

## The solver
`scripts/solver.gd` goes through the numbers 1 to 13 once and keeps, for every state of open runs and used lemons, the best way there. It is exact: `tests/test_solver.gd` compares it with trying every split on 580 small hands. The idea is known from the literature; the code is ours. On this Mac a table of about 65 tiles takes 0.2 s on average and up to about 0.9 s; it runs in a worker thread. On a phone: not measured.

## The others
Each gets the table, its own hand and whether the bag is empty, nothing else (`scripts/seat.gd`). All lay what they see at once; nobody hoards.
- **Pia**, a hen: groups from her hand and tiles at the ends of groups.
- **Otto**, a goat: also takes one group at a time apart.
- **Nera**, a cat: every play there is; keeps a lemon until two more tiles go with it, or few tiles or no bag are left.

Eight rounds each: Otto beat Pia 6 to 3 (one shared), Nera beat Otto 7 to 1 and Pia 8 to 0. How they feel to a person: unknown. Rounds of two are long, about 60 turns each when nobody is strong.

## First 30 seconds
Straight onto the table against Pia. "Choose three or more tiles that go together, worth 30 or more." Three 12s; tap, tap, tap, table, Done.

## Layout (320x568 to 430x932)
The others with a face and their number of tiles, "?" and Menu. The table: groups in rows, tiles 52 to 35 wide, scrolling only when they still do not fit. One sentence, two lines reserved. The hand in two or three rows of 45 by 57; pushed sideways when there are more than fit. Sort, Undo, Hint and the main button; when a round is over, Hint becomes Results, and the same bag stays open to be played again until the next round is dealt.

## Visual system
- **Type.** Yeseva One for titles, Sofia Sans for everything else, 800 for the numbers. SIL OFL. No other game here pairs these. 16 px floor, 18 px running text.
- **Tokens:** `scripts/palette.gd`; `tests/test_looks.gd` holds the limits in both looks. The tiles stay cream in the evening look.
- Rings: brown for chosen, yellow for laid since your last turn or hinted, blue for the tile just taken. Dashed line: a group that is not finished.

## Motion and sound
Tiles glide to new places, so that a rebuilt table can be followed. Five short sounds and pulses of the shared kit. Reduce motion: no gliding, no confetti. State never waits for animation.

## Copy voice
Somebody who sits at the table with you: brief, dry, never "wrong", never "hurry". A refusal always says what is missing.

## Text on the play screen
One sentence of at most 14 words, three buttons with words, numbers. Counted by `tests/test_help_sheet.gd`.

## Help sheet
Four drawn steps, a key of every mark and button, four notes. A hint shows the tiles and lays them, so there is no "Why?".

## Nudges
Rules and 40 lines in `scripts/nudges.gd`; no native bridge, so nothing is asked or sent and the switch stays hidden. What is unusual: the furniture and the animals talk about each other, not about the player. The lines have not been read by a person.

## Icon direction
One thick glazed tile with a big painted lemon on cobalt blue. No text.

## Screenshot story
1 a table in full play 2 the warning before a missed play 3 a hint 4 the lemon 5 the end of a round and the same bag again 6 a full table 7 evening 8 larger text.

## Data
No account, ads, purchases or online play. Round, results and settings stay on the device; copy and restore as text. Builds with configuration send the shared anonymous usage statistics (switch in the Menu).

## Not doing
Clocks, coins, streaks, chat, health claims, play against people in 1.0.

## Known limits
With VoiceOver, TalkBack or a keyboard single tiles cannot be chosen; a round can be played with Hint, Done and Take a tile alone. Tiles on the table are narrower than 44 points (35 to 52); a wrong tap costs nothing, a second one puts the tile down. iPhone only on Apple; on tablets the page is a phone page.

## Events for a later measurement
Only the shared kit's allowlisted events are sent (app opens, sessions, active days). Useful later, not built: round finished (company, winner), warning shown and heeded, same bag played again.
