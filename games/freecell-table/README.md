# FreeCell Table

Offline Godot 4.7.2 / GDScript FreeCell solitaire with numbered deals, unlimited undo and hints that explain themselves. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

## Rules
- 52 cards in eight columns (7,7,7,7,6,6,6,6), four free cells (one card each) and four foundations.
- Build each foundation from Ace to King in one suit. Build columns down, alternating colours.
- A run of ordered cards moves together if there is room: (free cells + 1) x 2^(empty columns), counting an empty target column as not available.
- "Send safe cards home" moves a card to its foundation on its own when no column could still need it; it can be turned off.
- Deals are numbered. A deal number always gives the same layout. Deals are not the Microsoft numbering.

## Every deal can be won
- `scripts/deals.gd` offers 9,999 numbered deals (1 to 10,018 without 19). Each was won from its start by the search that gives the hints, within its limits on a phone, and played through with the table's rules: `tools/prove_deals.gd`, about a minute for all when ranges run side by side.
- Of the 19 left out, 8932 cannot be won (the search ran out of positions). The other 18 can, but are too hard for the helper to find a way from the start.
- `scripts/solver.gd` is the search, `scripts/advisor.gd` runs it in slices, one per frame.

## Hint, Go back and room
- Hint lights the first move of a way to win and reuses it while the player follows it.
- When the table is stuck, or no way to win is found, "Go back N moves" leads to an earlier place that the search can win from. It is found by halving the history, so it is a late such place, not always the last one; the texts say "a place", not "the last place".
- "No way to win found" is not a proof that there is none. The texts say "found".
- When a run is longer than the room for it, the status line says how many cards fit, and "?" explains the number.

## Daily deal
- Menu > Today's deal opens one deal per calendar day, the same for every player. Each is taken from `scripts/daily_deals.gd`: 760 days from 2026-12-01, each a deal the built-in solver won within 4,000 nodes (`tools/gen_daily.gd`, merged by `tools/merge_daily.py`). Days past the table cycle through it.
- The numbered deal in progress is parked and comes back after the daily deal. A row of seven dots shows this week's cleared days; there is no streak and a missed day costs nothing.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch, mid, stuck, lost, room, win, seal, fit, help, daily, dailywin, menu`, each also as `mode@language`.

## Tests
`bash tools/run_game_tests.sh games/freecell-table`
