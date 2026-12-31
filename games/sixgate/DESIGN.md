# Sixgate — design brief

Store name **Sixgate: Ludo**; bundle and package `com.streamentry.sixgate`; version 1.0.0, build 1. Idea IR-179, rank 22 in `docs/portfolio/top-250.csv` ("ludo offline no ads"). **Demand not validated. Age fit not validated.** Built under the owner's launch-factory task on 2026-12-31.

Skills loaded: `gamedev:game-ui-ux` and `gamedev:game-feel`. Both were loaded after the first playable build and used as a checklist on it, not before the design: focus on opening every sheet and focus kept inside it, no colour-only signal, 16 px floor, one tween per effect that is killed before it is started again, every motion ends at its rest value, a Reduce motion switch. Nothing else from the skill index was loaded.

## Brief
- **Player and job.** An adult of 40 or older who knows Ludo from a real board and wants to play it on a phone, alone against the device or with family beside them, offline, without ads, coins or an account.
- **Search phrase.** "ludo offline no ads" (US, en-US). Search volume: unknown.
- **Recurring complaint (read on 2026-12-31, 77 one- and two-star App Store reviews across six rival apps, see `docs/discovery.json`).** "The dice are rigged" is the most common, in all six. Then pay-to-win, ads in the middle of a game, crashes and lost coins, bots posing as people, abuse in chat.
- **Our intended advantage (hypothesis, untested with players).**
  1. *Before you move, you see it.* After the roll every token that may move has a halo, a line to where it would land and a badge for what happens there. One tap moves.
  2. *Dice you can check.* Die number i of a game is a fixed function of the game's seed and i. It does not know who rolls. The "?" sheet shows how often each face came up for each side.
  3. *Calm and fast.* Nothing pops up. The computer's turns run at the pace you choose and its moves stay drawn on the board.
- **Targets, not results.** The first tap is a roll and the first roll is a move (counted from the code: the game opens with one token out; **not timed on a device or with a player**). A tap on the die rolls, plays your waiting single choice, or says why not; the one exception is the fraction of a second while your own move is being shown (`tests/test_scene.gd › _die_answers`, `tests/test_regressions.gd`).
- **Stop condition.** If 60 days after going live the listing has fewer than 50 first downloads, do not expand it; fold it into a future board-game suite instead.

### Rivals (read from App Store and Google Play listings on 2026-12-31 only)
**None of these was installed or played. Every comparison below is a hypothesis.** Full table with links and numbers: `docs/discovery.json`.

| App | What the listing showed |
|---|---|
| Ludo King (Gametion) | Offline against the computer and pass-and-play; coins, diamonds, voice chat, clubs; in-app purchases; Play says "Contains ads". |
| Ludo Club (Moonfrog) | Offline mode and computer; coins, daily bonus, chat; in-app purchases. |
| Ludo STAR (Gameberry) | Online first; chat, clubs, tournaments; in-app purchases; Play says "Contains ads". |
| Classic Ludo Offline & Online (S. Kanakaraj) | Offline with any mix of computer and people; online with Facebook friends; no coins mentioned; last updated 2023-12-23. |
| Ludo Offline: Dice Board Game (Shenzhen Qingxin) | Single player and local play for 2 to 4. |

Where we expect to lead (untested): no ads, coins, purchases, chat or account at all; the landing square and its outcome shown before the tap; a dice record; the computer's moves left on the board; marks as well as colours. Where we trail: online play (none), friends lists, themes, any ratings, any player evidence, brand recognition (Ludo King lists over a billion downloads on Play), and whatever these apps do well that a listing does not show.

### Standalone or suite
No game of ours has these rules. The nearest is Backgammon Table: also dice and a race, but two sides, fifteen checkers each, points and a doubling cube. Millpond, Hopstitch, Checkers Porch and Long Acre have no dice. So this is not a mode of any of them. **Risk, stated plainly:** Apple may still see many board games from one account as similar (guideline 4.3(a)). Review date: 60 days after going live.

## Design thesis
A walled garden courtyard seen from above, painted flat: four yards with lawn and shrubs, a gate in each wall, a path of pale tiles, and turned wooden pawns. Daylight is sunlit plaster; Dusk is the same courtyard under lanterns.

- **Three adjectives:** sunlit, plain-spoken, unhurried.
- **Signature moment:** the gate. Roll a six and your yard's gate swings open (0.42 s, a slight overshoot); it shuts when the turn passes.
- **Unconventional choice:** the tray under the board. A Ludo board on a phone has squares of about 24 pt, too small to tap with confidence, so every choice is also one large card: your token, an arrow, and the badge of what the move does. The board shows where; the card is where the thumb goes. While there is nothing to choose, the latest rolls stand there instead, each with the mark of the side that rolled it: the answer to "the dice are rigged" is on the play screen, not only behind "?".
- **Recognisable with name and colour hidden:** four rounded walled squares with a gate each, round pawns with a ring, bar, dot or diamond, a die at the lower left with cards beside it.
- **Not like its siblings:** no slate and chalk (Millpond), no felt and buttons (Hopstitch), no leather and points (Backgammon Table). Type pairing Piazzolla + Sofia Sans is used by no other game here.

## Rules as built
Tested in `tests/test_rules.gd`, written before `scripts/rules.gd`.
- A loop of 52 squares, a home column of 5 for each side, then home. Each side's start square is 13 on from the last one's. A token walks 56 steps from its start square to home.
- **Sides.** Two, three or four; each is a person or a computer. **Tokens.** Four each, or two in a Quick game (the default for the first game).
- **A turn.** Roll one die and move one token by it. If no token can use the roll, the turn passes.
- **A six** lets a token leave the yard onto its start square, and gives another roll, used or not. **Three sixes in a row** lose the turn: the third is not played.
- **Capture.** Landing on a square with another side's token sends it back to its yard. Nothing extra is rolled for it.
- **Safe squares.** The four start squares and the four star squares, 8 on from each start. Nobody is captured there, also not on someone else's start square. A home column is its side's alone.
- **Home** needs the exact roll.
- **The end.** The first side with every token home wins and the game stops.
- **Start with one token out** (switch, on by default): each side begins with one token on its start square, so the first roll is a move. Off is the strict rule.
- **Blocks** (switch, off by default): two tokens of one side on a plain square cannot be landed on or passed by the others. Off: they are captured together. Two tokens on a safe square are never a block.
- **Passing the phone.** For 0.6 s after the turn goes from one person to another the die ignores taps, also when a computer played in between, so a double tap never rolls the next person's die (`tests/test_pass_and_play.gd`). One person against computers, a second roll after a six, Undo and a new game are not held up.
- Who starts moves on by one seat each game; a person starts the first.

## The dice
`rules.gd › die_at(seed, i)` is a 32-bit integer hash of the seed and the roll number, with the four values that would favour faces 1 to 4 thrown away. The seed is drawn once, when the game is dealt, and saved at once, so a restart cannot deal other dice. Nothing else enters: not the side, the level, the board or an earlier choice. `tests/test_dice.gd` checks the spread (60,000 dice of one game and across games), pairs in a row, that die i is the same at every table, that the record equals what was rolled, and that each seat's share of sixes over 240 games is within four standard deviations of a sixth.

## The computer
It sees the board and the rolled die. `scripts/ai.gd` never reads the seed, the roll count or the generator (`tests/test_ai.gd › _no_peeking`).
- **Easy** picks any legal move.
- **Steady** captures if it can, else leaves the yard, else reaches a safe square, else moves its token furthest on.
- **Sharp** judges its whole position after each move: how far its tokens have come, less what each stands to lose. The risk of a token is the chance that one roll of another side (a face, or a six and then a face) lands on it, times all it has gained. A captured token counts what it had gained, more when it belongs to the side in front.
- Measured (2026-12-31). Two sides, 200 games each (`tests/test_ai.gd`): sharp beat easy 180 times, steady beat easy 176, sharp beat steady 128. Four sides, two sharp and two steady seats, 1,200 games on seeds not used for tuning: sharp seats won 56.2 % (standard error 1.4; chance is 50 %; the version before won 51.7 %). A small edge: Ludo is mostly dice. Quick games with two tokens and games against people: not measured.
- The four computer seats are named Aloe, Bay, Cress and Dill.

## The board shows the move
| Mark | Meaning |
|---|---|
| Ring, bar, dot, diamond on a pawn | The four sides |
| Star on a tile | A safe square |
| Coloured tile with a side's mark, by a gate | A start square, also safe |
| Halo round a token | It can move |
| Line and ring | The path and where it would land |
| Badge: cross / star / house / gateway / two bars / arrow head | It captures / lands safe / gets home / leaves the yard / makes a block / plain move |
| Dashed arrow in a side's colour | That side's move since you last rolled |
| Dashed ring | The hint |
| Pips beside a name | Tokens home |
| Coloured tiles / middle square | That side's way home / home |
| Heavy border round a name | This side is playing |
| Thick ring round the die | Tap to roll |
| Small dice beside the die | The latest rolls, newest first |

Every line of this table is in the key behind "?" (`tests/test_help_sheet.gd`).

Colour is never the only signal: each side has its mark, each outcome its own shape, the side to play a heavy border.

A tap on the die always answers: it rolls, or the status line says why not ("Wait: Bay is playing.", "Already rolled. Move a token with a halo."). After the end it opens the result.

## First 30 seconds
The game opens on the board, your roll, one line: "Tap the die to roll." No splash, menu or sign-in. The first game is a Quick game for four with one token out, so the first roll moves a token. Three coach lines, each shown only until you have done the thing once: roll ("Tap the die to roll."), choose ("Tap a token with a halo. Its badge shows what happens."), gate ("Only a six opens your gate.").

## Layout
Header (name, "?" and Menu), a chip for each side, the board, one status line, the tray (the die and a card for each choice, or the latest rolls), Undo and Hint. The die **never changes place**: a centred die that moved aside after the roll would put a card under a finger that taps twice. It grows from 56 or 68 pt to 96 pt with height the board cannot use, and the cards with it (`tests/test_tray.gd`). What is still free above the board and below its sentence is a border of flowering shrubs, never behind text. A side's name is never cut: it takes the chip's whole width, then a smaller size down to 16 px, then two lines in every chip (`tests/test_chip_names.gd`, 37 languages). `scripts/fit.gd` makes spacing and buttons smaller in short windows and with Larger text so nothing scrolls; the status line keeps room for two lines so the board never moves. Sheets rise from the bottom, keep keyboard focus inside and give it back.

## Visual system
- **Type.** Piazzolla 700 for the name, headings and numbers; Sofia Sans 500/700 for everything else. Both SIL OFL, both cover Latin, Greek and Cyrillic. Scale: 28 name, 26 sheet title, 20 heading, 18 body and buttons, 16 small. 16 px floor.
- **Looks.** Daylight and Dusk; Automatic follows the device.
- **Colours** (`scripts/palette.gd`). Daylight: plaster `#F4ECD9`, panel `#E9DDC3`, ink `#2B2118`, soft ink `#5A4838`, leaf `#234B36`, tile `#F6EBD0`, joints `#CDB98E`, lawn `#A9C189`; sides blue `#2A6F97`, clay `#B5462C`, ochre `#D8A21F`, plum `#6C3A78`; hint teal `#0B6F6A`. Dusk: ground `#1F1A26`, panel `#2D2636`, ink `#F4ECDD`, lantern `#F0B95C`, tile `#4A4254`, lawn `#3C5142`; sides `#62AEDD`, `#E67A58`, `#F0C452`, `#C08FCD`; hint `#6FE3D6`.
- **Contrast.** Daylight: ink on plaster 13.4:1, soft ink on panel 6.4:1, button text on leaf 8.7:1, marks on their pawns 4.8:1 to 7.4:1, star on tile 4.4:1. Ochre on a tile is only 1.9:1, so every pawn has a dark foot (13.3:1). Dusk: ink on ground 14.5:1, marks on pawns 6.5:1 to 11.3:1, pawns on tiles 3.3:1 to 5.8:1. `tests/test_looks.gd` checks marks at 3:1 and every sheet's text at 4.5:1, and 7:1 with High contrast.
- **Spacing.** 6 pt page margin, 8 pt between rows (4 in short windows), 14 pt corner radius on buttons, 18 on sheets.
- **Material** (`scripts/ground.gd`, drawn by code, no texture files). One morning light from the top left, as on the icon: walls have a lit edge and a shaded foot and throw a shadow, lawns lie lower than their walls and are mown in bands, every paving stone has its own slight shade, shrubs have lit leaves. At Dusk a lantern glows by each gate. The courtyard is drawn once and again only when the sides, the look or the size change; the marks and tokens are drawn over it.
- **Icon brief.** The courtyard from above reduced to one yard: a clay wall, a lawn, the gate standing open and one blue pawn with its ring stepping out onto a pale tile. No text. The icon in this build was generated with Codex image generation from a layout drawn by the game's own painters (`art/make_icon.gd`); see `art/README.md`.

## Motion and sound
A token hops square by square (0.075 s a square at Brisk, 0.15 s at Calm, none at Instant), with a short beat before a computer's roll and move (0.32 s, 0.75 s, none). The die tumbles for a quarter of a second. The gate swings on a six. With Reduce motion nothing hops, tumbles or swings; the steps still come one at a time. Sounds are the shared CC0 set (`assets/sfx/CREDITS.txt`): a tap for a roll, a chime for a six or a capture, a longer one for a token home. Sound and vibration can be switched off.

## Copy voice
Plain and short, like someone at the other side of the table. "You rolled a 3: no move." "Bay sent you back to the yard." Dry rather than excited: one exclamation mark in the whole game, on your own six.

## Hint
Shows the move on the board and its card first; "?" gives the reason. The move is usually the sharp player's; when that would be a plain move, the hint is the choice that lands least in reach, so that its reason is true. The reason is one of eight sentences, each tied to a fact the code checks: the only token that can move; gets home; captures; steps out of reach; leaves the yard; lands safe; makes a block; or "nothing better is on offer, so it moves the token that risks least". `tests/test_ai.gd › _hints_are_true` and `tests/test_regressions.gd › _hint_reasons` check them against an exact one-die reach.

## Undo, save, records
- **Undo** takes back your last move while no die has been rolled since, if you had more than one choice. The die stays what it was. It cannot reach past a roll: otherwise a player could look at the dice to come and choose again. Before a computer rolls after your move there is a 0.9 s pause, at every pace, in which Undo still works.
- Every roll and move is saved. A restart resumes the game exactly: before a roll, after a roll with the move still to choose, or in the middle of a computer's turn.
- Finished games are counted: won and played against the computer, and games shared on the phone. A copy of the game and the settings can be put on the clipboard as readable text and brought back. A game in play that is brought back keeps its board and the die already rolled but gets new dice from the next roll on, so a copy cannot be used to look at the dice to come. When there are several choices, each token and its card carry the same number.

## Return nudges
**Not in the build.** The trigger rules and two banks of 20 lines exist in `scripts/nudges.gd` and pass `tests/test_nudge_rules.gd`, but there is no native notification bridge, so nothing is asked or sent and the two switches stay hidden. The lines were written by the building agent and **have not been read by a person**, which AGENTS.md requires before any may be sent.

The idea, for when the bridge exists: the gardeners talk about the courtyard as it really is. An unfinished game left on your own turn is spoken of by the computer player who is ahead in it ("Bay has left the die on the wall for you. It is still your roll."). A game lost with all but one token home, and the last one on its final twelve squares, earns one dry line from the winner ("Cress got home one token ahead of you and has mentioned it since."). No line states a number or a position the game has not checked. Nothing is earned by a shared game, an untouched game, a win or a plain loss.

## Review request
The shared rule (three finished games on three days, one request per version, 120 days apart) asks Apple's or Google's own review dialog through `addons/foundry_review`, only after the result sheet is closed. Every finished game counts, won or lost. **The dialog itself has not been seen on a device.**

## Screen readers
Every token that can move is a button named by side, place and outcome ("You, 12 squares from home, captures"), and so is its card. The die says what it will do. The status line is a polite live region whose description counts each side's tokens home, in the yard and on the path. The dice record is read out per side. **Not tried with VoiceOver or TalkBack.**

## Screenshot story (store)
1. A roll with three choices: paths, landing rings, badges, cards. 2. A capture on offer. 3. A six and the open gate. 4. The dice record in the "?" sheet. 5. The players sheet (people and computers). 6. Dusk. All from the real build through `tools/qa_shot.gd`.

## Data
No account, no ads, no purchases, no online play. The game is saved on the device only. Builds that carry the configuration send the shared anonymous usage statistics (app opens, sessions, active days); the switch is in the menu. The server works out a country from the request. The privacy manifest in `export_presets.cfg` declares exactly that: Product Interaction, Coarse Location and Device ID, not linked, no tracking. The Menu links the privacy policy and the support page.

## Not doing
Online play, accounts, ads, purchases, coins, chests, spins, chat, timers, streaks, themes, a second die, bonus rolls for captures, playing on for second and third place, teams.
