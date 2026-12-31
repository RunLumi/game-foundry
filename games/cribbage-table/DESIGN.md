# Cribbage Table — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

> **Emotional promise:** the cosy rhythm of a cribbage evening — *"fifteen two, fifteen four, and a pair is six"* — with a patient partner who always counts out loud.

## Why this game exists
Cribbage is beloved by older players but hard to learn and to count. Our improvement: **every point is counted on screen, the board pegs itself, the computer never rushes you, and after each hand you can see whether your throw was the right one**. Hypothesis only.

## Fantasy & context
A honey-maple cribbage board on a cabin table, two pegs (cobalt and cranberry) racing round 121 holes, cream cards with clear corners. Sessions 10–20 minutes per game; deals are natural stopping points (saved after each).

## First 30 seconds
1. Opens on a dealt hand of six. Line: *"Choose two cards for your crib."*
2. The play begins with a large running count. Line: *"Play a card. Fifteen and 31 score 2."*
3. At the count the lines appear one by one and light their cards. Line: *"Every point is counted for you."*

Each line goes away by the action it teaches; there is no "Got it" button. The rules are behind "?".

## Core loop & pacing
Throw 2 → starter → play in turn (the computer's card turns up after 0.6 s) → the count, one line every 1.4 s or by the key (at once with Reduce motion) → next deal. Race to 121.

**The first to 121 wins at once.** The hands count in order (the other player's, the dealer's, the crib) and counting stops at the hand that wins. Until 1.0.2 all three were added first and the player was looked at first, so about 1 match in 17 (32 of 549 simulated) named the wrong winner. The loser of a match deals first in the next one.

**Controls:** tap a card, then the key; in the play a second tap on the same card plays it. Undo takes back a card in the play; a throw stays, because the starter has been seen. The lamp lifts the cards the computer would choose in your place, and "?" says why.

**The computer** (`scripts/thinking.gd`) throws by the exact average of the four cards kept over all 46 starters, plus or minus what the two cards are worth in the crib (`tools/crib_table.py`). In the play it weighs its points against the likely best answer. It is handed only its own cards, the starter and the cards played. Against the 1.0.2 player it wins about 0.8 points a deal (standard error about 0.07 over 1,359 deals, both ways round); the goal had been 1.0.

**Last hand:** your throw's place among the 15 possible ones, the three best with their averages (hand, crib, total), then every counted hand again. It names the place and the better cards and never calls a throw a mistake. A difference under 0.05 is no difference. Suits in the crib (a flush) are left out of the crib's average.

## Retention (ethical)
- **Table record** (menu, end of a match): games, won, best hand. No losses, percentages or streaks. Recorded once, when a match ends in play.
- **New best hand:** when your counted hand scores at least 8 and beats your best ever.
- **A hint at every turn** (menu, off by default) shows the hint without the lamp.
- **Resume:** the hand in progress is saved after every action and restored after strict checks (`scripts/saves.gd`: 52 distinct cards, the count equals the cards). Any doubt deals fresh. A relaunch during the count starts the next deal; the points were already given.
- **Review request:** the system's own, after a finished match, by the shared gate (three matches on three days, once per release).

## Visual system
| Token | Hex | Use | Contrast |
|---|---|---|---|
| `TABLE` | `#3B2A20` | full-bleed dark wood + grain | |
| `MAPLE` | `#E5BE86` | the peg board strip (rounded, 2-row hole track drawn as dots) | |
| `MAPLE_DEEP` | `#B98B52` | holes, board edge | |
| `CREAM` | `#FFFBF2` | cards, panels | |
| `INK` | `#2A1E17` | text on cream/maple | 15:1 on CREAM, 9.1:1 on MAPLE |
| `COBALT` | `#2D5DA8` | your peg + your labels (+ the word "You") | 6.3:1 on CREAM |
| `CRANBERRY` | `#A12F3F` | computer peg + labels (+ name) | 6.9:1 on CREAM |
| `GOLD` | `#E8B04A` | selection lift ring, counting highlight | |
| `ON_TABLE` | `#F3E6D3` | text directly on TABLE | 11:1 |

**Type:** Lora (`games/note-and-dissolve/fonts/Lora-Variable.ttf`) 700 for scores/title/count; Nunito (`games/pneuma/fonts/Nunito-Variable.ttf`) 600/700 UI.

**Layout (1.1.0):** everything on one screen from 320x640 up, nothing scrolls. Header (name, "?", menu) · two plaques with the peg shape of each player (yours round, the computer's square) · the board · the table · one status line of two rows · undo, hint, last hand and the key. The table takes the height that is left and the cards grow with it (`scripts/table.gd`). The crib lies on its owner's side, under the owner's plaque and with the owner's peg beside its name; the starter lies on the other side. During the count the four cards and the starter stand under the disc, those that score have a gold edge, and the lines add up below. The window is designed at 375x640, so text has its real size on small phones.

**Board:** four rows of thirty holes in groups of five, there and back, and one last hole for 121. Two pegs a side, as on a real board: the filled one is the score, the hollow one the score before.

**Layout until 1.0.2:** title row + Menu; **peg board** — a horizontal maple strip with two tracks of holes (render 121 as 4 visible segments of 30 + home, drawn in `_draw`), pegs as colored circles with white outline, current scores 40 pt beside each track; **opponent hand** (face-down `card_face`, fanned, small); **play area** — running count "Count 21" in a large maple disc, played cards overlapping left→right; crib pile and starter card; **your hand** — 4–6 `card_face` cards, 70×100 min, fanned with slight rotation; selected = lifted; **action key** (Discard to crib / Play / Go / Next count) brass-gold, 58 px; narration line.

**Languages (1.1.0):** 75, machine drafts, native review pending; English is the reference. Lora and Nunito draw Latin, Cyrillic and Vietnamese; a bundled Lato Bold subset draws Greek and the rest of Latin Extended; Noto Sans SC/TC subsets draw Chinese; other scripts use device fonts. The menus mirror in Arabic, Hebrew, Persian and Urdu; the table keeps its sides.

**Cards:** `card_face.gd` with `four_color` from the settings sheet ("Four-colour suits" switch, default off), CREAM paper, INK, red `#B3261E`.

**Iconography:** pegs, board holes, cards. App icon: maple board corner with cobalt + cranberry pegs and a fanned 5♥.

## Motion language
| Event | Motion | Sound/haptic |
|---|---|---|
| Select card | lift (10 px) + gold ring | tap |
| Play card | card flies from hand to play area (position tween 220 ms) then `pop` | place |
| Points scored | peg hops hole-to-hole along the track (50 ms/hole, max 1 s) + "+2 fifteen" chip | chime |
| Go / 31 reset | count disc flips back to 0 (scale y) | page |
| Show counting | each scoring combo highlights its cards (gold ring) as its line types in | tap per line |
| Win | winning peg reaches 121 → board `sweep`, `celebrate` cobalt/gold/cream, summary "You won 121–97 · best hand 16", **New game** | solve |

## Audio direction
Marimba-on-wood (generated). Gentle peg "tok".

## Accessibility
Rank + suit as text and shape; peg colors always paired with names; count disc 40 pt; scores spoken in accessibility names ("Fifteen two, fifteen four, pair for six"). No time limit on your plays.

## Copy voice
Patient club regular. "Fifteen for two." "Go — the computer can't play under 31, you get one." Never "Oops".

## Events (E2)
`deal` · `discard` (2 cards to crib, starter cut, his heels) · `peg_play` (you/computer, points, Go, 31, last card) · `count_line` (stage, owner, label, points) · `new_best_hand` · `match_end` (recorded once) · `resume` · `hint_shown` · `undo` · `last_hand_opened`. Names for the design record only; the build sends no game-specific event funnel.

## QA modes
`deal`, `throw`, `mid`, `show`, `counted`, `last`, `win`, `menu`, `help`, `language` (`scripts/qa_hooks.gd`).

## Not doing
No wagering, ads, timers or online play. No muggins and no counting by the player yet (asked for by experienced players; the next candidate). No nudges, no backup of progress.

## Open validation
Counting comprehension and pace with adults 40+ untested; computer discard quality reviewed by experienced players pending.
