# Dominoes Table — design system

Skills loaded for this build: `gamedev:card-game` (turn flow, hidden hands), `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:game-ai`, `gamedev:godot-gdscript-headless-testing`. Third-party skill text was read and adapted, never executed.

## Why this game exists
Four calm, offline, ad-free, untimed domino games against the computer for adults 40+ who already know dominoes: Draw, Block, All Fives and Mexican Train. This is a hypothesis to test with players, not proven demand; `docs/discovery.json` targets "dominoes offline". Store state: `store/release-status.csv`. The player job: a relaxed round at the kitchen table, with tiles you can read at arm's length, undo for a mistaken move, and hints that explain themselves.

## Fantasy & context
A slate-green table under a low lamp, ivory tiles with a brass pin, an ochre lip on every tile you can play.

## First 30 seconds
The app opens straight into round 1 with you to lead. A coach line teaches by doing and advances on the real action:
1. "Tap any tile to lead." (advances when you play it)
2. "Match a number at either end." (advances on your next play)
3. "No match? Draw from the boneyard." (clears on your first draw, or your third play)

First real move: one tap on a raised tile. Signature moment: the round-end sheet that turns the computer's remaining tiles face up and counts the pips ("Domino. You went out", "+23"). No splash, streaks, timers, currency or ads.

## Core loop & pacing
Play a tile that matches an open number at either end of the chain. If none fits, in Draw mode draw from the boneyard (it lights up) until one does; in Block mode, or with the boneyard empty, pass. Round ends when someone plays their last tile or both pass in a row. The computer replies in under a second (instantly with Reduce motion). Nothing is timed. Undo takes back your last play, pass or draw, together with the computer's reply, back to the deal; it never crosses a finished round (the score is already added). Up to 60 steps are kept.

Rules as built (house rules are in the README): double-six set, 7 tiles each, 14 in the boneyard. Odd rounds you lead with any tile, even rounds the computer leads. No spinner, so every double simply leaves the same number open. Going out scores the pips left in the other hand; a blocked round scores the difference to the lower hand (a tie scores nothing); first to 100 wins.

## All Fives (1.1.0)
Muggins with a spinner, to 150. The table does the adding: a counter above the tiles shows the sum of the open ends and turns gold on a multiple of five; a tile that would score wears its points at its lower edge; a chosen tile shows the points at each end it fits. A switch turns the marks off ("Show the points before you play"). The counter always stays.

- **Rules as built:** double-six set, 7 tiles each, draw until a tile fits. The first double is the spinner; its two short ends open once a tile lies on both long sides. Every lead and play scores the sum of the open ends when it is a multiple of five; a double at an end counts both halves; an empty end of the spinner counts nothing. Going out adds the pips in the other hand, rounded to the nearest five; a blocked round adds the rounded difference. 150 is checked after the round; a level score plays on.
- **Layout (`cross_layout.gd`):** the spinner is in the middle and each arm turns the same way at the edge of the panel, so four arms never cross. The middle moves off centre when one arm is long. Half tiles are 38 down to 15 px; the middle of a very long arm folds into three dots (5 of 7,852 tested layouts, all in the smallest panel).
- Two ends that show the same number and count the same are offered as one place.

## Mexican Train (1.1.0)
**Promise:** you always see where you may play. One row per train, all on one screen, no panning.

- **A row, left to right:** a raised flag (open) or a lowered barrier (closed); the name and how many tiles that player holds (the Mexican Train has an engine instead); earlier tiles folded into a stack with their number; the last tiles; the number to match. A row you may use is lighter. When the chosen tile fits, the row gets a gold frame, a gold number and an arrow, and the whole row is the target. A double that must be covered turns the number solid ivory and frames the row. Your own train is the lowest row, next to your tiles.
- **Rules as built (house rules):** double-nine set; 12, 11 or 10 tiles for 2, 3 or 4 players; round 1 on the double nine, then eight and so on; 5 or 10 rounds. One tile a turn on your own train, the Mexican Train or a train with a flag. A double must be covered at once, by you or else by the next player who can; a double whose number is all on the table needs no cover; a double may be your last tile. Nothing fits: draw one, play it if it fits, else pass and your train is open until you play on it again. The round ends when someone is out, or when the boneyard is empty and everyone passes in a row. Pips left are added up; the lowest total wins, a tie is shared.
- **"Lay out as a train":** the key in the middle of the bar puts the longest train you can make first, turned so that the numbers meet, over a gold rail.
- **Computers (`train_ai.gd`):** Ada, Ben and Cora. Relaxed lays its heaviest tile. Sharp keeps its longest train and sends other tiles to open trains. One visible step each 0.75 s: a draw is shown as a draw. They read their own hand, the trains and the flags only (tested by swapping the hidden tiles).
- **Fairness, measured:** three equal computers over 600 deals won 196, 200 and 198 rounds. Sharp kept 11.4 pips a round against 19.4 for Relaxed. This is simulation, not player evidence.
- **After the round** every hand lies face up with its pips and totals, best first.
- **Pips:** each number also has its own colour, as on the sets sold for this game (all at least 4.5:1 on ivory, `tests/test_contrast.gd`). The count decides; colour only helps.

## Four games, one table (1.1.0)
The picker is the first thing in the menu. Changing the game parks the round you leave, with its scores, and opens the other where it was; undo does not cross a change. The title line names the game and round.

## Review request (1.1.0)
`scripts/foundry/` (shared kit). Trigger: the player presses Next round or New game after a finished, saved round. The kit asks the system at most once per release and once in 120 days, after rounds on three different days, for every result. One budget for all four games. No own dialog; nothing happens on builds without the system service.

## Retention (ethical)
A running score, "Games won X of Y" and "Rounds won X of Y" in the menu (each round counted once, ties count as played). No streaks, daily pressure, currency, energy, notifications or ads.

## Visual system
| Token | Hex | Use | Contrast |
| --- | --- | --- | --- |
| TABLE | #1F3A33 | page (slate green) | |
| TABLE_DEEP | #14261F | grain, chain panel | |
| SLOT / SLOT_EDGE | #2B4B42 / #8FB3A5 | pressed ghost button, outlines | edge 5.35:1 on TABLE |
| ON_TABLE | #F4EBD3 | text on the table, dashed ends | 10.33:1 on TABLE |
| IVORY | #F6EDD6 | tiles, sheets | |
| THICK | #BDB08C | tile thickness (the lip under each tile) | |
| INK | #1B1F1D | pips, text on ivory and on gold | 14.28:1 on IVORY, 5.63:1 on GOLD |
| SOFT_INK | #46524B | secondary text on sheets | 7.01:1 on IVORY |
| GOLD / GOLD_EDGE | #C9892B / #6B4410 | accent fill, playable edge, primary key | edge 4.15:1 on TABLE (3:1 needed) |
| GOLD_TEXT | #E3AA4C | score numbers on the table | 5.91:1 on TABLE |
| TILE_BACK | #10201B | face-down tiles and the boneyard | |

Contrast of all live text is checked by `tests/test_contrast.gd`, also with High contrast on. Type: **Source Serif 4 Bold** (variable file, weight pinned to 700, optical size set; title, scores, step numbers) + **Lato** Regular/Bold (UI and body), both OFL in `fonts/`. Neither is used by Freecell Table (Fraunces / Nunito) or Gin Rummy Table (IBM Plex Serif / Atkinson).

Marks, never colour alone: a **playable** tile is raised 7 px with a gold edge; a **chosen** tile is raised higher with a thicker edge and the open ends it fits light up (gold fill plus an arrow pointing outward); a **hinted** tile also wears a ring and a gold marker above it; the **last tile played** has a gold bar under it; an **open end** is a dashed square showing the number to match as pips; the **boneyard** is a drawn stack of face-down tiles that raises when drawing is what you must do. Every tile, end, stack and chip carries an accessibility name ("six-four, can play", "Left end, four", "Boneyard, 14 tiles. Tap to draw one", "Pips in your hand: 23").

## Layout
Computer name, score and face-down tiles on top; the chain on a dark rounded panel; a bar with the boneyard (count beside it), your name and score, and your pip total; your seven tiles in one row of up to seven (two rows from eight tiles, three from fifteen), centred. The chain flows in reading order like text and wraps to the board width; its tile size shrinks from 40 to 20 px per half-tile only as far as needed, so a full chain still fits without scrolling. Hand tiles are about 50 by 90 px on a phone, so the whole tile is the tap target and no two tiles overlap. The open-end buttons are 48 px touch targets drawn smaller.

## Event list
| Event | Sound | Motion | Status line |
| --- | --- | --- | --- |
| Tap a tile with one place | place | glide to the chain, pop | "Computer played 6-4." after its reply |
| Tap a tile with two places | tap | raise and pop; ends light | "Tap a lit end." |
| Illegal tile tap | error | shake | "Needs a 3 or a 5." |
| Draw | place | tile flies from the boneyard | "No match. Draw a tile." until one fits |
| Pass | tap | none | "You passed." |
| Undo | tap | tiles return to their places | cleared |
| Hint | tap | ring and marker on the tile | "Try the lit tile." ("Why?" in the ? sheet) |
| Round ends | flourish or chime | round-end sheet | "You went out. You score 23." |
| Computer level change (menu) | tap | none | menu redrawn, round goes on |

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Choose a tile | raise and pop | static raise |
| Play / draw | tile glides to its place in 0.2 s (a drawn tile flies from the boneyard, the computer's from its row) | snap |
| Illegal tap | short shake and a reason | reason only |
| Win the match | celebration burst | none |

## Audio direction
Kit sounds: soft tap, a tile place (card-place sample), a low error tone, a flourish for a won round, a chime otherwise. Sound and Vibration switches are in the menu.

## Copy voice
Short, plain, adult. The status line holds at most 10 words ("Needs a 3 or a 5.", "Computer played 6-4."). No exclamation marks, no praise for routine moves, no brain or health claims.

## Accessibility
16 px text floor, Larger text, High contrast, Reduce motion, 44 pt targets on all buttons, safe-area insets, undo for any move inside a round, and a "?" sheet with the rules in three illustrated steps, a key to every mark and "Why?" for the last hint (it says why the tile, the draw or the pass is right).

## Not doing
Online play, chat, coins, tickets, ads, streaks, a double-twelve set (a hand of 15 does not fit a phone at a readable size), numbers instead of pips, moving tiles about by hand.

## Known limits
- Return nudges (AGENTS.md, 2026-12-14) are not built. No backup or export of progress.
- The computer plays from its own hand and the open ends; it never reads your tiles. **Relaxed** (default) plays its heaviest tile. **Sharp** (menu, saved as `opp_level`) also counts the tiles it can see (its hand and the chain) and keeps open the numbers you are likely short of. In a seeded simulation (`tests/test_opponent_level.gd`, 800 rounds per mode, seats swapped) Sharp scored 12,226 points to Relaxed's 7,093. Hints always use the Relaxed reasoning.
- Draw and Block have no spinner, and doubles are drawn lengthwise like any tile.
- The chain wraps in reading order, so a long chain's two ends can sit in different rows; the ends are labelled left and right.
- Pips are counted, never typed numerals, so very small chain tiles at the 20 px floor have small pips.
- Undo stops at the end of a round.
- Public Sans was not available offline in the repo, so Lato is the sans.
- In-game text is in 76 languages, 75 of them machine drafts with native review pending. Reviewers should check the domino words first: the agents were unsure of "boneyard", "tile" and "double" in several languages (Romansh, Lao, Khmer, Burmese, Amharic, Swahili, Zulu, Georgian, Armenian, Mongolian, Kyrgyz, Kazakh, Azerbaijani), and the Draw and Block mode names are descriptive rather than established terms in most languages. Hebrew "You" uses the plural אתם.
- Non-Latin scripts other than Chinese draw with the device's fonts, which differ by phone; they were checked on macOS fonts only, not on an iPhone or Android device.
- Not tested on a real device or with players. Age fit is not validated.
