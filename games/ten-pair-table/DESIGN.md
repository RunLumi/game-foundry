# Ten Pair Table — design system

Store display name: **Ten Pair**. Skills loaded for this build: `gamedev:puzzle`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:godot-gdscript-headless-testing`.

## Why this game exists
A calm, offline, ad-free, no-timer number-matching puzzle for adults 40+: clear a board of digit tiles by pairing tiles that are equal or add up to 10, then add rows when you run out of pairs. This is a hypothesis to test with players, not proven demand; the query and its evidence are in `docs/discovery.json`. The player job: a relaxed ten-minute puzzle on the sofa, with unlimited undo and hints that lead to a win.

Original work: the name, tiles, art, sounds and boards are our own. The pairing rule is a traditional pencil-and-paper idea; no existing app's levels, art or branding are used.

## Fantasy & context
Warm graphite writing slate under a lamp: sage-green tiles you lift and clear, a saffron highlight where your attention is.

## First 30 seconds
The app opens straight into board 1. A three-step coach teaches by doing and advances on the real action:
1. "Tap a tile to pick it." (advances when you pick a tile)
2. "Now tap an equal tile, or one adding to 10." (advances on your first clear)
3. "Tiles must share a row, column or diagonal." (clears on your second clear)

First real move: one tap on a tile. Signature moment: the matched pair lifts, joins with a saffron line and fades; clearing the whole board opens the "Board cleared" sheet. No splash, streaks, timers, currency or ads.

## Core loop & pacing
Pick a tile, pick a second one. If both are equal, or add up to 10, and see each other along a line, they clear. When no pair is left, Add rows copies every remaining tile onto the end. Clear every tile to finish. Nothing is timed. Undo is unlimited (it is an exact replay of the move list) and also works after a win.

Rules as built (`scripts/rules.gd`):
- A board is 3 rows of 8 tiles, digits 1 to 9, dealt from the board number (the same number always gives the same board).
- Two tiles clear when equal, or when they sum to 10, and they see each other: next tile in reading order (a row, wrapping from the end of one row to the start of the next), down a column, or along either diagonal, with only cleared tiles between them.
- Rows that are completely cleared drop out, so what you see is the line of sight the rules use.
- Add rows copies every tile still on the board, in order, onto the end. Four adds per board (shown as four circles), plus one spare add (a diamond) that is free once, only when no pair is left.
- If you are stuck with adds left the status says so; with none left, the spare; then the way back (below). There is no losing screen; undo and "Start this board again" are always available.
- Generator: boards are dealt from seeded attempts and kept only if a greedy solver clears them with at most 3 adds, so every board has a known clearing line. All 12,000 were checked (`tools/check_boards.gd`).

### Hints and the way back (`scripts/advisor.gd`, 1.1.0)
- A hint is the first move of a **proven line**: the advisor plays up to 60 quick trial games from the position, in 5 ms slices, and keeps the first that clears the board. Following hints keeps the rest of that line. The move may be to add rows.
- When no trial clears the board, it walks back through the moves played to the latest position that has a line, and the key button becomes **Go back (N)**. At a dead end this happens without being asked. Asking for a hint again puts Add rows back.
- A failed search proves nothing. The text says "No way to win found from here", never "impossible".

### Lines you can see (`scripts/sight.gd`)
A hint and a match draw the real line of sight. Round the end of a row it is two stretches, never a diagonal. A refused pair that matches shows a line to the tile in the way and a thick ring on it.

### Board of the day (`scripts/daily.gd`)
One board per calendar date, the same for everybody, from boards 9001 to 11999. The numbered board waits and comes back exactly. A win counts once, however often it is undone. Seven small tiles show the week. No streak, no reminder, no word about a missed day.

Deviation from the brief, on purpose: **8 columns, not 9.** At 375 pt wide, nine tiles are 41 pt across; eight are 46 pt, which keeps every tile at or above the 44 pt touch-target floor.

## Retention (ethical)
"Boards cleared" and quiet seals at 1, 10, 25, 50, 100, 250 and 500; the board of the day; the pair wall. No streaks, daily pressure, currency, energy, notifications or ads. The system review request is made at most once per release, after a finished board, through the shared review kit.

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| PAGE | #2B2623 | page (warm graphite) |
| PAGE_DEEP | #1E1A18 | grain, grid well |
| EDGE | #5A4E46 | hairlines, cleared-slot outline |
| ON_PAGE | #F5EBDD | text and rings on the page |
| MUTED | #D3C6B5 | secondary text, used-add rings |
| SAFFRON / SAFFRON_EDGE | #F0B13A / #8A5E10 | accent: key button, picked tile, add pips |
| SAGE / SAGE_EDGE | #8DB39A / #5E7F69 | tile face and tile edge |
| TILE_INK | #1B261F | digits and dots on tiles |
| PAPER / INK / SOFT_INK | #F6EEDF / #2B2623 / #5E5249 | sheets |
| ACCENT_INK | #7A4F08 | step numbers, toggles on paper |

Contrast (measured): ON_PAGE on PAGE 12.7:1, MUTED on PAGE 8.9:1, TILE_INK on SAGE 6.7:1, TILE_INK on SAFFRON 8.2:1, PAGE on SAFFRON (key button) 7.9:1, INK on PAPER 13.0:1, SOFT_INK on PAPER 6.6:1, ACCENT_INK on PAPER 6.2:1. `tests/test_contrast.gd` checks live text, also with High contrast on (7:1).

Type: **Lora Bold** (title, headings, step numbers; variable file pinned to weight 700) + **Atkinson Hyperlegible** Regular/Bold (tile digits, UI, body), both OFL in `fonts/`. Atkinson's zero is slashed on purpose (readability); "10" in body text shows it. No other catalog title uses this pairing.

Marks, never colour alone:
- every tile carries its digit and a dice-style dot cluster of the same count (1 to 9);
- **picked tile**: raised, saffron fill, ringed, with a corner notch;
- **hinted tiles**: a dashed ring around both and a dashed line between them;
- **tile in the way**: a thick solid ring;
- **cleared tile**: an empty outlined slot; faint empty places below the last row show room to grow;
- **adds left**: a filled circle each, a hollow ring when used, and a diamond for the spare (filled while unused).

Every tile and the pip strip carry accessibility names ("7, picked", "Adds left: 3 of 4. The free add is unused.").

**Pair wall** (`scripts/pair_wall.gd`): what a cleared board leaves. Each pair is one brick with its dots, in the order played; equal pairs are sage, pairs that make ten are saffron with a seam.

## Layout
Header (title, "Board N", the round "?" Help button, Menu), then a full-width grid well that scrolls vertically inside a fixed area as rows grow, then one status line with the add pips, then Undo, Hint and Add rows, always visible. The whole cell is the touch target (46 pt wide at 375 pt, the face is inset 2 pt); tiles never overlap. Wide windows cap tiles at 60 pt and centre the grid.

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Pick a tile | pop and raise | static raise |
| Pair clears | tiles lift, grow and fade with a saffron line | instant |
| Rows collapse / new rows | tiles glide to their place in 0.18 s; view scrolls to the new rows | snap |
| Illegal pair | short shake and a reason | reason only |
| Board cleared | restrained burst; the pair wall is laid brick by brick in 0.7 s | the finished wall |

## Audio direction
Kit sounds: soft tap, a placed "tock" on a clear, a low error tone, a page turn for Add rows, a flourish for a cleared board. Sound and Vibration switches are in the menu.

## Copy voice
Short, plain, adult. The status line holds at most 10 words ("Tiles left: 18", "No pairs. Add rows.", "The 3 is in the way."). No exclamation marks, no praise for routine moves, no brain or health claims.

## Accessibility
16 px text floor, Larger text (digits grow too), High contrast (white tiles, black digits), Reduce motion, 44 pt touch targets on all buttons and tiles, safe-area insets, unlimited undo, and a "?" sheet with the rules in three illustrated steps, a key to every mark and "Why?" for the last hint ("5 and 5 are equal", "3 + 7 make 10").

## Known limits
- Not tested on a real device or with players. Age fit is not validated.
- The "every board is clearable" guarantee is for the starting board; careless play can strand you. That is what undo, the spare add and the way back are for.
- A hint leads to a win, not to the shortest one.
- Boards have no difficulty ramp: changing which board a number means would break saved games.
- Return reminders are not built.
- Tiles are 46 pt wide at 375 pt wide and 44.7 pt at 360 pt; below about 352 pt wide they fall under 44 pt.
- The scroll bar shows only when the grid scrolls; its strip is always kept free.
- The live App Store icon (`icon.png`) is unchanged: a live icon is replaced only by the owner. Seen at 1024 px it has thin white outlines at the foot of both tiles. The Google Play icon and the Android launcher layer (`icon_bg.png`) are drawn without them by `tools/make_icon.py`; the launcher layer is drawn at 76 % so that a round launcher mask keeps both tiles whole.

## Languages
Game text in 75 languages (`scripts/i18n.gd`, `i18n/ui/*.json`, built by `tools/i18n_build.py`). All 74 translations are machine drafts, **native review pending**. Lora and Atkinson Hyperlegible draw Latin; the bundled Lato Bold subset adds the rest of Latin, Greek and Cyrillic; Noto Sans SC/TC subsets draw Chinese; other scripts use the device's own fonts. Arabic, Hebrew, Persian and Urdu mirror the page; the grid and sums stay left to right.
