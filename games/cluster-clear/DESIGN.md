# Cluster Clear: Sea Glass — design

Idea IR-566, queue rank 144 (SameGame / Clickomania). Built 2027-01-02 on the Windows PC by the launch-factory task.
**Demand is not validated.** No player has seen this game.

## Brief (written before the code)

- **User:** an adult of 40 or older who likes a calm tap puzzle on a phone, often without a connection. This is an assumption; age of SameGame players is unknown.
- **Job:** take groups of one kind off a tray until it is empty, at their own pace.
- **Search phrase:** "samegame" (US English). Search volume unknown.
- **Comparable apps, US App Store, read 2027-01-02** (ratings count, last version date):
  - [Bubble Explode](https://apps.apple.com/us/app/id376098160): 18,685 ratings, 2026-12-08. Several modes, undo of up to 10 moves.
  - [Bubble Pops Strategy Game](https://apps.apple.com/us/app/id413427295): 1,005, 2026-12-22. Paid ad removal.
  - [Bubble Breaker - Bubble Pop](https://apps.apple.com/us/app/id1134799441): 527, 2025-12-02.
  - [Bubble Breaker 1.0](https://apps.apple.com/us/app/id577803425): 322, 2026-01-22.
  - [SameGame](https://apps.apple.com/us/app/id286133546): 48, 2026-10-22. Shapes instead of colours as an option.
- **Recurring complaints** in the newest public US reviews of these and three smaller apps (up to 150 per app; 1 to 3 stars; many are years old): advertisements, including ones that cover the board or stay after paying; no way to take a tap back; no word when no move is left; colours too alike; sound that cannot be turned off; progress lost after an update or restart.
- **Our measurable advantage:** every tray can be emptied. It is built backwards from an empty tray, and the tests empty each of the 100 numbered trays and a sample of daily trays with the game's own rules. None of the twelve listing descriptions read on 2027-01-02 says this of its boards; that does not prove none does it. Also: a warning before a tap that would leave one piece alone, take back to the start, a hint that says when the tray can no longer be emptied, a mark for every kind, no advertisements.
- **Behind:** no online scores, themes, extra modes or ratings; smaller trays than some.
- **Stop condition:** if 60 days after going live the listing has fewer than 30 installs, or Apple or Google call it repetitive, it gets no further work.

## Distinct from our other games

The only game in the catalogue where connected groups are collected from a falling tray. Ten Pair Table pairs numbers, Spare Buttons moves pieces into lines, Odd Bloom and Twin Target match pairs or patterns. The screens were written for this game: a header of round buttons, a dark slate tray, a jar that fills with what was collected, a home of ten jars. Shared code is the vendored kits (display, sound, safe area, review request, telemetry) and the language loader. Apple has rejected other games of ours under 4.3(a), so the risk is not zero.

## Look

- **Audience and reference:** sea glass laid on a wet slate, on a pale beach.
- **Signature interaction:** the first tap lights the whole group and says what it is worth; the second drops it into the jar.
- **One unconventional choice:** the jar is the progress bar. It holds one bead for each piece taken, in the order taken.
- **Palette** (scripts/palette.gd): sand #F1ECE0, driftwood #DDD0B4, slate #1F3A43, ink #17313A, sea #17606A, sun #FFD25E. Glass: aqua #7DD6CA, amber #F0B04C, green #8CC46F, blue #93B4F0, rose #EC9AB8. tests/test_contrast.gd measures the pairs.
- **Never colour alone:** aqua has a ring, amber a triangle, green a square, blue a cross, rose two bars. The last piece of a kind has a dashed ring.
- **Type:** Literata for titles, Sofia Sans for everything read (both SIL OFL). Nothing under 16 points.
- **Motion:** pieces slide down and left in 0.2 s; Reduce motion makes it instant. Nothing waits for an animation.
- **Layout:** at most 7 columns, so a piece is at least 44 points on a 375 x 667 phone with text at its normal size, and about 41 with Larger text (tests/test_fit.gd). The status line has a fixed height, so the tray never moves under a finger.

## Rules

A group is two or more pieces of one kind touching side by side or one above the other. Taking it lets the pieces above fall and empty columns close to the left. A group of n pieces scores n x (n - 1); an emptied tray adds 100.

## Trays

100 numbered trays on ten shores, from 5 x 7 with 3 kinds to 7 x 9 with 5, and one tray for each date. scripts/builder.gd builds each from its number or date by putting groups into an empty tray so that tapping one gives back the tray before. "Show a way" uses that order while the player is on it; off it, scripts/solver.gd searches for up to 0.9 s and answers yes, no (every order searched) or unknown. It never says no when it only ran out of time.

## The warning

Shown before a tap that would leave a kind with a single piece, in both tap settings. It catches only that dead end; many others (pieces kept apart by the way columns close) are not seen. "Show a way" is the full answer.

## Nudges

A bank of 20 hand-written English lines and the shared scheduler's rules are tested (scripts/nudges.gd). **Nothing is sent:** there is no notification bridge, and the lines have not been read by a person.

## Review request

The shared gate: at most once per version and per 120 days, only after three finished trays on three days, on the end sheet after a pause.
