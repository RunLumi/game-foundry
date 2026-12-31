# Puffin Pier — design brief

Store name **Puffin Pier: Air Hockey**; bundle and package `com.streamentry.puffinpier`; version 1.0.0, build 1. Idea IR-032 (2-player tabletop air hockey), rank 88 of the queue. **Demand not validated. Age fit not validated.**

Skill loaded: `gamedev:game-feel`, after the first playable build, used as a checklist on it (one bundle for each tier of hit, everything ends at rest, nothing blocks the finger). It added the sparks, the bell's ring and the puck's streak. No screen shake and no hit-stop: this table is calm.

## Brief
- **Player and job.** An adult of 40 or older who remembers the air hockey table at the arcade and wants a few rallies offline, alone or across one phone with a partner or grandchild, without advertisements between goals and without losing the rally when life interrupts.
- **Search phrase.** "air hockey 2 player offline" (US, en-US); second "air hockey no ads". Search volume: unknown.
- **Desk screen, Apple US, 2026-12-31** (Apple's search API and public review feed for US, GB, CA, AU; nothing installed or played):

| Query | First results (ratings, average) |
|---|---|
| air hockey 2 player offline | Duo Air Hockey (2), Air Hockey Gold (3,297 at 4.52, last updated 2020), Hockey Glow (244 at 3.91, 2019), 2 Player Games (452,468), Air Hockey (279 at 4.62, paid) |
| air hockey | Glow Hockey 2 (2,372 at 3.78), Air Hockey Gold, 2 Player Games, Air Hockey Challenge (199), Air Hockey Classic Arcade (1,378 at 4.53, 2022) |

- **Complaints read.** 539 reviews with 1 to 3 stars in eight rivals' feeds, the newest 16 of each read. They repeat: advertisements between games with no way to pay them off (Glow Hockey 2, Air Hockey Gold, 2025 and 2026); a puck that jumps, vanishes or cannot be controlled (Glow Hockey 2 after its December 2026 update, Air Hockey Gold September 2026); difficulty that feels false ("fake difficulty", "half of it is super hard and half of it is super easy"); power-ups that cannot be switched off (Hockey Glow); wireless play that does not connect (three rivals); accidental pauses that are hard to leave (Air Hockey, September 2026).
- **Our intended advantage (hypothesis, untested).** (1) Lift your finger and everything waits. (2) Every goal leaves its path on the table and can be seen again slowly. (3) Opponents whose three numbers are their whole difference. (4) A helping hand for one of two unequal players. (5) No ads.
- **Where we trail:** ratings, online or two-phone play, themes, tournaments, any player evidence.
- **Stop condition.** Fewer than 50 first downloads 60 days after going live: do not expand.
- **Standalone or suite.** No other game here is played in real time with a puck; nothing to merge it into. Its screen, controls, engine, art and sheets' look are its own; settings, saving, languages and the sheet mechanics share code with our other games. The field is crowded, so a 4.3(a) rejection is possible.

## Design thesis
A puffin seen from above is an air hockey mallet: round, black, with a bright handle that points. **The game is a table on an old pier, and the birds play.** Quiet daylight, enamel, rope and planks instead of neon and black.

**Unconventional choice:** time belongs to the finger. While nobody touches the table nothing moves, so there is no pause button, no lost rally and no hurry in a fast game.

**Recognisable with name and colour hidden:** two round birds with beaks that follow a puck with a fish on it, a life belt in the middle, a string of lamps with a crowd under it.

## Rules as built (`scripts/sim.gd`)
Table 100 by 150 units, 120 steps a second, plain numbers: the same start and the same targets give the same rally. Puck radius 5.5, mallet 8.5, goals 42 wide, corners rounded so that no puck dies in one.
- A mallet goes to its target at 420 units a second at most, never leaves its half, never stands in a post.
- The puck loses 16 % of its speed a second, keeps 90 % off a rail, 96 % off a post or beam, gains 12 % off a bell, and is never faster than the chosen top speed: 120 (calm), 170 (medium), 230 (brisk).
- **Air:** a puck slower than 20 near a rail, post or beam drifts to where a mallet can get behind it; one that nobody has touched for three seconds is carried to the open middle of its half.
- Squeezed between a mallet and a rail, the mallet gives way and the puck stores no speed. A puck leaves the table only through a goal.
- The side that conceded gets the puck, at rest, for as long as it likes. First to 3, 5 or 7 goals wins; if the number is lowered below the leader's score, the game goes on for one more goal.
- **Helping hand** (0, 1, 2): the helped side's mallet is 1.25 units bigger and its goal 7 units narrower for each step.

## The birds (`scripts/brain.gd`)
Each sees the puck `late` steps ago, walks at `legs` units a second, aims up to `aim` degrees off and misjudges where a puck will arrive by up to 6.5 units plus a share of `aim`; it also plays some shots off the rail. An earlier version without that last error defended so well that two equal birds could rally for fifteen minutes without a goal. It knows neither the score nor the finger. When it has pinned a puck it backs off. No bird's mallet can go faster than yours.

## The pier (`scripts/pier.gd`)
Thirty tables in five stretches of six: Boardwalk (Pip), Bandstand (Skerry, posts), Bell buoys (Marlow, bells), Breakwater (Fern, beams), Lighthouse (Old Tam, everything). Each table is itself when turned round, so both sides have the same one. Nothing is locked.

**Measured 2026-12-31** (`tools/measure.gd`, the bird of table 16 on the near side, 12 games to 5 on each table, medium speed): it scores 76 % of the goals on the Boardwalk (68 to 86 on single tables), 67 % on the Bandstand, 51 % at the Bell buoys, 36 % at the Breakwater, 18 % at the Lighthouse (6 to 28). Mean game 65 to 248 s; never more than 7 s between two hits; one of 360 games was not over after 600 s. Birds, not people: how hard the tables are for a person is unknown.

## First 30 seconds
First launch opens table 1 with the puck at rest in front of your bird and a dashed ring round it. "Put a finger on your puffin. Lift it and everything waits." The first touch plays.

## Touch
The bird stands 5 units ahead of the fingertip, so it is never covered. A finger keeps its bird wherever it wanders, also off the table. In two-player games each half takes one finger, and everything waits when either is lifted. The finger's way is shared out over the steps of a frame, so a soft push stays soft at any picture rate. After a touch the table takes 0.45 s to reach full speed. Arrow keys and the space bar work the same way.

## Layout (nothing scrolls, 320x568 to 430x932)
Header (table number and bird, "?", Menu). The boardwalk: the stretch's six lamps, lit where you have won, a visitor for each. The table, as large as the window allows. One sentence, two lines reserved. Replay, Pier and, after a game, Next table or Play again.
Score: one lamp a goal on the right-hand rail, yours below the middle, the other side's above; the sentence says it in numbers.

## Visual system
- **Type.** Dela Gothic One for names and headings, like the painted letters on a kiosk; Mulish 600/800 for the rest. SIL OFL. No other game here uses either. Greek text is set in Commissioner, because Mulish has no Greek. 16 px floor, 18 px running text.
- **Tokens** (`scripts/palette.gd`), contrast ratios day / dusk: ink on ground 12.3 / 15.0, ink on panel 10.4 / 11.8, soft on ground 6.7 / 9.8, text on the filled button 5.8 / 8.9, chalk on the table 6.0 / 6.5, puck on the table 8.9 / 8.1 (near half), posts 6.7 / 6.5 (near half), lit lamp on the rail 8.5 / 13.8. `tests/test_looks.gd` holds the limits. High contrast also turns the table plain white with a black puck, dark chalk and a ring round each bird.
- Birds are told apart by what they wear: nothing (you), a tuft of down, a sou'wester, a peaked cap, a bobble hat, whiskers and a tam.
- Bells have rings, posts a turn of rope, beams two bolts.

## Motion and sound
A hit throws sparks for a sixth of a second, more for a harder one; a bell sends out a ring; a fast puck draws a short streak. Wings open with speed, the beak follows the puck, visitors hop after your goal. Goal: the slot glows for 1.3 s and the chalk line is there until the next hit. Replay runs at 0.3 speed. Reduce motion: no hop, confetti, sparks or streak. Five sounds made by `tools/make_sounds.py` (hit, rail, post, bell on a five-note scale, a ferry horn for a goal), louder for harder hits; a short pulse with a hit. State never waits for animation.

## Copy voice
The keeper of an old pier: dry, kind, exact. "Your puck. Take as long as you like." Never "wrong", never "hurry".

## Text on the play screen
Title, one sentence of at most 14 words, two or three buttons. Counted by `tests/test_help_sheet.gd`.

## Help sheet
Three drawn steps, a key of every mark, three notes. There are no hints in a game of skill, so there is no "Why?".

## Nudges
Rules and 40 lines in `scripts/nudges.gd`; no native bridge, so nothing is asked or sent and the switch stays hidden. The lines have not been read by a person.

## Icon direction
One round puffin from above on a cream table, beak pointing at the fish puck, an orange life belt behind it. No text.

## Screenshot story
1 a rally 2 lift your finger and it waits 3 the chalk line of a goal 4 two players, one phone 5 bells and posts 6 the pier with its lamps 7 dusk at the lighthouse 8 larger text.

## Data
No account, ads, purchases or online play. Lamps, settings and unfinished games stay on the device; copy and restore as text. Builds with configuration send the shared anonymous usage statistics (switch in the Menu).

## Not doing
Timers, power-ups, coins, streaks, play over Wi-Fi, a difficulty that follows the score, health claims, neon.

## Events for a later measurement
Only the shared kit's allowlisted events are sent (app opens, sessions, active days). Useful later, not built: game finished (table, score), replay opened, two-player game finished.
