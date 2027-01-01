# Queen & Cover — design brief

Store name **Carrom Offline: Queen & Cover**; on the phone **Queen & Cover**; bundle and package `com.streamentry.queenandcover`; version 1.0.0, build 1. Idea IR-180 (offline carrom), rank 63 of the queue. **Demand not validated. Age fit not validated.**

Skills: none of the packaged game skills was loaded for this build; the repo's briefs and the shared gates were used.

## Brief
- **Player and job.** A person of 40 or older who grew up with a carrom board at home, in a hostel or a club (India, Pakistan, Bangladesh, Sri Lanka, Nepal, the Gulf, and families from there in Britain, the US, Canada and Australia), has no board and no partner at hand, and wants an honest board offline; or two people with one phone.
- **Search phrase.** "carrom offline" (US, en-US); also "carrom" and "carrom 2 player". Search volume: unknown.
- **Desk screen, Apple US, GB and IN, 2027-01-01** (Apple's search API and public review feed; nothing installed or played). Of the first ten US results for "carrom" seven have under 1,000 ratings, for "carrom offline" eight. In India five of ten; one rival there has 279,000.

| Rival | US ratings, average | Public reviews read, 1 to 3 stars |
|---|---|---|
| [Carrom Pool: Disc Game](https://apps.apple.com/us/app/id1420551478) 19.8.0, online | 63,190 at 4.56 | 50, 39 |
| [Carrom 3D](https://apps.apple.com/us/app/id1241389367) 2.76 | 1,079 at 4.49 | 0 |
| [Carrom Gold](https://apps.apple.com/us/app/id1564244419) 2.82 | 329 at 4.82 | 4, 3 |
| [Carrom King](https://apps.apple.com/us/app/id1227693816) 6.1 | 212 at 3.84 | 0 |
| [Carrom Board Offline](https://apps.apple.com/us/app/id6811780011) 1.0.4, pass and play, trick shots | 5 at 4.2 | 0 |

Reviews from five storefronts, up to two pages each; the 12 newest low ones of each were read. Nearly all belong to one online game, so they show what annoys people there, not what the small offline ones do badly. Grossing rank and downloads: unknown.

- **What comes back in the low reviews** (read by the agent): advertisements ("it's Ad Pool, not Carrom Pool"); opponents with aim-bots; strikers that are sold; connection errors.
- **Our intended advantage (hypothesis, untested).** (1) **The powder keeps the line of every stroke, and a stroke can be taken back**: one sees what to change and tries again. No rival's listing mentions this. (2) Place, line and strength are set in peace and then played with a button, so a stroke can be repeated exactly; nothing depends on a quick finger. (3) An aiming line that a test holds to its word. (4) A hint that says what its stroke will do. (5) Opponents whose numbers are written below. (6) No advertisements, nothing to buy.
- **Where we trail:** ratings, any player evidence; online play; three or four players; other rule sets (point carrom, freestyle); the feel of a real flick, which some will miss; iPad; spin is not simulated.
- **Stop condition.** Fewer than 50 first downloads 60 days after going live: do not expand.
- **Standalone or suite.** Puffin Pier is the only other game here with moving discs: a rally in real time with two mallets. This one is a turn-based game of aim with its own rules, board, physics and players. Menu, saving, languages and sheets share code with our other games, so a 4.3(a) rejection is possible.
- **Passed over in the queue on 2027-01-01:** ranks 54, 58, 60 and 61 (reasons in the briefs of Wake the Cat, Prop & Cop and Rooftop Two).

## Design thesis
**The board remembers.** On a real board the powder shows for a while where everything slid. Every rival wipes it clean. Here the lines stay until the next stroke, and after taking back they lie under the new aiming line.

**Signature interaction:** miss, take back, see the old line beside the new one, turn it half a degree, play.

**Unconventional choice:** no flick. Carrom apps ask for a quick pull with a thumb over the thing one aims at. Here aiming is slow and the stroke is a button.

**Recognisable with name and color hidden:** a square board with a star in the middle, pale tracks across it, a cafe counter with jars behind two plates.

## Rules as built (`scripts/table.gd`)
After the laws of carrom as commonly described, simplified; a test for each line in `tests/test_table.gd`.
- Nine cream and nine black pieces and the queen. Who begins has cream; the first board is the player's, then it changes.
- Who pockets an own piece plays again. A piece of the other side stays down.
- The queen may be pocketed after one's first own piece, and has to be covered with the same or the next stroke; otherwise she goes back to the middle.
- Striker in a pocket: the own pieces of this stroke and one more come back, a queen without cover too, and the turn is over. With nothing pocketed there is nothing to pay and no debt.
- Before the queen is covered, nobody's last piece stays down. (By the laws that loses the board; this is kinder.)
- Who pockets the other side's last piece after that loses.
- Points: one for each piece the other side still has, three for the queen if the winner covered her, at least one. A match is one board, 12 or 25 points.
- The striker may be sent in any direction; there is no rule about pieces behind the line.
- Alone: all eighteen pieces are one's own; fewest strokes count, and a stroke that is taken back still counts.
- For two, taking back gives the last stroke to whoever played it; the sentence says who. Either of the two can tap it: a matter for the table, not for the app.

## The board (`scripts/sim.gd`)
74 by 74 units, as a real board has centimetres; pieces, striker and pockets are about a third larger than real ones, for the eye. Dry friction (the same loss of speed at any speed), rails keep 74 % of the speed towards them, blows 93 %, the striker weighs 2.3 pieces, no spin. Steps follow the fastest disc, never the device's frame rate: the same stroke always ends the same way (`tests/test_sim.gd`), and a blow is worked out at the moment of the touch, so the aiming line (`scripts/aim.gd`) is right on all of 600 random boards except touches thinner than a hundredth of a piece (`tests/test_aim.gd`).

## The regulars (`scripts/brain.gd`)
They see the board as it is, look for lines by geometry and play the most promising strokes through in mind. Then the hand strays by chance.

| | strokes considered | aim strays (degrees, one standard deviation) | strength |
|---|---|---|---|
| Nilu, easygoing | 1 | 3.0 | 14 % |
| Homi, steady | 6 | 1.2 | 6 % |
| Tara, sharp | 22 | 0.35 | 3 % |

**Measured** on 2027-01-01 with `tools/measure.gd`, 60 boards each, the break changing: Homi against Nilu 54 of 60, Tara against Homi 55 of 60, Tara against herself 29 of 60. They pocket something with about a third, a half and two thirds of their strokes. An early version lost nearly every board from the far seat because left and right were not exchanged there; `both_sides_alike()` watches that now. Against people: unknown.

## The hint
Considers 34 strokes, sets the best one and says what it does, as it was played through to the end: "This piece goes in and covers the queen." `tests/test_flow.gd` presses Shoot and checks. The ring is round the piece and the corner of that played-through stroke, not of the guess before it. When nothing good is found, it says so.

## First 30 seconds
Straight to a fresh board with the striker in place: "Drag on the board to aim. Then tap Shoot." One tap is a real opening stroke.

## Layout (375x600 to 430x932; smaller phones show the 375 layout scaled)
Title, record, "?" and Menu. Two plates: portrait, name, pieces left, points, a thick frame and a pointer for whose turn it is. The board, as wide as the screen. How hard. One sentence, two lines reserved. Hint, take back, line to the left, line to the right, Shoot. What is left over on tall screens shows the cafe. Nothing scrolls.

## Visual system
- **A corner cafe at four o'clock:** butter-yellow walls, oxblood wood, enamel, glass jars. In the evening look the room is dark and the board stays lit.
- **The board** is a picture made by `art/make_board.py` to the measures of the physics. Pieces, tracks and lines are drawn by code. Kinds of discs differ by their rings as well as by colour: two rings, a ring and a dot, a star, four dots.
- **Pictures:** the cafe and the three portraits (invented people) are generated (`art/README.md`).
- **Type.** Rozha One, from an Indian foundry, for the name and headings in Latin and Hindi; Fira Sans for everything else. SIL OFL. No other game here uses either. 16 px floor, 18 px running text.
- **Tokens:** `scripts/palette.gd`; `tests/test_looks.gd` holds the limits in both looks.

## Motion and sound
The stroke runs in real time. A flick, wood on wood, the rail and the drop into the net are made by `tools/make_sounds.py`, louder for harder blows. Reduce motion: pieces vanish into the pocket at once, no confetti. Closing the app during a stroke is no way out: it was saved first and is played to its end.

## Copy voice
A dry regular at the next table. Never "wrong", never "hurry".

## Text on the play screen
One sentence of at most 14 words; at most 30 words in all. Counted by `tests/test_help_sheet.gd`.

## Nudges
Rules and 40 lines in `scripts/nudges.gd`; no native bridge, so nothing is asked or sent and the switch stays hidden. What is unusual: they report on the cafe, where the furniture takes more interest in the board than the people. The lines have not been read by a person.

## Screenshot story
1 a line to the queen 2 taken back, with the old line in the powder 3 the hint says what will happen 4 the queen is covered 5 evening, two players 6 alone 7 the regulars 8 larger text.

## Data
No account, ads or purchases. Board, record and settings stay on the device; copy and restore as text. Builds with configuration send the shared anonymous usage statistics (switch in the Menu).

## Not doing
Strikers to unlock, coins, betting, streaks, a clock, online play, a flick gesture.

## Known limits
iPhone only on Apple; on tablets the page is a phone page. The lines in the powder are not saved. VoiceOver and TalkBack: not tried; with Hint and Shoot every stroke can be played with buttons, but aiming freely needs sight.
