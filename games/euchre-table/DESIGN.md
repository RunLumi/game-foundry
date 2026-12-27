# Euchre Table — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Skills loaded for this build: `gamedev:card-game`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:godot-gdscript-headless-testing`.

## Why this game exists
Search-led bet: "euchre offline" on the US App Store (see `docs/discovery.json` and `docs/research/top-20-offline-aso-games-2026-12-13.md`). Several top-ten apps for that query have 0–1 ratings. The player job: partnership euchre against the computer, at your own pace, with no ads, no account and clear scoring. This is a hypothesis, not proven demand.

## Fantasy & context
A lakehouse card table at night: navy felt, ivory cards, amber lamplight. You and a steady computer partner sit across; West and East sit at the sides.

## First 30 seconds
The app opens straight into the first hand's trump call. A coach line teaches by doing:
1. "Order up makes this card's suit trump. Or pass."
2. "Follow suit. Trump beats every other suit."
3. "Your side needs 3 of the 5 tricks."

Your first card is about 2 taps in (Order up or Pass, then a card). Signature moment: a tick, a cross or a star stamps the plaque and the scoring sheet shows the hand line by line.

## Core loop & pacing
Deal five each, turn one card, two calling rounds (computer seats decide in 0.6 s), five tricks (0.55 s per computer card, 0.9 s to read a finished trick), score, next hand. A game is 10 points (about 10–16 hands), or 5 for a short game. No timer; nothing moves while it is your turn.

## Retention (ethical)
A table record in the menu (games, won, euchres, marches) and "This game": one line per finished hand, newest first, the last 12 shown (for example "Hand 3 · ♠ · our call · Us +2"; a set hand adds "euchre"). The ledger holds at most 40 hands, is cleared by a new game and saved as an optional `ledger` key; a missing or malformed value loads as empty. No streaks, currency, energy, notifications or ads.

## Last trick
A 52 px icon button in the action row (two drawn card outlines, accessibility name "Last trick") opens a short sheet with the cards of the trick just collected, in play order, each with its seat name; the winning card is lifted with an amber edge and the sheet says who won. It is disabled until the first trick of a hand is collected, cleared at each deal, and saved inside the hand snapshot (`last_trick`, optional). After the hand it opens the hand review.

## Hand review and practice (1.1.0)
Low reviews of euchre apps complain, after adverts, that deals are rigged and that the partner plays badly for no visible reason. So the score sheet offers two things:
- **See how it was played** (`review.gd`): page 0 shows the four hands as dealt, the turned card and who named trump; pages 1 to 5 show a trick each, every computer card with the reason the computer had (`hand_log.gd`, codes from `ai.gd`). Never during a hand: a reason can give cards away.
- **Play this deal again**: the same cards and dealer. Practice changes no score, record or list of hands; the header says so.
The log is an optional key of the hand snapshot and is checked on load.

## Length of a game
10 or 5 points. A game that already passed the new length is never cut short: the choice waits for the next game (`next_target`), and the menu says so. In 1.0.1 the switch ended such a game without recording it.

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| FELT | #1E2B45 | page |
| FELT_DEEP | #141D31 | grain |
| TABLE | #26375A | table inset |
| ON_FELT | #EAF1F7 | text on felt |
| IVORY | #FBF7EE | cards, plaques, sheets |
| INK | #1C2230 | text on ivory |
| US | #1B5E8C | your team |
| THEM | #9A4A22 | opponents |
| AMBER / AMBER_EDGE | #E8A93C / #8F5E10 | key button, trump badge, winning card, filled rings |
| CARD_RED / CARD_BLUE / CARD_GREEN | #B3261E / #1F5AA6 / #2E6B3A | suits (blue, green only with four-colour suits) |

Contrast is checked live by `tests/test_contrast.gd`, also with High contrast on. Type: **Literata** (titles, scores) + **Nunito** (UI), both OFL in `fonts/`. No other catalog title uses this pairing.

**No suit is ever text.** The bundled fonts have no suit symbols and Godot finds no fallback on iOS: version 1.0.1 showed cards without suits and three blank buttons where trump is named (seen on the iOS simulator, 2026-12-27). Suits, icons, stamps and ticks are drawn (`marks.gd`, `kit/card_face.gd`); sentences name the suit in words. `test_symbols` guards it.

Marks, never colour alone: the winning card is lifted with an amber edge; unplayable cards are faded *and* lowered; rings fill with tricks won; the caller's chip carries the trump suit; a dash marks the partner sitting out; an amber disc shows the trump suit once it is named; a small "1" marks a lone caller; a tick, a cross or a star says how the hand went for each side. Undo is an arrow, Hint a lamp, Last trick two cards. Every mark has an accessibility name and a line in the "?" key.

## Windows and languages
Designed at 375x640, three card sizes (`table.gd`): full, small, and tiny for Larger text in a short window. The play page never scrolls (`test_fit`, six window sizes). The call buttons take one line, or two lines beside the turned card when a language needs it. 76 languages (`i18n/`, machine drafts, native review pending); the table never mirrors, menus and headers do. Android Back closes the open sheet.

## Events (E2)
| Event | Sound | Motion | Status line |
| --- | --- | --- | --- |
| Tap a card | tap | card lifts | — |
| Call (order up, name suit, pass) | tap | badge fills when trump is named | "<seat> is deciding." for computer seats |
| Card played | place | glide from the seat | "Your turn." / "<seat> to play." |
| Illegal card | error | small shake | the reason |
| Trick collected | place | cards slide to the winner; Last trick button lights | "Your lead." / "<seat> leads." |
| Hint | chime | hinted card lifted, call button outlined | "Hint: …"; reason in "?" → Why? (≤ 16 words, tested) |
| Undo | page | table returns to the earlier state | "Undone." |
| Hand end | chime (good) / error (bad) | stamp pops | "Hand over." |
| Game won | solve | confetti (not with Reduce motion) | "Your team won 10–7." |

No detailed gameplay events are recorded. Gameplay needs no network; configured native releases send shared MAU statistics.

## Evidence (headless, 2026-12-16)
- `test_undo_stress`: 3,458 random-action undo comparisons and 50 save → relaunch comparisons, 0 mismatches.
- `test_hint_legal`: 2,006 hinted positions (221 first-round calls, 43 second-round, 43 stuck-dealer, 192 discards, 1,550 plays); every hint legal, every reason ≤ 16 words.

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Deal | hand staggers in | instant |
| Card played | glides from the seat in 0.22 s | snaps |
| Trick won | the cards slide to the winner in 0.35 s | removed |
| Illegal card | small shake, reason in status | no shake |
| Hand end | stamp pops; Us plaque sweeps on a good hand | static stamp |
| Game won | confetti burst | none |

## Audio direction
Kit sounds: soft tap, card place, a chime on a good hand, a low error tone, a flourish for a won game. Sound and Vibration switches are in the menu.

## Accessibility
16 px text floor, Larger text, High contrast, Reduce motion, 44 pt targets, four-colour suits, safe-area insets, undo for every call and card, and a "?" sheet with rules, a key to every mark and "Why?" for the last hint.
