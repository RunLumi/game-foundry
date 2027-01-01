# Wake the Cat — design brief

Store name **Wake the Cat: Mirror Puzzle**; bundle and package `com.streamentry.wakethecat`; version 1.0.0, build 1. Idea IR-085 (laser and mirror puzzle), rank 56 of the queue. **Demand not validated. Age fit not validated.**

Skills: none of the packaged game skills was loaded for this build; the repo's briefs and the shared gates were used.

## Brief
- **Player and job.** An adult of 40 or older who likes one short spatial puzzle with coffee, sees at once what a move does, and is not sent through an advertisement after each one.
- **Search phrase.** "laser mirror puzzle" (US, en-US); second "mirror puzzle offline". Search volume: unknown.
- **Desk screen, Apple US, 2027-01-01** (Apple's search API and public review feed; nothing installed or played). For "laser mirror puzzle", eight of the first ten results have under 1,000 ratings, and six of them have none or one: much is being made for this phrase and little of it is found.

| Rival | Ratings, average | Reviews read, 1 to 3 stars |
|---|---|---|
| [Laser Beam 3D](https://apps.apple.com/us/app/id1550023874) | 57,404 at 4.49 | 129, 64 |
| [Laser: Relaxing & Anti-Stress](https://apps.apple.com/us/app/id1445523670) | 10,800 at 4.62 | 236, 175 |
| [Laser Bounce Puzzle](https://apps.apple.com/us/app/id1659995752) | 3,861 at 4.49 | 184, 134 |
| [Light Ignite](https://apps.apple.com/us/app/id1487518293) | 1,081 at 4.53 | 168, 88 |
| [Lazors](https://apps.apple.com/us/app/id386458926), the classic | 568 at 4.46 | 350, 17 |

Reviews from the US, GB, CA and AU feeds, up to two pages each. Grossing rank and downloads: unknown.

- **What comes back in the low reviews** (the newest 14 of each read, not counted by a tool): an advertisement after every level, longer than the level; purchases that do not take the advertisements away; controls that do not turn a piece; levels that repeat or stay easy, and no way to skip them; "takes forever to guess what to do".
- **Our intended advantage (hypothesis, untested).** (1) No advertisement at all: from the finished room to the next is one tap. (2) The light moves with the mirror; there is no button to fire and look. (3) Exactly one answer for every room, checked by an exhaustive search, so thinking pays and guessing does not. (4) A hint in three steps: where to look, which square, then the mirror. (5) All 180 rooms are open.
- **Where we trail:** 180 rooms against thousands; no level editor; iPhone only; ratings, installs, any player evidence. Lazors has a loyal following and pieces we do not have.
- **Stop condition.** Fewer than 50 first downloads 60 days after going live: do not expand.
- **Standalone or suite.** No other game of ours is about guiding light with mirrors. Akari Evening is a number-clue grid of lamps that shine in all directions; Mind the Piano slides furniture in a room seen from above (closest in setting, different in play: nothing slides here). Settings, saving, languages and sheets share code with our other games, so a 4.3(a) rejection is possible.
- **Passed over in the queue on 2027-01-01** (entries up to rank 47: see `games/this-big/DESIGN.md` and `games/lemon-court/DESIGN.md`): 48 Darts, 53 Mini-golf, 58 Bowling (how a throw feels cannot be judged without a phone), 49 Hangman (we have four letter games; the leaders have 11,000 to 22,000 ratings and we have no advantage to measure), 50 Xiangqi, 51 Klotski and 55 Shogi (built), 52 (suite entry), 54 Tube Sort (324,000 ratings at the top, and offline, no-ad copies already there). 57 Solo Whist and 59 Sokoban stay open and come next.

## Design thesis
**The house before breakfast.** The light is up, the cat is not. Every rival shows neon in the dark; this is sunlight on a kitchen floor.

**Signature moment:** the light reaches the cat, it sits up with wide green eyes, and the whole dim room fills with morning.

**Unconventional choice:** somebody must *not* be reached. In the nursery the baby stays asleep, so the shortest way is often the wrong one.

**Recognisable with name and color hidden:** a floor plan with a thick wall and a window in it, one bent band of light, a curled cat.

## Rules as built
- Light comes in at a window and goes straight. A mirror turns it by a right angle; both sides reflect.
- The player has a fixed number of mirrors, one to five, for bare floor only. Tap: put, turn, take back. Or pull a mirror to another square; pulled onto another, the two change places.
- The cat and its kitten want light and stop it. Flowers want light and let it pass. Furniture stops it. The baby stops it and must have none.
- Mirrors with nails stay. Glass lets light through and also turns it.
- Done when everybody who wants light has some and the baby has none.
- No colors of light and no mixing (the queue's idea): color as the only signal is hard on many eyes.

## Rooms
180, thirty in each part of the house: Kitchen, Sunroom (flowers), Hallway (nailed mirrors), Nursery (baby), Porch (glass), Attic (two windows). Five to seven squares wide, six to eight high.
`tools/rooms/make_rooms.cpp` makes random rooms and keeps one only when an exhaustive search finds exactly one set of mirrors, no smaller set does it, and furniture that is not needed is mostly taken out. A cradle must matter: without it there would be another answer. Order inside a part: the number of mirrors, the size of the search and the number of near misses. That is a guess at how hard a room feels; nobody has played them.
`tests/test_room.gd` checks every room again with a solver of its own for up to three mirrors, and no room twice, also not turned or mirrored.

## The hint
Compares with the only answer. A mirror in a wrong square is named first, then one that is the wrong way round, then the row or column of the next one; asked again, the square; asked once more, the mirror stands there (Undo takes it back). A room in which the hint has placed a mirror gets a check mark instead of a sun. Free, no limit. It does not give a reason, so there is no "Why?".

## First 30 seconds
Straight into the kitchen: one beam, one cat, one mirror. "Tap a square in the light. The mirror should send it to the cat." One or two taps, and it is awake.

## Layout (320x568 to 430x932)
Title and room; the house (all rooms), "?" and Menu. The room fills what is left. One sentence, two lines reserved. Hint, undo, take all back; beside them the mirrors that are left, or Next room. Nothing scrolls. Squares are 44 points or more on a phone 375 points wide.

## Visual system
- **Cut paper:** flat shapes with one dark edge and a small shadow, all drawn by code (`scripts/art.gd`), no picture files. Round buttons with a thicker lower edge.
- **Type.** Vollkorn 900 for titles, Sofia Sans for everything else. SIL OFL. No other game here pairs these. 16 px floor, 18 px running text.
- **Tokens:** `scripts/palette.gd`; `tests/test_looks.gd` holds the limits in both looks. The six floors are dim by design: the light is at least 3:1 on each.
- Sunlight and Moonlight: the same rooms, a gold beam or a silver one.
- Nothing by color alone: asleep and awake differ in pose and eyes, dark and lit flowers in shape, nailed mirrors have nails, a woken baby has a ring and an open mouth.

## Motion and sound
The light runs on from the mirror that was touched, 26 squares a second; the mirror swings; the room brightens in about a second. Short sounds and pulses of the shared kit. Reduce motion: everything is simply there. State never waits for animation.

## Copy voice
Someone in slippers who speaks quietly so as not to wake the others. Never "wrong", never "hurry".

## Text on the play screen
One sentence of at most 14 words. Counted by `tests/test_help_sheet.gd`. A tap on anything that is not floor says what it does.

## Help sheet
Four drawn steps, a key of every thing and button, two notes.

## Nudges
Rules and 40 lines in `scripts/nudges.gd`; no native bridge, so nothing is asked or sent and the switch stays hidden. What is unusual: they report from the room that was left, like a note on the kitchen table. The lines have not been read by a person.

## Icon direction
One cat, cut by the edge of the sunlight: half asleep in blue, half awake in gold. Painted by the game's own code (`art/`).

## Screenshot story
1 everybody awake 2 the light on its way 3 the nursery 4 a hint that leaves something to do 5 glass and two cats 6 180 rooms 7 moonlight 8 larger text.

## Data
No account, ads or purchases. Mirrors, finished rooms and settings stay on the device; copy and restore as text. Builds with configuration send the shared anonymous usage statistics (switch in the Menu).

## Not doing
Coins, lives, stars to unlock, streaks, a clock, a daily that can be missed, colors of light.

## Known limits
iPhone only on Apple; on tablets the page is a phone page. Undo starts empty after a restart. On a phone 320 points wide squares can be 37 points. VoiceOver and TalkBack: not tried; every square is a button with a name.

## Events for a later measurement
Only the shared kit's allowlisted events are sent (app opens, sessions, active days). Useful later, not built: room finished, hint level used, part of the house opened.
