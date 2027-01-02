# Kitchen Table Cassino: design

Made 2027-01-02 for queue rank 95 (IR-172). **Demand not validated. Age fit not validated.** The product brief, the rivals and the rules are in [docs/CONTRACT.md](docs/CONTRACT.md).

## The idea

Cassino is the game a relative taught you at the kitchen table: you fish cards off the table with sums. The screen is that table: a checked oilcloth, the deck, the loose cards, and a build held together by a **wooden clothes peg** with its value burnt into the wood. The score is written on a **receipt** torn from the pad by the fridge, one line per point, each line naming the card that earned it.

Audience: adults 40+. Nothing is hidden behind gestures: tap a card in your hand, the table shows what it can do, press the button that says it in words and numbers.

## Palette (tokens in `scripts/theme.gd`, contrast checked by `test_contrast`)

| Token | Colour | Use |
| --- | --- | --- |
| `OILCLOTH` | `#2F524B` | table ground |
| `OILCLOTH_CHECK` | `#37605A` | the check pattern |
| `PAPER` | `#FAF4E6` | cards, receipt, sheets |
| `INK` | `#1F2A2B` | text on paper |
| `ON_CLOTH` | `#FAF4E6` | text on the oilcloth |
| `BEECH` | `#D9A968` | clothes peg |
| `ENAMEL_RED` | `#A8332A` | your side, red suits |
| `ENAMEL_BLUE` | `#24527F` | the computer's side |
| `SPRING` | `#8A9096` | peg spring, rules and dividers |
| `BUTTER` | `#F2D16B` | highlight of the cards a move would take |

Text pairs must reach 4.5:1 (large text 3:1). A side is never shown by colour alone: your peg sits upright with "You" under it, the computer's hangs with its name.

## Type

- **Bitter** (OFL, `fonts/OFL-Bitter.txt`): title, peg values, receipt numbers.
- **Commissioner** (OFL, `fonts/OFL-Commissioner.txt`): everything else. Latin, Greek, Cyrillic.
- Other scripts: the language loader attaches device fonts; Chinese uses bundled subsets built by `tools/make_cjk_fonts.py` after translation.
- Body 18 px at 375 wide; nothing under 16 px. "Larger text" switch scales by 1.2.

## Screens

1. **Home** (the table laid): title, the computer player's name and level (Nan Gentle, Uncle Ray Careful, Great-aunt Dot Crafty), Continue or New game, the running game score as a small receipt, buttons: Rules (help), Settings, The tally.
2. **Play**: top strip (home button, computer's card backs, "?"); the message line with the computer's last move written as a sum; the table (loose cards in rows, builds with pegs); your four cards; the action bar with the move for the current selection. Pack icon with cards left and "Last deal".
3. **Receipt** (end of hand): prints line by line; each line can be tapped to show its cards; running total to 21; "Open the pack", "Next hand".
4. **The pack**: the 52 cards deal by deal in the order they lay, who got each, seed and fingerprint.
5. **Help sheet** ("?"): how to capture, build and lay down in three drawn steps; the scoring table; our two stated choices (one build of each value; who owns a build); the keys to the peg and the marks; "Why?" for the last hint.
6. **Settings**: sound, haptics, larger text, four-colour suits, sweeps count, play to 11, computer's speed, language, statistics switch and privacy link, how the shuffle works.

## How a turn works

Tap a hand card: the best capture it can make is selected (butter outline) and the button reads, for example, **"Take: 8 = 5 + 3"**. Tap table cards or a build to change the selection; the buttons follow (`Rules.action_for_selection`). With nothing selected: **"Lay it down"**. Builds: **"Build 8"**. A selection that does nothing shows why in one line ("You need an 8 in your hand to take that later"). No move happens on a single tap of a card. There is no take-back: the game hides the other hand, and a button that confirms the move does that work instead (a deliberate choice).

## Motion and sound

| Moment | Motion (ms) | Sound |
| --- | --- | --- |
| Card to table | 220 ease out | `place` |
| Capture: cards slide to your pile | 300 | `page` |
| Peg clips a build | 180, small overshoot | `tap` |
| **Sweep (signature):** a cloth wipes the empty table, "SWEEP" is stamped on the receipt pad | 600 | `chime` |
| Receipt prints (second signature) | 90 per line | `tap`, then `solve` for the winner |
| Illegal selection | 3 px shake | `error` |

Reduced motion (the kit's switch): no slides, states change at once.

## Copy voice

A relative at the table: short, dry, warm, no exclamation marks, no "Great job". "Nan takes 5 + 3 with her 8." "Last deal. Whoever takes last gets what is left." "Nobody gets the cards: 26 each."

## Screenshot story

1. A capture selected with its sum. 2. A build with pegs. 3. A sweep. 4. The receipt. 5. The opened pack. 6. The home table. 7. The help sheet. 8. Larger text.

## Return notes

Two kinds, both from what is really on the table: `peg` (your build is still there) and `open_hand` (a hand left in the middle). Unconventional hook: the note is about the clothes peg, the object only this game has. **Not sent by this build**: the repo has no notification bridge; no switch is shown.

## Review request

After a finished hand, at the receipt, through the shared ReviewGate (three completions on three days).

## What is not claimed

Not "provably fair". No cognitive or health claims. No multiplayer. One opponent.
