# Still House — design brief

Store name **Still House: Heyawake Puzzle**; bundle and package `com.streamentry.stillhouse`; version 1.0.0, build 1. Idea IR-106 (Heyawake, "Shaded Rooms"), rank 66 of the queue. **Demand not validated. Age fit not validated.**

Skills: none of the packaged game skills was loaded for this build; the repo's briefs and the shared gates were used.

## Brief
- **Player and job.** An adult of 40 or older who likes one quiet logic puzzle at a time and knows shading puzzles such as Hitori or Nurikabe from a magazine. Heyawake has a rule that is hard to keep in the head on a small screen: no straight line of open squares may pass through three rooms. The job: solve Heyawake on a phone without checking that rule by eye along every row and column.
- **Search phrase.** "heyawake" (US, en-US). Search volume: unknown.
- **Desk screen, Apple US, 2027-01-01** (Apple's search and lookup API; nothing installed or played). Every direct rival is tiny. That may mean few people look for the puzzle by this name.

| Rival | Ratings, average | Last update | Price |
|---|---|---|---|
| [へやわけ](https://apps.apple.com/us/app/id1067634804) (Yuki Fujimoto), version 1.1 | 3 at 3.67 in the US, 10 at 4.4 in Japan | 2018-07-05 | free |
| [Heyawake: Logic Puzzle](https://apps.apple.com/us/app/heyawake-logic-puzzle/id6839250941), version 1.0 | none | 2026-11-28 | free |
| [Heyawake: Japanese Logic Grid](https://apps.apple.com/us/app/heyawake-japanese-logic-grid/id6785252149), version 1.1.3 | none | 2026-12-22 | free |

The strongest free alternative is not an app: web pages with Heyawake puzzles. None was opened in this run. Grossing rank, downloads and in-app purchases of the rivals: unknown.

- **What comes back in the low reviews: unknown.** Apple's public review feed returned no reviews for the one rival with ratings (US and Japan, 2027-01-01). So there is no observed complaint. What follows is our own reading of the puzzle, not a player's: the line rule is the one that has to be checked by eye, square by square, and a mistake in it shows only at the end.
- **What the rivals say about themselves** (their listing text, read by the independent reviewer on 2027-01-01; nothing installed). "Heyawake: Logic Puzzle": 360 levels from 6×6 to 12×12, a daily puzzle, a generator with four sizes, dots set by the app beside shaded cells and in full rooms, rule breaks highlighted as they happen (including the line rule and cut-off cells), hints that name a technique and explain it, nine techniques in a tutorial, undo and redo, iPad and Mac. "Heyawake: Japanese Logic Grid": 600 levels, a daily puzzle, leaderboards, 10 languages.
- **Our advantage is small and unproven.** Three things we took for ours are in a rival's listing already: broken lines shown while playing, dots set by the game, a hint with a reason. What is left, by the listings: no ads at all and no purchases, every board open, unlimited hints, 36 languages against 10, a hint whose stated reasons rest only on what is visible on the board, and the picture of the rule itself (wind that is there from the first moment and is the thing you remove). Whether anybody prefers that to black squares is unknown.
- **Where we trail:** 180 boards against 360 and 600; 7 by 9 as the largest board against 12 by 12; no daily puzzle, no generator, no redo, no tutorial of techniques; iPhone only; no ratings, installs or player evidence. Our boards are light: of 2,628 rooms more than half carry a 1, a quarter a 0, and only 22 a 3 or a 4. By the repo's key criterion ("demonstrably better than similar games") **this game has not shown that it is better than "Heyawake: Logic Puzzle"**; on content it is behind.
- **Stop condition.** Fewer than 50 first downloads 60 days after going live: do not expand.
- **Standalone or suite.** The closest siblings are Hitori Grove, Kuromasu Windows and Nurikabe Bay: all three shade squares, and in Hitori and Kuromasu shaded squares may not touch and the rest must hang together, as here. What is only here: rooms with numbers, and the rule about three rooms in a line, which is what the whole screen is built round. Each of those puzzles has its own name that people search for, and the queue lists this one as a new concept. **Distinctness is not shown.** This game was started from the shell of Half Turn (itself from Wake the Cat). Measured by the reviewer: 67 % of its own script lines and 84 % of all script lines are identical to Half Turn's (56 % and 79 % against Wake the Cat, 8 % and 39 % against Hitori Grove). The screen has the same parts in the same places as Half Turn's (title and board name, three buttons, a sentence, a framed board, a row of four tools), and the list of boards is the same sheet with the same six sizes and thirty boards each. Only the rules, the board and its drawing differ. The reviewer's judgement: submitted from one account, the two are very likely read as one template. Apple cited 4.3(a) for Killer Sudoku Table 1.1.0 on 2026-12-31. Do not submit this game beside Half Turn without the owner's decision.
- **Passed over in the queue on 2027-01-01:** rank 65, Truco. It needs a Spanish 40-card deck with drawn court figures; the shared card library holds only the French deck, and this run's machine cannot make card art (no image generation). Its two regional rule sets and bluffing partners cannot be judged without players. Earlier ranks: see `games/half-turn/DESIGN.md` (on its own branch) and `games/rooftop-two/DESIGN.md`.

## Design thesis
**A rule you can feel on your neck.** "No straight line of unshaded cells may cross two room borders" is a sentence. A draught that runs through three rooms of an old house is a thing, and a screen stood in its way is the obvious answer. The puzzle is usually drawn as black squares on a grid (the rivals' own screens were not seen); this is a floor plan with floorboards, walls, lacquered screens and wind.

**Signature interaction:** the wind. Stand a screen in a streak and the streak breaks; when what is left of it no longer passes three rooms, it is gone.

**Signature moment:** when the last wind stops, a feather that has been in the air comes down and lies on the floor.

**Unconventional choice:** the board starts out full of the thing that is wrong, as a thing: every broken line is wind before the first tap, and play is the work of stopping it. (One rival's listing also says it highlights broken rules while you play; how it looks there is not known.)

**Recognisable with name and color hidden:** rooms with thick walls and floorboards that change direction from room to room, numbers in the first square of a room, square panels with a lattice, wavy streaks ending in a curl.

## Rules as built
- A floor plan of squares, cut into rectangular rooms. Some rooms carry a number in their first square.
- Stand screens on squares so that: a room with a number holds exactly that many; no two screens stand side by side (corners may touch); the floor without screens is in one piece; no straight line of open floor passes through three rooms or more.
- A tap stands a screen, a second tap takes it away. With the other tool a tap leaves a mark, the player's own note "this stays open"; a mark counts as open floor and changes nothing else.
- A screen beside a screen is refused, and the sentence says why.
- Floor that is cut off from the largest piece is hatched. A number stands on a dark disc when its room holds exactly that many, and is underlined in the warning color when it holds more. Both are allowed while working.
- Done when every numbered room holds its number, the floor is one piece and no wind is left. Marks are not needed for that.

## Boards
180, thirty of each size: Cottages 5×5, Lodges 6×6, Farmhouses 6×7, Inns 7×7, Manors 7×8, Halls 7×9.
`tools/boards/make_boards.py` (Python, fixed seed, about a minute) cuts a grid into random rooms of one to nine squares, finds one way to fill it, numbers the rooms, takes up to four numbers away again while the answer stays the only one, and keeps the board when an exhaustive search finds exactly one answer, the answer has enough screens (5 on the smallest boards, 13 on the largest) and no other board of that size has an answer that looks the same turned or mirrored. Inside a size the first ten boards are those that the hint solves completely from what is visible on the board (its first pass, see below); the other twenty follow in order of how many screens the hint's rules leave open even with a step ahead (0 to 18). That is a guess at how hard a board feels; nobody has played them. The boards are light for people who know the puzzle: most rooms carry a 0 or a 1.
`tests/test_board.gd` solves every board again with the game's own search (`scripts/board.gd`, written apart from the tool) and checks that no board comes twice, also not turned or mirrored. The reviewer's own solver agreed on the first set of 180; the second set (made after the review) was checked only by the tool and the game's search.

## The hint
Compares with the only answer. A screen or a mark in the wrong place is named first; asked again, it is taken away. Otherwise the hint looks for a screen that follows from what anybody can see on the board: open floor is what the player marked, the squares beside a screen and the rest of a room that holds its number (the game draws a faint dot on those). From that, two rules: every way to stand a room's remaining screens on its free squares uses one square ("room"), or without a screen a line of that open floor would pass three rooms ("wind"). First it frames the room or the line, then it rings the square and says the reason, then it stands the screen (Undo takes it back, and the help with it). "?" repeats the reason under "Why?". When those two give nothing, it looks a step ahead (squares that cannot take a screen because one there would shut floor in or leave a room short) and says so, without naming the squares. When that gives nothing either, it rings a square of the answer and says plainly that the simple rules give nothing here. The first ten boards of each size never need more than the two rules; on the other twenty the plain "a screen belongs here" comes up, on some boards often. A board on which the hint stood or took a screen that still counts gets a check mark instead of the small screen; asking the hint where to look and then standing the screen oneself does not count as help. Free, no limit.

## First 30 seconds
Straight onto the first board, which is full of wind. "Tap a square to stand a screen there. Stop every wind." One square is ringed until something stands. The second and third boards say the other rules and ring a square the same way. No splash, no coach to dismiss.

## Layout (320x568 to 430x932)
Title and board name; all boards, "?" and Menu. Under them one sentence, two lines reserved. The plan fills what is left. Below it hint, undo, clear the house; beside them the tool switch (screen or mark), or Next board. Nothing scrolls. Squares are 44 points or more on a phone 375 points wide (7 across: 50). On a phone 320 points wide the 7-wide boards fall below that: about 42 points, 38 on the 7 by 9 board and 36 with Larger text (measured by the reviewer from captures).

## Visual system
- **Floor plan:** floorboards per room, along in one room and across in the next; walls as thick dark lines, thin joints between squares; screens as dark green lacquer panels with a pale gold lattice; wind as white streaks with a blue edge; all drawn by code (`scripts/art.gd`), no picture files. Buttons are labels: nearly square corners, a shadow edge below.
- **Type.** Vollkorn 800 for titles, Sofia Sans for everything else. SIL OFL. The pairing is also Wake the Cat's and Half Turn's; the palette is not.
- **Palette.** Daylight: wall surface #E4ECEE, ground #F6FAFA, ink #1C2B33, rust #8A3B12 for the main button, floors #EAD6B4 and #DFC79E, screen #274A3D with lattice #E9CC7E, wind white edged #20608F. Lamplight: surface #141C22, ink #F3EEE4, amber #F2B84B, floors #5E4E38 and #54452F, screen #12261E.
- **Tokens:** `scripts/palette.gd`; `tests/test_looks.gd` holds the limits in both looks.
- Daylight and Lamplight: the same plan in winter light or by a lamp.
- Nothing by color alone: rooms are separated by walls, a full room by a disc under its number, too many by a line under it, shut-in floor by hatching, wind by its shape.

## Motion and sound
A new screen grows in within a sixth of a second; the wind drifts slowly along its streak; at the end a feather comes down in 0.9 s. Short sounds and pulses of the shared kit. Reduce motion: the wind stands still and the feather simply lies there. State never waits for animation.

## Copy voice
Somebody who has lived in a draughty house for years and says what they notice. Never "wrong", never "hurry".

## Text on the play screen
One sentence of at most 14 words. Counted by `tests/test_flow.gd` and `tests/test_help_sheet.gd`.

## Help sheet
Five drawn steps, a key of every mark and button, "Why?" for the last hint, three notes.

## Nudges
Rules and 40 lines in `scripts/nudges.gd`; no native bridge, so nothing is asked or sent and the switch stays hidden. What is unusual: they report on the house that was left, as if the wind had been busy there since. The lines were written by the agent that built the game and have not been read by a person.

## Icon direction
One screen seen from above on two rooms of floorboards, and two streaks of wind that curl up against it. Painted by the game's own code (`art/pictures.gd`). No generated picture: this run's machine has no image generation.

## Screenshot story
1 a house half done, winds still blowing 2 the hint frames a line 3 the hint's reason 4 a still house with its feather 5 180 houses 6 the largest house by lamplight 7 help 8 larger text.

## Data
No account, ads or purchases. Screens, marks, finished boards and settings stay on the device; copy and restore as text. Builds with configuration send the shared anonymous usage statistics (switch in the Menu).

## Not doing
Coins, lives, stars to unlock, streaks, a clock, a daily that can be missed, a generator in the app.

## Known limits
The hint's two rules solve the first ten boards of each size; the later twenty need reasoning the hint cannot put into words, and there it often only says that a screen belongs on a square. The faint dots follow the player's own screens: after a screen in the wrong place they mark squares that are not open in the answer. Three things are round: the hint's large double ring, the player's small ring, and the disc under a full room's number. With many winds the first view of a large board is busy, and by daylight the white streaks are faint on the pale floor. With the mark tool a tap turns a screen into a mark, while a stroke passes over screens. A saved file of more than 200,000 bytes is dropped without a copy. The in-game switch calls the usage statistics anonymous; the store label names a device ID and a coarse location (the shared kit's wording, as in our other games). A mark on a square that must take a screen is only named when the hint is asked. "Clear the house" on a finished board cannot be undone. iPhone only on Apple; on tablets the page is a phone page. Undo starts empty after a restart. No generator in the app: 180 boards and no more. VoiceOver and TalkBack: not tried; every square is a button with a name that says its room, its number and what stands on it.

## Events for a later measurement
Only the shared kit's allowlisted events are sent (app opens, sessions, active days). Useful later, not built: board finished, hint level used, size opened.
