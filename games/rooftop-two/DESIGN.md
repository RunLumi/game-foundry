# Rooftop Two — design brief

Store name **Big 2 Offline: Rooftop Two**; on the phone **Rooftop Two**; bundle and package `com.streamentry.rooftoptwo`; version 1.0.0, build 1. Idea IR-158 (Big Two / Pusoy Dos), rank 62 of the queue. **Demand not validated. Age fit not validated.**

Skills: none of the packaged game skills was loaded for this build; the repo's briefs and the shared gates were used.

## Brief
- **Player and job.** A person of 40 or older who learned Big Two at school, at a family table or abroad (Hong Kong, Taiwan, the Philippines, Indonesia, Singapore, and families from there in the US, Canada, Australia and Britain), has no three others at hand, and wants a few honest hands offline.
- **Search phrase.** "big two card game offline" (US, en-US); also "big 2" and "pusoy dos". Search volume: unknown.
- **Desk screen, Apple US and PH, 2027-01-01** (Apple's search API and public review feed; nothing installed or played). Of the first ten US results for "big two" all have under 1,000 ratings; for "pusoy dos" eight of ten, the exceptions being online games of other kinds (Chinese poker, Tongits).

| Rival | US ratings, average | Public reviews read, 1 to 3 stars |
|---|---|---|
| [Big 2!](https://apps.apple.com/us/app/id863356939) 1.240, online and offline | 724 at 4.43 | 11, 6 |
| [Big 2 Poker!](https://apps.apple.com/us/app/id1065356412) 2.1.4 | 510 at 4.62 | 0 |
| [Big 2 - Pusoy Dos Offline](https://apps.apple.com/us/app/id1624619516) 1.0.9 | 409 at 4.65 | 1, 1 |
| [B-Bro Big2](https://apps.apple.com/us/app/id949091095) 2.0.14 | 348 at 4.68 | 0 |
| [Big Deuce - Big 2 Classic](https://apps.apple.com/us/app/id323375748) 2.5.1 | 73 at 4.47 | 100, 57 |

Reviews from seven English and Asian storefronts, up to two pages each. Most low ones belong to one old app and many are ten years old, so they show what annoys people in this game, not what today's leaders do. Two rivals also offer several rule sets, one a button that picks combinations. Grossing rank and downloads: unknown.

- **What comes back in the low reviews** (read by the agent): "rigged", deals that feel chosen against the player; full-screen advertisements, and advertisements over the opponents' card counts; a flush ranked differently than at home; computer players that play badly; a game without an end ("first to 100 loses, game over").
- **Our intended advantage (hypothesis, untested).** (1) After a hand everybody's cards lie open, and **the same deal can be played again with a neighbour's cards**; no rival's listing mentions this. (2) The round is a house: who played what, in order, stays on the screen. (3) The two sets of rules are spelled out and drawn, and a test reads the drawings. (4) How many cards everybody holds is always in sight. (5) Players that get only what their seat can see; a test changes the hidden cards and the move stays the same. (6) A match with an end. (7) No advertisements.
- **Where we trail:** ratings, any player evidence; play against people; Taiwanese and Indonesian house rules, bonuses for twos or fours; iPad; the computer players are decent, not masters.
- **Stop condition.** Fewer than 50 first downloads 60 days after going live: do not expand.
- **Standalone or suite.** Crazy Eights Table is the only other game here in which one gets rid of cards, and it matches suits. Nothing here has combinations that beat each other. Prop & Cop, Hearts, Spades, Euchre and Pinochle are trick games. Menu, saving, languages and sheets share code with our other games, so a 4.3(a) rejection is possible.
- **Passed over in the queue on 2027-01-01:** ranks 54 and 58 (reasons in the briefs of Wake the Cat and Prop & Cop). 60, French Tarot: the first French results have 6,700 to 41,000 ratings, several play offline, and no advantage over them could be shown. 61, Lights Out: nine small apps with no more than five US ratings each and one thin mechanic.

## Design thesis
**A climbing game should climb.** In Taiwan the game is also called "step by step rising high". Every rival shows a green table with a heap in the middle; here every play is a new storey of a tenement, with its player's shop sign on the wall.

**Signature interaction:** go higher and the house grows; when nobody does, the winner's flag goes up on the roof and the next round starts from the street.

**Unconventional choice:** another chair. "The cards are rigged" is the commonest complaint about card apps, and no statistic answers it. So the game hands over the cards it was accused of giving to somebody else.

**Recognisable with name and color hidden:** storeys with balcony rails, a roof with water tank, washing and kumquat, three doors with a number on each.

## Rules as built
After [pagat.com](https://www.pagat.com/climbing/bigtwo.html), read 2027-01-01. Left out of its Hong Kong version: the winner leading the next hand, the dragon that wins by itself, and the rule against ending on the two of spades.
- Thirteen cards each. Who holds the lowest card begins every hand and must play it, alone or in a combination.
- Singles, pairs, three of a kind, and five cards: straight, flush, full house, four of a kind with any card, straight flush. Only as many cards beat as many.
- A pass does not bind (default); with the switch, who passes is out for the round. When all others have passed, the last player leads.
- **Hong Kong:** diamonds, clubs, hearts, spades; a flush by its highest card; A2345 highest, 23456 next, then 10JQKA down to 34567; JQKA2 is none.
- **Manila:** clubs, spades, hearts, diamonds; a flush by its suit first; JQKA2 highest, no straight with a low ace or two. Only the suit order comes from Pagat; the rest is one of several customs, not checked with players from there, so the help says exactly what counts here.
- The first without cards ends the hand. A card left costs 1, from ten cards on 2 each, thirteen cost 39. Fewest points win when somebody reaches 15, 30 or 60.
- In a replay the player and one neighbour change cards; nothing counts for the match.

## The other players
`scripts/brain.gd`. `look()` copies what one seat may know; nothing else is read after that. Each sensible play is tried in imagined deals of the unseen cards and played out with simple manners (lead low, answer with the lowest that is enough, keep twos back, play high when somebody has one card left). The move with the best average result is taken; being out first counts as four points. Before a neighbour with one card only the highest single is played.
Easy players imagine nothing: they lead the lowest thing they have and answer with the lowest that is enough, whatever it breaks up. Steady ones imagine 3 deals, sharp ones 30, the hint 60.
**Measured** on 2027-01-01 with `tools/measure.gd`, one player against three of the level below (a quarter would be even): steady against easy 263 of 800 hands (33 %), sharp against steady 242 of 660 (37 %), with fewer points a hand in both. 120 deals were not stronger than 24 (54 of 220), and plain manners without imagined deals won more hands than 2 deals but lost more points, so neither is a level. Against people: unknown.

## The hint
Lifts the best play and says why. A reason is given only when it can be checked from what the player has seen ("Nobody can beat this"); otherwise the sentence says how many deals were tried and in how many of them the player was out first. `tests/test_words.gd` checks every reason against the real cards, about 40,000 times.

## First 30 seconds
Straight into a hand that can be won. "You hold the three of diamonds, so you begin with it." Seed 607: following the hint it is won in four plays (`tests/test_flow.gd`).

## Layout (375x600 to 430x932; smaller phones show the 375 layout scaled)
Title, score, "?" and Menu. Three doors. The house takes all room that is left; its newest storey is always whole. One sentence, two lines reserved. The hand in two rows, lowest first. Hint, what can I play, take back, main button. Nothing scrolls. A card's strip is 46 points wide on a 375-point phone.

## Visual system
- **Mid-century poster:** flat colour, dark teal edges, pastel mosaic tiles; each player has a wall colour and a name on every storey, so nothing is said by color alone. At night the house is darker and the lamps are on.
- **Cards.** Drawn by code at the size they are shown: index and pip in two corners, the full pattern of pips, large aces, and twelve double-ended court figures of our own (`art/`). Two colours or four. No other deck was used or traced.
- **Type.** Bungee, made after shop signs, for the name and Latin headings; Manrope for everything else. SIL OFL. No other game here pairs these. 16 px floor, 18 px running text.
- **Tokens:** `scripts/palette.gd`; `tests/test_looks.gd` holds the limits in both looks.

## Motion and sound
A storey rises in a third of a second. Short sounds and pulses of the shared kit. Reduce motion: everything is simply there. State never waits for animation.

## Copy voice
A dry neighbour who has seen many games from the next stool. Never "wrong", never "hurry".

## Text on the play screen
One sentence of at most 14 words; at most 30 words in all. Counted by `tests/test_help_sheet.gd` (10 to 16 in use).

## Nudges
Rules and 40 lines in `scripts/nudges.gd`; no native bridge, so nothing is asked or sent and the switch stays hidden. What is unusual: they report from the roof, in the voice of somebody who is not waiting at all. The lines have not been read by a person.

## Screenshot story
1 two plays of five, one above the other 2 a pair to beat 3 a hint with its reason 4 all cards open, and the same deal with other cards 5 night, five cards lifted 6 the flag 7 the house rules 8 larger text.

## Data
No account, ads or purchases. The hand, the score and settings stay on the device; copy and restore as text. Builds with configuration send the shared anonymous usage statistics (switch in the Menu).

## Not doing
Coins, betting, streaks, a clock, online play, a daily that can be missed.

## Known limits
iPhone only on Apple; on tablets the page is a phone page. A hand that is over cannot be taken back. VoiceOver and TalkBack: not tried; every card is a button with a name, and house and doors have a spoken summary.
