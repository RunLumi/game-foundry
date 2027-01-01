# Pumpkin Cellar: design brief

Store name **Pumpkin Cellar: Push Puzzle**; bundle and package `com.streamentry.pumpkincellar`; version 1.0.0, build 1. Idea IR-573 (box pushing), rank 59 of the queue. **Demand not validated. Age fit not validated.**

Skills: none of the packaged game skills was loaded; the repo's briefs and the shared gates were used.

## Brief
- **Player and job.** An adult of 40 or older who knows box-pushing puzzles from an old computer, wants to think about the puzzle and not about the controls, and is not sent through an advertisement after it.
- **Search phrase.** "push box puzzle" (US, en-US); second "box pushing puzzle". Search volume: unknown. The genre's best-known name is a product name of its Japanese publisher, so it is used nowhere in the game or its listing. That costs the largest query.
- **Desk screen, Apple US, 2027-01-01** (Apple's search API and public review feed; nothing installed or played).

| Rival | Ratings, average | Reviews read, 1 to 3 stars |
|---|---|---|
| [Classical push puzzle, 1057916274](https://apps.apple.com/us/app/id1057916274) | 694 at 4.5 | 169, 38 |
| [Boxed In](https://apps.apple.com/us/app/id314464100) | 611 at 3.6 | 400, 79 |
| [Simply PushBox](https://apps.apple.com/us/app/id1048543204) | 390 at 4.6 | 69, 11 |
| [Push Maze Puzzle](https://apps.apple.com/us/app/id1364388890) | 151 at 4.5 | 13, 4 |
| [PushBox 3D](https://apps.apple.com/us/app/id1084706157) | 46 at 4.6 | 8, 2 |

Reviews from the US, GB, CA and AU feeds, up to two pages each. Nine of the first ten results for the genre's name have under 400 ratings. Grossing rank and downloads: unknown.

- **What comes back in the low reviews** (read by the agent, not counted by a tool): crashes at the start of a level; arrow buttons and sticks ("I wish it was just swipe", "lack of point and walk"); no hints; levels that cannot be solved; sound that cannot be switched off; advertisements after every level; new graphics with flashing lights.
- **Our intended advantage (hypothesis, untested).** (1) Drag the pumpkin itself; the badger finds the way and pushes. (2) A hint from any position, true because it has been played to the end, also when the position is lost: then it says so and goes back to where it was not. (3) Every garden solved by two separate programs. (4) Undo takes back a whole trip and survives closing the game. (5) No advertisement at all.
- **Where we trail:** 180 gardens against thousands; no import of classic level collections, no level editor; iPhone only; ratings, installs, any player evidence. Players of the classic sets may miss steps and pushes as a score.
- **Stop condition.** Fewer than 50 first downloads 60 days after going live: do not expand.
- **Standalone or suite.** No other game of ours pushes things one cannot pull. Mind the Piano slides furniture that the player can move both ways. Settings, saving, languages and sheets share code with our other games, so a 4.3(a) rejection is possible.
- **Passed over in the queue:** entries up to rank 58 see `games/prop-and-cop/DESIGN.md` and the documents named there.

## Design thesis
**A farm on an autumn evening.** Rivals show crates in a warehouse. Here the thing to push is something one would like to have at home.

**Signature moment:** the last pumpkin drops in, it gets dark, and only the cellar shines.

**Unconventional choice:** one moves the pumpkin, not the figure. The walking, which is most of the work in this genre and none of the thinking, is done by the badger.

**Recognisable with name and color hidden:** round ribbed shapes, a striped animal from above, hedges that fill the whole width of the screen.

## Rules as built
- The badger walks on free squares and pushes one pumpkin by one square. It never pulls and never pushes two.
- Done when every hole has a pumpkin. Which one goes where does not matter. A pumpkin in a hole can be rolled out again.
- A trip: one pumpkin to any square it can be brought to while the others stay, by the fewest pushes. One Undo takes back one trip. Walking is no move.
- A pumpkin that can never reach a hole again gets a cross: it stands on a square from which no way leads to a hole, or several hold each other.

## Gardens
180, thirty in each part: Kitchen Garden (one or two pumpkins), Orchard (two), Stone Yard, Potting Yard (three), Barn, Old Cellar (four). At most seven wide and nine tall, so that a square is 44 points or more on a phone 375 points wide.
The first three are made by hand and teach one thing each. The others come from `tools/gardens/make_gardens.cpp`: a random shape with random holes, every position searched backwards from the end, and of all starts the one in which the solution changes most often between pumpkins. Floor the solution does not need becomes hedge. Three to 41 pushes. Gardens with more than 16,000 positions are left out, so that the phone can search them all.
`tools/gardens/check_gardens.py`, a second solver written differently, confirms the number of pushes of all 180, and that no two have the same hedges, also turned or mirrored. The order inside a part is a guess at how hard a garden feels; nobody has played them.

## The hint
`scripts/solver.gd` looks through every position that can still come, in a worker thread. On this Mac the slowest garden takes 0.16 s; on a phone: not measured. First tap: which pumpkin. Second: where to. Third: the badger does it. Before it names a square it checks that the garden can also be finished when the player rolls the pumpkin there by hand. In a lost position it says so and goes back to the last position that was not lost. Free, no limit. It does not explain why a move is right, so there is no "Why?".

## First 30 seconds
Straight into a path with one pumpkin and one hole: "Drag the pumpkin to the hole. The badger does the walking." One drag, or two taps, and the cellar lights up. Garden 2 shows the dots, garden 3 that the badger has to walk round.

## Layout (320x568 to 430x932)
Title and garden; all gardens, "?" and menu as drawings. The garden fills the whole width, hedges go on to the edge. One sentence, two lines reserved. Lantern (hint), undo, start over; Next garden beside them at the end. Nothing scrolls.

## Visual system
- **Own renderer.** Everything is painted by `art/paint.cpp`: shapes given by distance functions, one low sun, soft shadows. Sprites, floors, icon and banners come from the same badger and the same pumpkin. Seen slightly from the front, squares stay square.
- **Type.** Alegreya 900 for titles, Commissioner for everything else. SIL OFL. No other game here pairs these. 16 px floor, 18 px running text.
- **Tokens:** `scripts/palette.gd`. Hedge green, cream paper, pumpkin; by night plum and lantern light. `tests/test_looks.gd` holds the limits in both looks and measures marks on the painted floors.
- Nothing by color alone: a pumpkin at home sits in a wooden ring, a stuck one has a cross, dots and rings have a dark and a light edge.

## Motion and sound
A step takes 0.075 s, a push 0.135 s, a trip never more than 1.9 s; the pumpkin rolls once round for each square. Evening comes in about a second. Short sounds and pulses of the shared kit. Reduce motion: everything is simply there. State never waits for animation; a tap during a trip is heard at once.

## Copy voice
A dry, kind neighbour. Never "wrong", never "hurry". The badger is never funny at the player's expense.

## Text on the play screen
One sentence of at most 14 words, counted by `tests/test_help_sheet.gd`. Nothing else but the name, the garden and Next garden.

## Nudges
Rules and 40 lines in `scripts/nudges.gd`; no native bridge, so nothing is asked or sent and the switch stays hidden. What is unusual: they report on the garden that was left as if the badger were a colleague with opinions. The lines have not been read by a person.

## Icon direction
The badger sits up behind its pumpkin, both paws on it, and looks at us. Three shapes: stripes, red scarf, orange globe.

## Screenshot story
1 dots: where a pumpkin can go 2 the cellar lights up 3 the orchard 4 the hint 5 the stone yard 6 a stuck pumpkin 7 lantern light 8 larger text.

## Data
No account, ads or purchases. Positions, finished gardens and settings stay on the device; copy and restore as text. Builds with configuration send the shared anonymous usage statistics (switch in the menu).

## Not doing
Coins, lives, stars to unlock, streaks, a clock, a score of steps, a daily that can be missed, pumpkins of different kinds.

## Known limits
iPhone only on Apple; on tablets the page is a phone page. On a phone 320 points wide squares can be 38 points. VoiceOver and TalkBack: not tried; every square is a button with a name.

## Events for a later measurement
Only the shared kit's allowlisted events are sent (app opens, sessions, active days). Useful later, not built: garden finished, hint level used, part of the farm opened.
