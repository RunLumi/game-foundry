# Pyramid Table — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Skills loaded for this build: `gamedev:card-game`, `gamedev:puzzle`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:godot-gdscript-headless-testing`.

## Why this game exists
Classic Pyramid solitaire (pair cards that add up to 13) for adults who want a quick, familiar offline game with undo, no timer, no ads and hints that explain themselves. Demand is a hypothesis to test, not proven; see the repo's discovery process before any release.

## Fantasy & context
An evening card table under a saffron lamp: deep indigo baize, ivory cards, and one warm light that marks what you touch.

## First 30 seconds
The app opens straight into deal 1. A coach line teaches by doing:
1. "Tap two free cards that add up to 13." (advances on the first removal)
2. "A king is 13. Tap it alone." (advances when a king is removed)
3. "No pair? Tap the stock for a card." (done when a card is turned)

The first real move is two taps. Signature moment: the last card leaves the pyramid and the "Deal cleared" sheet shows the move count.

## Core loop & pacing
Select a free card, tap its partner (or tap a king), turn the stock when nothing pairs. No timer; nothing moves unless you move. Cards glide 0.2 s. Undo has no limit inside a session (150 steps, 40 kept across launches). Turning a card and recycling the waste each count as a move.

## Retention (ethical)
A deal of the day, numbered deals with a record of deals won and fewest moves, and milestone seals. No streaks, currency, energy, notifications or ads. The system review request may appear at a pause after a finished deal, whatever its result; `scripts/foundry/review_bridge.gd` holds the limits.

## Winnable deals (2026-12-30)
`scripts/solver.gd` answers "can this position still be won?" with a winning line, a proof that it cannot, or "not known". `scripts/winnable_deals.gd` lists the 1,734 of deals 1–3,000 it wins within 12,000 positions; 487 are proved impossible, the rest are not known (`tools/check_deals.gd`, `tools/build_deals.py`). Menu switch **Only winnable deals** (on by default, saved as `winnable_only`): new and next deals come from the list, and after the last one it starts again. With the switch off every number is played. A saved game keeps its own deal. `tests/test_winnable.gd`.

## Hints and Go back (2026-12-30)
`scripts/advisor.gd` searches in slices of a few milliseconds a frame, so the table never freezes; its limits count positions, not time, so every phone gets the same answer. A hint lights the first move of a winning line. When there is none, no card is lit: the status line says that the pyramid cannot be cleared from here (proved) or that no way was found, and the key button reads **Go back N moves**. It leads to the latest earlier position from which the deal can be won (found by halving the undo history), or to the start of a listed deal. A stuck table looks for the way back by itself. "?" explains each answer. `tests/test_go_back.gd`, `tests/test_hint_path.gd`.

## Daily deal (2026-12-30)
Menu › **Today's deal**: one deal per calendar day from `scripts/daily_deals.gd`, none of them in the numbered list. The numbered deal in progress is put aside and comes back. Seven dots show the week. No streak, no reminder. Save keys `home_deal`, `home_game`, `daily_cleared`. `tests/test_daily.gd`.

## Pair marks (2026-12-19)
After a card is chosen, every other free card that makes 13 with it gets a dashed deep-indigo outline (#2A3472, 10.7:1 on ivory) drawn just inside the card edge, with a saffron notch on the top edge: a shape, not colour alone. No dash is drawn in the corner that holds the rank and suit. Accessibility names gain ", pairs with it". Menu switch **Show pairs** (on by default, saved as `show_pairs`; old saves load with it on). The help key explains the mark. `tests/test_pair_marks.gd` compares the marks with a brute-force `R.can_pair` sweep over 300 random positions.

## Milestone seals (2026-12-19)
At 1, 10, 25, 50, 100, 250 and 500 deals won, the cleared sheet shows a scalloped saffron seal with the number in INK (7.79:1) and one calm line ("Tenth deal won."). It scales in once (0.6 → 1.0); with Reduce motion it simply appears. The menu shows every seal earned. Seals derive from `games_won`, so there is no new save key, and a seal shows only for the win that earned it. `tests/test_milestones.gd`.

## Languages (2026-12-30)
In-game text in 76 languages (`scripts/i18n.gd`, `i18n/ui/*.json`, 127 keys, built by `tools/i18n_build.py`). All 75 translations are machine drafts, **native review pending**. A card's name has named places (`{rank} of {suit}`), so each language uses its own order. Language codes saved by 1.0.1 are mapped. Fonts: Fraunces and Nunito, then a bundled Lato Bold (Greek, Cyrillic, Latin Extended, Vietnamese) and Noto Sans SC/TC subsets (`tools/make_cjk_fonts.py`); other scripts use the device's fonts. Arabic, Persian, Hebrew and Urdu mirror the page; the table itself stays left to right. Gates: `tests/test_locales.gd` in four parts and `tests/test_font_cover.gd`.

## Events (E2)
Defined, not recorded: the game sends no game-specific event funnel. If store-provided analytics ever need a reason, the events would be first launch, deal start, deal cleared, deal abandoned (new deal with moves made), hint, undo. None is logged on the device.

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| FELT | #1D2455 | page |
| FELT_DEEP | #121738 | grain |
| SLOT | #2A3472 | stock and waste slots |
| SLOT_EDGE | #9AA6E6 | slot outlines, empty pips |
| ON_FELT | #EEF0FB | text on felt |
| IVORY | #FBF7EE | cards, sheets |
| INK | #1C2230 | text on ivory |
| SAFFRON / SAFFRON_EDGE | #F5A524 / #7A4E06 | selection, hint ring, pips, key button |
| CARD_RED / CARD_BLUE / CARD_GREEN | #B3261E / #1F5AA6 / #2E6B3A | suits (blue, green only with four-colour suits) |
| CARD_BACK / CARD_BACK_INK | #4B3F9E / #D9D2FA | face-down stock card |

Measured contrast (WCAG ratio, same formula as `Skin.contrast`; `tests/test_contrast.gd` also checks live text, including with High contrast on):

| Pair | Ratio |
| --- | --- |
| ON_FELT on FELT | 12.88:1 |
| ON_FELT on SLOT | 10.09:1 |
| SLOT_EDGE on SLOT | 4.90:1 |
| SLOT_EDGE on FELT | 6.25:1 |
| INK on IVORY | 14.87:1 |
| INK on SAFFRON (key button) | 7.79:1 |
| SAFFRON on FELT (hint ring, pips) | 7.17:1 |
| SAFFRON_EDGE on IVORY | 6.73:1 |
| SOFT_INK (#454C7A) on IVORY | 7.65:1 |
| SLOT (#2A3472) on IVORY | 10.72:1 |
| CARD_RED on IVORY | 6.11:1 |
| CARD_BACK_INK on CARD_BACK | 5.81:1 |
| SAFFRON on IVORY (selected-card outline) | 1.91:1 |

The last row is low on its own, so a selected card is never marked by colour alone: it also lifts 10 px with a deeper shadow. Type: **Fraunces** (titles, numbers, card ranks) + **Nunito** (UI), both OFL in `fonts/`. Palette and pairing differ from FreeCell Table (teal and coral) and the other catalog titles.

Marks, never colour alone: a lifted card is selected; a saffron ring around cards (or the stock) is the hint; three pips (filled or hollow) count the passes left through the stock, with the cards left in the stock as a number; a drawn arrow circle shows an empty stock that can be turned over. Every card and slot has an accessibility name ("Waste, 7 of spades", "Stock, 24 cards", "Passes left: 2 of 3").

## Layout
Rows overlap: each row sits 54 to 80 percent of a card height below the one above (more on a tall screen) so every card's rank and suit stay visible. Card width is 36 to 56 px and fills the width (7 cards across, 4 px gaps): 47 px at 375 pt, 52 px at 414 pt. The whole card rectangle is the tap target, and no control passes the screen edge (`test_ui_sweep`).

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Select | card lifts 10 px | static lift |
| Pair or king removed | the pair slides together in 0.16 s, then leaves as one in 0.18 s | gone at once |
| Turn a card | card glides from stock to waste in 0.2 s | snap |
| Illegal tap | short shake and a reason | reason only |
| Deal won | celebration burst | none |
| Pair mark | dashed outline fades in 0.12 s | appears at once |
| Milestone seal | seal scales 0.6 → 1.0 once | appears at once |

## Audio direction
Kit sounds: soft tap, card place, a low error tone, a flourish for a cleared deal. Sound and Vibration switches are in the menu.

## Accessibility
16 px text floor, Larger text, High contrast, Reduce motion, 44 pt targets on all buttons, four-colour suits, safe-area insets, unlimited undo, and a "?" sheet with rules, a key to every mark and "Why?" for the last hint. Android Back closes the open sheet first. Covered cards are only marked by overlap and a "That card is covered" note when tapped; this is a known limit to test with players.
