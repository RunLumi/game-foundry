# This Big — design brief

Store name **This Big: Liar's Dice**; bundle and package `com.streamentry.thisbig`; version 1.0.0, build 1. Idea IR-203 (liar's dice against computer players), rank 47 of the queue. **Demand not validated. Age fit not validated.**

Skills: none of the packaged game skills was loaded for this build; the repo's briefs and the shared gates were used.

## Brief
- **Player and job.** An adult of 40 or older who knows liar's dice from a family table or a pub and wants a game alone, offline, without coins, advertisements or strangers.
- **Search phrase.** "liars dice" (US, en-US); second "liar's dice offline". Search volume: unknown.
- **Desk screen, Apple US, 2027-01-01** (Apple's search API and public review feed; nothing installed or played). For "liars dice", eight of the first ten results have under 1,000 ratings.

| Rival | Ratings, average | Reviews read, 1 to 3 stars |
|---|---|---|
| [Liar's Dice Online Multiplayer](https://apps.apple.com/us/app/id773491532), the leader | 1,438 at 4.61 | 234, 104 |
| [VIP Liar's Dice](https://apps.apple.com/us/app/id649534860) | 20 at 2.55 | 19, 12 |
| [Pirate's Dice](https://apps.apple.com/us/app/id1065559986) | 11 at 2.73 | 7, 3 |
| [Western Liar's Dice](https://apps.apple.com/us/app/id1337633561) | 8 at 3.62 | 5, 3 |
| [Liar's Dice](https://apps.apple.com/us/app/id1056109696) | 7 at 1.86 | 4, 3 |

Reviews from the US, GB, CA and AU feeds, up to four pages each. Grossing rank and downloads: unknown. Only the leader has an audience; the samples of the others are tiny.

- **What comes back in the low reviews of the leader** (the newest 28 read, not counted by a tool): coins that run out and ads to get them back; accounts, coins and purchases gone after an update; lost connections that cost dice; "not random" and suspected bots; no "spot on" call; the rule for ones; waiting while others finish; dice cut off at the edge of the screen.
- **Our intended advantage (hypothesis, untested).** (1) Nothing to lose: no coins, account or connection. (2) The dice can be checked: the log book counts every die that lay under a mug. (3) Others with a character that can be learned: the log book counts how often each of them was caught with a claim that was too big. (4) The size of a claim is seen, not worked out: it is a fish on a ruler as long as all dice, with the likely part tinted. (5) Exactly and wild ones are switches. (6) Out of dice is the end: nobody has to watch.
- **Where we trail:** no play against people, online or on one phone, which is what the leader is for; no iPad layout; ratings, installs, any player evidence.
- **Stop condition.** Fewer than 50 first downloads 60 days after going live: do not expand.
- **Standalone or suite.** No other game of ours is about bluff or hidden information in this way. Farkle Table and Yatzy Veranda are about pushing luck and filling a score sheet with open dice; Shut the Box about sums. Settings, saving, languages and sheets share code with our other games, so a 4.3(a) rejection is possible.
- **Passed over in the queue on 2027-01-01** (entries up to rank 32: see `games/lemon-court/DESIGN.md`): 33 Decade Trivia (hundreds of facts that nobody here can check), 34 Yajilin and 41 Magnets (more logic grids, after three 4.3(a) rejections of number grids), 35, 40, 42, 46 (modes or suite entries), 36 Word Guess (we have four letter games; no advantage we could measure), 37 Pitch and 45 Five Hundred (overlap Spades Table), 38 World Map Quiz (disputed borders have to be drawn country by country), 39 Arrowwords (overlaps Daily Fill-In), 43 Pool (how a shot feels cannot be judged without a phone), 44 Category Grouping (English only, needs a setter).

## Design thesis
**An angler's boast.** "It was this big." Every claim is a fish, and it grows with every person who opens their mouth. When the mugs go up it shrinks to what it was.

**Unconventional choice:** the claim is drawn at its true size against everything that is on the table. Others write "7 × 4" and leave the sum to the player.

**Recognisable with name and color hidden:** the ruler with the fish on it, mugs upside down, three portraits cut in lino.

## Rules as built
- Two to four at the table, five dice each. Everybody rolls under a mug.
- A claim: at least so many dice of one number on the whole table. The next one: more dice of any number, or as many of a higher number.
- Ones count as every number and are then not claimed for themselves (switch).
- Doubt it: with fewer dice than claimed the claimer loses one, else whoever doubted.
- Exactly (switch): right to the die, everybody else loses one; if not, whoever said it does.
- Whoever lost a die begins, or the next one with dice; after a right Exactly the caller.
- The game ends when one is left, or when the player is out of dice.
- House rules left out: the special round of a player with one die, dice won back, halving for ones.
- All dice of a roll come from the seed of the game and the number of the roll (`scripts/round.gd throw()`), before anybody speaks. The seed comes from the device's cryptographic source. The very first game of a new player always begins with the same dice (two wild ones and a five), so that the first claim is a safe one; the store text does not say that it is a chance roll.

## The others
Each gets its own dice, how many dice everybody has and what was said (`scripts/seat.gd view()`), nothing else. They work with exact chances, and with how much they believe somebody who has claimed the same number.
- **Maud** claims what is likely and makes nothing up.
- **Olaf** believes nobody, doubts early, makes something up now and then.
- **Rita** makes something up more than a third of the time.

1,200 games among themselves (`GAMES=1200`): Maud won 535, Rita 364, Olaf 301; claims too big 24, 40 and 27 of 100. How they feel to a person: unknown.

## The hint
Says how often a claim is right and advises the move that is right most often. It knows the player's dice and what was claimed: the chances of dice are exact (tested against every throw of up to five), and somebody who has claimed a number is thought a little more likely to hold it, as Maud thinks. The number shown is the one the advice was made with. Followed blindly it won 46, 36 and 34 of 100 of 500 test games each against one, two and three others. Going by the player's dice alone it won 30, 27 and 14.

## First 30 seconds
Straight to the table with Maud and Rita. "How many dice of one number are on the whole table?" Three fives are set ready, and the player holds them: one tap on Claim, and the game is going.

## Layout (320x568 to 430x932)
Title, log book, "?" and Menu. The table: portraits with what each said last, mugs with the number of dice under them, the board with the fish, the player's dice. One sentence, two lines reserved. Six numbers. Hint, fewer, how many, more. Doubt it, Exactly, Claim; with the mugs up one button, Next roll. Nothing scrolls, nothing is dragged.

## Visual system
- **Linocut:** three inks on oat paper, thick outlines, gouge marks, buttons like printing blocks with square corners and a printed shadow. At night the same print on bottle green.
- **Type.** Oswald for titles, Sofia Sans for everything else, 800 for the numbers. SIL OFL. No other game here pairs these. 16 px floor, 18 px running text.
- **Tokens:** `scripts/palette.gd`; `tests/test_looks.gd` holds the limits in both looks.
- A wild one shows a fish instead of its pip. Dice that count wear a red ring.

## Motion and sound
Mugs lift, dice get their rings one after another, then the fish goes to its true size. Short sounds and pulses of the shared kit. Reduce motion: everything is simply there. State never waits for animation; the bottom buttons are deaf for 0.6 s when their meaning has just changed.

## Copy voice
A dry neighbour on the bench: brief, never "wrong", never "hurry".

## Text on the play screen
One sentence of at most 14 words, at most four words on buttons besides. Counted by `tests/test_help_sheet.gd`.

## Help sheet
Four drawn steps, a key of every mark and button, four notes. The hint explains itself in its sentence, so there is no "Why?".

## Nudges
Rules and 40 lines in `scripts/nudges.gd`; no native bridge, so nothing is asked or sent and the switch stays hidden. What is unusual: they gossip about the hut, the tide and the others, never about the player. The lines have not been read by a person.

## Icon direction
An enamel mug upside down with a fish that is far too long to hide under it. No text.

## Screenshot story
1 a fish that is far too big 2 the mugs are up 3 a hint in plain numbers 4 four at the table 5 the log book 6 exactly 7 night 8 larger text.

## Data
No account, ads, purchases, betting or online play. Game, log book and settings stay on the device; copy and restore as text. Builds with configuration send the shared anonymous usage statistics (switch in the Menu).

## Not doing
Coins, stakes, drinks, chat, avatars for sale, streaks, play against people in 1.0.

## Known limits
iPhone only on Apple; on tablets the page is a phone page. Dice under the others' mugs are 21 to 40 points wide. Screen readers get the table as one description; every move is a real button. VoiceOver and TalkBack: not tried.

## Events for a later measurement
Only the shared kit's allowlisted events are sent (app opens, sessions, active days). Useful later, not built: game finished (company, won), hint used, log book opened.
